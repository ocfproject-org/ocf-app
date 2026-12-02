// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final bed = LocalAudio(
    'a' * 64,
    'flac',
    'Focus 10',
    MediaRole.signalBed,
    1800,
  );
  final bed2 = LocalAudio(
    'b' * 64,
    'flac',
    'Focus 11',
    MediaRole.signalBed,
    1800,
  );
  final clip = LocalAudio('c' * 64, 'wav', 'Cue', MediaRole.narration, 18.25);
  final clip2 = LocalAudio(
    'd' * 64,
    'wav',
    'Another cue',
    MediaRole.narration,
    5,
  );
  final all = {
    for (final audio in [bed, bed2, clip, clip2]) audio.key: audio,
  };
  int f(num seconds) => timelineFramesForSeconds(seconds.toDouble());
  final first = SessionSegment(
    title: 'Focus 10 for ten minutes',
    bedKey: bed.key,
    fixedFrames: f(600),
    voices: [],
  );
  final second = SessionSegment(
    title: 'Focus 11 with voice',
    bedKey: bed2.key,
    voices: [
      SegmentVoice(clip.key, f(5), .7),
      SegmentVoice(clip2.key, f(10), .5),
    ],
    tailFrames: f(3),
  );

  test(
    'uses measured duration and latest voice end without changing offsets',
    () {
      final timeline = SessionTimeline(
        title: 'Build in order',
        blocks: [first, second, first],
        limitFrames: f(720),
      );
      expect(timeline.resolveDurations(all), [f(600), f(26.25), f(600)]);
      expect(timeline.sources, {bed.key, bed2.key, clip.key, clip2.key});
      expect(timeline.blocks.last, same(first));
      expect(timeline.limitFrames, f(720));
      final decoded = SessionTimeline.fromJson(timeline.toJson());
      expect(decoded.toJson(), timeline.toJson());
    },
  );

  test(
    'rejects unavailable media, escaping paths, and speech past the block',
    () {
      expect(() => first.resolveFrames({}), throwsFormatException);
      expect(
        () => second.resolveFrames({bed2.key: bed2}),
        throwsFormatException,
      );
      expect(
        () => SegmentVoice('../../unknown.wav', 0, 1),
        throwsFormatException,
      );
      final short = SessionSegment(
        title: 'Too short',
        voices: [SegmentVoice(clip.key, f(3), .7)],
        fixedFrames: f(20),
      );
      expect(() => short.resolveFrames(all), throwsFormatException);
      expect(
        () =>
            SessionTimeline(title: 'Too many', blocks: List.filled(65, first)),
        throwsFormatException,
      );
    },
  );

  test(
    'local persistence separates edited presets from existing snapshots',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-timeline-store-');
      addTearDown(() => root.delete(recursive: true));
      final store = TimelineStore(root);
      final empty = await store.read();
      expect(empty.timeline.blocks, isEmpty);
      await store.write(
        SessionTimeline(title: 'Session', blocks: [second, first, second]),
        [first, second.rename('New preset title')],
      );
      final reopened = await TimelineStore(root).read();
      expect(reopened.timeline.blocks.map((s) => s.title), [
        second.title,
        first.title,
        second.title,
      ]);
      expect(reopened.presets.last.title, 'New preset title');
      expect(reopened.timeline.resolveDurations(all), [
        f(26.25),
        f(600),
        f(26.25),
      ]);
      final file = File('${root.path}/session-timeline.json');
      final json = await file.readAsString();
      expect(json, isNot(contains(root.path)));
      expect((await root.list().toList()).length, 1);
    },
  );
}
