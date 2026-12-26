// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

const _capability = 'ocf.timeline.end-fade.v1';

void main() {
  final bed = LocalAudio('a' * 64, 'wav', 'Synthetic bed', MediaRole.signalBed, 12);
  final voice = LocalAudio('b' * 64, 'wav', 'Synthetic voice', MediaRole.narration, 5);
  final block = SessionSegment(title: 'Block', bedKey: bed.key,
      voices: [SegmentVoice(voice.key, 0, .5)], fixedFrames: 12 * timelineRate);
  final library = {bed.key: bed, voice.key: voice};
  SessionTimeline make({int? fade, int stop = 0, TimelineEnding ending = TimelineEnding.unchanged, int? waking, TimelineBackground? background}) =>
      SessionTimeline(title: 'Sequence', blocks: [block],
        endFadeFrames: fade, limitFrames: stop, ending: ending,
        wakingTailFrames: waking, background: background, personalFunctionId: 'OCF-EXP-007');

  test('legacy JSON does not acquire fade; v11 is strict and portable', () {
    final old = make();
    final next = make(fade: 2 * timelineRate, background: TimelineBackground.rain);
    expect(old.endFadeFrames, isNull);
    expect(SessionTimeline.fromJson(old.toJson()).toJson(), old.toJson());
    expect(next.toJson()['schemaVersion'], 11);
    expect(SessionTimeline.fromJson(next.toJson()).toJson(), next.toJson());
    for (final invalid in [
      {...old.toJson(), 'endFadeFrames': timelineRate},
      {...old.toJson(), 'schemaVersion': 11},
      {...next.toJson(), 'endFadeFrames': null},
      {...next.toJson(), 'endFadeFrames': .5},
      {...next.toJson(), 'endFadeFrames': timelineRate - 1},
      {...next.toJson(), 'endFadeFrames': timelineEndFadeMaxFrames + 1},
    ]) {
      expect(() => SessionTimeline.fromJson(invalid), throwsFormatException);
    }
    final recipe = PackRecipe(next.title, MixDraft()..noise = null,
      [bed, voice], {bed.key, voice.key}, {}, next).encode();
    expect(recipe['requiredCapabilities'], contains(_capability));
    expect(PackRecipe.decode(recipe).timeline!.toJson(), next.toJson());
    expect(() => PackRecipe.decode({...recipe,
      'requiredCapabilities': (recipe['requiredCapabilities'] as List)
        .where((c) => c != _capability).toList()}), throwsFormatException);
  });

  test('natural-end plan retains completion, cap and waking overlap checks', () async {
    final root = await Directory.systemTemp.createTemp('ocf-final-fade-');
    addTearDown(() => root.delete(recursive: true));
    final actual = make(fade: 2 * timelineRate);
    final store = TimelineStore(root);
    await store.write(actual, [block]);
    final durable = (await store.read()).timeline;
    final plan = await buildNativeTimelinePlan(durable, ManagedLibrary(root), library.values);
    expect(plan.stop, 0);
    expect(plan.fade, 0);
    expect(plan.endFadeFrames, 2 * timelineRate);
    expect(personalFunctionCompletionCandidate(durable, stopFrames: plan.stop), 'OCF-EXP-007');
    final early = make(fade: 2 * timelineRate, stop: 8 * timelineRate);
    final capped = await buildNativeTimelinePlan(early, ManagedLibrary(root), library.values);
    expect(capped.stop, 8 * timelineRate);
    expect(capped.fade, timelineRate);
    expect(personalFunctionCompletionCandidate(early, stopFrames: capped.stop), isNull);
    expect(() => make(fade: 13 * timelineRate).resolveDurations(library), throwsFormatException);
    expect(() => make(fade: timelineRate, ending: TimelineEnding.wakingC1,
        waking: 2 * timelineRate).resolveDurations(library), throwsFormatException);
    expect(make(fade: timelineRate, ending: TimelineEnding.leaveAsleep).resolveDurations(library), [12 * timelineRate]);
  });

  test('real FFI accepts natural fade, retains learning receipt, exports finite FLAC', () async {
    final root = await Directory.systemTemp.createTemp('ocf-end-fade-native-');
    addTearDown(() => root.delete(recursive: true));
    final frames = 3 * timelineRate + 19;
    final wave = ByteData(44 + frames * 4);
    void label(int off, String x) {
      final codes = x.codeUnits;
      for (var i = 0; i < codes.length; i++) {
        wave.setUint8(off + i, codes[i]);
      }
    }
    label(0, 'RIFF');
    wave.setUint32(4, 36 + frames * 4, Endian.little);
    label(8, 'WAVE');
    label(12, 'fmt ');
    wave.setUint32(16, 16, Endian.little);
    wave.setUint16(20, 1, Endian.little);
    wave.setUint16(22, 2, Endian.little);
    wave.setUint32(24, timelineRate, Endian.little);
    wave.setUint32(28, timelineRate * 4, Endian.little);
    wave.setUint16(32, 4, Endian.little);
    wave.setUint16(34, 16, Endian.little);
    label(36, 'data');
    wave.setUint32(40, frames * 4, Endian.little);
    for (var i = 0; i < frames; i++) {
      wave.setInt16(44 + i * 4, 8000, Endian.little);
      wave.setInt16(46 + i * 4, -4000, Endian.little);
    }
    final file = await File('${root.path}/voice.wav').writeAsBytes(wave.buffer.asUint8List());
    final blocks = <NativeTimelineBlock>[
      (bed: null, frames: frames, bedGain: 0.0, bedOffset: 0,
        bedWindowStart: 0, bedOriginalFrames: 0, bedRepeat: false,
        voices: [(path: file.path, startFrame: 0, gain: .8)]),
    ];
    final engine = NativeEngine(independent: true);
    addTearDown(engine.dispose);
    engine.playTimeline(blocks, 0, 0, endFadeFrames: timelineRate);
    for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.timelineElapsed, greaterThan(0));
    engine.pause();
    final position = engine.timelineElapsed;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(engine.timelineElapsed, position);
    engine.resume();
    for (var i = 0; i < 700 && engine.state == PlaybackState.playing; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.takeWholeTimelineReceipt(), isTrue);
    expect(engine.takeWholeTimelineReceipt(), isFalse);
    final cover = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=');
    Future<Uint8List> render(String name, int? fade) async {
      final output = File('${root.path}/$name.flac');
      final marks = <(int,int)>[];
      expect(await NativeFlacExport().render(
        blocks: blocks, sweeps: [], waking: null, stop: 0, fade: 0,
        endFadeFrames: fade, path: output.path, title: 'Synthetic',
        cover: cover, onProgress: (done,total) => marks.add((done,total)),
      ), isTrue);
      expect(marks.last, (frames,frames));
      return output.readAsBytes();
    }
    final old = await render('old', null);
    final faded = await render('faded', timelineRate);
    expect(ascii.decode(faded.take(4).toList()), 'fLaC');
    expect(faded, isNot(old));
  }, skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1' ? 'Paced-null engine required.' : false);
}
