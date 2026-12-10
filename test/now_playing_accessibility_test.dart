// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/now_playing.dart';
import 'package:ocf_preview/recording.dart';

void main() {
  testWidgets('transport and adjusted sliders have actionable names', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(1280, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NowPlayingPanel(
            title: 'Stereo fixture',
            mode: 'Custom timeline',
            paused: false,
            preparing: false,
            remaining: -1,
            position: 10,
            duration: 120,
            onSeek: (_) {},
            volume: .4,
            onVolume: (_) {},
            onStop: () {},
            onToggle: () {},
            onNewSession: () {},
          ),
        ),
      ),
    );
    for (final time in [
      'Elapsed time: 10 seconds',
      'Total duration: 2 minutes',
    ]) {
      final label = find.bySemanticsLabel(time);
      expect(label, findsOneWidget);
      expect(
        tester
            .getSemantics(label)
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isFalse,
      );
    }
    for (final label in ['Pause', 'Stop']) {
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(label))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
    }
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Playback position'))
          .getSemanticsData()
          .hasAction(SemanticsAction.increase),
      isTrue,
    );
    await tester.tap(find.text('OCF volume: 40%'));
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('OCF volume'))
          .getSemanticsData()
          .hasAction(SemanticsAction.increase),
      isTrue,
    );
    semantics.dispose();
  });
  testWidgets('volume semantic steps arrive at exact mute', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(1280, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var volume = .4;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => NowPlayingPanel(
              title: 'Stereo fixture',
              mode: 'Local audio',
              paused: false,
              preparing: false,
              remaining: -1,
              volume: volume,
              onVolume: (value) => setState(() => volume = value),
              onToggle: null,
              onStop: null,
              onNewSession: null,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OCF volume: 40%'));
    await tester.pumpAndSettle();
    Future<void> step(SemanticsAction action, int count) async {
      for (var i = 0; i < count; i++) {
        final node = tester.getSemantics(find.bySemanticsLabel('OCF volume'));
        node.owner!.performAction(node.id, action);
        await tester.pumpAndSettle();
      }
    }

    try {
      await step(SemanticsAction.increase, 4);
      expect(volume, closeTo(.6, 1e-12));
      await step(SemanticsAction.decrease, 12);
      expect(volume, 0.0);
      expect(find.text('OCF volume: Muted (0%)'), findsOneWidget);
      await step(SemanticsAction.increase, 8);
      expect(volume, closeTo(.4, 1e-12));
      expect(find.text('OCF volume: 40%'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('large text and reduced motion retain transport and details', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    const title = 'A long custom session name that wraps on narrow screens';
    for (final brightness in Brightness.values) {
      var toggles = 0, stops = 0;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(brightness),
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: NowPlayingPanel(
              title: title,
              mode: 'Custom timeline',
              paused: true,
              preparing: false,
              remaining: 90,
              position: 2,
              duration: 400,
              volume: .4,
              onVolume: (_) {},
              onSeek: (_) {},
              onToggle: () => toggles++,
              onStop: () => stops++,
              onNewSession: () {},
              details: const ['The selected sleep timer and timeline.'],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      final resume = find.byTooltip('Resume');
      final stop = find.byTooltip('Stop');
      final volume = find.text('OCF volume: 40%');
      final details = find.text('Session details');
      expect(tester.getSize(find.text(title)).height, greaterThan(72));
      for (final control in [resume, stop, volume, details]) {
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        await tester.tap(control);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(toggles, 1);
      expect(stops, 1);
      expect(
        find.text('The selected sleep timer and timeline.'),
        findsOneWidget,
      );
      for (final tile in tester.widgetList<ExpansionTile>(
        find.byType(ExpansionTile),
      )) {
        expect(tile.expansionAnimationStyle, AnimationStyle.noAnimation);
      }
    }
  });

  testWidgets('guided recorder font controls have actionable names', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(390, 580));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GuidedRecordingLayout(
            wording: 'A synthetic sentence to read.',
            controls: [],
          ),
        ),
      ),
    );
    for (final label in ['Smaller script text', 'Larger script text']) {
      final control = find.bySemanticsLabel(label);
      expect(control, findsOneWidget);
      expect(
        tester
            .getSemantics(control)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
    }
    semantics.dispose();
  });
}
