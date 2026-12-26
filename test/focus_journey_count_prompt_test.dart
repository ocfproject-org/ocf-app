// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
import 'package:ocf_preview/focus_journey_store.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/focus_journey_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

int f(num seconds) => timelineFramesForSeconds(seconds.toDouble());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final voice = LocalAudio(
    'a' * 64,
    'wav',
    'Count recording',
    MediaRole.narration,
    2.5,
  );
  final secondVoice = LocalAudio(
    'b' * 64,
    'flac',
    'Replacement recording',
    MediaRole.narration,
    4.25,
  );
  final mixed = LocalAudio(
    'c' * 64,
    'wav',
    'Opaque mixed session',
    MediaRole.completeRecording,
    10,
  );
  late Map<String, LocalAudio> library;
  late FocusJourneyBedCatalog catalog;

  setUpAll(() async {
    final beds = await loadTimelineFocusBeds();
    catalog = FocusJourneyBedCatalog(beds);
    library = {
      for (final bed in beds)
        bed.key: LocalAudio(
          bed.sha,
          'flac',
          bed.title,
          MediaRole.signalBed,
          bed.seconds.toDouble(),
        ),
      for (final audio in [voice, secondVoice, mixed]) audio.key: audio,
    };
  });

  JourneyCountPrompt count(int from, int to, {String? key, int? quiet}) =>
      JourneyCountPrompt(
        from: from,
        to: to,
        wording: 'Please count slowly from $from to $to.',
        waitFrames: quiet ?? f(8),
        audioKey: key ?? voice.key,
      );

  FocusJourneyHold hold(
    int level, {
    bool sweep = false,
    int? duration,
    JourneyCountPrompt? count,
    IntervalFocusCue? reminder,
  }) => FocusJourneyHold(
    level: level,
    durationFrames: duration ?? f(60),
    bed: catalog.preferred(level),
    sweepToNext: sweep,
    countPrompt: count,
    intervalCue: reminder,
  );

  FocusJourneyDraft draft(List<FocusJourneyHold> holds) => FocusJourneyDraft(
    title: 'Counting journey',
    holds: holds,
    preparation: PreparationPlan([
      for (final part in PreparationPart.values)
        PreparationStep(
          part: part,
          option: PreparationOption.off,
          mode: PreparationMode.omitted,
        ),
    ]),
  );
  FocusJourneyCompilation compile(FocusJourneyDraft value) =>
      value.compile(catalog: catalog, library: library);

  test('two ascending cues fit exactly before outgoing sweeps, preserve the holds/bed and create no extra joins', () async {
    final original = draft([
      hold(10, sweep: true, count: count(10, 12)),
      hold(
        12,
        sweep: true,
        count: count(12, 15, key: secondVoice.key, quiet: f(0)),
      ),
      hold(15),
    ]);
    final compiled = compile(original);
    expect(compiled.timeline.blocks, hasLength(3));
    expect(compiled.durations, [f(70.5), f(64.25), f(60)]);
    expect(compiled.stopFrame, f(194.75));
    expect(compiled.timeline.blocks[0].voices.single.startFrame, f(30));
    expect(compiled.timeline.blocks[1].voices.single.startFrame, f(30));
    expect(
      compiled.countIntervals.map((row) => row.speechEndFrame - row.startFrame),
      [f(2.5), f(4.25)],
    );
    expect(
      compiled.countIntervals.map((row) => row.waitEndFrame),
      compiled.sweeps.map((sweep) => sweep.start),
    );
    expect(compiled.sweeps.map((s) => s.start), [f(40.5), f(104.75)]);
    expect(
      compiled.timeline.blocks.map((b) => b.bedKey),
      original.holds.map((h) => h.bed!.audioKey),
    );
    expect(original.holds.map((h) => h.durationFrames), [f(60), f(60), f(60)]);
    expect(original.sources, containsAll([voice.key, secondVoice.key]));
    expect(
      compiled
          .playbackRecipe(includedMedia: {voice.key, secondVoice.key})
          .timeline!
          .blocks
          .first
          .voices
          .single
          .audioKey,
      voice.key,
    );
    expect(original.requiredCapabilities, [
      'ocf.focus-journey.count-prompt.v1',
    ]);
    final root = await Directory.systemTemp.createTemp('count-journey-test');
    try {
      final store = FocusJourneyStore(root);
      final saved = await store.save(original);
      final reopened = await FocusJourneyStore(root).load(saved.id);
      expect(reopened.draft.toJson(), original.toJson());
      final export = File('${root.path}/journey.json');
      await writeFocusJourneyRecipe(export, reopened.draft);
      final imported = await readFocusJourneyRecipe(export);
      expect(imported.toJson(), original.toJson());
      expect(compile(imported).sweeps, compiled.sweeps);
    } finally {
      await root.delete(recursive: true);
    }
    final broken = original.toJson()..['requiredCapabilities'] = <String>[];
    expect(() => FocusJourneyDraft.fromJson(broken), throwsFormatException);
  });

  test('unswept count wait ends before possible ordinary bed join, no count means exact legacy timing', () {
    final original = draft([hold(10, count: count(10, 12)), hold(12)]);
    final compiled = compile(original);
    expect(compiled.sweeps, isEmpty);
    expect(compiled.durations, [f(70.5), f(60)]);
    expect(compiled.countIntervals.single.startFrame, f(58.5));
    expect(compiled.countIntervals.single.waitEndFrame, f(69));
    final old = draft([hold(10), hold(12)]);
    expect(old.requiredCapabilities, isEmpty);
    expect(old.toJson()['schemaVersion'], 1);
    expect(compile(FocusJourneyDraft.decode(old.encode())).durations, [
      f(60),
      f(60),
    ]);
  });

  test('rejects stale pair, ineligible source, short or overlapping sweep and interval conflict without mutating draft', () {
    final values = [
      draft([hold(10, count: count(10, 12)), hold(15)]),
      draft([
        hold(
          10,
          count: count(10, 12),
          reminder: IntervalFocusCue(minutes: 1, kind: IntervalCueKind.gong),
        ),
        hold(12),
      ]),
      draft([hold(10, count: count(10, 12), duration: f(.1)), hold(12)]),

      draft([hold(10, count: count(10, 12))]),
      draft([hold(10, count: count(10, 12, key: mixed.key)), hold(12)]),
      draft([hold(10, count: count(10, 12).edit(clearAudio: true)), hold(12)]),
      draft([
        hold(10, count: count(10, 12), sweep: true, duration: f(20)),
        hold(12),
      ]),
      draft([
        hold(10, sweep: true),
        hold(12, count: count(12, 15), sweep: true, duration: f(32)),
        hold(15),
      ]),
    ];
    for (final value in values) {
      final saved = value.encode();
      expect(() => compile(value), throwsFormatException);
      expect(value.encode(), saved);
    }
    expect(
      () => draft([hold(10, count: count(10, 12)), hold(12)]).compile(
        catalog: catalog,
        library: library,
        acceptedTakeKeys: {voice.key},
      ),
      throwsFormatException,
    );
    expect(() => count(15, 12), throwsFormatException);
  });

  testWidgets(
    'choose, record, replace, edit wait, save, reopen and review two ascending cues',
    (t) async {
      await t.binding.setSurfaceSize(const Size(720, 1100));
      addTearDown(() => t.binding.setSurfaceSize(null));
      FocusJourneyDraft? saved;
      FocusJourneyCompilation? reviewed;
      Future<void> show(FocusJourneyDraft initial) async {
        await t.pumpWidget(
          MaterialApp(
            home: FocusJourneySetupPage(
              initial: initial,
              catalog: catalog,
              library: library,
              onSaveDraft: (value) => saved = value,
              onContinue: (value) => reviewed = value,
              onRecordCount: (cue) async {
                expect(cue.wording, 'Please count slowly from 10 to 12.');
                return (audio: voice, library: library, shared: null);
              },
              onPickAudio: (role) async {
                expect(role, MediaRole.narration);
                return (audio: secondVoice, library: library, shared: null);
              },
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      Finder key(String value) => find.byKey(ValueKey(value));
      await show(draft([hold(10, sweep: true), hold(12), hold(15)]));
      expect(key('hold-count-2'), findsNothing);
      await tap(key('hold-count-0'));
      expect(find.text('Please count slowly from 10 to 12.'), findsOneWidget);
      await tap(key('hold-count-record-0'));
      await tap(key('hold-count-1'));
      expect(find.text('Please count slowly from 12 to 15.'), findsOneWidget);
      final chooser = key('hold-count-audio-1');
      await tap(
        find.descendant(
          of: chooser,
          matching: find.widgetWithText(OutlinedButton, 'Library'),
        ),
      );
      expect(find.text(mixed.title), findsNothing);
      await tap(find.widgetWithText(ListTile, voice.title));
      await tap(
        find.descendant(
          of: chooser,
          matching: find.widgetWithText(OutlinedButton, 'Choose file'),
        ),
      );
      final wait = key('hold-count-wait-1');
      await t.ensureVisible(wait);
      await t.enterText(wait, '6.5');
      await t.pumpAndSettle();
      await tap(find.text('Save editable draft'));
      expect(saved!.holds[0].countPrompt!.audioKey, voice.key);
      expect(saved!.holds[1].countPrompt!.audioKey, secondVoice.key);
      expect(saved!.holds[1].countPrompt!.waitFrames, f(6.5));
      final persisted = FocusJourneyDraft.decode(saved!.encode());
      await t.pumpWidget(const SizedBox());
      await show(persisted);
      await tap(find.text('Review journey'));
      await tap(find.text('Continue with reviewed timeline'));
      expect(reviewed!.timeline.blocks, hasLength(3));
      expect(reviewed!.countIntervals, hasLength(2));
      expect(
        reviewed!.countIntervals.first.waitEndFrame,
        reviewed!.sweeps.single.start,
      );
      expect(reviewed!.durations, [f(77.5), f(70.75), f(60)]);
      await tap(key('hold-count-0'));
      await tap(find.text('Save editable draft'));
      expect(saved!.holds.first.countPrompt, isNull);
    },
  );

  for (final locale in [
    const Locale('en'),
    const Locale('es'),
    const Locale('pt', 'BR'),
    const Locale('fr'),
    const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ]) {
    testWidgets(
      'count controls and original reading prompt are localized $locale',
      (t) async {
        await t.binding.setSurfaceSize(const Size(720, 1100));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final copy = lookupAppLocalizations(locale);
        final words = FocusJourneyCopy(copy);
        await t.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: FocusJourneySetupPage(
              initial: draft([hold(10), hold(12)]),
              catalog: catalog,
              library: library,
              copy: words.label,
              validationCopy: words.validation,
              countPromptText: words.countPrompt,
            ),
          ),
        );
        await t.pumpAndSettle();
        final toggle = find.byKey(const ValueKey('hold-count-0'));
        await t.ensureVisible(toggle);
        await t.pumpAndSettle();
        await t.tap(toggle);
        await t.pumpAndSettle();
        expect(find.text(copy.fjCountTitle), findsOneWidget);
        expect(find.text(words.countPrompt(10, 12)), findsOneWidget);
        expect(find.text(copy.fjCountWait), findsOneWidget);
        expect(find.byKey(const ValueKey('hold-count-1')), findsNothing);
      },
    );
  }

  test('all five locale templates include exactly the pair and genuinely localized reading text', () {
    final expected = [
      (const Locale('en'), 'Please count slowly from 10 to 12.'),
      (const Locale('es'), 'Por favor, cuenta lentamente del 10 al 12.'),
      (const Locale('pt', 'BR'), 'Por favor, conte lentamente de 10 a 12.'),
      (const Locale('fr'), 'Veuillez compter lentement de 10 à 12.'),
      (
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        '请从 10 慢慢数到 12。',
      ),
    ];
    for (final row in expected) {
      final copy = FocusJourneyCopy(lookupAppLocalizations(row.$1));
      expect(copy.countPrompt(10, 12), row.$2);
      expect(copy.countPrompt(12, 15), allOf(contains('12'), contains('15')));
      expect(copy.label('countTitle', 'missing'), isNot('missing'));
    }
  });
}
