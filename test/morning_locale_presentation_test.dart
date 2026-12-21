// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/morning_cue_picker.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';

const subject = 'OCF-FND-002';
const command = 'OCF-CMD-FND-002-PRIMARY';
const savedId = '00000000-0000-4000-8000-000000000001';
const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

MorningCueChoice cue(
  String locale,
  String text,
  String title, {
  String origin = 'current',
  String id = savedId,
  String commandId = command,
}) {
  final snapshot = {
    'schema': 1,
    'fields': {
      'command.$commandId.spoken_cue': text,
      'command.$commandId.role': 'activation',
    },
  };
  return (
    title: title,
    text: text,
    group: origin == 'learned' ? 'OCF · learned guide' : 'OCF · current guide',
    row: {
      'id': id,
      'kind': 'function',
      'subject': subject,
      'command': commandId,
      'origin': origin,
      'guide': {
        'commit': '22e65458a575e0a876a46f5d76b779521f758dc4',
        'locale': locale,
        'snapshot': snapshot,
        'fingerprint': backupDigest(snapshot),
      },
    },
  );
}

void main() {
  testWidgets('saved Morning and editor resolve known IDs without rewriting', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final known = cue('en-US', 'Plus Focus', 'Focus', origin: 'learned');
    final original = (
      title: 'Attention',
      text: 'Original title cue',
      group: 'Original Human Plus · Project-recorded · Inglés',
      row: <String, Object?>{
        'kind': 'hplus',
        'text': 'Original title cue',
        'command': 'hplus-attention-booklet',
      },
    );
    final unknown = cue(
      'en-US',
      'Old edition English words',
      'Old title',
      commandId: 'OCF-CMD-FND-002-OLD',
    );
    final custom = <String, Object?>{'kind': 'custom', 'text': '私 Café ⚡'};
    final saved = <String, Object?>{
      'routine': [known.row, unknown.row, original.row, custom],
      'favorites': ['public:example'],
    };
    final unchanged = canonical(saved);
    const expected = [
      ('Plus Focus', 'Focus', 'English affirmation'),
      ('Activa la concentración', 'Concentración', 'Afirmación oficial'),
      ('Ative o foco', 'Foco', 'Afirmação oficial'),
    ];
    final regional = [
      known,
      cue('es', expected[1].$1, expected[1].$2),
      cue('pt-BR', expected[2].$1, expected[2].$2),
    ];
    Future<void> pump(int index) async {
      final locale = locales[index];
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: locales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: PracticeReader(
            destination: PracticeReaderDestination.morning,
            loadCatalog: () async => (
              categories: {'calm': 'Calm'},
              lines: [
                {
                  'id': 'public:example',
                  'category': 'calm',
                  'text': expected[index].$3,
                },
              ],
            ),
            loadLibrary: () async => saved,
            importBackup: () async {},
            saveRoutine: (baseline, draft) async =>
                expect(canonical(draft), canonical(baseline)),
            loadCueChoices: (_) async => [
              known,
              if (index > 0) regional[index],
              original,
            ],
            loadCuePresentation: () async => index == 0
                ? (_) => null
                : morningCuePresentation(regional, [regional[index]]),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final index in [0, 1, 2, 0]) {
      await pump(index);
      final copy = await AppLocalizations.delegate.load(locales[index]);
      expect(find.text(expected[index].$1), findsOneWidget);
      expect(find.text(expected[index].$3), findsOneWidget);
      expect(find.text('Original title cue'), findsOneWidget);
      expect(find.text('Old edition English words'), findsOneWidget);
      expect(find.text('私 Café ⚡'), findsOneWidget);
      if (index > 0) {
        expect(find.text('Plus Focus'), findsNothing);
        expect(find.textContaining(expected[index].$2), findsOneWidget);
      }
      await tester.tap(find.text(copy.prEditMorning));
      await tester.pumpAndSettle();
      expect(find.text(expected[index].$1), findsOneWidget);
      await tester.tap(find.text(copy.mrChooseCue));
      await tester.pumpAndSettle();
      expect(find.byType(MorningCuePicker), findsOneWidget);
      expect(find.text(expected[index].$1), findsOneWidget);
      expect(
        find.textContaining(copy.morningCuePickerAlreadyAdded),
        findsOneWidget,
      );
      if (index > 0) {
        expect(find.text('Plus Focus'), findsNothing);
        expect(find.textContaining('OCF · current guide'), findsNothing);
      }
      await tester.tap(find.text(copy.morningCuePickerHistorical));
      await tester.pumpAndSettle();
      expect(find.text('Original title cue'), findsOneWidget);
      if (index == 1) {
        expect(
          find.textContaining(
            'Human Plus original · Grabado por el proyecto · Inglés',
          ),
          findsOneWidget,
        );
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(canonical(saved), unchanged);
    }
  });

  for (final (locale, wording) in const [
    (Locale('en'), 'Stable official English wording'),
    (Locale('es'), 'Texto oficial de ejemplo'),
    (Locale('pt', 'BR'), 'Texto oficial de exemplo em português'),
  ]) {
    testWidgets(
      'Morning affirmation picker stores the official ID in $locale',
      (tester) async {
        final copy = await AppLocalizations.delegate.load(locale);
        final store = <String, Object?>{};
        List<String>? selection;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: locales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: PracticeReader(
              destination: PracticeReaderDestination.morning,
              loadCatalog: () async => (
                categories: {'calm': 'Calm'},
                lines: [
                  {'id': 'public:stable', 'text': wording, 'category': 'calm'},
                ],
              ),
              loadLibrary: () async => store,
              importBackup: () async {},
              saveRoutine: (_, _) async {},
              saveRoutineWithAffirmations:
                  (_, _, {affirmationBaseline, affirmationDraft}) async {
                    expect(affirmationBaseline, isNull);
                    selection = affirmationDraft;
                    store['favorites'] = affirmationDraft;
                  },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.prEditMorning));
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.mrAddAffirmations));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(CheckboxListTile, wording));
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.mrAddSelected(1)));
        await tester.pumpAndSettle();
        expect(find.text(wording), findsOneWidget);
        await tester.tap(find.text(copy.mrSave));
        await tester.pumpAndSettle();
        expect(selection, ['public:stable']);
        expect(find.text(wording), findsOneWidget);
      },
    );
  }

  test('stale wording with a misrepresented fingerprint is not projected', () {
    final en = cue('en-US', 'Plus Focus', 'Focus');
    final es = cue('es', 'Activa la concentración', 'Concentración');
    final resolve = morningCuePresentation([en, es], [es]);
    final guide = en.row['guide'] as JsonObject;
    final stale = cue('en-US', 'Preserved old words', 'Focus');
    expect(resolve(stale.row), isNull);
    expect(
      resolve({
        ...stale.row,
        'guide': {
          ...(stale.row['guide'] as JsonObject),
          'fingerprint': guide['fingerprint'],
        },
      }),
      isNull,
    );
    expect(resolve(en.row)?.text, es.text);
  });
}
