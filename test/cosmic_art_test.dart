// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/cosmic_art.dart';

Future<String> _frame(String scene, double t, Size size, {String? name}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final before = canvas.getSaveCount();
  CosmicArtPainter(scene, t).paint(canvas, size);
  expect(canvas.getSaveCount(), before);
  final picture = rec.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  try {
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final pixels = data.buffer.asUint8List();
    final out = Platform.environment['OCF_COSMIC_CAPTURE_DIR'];
    if (out != null && name != null) {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$out/$name.png').writeAsBytes(png.buffer.asUint8List());
    }
    // No unpainted corners when the plate pans or rotates on a narrow screen.
    for (final i in [
      3,
      image.width * 4 - 1,
      pixels.length - image.width * 4 + 3,
      pixels.length - 1,
    ]) {
      expect(pixels[i], 255);
    }
    return sha256.convert(pixels).toString();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  testWidgets(
    'all ambient skies decode, travel, seek and hold in both orientations',
    (tester) async {
      await tester.runAsync(() async {
        const size = Size(264, 460);
        final views = <String>{};
        for (final key in ['stars', 'nebula', 'lightTunnel']) {
          expect(await CosmicArtPainter.prepare(key), isTrue);
          final first = await _frame(key, 0, size);
          expect(first, isNot(await _frame(key, 33.25, size)));
          expect(first, await _frame(key, 0, size));
          expect(first, await _frame(key, double.nan, size));
          expect(first, await _frame(key, -300, size));
          expect(first, await _frame(key, double.infinity, size));
          expect(
            CosmicArtPainter(
              key,
              33.25,
            ).shouldRepaint(CosmicArtPainter(key, 33.25)),
            isFalse,
          );
          expect(
            CosmicArtPainter(
              key,
              33.25,
            ).shouldRepaint(CosmicArtPainter(key, 33.35)),
            isTrue,
          );
          views.add(first);
          await _frame(key, 46.2, const Size(460, 192));
          if (Platform.environment['OCF_COSMIC_CAPTURE_DIR'] != null) {
            await _frame(key, 0, const Size(720, 1060), name: key);
            await _frame(key, 33.25, const Size(960, 540), name: '$key-wide');
          }
        }
        expect(views.length, 3);
        expect(await _frame('automatic', 0, size), views.first);
        expect(await _frame('unknown', 0, size), views.first);
      });
    },
  );
}
