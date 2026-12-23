// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

enum ExperimentalVisualSource { audio, independent, reference, measured, flow }

const experimentalVisualSourcesEnabled = bool.fromEnvironment(
  'OCF_EXPERIMENTAL_VISUAL_SOURCES',
);

double _position(double seconds) =>
    seconds.isFinite && seconds >= 0 ? seconds : 0;

/// Stereo control samples for ProjectM analysis only, never an audio engine
/// input. The slow independent envelope is not derived from a Focus level.
Float32List independentVisualPcm(double seconds) {
  final time = _position(seconds);
  final samples = Float32List(1024);
  final envelope = 0.18 + 0.10 * math.sin(2 * math.pi * time / 9);
  for (var frame = 0; frame < samples.length ~/ 2; frame++) {
    final phase = 2 * math.pi * 160 * (time + frame / 48000);
    final sample = envelope * math.sin(phase);
    samples[frame * 2] = sample;
    samples[frame * 2 + 1] = sample;
  }
  return samples;
}

class ExperimentalVisualFlow extends CustomPainter {
  const ExperimentalVisualFlow(this.seconds);

  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = 2 * math.pi * _position(seconds) / 32;
    final paint = Paint()
      ..color = const Color(0xff396279)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..isAntiAlias = true;
    for (var strand = 0; strand < 7; strand++) {
      final path = Path();
      for (var point = 0; point <= 48; point++) {
        final fraction = point / 48;
        final x = fraction * size.width;
        final y =
            size.height *
            (0.5 +
                0.071 * (strand - 3) +
                0.12 * math.sin(fraction * 2 * math.pi + phase + strand * 0.4));
        if (point == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(ExperimentalVisualFlow oldDelegate) =>
      seconds != oldDelegate.seconds;
}

/// Deliberately independent, slow and bounded visual control. The measured
/// gap changes only the envelope's gentle multi-second period, not the
/// synthetic carrier, brightness, or audible samples.
Float32List measuredVisualPcm(double elapsed, double gapHz) {
  final period = 20.0 - gapHz.clamp(0.65, 20.0) * 0.4;
  final envelope =
      0.17 + 0.035 * math.sin(2 * math.pi * _position(elapsed) / period);
  final samples = Float32List(1024);
  for (var frame = 0; frame < samples.length ~/ 2; frame++) {
    final sample = envelope * math.sin(2 * math.pi * 160 * frame / 48000);
    samples[frame * 2] = sample;
    samples[frame * 2 + 1] = sample;
  }
  return samples;
}
