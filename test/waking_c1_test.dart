// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final audio = LocalAudio(
    'a' * 64,
    'wav',
    'Synthetic bed',
    MediaRole.signalBed,
    140,
  );
  final library = {audio.key: audio};
  int s(int value) => value * timelineRate;
  const cap = 'ocf.timeline.ending.v1';
  SessionSegment block(int seconds, {int? focus, bool sweep = false}) =>
      SessionSegment(
        title: 'Block',
        bedKey: audio.key,
        bedGain: .25,
        loopBed: true,
        voices: [],
        fixedFrames: s(seconds),
        focusLevel: focus,
        sweepToNext: sweep,
      );
  final markers = (returned: s(93), closer: s(95), lastWord: s(100));
  SessionTimeline timeline({
    List<SessionSegment>? blocks,
    int limit = 0,
    TimelineEnding ending = TimelineEnding.wakingC1,
    WakingC1Markers? times,
  }) => SessionTimeline(
    title: 'Waking demo',
    blocks: blocks ?? [block(93, focus: 20), block(37)],
    limitFrames: s(limit),
    ending: ending,
    wakingMarkers: ending == TimelineEnding.wakingC1 ? times ?? markers : null,
  );

  test('starts at the closer, after sleep and return, and uses actual marked word end', () {
    final t = timeline();
    final d = t.resolveDurations(library);
    expect(t.resolveWakingC1(d), (start: s(95), end: s(130)));
    expect(d.reduce((a, b) => a + b), s(130));
    for (final ending in [
      TimelineEnding.unchanged,
      TimelineEnding.leaveAsleep,
    ]) {
      final off = timeline(ending: ending, limit: 120);
      expect(off.resolveWakingC1(off.resolveDurations(library)), isNull);
    }
  });

  test(
    'refuses short assembly, short hard cap, overlaps, and invalid markers',
    () {
      expect(timeline(limit: 130).resolveDurations(library), isNotEmpty);
      expect(
        () => timeline(limit: 120).resolveDurations(library),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'shortfall',
            contains('10.000'),
          ),
        ),
      );
      for (final t in [
        timeline(blocks: [block(129)]),
        timeline(blocks: [block(94, focus: 20), block(36)]),
        timeline(
          blocks: [block(100, focus: 10, sweep: true), block(30, focus: 11)],
        ),
      ]) {
        expect(() => t.resolveDurations(library), throwsFormatException);
      }
      expect(
        () =>
            timeline(times: (returned: s(96), closer: s(95), lastWord: s(100))),
        throwsFormatException,
      );
      expect(
        () => timeline(
          times: (returned: s(93), closer: s(100), lastWord: s(100)),
        ),
        throwsFormatException,
      );
    },
  );

  test('tail follows the final playable block and can be shorter than the chosen duration', () {
    SessionTimeline tail(
      List<SessionSegment> blocks, {
      int limit = 0,
      int seconds = 30,
    }) => SessionTimeline(
      title: 'Custom',
      blocks: blocks,
      limitFrames: s(limit),
      ending: TimelineEnding.wakingC1,
      wakingTailFrames: s(seconds),
    );
    for (final (t, start, end) in [
      (tail([block(30), block(10)]), 30, 40),
      (tail([block(30), block(20)], limit: 38, seconds: 4), 34, 38),
      (tail([block(20, focus: 20), block(60)], seconds: 60), 20, 80),
    ]) {
      expect(t.resolveWakingC1(t.resolveDurations(library)), (
        start: s(start),
        end: s(end),
      ));
    }
    for (final t in [
      tail([block(20), block(10, focus: 20)]),
      tail([block(20, focus: 20), block(10)], limit: 20),
      tail([block(40, focus: 10, sweep: true), block(8, focus: 11)]),
    ]) {
      expect(() => t.resolveDurations(library), throwsFormatException);
    }
  });

  test(
    'end-relative C1 round trips through separate local and portable versions',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-c1-tail-test-');
      addTearDown(() => root.delete(recursive: true));
      final session = SessionTimeline(
        title: 'Custom',
        blocks: [block(10)],
        ending: TimelineEnding.wakingC1,
        wakingTailFrames: s(2),
      );
      final store = TimelineStore(root);
      await store.write(session, []);
      expect((await store.read()).timeline.wakingTailFrames, s(2));
      expect(session.toJson()['schemaVersion'], 5);
      final recipe = PackRecipe(
        session.title,
        MixDraft()..noise = null,
        [audio],
        {},
        {},
        session,
      );
      final payload = recipe.encode();
      const cap = 'ocf.timeline.ending-tail.v1';
      final capabilities = payload['requiredCapabilities'] as List<String>;
      expect(capabilities, contains(cap));
      expect(PackRecipe.decode(payload).timeline!.toJson(), session.toJson());
      expect(
        () => PackRecipe.decode({
          ...payload,
          'requiredCapabilities': capabilities.where((v) => v != cap).toList(),
        }),
        throwsFormatException,
      );
      expect(
        () =>
            SessionTimeline.fromJson({...session.toJson(), 'schemaVersion': 4}),
        throwsFormatException,
      );
    },
  );

  test('local save and portable recipe retain both explicit endings, old recipes stay off', () async {
    final root = await Directory.systemTemp.createTemp('ocf-c1-store-');
    addTearDown(() => root.delete(recursive: true));
    final store = TimelineStore(root);
    for (final mode in TimelineEnding.values) {
      final t = timeline(ending: mode);
      await store.write(t, []);
      expect((await store.read()).timeline.toJson(), t.toJson());
      final recipe = PackRecipe(
        t.title,
        MixDraft()..noise = null,
        [audio],
        {},
        {},
        t,
      );
      final payload = recipe.encode();
      final capabilities = (payload['requiredCapabilities'] as List)
          .cast<String>();
      expect(capabilities.contains(cap), mode != TimelineEnding.unchanged);
      final restored = PackRecipe.decode(payload).timeline!;
      expect(restored.toJson(), t.toJson());
      final tampered = {
        ...payload,
        'requiredCapabilities': capabilities.where((x) => x != cap).toList(),
      };
      if (mode != TimelineEnding.unchanged) {
        expect(() => PackRecipe.decode(tampered), throwsFormatException);
        expect(
          () => SessionTimeline.fromJson({...t.toJson(), 'schemaVersion': 3}),
          throwsFormatException,
        );
      }
    }
  });
}
