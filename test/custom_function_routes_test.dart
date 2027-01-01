// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/custom_function_authoring_page.dart';
import 'package:ocf_preview/custom_function_files.dart';
import 'package:ocf_preview/custom_function_library.dart';
import 'package:ocf_preview/custom_function_practice.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_setup_page.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/custom_function_store.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/custom_function_copy.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
import 'package:ocf_preview/settings_dropdown.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/welcome.dart';

final class _DeniedNetwork extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('Offline test.');
  }
}

class _ProjectionBundle extends CachingAssetBundle {
  _ProjectionBundle(this.path, this.bytes);
  final String path;
  final Uint8List bytes;
  @override
  Future<ByteData> load(String key) async {
    if (key != path) throw const FormatException('Unexpected projection key.');
    return ByteData.sublistView(bytes);
  }
}

final class _Picker implements CustomFunctionFiles {
  _Picker(this.root, this.recipe);
  final Directory root;
  final CustomFunctionRecipe recipe;
  bool cancel = false;
  int exports = 0;
  @override
  Future<CustomFunctionRecipe?> pick(String fileType) async {
    if (cancel) return null;
    final file = File('${root.path}/outside-recipe.json');
    await writeCustomFunctionRecipe(file, recipe);
    return readCustomFunctionRecipe(file);
  }

  @override
  Future<bool> export(CustomFunctionRecipe value, String fileType) async {
    exports++;
    await writeCustomFunctionRecipe(File('${root.path}/exported.json'), value);
    return true;
  }
}

