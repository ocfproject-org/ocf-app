// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'native_backup_archive.dart';
import 'native_backup_files.dart';
import 'native_backup_inventory.dart';
import 'native_backup_plan.dart';
import 'native_backup_record_patch.dart';
import 'native_backup_review.dart';
import 'native_backup_takes.dart';
import 'personal_takes.dart';
import 'portable_store_access.dart';
import 'web_backup_store.dart';

/// Binds a review to an exact staged archive and destination. This layer
/// handles validated record semantics, not UI or lifecycle. Until all app
/// storage consumers honor the gate, use this only with a disposable root
/// or when the caller can guarantee the other consumers are idle. The private stage is caller-owned.
final class NativeBackupRestore {
  NativeBackupRestore._(
    this._stage,
    this._inventory,
    this._root,
    this._plan,
    this.takes,
    this._web,
    this.unresolvedMedia,
    this.sessions,
    this._probe,
  );

  final Directory _stage, _root;
  final NativeBackupInventory _inventory;
  final NativeBackupPlan _plan;
  final TakeRestoreReview takes;
  final NativeWebRestoreReview? _web;
  final Set<String> unresolvedMedia;
  final int sessions;
  final BackupAudioProbe _probe;

  List<BackupRestoreGroup> get groups => _plan.groups;
  ImportCounts? get websiteCounts => _web?.counts;

  static Future<NativeBackupRestore> review({
    required Directory stage,
    required NativeBackupInventory inventory,
    required Directory target,
    BackupAudioProbe inspectAudio = probeBackupAudio,
    bool Function()? cancelled,
  }) async {
    _check(cancelled);
    await inventory.verifyStage(stage, checkCancelled: () => _check(cancelled));
    _check(cancelled);
    final plan = await NativeBackupPlan.prepare(
      inventory: inventory,
      target: target,
    );
    final semantic = await reviewNativeBackup(
      stage: stage,
      inventory: inventory,
      destinationTakes: PersonalTakeIndex(target),
      inspectAudio: (path) async {
        _check(cancelled);
        return inspectAudio(path);
      },
    );
    final web =
        inventory.entries.containsKey(
          NativeBackupRecord.websiteLibrary.fileName,
        )
        ? await WebBackupStore(target)
              .reviewNativeRestore(await WebBackupStore(stage).load())
        : null;
    _check(cancelled);
    await plan.verifyCurrent(target);
    return NativeBackupRestore._(
      stage,
      inventory,
      target,
      plan,
      semantic.takes,
      web,
      semantic.unresolvedMedia,
      semantic.sessions,
      inspectAudio,
    );
  }

  Future<({int files, int takes, ImportCounts? website})> apply({
    bool Function()? cancelled,
    Future<int> Function()? availableBytes,
  }) => PortableStoreAccess.exclusive(
    _root,
    () => _apply(cancelled, availableBytes),
  );

  Future<({int files, int takes, ImportCounts? website})> _apply(
    bool Function()? cancelled,
    Future<int> Function()? availableBytes,
  ) async {
    _check(cancelled);
    // The reviewed stage is not a second source of mutable user records.
    await _inventory.verifyStage(
      _stage,
      checkCancelled: () => _check(cancelled),
    );
    _check(cancelled);
    await _plan.verifyCurrent(_root);
    final patches = <NativeBackupRecordPatch>[];
    if (takes.expected.isNotEmpty) {
      final patch = await PersonalTakeIndex(_root).prepareNativePatch(
        additions: takes.additions,
        expected: takes.expected,
        stagedMedia: _stage,
      );
      if (patch != null) patches.add(patch);
    }
    if (_web case final web?) {
      final patch = await WebBackupStore(_root).prepareNativePatch(web);
      if (patch != null) patches.add(patch);
    }
    final refs = takes.additions.values.map((take) => take.audio).toSet();
    final files = await NativeBackupFiles.installReviewed(
      stage: _stage,
      target: _root,
      plan: _plan,
      recordPatches: patches,
      verifyInstalledRecords: (root) async {
        for (final key in refs) {
          _check(cancelled);
          final item = await verifyTakeMedia(root, key);
          final measured = await _probe('${root.path}/media/$key');
          if (!measured.isFinite ||
              measured <= 0 ||
              (item.seconds - measured).abs() > .025) {
            throw const FormatException('Restored narration did not verify.');
          }
        }
      },
      cancelled: cancelled,
      availableBytes: availableBytes,
    );
    return (
      files: files,
      takes: takes.additions.length,
      website: websiteCounts,
    );
  }

  static void _check(bool Function()? cancelled) {
    if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
  }
}
