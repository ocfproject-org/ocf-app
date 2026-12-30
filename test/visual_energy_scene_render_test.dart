// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('actual renderer captures all three posed models and solo field', (
    t,
  ) async {
    final out = Platform.environment['OCF_SCENE_CAPTURE_DIR'];
    final renderer = EnergySceneRenderer();
    addTearDown(renderer.dispose);
    final results = <List<int>>[];
    await t.runAsync(() async {
      final systemFont = File(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      );
      if (await systemFont.exists()) {
        final font = FontLoader('Roboto')
          ..addFont(
            Future.value(ByteData.sublistView(await systemFont.readAsBytes())),
          );
        await font.load();
      }
      for (final pose in HumanoidPose.values) {
        await renderer.prepare(pose);
        for (final fieldOnly in [
          false,
          if (pose == HumanoidPose.standing) true,
        ]) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          const size = Size(900, 900);
          final names = [
            'Root',
            'Sacral',
            'Solar plexus',
            'Heart',
            'Throat',
            'Third eye',
            'Crown',
          ];
          final watch = Stopwatch()..start();
          renderer.paint(
            canvas,
            size,
            settings: EnergySceneSettings(pose: pose, overlay: true),
            phase: .24,
            field: true,
            fieldColor: const Color(0xff8adfd5),
            clockwise: false,
            extent: 1.1,
            vortices: fieldOnly
                ? []
                : [
                    for (var i = 0; i < 7; i++)
                      EnergyVortex(
                        index: i,
                        color: chakraSpectrum[i],
                        label: names[i],
                        active: i == 3,
                      ),
                  ],
          );
          final pic = recorder.endRecording();
          final image = await pic.toImage(900, 900);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          expect(bytes, isNotNull);
          final data = bytes!.buffer.asUint8List();
          expect(data.length, greaterThan(15000));
          results.add(data);
          if (out != null)
            await File(
              '$out/${pose.name}-${fieldOnly ? 'rebal' : 'chakras-rebal'}.png',
            ).writeAsBytes(data);
          print(
            '${pose.name} solo=$fieldOnly PNG=${data.length} render+readback ${watch.elapsedMilliseconds}ms',
          );
          image.dispose();
          pic.dispose();
        }
      }
    });
    expect(results.length, 4);
    for (var i = 1; i < results.length; i++)
      expect(results[i], isNot(results[i - 1]));
  });
}
