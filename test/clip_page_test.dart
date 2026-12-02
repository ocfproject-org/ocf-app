// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/clip_page.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';

void main() {
  test('clip range accepts seconds, minutes and hours without ambiguity', () {
    expect(clipTime(' 1:30.5 '), 90.5);
    expect(clipTime('1:02:03'), 3723);
    expect(clipTime('0.25'), .25);
    for (final invalid in ['NaN', '-2', '1:60', '0:61:03', '1::03']) {
      expect(clipTime(invalid), isNull);
    }
  });

  final fixtures = Platform.environment['OCF_MEDIA_FIXTURES'];
  test(
    'extracting WAV, FLAC and MP3 preserves sources and saves only the range',
    () async {
      final dir = await Directory.systemTemp.createTemp('ocf-clip-test-');
      try {
        final library = ManagedLibrary(dir);
        for (final format in ['wav', 'flac', 'mp3']) {
          final file = File('$fixtures/test.$format');
          final before = await sha256.bind(file.openRead()).first;
          final extracted = File('${dir.path}/$format.wav');
          await NativeEngine.extractClipInBackground(
            file.path,
            extracted.path,
            .25,
            .65,
          );
          expect(
            NativeEngine.fileDuration(extracted.path, inspect: true),
            closeTo(.4, 1 / 48000),
          );
          expect(await sha256.bind(file.openRead()).first, before);
          final saved = await library.importFile(
            extracted,
            '$format excerpt.wav',
            MediaRole.signalBed,
          );
          expect(saved.role, MediaRole.signalBed);
          expect(saved.seconds, closeTo(.4, 1 / 48000));
          final rejected = File('${dir.path}/bad-$format.wav');
          expect(
            () => NativeEngine.extractClip(file.path, rejected.path, .9, 90),
            throwsFormatException,
          );
          expect(await rejected.exists(), isFalse);
        }
        expect(await library.list(), isNotEmpty);
      } finally {
        await dir.delete(recursive: true);
      }
    },
    skip: fixtures == null
        ? 'Run with native library and synthetic fixtures.'
        : false,
  );
}
