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

  test(
    'provisional packs validate exact source and cannot become reviewed',
    () {
      for (final tag in ['es', 'pt-BR']) {
        final draft = File(
          'assets/catalog/function-locales-draft/guide-supplement-$tag.json',
        ).readAsStringSync();
        final pack = english.withDraft(tag, draft);
        expect(pack.resolve(tag), hasLength(264));
        expect(pack.isDraft(tag), isTrue);
        expect(pack.resolve('en-US'), isEmpty);
        expect(pack.isDraft('en-US'), isFalse);
        expect(() => english.withReviewed(tag, draft), throwsFormatException);
        expect(
          () => GuideSupplementLocales.english('$raw ').withDraft(tag, draft),
          throwsFormatException,
        );
        final altered = jsonDecode(draft) as Map<String, dynamic>;
        final fields = altered['fields'] as List;
        final step = fields.firstWhere(
          (row) => row['spoken_cue_do_not_translate'] == 'Plus Food Less',
        );
        step['spoken_cue_do_not_translate'] = 'Plus Food More';
        expect(
          () => english.withDraft(tag, jsonEncode(altered)),
          throwsFormatException,
        );
      }
    },
  );

  testWidgets('normal guide load does not display bundled draft supplements', (
    tester,
  ) async {
    final guides = await tester.runAsync(OfficialFunctionGuides.load);
    expect(guides!.supplementLocales!.resolve('es'), isEmpty);
    expect(guides.supplementLocales!.resolve('pt-BR'), isEmpty);
  });

  for (final (tag, locale) in [
    ('es', const Locale('es')),
    ('pt-BR', const Locale('pt', 'BR')),
  ]) {
    testWidgets(
      '$tag chain displays its text and tags exact Food Less speech',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 1000);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final draft = File(
          'assets/catalog/function-locales-draft/guide-supplement-$tag.json',
        ).readAsStringSync();
        final locales = english.withDraft(tag, draft);
        final fields = locales.resolve(tag);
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
        expect(
          find.textContaining(
            tag == 'es' ? 'Solo texto provisional' : 'Apenas texto provisório',
          ),
          findsOneWidget,
        );
        final index = guides.chains.indexWhere(
          (chain) => chain.title == 'Weight management',
        );
        final chain = find.text(fields['/chains/$index/title']!);
        await tester.scrollUntilVisible(chain, 240);
        await tester.ensureVisible(chain);
        await tester.tap(chain);
        await tester.pumpAndSettle();
        final item = find.text('1. Nutricia');
        await tester.scrollUntilVisible(item, 160);
        final subtitle = find.textContaining(
          'Plus Food Less · ' + fields['/chains/$index/steps/0/reason']!,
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
        await tester.ensureVisible(item);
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
