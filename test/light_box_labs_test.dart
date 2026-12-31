// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/energy_bar_audio.dart';
import 'package:ocf_preview/light_box_labs.dart';
import 'package:ocf_preview/visual_guided_pacing.dart';

void main() {
  test(
    'all seven authored flight colors and exact long practice phase boundaries',
    () {
      final c = LightBoxClock(const GuidedPracticePacing(seconds: 1800));
      expect(flightColors.map((x) => x.toARGB32()), [
        0xff338dff,
        0xffff3027,
        0xffffce2b,
        0xffffa0bc,
        0xff20ed80,
        0xffab52ff,
        0xfffff8e9,
      ]);
      for (var i = 0; i < 7; i++) {
        c.seek(i * 1800 / 7);
        expect(c.flightPhase, i);
      }
      c.seek(1799);
      c.play();
      c.advance(2);
      expect(c.position, closeTo(1, .00001));
      expect(c.running, isTrue);
      c.pause();
      c.advance(100);
      expect(c.position, closeTo(1, .00001));
      c.retime(const GuidedPracticePacing(seconds: 1200, loop: false));
      c.reset();
      c.play();
      c.advance(1200);
      expect(c.position, 1200);
      expect(c.running, isFalse);
      expect(c.flightPhase, 6);
      expect(c.finalFramePending, isTrue);
      c.pause();
      c.advance(500);
      expect(c.finalFramePending, isTrue);
      c.acknowledgeFinalFrame();
      expect(c.finalFramePending, isFalse);
      c.advance(500);
      expect(c.position, 1200);
      c.play();
      expect(c.position, 0);
      c.stepFlight(1);
      expect(c.position, closeTo(1200 / 7, .00001));
      expect(c.running, isFalse);
    },
  );

  test(
    'native status bounds and manual revision, invalid scene/status rejected',
    () {
      final x = {
        'mode': 'box',
        'ready': true,
        'progress': .5,
        'manualRevision': 2,
        'manual': true,
        'phaseIndex': 2,
        'phaseCount': 5,
        'phaseLabel': 'Private label',
        'pickerActive': false,
        'playing': false,
      };
      final status = LightBoxStatus.parse(jsonEncode(x), LightBoxScene.box)!;
      expect(status.revision, 2);
      expect(status.progress, .5);
      expect(status.manual, isTrue);
      // Open, 13 symbol placements, close and rest fill all 16 host phases.
      final fullTray = LightBoxStatus.parse(
        jsonEncode({...x, 'phaseCount': 16, 'phaseIndex': 15}),
        LightBoxScene.box,
      );
      expect(fullTray?.phaseCount, 16);
      expect(fullTray?.phaseIndex, 15);
      expect(LightBoxStatus.parse(jsonEncode(x), LightBoxScene.trip), isNull);
      for (final invalid in [
        {...x, 'progress': 2},
        {...x, 'phaseCount': 999},
        {...x, 'phaseCount': 17},
        {...x, 'phaseIndex': 5},
        {...x, 'phaseLabel': 'x' * 129},
        {...x, 'manualRevision': -1},
        {...x, 'pickerActive': 'false'},
      ]) {
        expect(
          LightBoxStatus.parse(jsonEncode(invalid), LightBoxScene.box),
          isNull,
        );
      }
    },
  );

  test(
    'flight/3D box pacing and sound settings keep existing scenes independent',
    () async {
      final root = await Directory.systemTemp.createTemp('light-box-test-');
      addTearDown(() => root.delete(recursive: true));
      await GuidedPracticePacingStore(
        root,
        GuidedPracticeScene.focusFlight,
      ).save(const GuidedPracticePacing(seconds: 1800, loop: false));
      expect(
        (await GuidedPracticePacingStore(
          root,
          GuidedPracticeScene.conversionBox3D,
        ).load()).seconds,
        600,
      );
      expect(
        (await GuidedPracticePacingStore(
          root,
          GuidedPracticeScene.conversionBox,
        ).load()).seconds,
        600,
      );
      final flight = EnergyBarAudioStore(
        root,
        scene: VisualAudioScene.focusFlight,
      );
      await flight.save(const EnergyBarAudioPreferences(durationSeconds: 120));
      expect((await flight.load()).durationSeconds, 120);
      expect(
        (await EnergyBarAudioStore(
          root,
          scene: VisualAudioScene.conversionBox3D,
        ).load()).durationSeconds,
        300,
      );
      expect(
        (await EnergyBarAudioStore(
          root,
          scene: VisualAudioScene.stillwater,
        ).load()).durationSeconds,
        300,
      );
    },
  );

  testWidgets(
    'explicit no-WebGL flight fallback has real route controls and phase seek',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('flight-fallback-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: LightBoxLabsPage(
              root: root,
              scene: LightBoxScene.trip,
              forceLightweight: true,
            ),
          ),
        );
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
          final play = find.byKey(const Key('light-box-play'));
          if (play.evaluate().isNotEmpty &&
              tester.widget<FilledButton>(play).onPressed != null)
            break;
        }
      });
      expect(find.byKey(const Key('light-box-fallback')), findsOneWidget);
      expect(
        find.text('Lightweight color display. Interactive 3D is unavailable.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Next step'));
      await tester.pump();
      expect(find.text('Focus 16 · Red'), findsOneWidget);
      await tester.tap(find.byTooltip('Fullscreen / controls'));
      await tester.pump();
      expect(find.byKey(const Key('practice-pacing')), findsNothing);
      expect(find.byKey(const Key('light-box-play')), findsOneWidget);
      expect(find.byKey(const Key('light-box-position')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'short rotated and narrow 200 percent text layouts preserve fallback controls',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('light-box-layout-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [const Size(320, 600), const Size(600, 320)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: LightBoxLabsPage(
              root: root,
              scene: LightBoxScene.trip,
              forceLightweight: true,
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(const Key('light-box-play')), findsOneWidget);
        expect(find.byKey(const Key('light-box-position')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Fullscreen / controls'));
        await tester.pump();
        expect(find.byKey(const Key('light-box-play')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    },
  );
  testWidgets(
    'keyboard and fullscreen reflow preserve the scene slot identity',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('light-box-ime-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(
        MaterialApp(
          home: LightBoxLabsPage(
            root: root,
            scene: LightBoxScene.trip,
            forceLightweight: true,
          ),
        ),
      );
      await tester.pump();
      final slot = find.byKey(const ValueKey('light-box-native-slot'));
      final original = tester.element(slot);
      await tester.tap(find.byTooltip('Fullscreen / controls'));
      await tester.pump();
      expect(identical(tester.element(slot), original), isTrue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pump();
      expect(identical(tester.element(slot), original), isTrue);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(identical(tester.element(slot), original), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  test('independent chosen audio survives rotation/IME and picker but pauses on real background', () {
    expect(
      lightBoxShouldPauseAudio(AppLifecycleState.inactive, pickerActive: false),
      isFalse,
    );
    expect(
      lightBoxShouldPauseAudio(AppLifecycleState.resumed, pickerActive: false),
      isFalse,
    );
    for (final state in [
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.detached,
    ]) {
      expect(lightBoxShouldPauseAudio(state, pickerActive: false), isTrue);
      expect(lightBoxShouldPauseAudio(state, pickerActive: true), isFalse);
    }
  });
}
