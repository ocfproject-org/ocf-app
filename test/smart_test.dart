// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/smart.dart';

void main() {
  const id = 'OCF-BOD-003';
  final original = ['original-$id', 0, 16, 192, 1];
  final clip = ['return-short', 0, 16, 192, 1];
  final index = <String, dynamic>{
    'revision': 'abc',
    'rate': 44100,
    'master': [original, original, original],
    'checks': [
      {
        'control': 'return',
        'options': {
          'short': {
            'from': 1,
            'to': 3,
            'frames': -192,
            'packets': [clip],
          },
          'off': {
            'from': 1,
            'to': 3,
            'frames': -384,
            'packets': <List<dynamic>>[],
          },
          'bad': {
            'from': 1,
            'to': 3,
            'frames': 0,
            'packets': [clip],
          },
        },
      },
    ],
  };
  test(
    'Smart Play uses the original plus only selected replacement packets',
    () {
      expect(planSmartPackets(index, 'abc', id, {'return': 'short'}), [
        original,
        clip,
      ]);
      expect(planSmartPackets(index, 'abc', id, {'return': 'off'}), [original]);
      expect(
        () => planSmartPackets(index, 'abc', id, {'return': 'bad'}),
        throwsFormatException,
      );
      expect(
        () => planSmartPackets(index, 'abc', id, {'return': 'unknown'}),
        throwsFormatException,
      );
      expect(
        () => planSmartPackets(index, 'old', id, {'return': 'short'}),
        throwsFormatException,
      );
      expect(
        () => planSmartPackets(index, 'abc', id, {}),
        throwsFormatException,
      );
    },
  );
  test('Frame integrity is checked before an output splice', () async {
    final invalid = Uint8List.fromList([255, 248, 16, 24, 0, 0, 0, 0, 0, 1]);
    expect(() => rebaseSmartFrame(invalid, 0, 192, 1), throwsFormatException);
    final directory = await Directory.systemTemp.createTemp('ocf-smart-test-');
    try {
      await expectLater(
        writeSmartFlac(File('${directory.path}/out.flac'), [
          [-1, base64Encode(invalid), invalid.length, 192, 1],
        ], {}),
        throwsFormatException,
      );
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
