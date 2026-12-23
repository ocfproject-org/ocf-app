// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'native_backup_inventory.dart';

typedef NativeBackupByteProgress = void Function(int completed, int total);

/// A bounded stream of progress events for one archive validation pass.
/// [verified] is true only after all payload hashes and the archive end match.
/// Intermediate counts describe archive bytes consumed, not an approved
/// restore. Selected reads also count bytes that were verified and discarded.
typedef NativeBackupReadProgress = ({
  int copiedBytes,
  int totalBytes,
  bool verified,
});

/// OCF backup v1: eight magic bytes, four little-endian manifest-byte
/// count bytes, a UTF-8 inventory, then raw payloads in inventory order.
/// There are no secondary path names, compressed entries, or metadata
/// trailers to reconcile. Both directions use private, disposable stages.
final class NativeBackupArchive {
  static const _magic = [79, 67, 70, 66, 75, 0, 1, 0];
  static const _headerBytes = 12;
  static const _chunkBytes = 64 * 1024;
  static Never _bad() =>
      throw const FormatException('Incomplete or invalid OCF native backup.');

  /// Write only to a new private work folder. The caller owns that folder
  /// after success, and may publish the completed file via a file picker.
  /// [payload] is an exclusively owned stage from the snapshot operation;
  /// neither live app files nor their links are followed by this API.
  static Future<File> write({
    required Directory payload,
    required NativeBackupInventory inventory,
    required Directory workParent,
    bool Function()? cancelled,
    NativeBackupByteProgress? onProgress,
  }) async {
    return _write(
      payload: payload,
      inventory: inventory,
      workParent: workParent,
      cancelled: cancelled,
      onProgress: onProgress,
    );
  }

  /// The write is private until readback validates every entry and computes
  /// the published whole-file digest. Do not hash the same entry again
  /// during the private copy: the independent readback is the authority.
  static Future<({File file, int bytes, String sha256Hex})> writeVerified({
    required Directory payload,
    required NativeBackupInventory inventory,
    required Directory workParent,
    bool Function()? cancelled,
    NativeBackupByteProgress? onWriteProgress,
    void Function()? onVerify,
    NativeBackupByteProgress? onVerifyProgress,
  }) async {
    final file = await _write(
      payload: payload,
      inventory: inventory,
      workParent: workParent,
      cancelled: cancelled,
      onProgress: onWriteProgress,
      verifyPayloadOnCopy: false,
    );
    try {
      onVerify?.call();
      final checked = await verifyWritten(
        archive: file,
        expected: inventory,
        workParent: workParent,
        cancelled: cancelled,
        onProgress: onVerifyProgress,
      );
      return (file: file, bytes: checked.bytes, sha256Hex: checked.sha256Hex);
    } catch (_) {
      await file.parent.delete(recursive: true);
      rethrow;
    }
  }

  static Future<File> _write({
    required Directory payload,
    required NativeBackupInventory inventory,
    required Directory workParent,
    bool Function()? cancelled,
    NativeBackupByteProgress? onProgress,
    bool verifyPayloadOnCopy = true,
  }) async {
    _checkCancel(cancelled);
    await inventory.verifyStageLayout(payload);
    final manifest = utf8.encode(
      jsonEncode({
        'format': 'ocf-native-backup',
        'version': 1,
        'files': [
          for (final item in inventory.entries.entries)
            {
              'path': item.key,
              'bytes': item.value.size,
              'sha256': item.value.hash,
            },
        ],
      }),
    );
    if (manifest.length > NativeBackupInventory.maxIndexBytes) _bad();
    _checkCancel(cancelled);
    final work = await workParent.createTemp('ocf-backup-write-');
    try {
      final file = File('${work.path}/OCF-backup.ocfbackup');
      final output = await file.open(mode: FileMode.writeOnly);
      try {
        final length = ByteData(4)
          ..setUint32(0, manifest.length, Endian.little);
        await output.writeFrom(_magic);
        await output.writeFrom(length.buffer.asUint8List());
        await output.writeFrom(manifest);
        final total = inventory.entries.values.fold(
          0,
          (n, item) => n + item.size,
        );
        var copied = 0;
        onProgress?.call(copied, total);
        for (final item in inventory.entries.entries) {
          _checkCancel(cancelled);
          final input = await File('${payload.path}/${item.key}').open();
          try {
            await _transfer(
              input.read,
              output,
              item.value,
              cancelled,
              verifyPayload: verifyPayloadOnCopy,
              onBytesCopied: onProgress == null
                  ? null
                  : (bytes) {
                      copied += bytes;
                      onProgress(copied, total);
                    },
            );
            if ((await input.read(1)).isNotEmpty) _bad();
          } finally {
            await input.close();
          }
        }
        _checkCancel(cancelled);
        await output.flush();
      } finally {
        await output.close();
      }
      return file;
    } catch (_) {
      await work.delete(recursive: true);
      rethrow;
    }
  }

