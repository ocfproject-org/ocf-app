// SPDX-License-Identifier: Apache-2.0
import 'web_backup.dart';

enum BackupCategory { voice, affirmations, learned, sessions, settings }

/// The native website-library record aggregates several unrelated data sets.
/// Keep the legacy wire shape, but carry only categories chosen for restore
/// or export. Empty lists are intentional absence, not deletion instructions.
JsonObject selectBackupLibrary(JsonObject source, Set<BackupCategory> selected) {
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
    if (includes(BackupCategory.sessions) && source.containsKey('nativeMorningPins'))
      'nativeMorningPins': source['nativeMorningPins'],
    if (learned)
      for (final key in ['nativeLearned', 'nativePracticeEvents'])
        if (source.containsKey(key)) key: source[key],
  };
  // The local opt-in token never belongs in a selective export or restore.
  WebBackup.fromNativeLibrary(value);
  return value;
}
