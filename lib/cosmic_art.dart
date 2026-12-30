// SPDX-License-Identifier: Apache-2.0
// Artwork and geometry for the offline Guided Visualization skies. All motion
// is sampled from the caller's transport. Nothing here schedules an audio cue.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _tau = 2 * math.pi;
const _sky = Color(0xff05081a);
const _ice = Color(0xffa9cfff);
const _warm = Color(0xffffd5a3);
const _blue = Color(0xff659dff);
const _lavender = Color(0xffc79dff);

/// Original procedurally rendered color fields. Each sky decodes on demand
/// and stays fixed in size across rotation, seeking and transport updates.
/// No paths or asset names come from user or recording data.
class _Plate extends ChangeNotifier {
  _Plate(this.name, this.seed);
  final int seed;
  late final field = _Field(seed);
  final String name;
  ui.Image? image;
  Future<bool>? _task;
  static final _skies = {
    'stars': _Plate('stars', 7331),
    'nebula': _Plate('nebula', 3017),
    'lightTunnel': _Plate('lightTunnel', 9135),
  };
  static _Plate forScene(String scene) => _skies[scene] ?? _skies['stars']!;
  Future<bool> load() => _task ??= _decode();
  Future<bool> _decode() async {
    ui.Codec? codec;
    try {
      final bytes = await rootBundle.load('assets/labs/cosmos/$name.webp');
      codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        targetWidth: 1152,
        allowUpscaling: false,
      );
      image = (await codec.getNextFrame()).image;
    } catch (_) {
      // Keep depth, stars and the procedural light source on a cold or
      // unsupported decoder. Do not retry on every animation frame.
      return false;
    } finally {
      codec?.dispose();
    }
    notifyListeners();
    return true;
  }
}

/// Seeded geometry is shared by all views and both screen orientations.
/// The point clouds are batched. Only foreground stars use individual shading.
class _Dust {
  _Dust(math.Random random, int count, this.size, this.color)
    : points = Float32List.fromList(
        List.generate(count * 2, (_) => random.nextDouble() * 1.34 - .67),
      );
  final Float32List points;
  final double size;
  final Color color;
}

class _Star {
  _Star(math.Random random)
    : x = random.nextDouble() * 1.06 - .53,
      y = random.nextDouble() * 1.06 - .53,
      initial = random.nextDouble(),
      rate = .8 + random.nextDouble() * .35,
      intensity = random.nextDouble(),
      hue = const [_ice, _warm, _lavender, _blue, _ice][random.nextInt(5)];
  late final color = Color.lerp(hue, Colors.white, .33)!;
  final double x, y, initial, rate, intensity;
  final Color hue;
}

class _Field {
  _Field(int seed) {
    final random = math.Random(seed);
    dust = [
      _Dust(random, 1330, .85, const Color(0x889bbdff)),
      _Dust(random, 440, 1.16, const Color(0x8ff0d3b3)),
      _Dust(random, 220, 1.40, const Color(0xadccf0ff)),
    ];
    stars = List.generate(385, (_) => _Star(random), growable: false);
  }
  late final List<_Dust> dust;
  late final List<_Star> stars;
}

// Share a normalized tapered flare across bright stars at every depth.
final _diffraction = Path()
  ..moveTo(0, -7)
  ..lineTo(.40, -.40)
  ..lineTo(11, 0)
  ..lineTo(.40, .40)
  ..lineTo(0, 7)
  ..lineTo(-.40, .40)
  ..lineTo(-11, 0)
  ..lineTo(-.40, -.40)
  ..close();

/// The ambient selection is independent of recording metadata. Automatic
/// and unknown choices use the galaxy sky. Reduced motion is sampled at zero.
class CosmicArtPainter extends CustomPainter {
  CosmicArtPainter(String scene, double time)
    : _plate = _Plate.forScene(scene),
      seconds = time.isFinite && time > 0 ? time : 0,
      super(repaint: _Plate.forScene(scene)) {
    _plate.load();
  }
  final _Plate _plate;
  final double seconds;
  String get scene => _plate.name;
  bool get _tunnel => scene == 'lightTunnel';
  bool get _nebula => scene == 'nebula';

