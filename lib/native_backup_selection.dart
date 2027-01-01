// SPDX-License-Identifier: Apache-2.0
import 'native_backup_inventory.dart';
import 'web_backup.dart';
import 'audio_sources/source_backup_payload.dart';

enum BackupCategory {
  voice,
  affirmations,
  learned,
  sessions,
  settings,
  reminders,
}

/// Selecting all portable categories must mean the same as a full backup,
/// not six filtered shares that discard routine links and working data.
bool selectsFullPortableBackup(Set<BackupCategory>? selected) =>
    selected == null || selected.containsAll(BackupCategory.values);

/// The native website-library record aggregates several unrelated data sets.
/// Keep the legacy wire shape, but carry only categories chosen for restore
/// or export. Empty lists are intentional absence, not deletion instructions.
JsonObject selectBackupLibrary(
  JsonObject source,
  Set<BackupCategory> selected,
) {
  WebBackup.fromNativeLibrary(source);
  if (selectsFullPortableBackup(selected)) {
    return {...source}..remove('nativePracticeConsent');
  }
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
    // My Morning is a separate routine, not an affirmation collection.
    'routine': <Object?>[],
    if (includes(BackupCategory.sessions) &&
        source.containsKey('nativeTimelineFavorites'))
      'nativeTimelineFavorites': source['nativeTimelineFavorites'],
    if (includes(BackupCategory.sessions) &&
        source.containsKey('nativeQuickPlayFavorites'))
      'nativeQuickPlayFavorites': source['nativeQuickPlayFavorites'],
    'site': settings ? source['site'] : null,
    'smart': settings ? source['smart'] : null,
    if (learned)
      for (final key in [
        'nativeLearned',
        'nativePracticeEvents',
        'nativePersonalLearned',
      ])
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
  if (selectsFullPortableBackup(selected)) {
    return Set.unmodifiable(
      available.where(
        (path) => NativeBackupInventory.maxFileSize(path) != null,
      ),
    );
  }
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
      // The working draft and current mix belong to a full-device backup.
      'saved-mix.json' || 'session-timeline.json' => false,
      'reminder-setup-v1.json' => selected.contains(BackupCategory.reminders),
      SourceBackupPayload.archivePath ||
      'appearance-v1.txt' ||
      'welcome-v1-dismissed' => selected.contains(BackupCategory.settings),
      'website-library.json' => selected.any(
        (item) =>
            item == BackupCategory.learned ||
            item == BackupCategory.affirmations ||
            item == BackupCategory.settings ||
            item == BackupCategory.sessions,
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
