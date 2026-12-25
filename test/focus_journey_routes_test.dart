// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_files.dart';
import 'package:ocf_preview/focus_journey_library.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
import 'package:ocf_preview/focus_journey_store.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/focus_journey_copy.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/shared_voice_setup.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';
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

final class _TestPicker implements FocusJourneyFiles {
  _TestPicker(this.root, this.draft);
  final Directory root;
  final FocusJourneyDraft draft;
  bool cancelPick = false;
  int exports = 0;
  @override
  Future<FocusJourneyDraft?> pick(String fileType) async {
    if (cancelPick) return null;
    final input = File('${root.path}/external-editable.json');
    await writeFocusJourneyRecipe(input, draft);
    return readFocusJourneyRecipe(input);
  }

  @override
  Future<bool> export(FocusJourneyDraft draft, String fileType) async {
    exports++;
    await writeFocusJourneyRecipe(
      File('${root.path}/exported-editable.json'),
      draft,
    );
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

  test('new adapter supplies real translated labels and failure copy in all four locales', () {
    for (final locale in const [
      Locale('en'),
      Locale('es'),
      Locale('pt', 'BR'),
      Locale('fr'),
    ]) {
      final copy = lookupAppLocalizations(locale);
      final adapter = FocusJourneyCopy(copy);
      expect(adapter.label('title', 'UNTRANSLATED'), copy.fjTitle);
      expect(
        adapter.label('part.energy-ball', 'UNTRANSLATED'),
        copy.fjPartEnergyBall,
      );
      expect(adapter.label('option.short', 'UNTRANSLATED'), copy.fjOptionShort);
      expect(
        adapter.label('background.ocean', 'UNTRANSLATED'),
        copy.fjBackgroundOcean,
      );
      expect(adapter.label('cue.gong', 'UNTRANSLATED'), copy.fjCueGong);
      expect(
        adapter.validation(
          'Choose the exact Focus 18 bed before playing. No fallback bed is substituted.',
        ),
        copy.fjMissingBed(18),
      );
      if (locale.languageCode != 'en') expect(copy.fjTitle, isNot(en.fjTitle));
    }
  });

  testWidgets(
    'actual Create entry, local saved draft, reopen, native timeline review and paced-null playback',
    (t) async {
      final root = Directory('$fixture/real-route')
        ..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final store = FocusJourneyStore(root);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      final guard = _DeniedNetwork();
      HttpOverrides.global = guard;
      addTearDown(() => HttpOverrides.global = null);
      late FocusJourneyDraft ready;
      await t.runAsync(() async {
        await welcome.dismiss();
        await stereo.dismiss();
        final guide = await library.importFile(
          await _wav(root, 'guide', 100),
          'Synthetic guide.wav',
          MediaRole.narration,
        );
        final bed = await library.importFile(
          await _wav(root, 'bed', 200),
          'Synthetic bed.wav',
          MediaRole.signalBed,
        );
        ready = FocusJourneyDraft(
          title: 'Ready synthetic journey',
          preparation: PreparationPlan([
            for (final part in PreparationPart.values)
              PreparationStep(
                part: part,
                option: PreparationOption.full,
                mode: PreparationMode.guided,
                clips: [PreparationClip(audioKey: guide.key)],
                durationFrames: 2 * timelineRate,
              ),
          ]),
          holds: [
            FocusJourneyHold(
              level: 18,
              durationFrames: 10 * timelineRate,
              bed: JourneyBedReference(
                audioKey: bed.key,
                origin: JourneyBedOrigin.local,
              ),
            ),
          ],
        );
        await store.save(ready);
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
      final create = find.byWidgetPredicate(
        (w) => w is NavigationDestination && w.label == en.tabCreate,
      );
      await _tap(t, create);
      final entry = find.widgetWithText(OutlinedButton, en.fjTitle);
      await _until(
        t,
        () =>
            entry.evaluate().length == 1 &&
            t.widget<OutlinedButton>(entry).onPressed != null,
        'Create Focus journey ready',
      );
      await _tap(t, entry);
      await _until(
        t,
        () => find.text('Ready synthetic journey').evaluate().isNotEmpty,
        'saved journey listed',
      );
      await _tap(t, find.text(en.fjNewJourney));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
        'new setup',
      );
      await _tap(t, find.text(en.fjSaveDraft));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().isEmpty,
        'saved unresolved draft and returned',
      );
      final saved = await t.runAsync(store.list);
      expect(saved, hasLength(2));
      final unresolved = saved!.singleWhere(
        (record) => record.draft.title == en.fjNewJourney,
      );
      expect(
        unresolved.draft.preparation.steps.every(
          (s) => s.clips.isEmpty && s.mode == PreparationMode.guided,
        ),
        true,
      );

      await _tap(t, find.text('Ready synthetic journey'));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
        'reopened exact draft',
      );
      expect(
        t
            .widget<FocusJourneySetupPage>(find.byType(FocusJourneySetupPage))
            .initial
            .toJson(),
        ready.toJson(),
      );
      await _tap(t, find.text(en.fjReview));
      await _until(
        t,
        () => find.text(en.fjReviewReady).evaluate().length == 1,
        'actual local audio bytes and native durations verified',
      );
      await _tap(t, find.text(en.fjContinue));
      await _until(
        t,
        () => find.byType(TimelinePage).evaluate().length == 1,
        'existing timeline route',
      );
      final timeline = t
          .widget<TimelinePage>(find.byType(TimelinePage))
          .starter!;
      expect(timeline.blocks, hasLength(7));
      expect(timeline.practicedFunctionId, isNull);
      expect(
        timeline.blocks.take(6).every((block) => block.voices.length == 1),
        true,
      );
      expect(timeline.blocks.last.voices, isEmpty);
      expect(timeline.blocks.last.focusLevel, isNull);
      expect(timeline.blocks.last.title, contains(en.fjLocalBed));
      await _tap(t, find.text(en.timelinePlay));
      await _until(
        t,
        () => engine.state == PlaybackState.playing,
        'native paced-null play from compiled journey',
      );
      expect(engine.state, PlaybackState.playing);
      await _until(
        t,
        () => find.text(en.playerRestart).evaluate().isNotEmpty,
        'native Now Playing stop',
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

  testWidgets(
    'actual journey shelf imports only after explicit review; cancellation and export are separate',
    (t) async {
      final root = Directory('$fixture/hub')..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final draft = FocusJourneyDraft(
        title: 'Synthetic portable journey',
        preparation: PreparationPlan.full(),
        holds: [
          FocusJourneyHold(level: 18, durationFrames: 100 * timelineRate),
        ],
      );
      final files = _TestPicker(root, draft);
      final store = FocusJourneyStore(root);
      await t.binding.setSurfaceSize(const Size(480, 1050));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(() async {
        await t.pumpWidget(
          _app(
            FocusJourneyLibraryPage(
              library: library,
              engine: engine,
              locale: 'en-US',
              files: files,
              loadBeds: () async => OfficialFocusBed.decode(
                File('assets/focus/official-beds.json').readAsStringSync(),
              ),
              loadTiming: () async =>
                  File('assets/personal/en-US.json').readAsStringSync(),
            ),
            const Locale('en'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _until(
        t,
        () => find.text(en.fjEmptyJourneys).evaluate().isNotEmpty,
        'empty shelf',
      );
      files.cancelPick = true;
      await _tap(t, find.text(en.fjImportJourney));
      await _until(
        t,
        () => find.text(en.fjCancelled).evaluate().isNotEmpty,
        'picker cancelled',
      );
      expect(await t.runAsync(store.list), isEmpty);
      files.cancelPick = false;
      await _tap(t, find.text(en.fjImportJourney));
      await _until(
        t,
        () => find.text(en.fjSaveImported).evaluate().isNotEmpty,
        'import review',
      );
      await _tap(t, find.text(en.cancel));
      await _until(
        t,
        () => find.text(en.fjCancelled).evaluate().isNotEmpty,
        'review cancelled',
      );
      expect(await t.runAsync(store.list), isEmpty);
      await _tap(t, find.text(en.fjImportJourney));
      await _tap(t, find.text(en.fjSaveImported));
      await _until(
        t,
        () => find.text(draft.title).evaluate().length == 1,
        'accepted import',
      );
      expect(
        (await t.runAsync(store.list))!.single.draft.toJson(),
        draft.toJson(),
      );
      await _tap(t, find.text(en.fjExportJourney));
      await _tap(t, find.text(en.cancel));
      expect(files.exports, 0);
      await _tap(t, find.text(en.fjExportJourney));
      final dialog = find.byType(AlertDialog);
      await _tap(
        t,
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(FilledButton, en.fjExportJourney),
        ),
      );
      await _until(
        t,
        () =>
            files.exports == 1 &&
            find.text(en.fjExported).evaluate().isNotEmpty,
        'explicit export',
      );
      final exported = await t.runAsync(
        () =>
            readFocusJourneyRecipe(File('${root.path}/exported-editable.json')),
      );
      expect(exported!.toJson(), draft.toJson());
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
    skip: !isolated,
  );

  testWidgets(
    'actual French admitted shared recorder and local recording fallback are reachable without English script',
    (t) async {
      final root = Directory('$fixture/fr')..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final store = FocusJourneyStore(root);
      final copy = lookupAppLocalizations(const Locale('fr'));
      final path = 'assets/personal/provisional/fr.json';
      final staged = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES']!;
      final bytes = File('$staged/$path').readAsBytesSync();
      expect(sha256.convert(bytes).toString(), regularLocalizedAssets[path]);
      final timingRaw = File('assets/personal/en-US.json').readAsStringSync();
      final loader = PersonalDraftLoader(
        receipts: {
          'fr': (
            sha256: regularLocalizedAssets[path]!,
            coreRevision: regularLocaleCoreRevision('fr'),
          ),
        },
        bundle: _ProjectionBundle(path, bytes),
      );
      final active = await loadPersonalRecordingCatalog(
        PersonalFunctionCatalog.decode(timingRaw),
        locale: 'fr',
        loader: loader,
      );
      final comfort = active.prompts['hplus.shared.body-comfort']!;
      final tuning = active.prompts['hplus.optional.resonant-tuning.v3.begin']!;
      await t.runAsync(() async {
        final item = await library.importFile(
          await _wav(root, 'fr-comfort', 300),
          'Synthetic accepted comfort.wav',
          MediaRole.narration,
        );
        await PersonalTakeIndex(root).accept(comfort.identity(), item);
      });
      await t.binding.setSurfaceSize(const Size(480, 1050));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(() async {
        await t.pumpWidget(
          _app(
            FocusJourneyLibraryPage(
              library: library,
              engine: engine,
              locale: 'fr',
              draftLoader: loader,
              loadBeds: () async => OfficialFocusBed.decode(
                File('assets/focus/official-beds.json').readAsStringSync(),
              ),
              loadTiming: () async => timingRaw,
            ),
            const Locale('fr'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _until(
        t,
        () => find.text(copy.fjEmptyJourneys).evaluate().isNotEmpty,
        'French empty shelf',
      );
      await _tap(t, find.text(copy.fjNewJourney));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
        'French setup opens',
      );
      final page = t.widget<FocusJourneySetupPage>(
        find.byType(FocusJourneySetupPage),
      );
      expect(
        page.initial.preparation.steps.first.clips.single.sharedPrompt,
        comfort.identity(),
      );
      expect(
        page.initial.preparation.steps.first.clips.single.sharedPrompt!.locale,
        'fr',
      );
      await _tap(t, find.byKey(const ValueKey('prep-shared-resonant-tuning')));
      await _until(
        t,
        () => find.byType(SharedVoiceSetupPage).evaluate().length == 1,
        'exact shared setup',
      );
      final next = find.descendant(
        of: find.byType(SharedVoiceSetupPage),
        matching: find.byType(FilledButton),
      );
      await _until(
        t,
        () =>
            next.evaluate().length == 1 &&
            t.widget<FilledButton>(next).onPressed != null,
        'missing shared take action',
      );
      await _tap(t, next);
      await _until(
        t,
        () => find.byType(RecordingPage).evaluate().length == 1,
        'shared recorder opens',
      );
      final recording = t.widget<RecordingPage>(find.byType(RecordingPage));
      expect(recording.guided!.prompt, tuning.identity());
      expect(recording.guided!.wording, tuning.text);
      expect(recording.guided!.prompt.locale, 'fr');
      Navigator.of(t.element(find.byType(RecordingPage))).pop();
      await t.pump(const Duration(milliseconds: 450));
      final done = find.widgetWithText(TextButton, copy.sharedVoiceDone);
      await _until(
        t,
        () =>
            find.byType(RecordingPage).evaluate().isEmpty &&
            done.evaluate().length == 1 &&
            t.widget<TextButton>(done).onPressed != null,
        'shared page reloaded after recorder cancel',
      );
      await _tap(t, done);
      await _until(
        t,
        () => find.byType(SharedVoiceSetupPage).evaluate().isEmpty,
        'shared setup cancelled',
      );
      await _until(
        t,
        () =>
            find
                .byKey(const ValueKey('prep-record-energy-ball'))
                .evaluate()
                .length ==
            1,
        'local REBAL recording action',
      );
      await _until(
        t,
        () =>
            t
                .widget<OutlinedButton>(
                  find.byKey(const ValueKey('prep-record-energy-ball')),
                )
                .onPressed !=
            null,
        'local recording action enabled',
      );
      await t.pump(const Duration(seconds: 5));
      await _tap(t, find.byKey(const ValueKey('prep-record-energy-ball')));
      await _until(
        t,
        () => find.byType(RecordingPage).evaluate().length == 1,
        'local recorder opens',
      );
      final local = t.widget<RecordingPage>(find.byType(RecordingPage));
      expect(local.guided, isNull);
      expect(local.readingPrompt, isNull);
      Navigator.of(t.element(find.byType(RecordingPage))).pop();
      await t.pump(const Duration(milliseconds: 400));
      expect(await t.runAsync(store.list), isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
    skip:
        !isolated ||
        Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'] == null,
  );
}
