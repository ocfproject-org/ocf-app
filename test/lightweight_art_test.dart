// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/lightweight_art.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

Future<String> _pixels(
  void Function(Canvas, Size) draw, {
  bool clear = false,
}) async {
  const size = Size(320, 360);
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  final depth = c.getSaveCount();
  draw(c, size);
  expect(c.getSaveCount(), depth);
  final pic = recorder.endRecording();
  final image = await pic.toImage(320, 360);
  try {
    final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = raw!.buffer.asUint8List();
    expect(bytes.any((b) => b != 0), !clear);
    return sha256.convert(bytes).toString();
  } finally {
    image.dispose();
    pic.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all seven anchors and the return path agree across three poses', () {
    for (final id in HumanoidPose.values) {
      final pose = PracticePose(id);
      expect(pose.centers.length, 7);
      for (var i = 1; i < 7; i++) {
        expect(pose.at(i).dy, lessThan(pose.at(i - 1).dy));
      }
      for (final clockwise in [false, true]) {
        for (final extent in [1.0, 1.5, 2.0]) {
          Offset arc(double t, double longitude) =>
              practiceOrbit(pose, t, longitude, extent, clockwise).$1;
          for (final angle in [0.0, math.pi / 2, math.pi, math.pi * 1.5]) {
            expect(arc(0, angle).dy, closeTo(pose.at(6).dy, .001));
            expect(arc(.84, angle), Offset(0, pose.feet));
            expect(
              arc(.92, angle).dy,
              closeTo((pose.feet + pose.at(6).dy) / 2, .001),
            );
            expect(arc(1, angle), arc(0, angle));
            for (final size in [
              const Size(220, 540),
              const Size(360, 360),
              const Size(640, 245),
            ]) {
              final scale =
                  pose.length(size, field: true, extent: extent) / 1000;
              for (var i = 0; i < 100; i++) {
                final pos = arc(i / 100, angle) - const Offset(0, 500);
                final point =
                    (pose.horizontal ? Offset(pos.dy, -pos.dx) : pos) * scale +
                    Offset(size.width * .5, size.height * .475);
                expect(
                  (Offset.zero & size).contains(point),
                  isTrue,
                  reason: '$id $extent $size $point',
                );
              }
            }
          }
        }
      }
    }
  });
  testWidgets(
    'cold silhouettes, decoded postures, transparency and illustration controls',
    (t) async {
      final renderer = EnergySceneRenderer();
      addTearDown(renderer.dispose);
      await t.runAsync(() async {
        final samples = <String>{};
        for (final pose in HumanoidPose.values) {
          Future<String> capture({
            double phase = .125,
            bool clockwise = false,
            bool field = true,
            bool body = true,
            SceneQuality quality = SceneQuality.simple,
          }) => _pixels(
            (c, s) => renderer.paint(
              c,
              s,
              settings: EnergySceneSettings(pose: pose, quality: quality),
              phase: phase,
              field: field,
              fieldColor: const Color(0xff92edde),
              clockwise: clockwise,
              extent: 1.4,
              vortices: const [],
              showBody: body,
              transparentBackground: true,
            ),
            clear: !field && !body,
          );
          final cold = await capture();
          await renderer.prepare(pose);
          expect(PracticePlate.watch(pose).ready, isTrue);
          final ready = await capture();
          expect(ready, isNot(cold));
          expect(ready, await capture());
          expect(ready, isNot(await capture(phase: .375)));
          expect(ready, isNot(await capture(clockwise: true)));
          expect(ready, isNot(await capture(quality: SceneQuality.auto)));
          expect(ready, isNot(await capture(quality: SceneQuality.high)));
          expect(ready, isNot(await capture(body: false)));
          await capture(field: false, body: false);
          samples.add(ready);
        }
        expect(samples.length, 3);
      });
    },
  );
  testWidgets(
    'sphere grows, clears and withdraws, each box has a distinct hinge sequence',
    (t) async {
      await t.runAsync(() async {
        await PracticePlate.watch(HumanoidPose.seated).load();
        Future<String> ball(
          double p, {
          bool withdrawn = false,
          bool visible = true,
        }) => _pixels(
          (c, s) => practiceSphere(
            c,
            s,
            hue: const Color(0xff99ece0),
            expansion: p,
            turn: .3,
            density: .8,
            fullRadius: .395,
            withdrawn: withdrawn,
            transparent: true,
            visible: visible,
          ),
          clear: !visible,
        );
        expect(
          {
            await ball(0),
            await ball(.5),
            await ball(1),
            await ball(0, withdrawn: true),
            await ball(0, visible: false),
          }.length,
          5,
        );
        final all = <String>{};
        for (final style in BoxStyle.values) {
          for (final stage in [
            BoxStage.ready,
            BoxStage.opened,
            BoxStage.placed,
            BoxStage.away,
          ]) {
            final painter = LightweightBoxPainter(
              BoxChoices(style: style),
              stage,
              AlwaysStoppedAnimation(stage == BoxStage.opened ? .68 : .45),
            );
            all.add(await _pixels(painter.paint));
          }
        }
        expect(all.length, 12);
      });
    },
  );
  testWidgets(
    'guided REBAL wraps after speed scaling and holds still on request',
    (tester) async {
      const settings = EnergySceneSettings(
        quality: SceneQuality.simple,
        speed: .5,
      );
      const prefs = RebalChoices(scene: settings);
      Future<String> at(double seconds, {bool reduced = false}) async {
        await tester.pumpWidget(
          GuidedBlockRebal(
            preferences: prefs,
            elapsedSeconds: seconds,
            playing: false,
            reducedMotion: reduced,
            transparentBackground: true,
            overlayOnly: true,
          ),
        );
        final painter = tester
            .widget<CustomPaint>(find.byType(CustomPaint))
            .painter!;
        return (await tester.runAsync(() => _pixels(painter.paint)))!;
      }

      final start = await at(0);
      expect(await at(12), isNot(start));
      expect(await at(24), start);
      expect(await at(12, reduced: true), start);
    },
  );
}
