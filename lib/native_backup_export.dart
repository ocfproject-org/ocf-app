// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'native_backup_archive.dart';
import 'native_backup_review.dart';
import 'native_backup_selection.dart';
import 'native_backup_snapshot.dart';
import 'personal_takes.dart';
import 'reminder_backup_payload.dart';

enum BackupExportPhase { capturing, writing, verifying, reviewing }

enum BackupPortableSetting { appearance, smartPlay, website, welcome }

typedef BackupExportProgress = ({
  BackupExportPhase phase,
  int completed,
  int total,
});

/// Filename-safe local capture time, independent of when Save As is opened.
String nativeBackupFilename(DateTime capturedAt, {required bool selective}) {
  final timestamp = capturedAt
      .toLocal()
      .toIso8601String()
      .split('.')
      .first
      .replaceFirst('T', '_')
      .replaceAll(':', '-');
  final prefix = selective ? 'OCF-selected-backup' : 'OCF-backup';
  return '$prefix-$timestamp.ocfbackup';
}

/// A verified private artifact, not a saved user document. The caller owns the
/// lifetime and must dispose it after the external save succeeds or is cancelled.
final class PreparedNativeBackup {
  PreparedNativeBackup._(
    this._workspace,
    this.file,
    this.bytes,
    this.sha256Hex,
    this.capturedAt,
    this.sessions,
    this.reusableTakes,
    this.unresolvedMedia,
    this.settings,
  );

  final Directory _workspace;
  final File file;
  final int bytes;
  final String sha256Hex;
  final DateTime capturedAt;
  final int sessions;
  final int reusableTakes;
  final int unresolvedMedia;
  final Set<BackupPortableSetting> settings;

  Future<void> dispose() async {
    if (await _workspace.exists()) await _workspace.delete(recursive: true);
  }
}

/// Prepares a local export without touching any external destination. Capture
/// leases the live stores only while copying; later work uses private bytes.
Future<PreparedNativeBackup> prepareNativeBackup({
  required Directory source,
  required Directory workParent,
  DateTime? capturedAt,
  bool Function()? cancelled,
  void Function(BackupExportPhase)? onPhase,
  void Function(BackupExportProgress)? onProgress,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  Set<BackupCategory>? categories,
  int? maxStagedBytes,
  Future<ReminderBackupPayload?> Function()? captureReminders,
}) async {
  void check() {
    if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
  }

  var phase = BackupExportPhase.capturing;
  var lastReport = -1;
  final pace = Stopwatch()..start();
  void begin(BackupExportPhase next) {
    phase = next;
    lastReport = -1;
    onPhase?.call(next);
    onProgress?.call((phase: next, completed: 0, total: 0));
    check();
  }

  void report(int completed, int total) {
    if (completed == 0 ||
        completed == total ||
        pace.elapsedMilliseconds - lastReport >= 150) {
      lastReport = pace.elapsedMilliseconds;
      onProgress?.call((phase: phase, completed: completed, total: total));
    }
  }

  check();
  capturedAt ??= DateTime.now();
  final work = await workParent.createTemp('ocf-backup-export-');
  try {
    begin(BackupExportPhase.capturing);
    final captured = await NativeBackupSnapshot.capture(
      source: source,
      workParent: work,
      cancelled: cancelled,
      categories: categories,
      maxStagedBytes: maxStagedBytes,
      captureReminders: captureReminders,
      onProgress: onProgress == null ? null : report,
    );
    begin(BackupExportPhase.writing);
    final archive = await NativeBackupArchive.write(
      payload: captured.stage,
      inventory: captured.inventory,
      workParent: work,
      cancelled: cancelled,
      onProgress: onProgress == null ? null : report,
    );
    begin(BackupExportPhase.verifying);
    final checked = await NativeBackupArchive.verifyWritten(
      archive: archive,
      expected: captured.inventory,
      workParent: work,
      cancelled: cancelled,
      onProgress: onProgress == null ? null : report,
    );
    begin(BackupExportPhase.reviewing);
    // Every byte of the archive matched the bytes captured in this owned stage.
    // Review the snapshot directly rather than extracting another whole copy.
    final durations = <(String, String), double>{};
    final rootLength = captured.stage.path.length;
    final review = await reviewNativeBackup(
      stage: captured.stage,
      inventory: captured.inventory,
      destinationTakes: PersonalTakeIndex(captured.stage),
      onAudioProgress: onProgress == null ? null : report,
      inspectAudio: (path) async {
        check();
        final relative = path.substring(rootLength + 1).replaceAll('\\', '/');
        final record = captured.inventory.entries[relative];
        final extension = relative.substring(relative.lastIndexOf('.') + 1);
        final key = record == null ? null : (record.hash, extension);
        if (key != null) {
          final cached = durations[key];
          if (cached != null) return cached;
        }
        final duration = await inspectAudio(path);
        if (key != null) durations[key] = duration;
        check();
        return duration;
      },
    );
    check();
    final paths = captured.inventory.entries.keys;
    final settings = <BackupPortableSetting>{
      if (paths.contains('appearance-v1.txt')) BackupPortableSetting.appearance,
      if (paths.contains('welcome-v1-dismissed')) BackupPortableSetting.welcome,
      if (paths.any((path) => path.startsWith('smart-play-settings/')))
        BackupPortableSetting.smartPlay,
    };
    if (paths.contains('website-library.json')) {
      final library = jsonDecode(
        await File('${captured.stage.path}/website-library.json')
            .readAsString(),
      );
      if (library is Map) {
        if (library['site'] != null)
          settings.add(BackupPortableSetting.website);
        if (library['smart'] != null)
          settings.add(BackupPortableSetting.smartPlay);
      }
    }
    await captured.stage.delete(recursive: true);
    check();
    return PreparedNativeBackup._(
      work,
      archive,
      checked.bytes,
      checked.sha256Hex,
      capturedAt,
      review.sessions,
      review.takes.unchanged,
      review.unresolvedMedia.length,
      Set.unmodifiable(settings),
    );
  } catch (_) {
    await work.delete(recursive: true);
    rethrow;
  }
}
