// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/function_guide_locales.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/official_guide_search.dart';
import 'package:ocf_preview/official_page.dart';

void main() {
  test('search folds priority accents but keeps ñ and non-Latin marks', () {
    expect(foldPriorityGuideSearch('Concentración'), 'concentracion');
    expect(foldPriorityGuideSearch('Concentracio\u0301n'), 'concentracion');
    expect(foldPriorityGuideSearch('Atenção'), 'atencao');
    expect(foldPriorityGuideSearch('Atenc\u0327a\u0303o'), 'atencao');
    expect(foldPriorityGuideSearch('nin\u0303o'), 'niño');
    expect(foldPriorityGuideSearch('nino'), 'nino');
    expect(foldPriorityGuideSearch('عَرَبِيّ'), 'عَرَبِيّ');
  });

  for (final (locale, title, query, stale) in [
    (const Locale('es'), 'Concentración', 'concentracion', false),
    (const Locale('pt', 'BR'), 'Atenção', 'atencao', false),
    (const Locale('es'), 'Concentración', 'concentracion', true),
  ]) {
    testWidgets('Browse uses exact reviewed index for $locale; stale=$stale', (
      tester,
    ) async {
      final root = Directory.systemTemp.createTempSync('ocf-browse-locale-');
      addTearDown(() => root.deleteSync(recursive: true));
      final guideBytes = File('assets/catalog/documentation-index.json')
          .readAsBytesSync();
      File('${root.path}/catalog-cache/documentation-index.json')
        ..createSync(recursive: true)
        ..writeAsBytesSync(stale ? [...guideBytes, 32] : guideBytes);
      final index = FunctionGuideLocales.fromDocumentationIndex(guideBytes);
      final pack = index.withReviewedPack(
        utf8.encode(
          jsonEncode({
            'schema_version': 1,
            'locale': locale.toLanguageTag(),
            'status': 'reviewed',
            'source_locale': 'en-US',
            'source_commit': index.sourceCommit,
            'source_sha256': index.sourceSha256,
            'reviewed_by': 'Synthetic fixture only',
            'reviewed_on': '2026-12-07',
            'functions': [
              {
                'function_id': 'OCF-BOD-010',
                'title': title,
                'description':
                    'Only this exact index admits this test description.',
              },
            ],
          }),
        ),
      );
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
        locales: pack,
      );
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      var starts = 0;
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: [const Locale('en'), locale],
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: OfficialPage(
            library: ManagedLibrary(root),
            engine: engine,
            onStarted: (_, _, {temporary, metadataToken}) => starts++,
            loadFunctionGuides: () async => guides,
          ),
        ),
      );
      final field = find.byType(TextFormField);
      await tester.runAsync(() async {
        for (var i = 0; i < 160 && field.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump(const Duration(milliseconds: 30));
        }
      });
      final nutricia = find.widgetWithText(ListTile, 'Nutricia');
      final description = find.text(
        'Only this exact index admits this test description.',
      );
      final loaded = stale
          ? find.textContaining('Adjust how your body utilizes food energy')
          : description;
      await tester.enterText(field, 'Nutricia');
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && loaded.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump(const Duration(milliseconds: 30));
        }
      });
      expect(loaded, findsOneWidget);
      await tester.enterText(field, query);
      await tester.pumpAndSettle();
      expect(nutricia, stale ? findsNothing : findsOneWidget);
      expect(description, stale ? findsNothing : findsOneWidget);
      await tester.enterText(field, 'Nutricia');
      await tester.pumpAndSettle();
      expect(nutricia, findsOneWidget);
      expect(description, stale ? findsNothing : findsOneWidget);
      await tester.tap(nutricia);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Nutricia'), findsOneWidget);
      expect(description, stale ? findsNothing : findsOneWidget);
      expect(starts, 0);
    }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');
  }
}
