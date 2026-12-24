// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/practice_boundary_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_routine_editor.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/reality_practice.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/web_backup.dart';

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
  const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
  test('all 12 stable category IDs and unknown labels preserve source identity', () async {
    final catalog = await loadPracticeCatalog();
    final english = lookupAppLocalizations(locales[0]);
    final spanish = lookupAppLocalizations(locales[1]);
    final portuguese = lookupAppLocalizations(locales[2]);
    expect(catalog.categories, hasLength(12));
    for (final entry in catalog.categories.entries) {
      expect(practiceCategoryLabel(english, entry.key, entry.value), entry.value);
      expect(practiceCategoryLabel(spanish, entry.key, entry.value), isNot(entry.value));
      expect(practiceCategoryLabel(portuguese, entry.key, entry.value), isNot(entry.value));
    }
    for (final copy in [english, spanish, portuguese]) {
      expect(practiceCategoryLabel(copy, 'unknown-personal', 'User Label'), 'User Label');
    }
    expect(practiceCategoryLabel(english, 'calm', 'Custom supplied label'), 'Custom supplied label');
  });

  for (final locale in locales) {
    final copy = lookupAppLocalizations(locale);
    final guide = realityGuideCopy(locale.toLanguageTag());
    final category = switch (locale.languageCode) {
      'es' => 'Calma y estabilidad',
      'pt' => 'Calma e equilíbrio',
      _ => 'Calm & steadiness',
    };

    testWidgets('${locale.toLanguageTag()} Reality practice opens all three tips', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opens = 0;
      await tester.pumpWidget(_app(
        locale,
        PracticeReader(
          destination: PracticeReaderDestination.reality,
          loadLibrary: () async => {},
          loadRealityCheck: () async => RealityCheckType.mentalFlight,
          openRealitySettings: () async { opens++; },
          importBackup: () async {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(copy.reminderRealityPath), findsWidgets);
      expect(find.text(guide.question), findsOneWidget);
      expect(find.text(copy.realityCheckMentalFlightLabel), findsOneWidget);
      await tester.ensureVisible(find.text(guide.choose));
      await tester.tap(find.text(guide.choose));
      await tester.pumpAndSettle();
      expect(opens, 1);
      await tester.ensureVisible(find.text(guide.heading));
      await tester.tap(find.text(guide.heading));
      await tester.pumpAndSettle();
      for (final (title, body) in guide.tips) {
        await tester.scrollUntilVisible(
          find.text(title),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(body), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('${locale.toLanguageTag()} affirmation category filter and failed save retain wording and ID', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const line = 'Unmodified personal words / ÁÉ';
      String? savedCategory;
      final errors = [
        const FormatException('The personal affirmation library is full.'),
        const FormatException('This affirmation no longer exists.'),
        const FormatException('Enter an affirmation from 1 to 500 characters and a valid category.'),
      ];
      var saves = 0;
      await tester.pumpWidget(_app(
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
              {'id': 'public:test-b', 'category': 'gratitude', 'text': 'Other wording'},
            ],
          ),
          saveAffirmation: ({id, required text, required category}) async {
            savedCategory = category;
            expect(text, line);
            throw errors[saves++];
          },
          importBackup: () async {},
        ),
      ));
      await tester.pumpAndSettle();
      final filter = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text(category).last);
      await tester.pumpAndSettle();
      expect(find.text(line), findsOneWidget);
      expect(find.text('Other wording'), findsNothing);
      await tester.ensureVisible(find.text(copy.prAdd));
      await tester.tap(find.text(copy.prAdd));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(find.text(copy.prNew), findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text(category)), findsWidgets);
      final field = find.descendant(of: dialog, matching: find.byType(TextField));
      await tester.enterText(field, line);
      for (final expected in [copy.prLibraryFull, copy.prNoLongerExists, copy.prInvalidDraft]) {
        await tester.tap(find.text(copy.prSave));
        await tester.pumpAndSettle();
        expect(savedCategory, 'calm');
        expect(find.text(expected), findsOneWidget);
        expect(tester.widget<TextField>(field).controller?.text, line);
      }
      expect(saves, 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${locale.toLanguageTag()} stale morning save keeps exact cue and affirmation IDs', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const cueText = 'Exact private cue / ÁÉ';
      final rows = <JsonObject>[
        {'id': 'custom:sample', 'kind': 'custom', 'text': cueText},
      ];
      var saves = 0;
      await tester.pumpWidget(_app(
        locale,
        MorningRoutineEditor(
          initial: rows,
          save: (_, _) async => throw StateError('Use combined save'),
          saveWithAffirmations: (baseline, draft, {affirmationBaseline, affirmationDraft}) async {
            expect(baseline, rows);
            expect(draft, rows);
            expect(affirmationBaseline, ['public:test']);
            expect(affirmationDraft, isNull);
            throw FormatException(saves++ == 0
                ? 'Your routine changed elsewhere. Reopen the editor before saving.'
                : 'Your morning affirmations changed elsewhere. Reopen the editor before saving.');
          },
          affirmationBaseline: const ['public:test'],
          initialAffirmations: const ['public:test'],
          affirmations: const {'public:test': 'Exact affirmation'},
          cue: (row) => (text: row['text'] as String, label: copy.prCustomCue),
        ),
      ));
      await tester.pumpAndSettle();
      for (final expected in [copy.mrRoutineChanged, copy.mrAffirmationsChanged]) {
        await tester.tap(find.text(copy.mrSave));
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
        expect(find.text(cueText), findsOneWidget);
        expect(find.text('Exact affirmation'), findsOneWidget);
      }
      expect(saves, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${locale.toLanguageTag()} exact recording script and partial pin failure', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const script = 'Exact selected script / ÁÉ';
      final voice = LocalAudio(
        'a' * 64,
        'wav',
        'Voice filename unchanged',
        MediaRole.affirmation,
        10,
      );
      var reads = 0;
      var records = 0;
      var saves = 0;
      String? receivedScript;
      await tester.pumpWidget(_app(
        locale,
        AffirmationTrackPage(
          loadMedia: () async => [voice],
          loadMorningScript: () async => reads++ == 0 ? null : script,
          useMorningByDefault: true,
          recordVoice: (text) async {
            records++;
            receivedScript = text;
            return voice;
          },
          importBed: () async => null,
          preview: (_) async => throw StateError('No implicit playback'),
          save: (timeline, pin) async {
            expect(pin, isTrue);
            expect(timeline.blocks.single.voices.single.audioKey, voice.key);
            if (saves++ == 0) throw const AffirmationTrackPinFailure();
            throw const FormatException('An identical saved session already exists. No sessions or shortcuts were changed.');
          },
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.atRecordVoice));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(copy.affirmationRecorderEmptyMorning),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(copy.affirmationRecorderEmptyMorning), findsOneWidget);
      expect(records, 0);
      await tester.ensureVisible(find.text(copy.atRecordVoice));
      await tester.tap(find.text(copy.atRecordVoice));
      await tester.pumpAndSettle();
      expect(receivedScript, script);
      expect(records, 1);
      expect(find.text(voice.title), findsWidgets);
      final save = find.text(copy.atSave);
      await tester.scrollUntilVisible(save, 180, scrollable: find.byType(Scrollable).first);
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(copy.atSavedNotPinned), 120, scrollable: find.byType(Scrollable).first);
      expect(find.text(copy.atSavedNotPinned), findsOneWidget);
      expect(find.text(copy.atPinned), findsNothing);
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(copy.atIdenticalSession), 120, scrollable: find.byType(Scrollable).first);
      expect(find.text(copy.atIdenticalSession), findsOneWidget);
      expect(saves, 2);
      expect(records, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
