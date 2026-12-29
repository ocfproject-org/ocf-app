// SPDX-License-Identifier: Apache-2.0
// Low-power art shared by the self-paced and guided Labs routes.
// The figure is stationary. Fields, light and labels are separate layers.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'visual_energy_scene_settings.dart';

const _tau = math.pi * 2;
const _ice = Color(0xffdef8ff);
const _gold = Color(0xffffd896);

/// Only decode a posture when a live painter asks for it. The three plates
/// together use less than 6 MiB of RGBA pixels, with no per-frame decode.
class PracticePlate extends ChangeNotifier {
  PracticePlate._(this.pose);
  final HumanoidPose pose;
  ui.Image? _image;
  Future<void>? _loading;
  static final _plates = {
    for (final pose in HumanoidPose.values) pose: PracticePlate._(pose),
  };

  static PracticePlate watch(HumanoidPose pose) {
    final plate = _plates[pose]!;
    plate.load();
    return plate;
  }

  Future<void> load() => _loading ??= _decode();
  bool get ready => _image != null;
  Future<void> _decode() async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load('assets/labs/poses/${pose.name}.webp');
      codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetHeight: pose == HumanoidPose.supine ? null : 896,
        targetWidth: pose == HumanoidPose.supine ? 896 : null,
        allowUpscaling: false,
      );
      _image = (await codec.getNextFrame()).image;
    } catch (_) {
      // The local vector figure remains available on an unavailable codec.
      return;
    } finally {
      codec?.dispose();
    }
    notifyListeners();
  }
}

/// Coordinates are measured on each separate cutout in thousandths of
/// its long side. Local Y runs from crown to feet in every posture.
class PracticePose {
  const PracticePose(this.pose);
  final HumanoidPose pose;
  bool get seated => pose == HumanoidPose.seated;
  bool get horizontal => pose == HumanoidPose.supine;
  List<double> get centers => switch (pose) {
    HumanoidPose.seated => const [838, 698, 562, 427, 275, 87, 6],
    HumanoidPose.standing => const [492, 408, 327, 237, 152, 49, 4],
    HumanoidPose.supine => const [464, 390, 309, 230, 157, 56, 12],
  };
  double get feet => seated
      ? 975
      : horizontal
      ? 963
      : 978;
  double get centerX => horizontal ? -1 : 0;
  Offset at(int i) => Offset(centerX, centers[i]);
  double get coverage => seated ? .73 : .79;

  double length(
    Size size, {
    bool field = false,
    double extent = 1,
    bool ball = false,
  }) {
    final unit = size.shortestSide;
    if (ball) return unit * .46;
    final long = horizontal ? size.width : size.height;
    final across = horizontal ? size.height : size.width;
    if (field) {
      final wide = (extent - 1).clamp(0.0, 1.0);
      return math.min(
        long * (.66 - .062 * wide),
        across * ((seated ? .622 : .79) - .104 * wide),
      );
    }
    return math.min(long * coverage, across * (seated ? .92 : 1.60));
  }

  void place(Canvas c, Size size, double length, {bool caption = false}) {
    c.translate(size.width / 2, size.height * (caption ? .475 : .5));
    if (horizontal) c.rotate(-math.pi / 2);
    c.scale(length / 1000);
    c.translate(0, -500);
  }

