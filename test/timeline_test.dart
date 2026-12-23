// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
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
  test('v9 admits mix settings or silent blocks without changing legacy bytes', () {
    final hold = SessionSegment(
      title: 'Preparation',
      fixedFrames: 96000,
      voices: [],
    );
    final audible = SessionSegment(
      title: 'Bed',
      bedKey: bed.key,
      fixedFrames: 96000,
      voices: [],
    );
    final legacy = SessionTimeline(title: 'Practice', blocks: [audible]).toJson();
    // Exact released v1 representation, including the JSON field order.
    expect(jsonEncode(legacy),
      '{"schemaVersion":1,"title":"Practice","blocks":[{"title":"Bed",'
      '"bed":"${bed.key}","loopBed":false,"bedGain":0.65,"voices":[],'
      '"fixedFrames":96000,"tailFrames":0}],"limitFrames":0}');
    expect(jsonEncode(SessionTimeline.fromJson(legacy).toJson()), jsonEncode(legacy));

    final silent = SessionTimeline(title: 'Practice', blocks: [hold]).toJson();
    expect(silent['schemaVersion'], 9);
    expect(silent.containsKey('background'), false);
    expect(silent.containsKey('transitionCue'), false);
    expect(SessionTimeline.fromJson(silent).toJson(), silent);
    for (final oldVersion in [1, 2, 3, 4, 5, 6, 7, 8]) {
      expect(
        () => SessionTimeline.fromJson({...silent, 'schemaVersion': oldVersion}),
        throwsFormatException,
      );
    }
    final doc = SessionTimeline(
      title: 'Practice',
      blocks: [hold],
      background: TimelineBackground.brown,
      transitionCue: TimelineTransitionCue.gong,
      bedTransitionFrames: timelineRate,
    ).toJson();
    expect(doc['schemaVersion'], 9);
    final restored = SessionTimeline.fromJson(doc);
    expect(restored.toJson(), doc);
    expect(restored.sources, isEmpty);
    expect(() => SessionTimeline.fromJson({...legacy, 'transitionCue': 'chime'}), throwsFormatException);
    expect(() => SessionTimeline.fromJson({...doc, 'background': null}), throwsFormatException);
    expect(() => SessionTimeline.fromJson({...legacy, 'schemaVersion': 9}), throwsFormatException);
  });

  test(
    'a fixed silent block has no media and keeps its duration on round trip',
    () {
      final hold = SessionSegment(
        title: 'Preparation',
        fixedFrames: 12345,
        voices: [],
      );
      final session = SessionTimeline(title: 'Practice', blocks: [hold]);
      final restored = SessionTimeline.fromJson(session.toJson());
      expect(restored.sources, isEmpty);
      expect(restored.resolveDurations({}), [12345]);
      expect(
        () => SessionSegment(title: 'Cannot fit silence', voices: []),
        throwsFormatException,
      );
    },
  );

  test('working store versions standalone silent presets independently', () async {
    final root = await Directory.systemTemp.createTemp('ocf-silent-preset-');
    addTearDown(() => root.delete(recursive: true));
    final store = TimelineStore(root);
    final file = File('${root.path}/session-timeline.json');
    final hold = SessionSegment(title: 'Hold', fixedFrames: 96000, voices: []);
    final empty = SessionTimeline(title: 'Practice', blocks: []);
    await store.write(empty, []);
    final legacy = await file.readAsString();
    expect(legacy,
      '{"schemaVersion":1,"timeline":{"schemaVersion":1,"title":"Practice",'
      '"blocks":[],"limitFrames":0},"presets":[]}');

    await store.write(empty, [hold]);
    final raw = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    expect(raw['schemaVersion'], 8);
    expect(raw['timeline'], empty.toJson());
    final restored = await store.read();
    expect(restored.presets.single.toJson(), hold.toJson());
    expect(restored.presets.single.resolveFrames({}), 96000);
    await file.writeAsString(jsonEncode({...raw, 'schemaVersion': 1}));
    await expectLater(store.read(), throwsFormatException);
    await file.writeAsString(jsonEncode({...raw, 'presets': <Object?>[]}));
    await expectLater(store.read(), throwsFormatException);

    // A standalone v8 preset may coexist with the v7 bed-transition feature.
    final transitioned = SessionTimeline(
      title: 'Practice', blocks: [hold], bedTransitionFrames: timelineRate,
    );
    await store.write(transitioned, [hold]);
    expect((await store.read()).timeline.toJson(), transitioned.toJson());
    // Removing the preset restores the previous outer version. The nested
    // timeline retains v9 because it still contains the silent block.
    await store.write(transitioned, []);
    final withoutPreset =
        jsonDecode(await file.readAsString()) as Map<String, Object?>;
    expect(withoutPreset['schemaVersion'], 7);
    expect((await store.read()).timeline.toJson(), transitioned.toJson());
    await store.write(empty, []);
    expect(await file.readAsString(), legacy);
  });

  test('bulk levels replace only the selected gains on present lanes', () {
    final block = SessionSegment(
      title: 'Portable block',
      bedKey: '${'a' * 64}.wav',
      bedOriginalKey: bed2.key,
      bedWindowStart: f(2),
      bedOriginalFrames: f(60),
      bedOffsetFrames: f(3),
      loopBed: true,
      bedGain: .5,
      voices: [
        SegmentVoice(clip.key, f(2), .25),
        SegmentVoice(clip2.key, f(1), .9),
      ],
      tailFrames: f(4),
      focusLevel: 10,
      exitSignalFrames: f(2),
    );
    final source = block.toJson();
    expect(block.withLevels(bed: 0).toJson(), {...source, 'bedGain': 0.0});
    final voiceOnly = block.withLevels(voice: .7);
    expect(voiceOnly.toJson(), {
      ...source,
      'voices': [
        for (final v in block.voices) {...v.toJson(), 'gain': .7},
      ],
    });
    expect(block.withLevels(bed: .2, voice: .7).toJson(), {
      ...voiceOnly.toJson(),
      'bedGain': .2,
    });
    expect(block.toJson(), source);
    final voiceOnlyBlock = SessionSegment(
      title: 'No bed',
      voices: [SegmentVoice(clip.key, f(2), .3)],
    );
    expect(voiceOnlyBlock.withLevels(bed: 0).toJson(), voiceOnlyBlock.toJson());
  });

  test('Block exit signals follow play order and not an early stop', () {
    SessionSegment make(String title, int seconds, {int? signal, int? focus}) =>
        SessionSegment(
          title: title,
          bedKey: bed.key,
          voices: [],
          fixedFrames: f(seconds),
          focusLevel: focus,
          exitSignalFrames: signal == null ? null : f(signal),
        );
    final a = make('Initial bed', 60);
    final b = make('Return for a moment', 45, signal: 10);
    final c = make('Return to sleep', 90, focus: 20);
    final uninterrupted = SessionTimeline(
      title: 'Fractionation',
      blocks: [a, b, c],
      ending: TimelineEnding.leaveAsleep,
    );
    expect(
      uninterrupted.resolveWakingWindows(uninterrupted.resolveDurations(all)),
      [(start: f(95), end: f(105))],
    );
    final replayed = SessionTimeline.fromJson(uninterrupted.toJson());
    expect(replayed.toJson(), uninterrupted.toJson());
    final cut = SessionTimeline(
      title: 'Short run',
      blocks: [a, b, c],
      limitFrames: f(90),
    );
    expect(cut.resolveWakingWindows(cut.resolveDurations(all)), isEmpty);
    final repeated = SessionTimeline(
      title: 'Two returns',
      blocks: [b, a, b.rename('Return again'), c],
    );
    expect(repeated.resolveWakingWindows(repeated.resolveDurations(all)), [
      (start: f(35), end: f(45)),
      (start: f(140), end: f(150)),
    ]);
    final conflict = SessionTimeline(
      title: 'Stay asleep',
      blocks: [a, b],
      ending: TimelineEnding.leaveAsleep,
    );
    expect(() => conflict.resolveDurations(all), throwsFormatException);
    final overlap = SessionTimeline(
      title: 'Two final signals',
      blocks: [a, b],
      ending: TimelineEnding.wakingC1,
      wakingTailFrames: f(10),
    );
    expect(() => overlap.resolveDurations(all), throwsFormatException);
    final shifted = SessionTimeline(
      title: 'Different controls',
      blocks: [b, a],
      ending: TimelineEnding.wakingC1,
      wakingTailFrames: f(10),
    );
    expect(shifted.resolveWakingWindows(shifted.resolveDurations(all)), [
      (start: f(35), end: f(45)),
      (start: f(95), end: f(105)),
    ]);
    expect(
      () => SessionTimeline.fromJson({
        ...uninterrupted.toJson(),
        'schemaVersion': 4,
      }),
      throwsFormatException,
    );
  });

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
