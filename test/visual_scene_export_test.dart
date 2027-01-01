// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_scene_cues.dart';

const _names = [
  'Root',
  'Sacral',
  'Solar plexus',
  'Heart',
  'Throat',
  'Third eye',
  'Crown',
];

/// Same frame-at-session-time interface used by the live guided page. No
/// audio source is opened, and the scene track contains no audio references.
Future<Uint8List> _frame(
  EnergySceneRenderer renderer,
  VisualCueTrack track,
  int time,
  int dim, {
  bool simple = false,
  bool still = false,
}) async {
  final frame = track.frameAt(time);
  final settings = frame.settings(const EnergySceneSettings());
  await renderer.prepare(settings.pose);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(dim.toDouble(), dim.toDouble());
  final vortices = frame.vortices((c) => _names[c.index], reducedMotion: still);
  final phase = still ? 0.0 : time / 12000;
  if (simple) {
    renderer.paintSimple(
      canvas,
      size,
      settings: settings,
      phase: phase,
      field: settings.overlay,
      fieldColor: settings.fieldColor,
      clockwise: settings.clockwise,
      extent: settings.extent,
      vortices: vortices,
    );
  } else {
    renderer.paint(
      canvas,
      size,
      settings: settings,
      phase: phase,
      field: settings.overlay,
      fieldColor: settings.fieldColor,
      clockwise: settings.clockwise,
      extent: settings.extent,
      vortices: vortices,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(dim, dim);
  try {
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return Uint8List.fromList(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('actual deterministic cue frames and opt-in silent 24fps render', (
    t,
  ) async {
    final renderer = EnergySceneRenderer();
    addTearDown(renderer.dispose);
    final track = VisualCueTrack.decode(sampleVisualCueScript);
    await t.runAsync(() async {
      final font = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      if (await font.exists()) {
        final loader = FontLoader('Roboto')
          ..addFont(
            Future.value(ByteData.sublistView(await font.readAsBytes())),
          );
        await loader.load();
      }
      final a = await _frame(renderer, track, 4500, 360);
      final b = await _frame(renderer, track, 4700, 360);
      final same = await _frame(renderer, track, 4500, 360);
      final shifted = await _frame(renderer, track, 8500, 360);
      final fallback = await _frame(renderer, track, 4500, 360, simple: true);
      final noMotion = await _frame(renderer, track, 4500, 360, still: true);
      final noMotionNext = await _frame(
        renderer,
        track,
        4700,
        360,
        still: true,
      );
      expect(listEquals(a, same), isTrue);
      expect(listEquals(a, b), isFalse);
      expect(listEquals(a, shifted), isFalse);
      expect(listEquals(a, fallback), isFalse);
      expect(listEquals(a, noMotion), isFalse);
      expect(listEquals(noMotion, noMotionNext), isTrue);
      final out = Platform.environment['OCF_CUE_EXPORT_DIR'];
      if (out == null) return;
      final dir = Directory(out);
      expect(await dir.exists(), isTrue);
      expect(
        await dir.list().isEmpty,
        isTrue,
        reason: 'render to a new empty directory only',
      );
      const fps = 24;
      const dim = 720;
      final frames = track.durationMs * fps ~/ 1000;
      final clock = Stopwatch()..start();
      for (var i = 0; i < frames; i++) {
        final time = i * 1000 ~/ fps;
        final data = await _frame(renderer, track, time, dim);
        await File('$out/frame${i.toString().padLeft(4, '0')}.png')
            .writeAsBytes(data);
      }
      print(
        'Rendered $frames actual cue frames, ${dim}x$dim, $fps fps in ${clock.elapsedMilliseconds} ms',
      );
    });
  }, timeout: const Timeout(Duration(minutes: 5)));
}
