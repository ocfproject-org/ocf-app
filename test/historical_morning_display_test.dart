// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/historical_morning_display.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/morning_cue_picker.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

const ids = [
  'hplus-ocf-cmd-bod-001-primary',
  'hplus-ocf-cmd-bod-008-primary',
  'hplus-ocf-cmd-bod-004-legacy-01',
  'hplus-ocf-cmd-prf-003-primary',
];
const originalSha =
    '27e7d4bc369e98f9f9d7cc3c3be5db8cee52463c3c7966921ee53e2e3e1dc0fb';
const packSha =
    'feabf0c7f52645e2fe1f3acc95fc506a27c1d2adc1a0c4f30598966e1e79e44f';
const langs = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

void main() {
  final rawPath = Platform.environment['OCF_HPLUS_TEST_PACK'];
  if (rawPath == null) {
    test('requires explicit build-only cue fixture', () {}, skip: true);
    return;
  }
  final raw = File(rawPath).readAsStringSync();
  final originals = parseMorningCues(
    File('assets/practice/morning-cues.json').readAsStringSync(),
    const {},
  );
  final historical = {
    for (final c in originals)
      if (c.row['kind'] == 'hplus') c.row['command'] as String: c,
  };
  MorningCuePresentation? Function(JsonObject) forLocale(
    String tag, {
    String? blob,
    String hash = packSha,
  }) => historicalMorningDisplay(
    blob ?? raw,
    locale: tag,
    payloadSha256: hash,
    originalCatalogSha256: originalSha,
    originals: originals,
  );

  test(
    'all 65 original rows render in both locales, and identity stays exact',
    () {
      expect(historical, hasLength(65));
      final doc = jsonDecode(raw) as JsonObject;
      final rows = doc['rows'] as JsonObject;
      for (final tag in ['es', 'pt-BR']) {
        final resolve = forLocale(tag);
        for (final entry in historical.entries) {
          final expected =
              ((rows[entry.key] as JsonObject)[tag] as JsonObject)['cue'];
          final display = resolve(entry.value.row);
          expect(display?.text, expected);
          expect(display?.label, contains(entry.value.text));
        }
        final sample = historical[ids.first]!.row;
        expect(resolve({...sample, 'kind': 'custom'}), isNull);
        expect(
          resolve({...sample, 'command': 'hplus-excluded-look-up'}),
          isNull,
        );
        expect(resolve({...sample, 'text': 'Personal alteration'}), isNull);
        expect(forLocale('en')(sample), isNull);
        expect(forLocale('pt-PT')(sample), isNull);
      }
      expect(() => forLocale('es', blob: '$raw '), throwsFormatException);
      final unknown = {...rows}..remove(ids.first);
      final corrupt = jsonEncode({...doc, 'rows': unknown});
      expect(
        () => forLocale(
          'es',
          blob: corrupt,
          hash: sha256.convert(utf8.encode(corrupt)).toString(),
        ),
        throwsFormatException,
      );
      expect(
        morningChoiceKey(historical['hplus-attention-booklet']!.row),
        'shared:plus-focus',
      );
    },
  );

  testWidgets(
    'website historical imports show localized cues and accessible originals without rewriting bytes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-hplus-reading-qa-');
      addTearDown(() => root.deleteSync(recursive: true));
      final store = WebBackupStore(root);
      final savedRows = [
        for (final (i, id) in ids.indexed)
          {
            ...historical[id]!.row,
            'id': '00000000-0000-4000-8000-00000000000${i + 1}',
          },
        {
          'id': '00000000-0000-4000-8000-000000000050',
          'kind': 'custom',
          'text': 'Personal cue á ç',
        },
      ];
      final envelope = WebBackup.parse(
        jsonEncode({
          'schema': 5,
          'records': <Object?>[],
          'flags': <Object?>[],
          'affirmations': {'custom': <Object?>[], 'favorites': <Object?>[]},
          'routine': savedRows,
        }),
      );
      late JsonObject saved;
      late List<int> stored;
      await tester.runAsync(() async {
        await store.apply(await store.preview(envelope));
        saved = await store.load();
        stored = File('${root.path}/website-library.json').readAsBytesSync();
      });
      for (final locale in [...langs, const Locale('en')]) {
        final resolve = forLocale(locale.toLanguageTag());
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(locale),
            locale: locale,
            supportedLocales: langs,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: PracticeReader(
              destination: PracticeReaderDestination.morning,
              loadLibrary: () async => saved,
              importBackup: () async {},
              loadCatalog: () async =>
                  (categories: <String, String>{}, lines: <JsonObject>[]),
              saveRoutine: (_, _) async => fail('Rendering must not save'),
              loadCuePresentation: () async => resolve,
              loadCueChoices: (_) async => [
                for (final choice in originals)
                  if (choice.row['kind'] == 'hplus' &&
                      locale.languageCode != 'en')
                    (
                      title: choice.title,
                      text: choice.text,
                      group:
                          "${choice.group} · ${locale.languageCode == 'es' ? 'Inglés' : 'Inglês'}",
                      row: choice.row,
                    )
                  else
                    choice,
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final id in ids) {
          final original = historical[id]!;
          final chosen = resolve(original.row);
          expect(find.text(chosen?.text ?? original.text), findsOneWidget);
          if (chosen != null)
            expect(find.textContaining(original.text), findsOneWidget);
        }
        expect(find.text('Personal cue á ç'), findsOneWidget);
        await tester.tap(find.text(copy.prEditMorning));
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.mrChooseCue));
        await tester.pumpAndSettle();
        expect(find.byType(MorningCuePicker), findsOneWidget);
        await tester.tap(find.text(copy.morningCuePickerHistorical));
        await tester.pumpAndSettle();
        final search = find.byType(TextField);
        final attention = historical['hplus-attention-booklet']!;
        final attentionText = resolve(attention.row)?.text ?? attention.text;
        final attentionTile = find.widgetWithText(ListTile, attentionText);
        final queries = switch (locale.languageCode) {
          'es' => ['Atención', 'Atencion', 'Atención', 'Plus Focus'],
          'pt' => ['Atenção', 'Atencao', 'Atenção', 'Plus Focus'],
          _ => ['Plus Focus'],
        };
        for (final query in queries) {
          await tester.enterText(search, query);
          await tester.pumpAndSettle();
          expect(attentionTile, findsOneWidget, reason: query);
          if (locale.languageCode != 'en') {
            expect(
              find.descendant(
                of: attentionTile,
                matching: find.textContaining(attention.text),
              ),
              findsOneWidget,
              reason: query,
            );
          }
        }
        await tester.enterText(find.byType(TextField), 'Plus Fade Fade');
        await tester.pumpAndSettle();
        final sample = historical['hplus-off-loading-1988']!;
        final choice = resolve(sample.row);
        final picked = find.widgetWithText(
          ListTile,
          choice?.text ?? sample.text,
        );
        expect(picked, findsOneWidget);
        if (choice != null) {
          expect(
            find.descendant(
              of: picked,
              matching: find.textContaining(sample.text),
            ),
            findsOneWidget,
          );
        }
        expect(
          File('${root.path}/website-library.json').readAsBytesSync(),
          orderedEquals(stored),
        );
        await tester.tap(picked);
        await tester.pumpAndSettle();
        expect(find.byType(MorningCuePicker), findsNothing);
        // On the editor, earlier rows take most of the viewport. Verify
        // the new choice at the end of the actual scrollable routine.
        final added = find.text(choice?.text ?? sample.text);
        await tester.scrollUntilVisible(
          added,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(added, findsOneWidget);
        if (choice != null) {
          expect(find.textContaining(sample.text), findsOneWidget);
        }
        expect(
          File('${root.path}/website-library.json').readAsBytesSync(),
          orderedEquals(stored),
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(canonical(saved['routine']), canonical(savedRows));
    },
  );
}
