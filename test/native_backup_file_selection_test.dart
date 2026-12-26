// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_selection.dart';

void main() {
  final session = '${'a' * 64}.flac';
  final voice = '${'b' * 64}.wav';
  final unrelated = '${'c' * 64}.wav';
  final pack = 'session-packs/${'d' * 64}/session.json';
  final available = {
    for (final key in [session, voice, unrelated]) ...[
      'media/$key',
      'media/$key.json',
    ],
    pack,
    'website-library.json',
    'personal-accepted-takes.json',
    'session-timeline.json',
    'saved-mix.json',
    'appearance-v1.txt',
    'private.json',
  };
  Set<String> choose(Set<BackupCategory> selected, [Set<String>? source]) =>
      selectNativeBackupPaths(
        source ?? available,
        selected,
        sessionMedia: {session, voice},
        voiceMedia: {voice},
      );

  test(
    'saved sessions carry dependencies once, without audio or working-state spill',
    () {
      final paths = choose({BackupCategory.sessions, BackupCategory.voice});
      expect(
        paths,
        unorderedEquals([
          'media/$session',
          'media/$session.json',
          'media/$voice',
          'media/$voice.json',
          pack,
          'personal-accepted-takes.json',
          'website-library.json', // Projected saved-timeline favorites only.
        ]),
      );
    },
  );

  test('saved sessions include projected favorites, not working mix or routine', () {
    final paths = choose({BackupCategory.sessions});
    expect(paths, contains(pack));
    expect(paths, isNot(contains('session-timeline.json')));
    expect(paths, isNot(contains('saved-mix.json')));
    expect(paths, contains('website-library.json'));
    expect(paths, isNot(contains('personal-accepted-takes.json')));
  });

  test('voice-only keeps voice pairs, not settings or session drafts', () {
    expect(
      choose({BackupCategory.voice}),
      unorderedEquals([
        'media/$voice',
        'media/$voice.json',
        'personal-accepted-takes.json',
      ]),
    );
    expect(
      choose({
        BackupCategory.voice,
      }, {...available}..remove('media/$voice.json')),
      unorderedEquals(['personal-accepted-takes.json']),
    );
  });

  test('learned and affirmations need only the projected aggregate record', () {
    expect(
      choose({BackupCategory.learned, BackupCategory.affirmations}),
      unorderedEquals(['website-library.json']),
    );
    expect(choose({}), isEmpty);
  });
}
