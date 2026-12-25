// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show LocaleStringAttribute;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/guide_supplement_locales.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/official_function_guide.dart';

void main() {
  final raw = File('assets/catalog/function-guides.json').readAsStringSync();
  final draft = jsonDecode(
    File('assets/catalog/function-locales-draft/guide-supplement-es.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  final rows = (draft['fields'] as List).cast<Map<String, dynamic>>();
  final english = GuideSupplementLocales.english(raw);
  Map<String, dynamic> fixture(String locale) => {
    'schema_version': 1,
    'status': 'reviewed',
    'locale': locale,
    'source_locale': 'en-US',
    'source_commit': draft['source_commit'],
    'guide_sha256': draft['guide_sha256'],
    'worksheet_sha256': List.filled(64, 'a').join(),
    'reviewed_by': 'Synthetic fixture only',
    'reviewed_on': '2026-12-07',
    'fields': {
      for (final row in rows)
        row['address'] as String: 'Fixture: ${row['source']}',
    },
  };

  test('accepts all compiler addresses and only compatible locale parents', () {
    final locales = english
        .withReviewed('es', jsonEncode(fixture('es')))
        .withReviewed('pt-BR', jsonEncode(fixture('pt-BR')));
    expect(locales.resolve('es-MX'), hasLength(264));
    expect(locales.resolveWithLocale('es-MX')?.locale, 'es');
    expect(locales.resolveWithLocale('pt_BR')?.locale, 'pt-BR');
    expect(locales.resolveWithLocale('fr'), isNull);
    expect(locales.resolve('pt_BR'), hasLength(264));
    for (final locale in ['en-US', 'pt', 'pt-PT', 'fr', 'es-@@']) {
      expect(locales.resolve(locale), isEmpty);
    }
    expect(() => locales.resolve('es').clear(), throwsUnsupportedError);
    expect(
      OfficialFunctionGuides.read(
        '$raw ',
        supplementLocales: locales,
      ).supplementLocales,
      isNull,
    );
  });

  test(
    'rejects incomplete, draft, stale or identity-altering packs atomically',
    () {
      final embedded = rows.firstWhere(
        (r) => RegExp(
          r'Plus ',
          caseSensitive: false,
        ).hasMatch(r['source'] as String),
      );
      final modifications = <void Function(Map<String, dynamic>)>[
        (p) => p['status'] = 'translation-draft',
        (p) => p['guide_sha256'] = p['worksheet_sha256'],
        (p) => p['reviewed_on'] = '2026-02-30',
        (p) => p['reviewed_by'] = ' ',
        (p) => p['filename'] = 'anything',
        (p) => (p['fields'] as Map).remove(rows.first['address']),
        (p) => (p['fields'] as Map)[rows.first['address']] = '\u202eInvalid',
        (p) => (p['fields'] as Map)['/chains/0/steps/0/id'] = 'OCF-BOD-010',
        (p) => (p['fields'] as Map)[embedded['address']] =
            (embedded['source'] as String).replaceAll(
              RegExp('plus ', caseSensitive: false),
              'changed ',
            ),
      ];
      for (final modify in modifications) {
        final pack = fixture('es');
        modify(pack);
        expect(
          () => english.withReviewed('es', jsonEncode(pack)),
          throwsFormatException,
        );
      }
      expect(english.resolve('es'), isEmpty);
    },
  );

  for (final (tag, locale) in [
    ('es', const Locale('es')),
    ('pt-BR', const Locale('pt', 'BR')),
  ]) {
    testWidgets(
      '$tag chain displays its text and tags exact Food Less speech',
      (tester) async {
        final locales = english.withReviewed(tag, jsonEncode(fixture(tag)));
        final guides = OfficialFunctionGuides.read(
          raw,
          supplementLocales: locales,
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: [const Locale('en'), locale],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: OfficialFunctionGuidePage(
              content: guides,
              preparationId: 'OCF-FND-000',
              hasRecording: const {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chain = find.text('Fixture: Weight management');
        await tester.scrollUntilVisible(chain, 240);
        await tester.tap(chain);
        await tester.pumpAndSettle();
        final item = find.text('1. Nutricia');
        await tester.scrollUntilVisible(item, 160);
        final subtitle = find.textContaining(
          'Plus Food Less · Fixture:',
          findRichText: true,
        );
        expect(subtitle, findsOneWidget);
        void checkCueSpan(Finder finder) {
          final label = tester
              .getSemantics(finder)
              .getSemanticsData()
              .attributedLabel;
          final tagged = label.attributes
              .whereType<LocaleStringAttribute>()
              .singleWhere(
                (attribute) =>
                    attribute.locale == const Locale('en', 'US') &&
                    label.string.substring(
                          attribute.range.start,
                          attribute.range.end,
                        ) ==
                        'Plus Food Less',
              );
          expect(
            tagged.range.end - tagged.range.start,
            'Plus Food Less'.length,
          );
        }

        checkCueSpan(subtitle);
        final subtitleLabel = tester.getSemantics(subtitle).getSemanticsData().attributedLabel;
        expect(subtitleLabel.attributes.whereType<LocaleStringAttribute>().any(
          (attribute) => attribute.locale == locale &&
            subtitleLabel.string.substring(attribute.range.start, attribute.range.end)
              .startsWith(' · Fixture:'),
        ), isTrue, reason: 'reviewed reason uses its own source locale');
        await tester.tap(item);
        await tester.pumpAndSettle();
        final less = find.text('Plus Food Less');
        final more = find.text('Plus Food More');
        expect(less, findsOneWidget);
        expect(more, findsOneWidget);
        checkCueSpan(less);
        expect(
          tester.getTopLeft(less).dy,
          lessThan(tester.getTopLeft(more).dy),
        );
      },
    );
  }
}