  /// Validate every byte of an owned export and produce the whole-file digest
  /// in the same pass. Compare the full manifest before discarding all payload
  /// output; the caller still owns the byte-identical snapshot for review.
  static Future<({int bytes, String sha256Hex})> verifyWritten({
    required File archive,
    required NativeBackupInventory expected,
    required Directory workParent,
    bool Function()? cancelled,
    NativeBackupByteProgress? onProgress,
  }) async {
    _checkCancel(cancelled);
    if (await FileSystemEntity.type(archive.path, followLinks: false) !=
        FileSystemEntityType.file)
      _bad();
    final input = await archive.open();
    try {
      final length = await input.length();
      final result = _DigestResult();
      final hash = sha256.startChunkedConversion(result);
      final readback = await readForward(
        readNext: (maximum) async {
          final chunk = await input.read(maximum);
          hash.add(chunk);
          return chunk;
        },
        exactLength: length,
        workParent: workParent,
        cancelled: cancelled,
        onProgress: onProgress == null
            ? null
            : (event) => onProgress(event.copiedBytes, event.totalBytes),
        selectPaths: (actual) {
          if (actual.entries.length != expected.entries.length ||
              expected.entries.entries.any(
                (entry) => actual.entries[entry.key] != entry.value,
              )) {
            throw const FormatException(
              'The backup did not match the captured data.',
            );
          }
          return const <String>{};
        },
      );
      await readback.stage.delete();
      _checkCancel(cancelled);
      hash.close();
      return (bytes: length, sha256Hex: result.value.toString());
    } finally {
      await input.close();
    }
  }

  /// Read into a fresh private folder (never install). The caller must
  /// validate data semantics and references before offering any restore.
  /// The returned temporary stage is caller-owned after success.
  /// If supplied, [selectPaths] restricts staging, not validation: hashes of
  /// discarded payloads are checked as well. [maxStagedBytes] caps the payload
  /// copied to scratch and does not change the limit on archive input.
  static Future<({Directory stage, NativeBackupInventory inventory})> read({
    required File archive,
    required Directory workParent,
    bool Function()? cancelled,
    void Function(NativeBackupReadProgress)? onProgress,
    Future<void> Function(Directory)? onStage,
    Set<String> Function(NativeBackupInventory)? selectPaths,
    int? maxStagedBytes,
  }) async {
    _checkCancel(cancelled);
    if (await FileSystemEntity.type(archive.path, followLinks: false) !=
        FileSystemEntityType.file)
      _bad();
    final input = await archive.open();
    try {
      return await readForward(
        readNext: input.read,
        exactLength: await input.length(),
        workParent: workParent,
        cancelled: cancelled,
        onProgress: onProgress,
        onStage: onStage,
        selectPaths: selectPaths,
        maxStagedBytes: maxStagedBytes,
      );
    } finally {
      await input.close();
    }
  }

