// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/interval_cue_settings.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/focus_journey_copy.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

Matcher containsAny(Iterable<Object?> keys) =>
    predicate<Iterable<Object?>>((values) => keys.any(values.contains));

int f(num seconds) => timelineFramesForSeconds(seconds.toDouble());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FocusJourneyBedCatalog catalog;
  late Map<String, LocalAudio> library;
  final custom = LocalAudio(
    'b' * 64,
    'flac',
    'Synthetic custom bed',
    MediaRole.signalBed,
    60,
  );
  final guide = LocalAudio(
    'a' * 64,
    'wav',
    'Synthetic guide',
    MediaRole.narration,
    12,
  );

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
      guide.key: guide,
      custom.key: custom,
    };
  });

  PreparationPlan guided() => PreparationPlan([
    for (final part in PreparationPart.values)
      PreparationStep(
        part: part,
        option: PreparationOption.full,
        mode: PreparationMode.guided,
        clips: [PreparationClip(audioKey: guide.key)],
        durationFrames: f(30),
      ),
  ]);
  FocusJourneyHold hold(int level) => FocusJourneyHold(
    level: level,
    durationFrames: f(60),
    bed: catalog.preferred(level),
  );

  Future<void> show(
    WidgetTester tester,
    FocusJourneyDraft initial, {
    ValueChanged<FocusJourneyDraft>? onSaveDraft,
    ValueChanged<FocusJourneyCompilation>? onContinue,
  }) async {
    await tester.binding.setSurfaceSize(const Size(700, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: FocusJourneySetupPage(
          initial: initial,
          catalog: catalog,
          library: library,
          onSaveDraft: onSaveDraft,
          onContinue: onContinue,
          copy: (key, fallback) =>
              key == 'title' ? 'Injected journey title' : fallback,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> select(WidgetTester tester, String key, String option) async {
    final control = find.byKey(ValueKey(key));
    if (key.startsWith('prep-bed-') || key.startsWith('hold-bed-')) {
      final preset = option.contains('Farfield');
      await tap(
        tester,
        find.descendant(
          of: control,
          matching: find.widgetWithText(OutlinedButton, preset ? 'Presets' : 'Library'),
        ),
      );
      final title = option.replaceFirst('User-owned bed: ', '');
      await tap(tester, find.text(title).last);
      return;
    }
    await tap(tester, control);
    final target = find.text(option);
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        220,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.tap(target.last);
    await tester.pumpAndSettle();
  }

  testWidgets('Focus hold reminder persists through editable draft reopen', (
    tester,
  ) async {
    final initial = FocusJourneyDraft(
      title: 'Focus',
      preparation: guided(),
      holds: [hold(10)],
    );
    FocusJourneyDraft? saved;
    await show(tester, initial, onSaveDraft: (draft) => saved = draft);
    final editor = find.byType(IntervalCueSettings);
    await tester.ensureVisible(editor);
    final toggle = find.descendant(
      of: editor,
      matching: find.byType(SwitchListTile),
    );
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await tap(tester, toggle);
    expect(
      tester.widget<IntervalCueSettings>(editor).value!.kind,
      IntervalCueKind.gong,
    );
    await tap(tester, find.text('Save editable draft'));
    expect(saved?.holds.single.intervalCue?.minutes, 5);
    final persisted = FocusJourneyDraft.decode(saved!.encode());
    await tester.pumpWidget(const SizedBox());
    await show(tester, persisted, onSaveDraft: (draft) => saved = draft);
    await tester.ensureVisible(editor);
    expect(
      tester.widget<IntervalCueSettings>(editor).value!.kind,
      IntervalCueKind.gong,
    );
    await tap(
      tester,
      find.descendant(of: editor, matching: find.byType(SwitchListTile)),
    );
    await tap(tester, find.text('Save editable draft'));
    expect(saved?.holds.single.intervalCue, isNull);
  });

  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    testWidgets(
      'role-aware chooser filters all unrelated roles and preserves selected legacy references $locale',
      (tester) async {
        final copy = lookupAppLocalizations(locale);
        final adapter = FocusJourneyCopy(copy);
        final template = LocalAudio(
          '1' * 64,
          'wav',
          'Scripted accepted take',
          MediaRole.narration,
          12,
          null,
          null,
          MediaOrigin.templateTake,
        );
        final legacyTake = LocalAudio(
          '2' * 64,
          'wav',
          'Legacy accepted take',
          MediaRole.narration,
          12,
        );
        final ambient = LocalAudio(
          '3' * 64,
          'wav',
          'Ambient audio',
          MediaRole.ambience,
          12,
        );
        final affirmation = LocalAudio(
          '4' * 64,
          'wav',
          'Affirmation source',
          MediaRole.affirmation,
          12,
        );
        final mixed = LocalAudio(
          '5' * 64,
          'wav',
          'Mixed source',
          MediaRole.completeRecording,
          12,
        );
        final badBed = LocalAudio(
          '6' * 64,
          'wav',
          'Incorrect scripted bed role',
          MediaRole.signalBed,
          12,
          null,
          null,
          MediaOrigin.templateTake,
        );
        final excerpt = LocalAudio(
          '7' * 64,
          'wav',
          'Deliberate narration excerpt',
          MediaRole.narration,
          12,
          null,
          null,
          MediaOrigin.excerpt,
        );
        final inventory = {
          ...library,
          for (final item in [
            template,
            legacyTake,
            ambient,
            affirmation,
            mixed,
            badBed,
            excerpt,
          ])
            item.key: item,
        };
        final draft = FocusJourneyDraft(
          title: 'Saved legacy choices',
          preparation: guided().withStep(
            PreparationStep(
              part: PreparationPart.comfort,
              option: PreparationOption.full,
              mode: PreparationMode.guided,
              durationFrames: f(30),
              clips: [PreparationClip(audioKey: legacyTake.key)],
            ),
          ),
          holds: [
            FocusJourneyHold(
              level: 10,
              durationFrames: f(300),
              bed: JourneyBedReference(
                audioKey: ambient.key,
                origin: JourneyBedOrigin.local,
              ),
              sweepToNext: true,
            ),
            hold(12),
          ],
        );
        FocusJourneyDraft? saved;
        await tester.binding.setSurfaceSize(const Size(700, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: FocusJourneySetupPage(
              initial: draft,
              catalog: catalog,
              library: inventory,
              acceptedTakeKeys: {legacyTake.key, excerpt.key},
              copy: adapter.label,
              onSaveDraft: (v) => saved = v,
            ),
          ),
        );
        await tester.pumpAndSettle();
        AudioSourceChooser<String> choice(String key) =>
            tester.widget<AudioSourceChooser<String>>(find.byKey(ValueKey(key)));
        Map<String, String> options(String key) => {
          for (final item in choice(key).libraryChoices) item.value: item.title,
        };
        final ordinary = options('prep-clip-preparation');
        expect(ordinary.keys, containsAll([guide.key, excerpt.key]));
        expect(
          ordinary.keys,
          isNot(
            containsAny([
              template.key,
              legacyTake.key,
              ambient.key,
              affirmation.key,
              mixed.key,
              badBed.key,
              custom.key,
            ]),
          ),
        );
        expect(choice('prep-clip-body-comfort').selection?.value, legacyTake.key);
        expect(
          choice('prep-clip-body-comfort').selection?.title,
          contains(copy.fjLegacySelected),
        );
        final prep = options('prep-bed-body-comfort');
        expect(prep.keys, contains('local:${ambient.key}'));
        expect(
          prep.keys,
          isNot(
            containsAny(
              [
                template,
                legacyTake,
                affirmation,
                mixed,
                badBed,
              ].map((a) => 'local:${a.key}'),
            ),
          ),
        );
        final heldChooser=find.byKey(const ValueKey('hold-bed-0'));
        final heldGain=find.byKey(const ValueKey('hold-bed-gain-0'));
        expect(tester.getTopLeft(heldGain).dy-tester.getBottomLeft(heldChooser).dy,
          inInclusiveRange(0,35));
        final held = choice('hold-bed-0');
        expect(held.selection?.value, 'local:${ambient.key}');
        expect(held.selection?.title, contains(copy.fjLegacySelected));
        final fresh = options('hold-bed-1');
        expect(fresh.keys, contains('local:${custom.key}'));
        expect(
          fresh.keys,
          isNot(
            containsAny(
              [
                ambient,
                template,
                legacyTake,
                affirmation,
                mixed,
                badBed,
              ].map((a) => 'local:${a.key}'),
            ),
          ),
        );
        expect(find.text(copy.fjLegacySourceHelp), findsWidgets);
        await tap(tester, find.descendant(
          of: find.byKey(const ValueKey('prep-clip-preparation')),
          matching: find.widgetWithText(OutlinedButton, copy.audioSourceLibrary),
        ));
        final dialog = find.byType(AlertDialog);
        expect(find.descendant(of:dialog, matching:find.text(guide.title)), findsOneWidget);
        expect(find.descendant(of:dialog, matching:find.text(ambient.title)), findsNothing);
        expect(find.descendant(of:dialog, matching:find.text(legacyTake.title)), findsNothing);
        await tap(tester, find.descendant(of:dialog, matching:find.text(copy.cancel)));
        await tap(tester, find.text(copy.fjSaveDraft));
        expect(saved!.toJson(), draft.toJson());
        expect(inventory[legacyTake.key]?.role, MediaRole.narration);
        expect(inventory[ambient.key]?.role, MediaRole.ambience);
      },
    );
  }

  testWidgets(
    'matching downloaded catalog entries have explicit repair without clearing checked motion',
    (tester) async {
      final exact = catalog
          .choicesFor(10)
          .firstWhere(
            (b) => b.sha == '1bbb9e8576f2a7e09ddc305a77469294481c26b02a0148be75387b960911635d',
          );
      final ref = JourneyBedReference(
        audioKey: exact.key,
        origin: JourneyBedOrigin.local,
      );
      FocusJourneyDraft? saved;
      FocusJourneyCompilation? compiled;
      await show(
        tester,
        FocusJourneyDraft(
          title: 'Legacy downloaded entry',
          preparation: guided(),
          preparationBeds: {
            PreparationPart.comfort: JourneyPreparationBed(bed: ref, gain: .4),
          },
          holds: [
            FocusJourneyHold(
              level: 10,
              durationFrames: f(300),
              bed: ref,
              bedGain: .5,
              sweepToNext: true,
            ),
            hold(12),
          ],
        ),
        onSaveDraft: (v) => saved = v,
        onContinue: (v) => compiled = v,
      );
      expect(find.text('Matching catalog audio'), findsWidgets);
      final prepChooser=find.byKey(const ValueKey('prep-bed-body-comfort'));
      final prepGain=find.byKey(const ValueKey('prep-bed-gain-body-comfort'));
      expect(tester.getTopLeft(prepGain).dy-tester.getBottomLeft(prepChooser).dy,
          inInclusiveRange(0,35));

      await tap(
        tester,
        find.byKey(const ValueKey('prep-verified-body-comfort')),
      );
      await tap(tester, find.byKey(const ValueKey('hold-verified-0')));
      expect(saved, isNull);
      await tap(tester, find.text('Save editable draft'));
      expect(saved!.preparationBeds[PreparationPart.comfort]!.level, 10);
      expect(saved!.preparationBeds[PreparationPart.comfort]!.gain, .4);
      expect(saved!.holds.first.bed!.origin, JourneyBedOrigin.catalog);
      expect(saved!.holds.first.bedGain, .5);
      expect(saved!.holds.first.sweepToNext, true);
      await tap(tester, find.text('Review journey'));
      await tap(tester, find.text('Continue with reviewed timeline'));
      expect(compiled!.timeline.blocks[6].sweepToNext, true);
      expect(compiled!.timeline.blocks[6].focusLevel, 10);
      expect(compiled!.catalogBeds[exact.key], exact);
    },
  );
  testWidgets(
    'explicit preparation bed selections are retained and cleared by silence',
    (tester) async {
      FocusJourneyDraft? saved;
      FocusJourneyCompilation? reviewed;
      await show(
        tester,
        FocusJourneyDraft(
          title: 'Editable preparation',
          preparation: guided(),
          holds: [hold(10)],
        ),
        onSaveDraft: (draft) => saved = draft,
        onContinue: (value) => reviewed = value,
      );
      await select(tester, 'prep-bed-body-comfort', 'Focus 10 · Farfield');
      await select(
        tester,
        'prep-bed-preparation',
        'User-owned bed: Synthetic custom bed',
      );
      await tap(tester, find.text('Save editable draft'));
      expect(saved!.preparationBeds[PreparationPart.comfort]!.level, 10);
      expect(
        saved!.preparationBeds[PreparationPart.box]!.bed.audioKey,
        custom.key,
      );
      await tap(tester, find.text('Review journey'));
      await tap(tester, find.text('Continue with reviewed timeline'));
      expect(reviewed!.timeline.blocks.first.focusLevel, 10);
      await select(tester, 'prep-mode-body-comfort', 'Silent interval');
      await tap(tester, find.text('Save editable draft'));
      expect(
        saved!.preparationBeds.containsKey(PreparationPart.comfort),
        isFalse,
      );
      expect(
        saved!.preparationBeds[PreparationPart.box]!.bed.audioKey,
        custom.key,
      );
    },
  );

  testWidgets('default full guided is editable but not silently compiled', (
    tester,
  ) async {
    FocusJourneyDraft? saved;
    FocusJourneyCompilation? compiled;
    await show(
      tester,
      FocusJourneyDraft.starter(title: 'Draft', target: 18, catalog: catalog),
      onSaveDraft: (draft) => saved = draft,
      onContinue: (review) => compiled = review,
    );
    expect(find.text('Injected journey title'), findsOneWidget);
    await tap(tester, find.text('Save editable draft'));
    expect(
      saved!.preparation.steps.every(
        (step) => step.mode == PreparationMode.guided,
      ),
      true,
    );
    expect(saved!.holds.map((h) => h.level), [10, 12, 15, 18]);
    expect(saved!.holds.last.bed, isNull);
    await tap(tester, find.text('Review journey'));
    expect(
      find.textContaining('Choose or record guided narration for Settle in'),
      findsOneWidget,
    );
    expect(compiled, isNull);
    expect(find.text('Continue with reviewed timeline'), findsNothing);
  });

  testWidgets(
    'adjusts preparation and ordered holds, saves, reviews, and returns existing timeline',
    (tester) async {
      FocusJourneyDraft? saved;
      FocusJourneyCompilation? compiled;
      await show(
        tester,
        FocusJourneyDraft(
          title: 'My journey',
          preparation: guided(),
          holds: [hold(10), hold(12), hold(15)],
        ),
        onSaveDraft: (draft) => saved = draft,
        onContinue: (review) => compiled = review,
      );
      await select(tester, 'prep-option-relaxation', 'Short');
      await select(tester, 'prep-mode-relaxation', 'Silent interval');
      final relaxation = find.byKey(
        const ValueKey('prep-duration-relaxation-short-silent'),
      );
      await tester.ensureVisible(relaxation);
      await tester.pumpAndSettle();
      await tester.enterText(relaxation, '45');
      await tester.pumpAndSettle();

      await select(tester, 'prep-option-energy-ball', 'Omit');
      final card = find.byKey(const ValueKey('hold-card-2'));
      final up = find.descendant(
        of: card,
        matching: find.byTooltip('Move earlier'),
      );
      await tap(tester, up);

      await tap(tester, find.text('Save editable draft'));
      expect(saved!.holds.map((h) => h.level), [10, 15, 12]);
      expect(saved!.preparation.steps[2].option, PreparationOption.short);
      expect(saved!.preparation.steps[2].mode, PreparationMode.silent);
      expect(saved!.preparation.steps[2].durationFrames, f(45));
      expect(saved!.preparation.steps[4].mode, PreparationMode.omitted);
      expect(
        FocusJourneyDraft.decode(saved!.encode()).toJson(),
        saved!.toJson(),
      );

      await tap(tester, find.text('Review journey'));
      expect(find.text('Reviewed timeline is ready.'), findsOneWidget);
      await tap(tester, find.text('Continue with reviewed timeline'));
      expect(compiled!.timeline.blocks.length, 8);
      expect(compiled!.timeline.blocks[2].isSourceFree, true);
      expect(compiled!.timeline.blocks.skip(5).map((b) => b.focusLevel), [
        10,
        15,
        12,
      ]);
      expect(
        compiled!.timeline.blocks.skip(5).every((b) => b.voices.isEmpty),
        true,
      );
      expect(compiled!.stopFrame, f(345));
    },
  );

  testWidgets('target 18 remains actionable missing and never falls back', (
    tester,
  ) async {
    final starter = FocusJourneyDraft.starter(
      title: '18',
      target: 18,
      catalog: catalog,
    );
    await show(
      tester,
      FocusJourneyDraft(
        title: starter.title,
        preparation: guided(),
        holds: starter.holds,
      ),
      onContinue: (_) => fail('Unavailable Focus 18 must not compile.'),
    );
    expect(find.textContaining('No pinned bed for this level'), findsOneWidget);
    await tap(tester, find.text('Review journey'));
    expect(
      find.textContaining('Choose the exact Focus 18 bed before playing'),
      findsOneWidget,
    );
    expect(find.text('Continue with reviewed timeline'), findsNothing);
  });

  testWidgets(
    'an explicit local selection enables a higher custom level without verified sweep metadata',
    (tester) async {
      FocusJourneyCompilation? compiled;
      await show(
        tester,
        FocusJourneyDraft(
          title: 'Custom progression',
          preparation: guided(),
          holds: [hold(10)],
        ),
        onContinue: (review) => compiled = review,
      );
      final input = find.byKey(const ValueKey('custom-hold-level'));
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, '42');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Add user-defined hold'));
      await select(
        tester,
        'hold-bed-1',
        'User-owned bed: Synthetic custom bed',
      );
      await tap(tester, find.text('Review journey'));
      await tap(tester, find.text('Continue with reviewed timeline'));
      expect(compiled!.timeline.blocks.last.title, 'Focus 42 · User-owned bed');
      expect(compiled!.timeline.blocks.last.bedKey, custom.key);
      expect(compiled!.timeline.blocks.last.focusLevel, isNull);
      expect(compiled!.sweeps, isEmpty);
    },
  );
}
