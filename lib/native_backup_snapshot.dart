// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_archive.dart';
import 'native_backup_inventory.dart';
import 'portable_store_access.dart';

/// Capture portable data while the managed root is exclusively leased.
/// File checks also reject concurrent changes made outside the app lease.
final class NativeBackupSnapshot {
  static final _packId = RegExp(r'^[a-f0-9]{64}$');
  static Never _changed() => throw const FormatException(
    'Saved data changed or could not be read. Try the backup again.',
  );

  static Future<({Directory stage, NativeBackupInventory inventory})> capture({
    required Directory source,
    required Directory workParent,
    bool Function()? cancelled,
  }) => PortableStoreAccess.exclusive(
    source,
    () => _capture(source, workParent, cancelled),
  );

  static Future<({Directory stage, NativeBackupInventory inventory})> _capture(
    Directory source,
    Directory workParent,
    bool Function()? cancelled,
  ) async {
    void checkCancel() {
      if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
    }

    checkCancel();
    final files = await _inventory(source, checkCancel);
    final stage = await workParent.createTemp('ocf-backup-snapshot-');
    try {
      final rows = <Map<String, Object>>[];
      final before = <String, FileStat>{};
      var total = 0;
      for (final path in files) {
        checkCancel();
        final from = File('${source.path}/$path');
        final stat = await _regularFile(from);
        before[path] = stat;
        final limit = NativeBackupInventory.maxFileSize(path)!;
        total += stat.size;
        if (stat.size > limit ||
            total > NativeBackupInventory.maxPayloadBytes) {
          throw const FormatException(
            'Saved data exceeds the backup size limit.',
          );
        }
        final target = File('${stage.path}/$path');
        await target.parent.create(recursive: true);
        final output = await target.open(mode: FileMode.writeOnly);
        final checksum = _SnapshotDigest();
        final digest = sha256.startChunkedConversion(checksum);
        var copied = 0;
        try {
          await for (final chunk in from.openRead()) {
            checkCancel();
            copied += chunk.length;
            if (copied > stat.size) _changed();
            digest.add(chunk);
            await output.writeFrom(chunk);
          }
          digest.close();
          await output.flush();
        } finally {
          await output.close();
        }
        if (copied != stat.size || !_same(stat, await _regularFile(from))) {
          _changed();
        }
        rows.add({
          'path': path,
          'bytes': copied,
          'sha256': checksum.value.toString(),
        });
      }
      final after = await _inventory(source, checkCancel);
      if (after.length != files.length) _changed();
      for (var i = 0; i < files.length; i++) {
        checkCancel();
        final path = files[i];
        if (after[i] != path ||
            !_same(
              before[path]!,
              await _regularFile(File('${source.path}/$path')),
            )) {
          _changed();
        }
      }
      final inventory = NativeBackupInventory.decode(
        utf8.encode(
          jsonEncode({
            'format': 'ocf-native-backup',
            'version': 1,
            'files': rows,
          }),
        ),
      );
      return (stage: stage, inventory: inventory);
    } catch (_) {
      await stage.delete(recursive: true);
      rethrow;
    }
  }

  static bool _same(FileStat a, FileStat b) =>
      a.size == b.size && a.modified == b.modified && a.changed == b.changed;

  static Future<FileStat> _regularFile(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file)
      _changed();
    final stat = await file.stat();
    if (stat.type != FileSystemEntityType.file) _changed();
    return stat;
  }

  static Future<List<String>> _inventory(
    Directory root,
    void Function() check,
  ) async {
    final paths = <String>[];
    String name(FileSystemEntity item) =>
        item.uri.pathSegments.where((part) => part.isNotEmpty).last;

    void add(String path, FileSystemEntity item) {
      if (NativeBackupInventory.maxFileSize(path) == null) return;
      if (item is! File) _changed();
      paths.add(path);
      if (paths.length > NativeBackupInventory.maxEntries) {
        throw const FormatException('Too many files for one backup.');
      }
    }

    Future<void> scanFiles(String path) async {
      final directory = Directory('${root.path}/$path');
      final type = await FileSystemEntity.type(
        directory.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.notFound) return;
      if (type != FileSystemEntityType.directory) _changed();
      await for (final item in directory.list(followLinks: false)) {
        check();
        add('$path/${name(item)}', item);
      }
    }

    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory)
      _changed();
    await for (final item in root.list(followLinks: false)) {
      check();
      add(name(item), item);
    }
    await scanFiles('media');
    await scanFiles('smart-play-settings');
    final packs = Directory('${root.path}/session-packs');
    final kind = await FileSystemEntity.type(packs.path, followLinks: false);
    if (kind != FileSystemEntityType.notFound) {
      if (kind != FileSystemEntityType.directory) _changed();
      await for (final pack in packs.list(followLinks: false)) {
        check();
        final id = name(pack);
        if (!_packId.hasMatch(id)) continue;
        if (pack is! Directory) _changed();
        final prefix = 'session-packs/$id';
        await scanFiles(prefix);
        await scanFiles('$prefix/artwork');
        await scanFiles('$prefix/media');
      }
    }
    return paths..sort();
  }
}

final class _SnapshotDigest implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
