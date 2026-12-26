// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/quick_play_ambience.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

const _capability = 'ocf.background.stereo-sweeping-pink.v1';
const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR'), Locale('fr')];
final _hold = SessionSegment(
  title: 'Hold',
  voices: [],
  fixedFrames: 12 * timelineRate,
);
final _bed = LocalAudio(
  'a' * 64,
  'flac',
  'Synthetic bed',
  MediaRole.signalBed,
  30,
);

MaterialApp _host(Locale locale, Widget home) => MaterialApp(
  locale: locale,
  supportedLocales: _locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: home,
);

Future<void> _wait(WidgetTester tester, bool Function() ready) async {
  final watch = Stopwatch()..start();
  while (!ready() && watch.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(ready(), isTrue);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty)
    await tester.scrollUntilVisible(
      finder,
      180,
      scrollable: find.byType(Scrollable).first,
    );
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

SessionTimeline _sweepTimeline() => SessionTimeline(
  title: 'Sweeping pink',
  blocks: [_hold, _hold],
  background: TimelineBackground.sweepingPink,
  transitionCue: TimelineTransitionCue.chime,
  bedTransitionFrames: 48000,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('serialization and ABI mapping reject unsupported or mismatched backgrounds', () async {
    expect(NoiseColor.values.map((n) => n.name).toList(), [
      'white',
      'pink',
      'brown',
      'rain',
      'ocean',
      'sweepingPink',
      'rainFieldV1',
      'oceanFieldV1',
      'seaFieldV1',
    ]);
    expect(NoiseColor.values.map((n) => n.nativeCode).toList(), [
      0,
      1,
      2,
      -1,
      -1,
      3,
      -1,
      -1,
      -1,
    ]);
    expect(TimelineBackground.values.map((n) => n.nativeMixFlag).toList(), [
      1,
      2,
      3,
      0,
      0,
      4,
      0,
      0,
      0,
    ]);
    expect(QuickBackground.sweepingPink.noise, NoiseColor.sweepingPink);
    expect(QuickBackground.sweepingPink.asset, isNull);

    final mix = MixDraft()..noise = NoiseColor.sweepingPink;
    mix.gains[3] = .52;
    mix.muted[3] = true;
    final encoded = mix.encode();
    expect(encoded['schemaVersion'], 3);
    expect(encoded['noise'], 'sweepingPink');
    expect(MixDraft.decode(encoded).encode(), encoded);
    for (final old in [1, 2]) {
      expect(
        () => MixDraft.decode({...encoded, 'schemaVersion': old}),
        throwsFormatException,
      );
    }
    expect(
      () => MixDraft.decode({...encoded, 'noise': 'pink'}),
      throwsFormatException,
    );
    final recipe = PackRecipe('Sweep mix', mix, [], {}).encode();
    expect(recipe['requiredCapabilities'], ['ocf.mix.v1', _capability]);
    expect(PackRecipe.decode(recipe).mix.encode(), encoded);
    expect(
      () => PackRecipe.decode({
        ...recipe,
        'requiredCapabilities': ['ocf.mix.v1'],
      }),
      throwsFormatException,
    );
    expect(
      () => PackRecipe.decode({...recipe, 'mix': MixDraft().encode()}),
      throwsFormatException,
    );

    final timeline = _sweepTimeline();
    final json = timeline.toJson();
    expect(json['schemaVersion'], 12);
    expect(json['background'], 'sweepingPink');
    expect(SessionTimeline.fromJson(json).toJson(), json);
    for (final old in [1, 9, 10, 11]) {
      expect(
        () => SessionTimeline.fromJson({...json, 'schemaVersion': old}),
        throwsFormatException,
      );
    }
    expect(
      () => SessionTimeline.fromJson({...json, 'background': 'rain'}),
      throwsFormatException,
    );
    expect(
      () => SessionTimeline.fromJson({...json, 'background': 'pink'}),
      throwsFormatException,
    );
    final timelineRecipe = PackRecipe(
      timeline.title,
      MixDraft()..noise = null,
      [],
      {},
      {},
      timeline,
    ).encode();
    expect(timelineRecipe['requiredCapabilities'], [
      'ocf.timeline.v1',
      'ocf.timeline.bed-transition.v1',
      _capability,
    ]);
    expect(PackRecipe.decode(timelineRecipe).timeline!.toJson(), json);
    expect(
      () => PackRecipe.decode({
        ...timelineRecipe,
        'requiredCapabilities': [
          'ocf.timeline.v1',
          'ocf.timeline.bed-transition.v1',
        ],
      }),
      throwsFormatException,
    );

    final root = await Directory.systemTemp.createTemp('ocf-sweeping-pink-');
    addTearDown(() => root.delete(recursive: true));
    final source = await Directory('${root.path}/source').create();
    final target = await Directory('${root.path}/target').create();
    final work = await Directory('${root.path}/work').create();
    await mix.save(source);
    await TimelineStore(source).write(timeline, []);
    expect((await MixDraft.load(source))!.encode(), encoded);
    expect((await TimelineStore(source).read()).timeline.toJson(), json);
    final plan = await buildNativeTimelinePlan(
      timeline,
      ManagedLibrary(source),
      [],
    );
    expect(plan.mixFlags, 0x14);
    expect(plan.ambiencePath, isNull);
    expect(plan.durations, [12 * timelineRate, 12 * timelineRate]);
    expect(plan.stop, 0);
    final backup = await prepareNativeBackup(source: source, workParent: work);
    try {
      final restore = await prepareNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
      );
      try {
        expect(restore.unresolvedMedia, 0);
        await restore.apply();
        expect((await MixDraft.load(target))!.encode(), encoded);
        expect((await TimelineStore(target).read()).timeline.toJson(), json);
        expect(
          await Directory('${target.path}/cache/quick-play-ambience').exists(),
          isFalse,
        );
      } finally {
        await restore.dispose();
      }
    } finally {
      await backup.dispose();
    }
  });

  test('end fade combines with v12/v13 backgrounds, explicit capabilities and backup', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-community-combined-',
    );
    addTearDown(() => root.delete(recursive: true));
    const fadeCap = 'ocf.timeline.end-fade.v1';
    const fieldCap = 'ocf.background.field-recordings.v1';
    for (final background in [
      TimelineBackground.sweepingPink,
      TimelineBackground.rainFieldV1,
      TimelineBackground.oceanFieldV1,
      TimelineBackground.seaFieldV1,
    ]) {
      final timeline = SessionTimeline(
        title: background.name,
        blocks: [_hold, _hold],
        background: background,
        bedTransitionFrames: timelineRate,
        endFadeFrames: 2 * timelineRate,
      );
      final json = timeline.toJson();
      final sweeping = background == TimelineBackground.sweepingPink;
      final version = sweeping ? 12 : 13;
      expect(json['schemaVersion'], version);
      expect(SessionTimeline.fromJson(json).toJson(), json);
      expect(json['endFadeFrames'], 2 * timelineRate);
      for (final wrong in [9, 10, 11, sweeping ? 13 : 12]) {
        expect(
          () => SessionTimeline.fromJson({...json, 'schemaVersion': wrong}),
          throwsFormatException,
        );
      }
      for (final malformed in [null, 0, 1.5, timelineRate - 1]) {
        expect(
          () => SessionTimeline.fromJson({...json, 'endFadeFrames': malformed}),
          throwsFormatException,
        );
      }
      final pack = PackRecipe(
        timeline.title,
        MixDraft()..noise = null,
        [],
        {},
        {},
        timeline,
      ).encode();
      final caps = (pack['requiredCapabilities'] as List).cast<String>();
      expect(caps, containsAll([fadeCap, sweeping ? _capability : fieldCap]));
      expect(PackRecipe.decode(pack).timeline!.toJson(), json);
      for (final missing in [fadeCap, sweeping ? _capability : fieldCap]) {
        expect(
          () => PackRecipe.decode({
            ...pack,
            'requiredCapabilities': caps.where((c) => c != missing).toList(),
          }),
          throwsFormatException,
        );
      }
      final source = await Directory('${root.path}/source-${background.name}')
          .create();
      final target = await Directory('${root.path}/target-${background.name}')
          .create();
      final work = await Directory('${root.path}/work-${background.name}')
          .create();
      await TimelineStore(source).write(timeline, []);
      final plan = await buildNativeTimelinePlan(
        timeline,
        ManagedLibrary(source),
        [],
      );
      expect(plan.stop, 0);
      expect(plan.endFadeFrames, 2 * timelineRate);
      expect(plan.mixFlags, sweeping ? 4 : 0);
      expect(plan.ambiencePath == null, sweeping);
      final graph = ReusableTimeline.fromLegacy(timeline).withJoin(
        TimelinePlacementJoin(
          fromId: 'placement-1',
          toId: 'placement-2',
          cue: PlacementCue.chime,
          fade: PlacementFade.duration,
          fadeFrames: 2 * timelineRate,
        ),
      );
      final linked = graph.compile({});
      final linkedJson = linked.toJson();
      expect(linkedJson['schemaVersion'], 14);
      expect(graph.settings.toJson()['schemaVersion'], version);
      expect(SessionTimeline.fromJson(linkedJson).toJson(), linkedJson);
      final linkedPack = PackRecipe(
        linked.title,
        MixDraft()..noise = null,
        [],
        {},
        {},
        linked,
      ).encode();
      final allCaps = (linkedPack['requiredCapabilities'] as List)
          .cast<String>();
      const placementCap = 'ocf.timeline.reusable-placements.v1';
      expect(
        allCaps,
        containsAll([fadeCap, sweeping ? _capability : fieldCap, placementCap]),
      );
      expect(PackRecipe.decode(linkedPack).timeline!.toJson(), linkedJson);
      for (final missing in [
        placementCap,
        fadeCap,
        sweeping ? _capability : fieldCap,
      ]) {
        expect(
          () => PackRecipe.decode({
            ...linkedPack,
            'requiredCapabilities': allCaps.where((c) => c != missing).toList(),
          }),
          throwsFormatException,
        );
      }
      final linkedPlan = await buildNativeTimelinePlan(
        linked,
        ManagedLibrary(source),
        [],
      );
      expect(linkedPlan.joins, [
        (bedTransitionFrames: 2 * timelineRate, cue: 1),
      ]);
      expect(linkedPlan.mixFlags & 15, sweeping ? 4 : 0);
      expect(linkedPlan.ambiencePath == null, sweeping);
      expect(linkedPlan.endFadeFrames, 2 * timelineRate);
      await TimelineStore(source).write(linked, []);
      final backup = await prepareNativeBackup(
        source: source,
        workParent: work,
      );
      try {
        final restore = await prepareNativeRestore(
          archive: backup.file,
          target: target,
          workParent: work,
        );
        try {
          expect(restore.unresolvedMedia, 0);
          await restore.apply();
          expect(
            (await TimelineStore(target).read()).timeline.toJson(),
            linkedJson,
          );
        } finally {
          await restore.dispose();
        }
      } finally {
        await backup.dispose();
      }
    }
  });

  for (final locale in _locales) {
    for (final selected in [
      QuickBackground.sweepingPink,
      QuickBackground.rainFieldV1,
      QuickBackground.oceanFieldV1,
      QuickBackground.seaFieldV1,
    ]) {
      testWidgets(
        'Quick Play and custom mix surface the real sweeping option: $locale ${selected.name}',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(390, 950));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final copy = await AppLocalizations.delegate.load(locale);
          QuickPlayRequest? result;
          await tester.pumpWidget(
            _host(
              locale,
              Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await Navigator.of(context).push<QuickPlayRequest>(
                      MaterialPageRoute(
                        builder: (_) => QuickPlayPage(
                          media: const [],
                          focusPicker: (choose) => TextButton(
                            onPressed: () => choose(_bed),
                            child: const Text('Select synthetic bed'),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          );
          await _tap(tester, find.text('Open'));
          await _tap(
            tester,
            find.descendant(
              of: find.byKey(const ValueKey('quick-primary-source')),
              matching: find.text(copy.audioSourcePresets),
            ),
          );
          await _tap(tester, find.text('Select synthetic bed'));
          await _tap(
            tester,
            find.descendant(
              of: find.byKey(const ValueKey('quick-background-source')),
              matching: find.text(copy.audioSourcePresets),
            ),
          );
          await _tap(
            tester,
            find.text(selected.label(copy)).hitTestable().last,
          );
          await _tap(tester, find.text(copy.quickStart));
          expect(result!.source, _bed);
          expect(result!.background, selected);
          if (selected == QuickBackground.sweepingPink) {
            expect(result!.background.noise!.nativeCode, 3);
          } else {
            expect(result!.background.asset, isNotNull);
            expect(result!.background.noise, isNull);
          }
          final draft = MixDraft();
          await tester.pumpWidget(
            _host(
              locale,
              Scaffold(
                body: SingleChildScrollView(
                  child: MixPanel(
                    media: const [],
                    draft: draft,
                    active: false,
                    onSave: null,
                  ),
                ),
              ),
            ),
          );
          final noise = find.widgetWithText(
            OutlinedButton,
            copy.audioSourcePresets,
          );
          await _tap(tester, noise);
          await _tap(
            tester,
            find.text(selected.label(copy)).hitTestable().last,
          );
          expect(draft.noise, NoiseColor.values.byName(selected.name));
          expect(
            draft.encode()['schemaVersion'],
            selected == QuickBackground.sweepingPink ? 3 : 4,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Timeline UI saves and reopens the actual sweeping option: $locale ${selected.name}',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 1500));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final root = (await tester.runAsync(
            () => Directory.systemTemp.createTemp('ocf-sweep-ui-'),
          ))!;
          addTearDown(() => root.delete(recursive: true));
          final store = TimelineStore(root);
          final before = SessionTimeline(
            title: 'Saved timeline',
            blocks: [_hold, _hold],
          );
          await tester.runAsync(() => store.write(before, []));
          final library = ManagedLibrary(root);
          final copy = await AppLocalizations.delegate.load(locale);
          final save = find.widgetWithText(OutlinedButton, copy.timelineSave);
          final noise = find.byKey(const ValueKey('timeline-background'));
          final endFade = find.byWidgetPredicate(
            (w) =>
                w is DropdownMenu<int> &&
                (w.label as Text?)?.data == copy.timelineEndFadeLabel,
          );
          Future<void> mount({
            required int expectedFade,
            bool chooseFade = false,
          }) async {
            await tester.pumpWidget(
              _host(locale, TimelinePage(library: library, media: const [])),
            );
            await _wait(
              tester,
              () =>
                  save.evaluate().isNotEmpty &&
                  tester.widget<OutlinedButton>(save).onPressed != null,
            );
            // The end-fade menu sits above Optional timeline sounds; choose
            // it before expanding the lower controls. A lazily built list
            // may recycle the upper menu once scrolled to a background.
            if (endFade.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                endFade,
                200,
                scrollable: find.byType(Scrollable).first,
              );
            }
            expect(
              tester.widget<DropdownMenu<int>>(endFade).initialSelection,
              expectedFade,
            );
            if (chooseFade) {
              await _tap(tester, endFade);
              await _tap(
                tester,
                find
                    .text(copy.timelineBedTransitionDuration(5))
                    .hitTestable()
                    .last,
              );
            }
            await _tap(tester, find.text(copy.timelineOptionalSounds));
          }

          await mount(expectedFade: 0, chooseFade: true);
          expect(
            tester.widget<AudioSourceChooser<Object>>(noise).selection,
            isNull,
          );
          await _tap(
            tester,
            find.descendant(
              of: noise,
              matching: find.text(copy.audioSourcePresets),
            ),
          );
          await _tap(
            tester,
            find.text(selected.label(copy)).hitTestable().last,
          );
          await tester.ensureVisible(save);
          await tester.tap(save);
          await tester.pump();
          await _wait(
            tester,
            () => tester.widget<OutlinedButton>(save).onPressed != null,
          );
          final saved = (await tester.runAsync(() => store.read()))!.timeline;
          expect(
            saved.background,
            TimelineBackground.values.byName(selected.name),
          );
          expect(
            saved.toJson()['schemaVersion'],
            selected == QuickBackground.sweepingPink ? 12 : 13,
          );
          expect(saved.endFadeFrames, 5 * timelineRate);
          expect(
            saved.blocks.map((b) => b.toJson()),
            before.blocks.map((b) => b.toJson()),
          );
          await tester.pumpWidget(const SizedBox());
          await mount(expectedFade: 5 * timelineRate);
          expect(
            tester.widget<AudioSourceChooser<Object>>(noise).selection!.value,
            TimelineBackground.values.byName(selected.name),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  test('paced native engine accepts the new mapping, pauses and exports exact frame count', () async {
    final root = await Directory.systemTemp.createTemp('ocf-sweep-native-');
    addTearDown(() => root.delete(recursive: true));
    final plan = await buildNativeTimelinePlan(
      _sweepTimeline(),
      ManagedLibrary(root),
      [],
    );
    final engine = NativeEngine(independent: true);
    addTearDown(engine.dispose);
    engine.playNoise(NoiseColor.sweepingPink, 4, 1);
    expect(engine.state, PlaybackState.playing);
    engine.pause();
    expect(engine.state, PlaybackState.paused);
    engine.resume();
    engine.stop();
    engine.playMix(
      files: const [null, null, null],
      gains: const [0, 0, 0, .35],
      noise: NoiseColor.sweepingPink,
      loopMask: 0,
      stopAfter: 4,
      fade: 1,
      speechOffset: 0,
      speechLength: 0,
      speechGap: 0,
      ambienceCrossfade: 0,
    );
    expect(engine.state, PlaybackState.playing);
    engine.pause();
    expect(engine.state, PlaybackState.paused);
    engine.resume();
    engine.stop();
    engine.playTimeline(
      plan.blocks,
      0,
      0,
      bedTransitionFrames: plan.bedTransitionFrames,
      mixFlags: plan.mixFlags,
    );
    for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.timelineElapsed, greaterThan(0));
    engine.pause();
    final stopped = engine.timelineElapsed;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(engine.timelineElapsed, stopped);
    engine.resume();
    engine.stop();
    final cover = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
    );
    Future<List<int>> export(String name, int flags) async {
      final output = File('${root.path}/$name.flac');
      final marks = <(int, int)>[];
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          stop: 0,
          fade: 0,
          bedTransitionFrames: plan.bedTransitionFrames,
          mixFlags: flags,
          path: output.path,
          title: 'Identical',
          cover: cover,
          onProgress: (written, total) => marks.add((written, total)),
        ),
        isTrue,
      );
      expect(marks.last, (24 * timelineRate, 24 * timelineRate));
      final bytes = await output.readAsBytes();
      expect(ascii.decode(bytes.take(4).toList()), 'fLaC');
      return bytes;
    }

    final sweeping = await export('sweeping', plan.mixFlags);
    expect(await export('repeat', plan.mixFlags), sweeping);
    expect(await export('pink', 0x12), isNot(sweeping));
    final faded = File('${root.path}/sweeping-faded.flac');
    final fadeMarks = <(int, int)>[];
    engine.playTimeline(
      plan.blocks,
      0,
      0,
      mixFlags: plan.mixFlags,
      bedTransitionFrames: plan.bedTransitionFrames,
      endFadeFrames: 2 * timelineRate,
    );
    expect(engine.state, PlaybackState.playing);
    engine.pause();
    expect(engine.state, PlaybackState.paused);
    engine.resume();
    engine.stop();
    expect(
      await NativeFlacExport().render(
        blocks: plan.blocks,
        sweeps: plan.sweeps,
        waking: null,
        stop: 0,
        fade: 0,
        mixFlags: plan.mixFlags,
        bedTransitionFrames: plan.bedTransitionFrames,
        endFadeFrames: 2 * timelineRate,
        path: faded.path,
        title: 'Identical',
        cover: cover,
        onProgress: (written, total) => fadeMarks.add((written, total)),
      ),
      isTrue,
    );
    expect(fadeMarks.last, (24 * timelineRate, 24 * timelineRate));
    expect(await faded.readAsBytes(), isNot(sweeping));
  }, skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1');
  test(
    'actual bundled nature assets match credit provenance and legacy hashes',
    () async {
      final credits = await rootBundle.loadString(
        'assets/ambience/FIELD_RECORDINGS.md',
      );
      final rows = jsonDecode(
        await File('assets/ambience/field-recordings.json').readAsString(),
      ) as List;
      expect(rows.length, 3);
      for (final row in rows.cast<Map<String, dynamic>>()) {
        final blob = await rootBundle.load('assets/ambience/${row['asset']}');
        final bytes = blob.buffer.asUint8List(
          blob.offsetInBytes,
          blob.lengthInBytes,
        );
        expect(bytes.length, row['bytes']);
        expect(sha256.convert(bytes).toString(), row['sha256']);
        expect(credits, contains(row['title']));
        expect(credits, contains(row['source']));
        expect(credits, contains(row['creator']));
        expect(credits, contains(row['licenseUrl']));
        expect(row['truePeakDbfs'], lessThanOrEqualTo(-12.5));
        expect(
          (row['seamJumpOverDiffRms'] as List).cast<num>().every((x) => x <= 3),
          isTrue,
        );
      }
      for (final (asset, hash) in [
        (
          rainAmbienceAsset,
          'df1e6d350dd101459c99c73d18f8e1d2b3d36ca3e993f75d30ed725490c0dd4e',
        ),
        (
          oceanAmbienceAsset,
          'f3123166636cadee8b5b7b6f7fc9570e415f7db2dba18bce256cc1b75dc264a4',
        ),
      ]) {
        final blob = await rootBundle.load(asset);
        expect(
          sha256
              .convert(
                blob.buffer.asUint8List(blob.offsetInBytes, blob.lengthInBytes),
              )
              .toString(),
          hash,
        );
      }
    },
  );

  test('native Quick Play, custom mix, timeline pause/resume and FLAC for every field recording', () async {
    final root = await Directory.systemTemp.createTemp('ocf-field-native-');
    addTearDown(() => root.delete(recursive: true));
    final engine = NativeEngine(independent: true);
    addTearDown(engine.dispose);
    final cover = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
    );
    final bed = await quickPlayAmbiencePath(root, rainAmbienceAsset);
    void pauseResume() {
      expect(engine.state, PlaybackState.playing);
      engine.pause();
      expect(engine.state, PlaybackState.paused);
      engine.resume();
      engine.stop();
    }

    for (final quick in QuickBackground.values.where(
      (x) => x.name.endsWith('FieldV1'),
    )) {
      final noise = NoiseColor.values.byName(quick.name);
      final path = await quickPlayAmbiencePath(root, quick.asset!);
      expect(mixAmbienceAsset(noise), quick.asset);
      engine.playMix(
        files: [bed, path, null],
        gains: [1, .35, 0, 0],
        noise: null,
        loopMask: 3,
        stopAfter: 4,
        fade: 0,
        speechOffset: 0,
        speechLength: 0,
        speechGap: 0,
        ambienceCrossfade: 0,
      );
      pauseResume();
      engine.playMix(
        files: [null, null, null],
        gains: [0, 0, 0, .35],
        noise: noise,
        ambiencePath: path,
        loopMask: 0,
        stopAfter: 4,
        fade: 0,
        speechOffset: 0,
        speechLength: 0,
        speechGap: 0,
        ambienceCrossfade: 0,
      );
      pauseResume();
      final timeline = SessionTimeline(
        title: quick.name,
        blocks: [_hold, _hold],
        background: TimelineBackground.values.byName(quick.name),
      );
      final plan = await buildNativeTimelinePlan(
        timeline,
        ManagedLibrary(root),
        [],
      );
      expect(plan.ambiencePath, path);
      engine.playTimeline(
        plan.blocks,
        0,
        0,
        mixFlags: plan.mixFlags,
        ambiencePath: path,
      );
      for (var i = 0; i < 100 && engine.timelineElapsed <= 0; ++i) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(engine.timelineElapsed, greaterThan(0));
      pauseResume();
      final output = File('${root.path}/${quick.name}.flac');
      final marks = <(int, int)>[];
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          stop: 0,
          fade: 0,
          mixFlags: plan.mixFlags,
          ambiencePath: path,
          path: output.path,
          title: quick.name,
          cover: cover,
          onProgress: (written, total) => marks.add((written, total)),
        ),
        isTrue,
      );
      expect(marks.last, (24 * timelineRate, 24 * timelineRate));
      expect(
        ascii.decode((await output.readAsBytes()).take(4).toList()),
        'fLaC',
      );
      // Same real FFI input with the optional v7 natural ending, no
      // simulated stop/deadline. Separate v6 result above remains covered.
      final fadeFrames = 2 * timelineRate;
      engine.playTimeline(
        plan.blocks,
        0,
        0,
        mixFlags: plan.mixFlags,
        ambiencePath: path,
        endFadeFrames: fadeFrames,
      );
      pauseResume();
      final faded = File('${root.path}/${quick.name}-fade.flac');
      final fadeMarks = <(int, int)>[];
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          stop: 0,
          fade: 0,
          mixFlags: plan.mixFlags,
          ambiencePath: path,
          endFadeFrames: fadeFrames,
          path: faded.path,
          title: quick.name,
          cover: cover,
          onProgress: (written, total) => fadeMarks.add((written, total)),
        ),
        isTrue,
      );
      expect(fadeMarks.last, (24 * timelineRate, 24 * timelineRate));
      expect(await faded.readAsBytes(), isNot(await output.readAsBytes()));
    }
  }, skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1');
}
