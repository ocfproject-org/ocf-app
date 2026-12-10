// SPDX-License-Identifier: Apache-2.0
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/clip_graph.dart';

void main() {
  test('viewport pinch preserves focal time and respects track limits', () {
    final moved = clipViewportForGesture(
      duration: 60,
      original: (low: 10, high: 50),
      initialFraction: .25,
      focalFraction: .4,
      scale: 2,
    );
    expect(moved, (low: 12.0, high: 32.0));
    expect(
      clipViewportForGesture(
        duration: 60,
        original: moved,
        initialFraction: .2,
        focalFraction: 1,
        scale: .1,
      ),
      (low: 0.0, high: 60.0),
    );
  });

  for (final bands in [0, 64]) {
    testWidgets(
      'pinch and pan keep selection and playhead unchanged ($bands)',
      (tester) async {
        var view = (low: 0.0, high: 20.0);
        var taps = 0, handleMoves = 0, ended = 0;
        const key = Key('gesture-graph');
        final values = Float32List(176 * (bands == 0 ? 2 : bands));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  child: StatefulBuilder(
                    builder: (context, set) => ClipGraph(
                      key: key,
                      low: view.low,
                      high: view.high,
                      start: 4,
                      end: 16,
                      playhead: 10,
                      columns: 176,
                      bands: bands,
                      values: values,
                      valueLow: 0,
                      valueHigh: 20,
                      duration: 20,
                      onPlay: (_) => taps++,
                      onStart: (_) => handleMoves++,
                      onEnd: (_) => handleMoves++,
                      onViewportEnd: () => ended++,
                      onViewportChanged: (next) => set(() => view = next),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final graph = tester.getRect(find.byKey(key));
        final left = await tester.startGesture(
          graph.center - const Offset(45, 0),
        );
        final right = await tester.startGesture(
          graph.center + const Offset(45, 0),
        );
        for (var i = 0; i < 4; i++) {
          await left.moveBy(const Offset(-15, 0));
          await right.moveBy(const Offset(15, 0));
          await tester.pump();
        }
        await left.up();
        await right.up();
        await tester.pumpAndSettle();
        final zoomed = view;
        expect(zoomed.high - zoomed.low, lessThan(17));
        final pan = await tester.startGesture(graph.center);
        for (var i = 0; i < 4; i++) {
          await pan.moveBy(const Offset(-20, 0));
          await tester.pump();
        }
        await pan.up();
        await tester.pumpAndSettle();
        expect(view.low, greaterThan(zoomed.low));
        expect(view.high - view.low, closeTo(zoomed.high - zoomed.low, .0001));
        expect(taps, 0);
        expect(handleMoves, 0);
        expect(ended, greaterThanOrEqualTo(2));
        // A normal tap after navigating still seeks.
        await tester.tapAt(graph.center);
        expect(taps, 1);
      },
    );
  }

  testWidgets('vertical swipe over the plot scrolls the trim page', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var views = 0;
    const key = Key('scrolling-graph');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: controller,
            children: [
              ClipGraph(
                key: key,
                low: 2,
                high: 10,
                start: 3,
                end: 8,
                playhead: 4,
                columns: 176,
                bands: 0,
                values: null,
                duration: 20,
                onPlay: null,
                onStart: null,
                onEnd: null,
                onViewportChanged: (_) => views++,
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    );
    await tester.dragFrom(
      tester.getCenter(find.byKey(key)),
      const Offset(0, -85),
    );
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(25));
    expect(views, 0);
  });

  testWidgets('dragging each trim handle leaves the playhead independent', (
    tester,
  ) async {
    var start = 3.0, end = 8.0, cursor = 4.0;
    const key = Key('graph');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: StatefulBuilder(
                builder: (context, set) {
                  return ClipGraph(
                    key: key,
                    height: 220,
                    low: 0,
                    high: 10,
                    start: start,
                    end: end,
                    playhead: cursor,
                    columns: 176,
                    bands: 0,
                    values: null,
                    onPlay: (p) => set(() => cursor = p),
                    onStart: (p) => set(() => start = p.clamp(0, end)),
                    onEnd: (p) => set(() => end = p.clamp(start, 10)),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final graph = tester.getRect(find.byKey(key));
    await tester.dragFrom(
      graph.topLeft + const Offset(120, 12),
      const Offset(80, 0),
    );
    await tester.pumpAndSettle();
    expect(start, closeTo(5, .25));
    expect(end, 8);
    expect(cursor, 4);
    await tester.dragFrom(
      graph.topLeft + const Offset(320, 208),
      const Offset(-40, 0),
    );
    await tester.pumpAndSettle();
    expect(end, closeTo(7, .25));
    await tester.tapAt(graph.topLeft + const Offset(240, 100));
    await tester.pumpAndSettle();
    expect(cursor, closeTo(6, .02));
    expect(start, closeTo(5, .25));
    expect(end, closeTo(7, .25));
  });
}