Future<void> _until(
  WidgetTester tester,
  bool Function() done,
  String step,
) async {
  for (var i = 0; i < 140 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
  if (!done()) {
    print(
      'Timed out $step; visible labels: ${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data).whereType<String>().take(30).toList()}',
    );
  }
  expect(done(), true, reason: step);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _until(tester, () => finder.evaluate().length == 1, 'find $finder');
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  await tester.pump(const Duration(milliseconds: 400));
}

Widget _app(Widget child, Locale locale) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

/// Tiny non-musical synthetic test PCM; never use user media.
Future<File> _wav(Directory root, String name, int sample) async {
  const frames = 48000;
  final bytes = ByteData(44 + frames * 4);
  void text(int offset, String s) {
    for (final (i, c) in s.codeUnits.indexed) bytes.setUint8(offset + i, c);
  }

  text(0, 'RIFF');
  bytes.setUint32(4, bytes.lengthInBytes - 8, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 2, Endian.little);
  bytes.setUint32(24, 48000, Endian.little);
  bytes.setUint32(28, 48000 * 4, Endian.little);
  bytes.setUint16(32, 4, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, frames * 4, Endian.little);
  for (var i = 0; i < frames; i++) {
    bytes.setInt16(44 + i * 4, i.isEven ? sample : -sample, Endian.little);
    bytes.setInt16(46 + i * 4, i.isEven ? sample : -sample, Endian.little);
  }
  return File('${root.path}/$name.wav')
      .writeAsBytes(bytes.buffer.asUint8List());
}

void main() {
  final fixture = Platform.environment['OCF_FJ_NATIVE_FIXTURE'];
  final isolated =
      Platform.isLinux &&
      (fixture ?? '').startsWith('/tmp/ocf-fj-native.') &&
      Platform.environment['OCF_FJ_PACED_NULL'] == '1' &&
      Platform.environment['XDG_DATA_HOME'] == '$fixture/data' &&
      Platform.environment['XDG_CONFIG_HOME'] == '$fixture/config';
  final en = lookupAppLocalizations(const Locale('en'));
  final timing = File('assets/personal/en-US.json').readAsStringSync();
  final standard = CustomFunctionStarter.fromBundledCatalog(timing);
  CustomFunctionRecipe make(CustomFunctionStarter starter, String title) =>
      CustomFunctionRecipe.create(
        title: title,
        template: starter.ref,
        slots: {
          for (final slot in CustomFunctionSlot.values)
            slot: CustomFunctionWording('Synthetic ${slot.name}', []),
        },
        cues: [],
      );

  test('complete authoring/setup copy across admitted locale choices', () {
    for (final locale in const [
      Locale('en'),
      Locale('es'),
      Locale('pt', 'BR'),
      Locale('fr'),
    ]) {
      final c = lookupAppLocalizations(locale);
      final words = CustomFunctionCopy(c);
      for (final key in CustomFunctionAuthoringText.values) {
        expect(words.authoring(key), isNotEmpty);
      }
      for (final key in CustomFunctionSetupText.values) {
        expect(words.setup(key), isNotEmpty);
      }
      final create = appHelpGuides(c)
          .singleWhere((article) => article.id == 'app-create');
      expect(
        create.sections
            .singleWhere((s) => s.id == 'custom-function-templates')
            .blocks
            .single
            .text,
        c.cfHelpTemplates,
      );
      expect(
        create.sections
            .singleWhere((s) => s.id == 'focus-journey-templates')
            .blocks
            .first
            .text,
        c.fjHelpTemplates,
      );
      if (locale.languageCode != 'en') expect(c.cfTitle, isNot(en.cfTitle));
    }
  });

  test('actual staged ES, PT-BR and FR custom starter projections retain exact shared identities', () async {
    final staged = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES']!;
    final englishRecipe = make(standard, 'Synthetic English');
    final englishPrompts = standard.recordingPrompts(englishRecipe);
    for (final locale in ['es', 'pt-BR', 'fr']) {
      final path = 'assets/personal/provisional/$locale.json';
      final bytes = File('$staged/$path').readAsBytesSync();
      expect(sha256.convert(bytes).toString(), regularLocalizedAssets[path]);
      final loader = PersonalDraftLoader(
        receipts: {
          locale: (
            sha256: regularLocalizedAssets[path]!,
            coreRevision: regularLocaleCoreRevision(locale),
          ),
        },
        bundle: _ProjectionBundle(path, bytes),
      );
      final starter = await CustomFunctionStarter.fromAdmittedProjection(
        timing,
        locale: locale,
        admittedLoader: loader,
      );
      final recipe = make(starter, 'Synthetic $locale');
      expect(
        CustomFunctionRecipe.decode(recipe.encode()).template
            .matches(starter.ref),
        isTrue,
      );
      for (final e
          in starter
              .recordingPrompts(recipe)
              .entries
              .where((e) => e.value.slot == null)) {
        expect(e.value.identity.locale, locale);
        expect(
          e.value.identity.resource,
          englishPrompts[e.key]!.identity.resource,
        );
        expect(e.value.wording, isNotEmpty);
      }
      expect(starter.ref.digest, isNot(standard.ref.digest));
    }
  }, skip: Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'] == null);

  test('replacement rejects omitted Focus10, forged/tampered sources and official plan opt-out', () async {
    final official = PersonalFunctionCatalog.decode(timing).functions.first;
    expect(
      () => official.requiredPrompts(customPreparation: true),
      throwsFormatException,
    );
    expect(
      () => official.place({}, customPreparation: true),
      throwsFormatException,
    );
    if (!isolated) return;
    final root = Directory('$fixture/custom-prep-security')
      ..createSync(recursive: true);
    final library = ManagedLibrary(root);
    final recipe = make(standard, 'Prep verification');
    final base = CustomFunctionPractice(
      library: library,
      starter: standard,
      recipe: recipe,
    );
    await base.saveRecipe();
    final guide = await library.importFile(
      await _wav(root, 'voice', 305),
      'Test-only narration.wav',
      MediaRole.narration,
    );
    final bed = await library.importFile(
      await _wav(root, 'bed', 400),
      'Test-only bed.wav',
      MediaRole.signalBed,
    );
    final omit = PreparationPlan([
      for (final part in PreparationPart.values)
        PreparationStep(
          part: part,
          option: PreparationOption.off,
          mode: PreparationMode.omitted,
        ),
    ]);
    await expectLater(
      base.withPreparation(omit, null).verifyPreparation(),
      throwsFormatException,
    );
    final selected = omit.withStep(
      PreparationStep(
        part: PreparationPart.focusTen,
        option: PreparationOption.full,
        mode: PreparationMode.guided,
        clips: [PreparationClip(audioKey: guide.key)],
      ),
    );
    final changed = base.withPreparation(selected, null);
    final valid = await changed.verifyPreparation();
    expect(valid!.blocks.single.fixedFrames, timelineRate);
    for (final prompt in changed.prompts(CustomFunctionEnding.waking).values) {
      await PersonalTakeIndex(root).accept(prompt.identity, guide);
    }
    final assembled = await changed.assemble(
      ending: CustomFunctionEnding.waking,
      focus10Key: bed.key,
      focus11Key: bed.key,
      sectionTitle: (s) => s,
    );
    expect(assembled.timeline.practicedFunctionId, isNull);
    expect(assembled.timeline.blocks[1].title, PreparationPart.focusTen.label);
    expect(assembled.timeline.blocks[1].bedKey, isNull);
    expect(assembled.timeline.blocks[2].title, 'open');
    final forged = selected.withStep(
      PreparationStep(
        part: PreparationPart.focusTen,
        option: PreparationOption.full,
        mode: PreparationMode.guided,
        clips: [
          PreparationClip(
            audioKey: guide.key,
            sharedPrompt: (
              resource: 'hplus.shared.focus10.ready',
              locale: 'fr',
              sourceRevision: 'a' * 64,
              wordingRevision: 'b' * 64,
            ),
          ),
        ],
      ),
    );
    await expectLater(
      base.withPreparation(forged, null).verifyPreparation(),
      throwsFormatException,
    );
    await File(library.pathOf(guide)).writeAsString('tampered fixture only');
    await expectLater(changed.verifyPreparation(), throwsFormatException);
  }, skip: !isolated);

  testWidgets(
    'actual Create authoring, saved exact revision, recorder, native timeline and no learning',
    (t) async {
      final root = Directory('$fixture/custom-real-route')
        ..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final store = CustomFunctionRecipeStore(root);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      final guard = _DeniedNetwork();
      HttpOverrides.global = guard;
      addTearDown(() => HttpOverrides.global = null);
      late LocalAudio guide, ordinaryGuide, bed;
      await t.runAsync(() async {
        await welcome.dismiss();
        await stereo.dismiss();
        guide = await library.importFile(
          await _wav(root, 'voice', 127),
          'Synthetic voice.wav',
          MediaRole.narration,
        );
        ordinaryGuide = await library.importFile(
          await _wav(root, 'ordinary-guide', 151),
          'Synthetic ordinary narration.wav',
          MediaRole.narration,
        );
        bed = await library.importFile(
          await _wav(root, 'bed', 210),
          'Synthetic bed.wav',
          MediaRole.signalBed,
        );
      });
      late NativeEngine engine;
      await t.binding.setSurfaceSize(const Size(480, 1050));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(() async {
        await t.pumpWidget(
          _app(
            ListeningPage(
              createEngine: () => engine = NativeEngine(),
              openLibrary: () async => library,
              themeMode: ThemeMode.system,
              onThemeChanged: null,
              welcome: welcome,
              stereoPrompt: stereo,
            ),
            const Locale('en'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _tap(
        t,
        find.byWidgetPredicate(
          (w) => w is NavigationDestination && w.label == en.tabCreate,
        ),
      );
      final create = find.widgetWithText(OutlinedButton, en.cfTitle);
      await _until(
        t,
        () =>
            create.evaluate().length == 1 &&
            t.widget<OutlinedButton>(create).onPressed != null,
        'Create custom ready',
      );
      await _tap(t, create);
      await _until(
        t,
        () => find.text(en.cfEmpty).evaluate().isNotEmpty,
        'empty custom shelf',
      );
      await _tap(t, find.text(en.cfNew));
      await _until(
        t,
        () => find.byType(CustomFunctionAuthoringPage).evaluate().length == 1,
        'actual custom authoring route',
      );
      for (final row in [
        ('name', 'My synthetic function'),
        ('slot.opener', 'Synthetic opening words'),
        ('slot.body', 'Synthetic body words'),
        ('slot.closer', 'Synthetic closing words'),
      ]) {
        final field = find.byKey(ValueKey(row.$1));
        await t.ensureVisible(field);
        await t.enterText(field, row.$2);
      }
      await _tap(t, find.text(en.cfAddCue));
      for (final row in [
        ('role', 'Demonstration'),
        ('display', 'SYNTHETIC'),
        ('spoken', 'Synthetic'),
      ]) {
        final field = find.byKey(ValueKey('cue.custom-1.${row.$1}'));
        await t.ensureVisible(field);
        await t.enterText(field, row.$2);
      }
      await _tap(t, find.byKey(const ValueKey('cue.custom-1.body')));
      await _tap(t, find.text(en.cfReview));
      await _until(
        t,
        () => find.text(en.cfOrderedSections).evaluate().isNotEmpty,
        'review ordered starter blocks',
      );
      expect(await t.runAsync(store.list), isEmpty);
      await _tap(t, find.text(en.cfSave));
      await _until(
        t,
        () => find.byType(CustomFunctionAuthoringPage).evaluate().isEmpty,
        'saved authoring returned to shelf',
      );
      final saved = (await t.runAsync(store.list))!.single;
      expect(
        saved.slots[CustomFunctionSlot.body]!.text,
        'Synthetic body words',
      );
      expect(saved.cues.single.display, 'SYNTHETIC');
      expect(saved.cues.single.spoken, 'Synthetic');
      await _tap(t, find.text(en.cfPrepare));
      await _until(
        t,
        () => find.byType(CustomFunctionSetupPage).evaluate().length == 1,
        'actual custom recording setup',
      );
      final setup = t.widget<CustomFunctionSetupPage>(
        find.byType(CustomFunctionSetupPage),
      );
      final practice = setup.practice;
      expect(practice.recipe.revision, saved.revision);
      final opener = practice
          .prompts(CustomFunctionEnding.waking)
          .entries
          .singleWhere((e) => e.value.slot == CustomFunctionSlot.opener);
      final setupScroll = find
          .descendant(
            of: find.byType(CustomFunctionSetupPage),
            matching: find.byType(Scrollable),
          )
          .first;
      final refresh = find.widgetWithText(OutlinedButton, en.cfRefresh);
      // The extra Generate live buttons can push the first take beyond
      // the lazy ListView's initial viewport on narrow displays.
      await _until(
        t,
        () => refresh.evaluate().isNotEmpty &&
            t.widget<OutlinedButton>(refresh).onPressed != null,
        'setup ready to record',
      );
      final recorder = find.byKey(ValueKey('record.${opener.key}'));
      await t.scrollUntilVisible(recorder, 220, scrollable: setupScroll);
      await _until(
        t,
        () =>
            recorder.evaluate().length == 1 &&
            t.widget<TextButton>(recorder).onPressed != null,
        'exact opener action',
      );
      await _tap(t, recorder);
      await _until(
        t,
        () => find.byType(RecordingPage).evaluate().length == 1,
        'actual recorder opened',
      );
      final recorded = t.widget<RecordingPage>(find.byType(RecordingPage));
      expect(recorded.guided!.prompt, opener.value.identity);
      expect(recorded.guided!.wording, 'Synthetic opening words');
      Navigator.of(t.element(find.byType(RecordingPage))).pop();
      await t.pump(const Duration(milliseconds: 400));
      await _until(
        t,
        () => find.byType(RecordingPage).evaluate().isEmpty,
        'recorder cancelled',
      );
      await t.scrollUntilVisible(refresh, -260, scrollable: setupScroll);
      await _until(
        t,
        () => t.widget<OutlinedButton>(refresh).onPressed != null,
        'setup reloaded',
      );
      expect(
        (await t.runAsync(() => PersonalTakeIndex(root).entries()))!,
        isEmpty,
      );
      // Only test-owned accepted synthetic narration; the production recorder
      // was opened, not asked to access a physical microphone.
      await t.runAsync(() async {
        for (final prompt
            in practice.prompts(CustomFunctionEnding.waking).values) {
          await PersonalTakeIndex(root).accept(prompt.identity, guide);
        }
      });
      await _tap(t, find.text(en.cfRefresh));
      final count = practice.prompts(CustomFunctionEnding.waking).length;
      await _until(
        t,
        () => t.widget<OutlinedButton>(refresh).onPressed != null,
        'refresh complete',
      );
      await t.scrollUntilVisible(
        find.text(en.pfReadyCount(count, count)),
        -280,
        scrollable: setupScroll,
      );
      await _until(
        t,
        () => find.text(en.pfReadyCount(count, count)).evaluate().isNotEmpty,
        'verified synthetic takes ready',
      );
      final customPrep = find.text(en.cfPreparationCustom);
      await t.scrollUntilVisible(customPrep, -400, scrollable: setupScroll);
      await _tap(t, customPrep);
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
        'actual reusable preparation-only editor',
      );
      final prepPage = t.widget<FocusJourneySetupPage>(
        find.byType(FocusJourneySetupPage),
      );
      expect(prepPage.preparationOnly, isTrue);
      expect(find.byKey(const ValueKey('journey-target')), findsNothing);
      final focusOptions = t.widget<SettingsDropdown<PreparationOption>>(
        find.byKey(const ValueKey('prep-option-focus-ten')),
      );
      expect(focusOptions.options.containsKey(PreparationOption.off), isFalse);
      Future<void> selectPrep(String key, String text) async {
        final control = find.byKey(ValueKey(key));
        await _tap(
          t,
          key.startsWith('prep-clip-')
              ? find.descendant(
                  of: control,
                  matching: find.text(en.audioSourceLibrary),
                )
              : control,
        );
        await t.tap(find.text(text).last);
        await t.pumpAndSettle();
      }

      await selectPrep('prep-option-body-comfort', en.fjOptionOff);
      await selectPrep('prep-option-relaxation', en.fjOptionShort);
      await selectPrep('prep-mode-relaxation', en.fjSilent);
      for (final part in ['resonant-tuning', 'energy-ball', 'focus-ten']) {
        final menu = t.widget<AudioSourceChooser<String>>(
          find.byKey(ValueKey('prep-clip-$part')),
        );
        // The accepted scripted marker must remain in exact shared prompts;
        // it cannot be picked as unrelated generic narration.
        final eligible = menu.libraryChoices.map((choice) => choice.value);
        expect(eligible, isNot(contains(guide.key)));
        expect(eligible, contains(ordinaryGuide.key));
        await selectPrep('prep-clip-$part', ordinaryGuide.title);
      }
      await _tap(t, find.text(en.cfPrepReview));
      await _until(
        t,
        () => find.text(en.cfPrepReady).evaluate().length == 1,
        'actual verified custom preparation ready',
      );
      await _tap(t, find.text(en.cfPrepUse));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().isEmpty,
        'reviewed preparation replaces original standard blocks',
      );
      final live = Platform.environment['OCF_FARFIELD_PACED_NULL'] == '1';
      for (final level in [10, 11]) {
        final field = find.byKey(ValueKey('custom-source-$level'));
        await t.scrollUntilVisible(field, -300, scrollable: setupScroll);
        if (live && level == 11) {
          await _tap(t, find.descendant(
            of: field,
            matching: find.byKey(const ValueKey('farfield-live-picker')),
          ));
          await t.enterText(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(EditableText),
            ),
            'Original Human Plus',
          );
          await t.pumpAndSettle();
          await _tap(t, find.text('Focus 11 · Original Human Plus'));
          continue;
        }
        await _tap(
          t,
          find.descendant(
            of: field,
            matching: find.text(en.audioSourceLibrary),
          ),
        );
        await _tap(
          t,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(bed.title),
          ),
        );
      }
      final assemble = find.byKey(const ValueKey('custom-assemble'));
      await t.scrollUntilVisible(
        assemble,
        600,
        scrollable: setupScroll,
        maxScrolls: 80,
      );

      await _until(
        t,
        () => t.widget<FilledButton>(assemble).onPressed != null,
        'review enabled',
      );
      await _tap(t, assemble);
      await _until(
        t,
        () => find.byType(TimelinePage).evaluate().length == 1,
        'ordinary native timeline',
      );
      final timeline = t
          .widget<TimelinePage>(find.byType(TimelinePage))
          .starter!;
      if (live) {
        expect(
          timeline.blocks.map((b) => b.bedKey),
          containsAll([bed.key, 'ocf-farfield:focus-11-original-human-plus']),
        );
      }
      expect(timeline.practicedFunctionId, isNull);
      expect(timeline.templateOrigin, isNull);
      expect(timeline.blocks.map((b) => b.title), contains(en.pfBlockOpener));
      expect(timeline.blocks.map((b) => b.title), contains(en.pfBlockCloser));
      final open = timeline.blocks.indexWhere(
        (b) => b.title == en.pfBlockOpenFocusEleven,
      );
      final beforeOpen = timeline.blocks.sublist(1, open);
      expect(
        beforeOpen.map((b) => b.title),
        containsAllInOrder([
          en.fjPartPreparation,
          en.fjPartRelaxation,
          en.fjPartResonantTuning,
          en.fjPartEnergyBall,
          en.fjPartFocusTen,
        ]),
      );
      expect(beforeOpen.every((b) => b.bedKey == null), isTrue);
      expect(
        beforeOpen
            .where((b) => b.title == en.fjPartResonantTuning)
            .single
            .voices
            .single
            .audioKey,
        ordinaryGuide.key,
      );
      expect(
        beforeOpen
            .where((b) => b.title == en.fjPartPreparation)
            .expand((b) => b.voices)
            .every((voice) => voice.audioKey == guide.key),
        true,
      );
      expect(beforeOpen.any((b) => b.title == en.pfBlockSettleIn), isFalse);
      expect(
        beforeOpen
            .where((b) => b.title == en.fjPartRelaxation)
            .single
            .fixedFrames,
        30 * timelineRate,
      );
      expect(
        beforeOpen.where((b) => b.title == en.fjPartRelaxation).single.voices,
        isEmpty,
      );
      await _tap(t, find.text(en.timelinePlay));
      await _until(
        t,
        () => engine.state == PlaybackState.playing,
        'custom native playback',
      );
      await _until(
        t,
        () => find.text(en.playerRestart).evaluate().isNotEmpty,
        'stop playback',
      );
      await _tap(t, find.text(en.playerRestart));
      await _until(
        t,
        () => engine.state != PlaybackState.playing,
        'native stopped',
      );
      expect(guard.attempts, 0);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
    skip: !isolated,
  );

  testWidgets('custom recipe review, explicit save, export and cancellation', (
    t,
  ) async {
    final root = Directory('$fixture/custom-import')
      ..createSync(recursive: true);
    final library = ManagedLibrary(root);
    final store = CustomFunctionRecipeStore(root);
    final recipe = make(standard, 'Portable function');
    final picker = _Picker(root, recipe);
    final engine = NativeEngine();
    addTearDown(engine.dispose);
    await t.binding.setSurfaceSize(const Size(480, 1050));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() async {
      await t.pumpWidget(
        _app(
          CustomFunctionLibraryPage(
            library: library,
            engine: engine,
            locale: 'en-US',
            files: picker,
            loadTiming: () async => timing,
          ),
          const Locale('en'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await _until(t, () => find.text(en.cfEmpty).evaluate().isNotEmpty, 'empty');
    picker.cancel = true;
    await _tap(t, find.text(en.cfImport));
    await _until(
      t,
      () => find.text(en.fjCancelled).evaluate().isNotEmpty,
      'picker cancel',
    );
    expect(await t.runAsync(store.list), isEmpty);
    picker.cancel = false;
    await _tap(t, find.text(en.cfImport));
    await _until(
      t,
      () => find.byType(AlertDialog).evaluate().length == 1,
      'review',
    );
    expect(await t.runAsync(store.list), isEmpty);
    expect(find.text(en.cfImportReview), findsOneWidget);
    await _tap(t, find.text(en.cancel));
    await _until(
      t,
      () => find.byType(AlertDialog).evaluate().isEmpty,
      'cancel review',
    );
    expect(await t.runAsync(store.list), isEmpty);
    await _tap(t, find.text(en.cfImport));
    await _until(
      t,
      () => find.byType(AlertDialog).evaluate().length == 1,
      'review again',
    );
    await _tap(t, find.text(en.cfSave));
    await _until(
      t,
      () => find.text(en.cfRecipeSaved).evaluate().isNotEmpty,
      'explicit save',
    );
    expect((await t.runAsync(store.list))!.single.encode(), recipe.encode());
    await _tap(t, find.text(en.cfExport));
    await _until(
      t,
      () => find.byType(AlertDialog).evaluate().length == 1,
      'export confirmation',
    );
    await _tap(t, find.text(en.cancel));
    await _until(
      t,
      () => find.byType(AlertDialog).evaluate().isEmpty,
      'cancel export',
    );
    expect(picker.exports, 0);
    await _tap(t, find.text(en.cfExport));
    await _until(
      t,
      () => find.byType(AlertDialog).evaluate().length == 1,
      'export review',
    );
    await _tap(
      t,
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text(en.cfExport),
          )
          .last,
    );
    await _until(
      t,
      () => find.text(en.cfRecipeExported).evaluate().isNotEmpty,
      'explicit export',
    );
    expect(picker.exports, 1);
    expect(
      (await t.runAsync(
        () => readCustomFunctionRecipe(File('${root.path}/exported.json')),
      ))!.encode(),
      recipe.encode(),
    );
    expect(engine.state, isNot(PlaybackState.playing));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  }, skip: !isolated);

  testWidgets(
    'admitted French starter opens exact French recorder, never English fallback',
    (t) async {
      final root = Directory('$fixture/custom-fr')..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final path = 'assets/personal/provisional/fr.json';
      final bytes = File(
        '${Platform.environment['OCF_REGULAR_LOCALE_FIXTURES']}/$path',
      ).readAsBytesSync();
      expect(sha256.convert(bytes).toString(), regularLocalizedAssets[path]);
      final loader = PersonalDraftLoader(
        receipts: {
          'fr': (
            sha256: regularLocalizedAssets[path]!,
            coreRevision: regularLocaleCoreRevision('fr'),
          ),
        },
        bundle: _ProjectionBundle(path, bytes),
      );
      final starter = await CustomFunctionStarter.fromAdmittedProjection(
        timing,
        locale: 'fr',
        admittedLoader: loader,
      );
      final recipe = make(starter, 'Fonction de test');
      final copy = lookupAppLocalizations(const Locale('fr'));
      await t.runAsync(() => CustomFunctionRecipeStore(root).save(recipe));
      await t.binding.setSurfaceSize(const Size(480, 1050));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(() async {
        await t.pumpWidget(
          _app(
            CustomFunctionLibraryPage(
              library: library,
              engine: engine,
              locale: 'fr',
              draftLoader: loader,
              loadTiming: () async => timing,
            ),
            const Locale('fr'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _until(
        t,
        () => find.text(recipe.title).evaluate().length == 1,
        'French shelf',
      );
      await _tap(t, find.text(copy.cfPrepare));
      await _until(
        t,
        () => find.byType(CustomFunctionSetupPage).evaluate().length == 1,
        'French recorder setup',
      );
      final setup = t.widget<CustomFunctionSetupPage>(
        find.byType(CustomFunctionSetupPage),
      );
      final shared = setup.practice
          .prompts(CustomFunctionEnding.waking)
          .entries
          .firstWhere((e) => e.value.slot == null);
      final action = find.byKey(ValueKey('record.${shared.key}'));
      await _until(
        t,
        () =>
            action.evaluate().length == 1 &&
            t.widget<TextButton>(action).onPressed != null,
        'French exact shared take',
      );
      await _tap(t, action);
      await _until(
        t,
        () => find.byType(RecordingPage).evaluate().length == 1,
        'French real recorder',
      );
      final rec = t.widget<RecordingPage>(find.byType(RecordingPage));
      expect(rec.guided!.prompt.locale, 'fr');
      expect(rec.guided!.prompt, shared.value.identity);
      expect(rec.guided!.wording, shared.value.wording);
      final english = standard.recordingPrompts(
        make(standard, 'Synthetic EN'),
      )[shared.key]!;
      expect(rec.guided!.wording, isNot(english.wording));
      Navigator.of(t.element(find.byType(RecordingPage))).pop();
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
    skip:
        !isolated ||
        Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'] == null,
  );
}
