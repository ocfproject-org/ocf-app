// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/morning_cue_picker.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/regular_morning_cues.dart';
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
    // Ordinary locale admission translates the group in the choice
    // producer, not in the picker. Mirror those exact labels here.
    group: switch ((locale, origin)) {
      ('es', 'learned') => 'OCF · guía aprendida',
      ('es', _) => 'OCF · guía actual',
      ('pt-BR', 'learned') => 'OCF · guia aprendido',
      ('pt-BR', _) => 'OCF · guia atual',
      (_, 'learned') => 'OCF · learned guide',
      _ => 'OCF · current guide',
    },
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

class _MorningAssets extends CachingAssetBundle {
  _MorningAssets(this.files);
  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(files[key]!)));
}

void main() {
  final fixture = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'];
  test(
    'actual pinned paired choices preserve portable snapshots and groups',
    () async {
      final english = File(morningEnglishPath).readAsStringSync();
      final originals = parseMorningCues(english, const {});
      final historic = originals.firstWhere(
        (c) => c.row['command'] == 'hplus-attention-booklet',
      );
      final focus = originals.firstWhere((c) => c.row['command'] == command);
      expect(morningChoiceKey(historic.row), 'shared:plus-focus');
      expect(morningChoiceKey(focus.row), 'shared:plus-focus');
      final learnedGuide = focus.row['guide'] as JsonObject;
      final saved = <String, Object?>{
        'records': [
          {'subject': focus.row['subject'], 'guide': learnedGuide},
        ],
      };
      final files = {
        morningEnglishPath: english,
        for (final tag in ['es', 'pt-BR', 'fr'])
          'assets/practice/morning-cues-$tag.json': File(
            '$fixture/assets/practice/morning-cues-$tag.json',
          ).readAsStringSync(),
      };
      final bundle = _MorningAssets(files);
      final baseline = parseMorningCues(english, saved);
      String fingerprint(List<MorningCueChoice> rows) => backupDigest([
        for (final c in rows) [c.title, c.text, c.group, c.row],
      ]);
      for (final locale in [
        const Locale('en', 'US'),
        const Locale('pt', 'PT'),
      ]) {
        expect(
          fingerprint(
            await loadRegularMorningCues(saved, locale, bundle: bundle),
          ),
          fingerprint(baseline),
        );
      }
      final regionalKeys = <String>{};
      for (final (locale, group, suffix) in [
        (const Locale('es'), 'OCF · guía actual', 'Inglés'),
        (const Locale('pt', 'BR'), 'OCF · guia atual', 'Inglês'),
        (const Locale('fr'), 'OCF · guide actuel', 'Anglais'),
      ]) {
        final tag = locale.toLanguageTag();
        final rows = await loadRegularMorningCues(
          saved,
          locale,
          bundle: bundle,
        );
        final current = rows.where((c) => c.row['origin'] == 'current');
        final historical = rows.where((c) => c.row['kind'] == 'hplus');
        expect(current, hasLength(62));
        expect(historical, hasLength(65));
        expect(
          historical.map((c) => c.row),
          originals.where((c) => c.row['kind'] == 'hplus').map((c) => c.row),
        );
        expect(historical.every((c) => c.group.endsWith(suffix)), isTrue);
        expect(current.every((c) => c.group == group), isTrue);
        final cached = rows.singleWhere((c) => c.row['origin'] == 'learned');
        expect(cached.row['guide'], learnedGuide);
        final next = current.singleWhere((c) => c.row['command'] == command);
        expect(morningChoiceKey(next.row), isNot('shared:plus-focus'));
        expect(regionalKeys.add(morningChoiceKey(next.row)!), isTrue);
        final snapshot =
            (next.row['guide'] as JsonObject)['snapshot'] as JsonObject;
        final fields = snapshot['fields'] as JsonObject;
        final changed = {
          ...snapshot,
          'fields': {...fields, 'command.$command.spoken_cue': 'Plus Focus'},
        };
        final modified = {
          ...next.row,
          'guide': {'locale': tag, 'snapshot': changed},
        };
        expect(morningChoiceKey(modified), isNot('shared:plus-focus'));
        expect(morningChoiceKey(modified), isNot(morningChoiceKey(next.row)));
        final routine = [
          newMorningCue(cached),
          newMorningCue(next),
          newMorningCue(historical.first),
        ];
        WebBackup.parse(
          jsonEncode({
            'schema': 5,
            'records': <Object?>[],
            'flags': <Object?>[],
            'affirmations': {'custom': <Object?>[], 'favorites': <Object?>[]},
            'routine': routine,
          }),
        );
        final raw = files['assets/practice/morning-cues-$tag.json']!;
        expect(
          () => projectRegularMorningCues(english + ' ', raw, tag, saved),
          throwsFormatException,
        );
        expect(
          () => projectRegularMorningCues(english, raw + ' ', tag, saved),
          throwsFormatException,
        );
        expect(
          () => projectRegularMorningCues(
            english,
            raw,
            tag == 'es' ? 'pt-BR' : 'es',
            saved,
          ),
          throwsFormatException,
        );
      }
    },
    skip: fixture == null ? 'Supply the exact ordinary locale payload.' : false,
  );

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
              (
                title: original.title,
                text: original.text,
                group: switch (index) {
                  1 => 'Human Plus original · Grabado por el proyecto · Inglés',
                  2 => 'Human Plus original · Gravado pelo projeto · Inglês',
                  _ => 'Original Human Plus · Project-recorded',
                },
                row: original.row,
              ),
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
        expect(
          find.textContaining(
            index == 1 ? 'OCF · guía actual' : 'OCF · guia atual',
          ),
          findsOneWidget,
        );
      }
      await tester.tap(find.text(copy.morningCuePickerHistorical));
      await tester.pumpAndSettle();
      expect(find.text('Original title cue'), findsOneWidget);
      expect(
        find.textContaining(switch (index) {
          1 => 'Human Plus original · Grabado por el proyecto · Inglés',
          2 => 'Human Plus original · Gravado pelo projeto · Inglês',
          _ => 'Original Human Plus · Project-recorded',
        }),
        findsOneWidget,
      );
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
