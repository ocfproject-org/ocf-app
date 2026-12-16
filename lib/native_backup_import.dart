// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'native_backup_archive.dart';
import 'native_backup_inventory.dart';
import 'native_backup_plan.dart';
import 'native_backup_ready_receipt.dart';
import 'native_backup_restore.dart';
import 'native_backup_review.dart';
import 'native_backup_selection.dart';
import 'native_backup_selective_stage.dart';
import 'portable_store_access.dart';
import 'web_backup_store.dart';

/// Owns only the decoded staging folder. Reviewing or dismissing the offer
/// never mutates the picked document or the installed data.
final class PreparedNativeRestore {
  PreparedNativeRestore._(
    this._stage,
    this._inventory,
    this._restore, [
    this._receipt,
  ]);

  final Directory _stage;
  final NativeBackupInventory _inventory;
  NativeBackupReadyReceipt? _receipt;
  final NativeBackupRestore _restore;
  bool _running = false;
  bool _applied = false;
  bool _disposed = false;

  int get sessions => _restore.sessions;
  int get reusableTakes => _restore.takes.additions.length;
  int get conflictingTakes => _restore.takes.conflicts.length;
  int get unresolvedMedia => _restore.unresolvedMedia.length;
  List<BackupRestoreGroup> get groups => _restore.groups;
  ImportCounts? get websiteCounts => _restore.websiteCounts;

  Future<({int files, int takes, ImportCounts? website})> apply({
    bool Function()? cancelled,
    Future<int> Function()? availableBytes,
  }) async {
    if (_running) throw const PortableStoreBusy();
    if (_applied || _disposed) {
      throw const FormatException(
        'Open the backup again to review a new restore.',
      );
    }
    _running = true;
    try {
      final result = await _restore.apply(
        cancelled: cancelled,
        availableBytes: availableBytes,
      );
      _applied = true;
      return result;
    } finally {
      _running = false;
    }
  }

  /// Persists the reviewed stage, not consent or the reviewed target state.
  Future<void> retainForReopen(NativeBackupReadyReceipt receipt) async {
    if (_running || _disposed || _applied || _receipt != null) {
      throw const PortableStoreBusy();
    }
    _running = true;
    try {
      await receipt.publish(stage: _stage, inventory: _inventory);
      _receipt = receipt;
    } finally {
      _running = false;
    }
  }

  /// Ordinary app shutdown must not remove a deliberately retained stage.
  Future<void> release() async {
    if (_running) throw const PortableStoreBusy();
    if (_receipt == null) return dispose();
    _disposed = true;
  }

  /// Explicit discard or completed apply cleanup. Retire the pointer first:
  /// a crash may leave a private orphan, never a live pointer to deleted data.
  Future<void> dispose() async {
    if (_running) throw const PortableStoreBusy();
    _running = true;
    try {
      await _receipt?.retire(stage: _stage);
      _receipt = null;
      _disposed = true;
      if (await _stage.exists()) await _stage.delete(recursive: true);
    } finally {
      _running = false;
    }
  }
}

Future<PreparedNativeRestore> prepareNativeRestore({
  required File archive,
  required Directory target,
  required Directory workParent,
  bool Function()? cancelled,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  void Function(NativeBackupReadProgress)? onArchiveProgress,
  Future<void> Function(Directory)? onStage,
}) async {
  final extracted = await NativeBackupArchive.read(
    archive: archive,
    workParent: workParent,
    cancelled: cancelled,
    onProgress: onArchiveProgress,
    onStage: onStage,
  );
  return _reviewExtracted(
    extracted.stage,
    inventory: extracted.inventory,
    target: target,
    inspectAudio: inspectAudio,
    cancelled: cancelled,
  );
}

/// Prepare an additive review of a file-backed category selection. Preserve
/// the usual conflict and transaction behavior; this never applies it.
Future<PreparedNativeRestore> prepareSelectedNativeRestore({
  required File archive,
  required Directory target,
  required Directory workParent,
  required Set<BackupCategory> categories,
  int? maxStagedBytes,
  bool Function()? cancelled,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  void Function(SelectiveBackupProgress)? onArchiveProgress,
  Future<void> Function(Directory)? onStage,
  Future<void> Function()? onMetadataRetired,
}) async {
  final selected = Set<BackupCategory>.unmodifiable(categories);
  final extracted = await stageSelectedBackupFile(
    archive: archive,
    workParent: workParent,
    categories: selected,
    maxStagedBytes: maxStagedBytes,
    cancelled: cancelled,
    onProgress: onArchiveProgress,
    onStage: onStage,
    onMetadataRetired: onMetadataRetired,
  );
  return _reviewSelected(
    extracted,
    selected: selected,
    target: target,
    maxStagedBytes: maxStagedBytes,
    cancelled: cancelled,
    inspectAudio: inspectAudio,
  );
}

