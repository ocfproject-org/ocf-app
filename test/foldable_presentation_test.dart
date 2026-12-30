// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' show DisplayFeature, DisplayFeatureType, DisplayFeatureState;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/adaptive_shell.dart';
import 'package:ocf_preview/foldable_presentation.dart';
import 'package:ocf_preview/guided_playback.dart';
import 'package:ocf_preview/mini_player.dart';
import 'package:ocf_preview/now_playing.dart';
import 'package:ocf_preview/visual_practice_labs.dart';

void main() {
  const hinge = DisplayFeature(
    bounds: Rect.fromLTWH(430, 0, 20, 800),
    type: DisplayFeatureType.hinge,
    state: DisplayFeatureState.unknown,
  );
  const tabletop = DisplayFeature(
    bounds: Rect.fromLTWH(0, 400, 880, 0),
    type: DisplayFeatureType.fold,
    state: DisplayFeatureState.postureHalfOpened,
  );
  const flat = DisplayFeature(
    bounds: Rect.fromLTWH(440, 0, 0, 800),
    type: DisplayFeatureType.fold,
    state: DisplayFeatureState.postureFlat,
  );
  Future<void> posture(
    WidgetTester tester,
    Size size,
    List<DisplayFeature> features,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.displayFeatures = features;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  void cleanup(WidgetTester tester) {
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDisplayFeatures);
  }

  Widget builder(BuildContext _, Widget? child) =>
      FoldablePresentation(child: child!);

  testWidgets(
    'real shell search, transport and route survive hinge/tabletop/flat postures',
    (tester) async {
      cleanup(tester);
      await posture(tester, const Size(320, 740), []);
      final focus = FocusNode(), controller = TextEditingController();
      addTearDown(focus.dispose);
      addTearDown(controller.dispose);
      var toggles = 0;
      final navigator = GlobalKey<NavigatorState>();
      const fieldKey = Key('actual-editor');
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: builder,
          home: Scaffold(
            body: AdaptiveShell(
              selectedIndex: 1,
              onSelected: (_) {},
              transport: MiniPlayer(
                title: 'Synthetic session',
                status: 'Playing',
                paused: false,
                open: () {},
                toggle: () => toggles++,
              ),
              content: ListView(
                children: [
                  TextField(
                    key: fieldKey,
                    focusNode: focus,
                    controller: controller,
                  ),
                  for (var i = 0; i < 12; i++)
                    ListTile(title: Text('Library item $i')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byKey(fieldKey), 'retained query');
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(find.byType(NavigationBar), findsOneWidget);
      await posture(tester, const Size(880, 800), [hinge]);
      expect(tester.getRect(find.byType(Scaffold)).right, 430);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(editable),
      );
      expect(controller.text, 'retained query');
      expect(focus.hasFocus, isTrue);
      await posture(tester, const Size(880, 800), [flat]);
      expect(tester.getRect(find.byType(Scaffold)).width, 880);
      expect(find.byType(NavigationRail), findsOneWidget);
      await posture(tester, const Size(880, 800), [tabletop]);
      expect(tester.getRect(find.byType(Scaffold)).bottom, 400);
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(editable),
      );
      expect(focus.hasFocus, isTrue);
      expect(controller.text, 'retained query');
      expect(toggles, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'actual Now Playing transport and dialog remain inside selected pane',
    (tester) async {
      cleanup(tester);
      await posture(tester, const Size(320, 740), []);
      var toggles = 0, stops = 0;
      double seek = -1;
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          builder: builder,
          home: Scaffold(
            body: NowPlayingPanel(
              title: 'Synthetic session',
              mode: 'Smart Play',
              paused: false,
              preparing: false,
              remaining: 220,
              elapsed: 80,
              position: 80,
              duration: 300,
              volume: .4,
              onVolume: (_) {},
              onToggle: () => toggles++,
              onStop: () => stops++,
              onNewSession: () {},
              onSeek: (value) => seek = value,
            ),
          ),
        ),
      );
      const uneven = DisplayFeature(
        bounds: Rect.fromLTWH(250, 0, 20, 800),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.unknown,
      );
      await posture(tester, const Size(880, 800), [uneven]);
      final scaffold = find.byType(Scaffold);
      expect(tester.getRect(scaffold), const Rect.fromLTRB(270, 0, 880, 800));
      expect(
        MediaQuery.sizeOf(tester.element(find.byType(NowPlayingPanel))),
        const Size(610, 800),
      );
      await tester.ensureVisible(find.byTooltip('Pause'));
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      expect(toggles, 1);
      showDialog<void>(
        context: tester.element(find.byType(NowPlayingPanel)),
        builder: (_) => const AlertDialog(title: Text('Picker option')),
      );
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(tester.getRect(dialog).left, greaterThanOrEqualTo(270));
      await posture(tester, const Size(880, 800), [tabletop]);
      expect(tester.getRect(dialog).bottom, lessThanOrEqualTo(400));
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      await posture(tester, const Size(740, 320), []);
      expect(tester.takeException(), isNull);
      expect(stops, 0);
      expect(seek, -1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'standalone visual practice canvas and route survive real feature metrics',
    (tester) async {
      cleanup(tester);
      await posture(tester, const Size(390, 760), []);
      final root = Directory.systemTemp.createTempSync('foldable-standalone-');
      addTearDown(() => root.deleteSync(recursive: true));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            builder: builder,
            home: VisualPracticeLabsPage(
              store: LocalVisualPracticePreferences(root),
            ),
          ),
        );
        for (
          var i = 0;
          i < 25 &&
              find
                  .byKey(const Key('visual-practice-canvas'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(VisualPracticeLabsPage));
      final canvas = find.byKey(const Key('visual-practice-canvas'));
      final fullscreen = find.byTooltip('Fullscreen / controls');
      await tester.tap(fullscreen);
      await tester.pump();
      final element = tester.element(canvas);
      await tester.pump(const Duration(seconds: 4));
      await posture(tester, const Size(880, 800), [hinge]);
      expect(tester.getRect(canvas).right, 430);
      expect(tester.element(canvas), same(element));
      await posture(tester, const Size(880, 800), [tabletop]);
      expect(tester.getRect(canvas).bottom, 400);
      expect(tester.state(find.byType(VisualPracticeLabsPage)), same(state));
      expect(tester.element(canvas), same(element));
      await tester.tapAt(tester.getRect(canvas).center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(fullscreen.hitTestable(), findsOneWidget);
      await tester.tap(fullscreen);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'actual guided fullscreen remains in usable pane, same route and awake owner',
    (tester) async {
      cleanup(tester);
      await posture(tester, const Size(390, 760), []);
      final root = Directory.systemTemp.createTempSync('foldable-guided-');
      addTearDown(() => root.deleteSync(recursive: true));
      const channel = MethodChannel('org.ocfproject.ocf/guided-screen-awake');
      final claims = <int>{};
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        final owner = call.arguments['owner'] as int;
        if (call.arguments['enabled'] == true) {
          claims.add(owner);
        } else {
          claims.remove(owner);
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      GuidedTransport transport = (seconds: 10, active: true, playing: true);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          builder: builder,
          home: const Scaffold(body: Text('Home')),
        ),
      );
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => GuidedPlaybackPage(
            root: root,
            plan: GuidedPlaybackPlan.withoutVerifiedCues(2200),
            forceLightweight: true,
            readTransport: () => transport,
            onToggle: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      final owner = claims.single;
      final page = tester.state(find.byType(GuidedPlaybackPage));
      await tester.tap(find.byKey(const Key('guided-fullscreen')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await posture(tester, const Size(880, 800), [hinge]);
      expect(tester.getRect(find.byType(Scaffold).last).right, 430);
      expect(tester.state(find.byType(GuidedPlaybackPage)), same(page));
      expect(claims, {owner});
      transport = (seconds: 35, active: true, playing: true);
      await posture(tester, const Size(880, 800), [tabletop]);
      expect(tester.getRect(find.byType(Scaffold).last).bottom, 400);
      expect(tester.state(find.byType(GuidedPlaybackPage)), same(page));
      expect(claims, {owner});
      await posture(tester, const Size(390, 760), []);
      expect(claims, {owner});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(claims, isEmpty);
    },
  );
}
