// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

typedef VoiceAdjustment = ({bool reduceRumble, bool level});

const _sampleRate = 48000;
const _windowFrames = 960;
const _peakCeiling = 27570; // About -1.5 dBFS on either channel.
const _activeRms = 520.0; // About -36 dBFS; do not boost only room tone.
const _targetRms = 2603.0; // About -22 dBFS in active windows.

/// Offline, streaming DSP for an OCF recorder WAV, never a user-supplied path.
/// The original is read-only. Processed samples retain both channels, the
/// same frame count, and one gain for the whole clip; no noise gate/cuts.
Future<void> prepareAdjustedVoice(
  File original,
  File destination,
  VoiceAdjustment adjustment,
) async {
  if (original.absolute.path == destination.absolute.path ||
      (!adjustment.reduceRumble && !adjustment.level)) {
    throw ArgumentError('Choose an adjustment and a separate draft.');
  }
  final input = await original.open();
  File? staged;
  try {
    final source = await _pcmRange(input);
    double gain = 1;
    if (adjustment.level) {
      var peak = 0.0;
      var active = 0;
      var power = 0.0;
      await _walk(input, source, adjustment.reduceRumble, (left, right, end) {
        var leftPower = 0.0, rightPower = 0.0;
        for (var i = 0; i < end; i++) {
          final l = left[i], r = right[i];
          peak = math.max(peak, math.max(l.abs(), r.abs()));
          leftPower += l * l;
          rightPower += r * r;
        }
        final window = math.max(leftPower, rightPower);
        if (window >= _activeRms * _activeRms * end) {
          active += end;
          power += window;
        }
      });
      if (active >= _sampleRate ~/ 5) {
        gain = (_targetRms / math.sqrt(power / active)).clamp(.25, 2);
      }
      if (peak > 0) gain = math.min(gain, _peakCeiling / peak);
    }
    staged = File('${destination.path}.part');
    // This .part belongs only to the enclosing fresh recorder folder.
    final sink = await staged.open(mode: FileMode.write);
    try {
      await sink.writeFrom(_header(source.bytes));
      final out = ByteData(_windowFrames * 4);
      await _walk(input, source, adjustment.reduceRumble, (
        left,
        right,
        count,
      ) async {
        for (var i = 0; i < count; i++) {
          out.setInt16(
            i * 4,
            (left[i] * gain).round().clamp(-32768, 32767),
            Endian.little,
          );
          out.setInt16(
            i * 4 + 2,
            (right[i] * gain).round().clamp(-32768, 32767),
            Endian.little,
          );
        }
        await sink.writeFrom(out.buffer.asUint8List(), 0, count * 4);
      });
      await sink.flush();
    } finally {
      await sink.close();
    }
    await staged.rename(destination.path);
  } finally {
    await input.close();
    if (staged != null && await staged.exists()) await staged.delete();
  }
}

typedef _Range = ({int offset, int bytes});

Future<_Range> _pcmRange(RandomAccessFile input) async {
  const error = FormatException('Could not read this local microphone WAV.');
  final bytes = await input.length();
  final riff = await input.read(12);
  String tag(List<int> value, int offset) =>
      String.fromCharCodes(value, offset, offset + 4);
  if (riff.length != 12 || tag(riff, 0) != 'RIFF' || tag(riff, 8) != 'WAVE') {
    throw error;
  }
  var pcm = false;
  var offset = 12;
  while (offset + 8 <= bytes) {
    await input.setPosition(offset);
    final head = await input.read(8);
    if (head.length != 8) throw error;
    final size = ByteData.sublistView(head).getUint32(4, Endian.little);
    offset += 8;
    if (offset + size > bytes) throw error;
    switch (tag(head, 0)) {
      case 'fmt ':
        if (size < 16) throw error;
        final raw = await input.read(16);
        if (raw.length != 16) throw error;
        final fmt = ByteData.sublistView(raw);
        pcm =
            fmt.getUint16(0, Endian.little) == 1 &&
            fmt.getUint16(2, Endian.little) == 2 &&
            fmt.getUint32(4, Endian.little) == _sampleRate &&
            fmt.getUint16(12, Endian.little) == 4 &&
            fmt.getUint16(14, Endian.little) == 16;
        if (!pcm) throw error;
      case 'data':
        if (!pcm || size <= 0 || size % 4 != 0 || size > 1382400000)
          throw error;
        return (offset: offset, bytes: size);
    }
    offset += size + (size.isOdd ? 1 : 0);
  }
  throw error;
}

Future<void> _walk(
  RandomAccessFile file,
  _Range data,
  bool removeRumble,
  FutureOrVoidBlock consume,
) async {
  await file.setPosition(data.offset);
  var leftIn = 0.0, rightIn = 0.0, leftOut = 0.0, rightOut = 0.0;
  // A gentle one-pole high pass. Explicitly not general noise removal.
  final factor = 1 / (1 + 2 * math.pi * 80 / _sampleRate);
  final left = Float64List(_windowFrames), right = Float64List(_windowFrames);
  for (var remaining = data.bytes; remaining > 0;) {
    final size = math.min(_windowFrames * 4, remaining);
    final raw = await file.read(size);
    if (raw.length != size)
      throw const FormatException('The microphone WAV ended early.');
    final pcm = ByteData.sublistView(raw);
    for (var i = 0; i < size ~/ 4; i++) {
      final l = pcm.getInt16(i * 4, Endian.little).toDouble();
      final r = pcm.getInt16(i * 4 + 2, Endian.little).toDouble();
      leftOut = removeRumble ? factor * (leftOut + l - leftIn) : l;
      rightOut = removeRumble ? factor * (rightOut + r - rightIn) : r;
      leftIn = l;
      rightIn = r;
      left[i] = leftOut;
      right[i] = rightOut;
    }
    await consume(left, right, size ~/ 4);
    remaining -= size;
  }
}

typedef FutureOrVoidBlock = FutureOr<void> Function(
  Float64List left,
  Float64List right,
  int count,
);

Uint8List _header(int bytes) {
  final output = Uint8List(44);
  final view = ByteData.sublistView(output);
  void id(int start, String value) => output.setAll(start, value.codeUnits);
  id(0, 'RIFF');
  view.setUint32(4, bytes + 36, Endian.little);
  id(8, 'WAVEfmt ');
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little);
  view.setUint16(22, 2, Endian.little);
  view.setUint32(24, _sampleRate, Endian.little);
  view.setUint32(28, _sampleRate * 4, Endian.little);
  view.setUint16(32, 4, Endian.little);
  view.setUint16(34, 16, Endian.little);
  id(36, 'data');
  view.setUint32(40, bytes, Endian.little);
  return output;
}