  void draw(Canvas c) {
    final image = PracticePlate._plates[pose]!._image;
    if (image == null) {
      _silhouette(c);
      return;
    }
    c.save();
    if (horizontal) c.rotate(math.pi / 2);
    final dest = horizontal
        ? Rect.fromLTWH(0, -1000 / 6, 1000, 1000 / 3)
        : seated
        ? const Rect.fromLTWH(-500, 0, 1000, 1000)
        : const Rect.fromLTWH(-250, 0, 500, 1000);
    c.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dest,
      Paint()..filterQuality = FilterQuality.low,
    );
    c.restore();
  }

  // Filled, shaded contours during the first decode or if a bitmap fails.
  // The silhouette shares the same anchor coordinates and silhouette bounds.
  void _silhouette(Canvas c) {
    final shape = Path();
    if (seated) {
      shape.moveTo(0, 207);
      shape.cubicTo(96, 254, 34, 277, 162, 329);
      shape.cubicTo(268, 339, 225, 485, 287, 584);
      shape.cubicTo(313, 656, 406, 701, 434, 791);
      shape.cubicTo(370, 827, 325, 752, 270, 724);
      shape.cubicTo(188, 668, 198, 614, 165, 535);
      shape.cubicTo(117, 652, 136, 685, 184, 791);
      shape.cubicTo(291, 777, 385, 722, 440, 789);
      shape.cubicTo(521, 922, 298, 946, 148, 973);
      shape.lineTo(0, 980);
    } else {
      shape.moveTo(0, 95);
      shape.cubicTo(50, 105, 3, 148, 96, 177);
      shape.cubicTo(152, 187, 121, 309, 145, 363);
      shape.cubicTo(156, 413, 178, 526, 166, 583);
      shape.cubicTo(128, 616, 153, 519, 113, 418);
      shape.lineTo(84, 311);
      shape.cubicTo(52, 385, 116, 432, 96, 578);
      shape.cubicTo(66, 736, 105, 750, 69, 921);
      shape.cubicTo(63, 965, 122, 990, 37, 979);
      shape.cubicTo(20, 948, 7, 727, 0, 504);
    }
    shape.close();
    final r = seated ? 92.0 : 49.0;
    final head = Rect.fromCenter(
      center: Offset(0, seated ? 126 : 68),
      width: 2 * r,
      height: r * 2.49,
    );
    final ink = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        Offset(seated ? 270 : 161, 0),
        const [Color(0xff152856), Color(0xff385691), Color(0xff92cfe8)],
        [0, .74, 1],
      );
    for (var i = 0; i < 2; i++) {
      c.drawPath(shape, ink);
      c.drawPath(shape, _stroke(_ice, .42, 2));
      c.scale(-1, 1);
    }
    c.drawOval(
      head,
      Paint()
        ..shader = ui.Gradient.radial(
          head.centerLeft,
          r * 2.2,
          const [Color(0xffaacdec), Color(0xff4e659e), Color(0xff243662)],
          [0, .5, 1],
        ),
    );
    c.drawOval(head, _stroke(_ice, .52, 2));
    if (seated) {
      final fold = Path()
        ..moveTo(-354, 801)
        ..cubicTo(-170, 836, -38, 965, 226, 953);
      c.drawPath(fold, _stroke(_ice, .40, 3));
    }
  }
}

Paint _stroke(Color color, double alpha, double width) => Paint()
  ..color = color.withValues(alpha: alpha)
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = width;

void _mist(Canvas c, Offset at, double radius, Color hue, double opacity) {
  if (radius <= 0 || opacity <= 0) return;
  c.drawCircle(
    at,
    radius,
    Paint()
      ..shader = ui.Gradient.radial(
        at,
        radius,
        [
          hue.withValues(alpha: opacity),
          hue.withValues(alpha: opacity * .36),
          hue.withValues(alpha: 0),
        ],
        [0, .42, 1],
      ),
  );
}

void practiceSky(Canvas c, Size size, Color hue, {bool detailed = false}) {
  final rect = Offset.zero & size;
  final center = size.center(Offset.zero);
  final u = size.shortestSide;
  c.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.radial(
        center,
        u * .73,
        const [Color(0xff203465), Color(0xff0b1d38), Color(0xff040b19)],
        [0, .65, 1],
      ),
  );
  _mist(c, center - Offset(u * .18, u * .16), u * .52, hue, .09);
  _mist(
    c,
    center + Offset(u * .19, u * .13),
    u * .44,
    const Color(0xff806cf2),
    .105,
  );
  final star = Paint();
  for (int i = 0; i < (detailed ? 86 : 40); i++) {
    final x = ((i * 367 + 71) % 997) / 997,
        y = ((i * i * 101 + i * 53 + 43) % 991) / 991;
    final point = Offset(size.width * x, size.height * y);
    final focus = i % 13 == 0;
    final a = focus ? .62 : .14 + .035 * (i % 7);
    star.color = (i % 4 == 0 ? _gold : _ice).withValues(alpha: a);
    c.drawCircle(point, math.max(.38, u * (focus ? .002 : .0012)), star);
    if (focus) _mist(c, point, u * .013, hue, .22);
  }
}

void poseLight(Canvas c, PracticePose pose, Color hue) {
  final feet = Offset(0, pose.feet);
  _mist(c, const Offset(0, 205), pose.seated ? 440 : 285, hue, .10);
  if (!pose.horizontal) {
    c.save();
    c.translate(feet.dx, feet.dy);
    c.scale(1, .12);
    _mist(
      c,
      Offset.zero,
      pose.seated ? 535 : 240,
      const Color(0xff67cdec),
      .34,
    );
    c.restore();
  }
}

