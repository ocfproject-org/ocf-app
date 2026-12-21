// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/practice_surface_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/reality_practice.dart';
import 'package:ocf_preview/reminder_schedule.dart';

Widget _app(Locale locale, Widget body) => MaterialApp(
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: body,
);

void main() {
  test(
    'all 12 stable offline category IDs are labeled without changing English',
    () async {
      final catalog = await loadPracticeCatalog();
      final en = PracticeSurfaceCopy(
        lookupAppLocalizations(const Locale('en')),
      );
      final es = PracticeSurfaceCopy(
        lookupAppLocalizations(const Locale('es')),
      );
      final pt = PracticeSurfaceCopy(
        lookupAppLocalizations(const Locale('pt', 'BR')),
      );
      expect(catalog.categories, hasLength(12));
      for (final row in catalog.categories.entries) {
        expect(en.category(row.key, row.value), row.value);
        expect(es.category(row.key, row.value), isNot(row.value));
        expect(pt.category(row.key, row.value), isNot(row.value));
      }
      expect(es.category('unknown-personal', 'User Label'), 'User Label');
      expect(pt.category('unknown-personal', 'User Label'), 'User Label');
      expect(en.realityTips, [
        (realityHabitHeading, realityHabitTip),
        (realityFlightHeading, realityFlightTip),
        (realityNightmareHeading, realityNightmareTip),
      ]);
      expect(
        en.trackSavedNotPinned,
        'Track saved, but it could not be pinned. You can add it from My Morning.',
      );
    },
  );

  for (final locale in const [Locale('es'), Locale('pt', 'BR')]) {
    final copy = lookupAppLocalizations(locale);
    final words = PracticeSurfaceCopy(copy);
    final isEs = locale.languageCode == 'es';

    testWidgets(
      '${locale.toLanguageTag()} Reality practice opens all three tips',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var opens = 0;
        await tester.pumpWidget(
          _app(
            locale,
            PracticeReader(
              destination: PracticeReaderDestination.reality,
              loadLibrary: () async => {},
              loadRealityCheck: () async => RealityCheckType.mentalFlight,
              openRealitySettings: () async => opens++,
              importBackup: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(copy.reminderRealityPath), findsWidgets);
        expect(
          find.text(isEs ? '¿Estoy soñando?' : 'Será que estou sonhando?'),
          findsOneWidget,
        );
        expect(find.text(copy.realityCheckMentalFlightLabel), findsOneWidget);
        await tester.tap(find.text(words.realityOpenSettings));
        await tester.pumpAndSettle();
        expect(opens, 1);
        await tester.tap(find.text(words.realityHabit));
        await tester.pumpAndSettle();
        for (final (title, body) in words.realityTips) {
          await tester.scrollUntilVisible(find.text(title), 150);
          expect(find.text(body), findsOneWidget);
        }
        await tester.scrollUntilVisible(find.text(words.realityOther), 150);
        expect(find.text(words.realityOther), findsOneWidget);
        expect(find.text(realityFlightTip), findsNothing);
      },
    );

    testWidgets(
      '${locale.toLanguageTag()} affirmation filter and editor preserve category identity',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 930));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final category = isEs ? 'Calma y estabilidad' : 'Calma e equilíbrio';
        const line = 'Unmodified personal words';
        String? savedCategory;
        await tester.pumpWidget(
          _app(
            locale,
            PracticeReader(
              destination: PracticeReaderDestination.affirmations,
              loadLibrary: () async => {},
              loadCatalog: () async => (
                categories: {
                  'calm': 'Calm & steadiness',
                  'gratitude': 'Gratitude & opportunity',
                },
                lines: [
                  {'id': 'public:test-a', 'category': 'calm', 'text': line},
                  {
                    'id': 'public:test-b',
                    'category': 'gratitude',
                    'text': 'Other wording',
                  },
                ],
              ),
              saveAffirmation: ({id, required text, required category}) async {
                savedCategory = category;
                expect(text, line);
                throw const FormatException(
                  'The personal affirmation library is full.',
                );
              },
              importBackup: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final filter = find.byType(DropdownButtonFormField<String>).first;
        await tester.tap(filter);
        await tester.pumpAndSettle();
        await tester.tap(find.text(category).last);
        await tester.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
        expect(find.text('Other wording'), findsNothing);
        await tester.tap(find.text(copy.prAdd));
        await tester.pumpAndSettle();
        expect(find.text(copy.prNew), findsOneWidget);
        expect(find.text(category), findsWidgets);
        expect(find.text('Calm & steadiness'), findsNothing);
        await tester.enterText(find.byType(TextField).last, line);
        await tester.tap(find.text(copy.prSave));
        await tester.pumpAndSettle();
        expect(savedCategory, 'calm');
        expect(
          find.text(
            isEs
                ? 'La biblioteca de afirmaciones personales está llena.'
                : 'A biblioteca de afirmações pessoais está cheia.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '${locale.toLanguageTag()} affirmation track hands exact script to recorder',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final script = isEs ? 'Mi texto exacto.' : 'Meu texto exato.';
        final voice = LocalAudio(
          'a' * 64,
          'wav',
          'Voice filename unchanged',
          MediaRole.affirmation,
          10,
        );
        var reads = 0;
        String? receivedScript;
        await tester.pumpWidget(
          _app(
            locale,
            AffirmationTrackPage(
              loadMedia: () async => [voice],
              loadMorningScript: () async => reads++ == 0 ? null : script,
              useMorningByDefault: true,
              recordVoice: (text) async {
                receivedScript = text;
                return voice;
              },
              importBed: () async => null,
              preview: (_) async {},
              save: (timeline, pin) async {
                expect(pin, isTrue);
                expect(timeline.blocks.single.voices.single.audioKey, voice.key);
                throw const AffirmationTrackPinFailure();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(copy.atHeading), findsOneWidget);
        await tester.tap(find.text(copy.atRecordVoice));
        await tester.pumpAndSettle();
        expect(find.text(copy.affirmationRecorderEmptyMorning), findsOneWidget);
        expect(receivedScript, isNull);
        await tester.tap(find.text(copy.atRecordVoice));
        await tester.pumpAndSettle();
        expect(receivedScript, script);
        expect(find.text(voice.title), findsWidgets);
        await tester.scrollUntilVisible(
          find.text(copy.atSave),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text(copy.atSave));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(words.trackSavedNotPinned),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(words.trackSavedNotPinned), findsOneWidget);
      },
    );
  }
}
