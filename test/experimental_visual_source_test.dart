// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/experimental_visual_source.dart';

void main() {
  test('independent renderer feed is bounded, deterministic and stereo', () {
    final samples = independentVisualPcm(4);
    expect(samples, hasLength(1024));
    expect(samples, independentVisualPcm(4));
    expect(samples, isNot(independentVisualPcm(5)));
    for (var i = 0; i < samples.length; i += 2) {
      expect(samples[i], inInclusiveRange(-0.28, 0.28));
      expect(samples[i], samples[i + 1]);
    }
    expect(independentVisualPcm(double.nan), independentVisualPcm(0));
    expect(independentVisualPcm(-1), independentVisualPcm(0));
  });

  test('measured candidates vary only a bounded, slow render envelope', () {
    final lowGap = measuredVisualPcm(4, 1);
    final highGap = measuredVisualPcm(4, 20);
    expect(lowGap, hasLength(1024));
    expect(lowGap, isNot(highGap));
    for (var i = 0; i < highGap.length; i += 2) {
      expect(highGap[i], highGap[i + 1]);
      expect(highGap[i].abs(), lessThanOrEqualTo(.205));
    }
  });

  test('flow invalidates paint only when playback position changes', () {
    const flow = ExperimentalVisualFlow(0);
    expect(flow.shouldRepaint(const ExperimentalVisualFlow(0)), isFalse);
    expect(flow.shouldRepaint(const ExperimentalVisualFlow(1)), isTrue);
  });
  testWidgets('renders distinct offscreen frames with a fixed background', (
    tester,
  ) async {
    Future<List<int>> render(double seconds) async {
      const size = Size(180, 90);
      final recording = ui.PictureRecorder();
      final canvas = Canvas(recording);
      canvas.drawColor(const Color(0xff0e1320), BlendMode.src);
      ExperimentalVisualFlow(seconds).paint(canvas, size);
      final picture = recording.endRecording();
      final image = picture.toImageSync(180, 90);
      try {
        final data = (await image.toByteData())!;
        return data.buffer.asUint32List().toList();
      } finally {
        image.dispose();
        picture.dispose();
      }
    }

    await tester.runAsync(() async {
      final start = await render(0);
      final later = await render(4);
      final repeated = await render(0);
      expect(start, repeated);
      expect(start, isNot(later));
      expect(start.first, later.first);
      expect(
        start.where((pixel) => pixel == start.first).length,
        greaterThan(start.length * 0.7),
      );
      expect(
        later.where((pixel) => pixel == later.first).length,
        greaterThan(later.length * 0.7),
      );
    });
  });
}