/// Projection of a closed meridian in pose space. Exterior goes down, inner
/// return goes up. The handedness changes winding only. Positive depth faces
/// the viewer, so a strand can pass behind the figure without crossing it.
(Offset, double) practiceOrbit(
  PracticePose pose,
  double fraction,
  double longitude,
  double extent,
  bool clockwise,
) {
  final t = fraction % 1;
  final start = pose.centers.last, end = pose.feet;
  if (t >= .84) return (Offset(0, end + (start - end) * (t - .84) / .16), 1);
  final p = t / .84, a = p * math.pi;
  final expansion = (extent - 1).clamp(0.0, 1.0);
  final radius = (pose.seated ? 702.0 : 524.0) + expansion * 137;
  final bend = (clockwise ? 1 : -1) * (p - .5) * 1.91;
  final angle = longitude + bend;
  final spread = radius * math.pow(math.max(0.0, math.sin(a)), .78).toDouble();
  final depth = math.cos(angle);
  final y =
      start +
      (end - start) * (.5 - .5 * math.cos(a)) -
      (248 + 58 * expansion) * math.sin(2 * a);
  return (Offset(spread * math.sin(angle), y + .127 * depth * spread), depth);
}

class _Strokes {
  _Strokes(PracticePose pose, this.n, double extent, bool clockwise) {
    for (int i = 0; i < n; i++) {
      final angle = _tau * i / n;
      var pen = practiceOrbit(pose, 0, angle, extent, clockwise).$1;
      Path? current;
      for (int j = 1; j <= 64; j++) {
        final sample = practiceOrbit(
          pose,
          .84 * j / 64,
          angle,
          extent,
          clockwise,
        );
        final path = sample.$2 > 0 ? front : back;
        if (current != path) path.moveTo(pen.dx, pen.dy);
        pen = sample.$1;
        path.lineTo(pen.dx, pen.dy);
        current = path;
      }
    }
  }
  final int n;
  final Path front = Path(), back = Path();
}

// Bounded normalized geometry, independent of screen size and animation time.
final _cache = <(HumanoidPose, int, double, bool), _Strokes>{};
void circulation(
  Canvas c,
  PracticePose pose,
  Color hue,
  double phase,
  double extent,
  bool clockwise,
  bool ribbons,
  bool detailed, {
  required bool front,
}) {
  final n = ribbons ? (detailed ? 18 : 12) : (detailed ? 26 : 16);
  final key = (pose.pose, n, extent, clockwise);
  if (_cache.length >= 6 && !_cache.containsKey(key))
    _cache.remove(_cache.keys.first);
  final group = _cache.putIfAbsent(
    key,
    () => _Strokes(pose, n, extent, clockwise),
  );
  final path = front ? group.front : group.back;
  final blue = Color.lerp(hue, const Color(0xff739bfd), .3)!;
  final white = Color.lerp(hue, _ice, .42)!;
  final tinted = _stroke(hue, 1, ribbons ? 3.8 : 2.2)
    ..shader = ui.Gradient.linear(
      const Offset(0, -98),
      const Offset(0, 1100),
      [
        white.withValues(alpha: .92),
        hue.withValues(alpha: front ? .52 : .34),
        blue.withValues(alpha: front ? .25 : .23),
        hue.withValues(alpha: front ? .50 : .33),
        white.withValues(alpha: .79),
      ],
      [0, .21, .5, .83, 1],
    );
  c.drawPath(path, _stroke(hue, front ? .058 : .088, ribbons ? 23 : 9));
  c.drawPath(path, tinted);
  for (int i = 0; i < n; i++) {
    final theta = i * _tau / n;
    final t = (phase + .381966 * i) % 1;
    if (t >= .84) continue;
    final s = practiceOrbit(pose, t, theta, extent, clockwise);
    if ((s.$2 > 0) != front) continue;
    final point = s.$1;
    final trail = Path()..moveTo(point.dx, point.dy);
    var tail = point;
    for (int k = 1; k <= (detailed ? 9 : 5); k++) {
      final prev = t - k * .006;
      if (prev <= 0) break;
      final other = practiceOrbit(pose, prev, theta, extent, clockwise);
      if ((other.$2 > 0) != front) break;
      tail = other.$1;
      trail.lineTo(tail.dx, tail.dy);
    }
    if ((tail - point).distanceSquared > 1) {
      c.drawPath(
        trail,
        _stroke(hue, 1, ribbons ? 5 : 3)
          ..shader = ui.Gradient.linear(point, tail, [
            white.withValues(alpha: .92),
            hue.withValues(alpha: 0),
          ]),
      );
    }
    _mist(c, point, front ? 35 : 24, hue, front ? .60 : .4);
    c.drawCircle(point, front ? 7 : 5, Paint()..color = white);
  }
  if (!front) return;
  final top = pose.at(6), foot = Offset(0, pose.feet);
  c.drawLine(top, foot, _stroke(hue, .21, 3));
  for (final point in [top, foot]) {
    _mist(c, point, 83, hue, .75);
    c.drawCircle(point, 9, Paint()..color = white);
  }
  for (int i = 0; i < 2; i++) {
    final point = Offset.lerp(foot, top, (phase * 3 + i * .5) % 1)!;
    _mist(c, point, 35, hue, .56);
    c.drawCircle(point, 6, Paint()..color = white);
  }
}

