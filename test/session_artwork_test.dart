// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/session_artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'normalizes a local image and discards bytes beyond its pixel data',
    () async {
      final painting = ui.PictureRecorder();
      ui.Canvas(painting)
          .drawPaint(ui.Paint()..color = const ui.Color(0xff445566));
      final picture = painting.endRecording();
      final image = await picture.toImage(800, 400);
      final raw = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      image.dispose();
      picture.dispose();
      final marker = utf8.encode('private metadata that should not leave');
      final folder = await Directory.systemTemp.createTemp('ocf-cover-test-');
      try {
        final source = await File('${folder.path}/private title.png')
            .writeAsBytes([
              ...raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
              ...marker,
            ]);
        final normalized = await normalizeLocalArtwork(source);
        final header = ByteData.sublistView(normalized);
        expect(header.getUint32(0), 0x89504e47);
        expect(header.getUint32(16), 512);
        expect(header.getUint32(20), 256);
        expect(
          latin1.decode(normalized),
          isNot(contains(latin1.decode(marker))),
        );
        expect(await source.exists(), isTrue);
      } finally {
        await folder.delete(recursive: true);
      }
    },
  );

  test('invalid and oversized payloads are rejected', () async {
    await expectLater(
      normalizeArtworkBytes(Uint8List(100)),
      throwsFormatException,
    );
    await expectLater(
      normalizeArtworkBytes(Uint8List(maxArtworkInput + 1)),
      throwsFormatException,
    );
  });
}
