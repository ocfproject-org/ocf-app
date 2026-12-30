// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/energy_bar_labs.dart';
import 'package:ocf_preview/light_box_labs.dart';

/// Pixel comparisons are relative to the local renderer. No golden file or
/// network access is needed. Dispose native data even when a check fails.
Future<String> _render(CustomPainter painter) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final initial = canvas.getSaveCount();
  painter.paint(canvas, const Size(320, 180));
  expect(canvas.getSaveCount(), initial);
  final picture = recorder.endRecording();
  try {
    final frame = await picture.toImage(320, 180);
    try {
      final bytes = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
      return sha256.convert(bytes!.buffer.asUint8List()).toString();
    } finally {
      frame.dispose();
    }
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lesson colors and resets follow every retimed cue', () {
    final lesson = EnergyBarLesson();
    for (final duration in [80.0, 600.0, 1800.0]) {
      lesson.retime(duration);
      for (var i = 0; i < lesson.cues.length; i++) {
        final cue = lesson.cues[i] as Map<String, dynamic>;
        final step = lesson.step(i);
        final art = LightweightBarPainter(lesson: lesson, seconds: step);
        expect(art.cue, cue['id']);
        expect(art.color, lesson.color(step));
        if (cue['color'] != null) {
          final reset = (cue['reset'] as num) * (duration / 80);
          final white = LightweightBarPainter(
            lesson: lesson,
            seconds: reset.toDouble(),
          );
          expect(white.color.toARGB32(), 0xffd0edff);
          expect(white.shouldRepaint(art), isTrue);
        }
      }
    }
  });

  testWidgets('lesson illustrations distinguish the visible teaching stages', (
    tester,
  ) async {
    final lesson = EnergyBarLesson();
    final frames = <String>{};
    await tester.runAsync(() async {
      for (final second in [0, 4, 8, 12, 16, 20, 24, 50, 60, 67, 70, 77]) {
        frames.add(
          await _render(
            LightweightBarPainter(lesson: lesson, seconds: second.toDouble()),
          ),
        );
      }
    });
    expect(frames.length, 12);
  });

  testWidgets(
    'flight is seekable, distinct at seven colors and still on reduce',
    (tester) async {
      final clock = LightBoxClock();
      final frames = <String>{};
      await tester.runAsync(() async {
        final still = LightweightFlightPainter(clock: clock, reduced: true);
        final moving = LightweightFlightPainter(clock: clock, reduced: false);
        final start = await _render(moving);
        final held = await _render(still);
        clock.play();
        clock.advance(1.75);
        expect(await _render(moving), isNot(start));
        expect(await _render(still), held);
        clock.pause();
        final frozen = await _render(moving);
        clock.advance(5);
        expect(await _render(moving), frozen);
        clock.seek(0);
        expect(await _render(moving), start);
        for (var i = 0; i < 7; i++) {
          clock.seek(clock.pacing.seconds * i / 7);
          frames.add(await _render(still));
        }
        clock.seek(clock.pacing.seconds.toDouble());
        expect(await _render(still), frames.last);
      });
      expect(frames.length, 7);
    },
  );
}