/// A single bounded rosette around the selection keeps every other landmark
/// readable, including when all seven have the same user-selected color.
void practiceJewel(
  Canvas c,
  Offset point,
  double radius,
  Color hue,
  double power,
  bool active,
  double phase,
  double softness,
  double twist, {
  bool detailed = true,
}) {
  if (power <= 0 || radius <= 0) return;
  final strength = power.clamp(0.0, 1.0);
  final r = radius * (active ? 1 + .03 * math.sin(_tau * phase) : 1);
  c.save();
  c.translate(point.dx, point.dy);
  c.scale(r);
  final light = Color.lerp(hue, Colors.white, .69)!;
  final shadow = Color.lerp(hue, const Color(0xff071629), .56)!;
  _mist(
    c,
    Offset.zero,
    active ? 3.45 + softness : 2.9,
    hue,
    strength * (active ? .82 : .56),
  );
  if (active) {
    c.save();
    c.rotate(_tau * phase);
    final spokes = twist > 1.55
        ? 12
        : twist > 1.15
        ? 6
        : 8;
    final reach = twist > 1.55 ? 2.05 : 1.84;
    final petal = Path()
      ..moveTo(0, -.83)
      ..cubicTo(.28, -1.04, .40, -1.45, 0, -reach)
      ..cubicTo(-.4, -1.45, -.28, -1.04, 0, -.83);
    final petalInk = _stroke(light, .77 * strength, .047);
    final wash = Paint()..color = hue.withValues(alpha: .14 * strength);
    for (int i = 0; i < spokes; i++) {
      if (detailed) c.drawPath(petal, wash);
      if (twist > 1.55) {
        c.drawLine(const Offset(0, -1.18), Offset(0, -reach), petalInk);
      } else {
        c.drawPath(petal, petalInk);
      }
      c.rotate(_tau / spokes);
    }
    c.drawCircle(Offset.zero, 2.04, _stroke(light, .40 * strength, .036));
    if (detailed) {
      for (int i = 0; i < 4; i++) {
        c.drawCircle(
          const Offset(0, 2.04),
          .10,
          Paint()..color = _gold.withValues(alpha: strength),
        );
        c.rotate(math.pi / 2);
      }
    }
    c.restore();
  }
  c.drawCircle(
    Offset.zero,
    1.10,
    Paint()..color = shadow.withValues(alpha: .88 * strength),
  );
  final fill = Paint()
    ..shader = ui.Gradient.radial(
      const Offset(-.16, -.16),
      1.20,
      [
        Colors.white.withValues(alpha: strength),
        light.withValues(alpha: strength),
        hue.withValues(alpha: strength * (.99 - .24 * softness)),
        shadow.withValues(alpha: strength),
      ],
      [0, .21, .72, 1],
    );
  c.drawCircle(Offset.zero, 1, fill);
  c.drawCircle(
    Offset.zero,
    1.03,
    _stroke(light, strength * .87, active ? .065 : .09),
  );
  c.restore();
}