  /// Validates a non-seekable archive using pull-based reads of at most 64 KiB.
  /// [readNext] returns up to the requested bytes; empty means EOF. The caller
  /// owns the input and must close it even on cancellation or failure.
  static Future<({Directory stage, NativeBackupInventory inventory})>
  readForward({
    required Future<Uint8List> Function(int maximum) readNext,
    required Directory workParent,
    int? exactLength,
    bool Function()? cancelled,
    void Function(NativeBackupReadProgress)? onProgress,
    Future<void> Function(Directory)? onStage,
    Set<String> Function(NativeBackupInventory)? selectPaths,
    int? maxStagedBytes,
  }) async {
    Future<Uint8List> pull(int maximum) async {
      _checkCancel(cancelled);
      final data = await readNext(maximum);
      _checkCancel(cancelled);
      if (data.length > maximum) _bad();
      return data;
    }

    Future<Uint8List> readExact(int size) async {
      final result = Uint8List(size);
      var position = 0;
      while (position < size) {
        final remaining = size - position;
        final chunk = await pull(
          remaining > _chunkBytes ? _chunkBytes : remaining,
        );
        if (chunk.isEmpty) _bad();
        result.setRange(position, position + chunk.length, chunk);
        position += chunk.length;
      }
      return result;
    }

    Directory? work;
    try {
      final header = await readExact(_headerBytes);
      for (var i = 0; i < _magic.length; i++) {
        if (header[i] != _magic[i]) _bad();
      }
      final length = ByteData.sublistView(header).getUint32(8, Endian.little);
      if (length == 0 || length > NativeBackupInventory.maxIndexBytes) _bad();
      final bytes = await readExact(length);
      final inventory = NativeBackupInventory.decode(bytes);
      final total = inventory.entries.values.fold(
        0,
        (sum, item) => sum + item.size,
      );
      if (exactLength != null && exactLength != _headerBytes + length + total)
        _bad();
      final selected = selectPaths == null
          ? inventory
          : inventory.selectPaths(selectPaths(inventory));
      if (maxStagedBytes != null &&
          (maxStagedBytes < 0 ||
              selected.entries.values.fold(0, (n, row) => n + row.size) >
                  maxStagedBytes)) {
        if (selectPaths == null) {
          throw const FormatException(
            'Not enough free space to prepare this backup. '
            'Free up space and try again.',
          );
        }
        throw const FormatException(
          'The selected backup files exceed the staging limit.',
        );
      }
      var copied = 0;
      var lastReport = 0;
      void report({required bool verified}) => onProgress?.call((
        copiedBytes: copied,
        totalBytes: total,
        verified: verified,
      ));
      void copiedChunk(int bytes) {
        copied += bytes;
        // Avoid flooding a UI or worker channel. Leave the terminal event
        // until every hash and the archive end have passed verification.
        if (copied < total && copied - lastReport >= 1024 * 1024) {
          lastReport = copied;
          report(verified: false);
        }
      }

      report(verified: false);

      _checkCancel(cancelled);
      work = await workParent.createTemp('ocf-backup-read-');
      await onStage?.call(work);
      for (final item in inventory.entries.entries) {
        _checkCancel(cancelled);
        RandomAccessFile? output;
        if (selected.entries.containsKey(item.key)) {
          final file = File('${work.path}/${item.key}');
          await file.parent.create(recursive: true);
          output = await file.open(mode: FileMode.writeOnly);
        }
        try {
          await _transfer(
            pull,
            output,
            item.value,
            cancelled,
            onBytesCopied: onProgress == null ? null : copiedChunk,
          );
          await output?.flush();
        } finally {
          await output?.close();
        }
      }
      if ((await pull(1)).isNotEmpty) _bad();
      _checkCancel(cancelled);
      report(verified: true);
      return (stage: work, inventory: selected);
    } catch (_) {
      if (work != null) await work.delete(recursive: true);
      rethrow;
    }
  }

  static void _checkCancel(bool Function()? cancelled) {
    if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
  }

  static Future<void> _transfer(
    Future<Uint8List> Function(int maximum) read,
    RandomAccessFile? output,
    ({int size, String hash}) expected,
    bool Function()? cancelled, {
    void Function(int)? onBytesCopied,
    bool verifyPayload = true,
  }) async {
    final digest = _DigestResult();
    final hash = verifyPayload ? sha256.startChunkedConversion(digest) : null;
    var left = expected.size;
    while (left > 0) {
      _checkCancel(cancelled);
      final data = await read(left > _chunkBytes ? _chunkBytes : left);
      if (data.isEmpty) _bad();
      hash?.add(data);
      if (output != null) await output.writeFrom(data);
      left -= data.length;
      onBytesCopied?.call(data.length);
    }
    hash?.close();
    if (verifyPayload && digest.value.toString() != expected.hash) _bad();
  }
}

final class _DigestResult implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

final class NativeBackupCancelled implements Exception {
  const NativeBackupCancelled();
}
