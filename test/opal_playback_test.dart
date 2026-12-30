// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/cosmic_art.dart';
import 'package:ocf_preview/guided_playback.dart';
import 'package:ocf_preview/preparation_art.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  testWidgets('typed preparation, gaps and back-seeking use the transport', (
    tester,
  ) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('opal-clock-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    const parts = [
      PreparationPart.comfort,
      PreparationPart.relaxation,
      PreparationPart.tuning,
      PreparationPart.focusTen,
    ];
    final plan = GuidedPlaybackPlan.fromTimeline(
      SessionTimeline(
        title: 'Practice',
        blocks: [
          for (final part in parts)
            PreparationStep(
              part: part,
              option: PreparationOption.full,
              mode: PreparationMode.silent,
              durationFrames: 20 * timelineRate,
            ).compileBlocks({}).single,
          SessionSegment(
            title: 'Gap',
            voices: const [],
            fixedFrames: 20 * timelineRate,
          ),
        ],
      ),
      List.filled(5, 20 * timelineRate),
      0,
    )!;
    GuidedTransport clock = (seconds: 2, active: true, playing: true);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: GuidedPlaybackPage(
            plan: plan,
            root: root,
            forceLightweight: true,
            readTransport: () => clock,
            onToggle: () => fail('changed audio'),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    Iterable<T> painters<T>() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((widget) => widget.painter)
        .whereType<T>();
    Future<void> sample(double second, {bool play = false}) async {
      clock = (seconds: second, active: true, playing: play);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await tester.pump();
    }

    expect(painters<PreparationArtPainter>().single.seconds, 2);
    await sample(2.15, play: true);
    await tester.pump(const Duration(milliseconds: 75));
    expect(
      painters<PreparationArtPainter>().single.seconds,
      inExclusiveRange(2, 2.15),
    );
    await sample(2.15);
    expect(painters<PreparationArtPainter>().single.seconds, 2.15);
    for (int i = 0; i < parts.length; i++) {
      await sample(20.0 * i + 8);
      final painter = painters<PreparationArtPainter>().single;
      expect(painter.slot, 'part.${parts[i].id}');
      expect(painter.seconds, 8);
      expect(painter.duration, 20);
      expect(painter.transparent, isTrue);
      expect(painters<CosmicArtPainter>(), isEmpty);
    }
    await sample(85);
    expect(painters<PreparationArtPainter>(), isEmpty);
    expect(painters<CosmicArtPainter>().single.scene, 'stars');
    expect(painters<CosmicArtPainter>().single.seconds, 85);
    await sample(1);
    expect(painters<PreparationArtPainter>().single.seconds, 1);
    expect(painters<CosmicArtPainter>(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
