// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/energy_ball_cycle.dart';
import 'package:ocf_preview/lightweight_art.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_practice_labs.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

void main() {
  test('first around-body envelope encloses every conservative plate corner at each size and orientation', () {
    for (final size in [const Size(390, 760), const Size(760, 390), const Size(210, 180)]) {
      for (final pose in HumanoidPose.values) {
        for (final full in [.415, .445, .475]) {
          final first = practiceBallEnvelope(size, pose, .78, full);
          final finalBall = practiceBallEnvelope(size, pose, 1, full);
          final plate = PracticePose(pose);
          final halfAcross = first.length * (plate.seated ? .5 : plate.horizontal ? 1 / 6 : .25);
          for (final a in [-1, 1]) {
            for (final b in [-1, 1]) {
              final d = plate.horizontal
                  ? Offset(a * first.length / 2, b * halfAcross)
                  : Offset(b * halfAcross, a * first.length / 2);
              expect(first.radius, greaterThan(d.distance * 1.09));
            }
          }
          expect(first.center, (Offset.zero & size).center);
          expect(finalBall.center, first.center);
          expect(finalBall.radius, greaterThanOrEqualTo(first.radius * 1.159));
          expect(finalBall.radius, lessThan(size.shortestSide / 2));
          final seed = practiceBallEnvelope(size, pose, 0, full);
          expect(seed.center, seed.heart);
          expect(seed.radius, lessThan(first.radius / 10));
          final prior = practiceBallEnvelope(size, pose, .779999, full);
          expect(prior.radius, closeTo(first.radius, .001));
        }
      }
    }
  });

  testWidgets('actual lightweight painter changes held field pixels only while active; pause, seek and reduced motion are deterministic', (tester) async {
    const size = Size(240, 240);
    // Unit-test runner may omit flavor-only assets. Load the exact checked-in
    // images through the same bundle decoder without exposing them in Preview.
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = const StringCodec().decodeMessage(message);
      if (key == null || !key.startsWith('assets/labs/poses/')) return null;
      return ByteData.sublistView(File(key).readAsBytesSync());
    });
    try {
      for (final pose in HumanoidPose.values) {
        await tester.runAsync(() => PracticePlate.watch(pose).load());
        expect(PracticePlate.watch(pose).ready, isTrue);
      }
    } finally {
      messenger.setMockMessageHandler('flutter/assets', null);
    }
    for (final pose in HumanoidPose.values) {
      Widget host(double seconds, bool playing, bool reduced, {double expansion=.78}) => MaterialApp(
        home: Center(child: SizedBox.fromSize(size: size, child: GuidedBlockEnergyBall(
          pose: pose, preferences: const VisualPracticePreferences(),
          elapsedSeconds: seconds, durationSeconds: 1200, playing: playing,
          reducedMotion: reduced, transparentBackground: false,
          cyclePositionMs: EnergyBallCycle.expandStartMs +
              (expansion * (EnergyBallCycle.retainStartMs - EnergyBallCycle.expandStartMs)).round(),
        ))),
      );
      Future<Uint8List> pixels() async {
        final painter = tester.widget<CustomPaint>(find.byKey(const Key('guided-energy-ball-canvas'))).painter!;
        return (await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          painter.paint(ui.Canvas(recorder), size);
          final picture = recorder.endRecording();
          final image = await picture.toImage(size.width.toInt(), size.height.toInt());
          final bytes = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();picture.dispose();
          return bytes;
        }))!;
      }
      await tester.pumpWidget(host(18, true, false)); await tester.pump();
      final first = await pixels();
      await tester.pumpWidget(host(18.15, true, false));
      await tester.pump(const Duration(milliseconds: 75));
      final moving = await pixels();
      await tester.pump(const Duration(milliseconds: 75));
      final later = await pixels();
      expect(moving, isNot(orderedEquals(first)));
      expect(later, isNot(orderedEquals(moving)));
      await tester.pumpWidget(host(18.15, false, false)); await tester.pump();
      final paused = await pixels();
      await tester.pump(const Duration(milliseconds: 250));
      expect(await pixels(), orderedEquals(paused));
      await tester.pumpWidget(host(80, false, false)); await tester.pump();
      expect(await pixels(), isNot(orderedEquals(paused)));
      await tester.pumpWidget(host(18.15, false, false)); await tester.pump();
      expect(await pixels(), orderedEquals(paused));
      await tester.pumpWidget(host(18.15, true, true)); await tester.pump();
      final reduced = await pixels();
      await tester.pumpWidget(host(80, true, true)); await tester.pump();
      expect(await pixels(), orderedEquals(reduced));
      await tester.pumpWidget(host(18.15, false, false, expansion: 1)); await tester.pump();
      expect(await pixels(), isNot(orderedEquals(paused)));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('actual lightweight REBAL overlay follows contiguous time but snaps active seeks in all poses', (tester) async {
    const size = Size(240,240);
    for(final pose in HumanoidPose.values) {
      Widget host(double seconds,bool playing,bool reduced) => MaterialApp(home:Center(
        child:SizedBox.fromSize(size:size,child:GuidedBlockRebal(
          preferences:RebalChoices(scene:EnergySceneSettings(pose:pose)),
          elapsedSeconds:seconds,playing:playing,reducedMotion:reduced,
          transparentBackground:true,overlayOnly:true,
        )),
      ));
      Future<Uint8List> pixels() async {
        final painter = tester.widget<CustomPaint>(find.descendant(
          of:find.byType(GuidedBlockRebal),matching:find.byType(CustomPaint),
        )).painter!;
        return (await tester.runAsync(() async {
          final recorder=ui.PictureRecorder();
          painter.paint(ui.Canvas(recorder),size);
          final picture=recorder.endRecording();
          final image=await picture.toImage(size.width.toInt(),size.height.toInt());
          final bytes=(await image.toByteData())!.buffer.asUint8List();
          image.dispose();picture.dispose();return bytes;
        }))!;
      }
      await tester.pumpWidget(host(10,true,false)); await tester.pump();
      final first=await pixels();
      await tester.pumpWidget(host(10.15,true,false));
      await tester.pump(const Duration(milliseconds:75));
      final moving=await pixels();
      await tester.pump(const Duration(milliseconds:75));
      final next=await pixels();
      expect(moving,isNot(orderedEquals(first)));
      expect(next,isNot(orderedEquals(moving)));
      // Discontinuous seek while playing must not sweep through intervening
      // field states. Compare immediately against the exact paused target.
      await tester.pumpWidget(host(64,true,false)); await tester.pump();
      final seek=await pixels();
      await tester.pumpWidget(host(64,false,false)); await tester.pump();
      expect(await pixels(),orderedEquals(seek));
      await tester.pump(const Duration(milliseconds:300));
      expect(await pixels(),orderedEquals(seek));
      await tester.pumpWidget(host(64,true,false)); await tester.pump();
      await tester.pumpWidget(host(10,true,false)); await tester.pump();
      expect(await pixels(),orderedEquals(first));
      await tester.pumpWidget(host(10,true,true)); await tester.pump();
      final reduced=await pixels();
      await tester.pumpWidget(host(64,true,true)); await tester.pump();
      expect(await pixels(),orderedEquals(reduced));
      await tester.pumpWidget(const SizedBox());
    }
  });

}
