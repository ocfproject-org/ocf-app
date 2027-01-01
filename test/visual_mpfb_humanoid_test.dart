// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/mpfb_humanoid_model.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';

const _centers = [
  'root',
  'sacral',
  'solarPlexus',
  'heart',
  'throat',
  'thirdEye',
  'crown',
];
void _point(EnergyPoint value, List<dynamic> expected) {
  expect(value.x, closeTo((expected[0] as num).toDouble(), 1e-10));
  expect(value.y, closeTo((expected[1] as num).toDouble(), 1e-10));
  expect(value.z, closeTo((expected[2] as num).toDouble(), 1e-10));
}

void main() {
  final source = File('docs/third-party/mpfb-humanoid/receipt.json');
  final receipt = jsonDecode(source.readAsStringSync()) as Map<String, dynamic>;
  final model = mpfbEnergyHumanoid;
  test('bundled model equals all three pinned CC0 compressed mesh hashes and budgets', () {
    expect(
      sha256.convert(source.readAsBytesSync()).toString(),
      'd1a88acac0a0b21ac1aa806662a1ef468b5541591cd6f4780ace0d77be6aedbb',
    );
    expect(
      receipt['asset_source'],
      contains('30c159e4632ce72a6c0c6ec9650987cf432608cc'),
    );
    expect(receipt['license'], 'CC0-1.0');
    expect(EnergySceneRenderer().model.id, model.id);
    expect(model.supineMesh, isNot(model.standingMesh));
    final hashes = <String>{
      for (final pose in HumanoidPose.values)
        sha256.convert(base64Decode(model.mesh(pose))).toString(),
    };
    expect(hashes.length, 3);
    for (final pose in HumanoidPose.values) {
      final row = receipt['poses'][pose.name];
      final data = base64Decode(model.mesh(pose));
      expect(sha256.convert(data).toString(), row['sha256']);
      final raw = Uint8List.fromList(zlib.decode(data));
      final buf = ByteData.sublistView(raw);
      final verts = buf.getUint32(0, Endian.little),
          faces = buf.getUint32(4, Endian.little);
      expect(verts, row['vertices']);
      expect(faces, row['triangles']);
      expect(raw.length, 8 + verts * 9 + faces * 6);
      expect(verts, lessThan(20001));
      expect(faces, lessThan(50001));
    }
  });
  test('all three exact surface and BodyMap anchors match their own pose, no double rotation', () {
    for (final pose in HumanoidPose.values) {
      final row = receipt['poses'][pose.name], a = row['anchors'];
      for (var i = 0; i < 7; i++) {
        _point(
          model.anchor(i, pose).transform(pose),
          a[_centers[i]]['position'] as List<dynamic>,
        );
      }
      _point(
        model.feet(pose).transform(pose),
        a['rebal']['return_center'] as List<dynamic>,
      );
      final map = model.bodyMap(pose);
      expect(map.length, 20);
      for (final entry in map.entries) {
        _point(
          entry.value.transform(pose),
          a['livingBodyMap'][entry.key] as List<dynamic>,
        );
      }
      final lo = model.minBound(pose), hi = model.maxBound(pose);
      // Body-local bound corners map to the original world-space range.
      final corners = [
        for (final x in [lo.x, hi.x])
          for (final y in [lo.y, hi.y])
            for (final z in [lo.z, hi.z]) EnergyPoint(x, y, z).transform(pose),
      ];
      for (final axis in [0, 1, 2]) {
        final values = corners.map((p) => [p.x, p.y, p.z][axis]).toList()
          ..sort();
        expect(values.first, closeTo(row['bounds_min'][axis] as num, 1e-10));
        expect(values.last, closeTo(row['bounds_max'][axis] as num, 1e-10));
      }
    }
  });
  test(
    'continuous field exact crown and return plus all internal central seeds',
    () {
      for (final pose in HumanoidPose.values) {
        final crown = model.anchor(6, pose), feet = model.feet(pose);
        _point(toroidalPoint(0, 0, pose, 1, false, model: model), [
          crown.x,
          crown.y,
          crown.z,
        ]);
        _point(toroidalPoint(.86, 0, pose, 1, false, model: model), [
          feet.x,
          feet.y,
          feet.z,
        ]);
        final row = receipt['poses'][pose.name];
        for (final center in _centers.take(6)) {
          final raw = row['anchors'][center]['internal_position'] as List;
          final world = EnergyPoint(
            (raw[0] as num).toDouble(),
            (raw[1] as num).toDouble(),
            (raw[2] as num).toDouble(),
          );
          final local = model.storedToBodyLocal(world, pose);
          final t = (local.z - feet.z) / (crown.z - feet.z);
          _point(toroidalPoint(.86 + .14 * t, 0, pose, 1, true, model: model), [
            local.x,
            local.y,
            local.z,
          ]);
        }
      }
    },
  );
}
