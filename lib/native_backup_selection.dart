// SPDX-License-Identifier: Apache-2.0
import 'native_backup_inventory.dart';
import 'web_backup.dart';

enum BackupCategory { voice, affirmations, learned, sessions, settings }

/// The native website-library record aggregates several unrelated data sets.
/// Keep the legacy wire shape, but carry only categories chosen for restore
/// or export. Empty lists are intentional absence, not deletion instructions.
JsonObject selectBackupLibrary(
  JsonObject source,
  Set<BackupCategory> selected,
) {
  WebBackup.fromNativeLibrary(source);
  bool includes(BackupCategory category) => selected.contains(category);
  final affirmations = includes(BackupCategory.affirmations);
  final learned = includes(BackupCategory.learned);
  final settings = includes(BackupCategory.settings);
  final value = <String, Object?>{
    'schema': 1,
    'records': learned ? source['records'] : <Object?>[],
    'flags': learned ? source['flags'] : <Object?>[],
    'custom': affirmations ? source['custom'] : <Object?>[],
    'favorites': affirmations ? source['favorites'] : <Object?>[],
    'routine': affirmations ? source['routine'] : <Object?>[],
    'site': settings ? source['site'] : null,
    'smart': settings ? source['smart'] : null,
    if (affirmations && source.containsKey('nativeMorningAffirmations'))
      'nativeMorningAffirmations': source['nativeMorningAffirmations'],
    if (includes(BackupCategory.sessions) &&
        source.containsKey('nativeMorningPins'))
      'nativeMorningPins': source['nativeMorningPins'],
    if (learned)
      for (final key in ['nativeLearned', 'nativePracticeEvents'])
        if (source.containsKey(key)) key: source[key],
  };
  // The local opt-in token never belongs in a selective export or restore.
  WebBackup.fromNativeLibrary(value);
  return value;
}

/// Plan the allowed portable files before capture or restore. Dependency sets
/// come from validated recipes and the voice index, not filenames or guesses.
Set<String> selectNativeBackupPaths(
  Set<String> available,
  Set<BackupCategory> selected, {
  required Set<String> sessionMedia,
  required Set<String> voiceMedia,
}) {
  final media = <String>{
    if (selected.contains(BackupCategory.sessions)) ...sessionMedia,
    if (selected.contains(BackupCategory.voice)) ...voiceMedia,
  };
  final files = <String>{};
  for (final key in media) {
    final recording = 'media/$key';
    final sidecar = '$recording.json';
    // Externally referenced audio may be absent, but never copy only one side.
    if (NativeBackupInventory.maxFileSize(recording) != null &&
        !recording.endsWith('.json') &&
        available.contains(recording) &&
        available.contains(sidecar)) {
      files.addAll([recording, sidecar]);
    }
  }
  for (final path in available) {
    if (NativeBackupInventory.maxFileSize(path) == null) continue;
    final keep = switch (path) {
      'personal-accepted-takes.json' => selected.contains(BackupCategory.voice),
      'saved-mix.json' ||
      'session-timeline.json' => selected.contains(BackupCategory.sessions),
      'appearance-v1.txt' ||
      'welcome-v1-dismissed' => selected.contains(BackupCategory.settings),
      'website-library.json' => selected.any(
        (item) => item != BackupCategory.voice,
      ),
      _ =>
        (path.startsWith('session-packs/') &&
                selected.contains(BackupCategory.sessions)) ||
            (path.startsWith('smart-play-settings/') &&
                selected.contains(BackupCategory.settings)),
    };
    if (keep) files.add(path);
  }
  return Set.unmodifiable(files);
}