/// The same extent contract as the 3D renderer. At the first completed
/// around-body stage (.78), even the conservative plate rectangle corners
/// are enclosed. The final enlargement is visibly larger for every size.
({Offset center, double radius, Offset heart, double length}) practiceBallEnvelope(
  Size size, HumanoidPose posture, double extent, double fullRadius,
) {
  final pose = PracticePose(posture);
  final unit = size.shortestSide, center = Offset.zero & size;
  final length = pose.length(size, ball: true);
  final heartOffset = (pose.centers[3] / 1000 - .5) * length;
  final heart = center.center + (pose.horizontal
      ? Offset(heartOffset, 0) : Offset(0, heartOffset));
  final p = extent.clamp(0.0, 1.0);
  final first = (p / .78).clamp(0.0, 1.0);
  final halfAcross = pose.seated ? .5 : pose.horizontal ? 1 / 6 : .25;
  final bodyRadius = length * math.sqrt(.25 + halfAcross * halfAcross) * 1.10;
  final maxRadius = math.max(unit * fullRadius, bodyRadius * 1.16);
  final radius = p <= .78
      ? unit * .019 + first * (bodyRadius - unit * .019)
      : bodyRadius + (p - .78) / .22 * (maxRadius - bodyRadius);
  return (center: Offset.lerp(heart, center.center, first)!, radius: radius,
    heart: heart, length: length);
}

/// The same spherical envelope is used in guided and manual Energy Ball.
/// The art stays fixed as the light grows from, and returns to, the heart.
void practiceSphere(
  Canvas c,
  Size size, {
  required Color hue,
  required double expansion,
  required double turn,
  required double density,
  required double fullRadius,
  required bool withdrawn,
  required bool transparent,
  required bool visible,
  HumanoidPose posture = HumanoidPose.seated,
}) {
  if (size.isEmpty) return;
  final rect = Offset.zero & size;
  c.save();
  try {
    c.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(18)));
    if (!transparent)
      practiceSky(c, size, visible ? hue : _ice, detailed: true);
    if (!visible) return;
    final pose = PracticePose(posture);
    final p = expansion.clamp(0.0, 1.0);
    final envelope = practiceBallEnvelope(size, posture, p, fullRadius);
    final unit = size.shortestSide, length = envelope.length;
    final heart = envelope.heart, at = envelope.center, r = envelope.radius;
    final intensity = (.54 + .46 * density).clamp(0.0, 1.0);
    final light = Color.lerp(hue, Colors.white, .55)!;
    if (p > 0) _mist(c, at, r * 1.16, hue, .27 * intensity);
    c.save();
    pose.place(c, size, length);
    poseLight(c, pose, hue);
    pose.draw(c);
    c.restore();
    if (p > 0) {
      final shell = Rect.fromCircle(center: at, radius: r);
      c.drawCircle(
        at,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            at,
            r,
            [
              hue.withValues(alpha: .018 * intensity),
              hue.withValues(alpha: .065 * intensity),
              hue.withValues(alpha: .20 * intensity),
              hue.withValues(alpha: .53 * intensity),
              light.withValues(alpha: .82 * intensity),
            ],
            [0, .62, .86, .977, 1],
          ),
      );
      c.drawCircle(
        at,
        r,
        _stroke(light, .95 * intensity, math.max(.8, r * .010)),
      );
      c.drawCircle(
        at,
        r * 1.036,
        _stroke(hue, .24 * intensity, math.max(.55, r * .004)),
      );
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(turn * _tau);
      for (int i = 0; i < 4; i++) {
        final arc = Rect.fromCircle(
          center: Offset.zero,
          radius: r * (.945 + .013 * (i % 2)),
        );
        c.drawArc(
          arc,
          .25,
          1.08,
          false,
          _stroke(light, .65 * intensity, math.max(.75, r * .006)),
        );
        final spot = Offset(r * .974 * math.cos(.1), r * .974 * math.sin(.1));
        _mist(c, spot, r * .17, hue, .59 * intensity);
        c.drawCircle(spot, r * .012, Paint()..color = light);
        c.rotate(math.pi / 2);
      }
      c.restore();
      c.save();
      c.clipPath(Path()..addOval(shell));
      for (int i = 0; i < 5; i++) {
        final a = turn * _tau + i * _tau / 5;
        final k = r * math.sin(a);
        final curve = Path()
          ..moveTo(at.dx - k * .62, at.dy - r)
          ..cubicTo(
            at.dx + k * 1.3,
            at.dy - r * .36,
            at.dx + k * 1.3,
            at.dy + r * .54,
            at.dx - k * .64,
            at.dy + r,
          );
        c.drawPath(curve, _stroke(light, .125 * intensity * p, r * .008));
      }
      c.restore();
    }
    if (!withdrawn) {
      _mist(c, heart, unit * (.096 - .04 * p), hue, .96);
      c.drawCircle(heart, unit * (.018 - .010 * p), Paint()..color = light);
      c.drawCircle(heart, unit * .007, Paint()..color = Colors.white);
    }
  } finally {
    c.restore();
  }
}