  /// Wait for the texture when recording a specific frame without a widget.
  /// Live views listen for readiness and keep moving during decode.
  static Future<bool> prepare(String scene) => _Plate.forScene(scene).load();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !size.isFinite) return;
    final bounds = Offset.zero & size;
    final long = size.longestSide, short = size.shortestSide;
    final scale = (math.sqrt(long * short) / 530).clamp(.70, 2.6);
    final drift = Offset(
      math.sin(seconds * .017),
      math.sin(seconds * .011 - .82),
    );
    final camera = bounds.center + drift * (.029 * short);
    canvas.save();
    try {
      canvas.clipRect(bounds);
      final image = _plate.image;
      if (image == null) {
        _fallback(canvas, bounds, camera);
      } else {
        // Overscan both camera drift and roll, preserving the sky's aspect
        // ratio in portrait, landscape and split-screen.
        final rotation = _tunnel
            ? seconds * .017 % _tau
            : .048 * math.sin(seconds * .011);
        final cs = math.cos(rotation).abs(), sn = math.sin(rotation).abs();
        final edge = _tunnel
            ? math.sqrt(long * long + short * short) + .10 * short
            : long * cs +
                  short * sn +
                  .10 * short +
                  .038 * long * (1 + math.sin(seconds * .009));
        canvas.save();
        canvas.translate(camera.dx, camera.dy);
        canvas.rotate(rotation);
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromCenter(center: Offset.zero, width: edge, height: edge),
          Paint()..filterQuality = FilterQuality.low,
        );
        canvas.restore();
      }
      _distantStars(canvas, size, camera, scale);
      if (_tunnel) _trails(canvas, camera, long, scale);
      _nearStars(canvas, size, camera, scale);
      if (_tunnel) _portal(canvas, camera, short);
      // Restrained falloff at the edges also protects overlay legibility.
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = ui.Gradient.radial(
            bounds.center,
            .54 * math.sqrt(long * long + short * short),
            const [Color(0x16040918), Color(0x18040918), Color(0x7b040918)],
            const [0, .54, 1],
          ),
      );
    } finally {
      canvas.restore();
    }
  }

  void _fallback(Canvas canvas, Rect bounds, Offset camera) {
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.radial(
          camera,
          bounds.longestSide * .74,
          [
            _tunnel ? const Color(0xffcef0ff) : const Color(0xff203664),
            _nebula ? const Color(0xff712d62) : const Color(0xff173167),
            _sky,
          ],
          const [0, .24, 1],
        ),
    );
    _glow(
      canvas,
      camera + Offset(-.24 * bounds.width, -.16 * bounds.height),
      bounds.shortestSide * .53,
      const Color(0xff5499eb),
      .42,
    );
    _glow(
      canvas,
      camera + Offset(.20 * bounds.width, .20 * bounds.height),
      bounds.shortestSide * .54,
      const Color(0xff9446da),
      .39,
    );
  }

  void _distantStars(Canvas c, Size size, Offset center, double scale) {
    // Each plane has its own lateral excursion and depth. Transform whole
    // clouds in three canvas calls instead of issuing thousands of circles.
    final paint = Paint()..strokeCap = StrokeCap.round;
    final long = size.longestSide;
    for (int i = 0; i < _plate.field.dust.length; i++) {
      final dust = _plate.field.dust[i];
      final translation =
          Offset(math.sin(seconds * .021 + i), math.cos(seconds * .014 + i)) *
          (.017 * (i + 1) * long);
      c.save();
      c.translate(center.dx + translation.dx, center.dy + translation.dy);
      if (_tunnel) c.rotate((.004 + .004 * i) * seconds % _tau);
      final s = long * (1 + .04 * math.sin(seconds * .02 + i));
      c.scale(s);
      paint
        ..strokeWidth = dust.size * scale / s
        ..color = dust.color;
      c.drawRawPoints(ui.PointMode.points, dust.points, paint);
      c.restore();
    }
  }

  // Soft arcs follow the spiral out from the vanishing point. No texture
  // scroll, clipping mask, offscreen buffer or separate animation clock.
  void _trails(Canvas canvas, Offset center, double long, double scale) {
    final ink = Paint()..strokeCap = StrokeCap.round;
    for (final s in _plate.field.stars.take(194)) {
      final t = (s.initial + seconds * .047 * s.rate) % 1;
      final progress = t * t;
      final r = long * (.026 + .76 * progress);
      final angle = s.x * _tau + seconds * .017 + .71 * t;
      final d = Offset(math.cos(angle), math.sin(angle));
      final end = center + d * r;
      final tail =
          Offset(d.dx - .34 * d.dy, d.dy + .34 * d.dx) *
          r *
          (.013 + .13 * s.intensity * t);
      final opacity = .71 * math.sin(math.pi * t) * (.24 + .76 * s.intensity);
      ink
        ..color = s.color.withValues(alpha: opacity)
        ..strokeWidth = scale * (.48 + .63 * s.intensity);
      canvas.drawLine(end, end - tail, ink);
      if (s.intensity > .64) {
        ink.color = Colors.white.withValues(alpha: opacity);
        canvas.drawCircle(end, scale * (.63 + .68 * t), ink);
      }
    }
  }

  void _nearStars(Canvas c, Size size, Offset center, double scale) {
    final bounds = (Offset.zero & size).inflate(30 * scale);
    final speed = _tunnel
        ? .031
        : _nebula
        ? .006
        : .009;
    final base = size.shortestSide;
    final drift =
        Offset(math.sin(seconds * .026), math.cos(seconds * .019)) *
        (base * .015);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final star in _plate.field.stars) {
      // A pinhole projection. Each new star fades in at the far plane,
      // travels toward the camera, then leaves before the depth wraps.
      final progress = (star.initial + seconds * speed * star.rate) % 1;
      final z = 1.03 - .91 * progress;
      final ray =
          (Offset(star.x * size.width, star.y * size.height) + drift) / z;
      final p = center + ray;
      if (!bounds.contains(p)) continue;
      final fade = math.min(1.0, math.min(progress * 8, (1 - progress) * 9));
      final alpha =
          fade * (.88 + .10 * math.sin(_tau * star.initial + .31 * seconds));
      final r =
          scale * (.52 + star.intensity * star.intensity * .97) / math.sqrt(z);
      final strong = star.intensity > .86;
      if (strong) {
        _glow(c, p, r * 11, star.hue, .55 * alpha);
        _glow(c, p, r * 3.7, star.hue, .78 * alpha);
        if (star.intensity > (_tunnel ? .981 : .956))
          _rays(c, p, r, star.hue, alpha);
      }
      if (_tunnel) {
        final delta = ray * (.022 * progress / z);
        if (delta.distanceSquared > 1) {
          paint
            ..color = star.hue.withValues(alpha: .33 * alpha)
            ..strokeWidth = scale * .8;
          c.drawLine(p, p - delta, paint);
        }
      }
      paint.color = (strong ? Colors.white : star.color).withValues(
        alpha: alpha * (.65 + .35 * star.intensity),
      );
      c.drawCircle(p, r, paint);
    }
  }

  void _portal(Canvas c, Offset center, double short) {
    _glow(c, center, short * .128, const Color(0xffffe9bf), .58);
    _rays(c, center, short * .0048, const Color(0xfff9efff), .92);
    // Near-lens light is constrained to the same vanishing point as the
    // approaching particles. Its intensity changes over tens of seconds.
    final radius = short * (.125 + .015 * math.sin(seconds * .127));
    c.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          const [
            Color(0x00cdefff),
            Color(0x13faffff),
            Color(0x0acdefff),
            Color(0x00cdefff),
          ],
          const [0, .87, .89, 1],
        ),
    );
  }

  void _rays(Canvas c, Offset p, double r, Color light, double alpha) {
    final color = Color.lerp(
      light,
      Colors.white,
      .57,
    )!.withValues(alpha: .79 * alpha);
    final brush = Paint()..color = color;
    c.save();
    c.translate(p.dx, p.dy);
    c.scale(r);
    c.drawPath(_diffraction, brush);
    c.restore();
  }

  void _glow(Canvas c, Offset p, double r, Color hue, double brightness) {
    c.drawCircle(
      p,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          p,
          r,
          [
            hue.withValues(alpha: brightness),
            hue.withValues(alpha: brightness * .42),
            hue.withValues(alpha: brightness * .10),
            hue.withValues(alpha: 0),
          ],
          const [0, .15, .46, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant CosmicArtPainter oldDelegate) =>
      _plate != oldDelegate._plate || seconds != oldDelegate.seconds;
}
