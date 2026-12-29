// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'lightweight_art.dart';
import 'visual_energy_scene_settings.dart';

const _turn = math.pi * 2;
const _ivory = Color(0xfffff6db);
const _honey = Color(0xffffbd65);
const _mint = Color(0xff70ffcf);
const _aqua = Color(0xff69eaff);
const _pink = Color(0xffff9fdd);
const _violet = Color(0xffa698ff);
const _navy = Color(0xff061230);
const _seated = PracticePose(HumanoidPose.seated);
const _resting = PracticePose(HumanoidPose.supine);

/// Four symbolic animations for typed preparation blocks. These illustrations
/// follow elapsed block time and make no assumptions about spoken cue times.
/// No audio, timer, mutable phase or random state is owned by this painter.
class PreparationArtPainter extends CustomPainter {
  PreparationArtPainter({
    required this.slot,
    required this.seconds,
    required this.duration,
    required this.reduced,
    required this.transparent,
    this.recordingPhase,
  }) : super(
         repaint: supports(slot)
             ? PracticePlate.watch(
                 slot == 'part.relaxation'
                     ? HumanoidPose.supine
                     : HumanoidPose.seated,
               )
             : null,
       );

  static bool supports(String slot) => const {
    'part.body-comfort',
    'part.relaxation',
    'part.resonant-tuning',
    'part.focus-ten',
  }.contains(slot);

  final String slot;
  final double seconds, duration;
  final bool reduced, transparent;
  // A null phase is the explicitly illustrative user-authored block. An
  // actual recording phase never falls back to an invented moving sweep.
  final String? recordingPhase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !size.isFinite || !supports(slot)) return;
    final total = duration.isFinite && duration > 0 ? duration : 60.0;
    final t = reduced
        ? 0.0
        : seconds.isFinite
        ? seconds.clamp(0.0, total)
        : 0.0;
    final progress = reduced ? .5 : t / total;
    final hue = switch (slot) {
      'part.body-comfort' => _honey,
      'part.relaxation' => _mint,
      'part.resonant-tuning' => _aqua,
      _ => _violet,
    };
    canvas.save();
    try {
      canvas.clipRect(Offset.zero & size);
      if (!transparent) practiceSky(canvas, size, hue, detailed: true);
      final unit = size.shortestSide / 1000;
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(unit);
      final stage = _Stage(canvas, t, size / unit);
      if (transparent) {
        // Leave the edges transparent, with an ink wash behind the moving
        // light. This legibility layer also follows a long reclining pose.
        final resting = slot == 'part.relaxation';
        final half = resting
            ? math.min(size.longestSide / unit * .51, 1065.0)
            : 623.0;
        canvas.save();
        if (resting && size.width >= size.height) canvas.rotate(-math.pi / 2);
        final radius = resting ? 460.0 : 619.0;
        canvas.scale(1, half / radius);
        canvas.drawCircle(
          Offset.zero,
          radius,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              radius,
              [
                _navy.withValues(alpha: .62),
                _navy.withValues(alpha: .52),
                _navy.withValues(alpha: 0),
              ],
              [0, .61, 1],
            ),
        );
        canvas.restore();
      }
      switch (slot) {
        case 'part.body-comfort':
          final settle = reduced ? 1.0 : _ease(t / math.min(total * .45, 8.0));
          stage.settle(settle);
        case 'part.relaxation':
          if (recordingPhase == null) {
            stage.unwind(progress);
          } else {
            stage.relaxationArea(recordingPhase!);
          }
        case 'part.resonant-tuning':
          stage.resonate();
        case 'part.focus-ten':
          stage.threshold(_ease(progress));
      }
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PreparationArtPainter old) =>
      old.slot != slot ||
      old.transparent != transparent ||
      old.reduced != reduced ||
      old.recordingPhase != recordingPhase ||
      !reduced && (old.duration != duration || old.seconds != seconds);
}

double _ease(double fraction) {
  final v = fraction.clamp(0.0, 1.0);
  return v * v * (3 - 2 * v);
}

