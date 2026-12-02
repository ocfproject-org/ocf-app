// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/now_playing.dart';

void main() {
  testWidgets('Now playing exposes transport without session editors', (
    tester,
  ) async {
    var toggles = 0, stops = 0, setups = 0;
    Widget player(bool paused) => MaterialApp(
      home: Scaffold(
        body: NowPlayingPanel(
          title: 'Comfort',
          mode: 'Smart Play',
          paused: paused,
          preparing: false,
          remaining: 19,
          elapsed: 72,
          volume: .4,
          onVolume: (_) {},
          onToggle: () => toggles++,
          onStop: () => stops++,
          onNewSession: () => setups++,
        ),
      ),
    );
    await tester.pumpWidget(player(false));
    expect(find.text('Comfort'), findsOneWidget);
    expect(find.text('Smart Play'), findsOneWidget);
    expect(find.text('Volume: 40%'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    await tester.tap(find.text('Volume: 40%'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);
    await tester.tap(find.text('Volume: 40%'));
    await tester.pumpAndSettle();
    expect(find.text('0:19 remaining'), findsOneWidget);
    expect(find.text('Elapsed: 1:12'), findsOneWidget);
    expect(find.text('Keep offline'), findsNothing);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpWidget(player(true));
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.byTooltip('Resume'));
    await tester.tap(find.byTooltip('Stop'));
    await tester.tap(find.text('Stop and set up a new session'));
    expect([toggles, stops, setups], [2, 1, 1]);
  });

  testWidgets('a verified cover and transport share the focused player', (
    tester,
  ) async {
    final art = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NowPlayingPanel(
            title: 'Preparation Learning',
            mode: 'Original recording',
            paused: false,
            preparing: false,
            remaining: -1,
            volume: .4,
            artwork: art,
            onVolume: (_) {},
            onToggle: () {},
            onStop: () {},
            onNewSession: () {},
          ),
        ),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(
      tester.widget<Image>(find.byType(Image)).semanticLabel,
      'Cover artwork for Preparation Learning',
    );
    expect(find.byTooltip('Pause'), findsOneWidget);
  });

  testWidgets('art fills most of a phone without falling off a short window', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final cover = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
    );
    final screen = MaterialApp(
      home: Scaffold(
        body: NowPlayingPanel(
          title: 'Focus practice',
          mode: 'Original recording',
          paused: true,
          preparing: false,
          remaining: -1,
          volume: .5,
          artwork: cover,
          onVolume: (_) {},
          onToggle: () {},
          onStop: () {},
          onNewSession: () {},
        ),
      ),
    );
    tester.view.physicalSize = const Size(390, 820);
    await tester.pumpWidget(screen);
    final portrait = tester.getSize(find.byType(Image));
    expect(portrait.width, greaterThanOrEqualTo(330));
    expect(portrait.width, lessThanOrEqualTo(390));
    expect(portrait.width, portrait.height);
    tester.view.physicalSize = const Size(820, 390);
    await tester.pumpWidget(screen);
    expect(tester.getSize(find.byType(Image)).height, lessThan(200));
    await tester.ensureVisible(find.byTooltip('Resume'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('real transport commits a seek once and waits for the engine', (
    tester,
  ) async {
    final requests = <double>[];
    Widget player(double position, {bool pending = false}) => MaterialApp(
      home: Scaffold(
        body: NowPlayingPanel(
          title: 'Preparation Learning',
          mode: 'Original recording',
          paused: true,
          preparing: false,
          remaining: -1,
          position: position,
          duration: 90,
          seeking: pending,
          volume: .4,
          onVolume: (_) {},
          onSeek: pending ? null : requests.add,
          onToggle: () {},
          onStop: () {},
          onNewSession: () {},
        ),
      ),
    );
    await tester.pumpWidget(player(15));
    expect(find.bySemanticsLabel(RegExp('Playback position')), findsOneWidget);
    expect(find.text('0:15'), findsOneWidget);
    expect(find.text('1:30'), findsOneWidget);
    final center = tester.getCenter(find.byType(Slider));
    await tester.tapAt(center);
    expect(requests.single, closeTo(45, 2));
    await tester.pumpWidget(player(15, pending: true));
    expect(find.text('Seeking…'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    await tester.pumpWidget(player(requests.single));
    expect(find.text('Seeking…'), findsNothing);
    expect(tester.widget<Slider>(find.byType(Slider)).value, requests.single);
  });
}
