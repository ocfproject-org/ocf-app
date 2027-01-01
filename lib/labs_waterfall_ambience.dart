// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'library_action_issue.dart';

/// Original procedural water texture. No recordings, network, or catalog
/// dependencies; selecting it creates an ordinary user-owned ambience entry.
const waterfallAmbienceFilename = 'waterfall-v1.wav';
const waterfallAmbienceRate = 48000;
const waterfallAmbienceSeconds = 16;

String waterfallAmbienceLabel(BuildContext context) =>
    switch (Localizations.localeOf(context).languageCode) {
      'es' => 'Cascada (sintetizada)',
      'pt' => 'Cachoeira (sintetizada)',
      'fr' => 'Cascade (synthétisée)',
      'zh' => '瀑布（合成）',
      _ => 'Waterfall (synthesized)',
    };

/// Deterministic xorshift32, not a platform-dependent random implementation.
class _WaterfallNoise {
  int _state = 0x6be132f5;
  double next() {
    var x = _state;
    x = (x ^ (x << 13)) & 0xffffffff;
    x = (x ^ (x >> 17)) & 0xffffffff;
    x = (x ^ (x << 5)) & 0xffffffff;
    _state = x;
    return x / 0x7fffffff - 1;
  }
}

/// Feed the filter the same period's tail before rendering the start. All
/// bands have at least 38 Hz cutoff, so 100 ms settles over 23 time constants.
Float32List _circularLowpass(Float32List input, double frequency) {
  final decay = math.exp(-2 * math.pi * frequency / waterfallAmbienceRate);
  final weight = 1 - decay;
  var state = 0.0;
  for (var i = input.length - 4800; i < input.length; i++) {
    state = decay * state + weight * input[i];
  }
  final output = Float32List(input.length);
  for (var i = 0; i < input.length; i++) {
    state = decay * state + weight * input[i];
    output[i] = state;
  }
  return output;
}

Float32List _bandNoise(_WaterfallNoise random, int frames) {
  final samples = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    samples[i] = random.next();
  }
  return samples;
}

/// Render a quiet, steady waterfall roar plus a diffuse stereo mist texture.
/// The sustained lower-mid rush differs from discrete rain taps and ocean
/// swells. The small periodic envelopes and circular filtering make the clip
/// loop without a hard cut or a gap. Output is bounded PCM16 stereo at 48 kHz.
Uint8List synthesizeWaterfallAmbienceV1() {
  const frames = waterfallAmbienceSeconds * waterfallAmbienceRate;
  final random = _WaterfallNoise();
  final shared = _bandNoise(random, frames);
  final sub = _circularLowpass(shared, 38);
  final body = _circularLowpass(shared, 260);
  final mid = _circularLowpass(shared, 1400);
  final spray = _circularLowpass(shared, 5600);
  final channels = <Float32List>[];
  for (var side = 0; side < 2; side++) {
    final detail = _bandNoise(random, frames);
    final detailLow = _circularLowpass(detail, 560);
    final detailHigh = _circularLowpass(detail, 6200);
    final result = Float32List(frames);
    for (var i = 0; i < frames; i++) {
      final phase = 2 * math.pi * i / frames;
      final turbulent =
          1 +
          .055 * math.sin(3 * phase + side * .65) +
          .035 * math.sin(5 * phase + side * 1.1);
      // Deep falling-water body, continuous broken-water texture and
      // independently panned fine spray. No tonal carrier or repeated pulse.
      result[i] =
          turbulent *
          (2.25 * (body[i] - sub[i]) +
              1.15 * (mid[i] - body[i]) +
              .42 * (spray[i] - mid[i]) +
              .75 * (detailHigh[i] - detailLow[i]) +
              .23 * detailLow[i]);
    }
    channels.add(result);
  }

  var peak = 0.0, squareSum = 0.0;
  for (final channel in channels) {
    var mean = 0.0;
    for (final sample in channel) {
      mean += sample;
    }
    mean /= frames;
    for (var i = 0; i < frames; i++) {
      channel[i] -= mean;
      peak = math.max(peak, channel[i].abs());
      squareSum += channel[i] * channel[i];
    }
  }
  final rms = math.sqrt(squareSum / (2 * frames));
  // Same conservative -27 dBFS RMS and -13 dBFS peak as the existing
  // original rain/ocean generator, leaving space for the independent bed.
  final gain = math.min(
    math.pow(10, -27 / 20) / rms,
    math.pow(10, -13 / 20) / peak,
  );
  final wav = ByteData(44 + frames * 4);
  void text(int offset, String value) {
    for (final (i, code) in value.codeUnits.indexed) {
      wav.setUint8(offset + i, code);
    }
  }

  text(0, 'RIFF');
  wav.setUint32(4, wav.lengthInBytes - 8, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  wav.setUint32(16, 16, Endian.little);
  wav.setUint16(20, 1, Endian.little);
  wav.setUint16(22, 2, Endian.little);
  wav.setUint32(24, waterfallAmbienceRate, Endian.little);
  wav.setUint32(28, waterfallAmbienceRate * 4, Endian.little);
  wav.setUint16(32, 4, Endian.little);
  wav.setUint16(34, 16, Endian.little);
  text(36, 'data');
  wav.setUint32(40, frames * 4, Endian.little);
  for (var i = 0; i < frames; i++) {
    for (var side = 0; side < 2; side++) {
      wav.setInt16(
        44 + i * 4 + side * 2,
        (channels[side][i] * gain * 32767).round(),
        Endian.little,
      );
    }
  }
  return wav.buffer.asUint8List();
}

/// A deliberate preset selection imports the generated bytes into the same
/// managed local Library as other ambience choices. The hash deduplicates
/// repeats and keeps the existing role if it was previously imported.
Future<LocalAudio> importWaterfallAmbience(ManagedLibrary library) async {
  final scratch = await Directory('${library.root.path}/intake')
      .create(recursive: true);
  final temporary = await scratch.createTemp('waterfall-');
  try {
    final bytes = await Isolate.run(synthesizeWaterfallAmbienceV1);
    final file = await File('${temporary.path}/$waterfallAmbienceFilename')
        .writeAsBytes(bytes, flush: true);
    final item = await library.importFile(
      file,
      waterfallAmbienceFilename,
      MediaRole.ambience,preserveTitle:true,
    );
    if (item.role != MediaRole.ambience || !library.isStandalone(item)) {
      throw const LibraryActionException(
        LibraryActionIssue.metadataMismatch,
        'The existing recording is not compatible with this source.',
      );
    }
    return item;
  } finally {
    await temporary.delete(recursive: true);
  }
}