Paint _line(Color color, double opacity, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..color = color.withValues(alpha: opacity);

/// Draw in a 1000-unit square with its origin at the center. Longer edges
/// extend the sky, reflected light and acoustic waves, never the body.
class _Stage {
  _Stage(this.c, this.t, this.size);
  final Canvas c;
  final double t;
  final Size size;

  // A gentle asymmetric swell. It's an illustration, not a breathing timer.
  double get swell {
    final u = (t / 10.8) % 1;
    return _ease(u < .42 ? u / .42 : (1 - u) / .58);
  }

  void glow(
    Offset at,
    double r,
    Color color,
    double intensity, {
    double aspect = 1,
  }) {
    if (intensity <= 0 || r <= 0) return;
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(1, aspect);
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        r,
        [
          color.withValues(alpha: intensity),
          color.withValues(alpha: intensity * .35),
          color.withValues(alpha: 0),
        ],
        [0, .46, 1],
      );
    c.drawCircle(Offset.zero, r, paint);
    c.restore();
  }

  void spark(Offset at, double r, Color color, double opacity) {
    glow(at, r * 7, color, .65 * opacity);
    c.drawCircle(
      at,
      r * 1.6,
      Paint()..color = color.withValues(alpha: .45 * opacity),
    );
    c.drawCircle(at, r, Paint()..color = _ivory.withValues(alpha: opacity));
  }

  /// Deliberate rise and fall in local illumination with no scaling of the
  /// underlying artwork. The same transform locates the heart and throat.
  void seated(double height, double top, Color hue) {
    c.save();
    c.translate(0, top);
    c.scale(height / 1000);
    poseLight(c, _seated, hue);
    _seated.draw(c);
    c.restore();
  }

  void seatRings(double floor, Color color, double outflow) {
    final at = Offset(0, floor);
    glow(at, 446, color, .31, aspect: .23);
    for (var i = 0; i < 3; i++) {
      final u = (outflow + i / 3) % 1;
      final r = 155 + 310 * u;
      c.drawOval(
        Rect.fromCenter(center: at, width: r * 2, height: r * .33),
        _line(color, .38 * math.sin(math.pi * u), 2),
      );
    }
  }

  /// The figure settles toward a flower which gathers under it. Projected
  /// front and back petals meet at one center, with the ankles between them.
  void settle(double ease) {
    const height = 645.0;
    final top = -401.0 + 86 * ease;
    final floor = 318.0 + 10 * ease;
    final pulse = swell;
    final heart = Offset(0, top + _seated.centers[3] * height / 1000);
    final breath = heart + Offset(0, 49 * (1 - pulse));
    final halo = Offset(0, top + 90);
    glow(halo, 335, _honey, .26 + .13 * pulse);
    glow(halo, 185, _pink, .2);
    for (var i = 0; i < 2; i++) {
      final r = 125.0 + i * 15 + 19 * pulse;
      c.drawCircle(halo, r, _line(_ivory, .54 - i * .25, 1.55));
    }
    seatRings(floor, _honey, t / 13);
    _petals(floor, ease, front: false);
    seated(height, top, _honey);
    _petals(floor, ease, front: true);
    glow(breath, 72 + 52 * pulse, _honey, .53 + .24 * pulse);
    spark(breath, 5 + 5 * pulse, _ivory, .97);
    // A small, expanding arc on each side follows the luminous breath.
    for (final side in [-1, 1]) {
      for (var i = 0; i < 3; i++) {
        final x = side * (48.0 + i * 19 + 23 * pulse);
        final path = Path()
          ..moveTo(side * 8, breath.dy + 33)
          ..quadraticBezierTo(x, breath.dy + 31, x, breath.dy - 7)
          ..quadraticBezierTo(
            x * .97,
            breath.dy - 45,
            side * 10,
            breath.dy - 53,
          );
        c.drawPath(path, _line(_ivory, (.6 - .15 * i) * (.6 + .4 * pulse), 2));
      }
    }
    _motes(_honey, floor, true);
  }

  void _petals(double floor, double ease, {required bool front}) {
    final count = front ? 7 : 8;
    for (var i = 0; i < count; i++) {
      // Work from the outside in, yielding a consistent petal overlap.
      final position = i.isEven ? i ~/ 2 : count - 1 - i ~/ 2;
      final angle = (position + .5) * math.pi / count;
      final x = math.cos(angle) * (335 + 102 * ease);
      final depth = math.sin(angle);
      final dy = front ? -74 + 62 * depth : -182 - 106 * depth + 23 * ease;
      final at = Offset(x, floor + dy);
      final base = Offset(0, floor + 66);
      final length = (at - base).distance;
      final along = (at - base) / length;
      final spread =
          Offset(-along.dy, along.dx) *
          (front ? 52 + 17 * depth : 66 + 29 * depth);
      final bend = Offset(0, front ? 32 - 24 * depth : 65 - 27 * depth);
      final mid = Offset.lerp(base, at, .42)! + bend;
      final low = base + along * (length * .25) + bend;
      final high = at - along * (length * .27) + bend * .6;
      final ctrA = low - spread;
      final ctrB = high - spread * .56;
      final ctrC = high + spread * .56;
      final ctrD = low + spread;
      final path = Path()
        ..moveTo(base.dx, base.dy)
        ..cubicTo(ctrA.dx, ctrA.dy, ctrB.dx, ctrB.dy, at.dx, at.dy)
        ..cubicTo(ctrC.dx, ctrC.dy, ctrD.dx, ctrD.dy, base.dx, base.dy);
      final shade = front ? _honey : Color.lerp(_pink, _honey, .52)!;
      final paint = Paint()
        ..shader = ui.Gradient.linear(
          at,
          base,
          [
            _ivory.withValues(alpha: front ? .76 : .56),
            shade.withValues(alpha: front ? .34 : .25),
            _pink.withValues(alpha: front ? .38 : .17),
          ],
          [0, .47, 1],
        );
      c.drawPath(path, paint);
      c.drawPath(path, _line(_ivory, front ? .58 : .42, 1.7));
      final vein = Path()
        ..moveTo(x, at.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, base.dx, base.dy);
      c.drawPath(vein, _line(_honey, .51, 1.3));
      spark(at, front ? 2.5 : 3.2, _honey, .76);
    }
  }

  void _motes(Color color, double ground, bool descending) {
    final p = Paint();
    for (int i = 1; i <= 48; i++) {
      final side = i.isOdd ? -1 : 1;
      final u = (i * .61803 + t / (16 + (i % 5))) % 1;
      final x = side * (162 + i * 187 % 274 + 37 * math.sin(u * _turn + i));
      final y = ground - 785 * (descending ? 1 - u : u);
      final alpha = .82 * math.sin(math.pi * u);
      p.color = (i % 3 == 0 ? _ivory : color).withValues(alpha: alpha);
      c.drawCircle(Offset(x, y), i % 4 + 1.1, p);
    }
  }

  /// A verified caption describes one body-region group. Dwell at that
  /// group instead of interpolating between body regions. Overview/unknown
  /// phases have a neutral whole-body wash, not an invented highlight.
  void relaxationArea(String phase) {
    final horizontal = size.width >= size.height;
    final length = math.min(size.longestSide * .87, 1810.0);
    c.save();
    try {
      if (horizontal) c.rotate(-math.pi / 2);
      c.scale(length / 1000);
      c.translate(0, -500);
      final pulse = swell;
      glow(const Offset(0, 490), 216, _aqua, .24, aspect: 2.5);
      final targets = switch (phase) {
        'relax-face' => const [(Offset(0, 70), 65.0, 1.0)],
        'relax-jaw-neck' => const [(Offset(0, 138), 55.0, 1.0)],
        'relax-shoulders' => const [(Offset(0, 190), 125.0, .39)],
        'relax-arms' => const [
          (Offset(-125, 363), 44.0, 3.7),
          (Offset(125, 363), 44.0, 3.7),
        ],
        'relax-chest' => const [(Offset(0, 238), 94.0, .69)],
        'relax-abdomen-back' => const [(Offset(0, 368), 90.0, 1.1)],
        'relax-hips-thighs' => const [(Offset(0, 565), 101.0, 1.8)],
        'relax-lower-legs-feet' => const [(Offset(0, 839), 100.0, 1.7)],
        _ => const <(Offset, double, double)>[],
      };
      _resting.draw(c);
      if (targets.isEmpty) {
        glow(const Offset(0, 490), 154, _mint, .22 + .12 * pulse, aspect: 3.2);
      }
      for (final (at, radius, aspect) in targets) {
        glow(at, radius, _mint, .51 + .16 * pulse, aspect: aspect);
        glow(at, radius * .67, _ivory, .27, aspect: aspect);
      }
    } finally {
      c.restore();
    }
  }

  /// A soft wash travels from head through the shoulders, palms, hips,
  /// knees and feet. Resting art uses the longest axis of the viewport.
  void unwind(double progress) {
    final horizontal = size.width >= size.height;
    final length = math.min(size.longestSide * .87, 1810.0);
    c.save();
    if (horizontal) c.rotate(-math.pi / 2);
    c.scale(length / 1000);
    c.translate(0, -500);
    final breath = swell;
    // Unequal segments dwell at the face and trunk and then ease to the toes.
    const landmarks = [
      47.0,
      120.0,
      192.0,
      257.0,
      329.0,
      386.0,
      464.0,
      560.0,
      719.0,
      862.0,
      958.0,
    ];
    final p = progress * (landmarks.length - 1);
    final segment = math.min(landmarks.length - 2, p.floor());
    final f = p - segment;
    final depth = ui.lerpDouble(landmarks[segment], landmarks[segment + 1], f)!;
    final reach = 196 + 12 * breath;
    glow(const Offset(0, 490), reach + 50, _aqua, .26, aspect: 2.5);
    glow(const Offset(0, 65), 138, _mint, .42, aspect: .76);
    glow(const Offset(0, 490), 114, _navy, .50, aspect: 4.35);
    for (var i = 0; i < 3; i++) {
      final r = reach + i * 21;
      final ring = Rect.fromCenter(
        center: const Offset(0, 495),
        width: r * 2,
        height: 1008 + i * 23.0,
      );
      c.drawOval(ring, _line(_mint, .28 - i * .07, 1.15));
    }
    // First draw the far arcs behind the body, then the near arcs over it.
    void waves(bool front) {
      for (var i = 0; i < 5; i++) {
        final d = depth + (i - 2) * 14;
        final opening = 7 * math.cos(t * .6 + i * .4);
        final rect = Rect.fromCenter(
          center: Offset(0, d),
          width: reach * 2,
          height: 61 + opening,
        );
        final alpha = .7 - (i - 2).abs() * .27;
        final ink = _line(i == 2 ? _ivory : _mint, alpha, i == 2 ? 2.3 : 1.25);
        c.drawArc(rect, front ? 0 : math.pi, math.pi, false, ink);
      }
    }

    waves(false);
    _resting.draw(c);
    glow(Offset(0, depth - 52), reach + 50, _mint, .28, aspect: .67);
    glow(Offset(0, depth), reach + 43, _mint, .58, aspect: .38);
    glow(Offset(0, depth), reach, _ivory, .36, aspect: .22);
    waves(true);
    for (final side in [-1, 1]) {
      spark(Offset(reach * side, depth), 3.6, _mint, .96);
      // Warm points trace both sides of the face, arms and legs.
      const width = [
        23.0,
        29.0,
        84.0,
        95.0,
        108.0,
        122.0,
        131.0,
        143.0,
        48.0,
        57.0,
        70.0,
      ];
      for (var i = 0; i < landmarks.length; i++) {
        final dist = (landmarks[i] - depth).abs();
        if (dist > 145) continue;
        final strength = _ease(1 - dist / 145);
        spark(Offset(side * width[i], landmarks[i]), 5, _honey, strength);
      }
    }
    glow(_resting.at(3), 40 + 24 * breath, _mint, .49);
    c.restore();
  }

  /// Concentric sound fronts and opposed harmonics emerge at the throat.
  /// Motion is an abstract illustration independent of microphone input.
  void resonate() {
    const height = 626.0, top = -280.0;
    final y = top + _seated.centers[4] * height / 1000;
    final throat = Offset(0, y);
    final heart = Offset(0, top + _seated.centers[3] * height / 1000);
    final pulse = swell;
    final source = Offset.lerp(heart, throat, _ease(1 - pulse))!;
    glow(throat, 434, _violet, .33);
    final extent = size.width * .55;
    for (var i = 0; i < 5; i++) {
      final u = (t / 15 + i / 5) % 1;
      final r = 51 + 425 * u;
      final alpha = math.pow(math.sin(math.pi * u), 1.6).toDouble();
      final tint = Color.lerp(_aqua, _pink, u)!;
      c.drawCircle(throat, r, _line(tint, alpha * .17, 10));
      c.drawCircle(throat, r, _line(tint, alpha * .76, 2));
    }
    seatRings(332, _aqua, t / 10);
    seated(height, top, _aqua);
    for (final side in [-1, 1]) {
      for (var strand = 0; strand < 6; strand++) {
        final path = Path()..moveTo(0, y);
        final shape = strand / 5;
        final color = Color.lerp(_aqua, _pink, shape)!;
        for (var i = 1; i <= 75; i++) {
          final u = i / 75;
          final dx = extent * u;
          final phase = dx * .023 - t * 1.19 + shape * 2.6;
          final window = math.sin(math.pi * u);
          final amp = (57.0 + 57 * (1 - pulse)) * window;
          final dy =
              amp *
              (math.sin(phase) * .67 + math.sin(phase * 2.0 + shape) * .34);
          path.lineTo(side * dx, y + dy);
        }
        if (strand == 0 || strand == 5) c.drawPath(path, _line(color, .19, 13));
        c.drawPath(path, _line(color, .69 + shape * .23, 2.1));
      }
    }
    glow(source, 106, _aqua, .54);
    spark(source, 7.7, _ivory, .97);
    spark(throat, 8.7, _aqua, .9);
    _motes(_aqua, 340, false);
  }

  /// A portal recedes gently as the light settles between the hands.
  void threshold(double progress) {
    const height = 480.0, top = -184.0;
    final heart = Offset(0, top + _seated.centers[3] * height / 1000);
    const horizon = Offset(0, 126);
    final pulse = swell;
    glow(horizon, 468, _violet, .48);
    glow(horizon, 397, _aqua, .31);
    glow(horizon, size.width * .6, _aqua, .63, aspect: 32 / (size.width * .6));
    final sweep = Paint()
      ..shader = ui.Gradient.linear(
        Offset(-size.width / 2, 0),
        Offset(size.width / 2, 0),
        [_aqua.withValues(alpha: 0), _ivory, _aqua.withValues(alpha: 0)],
        [0, .5, 1],
      );
    c.drawRect(
      Rect.fromCenter(center: horizon, width: size.width, height: 2.1),
      sweep,
    );
    for (var i = 0; i < 7; i++) {
      final u = (i / 7 + t / 58) % 1;
      final glowFactor = math.sin(math.pi * u);
      final width = 97 + 411 * u * u;
      final arch = Path()
        ..moveTo(-width, horizon.dy)
        ..lineTo(-width, horizon.dy - width * .76)
        ..arcTo(
          Rect.fromCircle(
            center: Offset(0, horizon.dy - width * .76),
            radius: width,
          ),
          math.pi,
          math.pi,
          false,
        )
        ..lineTo(width, horizon.dy);
      c.drawPath(arch, _line(_violet, .12 * glowFactor, 11));
      c.drawPath(
        arch,
        _line(Color.lerp(_aqua, _pink, u)!, glowFactor * .68, 1.85),
      );
    }
    final light = Offset(0, -321 + 32 * progress);
    glow(light, 170, _ivory, .46);
    glow(light, 39, _honey, .64, aspect: 3.95);
    for (var i = 0; i < 2; i++) {
      c.drawCircle(
        light,
        50 + 14 * i + 9 * pulse,
        _line(_ivory, .82 - i * .27, 1.85),
      );
    }
    spark(light, 17 + 6 * progress, _ivory, .98);
    for (var i = 0; i < 30; i++) {
      final u = (i / 30 + t / 51) % 1;
      final strip = Offset((i * 157 % 253 - 126) * u, horizon.dy + u * u * 351);
      c.drawOval(
        Rect.fromCenter(center: strip, width: 31 + 87 * u, height: 1.8 + 4 * u),
        Paint()..color = _aqua.withValues(alpha: .42 * math.sin(math.pi * u)),
      );
    }
    seatRings(290, _violet, t / 18);
    _motes(_violet, 311, false);
    seated(height, top, _violet);
    glow(heart, 62 + 39 * progress, _honey, .43 + .23 * progress);
    spark(heart, 5 + 5 * progress, _ivory, .96);
    final sweepHeight = (heart.dy - light.dy);
    final beam = Paint()
      ..shader = ui.Gradient.linear(
        light,
        heart,
        [
          _ivory.withValues(alpha: .8),
          _honey.withValues(alpha: .24),
          _ivory.withValues(alpha: .74),
        ],
        [0, .55, 1],
      );
    c.drawRect(Rect.fromLTWH(-1.2, light.dy, 2.4, sweepHeight), beam);
    for (var i = 0; i < 3; i++) {
      final u = (i / 3 + t / 16) % 1;
      spark(
        Offset.lerp(light, heart, u)!,
        3.7,
        _ivory,
        .8 * math.sin(math.pi * u),
      );
    }
  }
}
