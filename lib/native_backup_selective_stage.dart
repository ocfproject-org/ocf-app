// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'native_backup_archive.dart';
import 'native_backup_inventory.dart';
import 'native_backup_selection.dart';
import 'personal_takes.dart';
import 'session_pack.dart';

/// Which verification pass consumes the reported archive bytes.
enum SelectiveBackupPhase { checkingBackup, preparingSelectedItems }

/// Even a completed pass is not a restore or confirmation to apply.
typedef SelectiveBackupProgress = ({
  SelectiveBackupPhase phase,
  NativeBackupReadProgress scan,
});

typedef SelectiveBackupStage = ({
  Directory stage,
  NativeBackupInventory inventory,
});

/// Stages only the selected files. The result still needs semantic review
/// and category projection before restore. No live data is read or written.
/// For legacy archives, dependency metadata can follow its recording bytes,
/// so this file-based route verifies a metadata-only stage before reopening.
Future<SelectiveBackupStage> stageSelectedBackupFile({
  required File archive,
  required Directory workParent,
  required Set<BackupCategory> categories,
  int? maxStagedBytes,
  bool Function()? cancelled,
  void Function(SelectiveBackupProgress)? onProgress,
}) async {
  final selected = Set<BackupCategory>.unmodifiable(categories);
  if (selected.isEmpty)
    throw ArgumentError('Select at least one backup category.');
  final needsVoice = selected.contains(BackupCategory.voice);
  final needsSessions = selected.contains(BackupCategory.sessions);
  Set<String> paths(
    NativeBackupInventory inventory, {
    Set<String> sessionMedia = const {},
    Set<String> voiceMedia = const {},
  }) => selectNativeBackupPaths(
    inventory.entries.keys.toSet(),
    selected,
    sessionMedia: sessionMedia,
    voiceMedia: voiceMedia,
  );
  void Function(NativeBackupReadProgress)? progressFor(
    SelectiveBackupPhase phase,
  ) {
    final report = onProgress;
    if (report == null) return null;
    return (scan) => report((phase: phase, scan: scan));
  }

  if (!needsVoice && !needsSessions) {
    return NativeBackupArchive.read(
      archive: archive,
      workParent: workParent,
      selectPaths: paths,
      maxStagedBytes: maxStagedBytes,
      cancelled: cancelled,
      onProgress: progressFor(SelectiveBackupPhase.checkingBackup),
    );
  }

  late NativeBackupInventory source;
  final metadata = await NativeBackupArchive.read(
    archive: archive,
    workParent: workParent,
    cancelled: cancelled,
    maxStagedBytes: maxStagedBytes,
    onProgress: progressFor(SelectiveBackupPhase.checkingBackup),
    // These are bounded metadata records only, never audio or art bytes.
    selectPaths: (inventory) {
      source = inventory;
      return {
        for (final path in inventory.entries.keys)
          if ((needsVoice && path == 'personal-accepted-takes.json') ||
              (needsSessions &&
                  path.startsWith('session-packs/') &&
                  path.endsWith('/session.json')))
            path,
      };
    },
  );
  late Set<String> chosen;
  try {
    void checkCancel() {
      if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
    }

    checkCancel();
    final voice = needsVoice
        ? (await PersonalTakeIndex(metadata.stage).read()).values.toSet()
        : <String>{};
    final sessions = <String>{};
    for (final path in metadata.inventory.entries.keys) {
      checkCancel();
      if (!path.startsWith('session-packs/')) continue;
      final json = jsonDecode(
        await File('${metadata.stage.path}/$path').readAsString(),
      );
      if (json is! Map<String, Object?>) {
        throw const FormatException('Invalid backup session metadata.');
      }
      final recipe = PackRecipe.decode(json);
      sessions.addAll(
        recipe.media
            .map((item) => item.key)
            .where((key) => !recipe.included.contains(key)),
      );
    }
    chosen = paths(source, sessionMedia: sessions, voiceMedia: voice);
  } finally {
    await metadata.stage.delete(recursive: true);
  }
  return NativeBackupArchive.read(
    archive: archive,
    workParent: workParent,
    cancelled: cancelled,
    maxStagedBytes: maxStagedBytes,
    onProgress: progressFor(SelectiveBackupPhase.preparingSelectedItems),
    selectPaths: (inventory) {
      final before = source.entries;
      final after = inventory.entries;
      if (before.length != after.length ||
          before.entries.any((row) => after[row.key] != row.value)) {
        throw const FormatException(
          'The backup changed between reads. Try again.',
        );
      }
      return chosen;
    },
  );
}
