// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_fullscreen_chrome.dart';

void main() {

  testWidgets('TV fullscreen visible chrome never overlaps native viewer entry', (tester) async {
    const canvasKey = Key('tv-stage-canvas'), topKey = Key('tv-stage-top'), bottomKey = Key('tv-stage-bottom');
    const entryKey = Key('tv-viewer-entry');
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (tv, visible) in [(true, true), (true, false), (false, true)]) {
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          navigationMode: tv ? NavigationMode.directional : NavigationMode.traditional,
        ),
        child: Scaffold(body: PracticeStageLayout(
          fullscreen: true, controlsVisible: visible,
          visual: ColoredBox(key: canvasKey, color: Colors.blue, child: Column(children: [
            OutlinedButton(key: entryKey, onPressed: () {}, child: const Text('Viewer controls')),
          ])),
          top: const SizedBox(key: topKey, height: 140),
          bottom: const SizedBox(key: bottomKey, height: 48),
        )),
      ))));
      await tester.pumpAndSettle();
      final canvas = tester.getRect(find.byKey(canvasKey));
      final top = tester.getRect(find.byKey(topKey));
      final bottom = tester.getRect(find.byKey(bottomKey));
      final entry = tester.getRect(find.byKey(entryKey));
      if (tv && visible) {
        expect(canvas.top, greaterThanOrEqualTo(top.bottom));
        expect(canvas.bottom, lessThanOrEqualTo(bottom.top));
        expect(entry.top, greaterThanOrEqualTo(top.bottom));
      } else {
        expect(canvas.top, 0);
        expect(canvas.bottom, 540);
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('immersive chrome owns bars only while the current foreground route is fullscreen', (tester) async {
    const channel = MethodChannel('org.ocfproject.ocf.labs/system-bars');
    final calls = <bool>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'immersive');
      calls.add(call.arguments as bool);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 48, right: 18);
    tester.view.padding = const FakeViewPadding(top: 28, bottom: 48, right: 18);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    bool full = false;
    late StateSetter change;
    final canvas = find.byKey(const Key('immersive-canvas'));
    final menu = find.byKey(const Key('immersive-menu'));
    await tester.pumpWidget(MaterialApp(home: StatefulBuilder(builder: (context, setState) {
      change = setState;
      return PracticeFullscreenChrome(fullscreen: full, builder: (context, visible) => Scaffold(
        body: SafeArea(top: !full, bottom: !full, left: !full, right: !full,
          child: PracticeStageLayout(fullscreen: full, controlsVisible: visible,
            visual: const ColoredBox(key: Key('immersive-canvas'), color: Colors.blue),
            top: Align(alignment: Alignment.topRight, child: IconButton(key: const Key('immersive-menu'),
              icon: const Icon(Icons.tune), onPressed: () => showDialog<void>(context: context, builder: (dialog) => AlertDialog(
                title: const Text('Mix'), actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Done'))],
              )))),
            bottom: const Text('Transport'),
          )),
      ));
    })));
    await tester.pump();
    expect(calls, isEmpty);
    final original = tester.element(canvas);
    change(() => full = true);
    await tester.pump();
    expect(calls, [true]);
    expect(tester.getRect(canvas), const Rect.fromLTWH(0, 0, 360, 720));
    expect(tester.element(canvas), same(original));
    expect(tester.getRect(menu).top, greaterThanOrEqualTo(28));
    expect(tester.getRect(menu).right, lessThanOrEqualTo(342));
    tester.view.physicalSize = const Size(720, 360);
    await tester.pump();
    expect(tester.getRect(canvas), const Rect.fromLTWH(0, 0, 720, 360));
    expect(calls, [true]);
    expect(tester.element(canvas), same(original));
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(calls, [true, false]);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(calls, [true, false, true]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(calls.last, false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls.last, true);
    tester.view.viewInsets = const FakeViewPadding(bottom: 150);
    await tester.pump();
    expect(calls.last, false);
    tester.view.resetViewInsets();
    await tester.pump();
    expect(calls.last, true);
    change(() => full = false);
    await tester.pump();
    expect(calls.last, false);
    expect(tester.element(canvas), same(original));
    change(() => full = true);
    await tester.pump();
    expect(calls.last, true);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(calls.last, false);
    expect(calls, [true,false,true,false,true,false,true,false,true,false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('accessible navigation retains system bars and control access', (tester) async {
    final calls = <bool>[];
    const channel = MethodChannel('org.ocfproject.ocf.labs/system-bars');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {calls.add(call.arguments as bool); return null;});
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(accessibleNavigation: true, disableAnimations: true),
      child: child!,
    ), home: PracticeFullscreenChrome(fullscreen: true, builder: (_, visible) => Scaffold(
      body: PracticeChromeVisibility(visible: visible, child: const Text('Reachable controls')),
    ))));
    await tester.pump(const Duration(seconds: 5));
    expect(calls, isEmpty);
    expect(find.text('Reachable controls').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
