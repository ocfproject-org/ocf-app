// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/voice_adjustment.dart';

const rate = 48000;
const le = Endian.little;

Uint8List fixture(int frames, (int, int) Function(int) sample) {
  final bytes = Uint8List(44 + frames * 4);
  final d = ByteData.sublistView(bytes);
  void tag(int at, String s) => bytes.setAll(at, s.codeUnits);
  tag(0, 'RIFF');
  d.setUint32(4, frames * 4 + 36, le);
  tag(8, 'WAVEfmt ');
  d.setUint32(16, 16, le);
  d.setUint16(20, 1, le);
  d.setUint16(22, 2, le);
  d.setUint32(24, rate, le);
  d.setUint32(28, rate * 4, le);
  d.setUint16(32, 4, le);
  d.setUint16(34, 16, le);
  tag(36, 'data');
  d.setUint32(40, frames * 4, le);
  for (var i = 0; i < frames; i++) {
    final (l, r) = sample(i);
    d.setInt16(44 + 4 * i, l, le);
    d.setInt16(46 + 4 * i, r, le);
  }
  return bytes;
}

int sine(int index, int hz, int amplitude) =>
    (math.sin(2 * math.pi * index * hz / rate) * amplitude).round();

double component(Uint8List pcm, int channel, int hz) {
  final d = ByteData.sublistView(pcm);
  var sin = 0.0, cos = 0.0;
  for (var i = 4800; i < rate; i++) {
    final value = d.getInt16(44 + i * 4 + channel * 2, le);
    final angle = 2 * math.pi * i * hz / rate;
    sin += value * math.sin(angle);
    cos += value * math.cos(angle);
  }
  return 2 * math.sqrt(sin * sin + cos * cos) / (rate - 4800);
}

void main() {
  late Directory root;
  late File source, output;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-voice-adjustment');
    source = File('${root.path}/original.wav');
    output = File('${root.path}/adjusted.wav');
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'optional rumble reduction keeps stereo duration, original, and voice band',
    () async {
      final original = fixture(
        rate,
        (i) => (
          sine(i, 30, 2400) + sine(i, 500, 2000),
          sine(i, 30, 1600) + sine(i, 700, 1200),
        ),
      );
      await source.writeAsBytes(original);
      await prepareAdjustedVoice(source, output, (
        reduceRumble: true,
        level: false,
      ));
      final result = await output.readAsBytes();
      expect(await source.readAsBytes(), orderedEquals(original));
      expect(result.length, original.length);
      expect(component(result, 0, 30), lessThan(1050));
      expect(component(result, 1, 30), lessThan(720));
      expect(component(result, 0, 500), closeTo(2000, 130));
      expect(component(result, 1, 700), closeTo(1200, 95));
      expect(component(result, 1, 500), lessThan(6));
    },
  );

  test('leveling bounds gain, preserves silent sections and leaves faint noise alone', () async {
    final quiet = fixture(rate, (i) => (sine(i, 700, 55), 0));
    await source.writeAsBytes(quiet);
    await prepareAdjustedVoice(source, output, (
      reduceRumble: false,
      level: true,
    ));
    expect(await output.readAsBytes(), orderedEquals(quiet));
    final soft = fixture(rate, (i) => (i < 4800 ? 0 : sine(i, 500, 1000), 0));
    await source.writeAsBytes(soft);
    await prepareAdjustedVoice(source, output, (
      reduceRumble: false,
      level: true,
    ));
    final lifted = await output.readAsBytes();
    expect(lifted.sublist(44, 44 + 4800 * 4), everyElement(0));
    expect(component(lifted, 0, 500), closeTo(2000, 2));
    expect(component(lifted, 1, 500), lessThan(.01));

    await source.writeAsBytes(
      fixture(rate, (i) => (i == 0 ? 32767 : sine(i, 500, 800), 0)),
    );
    await prepareAdjustedVoice(source, output, (
      reduceRumble: false,
      level: true,
    ));
    expect(
      ByteData.sublistView(await output.readAsBytes()).getInt16(44, le),
      lessThanOrEqualTo(27570),
    );
  });

  test(
    'invalid input does not replace an already prepared output or leave a part',
    () async {
      await source.writeAsBytes([1, 2, 3]);
      await output.writeAsBytes([9, 8, 7]);
      await expectLater(
        prepareAdjustedVoice(source, output, (reduceRumble: true, level: true)),
        throwsFormatException,
      );
      expect(await output.readAsBytes(), [9, 8, 7]);
      expect(await File('${output.path}.part').exists(), isFalse);
    },
  );
}
