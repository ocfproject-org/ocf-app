// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:convert';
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
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/shared_voice_setup.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/session_pack.dart';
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

final class _ExportReimportPicker implements FocusJourneyFiles {
  _ExportReimportPicker(this.file);
  final File file;
  int exports = 0;
  @override
  Future<FocusJourneyDraft?> pick(String fileType) =>
      readFocusJourneyRecipe(file);
  @override
  Future<bool> export(FocusJourneyDraft draft, String fileType) async {
    await writeFocusJourneyRecipe(file, draft);
    exports++;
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
Future<File> _wav(
  Directory root,
  String name,
  int sample, {
  int? rightSample,
}) async {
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
    bytes.setInt16(
      46 + i * 4,
      i.isEven ? (rightSample ?? sample) : -(rightSample ?? sample),
      Endian.little,
    );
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
        adapter.label('preparationBed', 'UNTRANSLATED'),
        copy.fjPreparationBed,
      );
      expect(
        adapter.label('preparationBedHelp', 'UNTRANSLATED'),
        copy.fjPreparationBedHelp,
      );
      expect(
        adapter.label('pickNarrationFile', 'UNTRANSLATED'),
        copy.fjPickNarrationFile,
      );
      expect(adapter.label('pickBedFile', 'UNTRANSLATED'), copy.fjPickBedFile);
      expect(
        adapter.label('preparationFileHelp', 'UNTRANSLATED'),
        copy.fjPreparationFileHelp,
      );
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

  test('legacy user-owned Focus journey checked joins render real independent stereo motion', () async {
    final root = Directory('$fixture/custom-sweep')
      ..createSync(recursive: true);
    final library = ManagedLibrary(root);
    final bed = await library.importFile(
      await _wav(root, 'marker', 200, rightSample: -87),
      'Synthetic MSS-like marker.wav',
      MediaRole.signalBed,
    );
    final inventory = await library.list();
    final byKey = {for (final item in inventory) item.key: item};
    final catalog = FocusJourneyBedCatalog(await loadTimelineFocusBeds());
    FocusJourneyDraft draft(bool sweep, {bool short = false}) =>
        FocusJourneyDraft(
          title: 'Recovered synthetic journey',
          preparation: PreparationPlan([
            for (final part in PreparationPart.values)
              PreparationStep(
                part: part,
                option: PreparationOption.off,
                mode: PreparationMode.omitted,
              ),
          ]),
          holds: [
            for (final (index, level) in [10, 12, 15].indexed)
              FocusJourneyHold(
                level: level,
                durationFrames:
                    (short ? [35, 35, 10][index] : [300, 300, 3600][index]) *
                    timelineRate,
                bed: JourneyBedReference(
                  audioKey: bed.key,
                  origin: JourneyBedOrigin.local,
                ),
                sweepToNext: sweep && index < 2,
              ),
          ],
        );
    final store = FocusJourneyStore(root);
    await store.save(draft(true));
    final saved = (await store.list()).single.draft;
    final accepted = saved.compile(catalog: catalog, library: byKey);
    expect(accepted.durations, [
      300 * timelineRate,
      300 * timelineRate,
      3600 * timelineRate,
    ]);
    expect(accepted.sweeps.map((x) => x.start), [
      270 * timelineRate,
      570 * timelineRate,
    ]);
    expect(
      accepted.timeline.blocks.every(
        (b) => b.focusLevel == null && b.bedKey == bed.key,
      ),
      true,
    );
    await verifyFocusJourneySources(library, accepted);
    final short = draft(
      true,
      short: true,
    ).compile(catalog: catalog, library: byKey);
    final plan = await buildNativeTimelinePlan(
      short.timeline,
      library,
      inventory,
    );
    expect(plan.sweeps, hasLength(2));
    if (Platform.environment['OCF_FJ_DECODE_FLAC'] != '1') return;
    Future<ByteData> render(bool sweep) async {
      final p = await buildNativeTimelinePlan(
        draft(
          sweep,
          short: true,
        ).compile(catalog: catalog, library: byKey).timeline,
        library,
        inventory,
      );
      final output = File('${root.path}/motion-$sweep.flac');
      expect(
        await NativeFlacExport().render(
          blocks: p.blocks,
          sweeps: p.sweeps,
          waking: null,
          stop: p.stop,
          fade: p.fade,
          mixFlags: p.mixFlags,
          ambiencePath: p.ambiencePath,
          endFadeFrames: p.endFadeFrames,
          path: output.path,
          title: 'Synthetic',
          cover: base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
          ),
          onProgress: (_, _) {},
        ),
        true,
      );
      final result = await Process.run('ffmpeg', [
        '-nostdin',
        '-v',
        'error',
        '-i',
        output.path,
        '-f',
        's32le',
        '-acodec',
        'pcm_s32le',
        '-',
      ], stdoutEncoding: null);
      expect(result.exitCode, 0);
      return ByteData.sublistView(
        Uint8List.fromList(result.stdout as List<int>),
      );
    }

    final base = await render(false), motion = await render(true);
    expect(motion.lengthInBytes, 80 * timelineRate * 8);
    expect(base.lengthInBytes, motion.lengthInBytes);
    var changed = 0, differentChannels = 0;
    for (var i = 0; i < 80 * timelineRate; i += 17) {
      final l =
          motion.getInt32(i * 8, Endian.little) -
          base.getInt32(i * 8, Endian.little);
      final r =
          motion.getInt32(i * 8 + 4, Endian.little) -
          base.getInt32(i * 8 + 4, Endian.little);
      if (i < 4 * timelineRate || i >= 75 * timelineRate) {
        expect(l, 0);
        expect(r, 0);
      } else {
        if (l != 0 || r != 0) changed++;
        if (l != r) differentChannels++;
      }
    }
    expect(changed, greaterThan(1000));
    expect(differentChannels, greaterThan(1000));
    stdout.writeln(
      'Native custom motion: changed=$changed, stereo difference=$differentChannels, unchanged outside effect windows.',
    );
  }, skip: !isolated);
  testWidgets(
    'prior checked journey reopens through actual Create review and named playback',
    (t) async {
      // AssetBundle caches Futures created by the current widget-test zone.
      // This complete native route must not leave its completed asset futures
      // owned by a different FakeAsync zone for subsequent route fixtures.
      addTearDown(rootBundle.clear);
      final root = Directory('$fixture/recovered-route')
        ..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final store = FocusJourneyStore(root);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      final guard = _DeniedNetwork();
      HttpOverrides.global = guard;
      addTearDown(() => HttpOverrides.global = null);
      late FocusJourneyDraft prior;
      late LocalAudio continuousBackground;
      late NativeEngine engine;
      await t.runAsync(() async {
        await welcome.dismiss();
        await stereo.dismiss();
        final voice = await library.importFile(
          await _wav(root, 'voice', 123),
          'Synthetic reusable guide.wav',
          MediaRole.narration,
        );
        final bed = await library.importFile(
          await _wav(root, 'bed', 231, rightSample: -91),
          'Synthetic custom bed.wav',
          MediaRole.signalBed,
        );
        continuousBackground = await library.importFile(
          await _wav(root, 'integrated-bg', 79, rightSample: 112),
          'Synthetic continuous ambience.wav',
          MediaRole.ambience,
        );
        final durations = [38.88, 105.064, 316.488, 167.0, 0.0, 121.184];
        final steps = [
          for (final (i, part) in PreparationPart.values.indexed)
            if (durations[i] == 0)
              PreparationStep(
                part: part,
                option: PreparationOption.off,
                mode: PreparationMode.omitted,
              )
            else
              PreparationStep(
                part: part,
                option: PreparationOption.full,
                mode: PreparationMode.guided,
                clips: [PreparationClip(audioKey: voice.key)],
                durationFrames: timelineFramesForSeconds(durations[i]),
              ),
        ];
        prior = FocusJourneyDraft(
          title: 'Recovered checked journey',
          preparation: PreparationPlan(steps),
          preparationBeds: {
            for (final step in steps)
              if (step.mode == PreparationMode.guided)
                step.part: JourneyPreparationBed(
                  bed: JourneyBedReference(
                    audioKey: bed.key,
                    origin: JourneyBedOrigin.local,
                  ),
                  gain: .65,
                ),
          },
          holds: [
            for (final (i, level) in [10, 12, 15].indexed)
              FocusJourneyHold(
                level: level,
                durationFrames: [300, 300, 3600][i] * timelineRate,
                bed: JourneyBedReference(
                  audioKey: bed.key,
                  origin: JourneyBedOrigin.local,
                ),
                sweepToNext: i < 2,
              ),
          ],
        );
        await store.save(prior);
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
      });
      await t.binding.setSurfaceSize(const Size(480, 1050));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await _tap(
        t,
        find.byWidgetPredicate(
          (w) => w is NavigationDestination && w.label == en.tabCreate,
        ),
      );
      final entry = find.widgetWithText(OutlinedButton, en.fjTitle);
      await _until(
        t,
        () =>
            entry.evaluate().length == 1 &&
            t.widget<OutlinedButton>(entry).onPressed != null,
        'Create route',
      );
      await _tap(t, entry);
      await _until(
        t,
        () => find.text(prior.title).evaluate().isNotEmpty,
        'existing draft',
      );
      await _tap(t, find.text(prior.title));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
        'legacy editor',
      );
      // The old checked draft is intact. Select a new continuous background
      // through the real common chooser without changing the saved draft.
      await _tap(t, find.descendant(
        of:find.byKey(const ValueKey('journey-background')),
        matching:find.widgetWithText(OutlinedButton,en.audioSourceLibrary),
      ));
      await _tap(t,find.descendant(of:find.byType(AlertDialog),
        matching:find.text(continuousBackground.title)));
      await _tap(t, find.text(en.fjReview));
      await _until(
        t,
        () => find.text(en.fjReviewReady).evaluate().length == 1,
        'checked custom joins and continuous background reviewed',
      );
      await _tap(t, find.text(en.fjContinue));
      await _until(
        t,
        () => find.byType(TimelinePage).evaluate().length == 1,
        'ordinary timeline',
      );
      final timeline = t
          .widget<TimelinePage>(find.byType(TimelinePage))
          .starter!;
      expect(
        timeline.blocks.take(5).map((b) => b.fixedFrames),
        prior.preparation.steps
            .where((s) => s.mode == PreparationMode.guided)
            .map((s) => s.durationFrames),
      );
      expect(
        timeline.blocks.skip(5).map((b) => b.fixedFrames),
        [300, 300, 3600].map((s) => s * timelineRate),
      );
      expect(timeline.backgroundAudioKey,continuousBackground.key);
      expect(timeline.toJson()['schemaVersion'],17);
      expect(timeline.blocks.skip(5).map((b) => b.userSweepDirection), [
        UserStereoSweep.up,
        UserStereoSweep.up,
        null,
      ]);
      await _tap(t, find.text(en.timelineSaveNamed));
      await _until(
        t,
        () => find.text(en.savedSessionsConfirmation).evaluate().isNotEmpty,
        'named save',
      );
      final shelf = MorningSessionStore(library);
      final named = (await t.runAsync(shelf.list))!
          .singleWhere((s) => s.title == prior.title);
      final saved = (await t.runAsync(() => shelf.load(named.id)))!;
      expect(saved.recipe!.timeline!.toJson(), timeline.toJson());
      expect(
        PackRecipe.decode(saved.recipe!.encode()).timeline!.toJson(),
        timeline.toJson(),
      );
      expect(
        (await t.runAsync(store.list))!.single.draft.toJson(),
        prior.toJson(),
      );
      await _tap(t, find.text(en.timelinePlay));
      await _until(
        t,
        () => engine.state == PlaybackState.playing,
        'native playback',
      );
      await _until(
        t,
        () => find.text(en.playerRestart).evaluate().isNotEmpty,
        'native Now Playing',
      );
      await _tap(t, find.text(en.playerRestart));
      await _until(
        t,
        () => engine.state != PlaybackState.playing,
        'native stop',
      );
      expect(guard.attempts, 0);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
    skip: !isolated,
  );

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
      late File directVoice, directBed, directBg;
      late String directVoiceSha, directBedSha, directBgSha;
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
        directVoice = await _wav(root, 'direct-voice', 301, rightSample: -173);
        directBed = await _wav(root, 'direct-bed', 401, rightSample: 227);
        directBg = await _wav(root, 'direct-bg', 91, rightSample: 107);
        directVoiceSha = sha256
            .convert(await directVoice.readAsBytes())
            .toString();
        directBedSha = sha256.convert(await directBed.readAsBytes()).toString();
        directBgSha = sha256.convert(await directBg.readAsBytes()).toString();
      });
      const pickerChannel =
          'dev.flutter.pigeon.file_selector_linux.FileSelectorApi.showFileChooser';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var picks = 0;
      final pickerResults = [
        [directVoice.path],
        [directBed.path],
        <String>[],
        [directBed.path],
        [directBg.path],
        <String>[],
      ];
      messenger.setMockMessageHandler(pickerChannel, (message) async {
        expect(message, isNotNull);
        return const StandardMessageCodec().encodeMessage([
          pickerResults[picks++],
        ]);
      });
      addTearDown(() => messenger.setMockMessageHandler(pickerChannel, null));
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
      final newSetup = t.widget<FocusJourneySetupPage>(find.byType(FocusJourneySetupPage));
      expect(newSetup.initial.preparationBeds.keys, unorderedEquals(PreparationPart.values));
      final ten = newSetup.catalog.preferred(10)!;
      expect(newSetup.initial.preparationBeds.values.every((b) => b.level == 10 && b.bed.audioKey == ten.audioKey), isTrue);
      final title = find.byKey(const ValueKey('journey-title'));
      await _tap(t, title);
      final recordEnergy = find.byKey(const ValueKey('prep-record-energy-ball'));
      await t.ensureVisible(recordEnergy);
      await t.pumpAndSettle();
      final scroll = t.widget<SingleChildScrollView>(find.descendant(of: find.byType(FocusJourneySetupPage), matching: find.byType(SingleChildScrollView)).first).controller!;
      final before = scroll.offset;
      final y = t.getTopLeft(recordEnergy).dy;
      expect(before, greaterThan(0));
      await _tap(t, recordEnergy);
      await _until(t, () => find.byType(RecordingPage).evaluate().length == 1, 'actual local Energy Ball teleprompter');
      final page = t.widget<RecordingPage>(find.byType(RecordingPage));
      expect(page.localNarrationOnly, isTrue);
      expect(page.readingPrompt, allOf(contains('heart center'), contains('gentle sideways push')));
      expect(page.guided, isNull);
      expect(page.guidedDisplayName, 'Energy Ball · Full');
      expect(find.text(en.fjRecordPreparationPacing), findsOneWidget);
      await t.runAsync(() async {
        Navigator.of(t.element(find.byType(RecordingPage))).pop();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pump(const Duration(milliseconds: 450));
      await _until(t, () => find.byType(RecordingPage).evaluate().isEmpty && recordEnergy.evaluate().length == 1 && t.widget<OutlinedButton>(recordEnergy).onPressed != null, 'return to preparation block');
      await t.pump();
      await t.pump();
      expect(scroll.offset, closeTo(before, 3));
      expect(t.getTopLeft(recordEnergy).dy, closeTo(y, 3));
      expect(t.widget<EditableText>(find.descendant(of: title, matching: find.byType(EditableText))).focusNode.hasFocus, isFalse);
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
      expect(unresolved.draft.preparationBeds.keys, unorderedEquals(PreparationPart.values));
      expect(unresolved.draft.preparationBeds.values.every((b) => b.level == 10 && b.bed.audioKey == ten.audioKey), isTrue);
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
      await _tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('prep-clip-body-comfort')),
          matching: find.text(en.audioSourceChooseFile),
        ),
      );
      await _until(
        t,
        () => find.text('direct-voice.wav').evaluate().isNotEmpty,
        'direct narration imported',
      );
      await _tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('prep-bed-body-comfort')),
          matching: find.text(en.audioSourceChooseFile),
        ),
      );
      await _until(
        t,
        () => find.text('direct-bed.wav').evaluate().isNotEmpty,
        'direct bed imported',
      );
      await _tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('prep-bed-body-comfort')),
          matching: find.text(en.audioSourceChooseFile),
        ),
      );
      await _until(t, () => picks == 3, 'picker cancellation');
      await _tap(t, find.byKey(const ValueKey('prep-mode-preparation')));
      await _tap(t, find.text(en.fjSilent).last);
      final silentDuration = find.byKey(
        const ValueKey('prep-duration-preparation-full-silent'),
      );
      await t.ensureVisible(silentDuration);
      await t.enterText(silentDuration, '2');
      await t.pump();
      await _tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('hold-bed-0')),
          matching: find.text(en.audioSourceChooseFile),
        ),
      );
      await _until(
        t,
        () => picks == 4 && find.text('direct-bed.wav').evaluate().length >= 2,
        'direct hold bed selected',
      );
      final bgFile = find.descendant(
        of: find.byKey(const ValueKey('journey-background')),
        matching: find.text(en.audioSourceChooseFile),
      );
      await _tap(t, bgFile);
      await _until(
        t,
        () => find.text('direct-bg.wav').evaluate().isNotEmpty,
        'direct custom global background',
      );
      await _tap(t, bgFile);
      await _until(
        t,
        () => picks == 6,
        'custom background replacement cancelled',
      );
      await _tap(t, find.text(en.fjSaveDraft));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().isEmpty,
        'edited draft saved',
      );
      final edited = (await t.runAsync(store.list))!
          .singleWhere((row) => row.draft.title == ready.title);
      expect(
        edited.draft.preparation.steps.first.clips.single.audioKey,
        '$directVoiceSha.wav',
      );
      expect(
        edited.draft.preparationBeds[PreparationPart.comfort]!.bed.audioKey,
        '$directBedSha.wav',
      );
      expect(edited.draft.holds.single.level, 18);
      expect(edited.draft.holds.single.bed!.audioKey, '$directBedSha.wav');
      expect(edited.draft.background, isNull);
      expect(edited.draft.backgroundAudioKey, '$directBgSha.wav');
      expect(edited.draft.preparation.steps[1].mode, PreparationMode.silent);
      expect(
        edited.draft.preparationBeds.containsKey(PreparationPart.box),
        isFalse,
      );
      await t.runAsync(() async {
        final refs = await findAudioReferences(root, {
          '$directBgSha.wav',
        }, openMix: {});
        expect(refs!.kinds, contains(AudioReferenceKind.savedFocusJourney));
        final media = await library.list();
        final bg = media.singleWhere((a) => a.key == '$directBgSha.wav');
        expect(bg.role, MediaRole.ambience);
        await expectLater(
          RecordingRemoval(library).remove(bg),
          throwsA(isA<AudioInUse>()),
        );
        for (final (file, hash) in [
          (directVoice, directVoiceSha),
          (directBed, directBedSha),
          (directBg, directBgSha),
        ]) {
          expect(sha256.convert(await file.readAsBytes()).toString(), hash);
          await file.rename('${file.path}.provider-removed');
          expect(await file.exists(), isFalse);
        }
      });
      await _tap(t, find.text(ready.title));
      await _until(
        t,
        () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
        'edited draft reopened',
      );
      expect(
        t
            .widget<FocusJourneySetupPage>(find.byType(FocusJourneySetupPage))
            .initial
            .toJson(),
        edited.draft.toJson(),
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
      expect(timeline.blocks.first.bedKey, '$directBedSha.wav');
      expect(
        timeline.blocks.first.voices.single.audioKey,
        '$directVoiceSha.wav',
      );
      expect(timeline.blocks.first.focusLevel, isNull);
      expect(timeline.blocks[1].isSourceFree, isTrue);
      expect(timeline.blocks[1].fixedFrames, 2 * timelineRate);
      expect(timeline.backgroundAudioKey, '$directBgSha.wav');
      expect(timeline.background, isNull);

      await _tap(t, find.text(en.timelineSaveNamed));
      await _until(
        t,
        () => find.text(en.savedSessionsConfirmation).evaluate().isNotEmpty,
        'named session saved',
      );
      final shelf = MorningSessionStore(library);
      final named = (await t.runAsync(shelf.list))!
          .singleWhere((row) => row.title == ready.title);
      final reopened = (await t.runAsync(() => shelf.load(named.id)))!;
      expect(reopened.recipe!.timeline!.toJson(), timeline.toJson());
      expect(
        PackRecipe.decode(reopened.recipe!.encode()).timeline!.toJson(),
        timeline.toJson(),
      );
      final fresh = ManagedLibrary(Directory('${root.path}/fresh'));
      await t.runAsync(() async {
        final editableFile = File('${root.path}/editable-journey.json');
        await writeFocusJourneyRecipe(editableFile, edited.draft);
        final editable = await readFocusJourneyRecipe(editableFile);
        expect(editable.encode(), edited.draft.encode());
        final archive = File('${root.path}/journey-portable.zip');
        final recipe = reopened.recipe!;
        await SessionPack.export(
          archive,
          PackRecipe(
            recipe.title,
            recipe.mix,
            recipe.media,
            timeline.sources,
            recipe.extensions,
            timeline,
          ),
          library,
          zip: true,
        );
        final preview = await SessionPack.preview(archive, fresh, zip: true);
        try {
          await preview.install(fresh);
          expect(preview.recipe.timeline!.toJson(), timeline.toJson());
          final restored = await fresh.list();
          final exact = editable.compile(
            catalog: FocusJourneyBedCatalog(
              OfficialFocusBed.decode(
                File('assets/focus/official-beds.json').readAsStringSync(),
              ),
            ),
            library: {for (final audio in restored) audio.key: audio},
            preparationLabel: (part) =>
                FocusJourneyCopy(en).label('part.${part.id}', part.label),
            focusLabel: (level) => '${en.fjFocus} $level',
            bedLabel: (level, pinned, origin) =>
                '${en.fjFocus} $level · ${en.fjLocalBed}',
          );
          // Recompile through the same localized presentation contract.
          expect(exact.timeline.toJson(), timeline.toJson());
          expect(restored.map((a) => a.key).toSet(), timeline.sources);
          for (final item in restored) {
            expect(
              sha256
                  .convert(await File(fresh.pathOf(item)).readAsBytes())
                  .toString(),
              item.sha256,
            );
          }
          expect(
            restored.singleWhere((a) => a.key == '$directBgSha.wav').role,
            MediaRole.ambience,
          );
        } finally {
          await preview.cancel();
        }
      });
      expect(timeline.practicedFunctionId, isNull);
      expect(
        timeline.blocks
            .take(6)
            .where((block) => block.voices.length == 1)
            .length,
        5,
      );
      if (Platform.environment['OCF_FJ_DECODE_FLAC'] == '1') {
        final plan = (await t.runAsync(
          () async => buildNativeTimelinePlan(
            reopened.recipe!.timeline!,
            fresh,
            await fresh.list(),
          ),
        ))!;
        final output = File('${root.path}/prepared-saved-session.flac');
        final total = plan.durations.fold<int>(0, (a, b) => a + b);
        final cover = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
        );
        await t.runAsync(() async {
          expect(
            await NativeFlacExport().render(
              blocks: plan.blocks,
              sweeps: plan.sweeps,
              waking: null,
              stop: plan.stop,
              fade: plan.fade,
              mixFlags: plan.mixFlags,
              ambiencePath: plan.ambiencePath,
              endFadeFrames: plan.endFadeFrames,
              path: output.path,
              title: ready.title,
              cover: cover,
              onProgress: (_, _) {},
            ),
            isTrue,
          );
          final decoded = await Process.run('ffmpeg', [
            '-nostdin',
            '-v',
            'error',
            '-i',
            output.path,
            '-f',
            's32le',
            '-acodec',
            'pcm_s32le',
            '-',
          ], stdoutEncoding: null);
          expect(decoded.exitCode, 0);
          final pcm = ByteData.sublistView(
            Uint8List.fromList(decoded.stdout as List<int>),
          );
          expect(pcm.lengthInBytes, total * 8);
          double rms(int start, int channel) {
            var power = 0.0;
            for (var i = start; i < start + 4800; i++) {
              final v =
                  pcm.getInt32(i * 8 + channel * 4, Endian.little) /
                  2147483648.0;
              power += v * v;
            }
            return power / 4800;
          }

          final togetherL = rms(12000, 0), togetherR = rms(12000, 1);
          final bedL = rms(60000, 0), bedR = rms(60000, 1);
          final backgroundOnlyL = rms(120000, 0),
              backgroundOnlyR = rms(120000, 1);
          expect(backgroundOnlyL, greaterThan(0));
          expect(backgroundOnlyR, greaterThan(0));
          expect(rms(168000, 0), closeTo(backgroundOnlyL, 1e-9));
          expect(rms(168000, 1), closeTo(backgroundOnlyR, 1e-9));
          expect(bedL, greaterThan(backgroundOnlyL));
          expect(bedR, greaterThan(backgroundOnlyR));
          expect(bedL, greaterThan(0));
          expect(bedR, greaterThan(0));
          expect(togetherL, greaterThan(bedL));
          expect(togetherR, lessThan(bedR));
          stdout.writeln(
            'saved preparation decoded PCM power: voice+bed L=$togetherL R=$togetherR; bed-only L=$bedL R=$bedR; frames=$total',
          );
        });
      }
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

  for (final (background, locale) in [
    (TimelineBackground.sweepingPink, const Locale('en')),
    (TimelineBackground.rainFieldV1, const Locale('es')),
    (TimelineBackground.oceanFieldV1, const Locale('pt', 'BR')),
    (TimelineBackground.seaFieldV1, const Locale('fr')),
  ]) {
    testWidgets(
      'actual Focus journey ${background.name} localized choice, saved v2, export/reimport and native fade FLAC',
      (t) async {
        final root = Directory('$fixture/focus-extended-${background.name}')
          ..createSync(recursive: true);
        final library = ManagedLibrary(root);
        final engine = NativeEngine(independent: true);
        addTearDown(engine.dispose);
        final copy = lookupAppLocalizations(locale);
        final words = FocusJourneyCopy(copy);
        final picker = _ExportReimportPicker(
          File('${root.path}/portable.json'),
        );
        final store = FocusJourneyStore(root);
        final numbered = OfficialFocusBed.decode(
          File('assets/focus/official-beds.json').readAsStringSync(),
        );
        final catalog = FocusJourneyBedCatalog(numbered);
        final guideAndBed = (await t.runAsync(
          () async => (
            await library.importFile(
              await _wav(root, 'guide', 123),
              'Synthetic guide.wav',
              MediaRole.narration,
            ),
            await library.importFile(
              await _wav(root, 'bed', 230),
              'Synthetic bed.wav',
              MediaRole.signalBed,
            ),
          ),
        ))!;
        final guide = guideAndBed.$1, bed = guideAndBed.$2;
        final original = FocusJourneyDraft(
          title: 'Synthetic extended journey',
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
              durationFrames: 8 * timelineRate,
              bed: JourneyBedReference(
                audioKey: bed.key,
                origin: JourneyBedOrigin.local,
              ),
            ),
          ],
        );
        final saved = (await t.runAsync(() => store.save(original)))!;
        expect(saved.draft.toJson()['schemaVersion'], 1);
        final originalBytes = original.encode();
        await t.binding.setSurfaceSize(const Size(480, 1050));
        addTearDown(() => t.binding.setSurfaceSize(null));
        await t.runAsync(() async {
          await t.pumpWidget(
            _app(
              FocusJourneyLibraryPage(
                library: library,
                engine: engine,
                locale: locale.toLanguageTag(),
                files: picker,
                loadBeds: () async => numbered,
                loadTiming: () async =>
                    File('assets/personal/en-US.json').readAsStringSync(),
              ),
              locale,
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _until(
          t,
          () => find.text(original.title).evaluate().length == 1,
          'v1 saved shelf',
        );
        await _tap(t, find.text(original.title));
        await _until(
          t,
          () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
          'actual setup',
        );
        expect(
          t
              .widget<FocusJourneySetupPage>(find.byType(FocusJourneySetupPage))
              .initial
              .encode(),
          originalBytes,
        );
        final name = words.label(
          'background.${background.name}',
          'UNTRANSLATED',
        );
        final exactLabel = switch (background) {
          TimelineBackground.sweepingPink => copy.quickSweepingPinkNoise,
          TimelineBackground.rainFieldV1 => copy.quickRainField,
          TimelineBackground.oceanFieldV1 => copy.quickOceanField,
          TimelineBackground.seaFieldV1 => copy.quickSeaField,
          _ => throw StateError('fixture'),
        };
        expect(name, exactLabel);
        await _tap(
          t,
          find.descendant(
            of: find.byKey(const ValueKey('journey-background')),
            matching: find.text(copy.audioSourcePresets),
          ),
        );
        await t.tap(find.text(exactLabel).last);
        await t.pumpAndSettle();
        final fade = find.byKey(const ValueKey('journey-end-fade'));
        await t.ensureVisible(fade);
        await t.enterText(fade, '2');
        await t.pump();
        await _tap(t, find.text(copy.fjReview));
        await _until(
          t,
          () => find.text(copy.fjReviewReady).evaluate().isNotEmpty,
          'native exact source review',
        );
        await _tap(t, find.text(copy.fjSaveDraft));
        await _until(
          t,
          () => find.byType(FocusJourneySetupPage).evaluate().isEmpty,
          'saved v2',
        );
        final updated = (await t.runAsync(() => store.load(saved.id)))!.draft;
        expect(updated.background, background);
        expect(updated.endFadeFrames, 2 * timelineRate);
        expect(updated.toJson()['schemaVersion'], 2);
        expect(
          updated.requiredCapabilities,
          contains('ocf.timeline.end-fade.v1'),
        );
        expect(updated.preparation.toJson(), original.preparation.toJson());
        expect(
          updated.holds.map((h) => h.toJson()),
          original.holds.map((h) => h.toJson()),
        );
        await _tap(t, find.text(original.title));
        await _until(
          t,
          () => find.byType(FocusJourneySetupPage).evaluate().length == 1,
          'reopened extended choices',
        );
        expect(
          t
              .widget<FocusJourneySetupPage>(find.byType(FocusJourneySetupPage))
              .initial
              .encode(),
          updated.encode(),
        );
        Navigator.of(t.element(find.byType(FocusJourneySetupPage))).pop();
        await t.pump(const Duration(milliseconds: 450));
        await _until(
          t,
          () =>
              find.byType(FocusJourneySetupPage).evaluate().isEmpty &&
              find
                      .widgetWithText(TextButton, copy.fjExportJourney)
                      .evaluate()
                      .length ==
                  1 &&
              t
                      .widget<TextButton>(
                        find.widgetWithText(TextButton, copy.fjExportJourney),
                      )
                      .onPressed !=
                  null,
          'shelf reload',
        );
        await _tap(t, find.text(copy.fjExportJourney));
        await _tap(
          t,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, copy.fjExportJourney),
          ),
        );
        await _until(
          t,
          () =>
              picker.exports == 1 &&
              find.text(copy.fjExported).evaluate().isNotEmpty,
          'explicit export',
        );
        final exported = (await t.runAsync(
          () => readFocusJourneyRecipe(picker.file),
        ))!;
        expect(exported.encode(), updated.encode());
        await _tap(t, find.text(copy.fjImportJourney));
        await _until(
          t,
          () => find.text(copy.fjSaveImported).evaluate().isNotEmpty,
          'review portable',
        );
        expect(find.text('${copy.fjBackground}: $exactLabel'), findsOneWidget);
        expect(find.textContaining(copy.timelineEndFadeLabel), findsOneWidget);
        await _tap(t, find.text(copy.fjSaveImported));
        await _until(
          t,
          () => find.text(original.title).evaluate().length == 2,
          'explicit import duplicate review',
        );
        final imported = (await t.runAsync(store.list))!
            .singleWhere((r) => r.id != saved.id)
            .draft;
        expect(imported.encode(), exported.encode());
        final media = {guide.key: guide, bed.key: bed};
        final compiled = imported.compile(catalog: catalog, library: media);
        final packed = compiled.playbackRecipe().encode();
        expect(
          PackRecipe.decode(packed).timeline!.toJson(),
          compiled.timeline.toJson(),
        );
        final plan = (await t.runAsync(
          () =>
              buildNativeTimelinePlan(compiled.timeline, library, media.values),
        ))!;
        expect(plan.endFadeFrames, 2 * timelineRate);
        expect(plan.stop, 0);
        expect(plan.mixFlags, background.nativeMixFlag);
        if (background.isFieldRecording) {
          expect(plan.ambiencePath, isNotNull);
          final pinned =
              (jsonDecode(
                File('assets/ambience/field-recordings.json')
                    .readAsStringSync(),
              ) as List).cast<Map<String, dynamic>>().singleWhere(
                (r) =>
                    r['asset'] ==
                    switch (background) {
                      TimelineBackground.rainFieldV1 => 'rain-field-v1.flac',
                      TimelineBackground.oceanFieldV1 => 'ocean-field-v1.flac',
                      TimelineBackground.seaFieldV1 => 'sea-field-v1.flac',
                      _ => '',
                    },
              );
          expect(
            await t.runAsync(
              () => sha256
                  .bind(File(plan.ambiencePath!).openRead())
                  .first
                  .then((d) => d.toString()),
            ),
            pinned['sha256'],
          );
        } else {
          expect(plan.ambiencePath, isNull);
        }
        engine.playTimeline(
          plan.blocks,
          0,
          0,
          mixFlags: plan.mixFlags,
          ambiencePath: plan.ambiencePath,
          endFadeFrames: plan.endFadeFrames,
        );
        expect(engine.state, PlaybackState.playing);
        engine.pause();
        expect(engine.state, PlaybackState.paused);
        engine.resume();
        engine.stop();
        final cover = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
        );
        final output = File('${root.path}/journey-faded.flac');
        final total = compiled.stopFrame;
        Future<void> render(File target, int? endFade) async {
          final marks = <(int, int)>[];
          expect(
            await NativeFlacExport().render(
              blocks: plan.blocks,
              sweeps: plan.sweeps,
              waking: null,
              stop: plan.stop,
              fade: plan.fade,
              mixFlags: plan.mixFlags,
              ambiencePath: plan.ambiencePath,
              endFadeFrames: endFade,
              path: target.path,
              title: 'Synthetic journey',
              cover: cover,
              onProgress: (written, total) => marks.add((written, total)),
            ),
            isTrue,
          );
          expect(marks.last, (total, total));
        }

        await t.runAsync(() => render(output, plan.endFadeFrames));
        final flac = (await t.runAsync(output.readAsBytes))!;
        expect(ascii.decode(flac.take(4).toList()), 'fLaC');
        final packedInfo = ByteData.sublistView(flac).getUint64(18, Endian.big);
        expect(packedInfo >> 44, 48000);
        expect(((packedInfo >> 41) & 7) + 1, 2);
        expect(((packedInfo >> 36) & 31) + 1, 24);
        expect(packedInfo & ((1 << 36) - 1), total);
        if (Platform.environment['OCF_FJ_DECODE_FLAC'] == '1') {
          final unfaded = File('${root.path}/journey-unfaded.flac');
          final reference = File('${root.path}/journey-reference-1s.flac');
          await t.runAsync(() => render(unfaded, null));
          await t.runAsync(() => render(reference, timelineRate));
          Future<Uint8List> decode(File file) async {
            final result = await Process.run('ffmpeg', [
              '-nostdin',
              '-v',
              'error',
              '-i',
              file.path,
              '-f',
              's32le',
              '-acodec',
              'pcm_s32le',
              '-',
            ], stdoutEncoding: null);
            expect(result.exitCode, 0, reason: result.stderr.toString());
            return Uint8List.fromList(result.stdout as List<int>);
          }

          final x = (await t.runAsync(() => decode(output)))!;
          final legacy = (await t.runAsync(() => decode(unfaded)))!;
          final y = (await t.runAsync(() => decode(reference)))!;
          for (final data in [x, legacy, y]) {
            expect(data.length, total * 8);
          }
          // The legacy default shapes only the final repeated bed over
          // min(4s, half the 8s final hold). Explicit full-mix fade replaces
          // that behavior. Before either envelope, bytes must still match.
          final legacyPrefix = (total - 4 * timelineRate) * 8;
          expect(
            sha256.convert(Uint8List.sublistView(x, 0, legacyPrefix)),
            sha256.convert(Uint8List.sublistView(legacy, 0, legacyPrefix)),
          );
          // Both explicit renders bypass the legacy bed-only shape; the
          // two-second envelope must match exactly up to its start.
          final prefix = (total - plan.endFadeFrames!) * 8;
          expect(
            sha256.convert(Uint8List.sublistView(x, 0, prefix)),
            sha256.convert(Uint8List.sublistView(y, 0, prefix)),
          );
          double envelope(int frame, int fade) {
            if (frame < total - fade) return 1;
            final u = (total - 1 - frame) / (fade - 1);
            return u * u * (3 - 2 * u);
          }

          final dx = ByteData.sublistView(x), dy = ByteData.sublistView(y);
          for (
            var frame = total - plan.endFadeFrames!;
            frame < total;
            frame++
          ) {
            final g1 = envelope(frame, timelineRate);
            final ratio = g1 == 0
                ? 0
                : envelope(frame, plan.endFadeFrames!) / g1;
            for (var channel = 0; channel < 2; channel++) {
              final offset = (frame * 2 + channel) * 4;
              final actual = dx.getInt32(offset, Endian.little);
              final expected = dy.getInt32(offset, Endian.little) * ratio;
              // Native mixer float32; PCM is 24bit, decoded into s32.
              expect(
                (actual - expected).abs(),
                lessThanOrEqualTo(3 * 256),
                reason:
                    '${background.name}: fade frame $frame channel $channel',
              );
            }
          }
          expect(dx.getInt32(x.length - 8, Endian.little), 0);
          expect(dx.getInt32(x.length - 4, Endian.little), 0);
        }
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
      },
      skip: !isolated,
    );
  }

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
        'local Energy Ball recording action',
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
      expect(local.readingPrompt, isNotNull);
      expect(local.localNarrationOnly, isTrue);
      expect(local.readingNotes, contains(copy.fjRecordPreparationPacing));
      expect(local.guidedDisplayName, contains(copy.fjPartEnergyBall));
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
