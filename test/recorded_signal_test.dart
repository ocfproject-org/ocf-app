// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/recorded_signal.dart';

Uint8List wave({int? oneBit}) {
  final data = ByteData(44 + 65540);
  void tag(int i, String name) {
    for (final c in name.codeUnits) {
      data.setUint8(i++, c);
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, data.lengthInBytes - 8, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 2, Endian.little);
  data.setUint32(24, 48000, Endian.little);
  data.setUint32(28, 192000, Endian.little);
  data.setUint16(32, 4, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, 65540, Endian.little);
  if (oneBit != null) data.setUint8(44 + oneBit, 1);
  return data.buffer.asUint8List();
}

void main() {
  test(
    'recognizes OS digital silence but does not discard quiet signals',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-mic-');
      addTearDown(() => root.delete(recursive: true));
      final wav = File('${root.path}/draft.wav');
      await wav.writeAsBytes(wave());
      expect(await recordingHasSignal(wav), isFalse);
      await wav.writeAsBytes(wave(oneBit: 65538));
      expect(await recordingHasSignal(wav), isTrue);
      await wav.writeAsBytes(wave().sublist(0, 100));
      await expectLater(recordingHasSignal(wav), throwsFormatException);
    },
  );
}
