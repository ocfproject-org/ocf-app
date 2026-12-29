// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('optional headless cached-frame performance observation', (
    t,
  ) async {
    if (Platform.environment['OCF_SCENE_PERF'] != '1') return;
    final renderer = EnergySceneRenderer();
    addTearDown(renderer.dispose);
    final vortices = [
      for (var i = 0; i < 7; i++)
        EnergyVortex(
          index: i,
          color: chakraSpectrum[i],
          label: 'Center',
          active: i == 3,
        ),
    ];
    await t.runAsync(() async {
      await renderer.prepare(const EnergySceneSettings().pose);
      for (final quality in SceneQuality.values) {
        final record = <int>[], readback = <int>[];
        for (var i = 0; i < 31; i++) {
          final watch = Stopwatch()..start();
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final settings = EnergySceneSettings(quality: quality);
          if (quality == SceneQuality.simple) {
            renderer.paintSimple(
              canvas,
              const Size(360, 420),
              settings: settings,
              phase: i / 31,
              field: true,
              fieldColor: const Color(0xff8adfd5),
              clockwise: false,
              extent: 1,
              vortices: vortices,
            );
          } else {
            renderer.paint(
              canvas,
              const Size(360, 420),
              settings: settings,
              phase: i / 31,
              field: true,
              fieldColor: const Color(0xff8adfd5),
              clockwise: false,
              extent: 1,
              vortices: vortices,
            );
          }
          final picture = recorder.endRecording();
          final recordUs = watch.elapsedMicroseconds;
          final image = await picture.toImage(360, 420);
          image.dispose();
          picture.dispose();
          final end = watch.elapsedMicroseconds;
          if (i > 0) {
            record.add(recordUs);
            readback.add(end);
          }
        }
        record.sort();
        readback.sort();
        print(
          '${quality.name} cached 30 frames 360x420 record median/p95 '
          '${record[14]}/${record[28]}us, record+raster median/p95 ${readback[14]}/${readback[28]}us',
        );
        expect(record.length, 30);
        expect(readback.length, 30);
      }
    });
  });
}
