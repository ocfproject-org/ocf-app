// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_library.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

int f(num seconds) => timelineFramesForSeconds(seconds.toDouble());

/// Nonmusical test marker: alternating PCM samples, no user audio.
Future<File> marker(
  Directory root,
  String name,
  int left,
  int right, {
  int frames = timelineRate,
  bool ramp = false,
}) async {
  final bytes = ByteData(44 + frames * 4);
  void text(int offset, String value) {
    for (final (i, c) in value.codeUnits.indexed) {
      bytes.setUint8(offset + i, c);
    }
  }

  text(0, 'RIFF');
  bytes.setUint32(4, bytes.lengthInBytes - 8, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 2, Endian.little);
  bytes.setUint32(24, timelineRate, Endian.little);
  bytes.setUint32(28, timelineRate * 4, Endian.little);
  bytes.setUint16(32, 4, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, frames * 4, Endian.little);
  for (var i = 0; i < frames; i++) {
    final l = left + (ramp ? i ~/ 100 : 0);
    final r = right + (ramp ? i ~/ 100 : 0);
    bytes.setInt16(44 + i * 4, i.isEven ? l : -l, Endian.little);
    bytes.setInt16(46 + i * 4, i.isEven ? r : -r, Endian.little);
  }
  return File('${root.path}/$name.wav')
      .writeAsBytes(bytes.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Platform.environment['OCF_COUNT_NATIVE_FIXTURE'];
  final isolated =
      Platform.isLinux &&
      (fixture ?? '').startsWith('/tmp/ocf-count-native.') &&
      Platform.environment['XDG_DATA_HOME'] == '$fixture/data' &&
      Platform.environment['XDG_CONFIG_HOME'] == '$fixture/config';

  test('actual native FLAC places measured count marker and quiet counting before exact stereo sweep', () async {
    final root = await Directory('$fixture/data').createTemp('count-markers-');
    try {
      final library = ManagedLibrary(root);
      final bed = await library.importFile(
        await marker(root, 'bed', 250, 250, frames: f(1.3), ramp: true),
        'Bed.wav',
        MediaRole.signalBed,
      );
      final voice = await library.importFile(
        await marker(root, 'voice', 6000, 0),
        'Count marker.wav',
        MediaRole.narration,
      );
      final media = await library.list();
      final byKey = {for (final item in media) item.key: item};
      final ref = JourneyBedReference(
        audioKey: bed.key,
        origin: JourneyBedOrigin.local,
      );
      final draft = FocusJourneyDraft(
        title: 'Synthetic count cue',
        preparation: PreparationPlan([
          for (final part in PreparationPart.values)
            PreparationStep(
              part: part,
              option: PreparationOption.off,
              mode: PreparationMode.omitted,
            ),
        ]),
        transitionCue: TimelineTransitionCue.chime,
        holds: [
          FocusJourneyHold(
            level: 10,
            durationFrames: f(35),
            bed: ref,
            sweepToNext: true,
            countPrompt: JourneyCountPrompt(
              from: 10,
              to: 12,
              wording: 'Please count slowly from 10 to 12.',
              waitFrames: f(2),
              audioKey: voice.key,
            ),
          ),
          FocusJourneyHold(level: 12, durationFrames: f(5), bed: ref),
        ],
      );
      final compiled = draft.compile(
        catalog: FocusJourneyBedCatalog([]),
        library: byKey,
      );
      await verifyFocusJourneySources(library, compiled);
      final plan = await buildNativeTimelinePlan(
        compiled.timeline,
        library,
        media,
      );
      expect(plan.blocks, hasLength(2));
      expect(plan.blocks.first.voices.single.startFrame, f(5));
      expect(plan.sweeps.single.start, f(8));
      expect(plan.blocks.map((b) => b.frames), [f(38), f(5)]);
      expect(plan.intervals, isEmpty);
      expect(
        plan.joins,
        isEmpty,
      ); // Existing single global join, no cue-induced joins.
      expect(plan.mixFlags, (TimelineTransitionCue.chime.index + 1) << 4);

      Future<ByteData> render(bool swept) async {
        final output = File('${root.path}/render-$swept.flac');
        expect(
          await NativeFlacExport().render(
            blocks: plan.blocks,
            sweeps: swept ? plan.sweeps : [],
            waking: null,
            stop: plan.stop,
            fade: plan.fade,
            bedTransitionFrames: plan.bedTransitionFrames,
            mixFlags: plan.mixFlags,
            joins: plan.joins,
            intervals: plan.intervals,
            path: output.path,
            title: 'Synthetic marker',
            cover: base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
            ),
            onProgress: (_, __) {},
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
        return ByteData.sublistView(
          Uint8List.fromList(decoded.stdout as List<int>),
        );
      }

      final plain = await render(false), swept = await render(true);
      expect(plain.lengthInBytes, f(43) * 8);
      expect(swept.lengthInBytes, plain.lengthInBytes);
      int sample(ByteData data, int frame, int channel) =>
          data.getInt32(8 * frame + 4 * channel, Endian.little);
      double meanDelta(ByteData data, double start, double end) {
        var total = 0, count = 0;
        for (var i = f(start); i < f(end); i += 17) {
          total += (sample(data, i, 0) - sample(data, i, 1)).abs();
          count++;
        }
        return total / count;
      }

      for (final data in [plain, swept]) {
        expect(meanDelta(data, 4.5, 4.9), lessThan(4096));
        expect(meanDelta(data, 5.1, 5.9), greaterThan(1000000));
        expect(meanDelta(data, 6.1, 7.9), lessThan(4096));
        expect(meanDelta(data, 42.2, 42.8), lessThan(4096));
      }
      // The quiet internal counting wait retains nonzero, continuous bed.
      var bedEnergy = 0;
      for (var i = f(5.1); i < f(7.9); i += 17) {
        bedEnergy += sample(plain, i, 1).abs();
      }
      expect(bedEnergy, greaterThan(1000000));
      // Compare the right-channel bed to its original loop phase. A 1.3s
      // nonconstant marker makes a restart at 5s measurably different.
      for (final moment in [5.1, 6.4, 7.1]) {
        final frame = f(moment);
        final phase = frame % f(1.3);
        expect(
          (sample(plain, frame, 1) - sample(plain, phase, 1)).abs(),
          lessThan(4096),
          reason: 'continuous bed at $moment s',
        );
      }
      // Native export may allocate a different fixed peak budget when a
      // stereo sweep is included. Normalize by the stable right-channel
      // bed gain before checking absence of any added sweep outside its
      // exact window; allow PCM24 rounding, not stereo texture energy.
      final ratio = sample(swept, f(2.2), 1) / sample(plain, f(2.2), 1);
      var changed = 0, stereo = 0, maxOutside = 0.0;
      for (var i = 0; i < f(43); i += 17) {
        final l = sample(swept, i, 0) - ratio * sample(plain, i, 0);
        final r = sample(swept, i, 1) - ratio * sample(plain, i, 1);
        if (i < f(8) || i >= f(42)) {
          if (l.abs() > maxOutside) maxOutside = l.abs();
          if (r.abs() > maxOutside) maxOutside = r.abs();
        } else {
          if (l.abs() > 100000 || r.abs() > 100000) changed++;
          if ((l - r).abs() > 100000) stereo++;
        }
      }
      stdout.writeln(
        'Native fixed gain ratio=$ratio, peak outside-window residual=$maxOutside',
      );
      expect(maxOutside, lessThan(100000));
      expect(changed, greaterThan(1000));
      expect(stereo, greaterThan(1000));
      stdout.writeln(
        'Native count prompt: 43 seconds; voice marker 5–6s, quiet bed 6–8s, stereo sweep 8–42s; changed samples=$changed, stereo difference=$stereo.',
      );
    } finally {
      await root.delete(recursive: true);
    }
  }, skip: !isolated);
}
