// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/paths_model.dart';
import 'package:ocf_preview/paths_surface.dart';

void main() {
  testWidgets(
    'Lightweight landscape respects Focus, custom and spatial light',
    (tester) async {
      Future<CustomPainter> load(
        PathsRecipe view, {
        String slot = 'free',
        bool reduced = false,
        double seconds = 0,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: PathsSurface(
              map: PathsMap(reduced: reduced).assign(slot, view),
              slot: slot,
              running: !reduced,
              seconds: seconds,
              forceLightweight: true,
            ),
          ),
        );
        expect(find.byKey(const Key('paths-lightweight')), findsOneWidget);
        final widget = tester.widget<CustomPaint>(
          find.byKey(const Key('paths-landscape-art')),
        );
        return widget.painter!;
      }

      Future<Uint8List> capture(CustomPainter painter, String name) async {
        final data = await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder), const Size(480, 480));
          final scene = recorder.endRecording();
          final image = await scene.toImage(480, 480);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          scene.dispose();
          final data = bytes!.buffer.asUint8List();
          final out = Platform.environment['OCF_SCENE_CAPTURE_DIR'];
          if (out != null) {
            await File('$out/paths-$name.png').writeAsBytes(data);
          }
          return data;
        });
        return data!;
      }

      final samples = <Uint8List>[];
      for (final scene in PathsScene.values) {
        final recipe = PathsRecipe(
          scene: scene,
          light: scene.rainbow ? 'rainbow' : 'natural',
        );
        final initial = await load(recipe);
        final art = await capture(initial, scene.name);
        expect(samples.any((prior) => listEquals(art, prior)), isFalse);
        samples.add(art);
        final still = await load(
          recipe.withChanges(),
          seconds: 63,
          reduced: true,
        );
        expect(still.shouldRepaint(initial), isFalse);
        expect(
          await capture(still, '${scene.name}-static'),
          orderedEquals(art),
        );
      }

      const focus = PathsRecipe(scene: PathsScene.falls, light: 'follow');
      final f16 = await load(focus, slot: 'focus.16');
      final red = await load(focus.withChanges(light: 'red'));
      final custom = await load(
        focus.withChanges(light: 'custom', hex: '#ff363b'),
      );
      final f19 = await load(focus, slot: 'focus.19');
      final pixels = await capture(red, 'red');
      expect(await capture(f16, 'f16'), orderedEquals(pixels));
      expect(await capture(custom, 'custom'), orderedEquals(pixels));
      expect(listEquals(await capture(f19, 'f19'), pixels), isFalse);
      expect(listEquals(samples[PathsScene.falls.index], pixels), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
