// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'locale fixture changes text only and preserves duplicate translations',
    () {
      const PracticeCatalog base = (
        categories: {'calm': 'Calm'},
        lines: [
          {'id': 'public:a', 'text': 'Original A', 'category': 'calm'},
          {
            'id': 'public:b',
            'text': 'Original B',
            'category': 'calm',
            'archived': true,
          },
        ],
      );
      final localized = projectPracticeAffirmationLocale(base, {
        'schema': 1,
        'locale': 'es',
        'entries': {'public:b': 'Calma.', 'public:a': 'Calma.'},
      }, localeTag: 'es');
      expect(localized.lines.map((row) => row['id']), ['public:a', 'public:b']);
      expect(localized.lines.map((row) => row['text']), ['Calma.', 'Calma.']);
      expect(localized.lines.last['archived'], isTrue);
      expect(localized.categories, same(base.categories));
      expect(base.lines.map((row) => row['text']), [
        'Original A',
        'Original B',
      ]);
      final library = <String, Object?>{
        'favorites': ['public:b', 'local:c', 'public:a'],
        'custom': [
          {'id': 'local:c', 'text': 'My own words', 'category': 'calm'},
        ],
      };
      expect(
        morningAffirmationScript(library, localized),
        'Calma.\n\nCalma.\n\nMy own words',
      );
      expect(
        morningAffirmationScript(library, base),
        'Original A\n\nOriginal B\n\nMy own words',
      );
    },
  );

  test('wrong locale, omitted IDs and blank wording fail closed', () {
    const PracticeCatalog base = (
      categories: {},
      lines: [
        {'id': 'public:a', 'text': 'Original'},
      ],
    );
    for (final draft in <JsonObject>[
      {
        'schema': 1,
        'locale': 'pt-BR',
        'entries': {'public:a': 'Texto'},
      },
      {
        'schema': 1,
        'locale': 'es',
        'entries': {'public:other': 'Texto'},
      },
      {
        'schema': 1,
        'locale': 'es',
        'entries': {'public:a': '  '},
      },
      {'schema': 1, 'locale': 'es', 'entries': {}},
    ]) {
      expect(
        () => projectPracticeAffirmationLocale(base, draft, localeTag: 'es'),
        throwsFormatException,
      );
    }
  });

  final draftDirectory = Platform.environment['OCF_AFFIRMATION_DRAFT_FIXTURES'];
  for (final tag in ['es', 'pt-BR']) {
    test(
      'complete $tag draft projects onto the bundled catalog',
      () async {
        final canonical = await loadPracticeCatalog();
        final draft = jsonDecode(
          await File('$draftDirectory/$tag.json').readAsString(),
        ) as JsonObject;
        final projected = projectPracticeAffirmationLocale(
          canonical,
          draft,
          localeTag: tag,
        );
        expect(projected.lines, hasLength(canonical.lines.length));
        expect(
          projected.lines.map((row) => row['id']),
          canonical.lines.map((row) => row['id']),
        );
        for (var i = 0; i < canonical.lines.length; i++) {
          expect(
            {...projected.lines[i]}..remove('text'),
            {...canonical.lines[i]}..remove('text'),
          );
        }
        final lines = projected.lines.map((row) => row['text']).toList();
        expect(lines.toSet().length, lessThan(lines.length));
      },
      skip: draftDirectory == null
          ? 'Supply the pinned public website draft files.'
          : false,
    );
  }
}
