// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride, debugPrint, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_fullscreen_chrome.dart';
import 'package:ocf_preview/tv_presentation.dart';

import 'tv_outline_pixel_probe.dart';

void main() {
  for (final platform in [TargetPlatform.linux, TargetPlatform.windows]) {
    testWidgets('desktop guided clock preserves one changing named label ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride=platform;
      final semantics=tester.ensureSemantics();
      try {
        Future<void> show(String label) => tester.pumpWidget(MaterialApp(home: Scaffold(body: practiceDesktopClock(Text(label)))));
        await show('0:04 / 1:20 · Settle');
        expect(find.bySemanticsLabel('0:04 / 1:20 · Settle'),findsOneWidget);
        expect(find.text('0:04 / 1:20 · Settle'),findsOneWidget);
        await show('0:08 / 1:20 · Draw a line');
        expect(find.bySemanticsLabel('0:04 / 1:20 · Settle'),findsNothing);
        expect(find.bySemanticsLabel('0:08 / 1:20 · Draw a line'),findsOneWidget);
      } finally {semantics.dispose();debugDefaultTargetPlatformOverride=null;}
    });
    testWidgets('desktop guided icon owns one named button action ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final semantics = tester.ensureSemantics();
      var taps = 0;
      try {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: Row(children: [
          practiceDesktopIconButton(
            tooltip: 'Save appearance', onPressed: () => taps++,
            icon: const Icon(Icons.save_outlined, semanticLabel: 'Save appearance'),
          ),
          practiceDesktopIconButton(
            tooltip: 'Unavailable', onPressed: null,
            icon: const Icon(Icons.visibility, semanticLabel: 'Unavailable'),
          ),
        ]))));
        final action = find.bySemanticsLabel('Save appearance');
        expect(action, findsOneWidget);
        final data = tester.getSemantics(action).getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        final disabled = find.bySemanticsLabel('Unavailable');
        expect(disabled, findsOneWidget);
        expect(tester.getSemantics(disabled).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
        await tester.tap(find.byTooltip('Save appearance'));
        expect(taps, 1);
      } finally {
        semantics.dispose();
        debugDefaultTargetPlatformOverride = null;
      }
    });
    testWidgets('desktop guided Back exposes a named action ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
          body: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (routeContext) => Scaffold(appBar: AppBar(
              leading: practiceDesktopLeading(routeContext), title: const Text('Guided fixture'),
            )),
          )), child: const Text('Open fixture')),
        ))));
        await tester.tap(find.text('Open fixture'));
        await tester.pumpAndSettle();
        final back = find.bySemanticsLabel('Back');
        expect(back, findsOneWidget);
        final node = tester.getSemantics(back);
        final data = node.getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(find.byTooltip('Back'), findsOneWidget);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(find.text('Open fixture'), findsOneWidget);
        await tester.tap(find.text('Open fixture'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Open fixture'), findsOneWidget);
      } finally {
        semantics.dispose();
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
  if (const bool.fromEnvironment('OCF_DESKTOP_GUIDED_HOST_PROOF'))
    testWidgets('proof-only Box Back rectangle follows the real current nested route', (tester) async {
      debugDefaultTargetPlatformOverride=TargetPlatform.linux;
      tester.view.devicePixelRatio=1;
      tester.view.physicalSize=const Size(1280,1500);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final original=debugPrint;
      final lines=<String>[];
      debugPrint=(message,{wrapWidth}) {if(message!=null && message.startsWith('OCF_GUIDED_BOX_BACK_RECT ')) lines.add(message);};
      try {
        await tester.pumpWidget(MaterialApp(home: Builder(builder:(context)=>Scaffold(body:TextButton(
          onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(
            settings:const RouteSettings(name:'play/visual-practice-labs/box'),
            builder:(boxContext)=>Scaffold(appBar:AppBar(leading:practiceDesktopLeading(boxContext)),body:TextButton(
              onPressed:()=>Navigator.of(boxContext).push(MaterialPageRoute<void>(
                settings:const RouteSettings(name:'play/visual-practice-labs/box-3d'),
                builder:(detailContext)=>Scaffold(appBar:AppBar(leading:practiceDesktopLeading(detailContext))),
              )),child:const Text('Open detailed Box'))),
          )),child:const Text('Open Box'))))));
        await tester.tap(find.text('Open Box'));await tester.pumpAndSettle();
        expect(lines.last,startsWith('OCF_GUIDED_BOX_BACK_RECT box '));
        await tester.tap(find.text('Open detailed Box'));await tester.pumpAndSettle();
        expect(lines.last,startsWith('OCF_GUIDED_BOX_BACK_RECT box-3d '));
        final detail=lines.last.split(' ').last.split(',').map(int.parse).toList();
        expect(detail.length,6);expect(detail[2],greaterThanOrEqualTo(16));expect(detail[3],greaterThanOrEqualTo(16));
        expect(detail[0]+detail[2],lessThanOrEqualTo(detail[4]));expect(detail[1]+detail[3],lessThanOrEqualTo(detail[5]));
        final n=lines.length;
        await tester.tap(find.byTooltip('Back'));await tester.pumpAndSettle();
        expect(find.text('Open detailed Box'),findsOneWidget);
        expect(lines.length,greaterThan(n));
        expect(lines.last,startsWith('OCF_GUIDED_BOX_BACK_RECT box '));
      } finally {debugPrint=original;debugDefaultTargetPlatformOverride=null;}
    });
  testWidgets('TV guided chrome has no passive stage outline and keeps actionable focus', (tester) async {
    await tester.binding.setSurfaceSize(const Size(960,540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const capture = Key('guided-tv-composited-frame');
    const canvas = Key('guided-tv-art');
    final buttonFocus = FocusNode(debugLabel:'test actual guided control');
    addTearDown(buttonFocus.dispose);
    var toggles=0;
    await tester.pumpWidget(RepaintBoundary(key:capture, child:MaterialApp(
      builder: (_,child) => TelevisionPresentation(child: child!),
      home: PracticeFullscreenChrome(fullscreen:true,builder: (_,visible) => Scaffold(
        body:Stack(fit:StackFit.expand,children:[
          const ColoredBox(key:canvas,color:Color(0xff191923)),
          Align(alignment:Alignment.topRight,child:PracticeChromeVisibility(
            visible:visible,child:FilledButton(focusNode:buttonFocus,
              onPressed:()=>toggles++,child:const Text('Toggle audio')))),
        ]),
      )),
    )));
    await tester.pumpAndSettle();
    final artBounds=tester.getRect(find.byKey(canvas));
    final artElement=tester.element(find.byKey(canvas));
    await tester.pump(const Duration(seconds:4));
    await tester.pump(const Duration(milliseconds:260));
    expect(find.text('Toggle audio').hitTestable(),findsNothing);
    expect(FocusManager.instance.primaryFocus?.debugLabel,'Guided visual practice');
    expect(await brightFocusEdge(tester,capture),0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Toggle audio').hitTestable(),findsOneWidget);
    expect(toggles,0,reason:'Reveal is not a transport action');
    expect(buttonFocus.hasPrimaryFocus,isTrue);
    expect(await brightFocusEdge(tester,capture),greaterThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(toggles,1);
    await tester.pump(const Duration(seconds:4));
    expect(find.text('Toggle audio').hitTestable(),findsOneWidget);
    expect(tester.element(find.byKey(canvas)),same(artElement));
    expect(tester.getRect(find.byKey(canvas)),artBounds);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });


  testWidgets('fullscreen practice hides only chrome, keeps gestures, dialogs and safe exit', (tester) async {
    var full = true;
    late StateSetter change;
    var ticks = 0;
    const canvas = Key('canvas');
    const volume = Key('mix');
    await tester.pumpWidget(MaterialApp(home: StatefulBuilder(builder: (context, setter) {
      change = setter;
      return PracticeFullscreenScaffold(
        fullscreen: full,
        onExitFullscreen: () => setter(() => full = false),
        appBar: AppBar(
          title: const Text('Practice'),
          actions: [IconButton(
            key: volume,
            icon: const Icon(Icons.tune),
            onPressed: () => showDialog<void>(context: context,
              builder: (context) => AlertDialog(
                title: const Text('Live audio mix'),
                actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done'))],
              )),
          )],
        ),
        body: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => ticks++,
          child: const SizedBox.expand(key: canvas),
        ),
      );
    })));
    await tester.pump();
    final surface = tester.element(find.byKey(canvas));
    final bounds = tester.getRect(find.byKey(canvas));
    final controls = find.byKey(volume);
    // A held finger counts as activity, even after the ordinary timeout.
    final gesture = await tester.startGesture(bounds.center);
    await tester.pump(const Duration(seconds: 5));
    expect(controls.hitTestable(), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    expect(controls.hitTestable(), findsNothing);
    expect(tester.getRect(find.byKey(canvas)), bounds);
    // Tap exactly where the hidden mix control was. A reveal press must
    // never activate it, including when a render frame occurs mid-gesture.
    final hiddenHit = await tester.startGesture(tester.getCenter(controls));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controls.hitTestable(), findsNothing);
    expect(find.text('Live audio mix'), findsNothing);
    await hiddenHit.up();
    await tester.pump();
    // Simulate a platform-view replay after release: chrome is visually
    // appearing but must remain excluded from input until the fade settles.
    await tester.pump(const Duration(milliseconds: 60));
    expect(controls.hitTestable(), findsNothing);
    await tester.tapAt(tester.getCenter(controls));
    await tester.pump();
    expect(find.text('Live audio mix'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(controls.hitTestable(), findsOneWidget);
    expect(find.text('Live audio mix'), findsNothing);
    expect(ticks, 3);
    expect(tester.element(find.byKey(canvas)), same(surface));
    await tester.tap(controls);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Live audio mix'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(controls.hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    expect(controls.hitTestable(), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(full, false);
    expect(controls.hitTestable(), findsOneWidget);
    change(() => full = true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    expect(controls.hitTestable(), findsNothing);
    final one = await tester.startGesture(bounds.center - const Offset(40, 0));
    final two = await tester.startGesture(bounds.center + const Offset(40, 0));
    await one.moveBy(const Offset(-40, 0));
    await two.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(controls.hitTestable(), findsNothing);
    await one.up();
    await tester.pump();
    expect(controls.hitTestable(), findsNothing);
    await two.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(controls.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop settled reveal accepts real independent accessibility action without a second physical gesture', (tester) async {
    for (final platform in [TargetPlatform.linux, TargetPlatform.windows]) {
      debugDefaultTargetPlatformOverride = platform;
      final semantics = tester.ensureSemantics();
      try {
        final gate = PracticeChromeActionGate();
        var full = true;
        var exits = 0;
        const control = Key('desktop-exit-accessible');
        await tester.pumpWidget(MaterialApp(home: StatefulBuilder(builder: (_, setState) =>
          PracticeFullscreenChrome(fullscreen: full, actionGate: gate,
            builder: (_, visible) => Scaffold(body: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Colors.black),
              Align(alignment: Alignment.topRight, child: PracticeChromeVisibility(visible: visible,
                child: practiceDesktopIconButton(key: control, tooltip: full ? 'Exit full screen' : 'Full screen',
                  icon: const Icon(Icons.fullscreen_exit), onPressed: () {
                    if (!gate.allowsControlActions) return;
                    exits++; setState(() => full = false);
                  }))),
            ]))))));
        await tester.pump();
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(milliseconds: 260));
        await tester.tapAt(const Offset(300, 300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        // Immediate late callback during fade must still be rejected.
        tester.widget<IconButton>(find.byKey(control)).onPressed!();
        expect(exits, 0);
        await tester.pump(const Duration(milliseconds: 260));
        final node = tester.getSemantics(find.bySemanticsLabel('Exit full screen'));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        // Real semantic action, not a fresh physical pointer gesture.
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pump();
        expect(exits, 1);
        expect(find.bySemanticsLabel('Full screen'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      } finally {
        semantics.dispose();
        debugDefaultTargetPlatformOverride = null;
      }
    }
  });

  testWidgets('transport callbacks require a fresh authorized gesture after a hidden reveal', (tester) async {
    final gate = PracticeChromeActionGate();
    var playing = true;
    var toggles = 0;
    void transport() {
      if (!gate.allowsControlActions) return;
      playing = !playing;
      toggles++;
    }
    const button = Key('transport');
    await tester.pumpWidget(MaterialApp(home: PracticeFullscreenChrome(
      fullscreen: true,
      actionGate: gate,
      builder: (_, visible) => Scaffold(body: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          Align(alignment: Alignment.topRight,
            child: PracticeChromeVisibility(visible: visible,
              child: FilledButton(key: button, onPressed: transport, child: const Text('Toggle audio')))),
        ],
      )),
    )));
    await tester.pump();
    final control = find.byKey(button);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    // Direct callback simulates hybrid Android delivering an onPressed even
    // when the normal widget hit-testing path is excluded.
    tester.widget<FilledButton>(control).onPressed!();
    expect(playing, isTrue);
    expect(toggles, 0);
    await tester.tapAt(tester.getCenter(control));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    tester.widget<FilledButton>(control).onPressed!();
    expect(toggles, 0);
    await tester.pump(const Duration(milliseconds: 260));
    expect(control.hitTestable(), findsOneWidget);
    // Even after reveal settles, no callback from the old gesture is valid.
    tester.widget<FilledButton>(control).onPressed!();
    expect(toggles, 0);
    await tester.tap(control);
    await tester.pump();
    expect(playing, isFalse);
    expect(toggles, 1);
    // Repeat in the opposite playback state.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tapAt(tester.getCenter(control));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    tester.widget<FilledButton>(control).onPressed!();
    expect(playing, isFalse);
    expect(toggles, 1);
    await tester.tap(control);
    await tester.pump();
    expect(playing, isTrue);
    expect(toggles, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('accessible navigation keeps controls visible; reduced motion skips fade', (tester) async {
    Widget host(bool accessible) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(accessibleNavigation: accessible, disableAnimations: true),
        child: child!,
      ),
      home: PracticeFullscreenChrome(fullscreen: true, builder: (context, visible) => Scaffold(
        body: Stack(children: [
          const SizedBox.expand(),
          PracticeChromeVisibility(visible: visible, child: const Text('Controls')),
        ]),
      )),
    );
    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Controls').hitTestable(), findsOneWidget);
    await tester.pumpWidget(host(false));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Controls').hitTestable(), findsNothing);
    final opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.duration, Duration.zero);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
