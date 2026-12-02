// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_ranges.dart';

void main() {
  int minute(int t) => t * 60 * timelineRate;
  final original = LocalAudio(
    'a' * 64,
    'flac',
    'F11 example',
    MediaRole.signalBed,
    3600,
  );
  final byKey = {original.key: original};
  SessionSegment bed(int start, int duration, {bool repeat = false}) =>
      SessionSegment(
        title: 'Bed',
        bedKey: original.key,
        voices: [],
        bedOffsetFrames: minute(start),
        fixedFrames: minute(duration),
        loopBed: repeat,
      );
  SessionTimeline assembly(List<SessionSegment> blocks) =>
      SessionTimeline(title: 'Test', blocks: blocks, limitFrames: minute(1));

  test(
    'repeated and overlapping ranges merge, disjoint ones remain separate',
    () {
      final t = assembly([bed(10, 5), bed(10, 5), bed(13, 5), bed(35, 20)]);
      final originalPlan = planTimelineBedCoverage(t, byKey)[original.key]!;
      expect(originalPlan.originalFrames, minute(60));
      expect(originalPlan.intervals, [
        (start: minute(10), end: minute(18) + 3 * timelineRate ~/ 2),
        (start: minute(35), end: minute(55)),
      ]);
      expect(t.toJson()['schemaVersion'], 2);
      final restored = SessionTimeline.fromJson(t.toJson());
      expect(
        restored.blocks.map((b) => b.bedOffsetFrames),
        [10, 10, 13, 35].map(minute),
      );
      expect(restored.limitFrames, minute(1));
      expect(
        () => SessionTimeline.fromJson({...t.toJson(), 'schemaVersion': 1}),
        throwsFormatException,
      );
      expect(assembly([bed(0, 5)]).toJson()['schemaVersion'], 1);
    },
  );

  test('joins keep the sound needed on both sides for compact export', () {
    final other = LocalAudio(
      'c' * 64,
      'flac',
      'Focus 11 bed',
      MediaRole.signalBed,
      3600,
    );
    final t = SessionTimeline(
      title: 'Sweep join',
      blocks: [
        SessionSegment(
          title: 'Focus 10',
          bedKey: original.key,
          bedOffsetFrames: minute(10),
          voices: [],
          fixedFrames: minute(5),
          focusLevel: 10,
          sweepToNext: true,
        ),
        SessionSegment(
          title: 'Focus 11',
          bedKey: other.key,
          bedOffsetFrames: minute(20),
          voices: [],
          fixedFrames: minute(5),
          focusLevel: 11,
        ),
      ],
    );
    final plan = planTimelineBedCoverage(t, {...byKey, other.key: other});
    expect(plan[original.key]!.intervals, [
      (start: minute(10), end: minute(15) + 3 * timelineRate ~/ 2),
    ]);
    expect(plan[other.key]!.intervals, [(start: minute(20), end: minute(25))]);
  });

  test('reached loop wrap and full coverage are not candidates', () {
    expect(
      planTimelineBedCoverage(assembly([bed(57, 10, repeat: true)]), byKey),
      isEmpty,
    );
    expect(planTimelineBedCoverage(assembly([bed(0, 60)]), byKey), isEmpty);
    expect(
      planTimelineBedCoverage(
        assembly([bed(55, 5, repeat: true)]),
        byKey,
      )[original.key]!.intervals,
      [(start: minute(55), end: minute(60))],
    );
    expect(
      planTimelineBedCoverage(
        assembly([bed(55, 20)]),
        byKey,
      )[original.key]!.intervals,
      [(start: minute(55), end: minute(60))],
    );
  });

  test('missing, overrun or re-windowed derivative cannot be exported as a new range', () {
    final clip = LocalAudio(
      'b' * 64,
      'wav',
      'Excerpt',
      MediaRole.signalBed,
      300,
    );
    final lib = {clip.key: clip};
    SessionSegment edited(int length) => SessionSegment(
      title: 'Excerpt',
      bedKey: clip.key,
      voices: [],
      fixedFrames: minute(length),
      bedWindowStart: minute(10),
      bedOriginalFrames: minute(60),
      bedOriginalKey: original.key,
    );
    expect(planTimelineBedCoverage(assembly([edited(5)]), lib), isEmpty);
    expect(
      () => assembly([edited(6)]).resolveDurations(lib),
      throwsFormatException,
    );
    expect(
      () => assembly([edited(5)]).resolveDurations({}),
      throwsFormatException,
    );
  });
}
