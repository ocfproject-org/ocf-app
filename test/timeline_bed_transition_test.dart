// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

const capability = 'ocf.timeline.bed-transition.v1';
const requested = 4 * timelineRate;

void main() {
  final bed = LocalAudio('a' * 64, 'wav', 'Bed', MediaRole.signalBed, 30);
  final block = SessionSegment(
    title: 'Block',
    bedKey: bed.key,
    voices: [],
    fixedFrames: 20 * timelineRate,
  );
  SessionTimeline timeline([int? override]) => SessionTimeline(
    title: 'Timeline',
    blocks: [block, block],
    bedTransitionFrames: override,
  );

  test(
    'Auto keeps the old recipe; explicit fade requires schema 8 and bounds',
    () {
      final old = <String, Object?>{
        'schemaVersion': 1,
        'title': 'Timeline',
        'blocks': [block.toJson(), block.toJson()],
        'limitFrames': 0,
      };
      expect(timeline().toJson(), old);
      expect(SessionTimeline.fromJson(old).toJson(), old);
      final next = {
        ...old,
        'schemaVersion': 8,
        'bedTransitionFrames': requested,
      };
      expect(timeline(requested).toJson(), next);
      expect(SessionTimeline.fromJson(next).bedTransitionFrames, requested);
      for (final bad in <Map<String, Object?>>[
        {...old, 'bedTransitionFrames': requested},
        {...old, 'schemaVersion': 8},
        {...next, 'bedTransitionFrames': null},
        {...next, 'bedTransitionFrames': 4.0},
        {...next, 'bedTransitionFrames': timelineBedTransitionMinFrames - 1},
        {...next, 'bedTransitionFrames': timelineBedTransitionMaxFrames + 1},
      ]) {
        expect(() => SessionTimeline.fromJson(bad), throwsFormatException);
      }
      expect(() => timeline(0), throwsFormatException);
    },
  );

  test('persistent working store, native plan and interchange keep one explicit preference', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-bed-transition-test-',
    );
    addTearDown(() => root.delete(recursive: true));
    final store = TimelineStore(root);
    final selection = timeline(requested);
    await store.write(selection, []);
    final durable = await store.read();
    expect(durable.timeline.bedTransitionFrames, requested);
    final file = File('${root.path}/session-timeline.json');
    final raw = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    expect(raw['schemaVersion'], 7);
    final plan = await buildNativeTimelinePlan(
      durable.timeline,
      ManagedLibrary(root),
      [bed],
    );
    expect(plan.bedTransitionFrames, requested);
    expect(plan.durations, [20 * timelineRate, 20 * timelineRate]);
    expect(plan.stop, 0);
    final recipe = PackRecipe(
      selection.title,
      MixDraft()..noise = null,
      [bed],
      {bed.key},
      {},
      selection,
    ).encode();
    expect(recipe['requiredCapabilities'], ['ocf.timeline.v1', capability]);
    expect(PackRecipe.decode(recipe).timeline!.bedTransitionFrames, requested);
    expect(
      () => PackRecipe.decode({
        ...recipe,
        'requiredCapabilities': ['ocf.timeline.v1'],
      }),
      throwsFormatException,
    );
    expect(
      () => PackRecipe.decode({...recipe, 'timeline': timeline().toJson()}),
      throwsFormatException,
    );
    await file.writeAsString(jsonEncode({...raw, 'schemaVersion': 1}));
    await expectLater(store.read(), throwsFormatException);
  });

  test('the real native playback binding accepts explicit fades', () async {
    final root = Directory.current.path;
    final plan = <NativeTimelineBlock>[
      for (final name in ['focus-up', 'focus-down'])
        (
          bed: '$root/assets/focus/$name.flac',
          frames: 20 * timelineRate,
          bedGain: .6,
          bedOffset: 0,
          bedWindowStart: 0,
          bedOriginalFrames: 0,
          bedRepeat: false,
          voices: <NativeTimelineVoice>[],
        ),
    ];
    final engine = NativeEngine(independent: true);
    addTearDown(engine.dispose);
    engine.playTimeline(plan, 0, 0, bedTransitionFrames: requested);
    for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.state, PlaybackState.playing);
    expect(engine.timelineElapsed, greaterThan(0));
    engine.stop();
    final exportRoot = await Directory.systemTemp.createTemp(
      'ocf-fade-export-',
    );
    addTearDown(() => exportRoot.delete(recursive: true));
    final cover = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
    );
    Future<File> render(String name, int? transition, {int flags = 0, List<NativeTimelineBlock>? content, String? ambience}) async {
      final output = File('${exportRoot.path}/$name.flac');
      final marks = <(int, int)>[];
      expect(
        await NativeFlacExport().render(
          blocks: content ?? plan,
          sweeps: const [],
          waking: null,
          stop: 0,
          fade: 0,
          bedTransitionFrames: transition,
          mixFlags: flags,
          ambiencePath: ambience,
          path: output.path,
          title: 'Same title',
          cover: cover,
          onProgress: (written, total) => marks.add((written, total)),
        ),
        isTrue,
      );
      expect(marks.last, (40 * timelineRate, 40 * timelineRate));
      return output;
    }

    final auto = await render('auto', null);
    final explicitAuto = await render('same-auto', 3 * timelineRate ~/ 2);
    final longer = await render('longer', requested);
    expect(await auto.readAsBytes(), await explicitAuto.readAsBytes());
    expect(await longer.readAsBytes(), isNot(await auto.readAsBytes()));
    expect(ascii.decode((await longer.readAsBytes()).take(4).toList()), 'fLaC');
    final holds = <NativeTimelineBlock>[
      for (var i = 0; i < 2; i++)
        (bed: null, frames: 20 * timelineRate, bedGain: 0.0, bedOffset: 0,
          bedWindowStart: 0, bedOriginalFrames: 0, bedRepeat: false,
          voices: <NativeTimelineVoice>[]),
    ];
    final quiet = await render('silence', null, content: holds);
    final withMix = await render('noise-and-cue', null, flags: 0x11, content: holds);
    expect(await quiet.readAsBytes(), isNot(await withMix.readAsBytes()));
    expect(ascii.decode((await withMix.readAsBytes()).take(4).toList()), 'fLaC');
    final rain = '$root/assets/ambience/rain.flac';
    final ocean = '$root/assets/ambience/ocean-surf.flac';
    final rainExport = await render('rain', null, content: holds, ambience: rain);
    final oceanExport = await render('ocean', null, content: holds, ambience: ocean);
    expect(await rainExport.readAsBytes(), isNot(await quiet.readAsBytes()));
    expect(await oceanExport.readAsBytes(), isNot(await rainExport.readAsBytes()));
    for (final ambience in [rain, ocean]) {
      engine.playTimeline(holds, 0, 0, ambiencePath: ambience);
      for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(engine.timelineElapsed, greaterThan(0));
      engine.pause();
      final paused = engine.timelineElapsed;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engine.timelineElapsed, paused);
      engine.resume();
      engine.stop();
    }
    for (final (kind, ambience) in [(NoiseColor.rain, rain), (NoiseColor.ocean, ocean)]) {
      // All three existing audio lanes coexist with the natural fourth lane.
      engine.playMix(
        files: [rain, ocean, rain],
        gains: [.15, .2, .3, .5],
        noise: kind,
        ambiencePath: ambience,
        loopMask: 7,
        stopAfter: 4,
        fade: 1,
        speechOffset: 0,
        speechLength: 12,
        speechGap: 0,
        ambienceCrossfade: 0,
      );
      expect(engine.state, PlaybackState.playing);
      engine.setGain(3, .25);
      engine.pause();
      expect(engine.state, PlaybackState.paused);
      engine.resume();
      expect(engine.state, PlaybackState.playing);
      engine.stop();
      expect(engine.state, PlaybackState.stopped);
    }
    engine.playTimeline(holds, 0, 0, mixFlags: 0x11);
    for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.timelineElapsed, greaterThan(0));
    engine.pause();
    final paused = engine.timelineElapsed;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(engine.timelineElapsed, paused);
    engine.resume();
    engine.stop();
    final source = await Directory('${exportRoot.path}/backup-source').create();
    final target = await Directory('${exportRoot.path}/backup-target').create();
    final work = await Directory('${exportRoot.path}/backup-work').create();
    final library = ManagedLibrary(source);
    final actualBed = await library.importFile(
      File('$root/assets/focus/focus-up.flac'),
      'Fixture bed.flac',
      MediaRole.signalBed,
    );
    final stored = SessionTimeline(
      title: 'Backup fade timeline',
      blocks: [
        for (var i = 0; i < 2; i++)
          SessionSegment(
            title: 'Bed block',
            bedKey: actualBed.key,
            voices: [],
            fixedFrames: 20 * timelineRate,
          ),
      ],
      bedTransitionFrames: requested,
      background: TimelineBackground.pink,
      transitionCue: TimelineTransitionCue.gong,
    );
    await TimelineStore(source).write(stored, []);
    final backup = await prepareNativeBackup(source: source, workParent: work);
    try {
      final restore = await prepareNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
      );
      try {
        await restore.apply();
        expect(
          (await TimelineStore(target).read()).timeline.toJson(),
          stored.toJson(),
        );
      } finally {
        await restore.dispose();
      }
    } finally {
      await backup.dispose();
    }
    engine.playTimeline(plan, 0, 0);
    expect(engine.state, PlaybackState.playing);
  }, skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1');
}
