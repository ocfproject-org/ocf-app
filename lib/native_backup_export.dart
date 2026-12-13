// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_archive.dart';
import 'native_backup_review.dart';
import 'native_backup_selection.dart';
import 'native_backup_snapshot.dart';
import 'personal_takes.dart';
import 'reminder_backup_payload.dart';

enum BackupExportPhase { capturing, writing, verifying }

/// A verified private artifact, not a saved user document. The caller owns the
/// lifetime and must dispose it after the external save succeeds or is cancelled.
final class PreparedNativeBackup {
  PreparedNativeBackup._(
    this._workspace,
    this.file,
    this.bytes,
    this.sha256Hex,
    this.sessions,
    this.reusableTakes,
    this.unresolvedMedia,
  );

  final Directory _workspace;
  final File file;
  final int bytes;
  final String sha256Hex;
  final int sessions;
  final int reusableTakes;
  final int unresolvedMedia;

  Future<void> dispose() async {
    if (await _workspace.exists()) await _workspace.delete(recursive: true);
  }
}

/// Prepares a local export without touching any external destination. Capture
/// leases the live stores only while copying; later work uses private bytes.
Future<PreparedNativeBackup> prepareNativeBackup({
  required Directory source,
  required Directory workParent,
  bool Function()? cancelled,
  void Function(BackupExportPhase)? onPhase,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  Set<BackupCategory>? categories,
  int? maxStagedBytes,
  Future<ReminderBackupPayload?> Function()? captureReminders,
}) async {
  void check() {
    if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
  }

  check();
  final work = await workParent.createTemp('ocf-backup-export-');
  try {
    onPhase?.call(BackupExportPhase.capturing);
    final captured = await NativeBackupSnapshot.capture(
      source: source,
      workParent: work,
      cancelled: cancelled,
      categories: categories,
      maxStagedBytes: maxStagedBytes,
      captureReminders: captureReminders,
    );
    onPhase?.call(BackupExportPhase.writing);
    final archive = await NativeBackupArchive.write(
      payload: captured.stage,
      inventory: captured.inventory,
      workParent: work,
      cancelled: cancelled,
    );
    // Free the first copy before reading the archive back; peak space still
    // includes the original data and two private copies of portable data.
    await captured.stage.delete(recursive: true);
    onPhase?.call(BackupExportPhase.verifying);
    final checked = await NativeBackupArchive.read(
      archive: archive,
      workParent: work,
      cancelled: cancelled,
    );
    final actual = checked.inventory.entries;
    final expected = captured.inventory.entries;
    if (actual.length != expected.length ||
        expected.entries.any((entry) => actual[entry.key] != entry.value)) {
      throw const FormatException(
        'The backup did not match the captured data.',
      );
    }
    check();
    // Compare the accepted-take index with itself, not with a changing live
    // root. This verifies every referenced clip without planning a restore.
    final review = await reviewNativeBackup(
      stage: checked.stage,
      inventory: checked.inventory,
      destinationTakes: PersonalTakeIndex(checked.stage),
      inspectAudio: (path) async {
        check();
        return inspectAudio(path);
      },
    );
    check();
    await checked.stage.delete(recursive: true);
    final bytes = await archive.length();
    final digest = await sha256
        .bind(
          archive.openRead().map((chunk) {
            check();
            return chunk;
          }),
        )
        .first;
    check();
    return PreparedNativeBackup._(
      work,
      archive,
      bytes,
      digest.toString(),
      review.sessions,
      review.takes.unchanged,
      review.unresolvedMedia.length,
    );
  } catch (_) {
    await work.delete(recursive: true);
    rethrow;
  }
}