/// Prepare a selective review through a reopenable provider. As with the
/// file-backed route, verified bytes are not permission to apply anything.
Future<PreparedNativeRestore> prepareSelectedNativeRestoreForward({
  required SelectiveBackupReadSession withReader,
  required Directory target,
  required Directory workParent,
  required Set<BackupCategory> categories,
  int? maxStagedBytes,
  bool Function()? cancelled,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  void Function(SelectiveBackupProgress)? onArchiveProgress,
  Future<void> Function(Directory)? onStage,
  Future<void> Function()? onMetadataRetired,
}) async {
  final selected = Set<BackupCategory>.unmodifiable(categories);
  final extracted = await stageSelectedBackupForward(
    withReader: withReader,
    workParent: workParent,
    categories: selected,
    maxStagedBytes: maxStagedBytes,
    cancelled: cancelled,
    onProgress: onArchiveProgress,
    onStage: onStage,
    onMetadataRetired: onMetadataRetired,
  );
  return _reviewSelected(
    extracted,
    selected: selected,
    target: target,
    maxStagedBytes: maxStagedBytes,
    cancelled: cancelled,
    inspectAudio: inspectAudio,
  );
}

Future<PreparedNativeRestore> _reviewSelected(
  SelectiveBackupStage extracted, {
  required Set<BackupCategory> selected,
  required Directory target,
  required int? maxStagedBytes,
  required bool Function()? cancelled,
  required BackupAudioProbe inspectAudio,
}) async {
  NativeBackupInventory inventory;
  try {
    inventory = extracted.inventory;
    const record = 'website-library.json';
    if (inventory.entries.containsKey(record)) {
      // The full record is first hash-verified against the source archive.
      // Only the chosen fields are then retained in our private review stage.
      if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
      final state = await WebBackupStore(extracted.stage).load();
      final bytes = utf8.encode(
        jsonEncode(selectBackupLibrary(state, selected)),
      );
      final length = bytes.length;
      if (maxStagedBytes != null &&
          inventory.entries.values.fold(0, (sum, row) => sum + row.size) -
                  inventory.entries[record]!.size +
                  length >
              maxStagedBytes) {
        throw const FormatException(
          'The selected backup files exceed the staging limit.',
        );
      }
      final digest = sha256.convert(bytes).toString();
      inventory = NativeBackupInventory.decode(
        utf8.encode(
          jsonEncode({
            'format': 'ocf-native-backup',
            'version': 1,
            'files': [
              for (final row in inventory.entries.entries)
                {
                  'path': row.key,
                  'bytes': row.key == record ? length : row.value.size,
                  'sha256': row.key == record ? digest : row.value.hash,
                },
            ],
          }),
        ),
      );
      await File('${extracted.stage.path}/$record')
          .writeAsBytes(bytes, flush: true);
    }
  } catch (_) {
    await extracted.stage.delete(recursive: true);
    rethrow;
  }
  return _reviewExtracted(
    extracted.stage,
    inventory: inventory,
    target: target,
    inspectAudio: inspectAudio,
    cancelled: cancelled,
  );
}

/// Prepare the same explicit restore review from a provider stream. The
/// caller keeps and closes its own read-only handle.
Future<PreparedNativeRestore> prepareNativeRestoreForward({
  required Future<Uint8List> Function(int maximum) readNext,
  required Directory target,
  required Directory workParent,
  int? maxStagedBytes,
  bool Function()? cancelled,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  void Function(NativeBackupReadProgress)? onArchiveProgress,
  Future<void> Function(Directory)? onStage,
}) async {
  final extracted = await NativeBackupArchive.readForward(
    readNext: readNext,
    workParent: workParent,
    maxStagedBytes: maxStagedBytes,
    cancelled: cancelled,
    onProgress: onArchiveProgress,
    onStage: onStage,
  );
  return _reviewExtracted(
    extracted.stage,
    inventory: extracted.inventory,
    target: target,
    inspectAudio: inspectAudio,
    cancelled: cancelled,
  );
}

Future<PreparedNativeRestore> _reviewExtracted(
  Directory stage, {
  required NativeBackupInventory inventory,
  required Directory target,
  required BackupAudioProbe inspectAudio,
  bool Function()? cancelled,
}) async {
  try {
    final restore = await NativeBackupRestore.review(
      stage: stage,
      inventory: inventory,
      target: target,
      inspectAudio: inspectAudio,
      cancelled: cancelled,
    );
    return PreparedNativeRestore._(stage, inventory, restore);
  } catch (_) {
    await stage.delete(recursive: true);
    rethrow;
  }
}

/// Rehashes the staged bytes and calculates conflicts against the live target.
/// Never applies and never discards a retained stage on review failure.
Future<PreparedNativeRestore?> reopenNativeRestore({
  required NativeBackupReadyReceipt receipt,
  required Directory target,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  bool Function()? cancelled,
}) async {
  final saved = await receipt.read();
  if (saved == null) return null;
  final restore = await NativeBackupRestore.review(
    stage: saved.stage,
    inventory: saved.inventory,
    target: target,
    inspectAudio: inspectAudio,
    cancelled: cancelled,
  );
  return PreparedNativeRestore._(
    saved.stage,
    saved.inventory,
    restore,
    receipt,
  );
}
