// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/mpfb_humanoid_model.dart';
import 'package:ocf_preview/opal_mesh_data.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';

const _digests = {
  HumanoidPose.seated:
      'bc784d654f6b8700aab5011794025e9c1040575e449d8881eec2b5582cb4e812',
  HumanoidPose.standing:
      '06b57fb217eb4de3c89e4b367261f79a7bab8a5c26335db31c5c5d0f19666bc0',
  HumanoidPose.supine:
      '3228ace9093d141162269098e251c11619f4e39994d345a7f9f7ee1550561fd6',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Opal uses bounded color meshes and a single transform for all landmarks',
    () {
      const model = opalEnergyHumanoid;
      expect(EnergySceneRenderer().detailedModel, same(model));
      expect(
        EnergySceneRenderer(model: mpfbEnergyHumanoid).detailedModel,
        same(mpfbEnergyHumanoid),
      );
      for (final pose in HumanoidPose.values) {
        final packed = base64Decode(model.mesh(pose));
        expect(sha256.convert(packed).toString(), _digests[pose]);
        final data = ByteData.sublistView(
          Uint8List.fromList(zlib.decode(packed)),
        );
        final vertices = data.getUint32(0, Endian.little);
        final faces = data.getUint32(4, Endian.little);
        expect(vertices, inInclusiveRange(10000, 15000));
        expect(faces, inInclusiveRange(20000, 30000));
        expect(data.lengthInBytes, 8 + 9 * vertices + 6 * faces);
        expect(model.bodyMap(pose), isNotEmpty);
        final lo = model.minBound(pose), hi = model.maxBound(pose);
        // The heel return is an independent marked landmark. In the lying
        // mesh the tip of the extended foot is 26.3 mm beyond this point.
        final heel = switch (pose) {
          HumanoidPose.seated => -.4875,
          HumanoidPose.standing => -.882,
          HumanoidPose.supine => -.9065,
        };
        expect(model.feet(pose).z, closeTo(heel, .000001));
        expect(heel - lo.z, inInclusiveRange(0, .027));
        expect(hi.z, closeTo(model.anchor(6, pose).z, .02));
        var last = model.feet(pose).z;
        for (int i = 0; i < 7; i++) {
          final a = model.anchor(i, pose);
          expect(a.z, greaterThan(last));
          expect(a.x, closeTo(0, .0001));
          last = a.z;
        }
        for (final clockwise in [false, true]) {
          final lower = toroidalPoint(
            .86,
            .27,
            pose,
            1,
            clockwise,
            model: model,
          );
          final upper = toroidalPoint(0, .27, pose, 1, clockwise, model: model);
          expect(lower.z, closeTo(model.feet(pose).z, .0001));
          expect(upper.z, closeTo(model.anchor(6, pose).z, .0001));
        }
      }
    },
  );

  testWidgets(
    'detailed surfaces, surrounding field and replay are deterministic',
    (tester) async {
      const size = Size.square(640);
      final renderer = EnergySceneRenderer();
      addTearDown(renderer.dispose);
      final output = Platform.environment['OCF_OPAL_CAPTURE_DIR'];
      await tester.runAsync(() async {
        Future<String> frame(HumanoidPose pose, double time, bool field) async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final initial = canvas.getSaveCount();
          renderer.paint(
            canvas,
            size,
            settings: EnergySceneSettings(
              pose: pose,
              quality: SceneQuality.high,
            ),
            phase: time,
            field: field,
            fieldColor: const Color(0xff89efdf),
            clockwise: false,
            extent: 1,
            vortices: field
                ? const []
                : [
                    for (var i = 0; i < 7; i++)
                      EnergyVortex(
                        index: i,
                        color: chakraSpectrum[i],
                        label: '',
                        active: i == 3,
                      ),
                  ],
          );
          expect(canvas.getSaveCount(), initial);
          final pic = recorder.endRecording();
          final image = await pic.toImage(640, 640);
          try {
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            expect(bytes.length, greaterThan(15000));
            if (output != null && time == .32)
              await File(
                '$output/' +
                    pose.name +
                    (field ? '-field' : '-centers') +
                    '.png',
              ).writeAsBytes(bytes);
            return sha256.convert(bytes).toString();
          } finally {
            image.dispose();
            pic.dispose();
          }
        }

        final all = <String>{};
        for (final pose in HumanoidPose.values) {
          all.add(await frame(pose, .32, false));
          final first = await frame(pose, .32, true);
          expect(await frame(pose, .63, true), isNot(first));
          expect(await frame(pose, .32, true), first);
          all.add(first);
        }
        expect(all.length, 6);
      });
    },
  );
}
