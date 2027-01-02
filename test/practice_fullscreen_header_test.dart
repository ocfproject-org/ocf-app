// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/energy_bar_labs.dart';
import 'package:ocf_preview/light_box_labs.dart';
import 'package:ocf_preview/stillwater_labs.dart';
import 'package:ocf_preview/visual_practice_labs.dart';

void main() {
  testWidgets('actual Labs fullscreen header actions stay within the safe toolbar and can exit after idle reveal', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('labs-fullscreen-header-')))!;
    addTearDown(() => root.delete(recursive: true));
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final channels = <MethodChannel>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
      if (call.method == 'create') {
        final args = call.arguments as Map;
        final ch = MethodChannel('${args['viewType']}/${args['id']}');
        channels.add(ch);
        messenger.setMockMethodCallHandler(ch, (_) async => true);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform_views,null);
      for (final ch in channels) messenger.setMockMethodCallHandler(ch,null);
    });
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    final routes = <(String, Widget Function(), List<String>)>[
      ('Detailed 3D', () => StillwaterLabsPage(root:root,initialGuide:StillwaterGuide.energyBall), ['Hide imagery','Lightweight views','Save appearance']),
      ('Energy Bar', () => EnergyBarLabsPage(root:root), ['Hide / show imagery','Switch 3D / lightweight']),
      ('3D conversion box', () => LightBoxLabsPage(root:root,scene:LightBoxScene.box,forceLightweight:true), []),
      ('3D Focus flight', () => LightBoxLabsPage(root:root,scene:LightBoxScene.trip,forceLightweight:true), []),
      ('Lightweight Energy Ball', () => VisualPracticeLabsPage(store:LocalVisualPracticePreferences(root)), []),
    ];
    for (final (name, route, actions) in routes) {
      tester.view.physicalSize = const Size(390,760);
      tester.view.padding = const FakeViewPadding(top:64,bottom:42,left:12,right:18);
      tester.view.viewPadding = const FakeViewPadding(top:64,bottom:42,left:12,right:18);
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(builder:(context,child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler:const TextScaler.linear(2)), child:child!,
        ), home: Builder(builder:(context) => Scaffold(body:FilledButton(
          onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>route())),
          child:const Text('Open practice'),
        )))));
        await tester.tap(find.text('Open practice'));
        await tester.pump(const Duration(milliseconds:400));
        await Future<void>.delayed(const Duration(milliseconds:100));
      });
      await tester.pump(const Duration(milliseconds:500));
      await tester.pump();
      Finder action(String label) => find.byWidgetPredicate((w) => w is IconButton && w.tooltip == label);
      final stillwater = name == 'Detailed 3D';
      var fullscreen = action(stillwater ? 'Full screen' : 'Fullscreen / controls');
      await tester.ensureVisible(fullscreen);
      await tester.tap(fullscreen);
      await tester.pump();
      if (stillwater) fullscreen = action('Exit full screen');
      Future<void> verifyHeader() async {
        final toolbar = find.byType(AppBar);
        expect(toolbar, findsOneWidget, reason:name);
        final bounds = tester.getRect(toolbar);
        final safe = tester.view.viewPadding;
        for (final finder in [find.descendant(of:find.byType(BackButton),matching:find.byType(IconButton)), fullscreen, ...actions.map(action)]) {
          expect(finder,findsOneWidget,reason:name);
          final widget = tester.widget(finder);
          if (widget is! IconButton || widget.onPressed != null) {
            expect(finder.hitTestable(),findsOneWidget,reason:'$name $finder');
          }
          final rect=tester.getRect(finder);
          expect(rect.top,greaterThanOrEqualTo(safe.top-.1),reason:'$name $finder');
          expect(rect.bottom,lessThanOrEqualTo(safe.top+kToolbarHeight+.1),reason:'$name double-reserved top: $rect vs $bounds');
          expect(rect.left,greaterThanOrEqualTo(safe.left-.1),reason:name);
          expect(rect.right,lessThanOrEqualTo(tester.view.physicalSize.width-safe.right+.1),reason:name);
        }
      }
      await verifyHeader();
      tester.view.physicalSize = const Size(760,390);
      tester.view.padding = const FakeViewPadding(top:36,bottom:28,left:30,right:44);
      tester.view.viewPadding = const FakeViewPadding(top:36,bottom:28,left:30,right:44);
      await tester.pump();
      await verifyHeader();
      await tester.pump(const Duration(seconds:4));
      await tester.pump(const Duration(milliseconds:260));
      expect(fullscreen.hitTestable(),findsNothing,reason:name);
      expect(find.byType(BackButton).hitTestable(),findsNothing,reason:name);
      // Fresh intentional tap reveals, but does not activate an action.
      await tester.tapAt(const Offset(380,195));
      await tester.pump();
      await tester.pump(const Duration(milliseconds:300));
      await verifyHeader();
      await tester.tap(fullscreen);
      await tester.pump();
      if (stillwater) fullscreen = action('Full screen');
      expect(tester.widget<IconButton>(fullscreen).icon, isA<Icon>());
      expect((tester.widget<IconButton>(fullscreen).icon as Icon).icon,Icons.fullscreen);
      if (stillwater) {
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('Open practice'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(),isNull,reason:name);
    }
  });
}
