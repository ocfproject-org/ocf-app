// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/cue_prose_locales.dart';

void main() {
  final raw = File('assets/catalog/function-guides.json').readAsStringSync();
  final base = CueProseLocales.english(raw);
  const less = 'OCF-CMD-BOD-010-FOOD-LESS';
  Map<String, dynamic> readDraft(String tag) => jsonDecode(
    File('assets/catalog/function-locales-draft/cue-prose-$tag.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  Map<String, dynamic> fixture(String tag) => {
    ...readDraft(tag),
    'status': 'reviewed',
    'reviewed_by': 'Test fixture only, not an actual review',
    'reviewed_on': '2026-12-07',
  };

  test(
    'rejects drafts and never changes English when no approved pack exists',
    () {
      for (final tag in ['es', 'pt-BR']) {
        expect(base.resolve(less, tag), isNull);
        expect(
          () => base.withReviewed(tag, jsonEncode(readDraft(tag))),
          throwsFormatException,
        );
      }
      expect(
        File('pubspec.yaml').readAsStringSync(),
        isNot(contains('cue-locales-reviewed')),
      );
    },
  );

  test('hypothetical reviewed prose supports Spanish region fallback and Brazilian Portuguese', () {
    final seeded = base
        .withReviewed('es', jsonEncode(fixture('es')))
        .withReviewed('pt-BR', jsonEncode(fixture('pt-BR')));
    final es = seeded.resolve(less, 'es-MX')!;
    final pt = seeded.resolve(less, 'pt-BR')!;
    expect(seeded.resolveWithLocale(less, 'es-MX'), (text: es, locale: 'es'));
    expect(seeded.resolveWithLocale(less, 'pt-BR'), (text: pt, locale: 'pt-BR'));
    expect(seeded.resolveWithLocale(less, 'pt-PT'), isNull);
    expect(es.usage, contains('Plus Food Less'));
    expect(pt.usage, contains('Plus Food Less'));
    expect(es.steps, hasLength(4));
    expect(pt.steps, hasLength(4));
    expect(es.steps, isNot(pt.steps));
    expect(seeded.resolve(less, 'pt-PT'), isNull);
    expect(seeded.resolve(less, 'en-US'), isNull);
  });

  test('rejects stale hashes, missing text and changed embedded cues', () {
    final stale = fixture('es')..['guide_sha256'] = '0' * 64;
    expect(
      () => base.withReviewed('es', jsonEncode(stale)),
      throwsFormatException,
    );
    final changed = fixture('es');
    final row = (changed['commands'] as List).singleWhere(
      (r) => r['command_id'] == less,
    );
    row['text']['usage']['translation'] = 'Un modo distinto';
    expect(
      () => base.withReviewed('es', jsonEncode(changed)),
      throwsFormatException,
    );
    final incomplete = fixture('es');
    (incomplete['commands'] as List).removeLast();
    expect(
      () => base.withReviewed('es', jsonEncode(incomplete)),
      throwsFormatException,
    );
  });
}
