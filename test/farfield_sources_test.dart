// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/energy_bar_audio.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/farfield_live_catalog.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_library.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/quick_play_favorites.dart';
import 'package:ocf_preview/saved_bed_replacement.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/web_backup_store.dart';

const primary = 'ocf-farfield:focus-23-voyager';
const background = 'ocf-farfield:relaxation';
const cue = 'ocf-farfield:sam-gamma';

SessionTimeline planFor(
  String bed, {
  int seconds = 5400,
  bool reminders = true,
}) => SessionTimeline(
  title: 'Live practice',
  backgroundAudioKey: background,
  blocks: [
    SessionSegment(
      title: 'Hold',
      bedKey: bed,
      fixedFrames: seconds * timelineRate,
      voices: const [],
      intervalCue: reminders
          ? IntervalFocusCue(
              minutes: 3,
              kind: IntervalCueKind.audioFile,
              audioKey: cue,
            )
          : null,
    ),
  ],
);

Future<void> selectLive(
  WidgetTester tester,
  Finder button,
  String title,
) async {
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    ),
    title,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, title));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ManagedLibrary library;
  setUp(() {
    library = ManagedLibrary(Directory.systemTemp.createTempSync('ocf-live-'));
    RealtimeFocusAudio.configure((_) => true);
  });
  tearDown(() {
    RealtimeFocusAudio.configure((_) => false);
    library.root.deleteSync(recursive: true);
  });

  test(
    '43 plans include every download ID and fit both short and long blocks',
    () async {
      final ids = farfieldLiveCatalog.keys;
      expect(ids, hasLength(43));
      expect(
        ids,
        containsAll((await loadQuickPlayFocusBeds()).map((x) => x.realtimeId)),
      );
      for (final audio in RealtimeFocusAudio.available.values) {
        expect(library.isStandalone(audio), isFalse);
        expect(library.pathOf(audio), audio.key);
        for (final seconds in [1, 1201, 5400, 86400]) {
          final timeline = planFor(audio.key, seconds: seconds);
          final plan = await buildNativeTimelinePlan(
            timeline,
            library,
            const [],
          );
          expect(plan.blocks.single.bed, audio.nativeSource);
          expect(plan.blocks.single.frames, seconds * timelineRate);
          expect(plan.ambiencePath, background);
          expect(plan.intervals.single.path, '$cue?frames=192000');
        }
      }
      expect(await library.list(), isEmpty);
    },
  );

  test(
    'saved mix and timeline, My Morning and ZIP require no phantom media',
    () async {
      final shelf = MorningSessionStore(library);
      final saved = await shelf.saveTimeline(planFor(primary), media: const []);
      expect(saved.playable, isTrue);
      await shelf.pin(saved.id);
      expect((await shelf.pinned()).single.playable, isTrue);
      final mix = MixDraft()
        ..noise = null
        ..timer = 7200;
      mix.files.setAll(0, [background, primary, null]);
      final named = await shelf.saveMix('Generated mix', mix);
      expect((await shelf.load(named.id)).recipe!.mix.files, mix.files);
      for (final session in [saved, named]) {
        final recipe = session.recipe!;
        expect(recipe.media, isEmpty);
        expect(recipe.included, isEmpty);
        expect(
          recipe.encode()['requiredCapabilities'],
          contains('ocf.farfield.live.v1'),
        );
        final zip = File('${library.root.path}/${session.id}.zip');
        await SessionPack.export(
          zip,
          recipe,
          library,
          zip: true,
          preferCompact: true,
        );
        final preview = await SessionPack.preview(zip, library, zip: true);
        expect(preview.missing, isEmpty);
        expect(preview.recipe.liveSources, recipe.liveSources);
        await preview.cancel();
      }
      expect(await library.list(), isEmpty);
      RealtimeFocusAudio.configure((_) => false);
      for (final session in [saved, named]) {
        final disabled = await shelf.load(session.id);
        expect(disabled.playable, isFalse);
        expect(disabled.missingKeys, contains(primary));
      }
      await expectLater(
        buildNativeTimelinePlan(planFor(primary), library, const []),
        throwsFormatException,
      );
      RealtimeFocusAudio.configure((_) => true);
      expect((await shelf.load(saved.id)).playable, isTrue);
    },
  );

  test(
    'ID allowlist does not admit paths, custom durations or voice substitution',
    () {
      for (final key in [
        'ocf-farfield:',
        'ocf-farfield:../x',
        'ocf-farfield:unknown',
        '$primary?frames=4',
        '$primary\u0000',
        '$primary\n',
      ]) {
        expect(() => planFor(key), throwsFormatException);
      }
      expect(() => SegmentVoice(primary, 0, 1), throwsFormatException);
      final invalidMix = MixDraft();
      invalidMix.files[2] = primary;
      expect(() => MixDraft.decode(invalidMix.encode()), throwsFormatException);
      final invalid = const EnergyBarAudioPreferences(narrationKey: primary);
      expect(
        () => EnergyBarAudioPreferences.decode(jsonEncode(invalid.toJson())),
        throwsFormatException,
      );
      final recipe = PackRecipe(
        'Live practice',
        MixDraft()..noise = null,
        const [],
        const {},
        const {},
        planFor(primary),
      );
      final encoded = recipe.encode();
      (encoded['requiredCapabilities'] as List).remove('ocf.farfield.live.v1');
      expect(() => PackRecipe.decode(encoded), throwsFormatException);
    },
  );

  test(
    'Quick Play favorites persist distinct live layers, cue and wall time',
    () async {
      final favorite = QuickPlayFavorite(
        name: 'Morning',
        sourceKey: primary,
        focusSource: true,
        loop: true,
        background: 'customFile',
        backgroundKey: background,
        loopBackground: true,
        primaryGain: .42,
        backgroundGain: .24,
        wallMinute: 480,
        intervalCue: planFor(primary).blocks.single.intervalCue,
      );
      final saved = QuickPlayFavorite.fromJson(
        jsonDecode(jsonEncode(favorite.toJson())),
      );
      expect(saved.id, favorite.id);
      expect(saved.mediaKeys, {primary, background, cue});
      await WebBackupStore(library.root).saveQuickPlayFavorite(saved);
      final scratch = await Directory.systemTemp.createTemp('ocf-live-store-');
      addTearDown(() => scratch.delete(recursive: true));
      final target = await Directory('${scratch.path}/restored').create();
      final work = await Directory('${scratch.path}/work').create();
      final archive = await prepareNativeBackup(
        source: library.root,
        workParent: work,
        categories: {BackupCategory.sessions},
        inspectAudio: (_) async => fail('No recordings expected'),
      );
      addTearDown(archive.dispose);
      final restore = await prepareSelectedNativeRestore(
        archive: archive.file,
        target: target,
        workParent: work,
        categories: {BackupCategory.sessions},
        inspectAudio: (_) async => fail('No recordings expected'),
      );
      addTearDown(restore.dispose);
      expect(restore.unresolvedMedia, 0);
      await restore.apply();
      expect(
        (await WebBackupStore(target).quickPlayFavorites()).single.id,
        saved.id,
      );
      expect(await ManagedLibrary(target).list(), isEmpty);

      for (final seconds in [null, 60, 7200]) {
        final request = QuickPlayRequest(
          source: RealtimeFocusAudio.available[primary]!,
          loop: false,
          durationSeconds: seconds,
          endAt: null,
          background: QuickBackground.none,
          backgroundGain: 0,
        );
        expect(request.audioTimeLimit, seconds ?? 0);
      }
    },
  );

  test(
    'journey reopens and verifies a live bed alongside its background',
    () async {
      final draft = FocusJourneyDraft(
        title: 'Practice',
        preparation: PreparationPlan([
          for (final part in PreparationPart.values)
            PreparationStep(
              part: part,
              option: PreparationOption.off,
              mode: PreparationMode.omitted,
            ),
        ]),
        backgroundAudioKey: background,
        holds: [
          FocusJourneyHold(
            level: 23,
            durationFrames: 4500 * timelineRate,
            bed: JourneyBedReference(
              audioKey: primary,
              origin: JourneyBedOrigin.local,
            ),
          ),
        ],
      );
      final reviewed = FocusJourneyDraft.fromJson(draft.toJson()).compile(
        catalog: FocusJourneyBedCatalog(await loadTimelineFocusBeds()),
        library: RealtimeFocusAudio.available,
      );
      expect(reviewed.timeline.blocks.last.bedKey, primary);
      expect(reviewed.playbackRecipe().media, isEmpty);
      await verifyFocusJourneySources(library, reviewed);
      final updated = replaceSavedBeds(
        reviewed.timeline,
        primary,
        cue,
        RealtimeFocusAudio.available,
      );
      expect(updated.blocks.last.bedKey, cue);
      expect(
        updated.resolveDurations(RealtimeFocusAudio.available),
        reviewed.durations,
      );
    },
  );

  test(
    'visual audio and affirmation keep the voice and its precise duration',
    () async {
      final prefs = const EnergyBarAudioPreferences(
        bedKey: primary,
        ambienceKey: background,
      );
      final restored = EnergyBarAudioPreferences.decode(
        jsonEncode(prefs.toJson()),
      );
      final selected = await resolveVisualAudioForPlayback(
        restored,
        library,
        const [],
        {},
        const [],
      );
      expect(selected.bed!.key, primary);
      expect(selected.ambience!.key, background);
      final voice = LocalAudio(
        'a' * 64,
        'wav',
        'Voice',
        MediaRole.affirmation,
        3.75,
      );
      final timeline = buildAffirmationTrack(
        title: 'Personal',
        voice: voice,
        bed: selected.bed,
      );
      final plan = await buildNativeTimelinePlan(timeline, library, [voice]);
      expect(plan.blocks.single.bed, primary);
      expect(plan.blocks.single.frames, 180000);
      expect(plan.blocks.single.voices.single.path, library.pathOf(voice));
    },
  );

  test(
    'personal functions retain live F10 and F11 over consecutive sections',
    () async {
      final catalog = PersonalFunctionCatalog.decode(
        File('assets/personal/en-US.json').readAsStringSync(),
      );
      final voice = LocalAudio(
        'b' * 64,
        'wav',
        'Guide',
        MediaRole.narration,
        2,
      );
      final f10 = RealtimeFocusAudio('focus-10-mss');
      final f11 = RealtimeFocusAudio('focus-11-original-human-plus');
      final plan = catalog.functions.singleWhere((p) => p.title == 'Imprint');
      final assembled = assemblePersonalFunction(
        plan: plan,
        title: plan.title,
        takes: {for (final key in plan.promptKeys) key: voice},
        focus10: f10,
        focus11: f11,
      );
      final native = await buildNativeTimelinePlan(assembled, library, [voice]);
      for (final live in [f10, f11]) {
        expect(
          native.blocks.where((b) => b.bed == live.key).length,
          greaterThan(1),
        );
      }
      expect(native.blocks.every((b) => b.bedOffset == 0), isTrue);
    },
  );

  test('the generated mix lane can be a plan with no other sources', () async {
    final mix = MixDraft()
      ..noise = null
      ..liveBackground = background;
    final shelf = MorningSessionStore(library);
    final saved = await shelf.saveMix('Background only', mix);
    final loaded = await shelf.load(saved.id);
    expect(loaded.playable, isTrue);
    expect(loaded.recipe!.mix.liveBackground, background);
    expect(loaded.recipe!.liveSources, {background});
    expect(loaded.recipe!.media, isEmpty);
    expect(
      () => MixDraft.decode({...mix.encode(), 'noise': 'pink'}),
      throwsFormatException,
    );
  });

  testWidgets('mix exposes three live choices and keeps speech separate', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final draft = MixDraft();
    Widget panel() => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: MixPanel(
            draft: draft,
            media: const [],
            active: false,
            onSave: null,
          ),
        ),
      ),
    );
    final buttons = find.byKey(const ValueKey('farfield-live-picker'));
    RealtimeFocusAudio.configure((_) => false);
    await tester.pumpWidget(panel());
    expect(buttons, findsNothing);
    RealtimeFocusAudio.configure((_) => true);
    await tester.pumpWidget(panel());
    expect(buttons, findsNWidgets(3));
    expect(
      find.descendant(
        of: find.byType(AudioSourceChooser<String>).at(2),
        matching: buttons,
      ),
      findsNothing,
    );
    for (final (lane, title) in [
      'Relaxation',
      'Focus 23 · Voyager',
      'SAM gamma · Closed path, 40 Hz',
    ].indexed) {
      await selectLive(tester, buttons.at(lane), title);
    }
    expect(draft.files, [background, primary, null]);
    expect(draft.liveBackground, cue);
    expect(draft.noise, isNull);
    expect(draft.loopMask, 3);
    expect(MixDraft.decode(draft.encode()).sourceKeys, {
      primary,
      background,
      cue,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit and reopen a 90-minute timeline bed with no downloads', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(410, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(
      () => tester.pumpWidget(
        MaterialApp(
          home: TimelinePage(
            library: library,
            media: const [],
            starter: SessionTimeline(
              title: 'Long practice',
              blocks: [
                SessionSegment(
                  title: 'Hold',
                  fixedFrames: 5400 * timelineRate,
                  voices: const [],
                ),
              ],
            ),
            loadFocusBeds: () async => [],
          ),
        ),
      ),
    );
    final edit = find.byTooltip('Edit block 1');
    for (var i = 0; i < 250 && edit.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(edit);
    await selectLive(
      tester,
      find.byKey(const ValueKey('farfield-live-picker')),
      'Focus 23 · Voyager',
    );
    final title = find.text('Focus 23 · Voyager · Farfield');
    expect(title, findsOneWidget);
    await tap(find.widgetWithText(FilledButton, 'Save block'));
    await tap(edit);
    expect(title, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search and pick a live-only Quick Play source and a second background',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      QuickPlayRequest? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<QuickPlayRequest>(
                  MaterialPageRoute(
                    builder: (_) => QuickPlayPage(
                      media: const [],
                      chooseFocus: (_) async => fail('No downloads expected'),
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Open'));
      for (final selection in [
        ('primary', 'Focus 23 · Voyager'),
        ('background', 'Relaxation'),
      ]) {
        await selectLive(
          tester,
          find.descendant(
            of: find.byKey(ValueKey('quick-${selection.$1}-source')),
            matching: find.byKey(const ValueKey('farfield-live-picker')),
          ),
          selection.$2,
        );
      }
      await tap(find.text('Start playback'));
      expect(result!.source.key, primary);
      expect(result!.isFocusSource, isTrue);
      expect(result!.backgroundFile!.key, background);
      expect(result!.audioTimeLimit, 3600);
    },
  );

  test(
    'Dart FFI drives real compiled generators, transport and offline export',
    () async {
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      RealtimeFocusAudio.configure(engine.supportsRealtimeBed);
      expect(RealtimeFocusAudio.available, hasLength(43));
      engine.playMix(
        files: [primary, background, null],
        gains: [.4, .25, 0, 0],
        noise: null,
        loopMask: 3,
        ambiencePath: cue,
        stopAfter: 0,
        fade: 0,
        speechOffset: 0,
        speechLength: 0,
        speechGap: 0,
        ambienceCrossfade: 0,
      );
      expect(engine.state, PlaybackState.playing);
      engine.pause();
      expect(engine.state, PlaybackState.paused);
      engine.resume();
      expect(engine.state, PlaybackState.playing);
      engine.stop();
      final plan = await buildNativeTimelinePlan(
        planFor(primary, seconds: 2),
        library,
        const [],
      );
      engine.playTimeline(
        plan.blocks,
        0,
        0,
        ambiencePath: plan.ambiencePath,
        intervals: plan.intervals,
      );
      expect(engine.playbackDuration, closeTo(2, .001));
      engine.stop();
      final out = File('${library.root.path}/render.flac');
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          intervals: plan.intervals,
          ambiencePath: plan.ambiencePath,
          stop: plan.stop,
          fade: plan.fade,
          path: out.path,
          title: 'Live',
          cover: base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
          ),
          onProgress: (_, _) {},
        ),
        isTrue,
      );
      expect(NativeEngine.fileDuration(out.path), closeTo(2, .001));
    },
    skip: Platform.environment['OCF_FARFIELD_PACED_NULL'] != '1',
  );
}
