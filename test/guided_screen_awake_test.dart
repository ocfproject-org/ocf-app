// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/guided_playback.dart';

void main() {
  testWidgets(
    'visible guided playback owns display wake across scene, chrome and lifecycle changes',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('guided-screen-awake-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      const channel = MethodChannel('org.ocfproject.ocf/guided-screen-awake');
      final claims = <int>{};
      final changes = <bool>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        expect(call.method, 'set');
        final owner = call.arguments['owner'] as int;
        final enabled = call.arguments['enabled'] as bool;
        if (enabled) {
          claims.add(owner);
        } else {
          claims.remove(owner);
        }
        changes.add(enabled);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final navigator = GlobalKey<NavigatorState>();
      final plan = GuidedPlaybackPlan.withoutVerifiedCues(2200);
      GuidedTransport transport = (seconds: 8, active: true, playing: true);
      var toggles = 0;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Home')),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => GuidedPlaybackPage(
            root: root,
            plan: plan,
            forceLightweight: true,
            readTransport: () => transport,
            onToggle: () => toggles++,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      expect(
        claims,
        hasLength(1),
        reason: 'inline active visualization must stay awake',
      );
      expect(changes, [true]);
      final owner = claims.single;
      await tester.ensureVisible(find.byKey(const Key('guided-scene-nebula')));
      await tester.tap(find.byKey(const Key('guided-scene-nebula')));
      await tester.pump();
      expect(claims, {owner});
      final full = find.byKey(const Key('guided-fullscreen'));
      await tester.tap(full);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 260));
      expect(full.hitTestable(), findsNothing);
      expect(claims, {
        owner,
      }, reason: 'fullscreen chrome auto-hide must not release display');
      expect(changes, [true]);
      // Transport, not renderer movement, is the authority.
      transport = (seconds: 1120, active: true, playing: false);
      await tester.pump(const Duration(milliseconds: 160));
      expect(claims, isEmpty);
      transport = (seconds: 1120, active: true, playing: true);
      await tester.pump(const Duration(milliseconds: 160));
      expect(claims, {owner});
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(claims, {
        owner,
      }, reason: 'transient focus/rotation is not genuine background');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(claims, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(claims, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(claims, {owner});
      await tester.tapAt(
        tester.getRect(find.byType(GuidedCosmicSurface)).center,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.tap(full);
      await tester.pump();
      expect(find.text('Guided Visualization'), findsOneWidget);
      expect(
        claims,
        {owner},
        reason: 'exiting fullscreen without leaving the guide keeps the screen awake',
      );
      // Another route covers guided playback; audio remains independent.
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covered')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      expect(claims, isEmpty);
      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      expect(claims, {owner});
      transport = (seconds: 2200, active: false, playing: false);
      await tester.pump(const Duration(milliseconds: 160));
      expect(claims, isEmpty);
      transport = (seconds: 8, active: true, playing: true);
      await tester.pump(const Duration(milliseconds: 160));
      expect(claims, {owner});
      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump();
      expect(find.byType(GuidedPlaybackPage), findsNothing);
      expect(find.text('Home'), findsOneWidget);
      expect(
        claims,
        isEmpty,
        reason: 'route disposal releases even while audio still plays',
      );
      expect(changes, [
        true,
        false,
        true,
        false,
        true,
        false,
        true,
        false,
        true,
        false,
      ]);
      expect(toggles, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
