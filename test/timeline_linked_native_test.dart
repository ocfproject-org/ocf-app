// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final background in [TimelineBackground.pink, TimelineBackground.sweepingPink,
      TimelineBackground.rainFieldV1, TimelineBackground.oceanFieldV1, TimelineBackground.seaFieldV1]) {
  test(
    'linked native plan dispatches v8 with ${background.name}, fade, playback and FLAC export',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-linked-native-');
      addTearDown(() => root.delete(recursive: true));
      final hold = SessionSegment(
        title: 'Silent hold',
        bedKey: null,
        voices: [],
        fixedFrames: 2 * timelineRate,
      );
      final arrangement = ReusableTimeline(
        settings: SessionTimeline(
          title: 'Synthetic',
          blocks: [],
          background: background,
          transitionCue: TimelineTransitionCue.gong,
          endFadeFrames: timelineRate,
        ),
        definitions: [ReusableBlockDefinition.fromSegment('hold', hold)],
        placements: [
          for (final id in ['first', 'middle', 'last'])
            TimelinePlacement(
              id: id,
              definitionId: 'hold',
              fixedFrames: 2 * timelineRate,
            ),
        ],
        joins: [
          TimelinePlacementJoin(
            fromId: 'first',
            toId: 'middle',
            cue: PlacementCue.chime,
            fade: PlacementFade.duration,
            fadeFrames: 2 * timelineRate,
          ),
          TimelinePlacementJoin(
            fromId: 'middle',
            toId: 'last',
            cue: PlacementCue.none,
            fade: PlacementFade.auto,
          ),
        ],
      );
      final timeline = arrangement.compile({});
      await TimelineStore(root).write(timeline, []);
      final reopened = (await TimelineStore(root).read()).timeline;
      expect(reopened.background, background);
      expect(reopened.endFadeFrames, timelineRate);
      final plan = await buildNativeTimelinePlan(
        reopened,
        ManagedLibrary(root),
        [],
      );
      expect(plan.joins, [
        (bedTransitionFrames: 2 * timelineRate, cue: 1),
        (bedTransitionFrames: 0, cue: 0),
      ]);
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      engine.playTimeline(
        plan.blocks,
        plan.stop / timelineRate,
        plan.fade / timelineRate,
        sweeps: plan.sweeps,
        wakingWindows: plan.waking,
        bedTransitionFrames: plan.bedTransitionFrames,
        mixFlags: plan.mixFlags,
        ambiencePath: plan.ambiencePath,
        endFadeFrames: plan.endFadeFrames,
        joins: plan.joins,
      );
      for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(engine.timelineElapsed, greaterThan(0));
      engine.pause();
      final paused = engine.timelineElapsed;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(engine.timelineElapsed, paused);
      engine.resume();
      for (var i = 0; i < 900 && engine.state == PlaybackState.playing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(engine.takeWholeTimelineReceipt(), isTrue);
      expect(engine.takeWholeTimelineReceipt(), isFalse);
      final cover = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
      );
      Future<List<int>> render(
        String name,
        List<NativeTimelineJoin> joins,
      ) async {
        final file = File('${root.path}/$name.flac');
        final marks = <(int, int)>[];
        expect(
          await NativeFlacExport().render(
            blocks: plan.blocks,
            sweeps: plan.sweeps,
            waking: null,
            wakingWindows: plan.waking,
            stop: plan.stop,
            fade: plan.fade,
            bedTransitionFrames: plan.bedTransitionFrames,
            mixFlags: plan.mixFlags,
            ambiencePath: plan.ambiencePath,
            endFadeFrames: plan.endFadeFrames,
            joins: joins,
            path: file.path,
            title: 'Synthetic',
            cover: cover,
            onProgress: (done, total) => marks.add((done, total)),
          ),
          isTrue,
        );
        expect(marks.last, (6 * timelineRate, 6 * timelineRate));
        return file.readAsBytes();
      }

      final mixed = await render('mixed', plan.joins);
      final old = await render('legacy', []);
      expect(ascii.decode(mixed.take(4).toList()), 'fLaC');
      expect(mixed, isNot(old));
    },
    skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1'
        ? 'Paced-null engine required.'
        : false,
  );
  }
}
