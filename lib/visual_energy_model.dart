// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;

import 'visual_energy_scene_settings.dart';

/// Body-local coordinates. x: right; y: front; z: headward. The supine
/// transform rotates every body, field, and anchor together, not just a bitmap.
class EnergyPoint {
  const EnergyPoint(this.x, this.y, this.z);
  final double x, y, z;
  EnergyPoint operator +(EnergyPoint p) =>
      EnergyPoint(x + p.x, y + p.y, z + p.z);
  EnergyPoint operator *(double d) => EnergyPoint(x * d, y * d, z * d);
  double dot(EnergyPoint p) => x * p.x + y * p.y + z * p.z;
  EnergyPoint get normalized {
    final norm = math.sqrt(dot(this));
    return norm < 1e-9 ? this : this * (1 / norm);
  }

  EnergyPoint transform(HumanoidPose pose) =>
      pose == HumanoidPose.supine ? EnergyPoint(x, -z, y) : this;

  /// Undo the local-to-world supine rotation for pre-posed asset data.
  EnergyPoint fromSupineWorld() => EnergyPoint(x, z, -y);
}

/// Immutable, versioned, bundled model geometry and conceptual pose anchors.
/// An admitted replacement can supply the same compact mesh format without
/// changing state, cue IDs, animation math or renderer. Native code and external
/// file paths are not accepted by this type through script inputs.
class EnergyHumanoidModel {
  const EnergyHumanoidModel({
    required this.id,
    required this.standingMesh,
    required this.seatedMesh,
    required this.standingAnchors,
    required this.seatedAnchors,
    required this.standingFeet,
    required this.seatedFeet,
    this.lowerBound = const EnergyPoint(-.64, -.16, -1.15),
    this.upperBound = const EnergyPoint(.64, .51, 1.04),
    this.seatedLowerBound,
    this.seatedUpperBound,
    this.supineMesh,
    this.supineWorldAnchors,
    this.supineWorldFeet,
    this.supineWorldLowerBound,
    this.supineWorldUpperBound,
    this.standingBodyMap = const {},
    this.seatedBodyMap = const {},
    this.supineWorldBodyMap = const {},
    this.standingInnerSeeds = const [],
    this.seatedInnerSeeds = const [],
    this.supineWorldInnerSeeds = const [],
  }) : assert(
         supineMesh == null ||
             (supineWorldAnchors != null &&
                 supineWorldFeet != null &&
                 supineWorldLowerBound != null &&
                 supineWorldUpperBound != null),
       );
  final String id, standingMesh, seatedMesh;
  final List<EnergyPoint> standingAnchors, seatedAnchors;
  final EnergyPoint standingFeet, seatedFeet, lowerBound, upperBound;
  final EnergyPoint? seatedLowerBound, seatedUpperBound;

  /// Dedicated supine asset stores world-space, already posed mesh data.
  /// Position and normal decoder converts it once to body-local coordinates.
  /// All public geometry helpers and field math remain body-local, then the
  /// renderer applies its one supine transform. This prevents double rotation.
  final String? supineMesh;
  final List<EnergyPoint>? supineWorldAnchors;
  final EnergyPoint? supineWorldFeet,
      supineWorldLowerBound,
      supineWorldUpperBound;
  final List<EnergyPoint> standingInnerSeeds,
      seatedInnerSeeds,
      supineWorldInnerSeeds;
  final Map<String, EnergyPoint> standingBodyMap,
      seatedBodyMap,
      supineWorldBodyMap;
  bool hasDedicatedSupine(HumanoidPose pose) =>
      pose == HumanoidPose.supine && supineMesh != null;
  String mesh(HumanoidPose pose) => switch (pose) {
    HumanoidPose.standing => standingMesh,
    HumanoidPose.seated => seatedMesh,
    HumanoidPose.supine => supineMesh ?? standingMesh,
  };
  EnergyPoint storedToBodyLocal(EnergyPoint point, HumanoidPose pose) =>
      hasDedicatedSupine(pose) ? point.fromSupineWorld() : point;
  EnergyPoint anchor(int index, HumanoidPose pose) {
    if (hasDedicatedSupine(pose))
      return supineWorldAnchors![index].fromSupineWorld();
    return (pose == HumanoidPose.seated
        ? seatedAnchors
        : standingAnchors)[index];
  }

  EnergyPoint feet(HumanoidPose pose) {
    if (hasDedicatedSupine(pose)) return supineWorldFeet!.fromSupineWorld();
    return pose == HumanoidPose.seated ? seatedFeet : standingFeet;
  }

  EnergyPoint minBound(HumanoidPose pose) {
    if (hasDedicatedSupine(pose)) {
      final lo = supineWorldLowerBound!, hi = supineWorldUpperBound!;
      return EnergyPoint(lo.x, lo.z, -hi.y);
    }
    return pose == HumanoidPose.seated
        ? seatedLowerBound ?? lowerBound
        : lowerBound;
  }

  EnergyPoint maxBound(HumanoidPose pose) {
    if (hasDedicatedSupine(pose)) {
      final lo = supineWorldLowerBound!, hi = supineWorldUpperBound!;
      return EnergyPoint(hi.x, hi.z, -lo.y);
    }
    return pose == HumanoidPose.seated
        ? seatedUpperBound ?? upperBound
        : upperBound;
  }

  /// Six internal conceptual seeds plus feet/crown provide a continuous
  /// central return route. Seeds are not anatomical or diagnostic claims.
  EnergyPoint innerReturn(HumanoidPose pose, double progress) {
    final feetPoint = feet(pose), crown = anchor(6, pose);
    final seeds = hasDedicatedSupine(pose)
        ? supineWorldInnerSeeds.map((p) => p.fromSupineWorld()).toList()
        : pose == HumanoidPose.seated
        ? seatedInnerSeeds
        : standingInnerSeeds;
    final t = progress.clamp(0.0, 1.0);
    final z = feetPoint.z + (crown.z - feetPoint.z) * t;
    if (seeds.length != 7)
      return EnergyPoint(
        crown.x + (feetPoint.x - crown.x) * math.pow(1 - t, 3),
        crown.y + (feetPoint.y - crown.y) * math.pow(1 - t, 3),
        z,
      );
    EnergyPoint previous = feetPoint;
    for (final next in [...seeds.take(6), crown]) {
      if (z <= next.z || next == crown) {
        final u = ((z - previous.z) / (next.z - previous.z)).clamp(0.0, 1.0);
        final smooth = u * u * (3 - 2 * u);
        return EnergyPoint(
          previous.x + (next.x - previous.x) * smooth,
          previous.y + (next.y - previous.y) * smooth,
          z,
        );
      }
      previous = next;
    }
    return crown;
  }

  Map<String, EnergyPoint> bodyMap(HumanoidPose pose) {
    if (hasDedicatedSupine(pose))
      return {
        for (final entry in supineWorldBodyMap.entries)
          entry.key: entry.value.fromSupineWorld(),
      };
    return pose == HumanoidPose.seated ? seatedBodyMap : standingBodyMap;
  }
}
