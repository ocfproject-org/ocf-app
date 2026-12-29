// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'paths_copy.dart';
import 'paths_model.dart';

const pathsViewType = 'org.ocfproject.ocf.labs/paths';

/// Transient Android inactive focus changes (IME, rotation) are not a true
/// background transition. Preserve the host clock and native view identity.
bool pathsGenuineBackground(AppLifecycleState state) =>
    state == AppLifecycleState.hidden ||
    state == AppLifecycleState.paused ||
    state == AppLifecycleState.detached;

/// The native renderer is data-only. The host supplies an absolute, cumulative
/// visual session clock (or an exact recording clock when verified markers
/// exist); it never starts, stops or seeks audio.
class PathsSurface extends StatefulWidget {
  const PathsSurface({
    super.key,
    required this.map,
    required this.slot,
    required this.seconds,
    required this.running,
    this.forceLightweight = false,
    this.controller,
  });
  final PathsMap map;
  final String slot;
  final double seconds;
  final bool running, forceLightweight;
  final PathsSurfaceController? controller;
  @override
  State<PathsSurface> createState() => _PathsSurfaceState();
}

class PathsSurfaceController {
  Future<void> Function()? _reset;
  Future<void> recenter() async => _reset?.call();
}

class _PathsSurfaceState extends State<PathsSurface>
    with WidgetsBindingObserver {
  MethodChannel? _channel;
  Timer? _poll;
  bool _ready = false,
      _failed = false,
      _sending = false,
      _dirty = true,
      _visible = true,
      _routeVisible = true;
  int _generation = 0, _attempts = 0;
  String? _installedMap, _encodedMap;
  PathsMap? _encodedSource;
  bool? _encodedReduced;
  bool get _fallback =>
      widget.forceLightweight || !Platform.isAndroid || _failed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller?._reset = _recenter;
    _poll = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  @override
  void didUpdateWidget(covariant PathsSurface old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._reset = null;
      widget.controller?._reset = _recenter;
    }
    if (old.map != widget.map ||
        old.slot != widget.slot ||
        old.seconds != widget.seconds ||
        old.running != widget.running) {
      _dirty = true;
      _tick();
    }
  }

  void _created(int id) {
    final ch = MethodChannel('$pathsViewType/$id');
    _channel = ch;
    _generation++;
    _ready = false;
    _installedMap = null;
    _attempts = 0;
    _dirty = true;
    ch.setMethodCallHandler((call) async {
      if (call.method == 'unavailable') _fail();
    });
    _tick();
  }

  void _fail() {
    if (mounted && !_failed) setState(() => _failed = true);
  }

  Future<void> _recenter() async {
    try {
      await _channel?.invokeMethod<bool>('resetCamera');
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !pathsGenuineBackground(state))
      return;
    _visible = state == AppLifecycleState.resumed;
    _dirty = true;
    final ch = _channel;
    if (ch != null) {
      unawaited(
        ch
            .invokeMethod<bool>(_visible ? 'resume' : 'suspend')
            .catchError((_) => false),
      );
    }
    if (_visible) _tick();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dirty = true;
  }

  Future<void> _tick() async {
    if (!mounted || _sending || _fallback) return;
    final ch = _channel;
    if (ch == null) return;
    final route = ModalRoute.of(context)?.isCurrent ?? true;
    _sending = true;
    final generation = _generation;
    try {
      if (route != _routeVisible) {
        _routeVisible = route;
        _dirty = true;
        await ch.invokeMethod<bool>(route ? 'resume' : 'suspend');
      }
      if (!_visible || !route) return;
      if (!_ready) {
        final ready = await ch.invokeMethod<bool>('ready') == true;
        if (!mounted || generation != _generation) return;
        if (!ready) {
          if (++_attempts >= 60) _fail();
          return;
        }
        setState(() => _ready = true);
        _dirty = true;
      }
      // Polling discovers readiness, route changes and pending updates. An
      // unchanged host clock is not another animation frame: the native
      // renderer advances on its own RAF clock between changed snapshots.
      if (!_dirty) return;
      _dirty = false;
      final reduced =
          MediaQuery.disableAnimationsOf(context) || widget.map.reduced;
      if (!identical(_encodedSource, widget.map) ||
          _encodedReduced != reduced ||
          _encodedMap == null) {
        final map = reduced == widget.map.reduced
            ? widget.map
            : widget.map.changed(reduced: reduced);
        _encodedMap = jsonEncode(map.kitJson());
        _encodedSource = widget.map;
        _encodedReduced = reduced;
      }
      final encoded = _encodedMap!;
      if (encoded != _installedMap) {
        if (await ch.invokeMethod<bool>('setMap', encoded) != true)
          throw StateError('Map rejected');
        _installedMap = encoded;
      }
      if (!mounted || generation != _generation) return;
      final running = widget.running && !reduced && _visible && route;
      if (await ch.invokeMethod<bool>('sync', {
            'slot': widget.slot,
            'seconds': widget.seconds.clamp(0.0, 1e7),
            'running': running,
          }) !=
          true)
        throw StateError('Frame rejected');
    } catch (_) {
      _fail();
    } finally {
      _sending = false;
    }
  }

  @override
  void dispose() {
    _generation++;
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.controller?._reset = null;
    _channel?.setMethodCallHandler(null);
    final ch = _channel;
    if (ch != null)
      unawaited(ch.invokeMethod<bool>('pause').catchError((_) => false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_fallback)
      return _StaticPathsFallback(
        recipe: widget.map.view(widget.slot),
        slot: widget.slot,
      );
    return Stack(
      fit: StackFit.expand,
      children: [
        PlatformViewLink(
          key: const Key('paths-live-renderer'),
          viewType: pathsViewType,
          surfaceFactory: (context, controller) => AndroidViewSurface(
            controller: controller as AndroidViewController,
            gestureRecognizers: {
              Factory<OneSequenceGestureRecognizer>(
                () => EagerGestureRecognizer(),
              ),
            },
            hitTestBehavior: PlatformViewHitTestBehavior.opaque,
          ),
          onCreatePlatformView: (params) =>
              PlatformViewsService.initSurfaceAndroidView(
                  id: params.id,
                  viewType: pathsViewType,
                  layoutDirection: TextDirection.ltr,
                  creationParams: <String, Object>{
                    'map': jsonEncode(
                      widget.map
                          .changed(
                            reduced:
                                widget.map.reduced ||
                                MediaQuery.disableAnimationsOf(context),
                          )
                          .kitJson(),
                    ),
                    'slot': widget.slot,
                    'seconds': widget.seconds.clamp(0.0, 1e7),
                  },
                  creationParamsCodec: const StandardMessageCodec(),
                )
                ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
                ..addOnPlatformViewCreatedListener(_created)
                ..create(),
        ),
        if (!_ready)
          IgnorePointer(
            child: Center(
              child: Text(
                pathsCopy(context, 'loading'),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class _StaticPathsFallback extends StatelessWidget {
  const _StaticPathsFallback({required this.recipe, required this.slot});
  final PathsRecipe recipe;
  final String slot;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // A foreground may animate on top. Isolate the still scenery so neither
      // a new timestamp nor an equivalent recipe rebuilds its display list.
      RepaintBoundary(
        child: CustomPaint(
          key: const Key('paths-landscape-art'),
          isComplex: true,
          painter: PathsLandscapePainter(
            recipe.scene,
            _pathLight(recipe, slot),
            recipe.light == 'rainbow',
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .68),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                pathsCopy(context, 'fallback'),
                key: const Key('paths-lightweight'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

// Mirror the authored viewer's focusShade, including unfeatured levels.
// A preparation recipe set to Follow uses its own natural light.
Color? _pathLight(PathsRecipe recipe, String slot) {
  var key = recipe.light;
  if (key == 'follow') {
    final n = pathsFocusSlots.indexOf(slot) + 1;
    if (n == 0) return null;
    const named = {
      1: 'gold',
      3: 'aqua',
      10: 'blue',
      11: 'green',
      12: 'indigo',
      15: 'blue',
      16: 'red',
      17: 'yellow',
      18: 'rose',
      19: 'green',
      20: 'violet',
      21: 'white',
      23: 'aqua',
      25: 'violet',
      27: 'gold',
      34: 'aqua',
      35: 'blue',
      42: 'rose',
      49: 'white',
    };
    key = named[n] ?? pathsColorHex.keys.elementAt(n % pathsColorHex.length);
  }
  final hex = key == 'custom' ? recipe.hex : pathsColorHex[key];
  if (hex == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
  return Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
}

class PathsLandscapePainter extends CustomPainter {
  const PathsLandscapePainter(this.scene, this.light, this.rainbow);
  final PathsScene scene;
  final Color? light;
  final bool rainbow;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    try {
      canvas.clipRect(Offset.zero & size);
      canvas.scale(size.width / 1000, size.height / 1000);
      _Landscape(canvas, size, light, rainbow).draw(scene);
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant PathsLandscapePainter old) =>
      scene != old.scene || light != old.light || rainbow != old.rainbow;
}

/// Original, still vector landscapes. Contours use a 1000-unit design grid.
/// Discs are corrected for aspect ratio. The seed keeps distant details
/// stable through rotation, route changes, seeks and reduced-motion toggles.
class _Landscape {
  _Landscape(this.canvas, Size size, this.tint, this.rainbow)
    : sx = size.shortestSide / size.width,
      sy = size.shortestSide / size.height;
  final Canvas canvas;
  final double sx, sy;
  final Color? tint;
  final bool rainbow;
  final _random = math.Random(3731);
  final _ink = Paint();
  static const _bounds = Rect.fromLTWH(0, 0, 1000, 1000);
  static const _spectrum = [
    Color(0xffff555f),
    Color(0xffff992d),
    Color(0xffffe571),
    Color(0xff47ed98),
    Color(0xff44e8fa),
    Color(0xff526cff),
    Color(0xffc478ff),
  ];

  double _jitter(double range) => (_random.nextDouble() - .5) * range;

  Color _tone(int base, double amount) =>
      tint == null ? Color(base) : Color.lerp(Color(base), tint, amount)!;

  Paint _color(Color color) => _ink
    ..style = PaintingStyle.fill
    ..shader = null
    ..color = color;

  Paint _gradient(Rect rect, List<Color> colors, {bool across = false}) =>
      Paint()
        ..shader = LinearGradient(
          begin: across ? Alignment.centerLeft : Alignment.topCenter,
          end: across ? Alignment.centerRight : Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect);

  void _wash(double y, double bottom, List<Color> colors) {
    final rect = Rect.fromLTRB(0, y, 1000, bottom);
    canvas.drawRect(rect, _gradient(rect, colors));
  }

  void _haze(double x, double y, double radius, Color color) {
    final rect = Rect.fromCircle(center: Offset(x, y), radius: radius);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
            .createShader(rect),
    );
  }

  void _disc(double x, double y, double radius, Color color) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, y),
        width: radius * 2 * sx,
        height: radius * 2 * sy,
      ),
      _color(color),
    );
  }

  void _trace(Path path, Color color, double width) {
    canvas.drawPath(
      path,
      _color(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void draw(PathsScene scene) {
    switch (scene) {
      case PathsScene.beach:
      case PathsScene.surf:
        _shore(scene == PathsScene.beach);
      case PathsScene.forest:
      case PathsScene.meadow:
        _valley(scene == PathsScene.forest);
      case PathsScene.cave:
      case PathsScene.passage:
      case PathsScene.falls:
        _grotto(scene);
      case PathsScene.aurora:
        _lake();
    }
    canvas.drawRect(
      _bounds,
      Paint()
        ..shader = const RadialGradient(
          radius: .78,
          colors: [Color(0x00061023), Color(0x0c061023), Color(0x97061023)],
          stops: [0, .47, 1],
        ).createShader(_bounds),
    );
  }

  // A broken ridgeline with a valley at the center.
  void _ridge(double y, double height, double phase, Color color) {
    final ridge = Path()..moveTo(0, 1000);
    for (var x = 0; x <= 1000; x += 20) {
      final wave =
          .58 * math.cos(x * .006 + phase) +
          .19 * math.sin(x * .018 + phase) +
          .08 * math.cos(x * .047) +
          _jitter(.12);
      ridge.lineTo(x.toDouble(), y - height * wave);
    }
    canvas.drawPath(
      ridge
        ..lineTo(1000, 1000)
        ..close(),
      _color(color),
    );
  }

  void _glints(double x, double y, double depth, Color color) {
    final shards = Path();
    for (var i = 0; i < 66; i++) {
      final d = i / 66;
      final cx = x + _jitter(55 + d * 250);
      final cy = y + depth * d;
      final r = (4 + _jitter(5)) * (1 + d * 4);
      shards.addOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: 2 * r,
          height: 1 + d * 4,
        ),
      );
    }
    canvas.drawPath(shards, _color(color));
  }

  void _shore(bool beach) {
    final sun = beach ? 325.0 : 622.0;
    final light = _tone(0xffffce92, .8);
    _wash(0, 438, [const Color(0xff213658), _tone(0xff8da6c1, .28), light]);
    _haze(sun, 365, 325, light.withValues(alpha: .84));
    _disc(sun, 354, 51, const Color(0xfffff6cd));
    _ridge(428, 49, .4, const Color(0x71506a7f));
    _wash(438, 1000, [
      _tone(0xff557f99, .4),
      _tone(0xff257685, .38),
      _tone(0xff56c1bc, .42),
      const Color(0xffb7d4c8),
    ]);
    _glints(sun, 438, 226, light.withValues(alpha: .65));
    final foam = Path();
    for (var i = 0; i < 7; i++) {
      final y = 468 + i * i * 9.0;
      final curve = Path()..moveTo(0, y);
      for (var x = 0; x <= 1000; x += 8) {
        final lift = (1 + i * 2) * math.sin(x * .013 + i * 2.5);
        curve.lineTo(x.toDouble(), y + lift + _jitter(2 + i * .8));
      }
      _trace(curve, const Color(0x40e4ffff), 1 + i * .75);
      foam.addPath(curve, Offset(0, 2 + i * 1.6));
    }
    _trace(foam, const Color(0x508de7ef), 2);
    final waterline = Path();
    if (beach) {
      waterline
        ..moveTo(952, 429)
        ..cubicTo(730, 494, 488, 453, 609, 592)
        ..cubicTo(793, 751, 217, 610, 65, 1010);
    } else {
      waterline
        ..moveTo(1010, 827)
        ..cubicTo(695, 990, 725, 762, 393, 815)
        ..cubicTo(261, 840, 210, 898, -10, 862);
    }
    final strand = Path.from(waterline)
      ..lineTo(beach ? 1010 : -10, 1010)
      ..lineTo(1010, 1010)
      ..lineTo(1010, 429)
      ..close();
    canvas.drawPath(
      strand,
      _gradient(const Rect.fromLTRB(0, 428, 1000, 1050), [
        const Color(0xffefd9ae),
        const Color(0xffb48f81),
        light,
      ]),
    );
    _trace(waterline, const Color(0x50ddfff1), 29);
    _trace(waterline, const Color(0xe6fffeec), 6);
    _trace(waterline.shift(const Offset(-5, -13)), const Color(0xafd8ffff), 2);
    if (beach) {
      // Dunes recede towards the headland. Wind-bent grasses in the
      // immediate foreground lend scale without obscuring the shoreline.
      final dunes = Path()
        ..moveTo(790, 468)
        ..cubicTo(912, 453, 956, 406, 1000, 391)
        ..lineTo(1000, 530)
        ..quadraticBezierTo(865, 481, 790, 468)
        ..close();
      canvas.drawPath(
        dunes,
        _gradient(dunes.getBounds(), [
          const Color(0xff94a369),
          const Color(0xff405c5a),
        ]),
      );
      final bank = Path()
        ..moveTo(531, 1005)
        ..cubicTo(741, 926, 819, 933, 1000, 766)
        ..lineTo(1000, 1005)
        ..close();
      canvas.drawPath(
        bank,
        _gradient(bank.getBounds(), [
          const Color(0xff677a58),
          const Color(0xff243e3e),
        ]),
      );
      final grasses = Path();
      for (var i = 0; i < 90; i++) {
        final x = 830 + _jitter(380);
        final y = 1080 - (x - 610) * .47 + _jitter(76);
        final high = 88 + _jitter(151);
        grasses
          ..moveTo(x - 7, y)
          ..quadraticBezierTo(x, y - high * .7, x - 22 + _jitter(94), y - high)
          ..lineTo(x + 6, y)
          ..close();
      }
      canvas.drawPath(
        grasses,
        _gradient(grasses.getBounds(), [
          const Color(0xffacac6b),
          const Color(0xff1d4043),
        ]),
      );
    }
  }

  void _lake() {
    _wash(0, 550, [
      const Color(0xff08122e),
      _tone(0xff20316c, .24),
      _tone(0xff399baf, .45),
    ]);
    for (var i = 0; i < 89; i++) {
      _disc(
        500 + _jitter(994),
        240 + _jitter(477),
        i % 8 == 0 ? 2.3 : 1.1,
        const Color(0xbafff6db),
      );
    }
    final silk = rainbow
        ? _spectrum
        : [
            _tone(0xff9475ec, .65),
            _tone(0xff48ffc5, 1),
            _tone(0xff75beef, .75),
          ];
    final paint = _gradient(_bounds, silk, across: true);
    for (var i = 0; i < 15; i++) {
      final y = i * 9.0;
      final ribbon = Path()
        ..moveTo(-20, 125 + y)
        ..cubicTo(335, -93 + y, 293, 562 - y * .4, 614, 276 - y * .3)
        ..quadraticBezierTo(834, 70 + y, 1020, 163 + y);
      canvas.drawPath(
        ribbon,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24 - i * 1.3
          ..color = Colors.white.withValues(alpha: .04 + i * .024),
      );
    }
    _ridge(475, 102, .12, const Color(0xff244770));
    _ridge(520, 151, -.49, const Color(0xff152944));
    _wash(550, 1000, [
      const Color(0xff284669),
      _tone(0xff206278, .55),
      const Color(0xff050e22),
    ]);
    canvas.drawRect(
      const Rect.fromLTRB(0, 550, 1000, 1000),
      _gradient(_bounds, silk, across: true)..color = const Color(0x39ffffff),
    );
    _glints(600, 554, 305, _tone(0x885deaef, .55).withValues(alpha: .46));
    _ridge(1010, 190, .43, const Color(0xff091828));
  }

  void _valley(bool forest) {
    _wash(0, 610, [
      Color(forest ? 0xff28565f : 0xff324f83),
      _tone(forest ? 0xff8fc7a9 : 0xff96cacc, .34),
      _tone(0xffffdea1, .72),
    ]);
    final light = _tone(0xffffe5a0, .75);
    _haze(586, 309, 370, light.withValues(alpha: .79));
    _disc(586, 309, 37, const Color(0xd9ffffd4));
    _ridge(442, 115, -.92, const Color(0x90649290));
    _ridge(482, 103, .26, const Color(0xff417370));
    _ridge(524, 75, 1.4, const Color(0xff33716a));
    _wash(545, 1000, [
      _tone(forest ? 0xff77a975 : 0xffabc472, .22),
      Color(forest ? 0xff285f48 : 0xff63894d),
      const Color(0xff142e34),
    ]);
    final trail = Path()
      ..moveTo(467, 541)
      ..cubicTo(855, 681, 25, 635, 241, 1000)
      ..lineTo(751, 1000)
      ..cubicTo(268, 684, 914, 696, 480, 541)
      ..close();
    canvas.drawPath(
      trail,
      _gradient(const Rect.fromLTRB(0, 541, 1000, 1000), [
        light,
        const Color(0xffb69763),
        const Color(0xff6c5a4a),
      ]),
    );
    if (forest) {
      for (var i = 0; i < 22; i++) {
        final d = i / 22;
        final x = 520 + (i.isEven ? 1 : -1) * (153 + d * 350 + _jitter(118));
        final y = 573 + d * 310 + _jitter(62);
        final w = 13 + 90 * d * d;
        final drift = _jitter(144);
        final bark = Color.lerp(
          const Color(0xff609580),
          const Color(0xff081c2c),
          d,
        )!;
        final trunk = Path()
          ..moveTo(x - w, y)
          ..quadraticBezierTo(x, y - 57, x + drift - w * .24, -10)
          ..lineTo(x + drift + w * .38, -10)
          ..quadraticBezierTo(x, y - 32, x + w, y + 8)
          ..close();
        canvas.drawPath(trunk, _color(bark));
        final boughs = Path();
        for (var j = 0; j < 7; j++) {
          final r = 71 + _jitter(64);
          boughs.addOval(
            Rect.fromCenter(
              center: Offset(
                x + drift + _jitter(200),
                143 - d * 97 + _jitter(213),
              ),
              width: r * 2.9,
              height: r * 1.91,
            ),
          );
        }
        canvas.drawPath(boughs, _color(bark));
      }
      final glow = _tone(0xfff8deb4, .69);
      for (var i = 0; i < 5; i++) {
        final x = 584 + _jitter(259);
        final path = Path()
          ..moveTo(x, 105)
          ..lineTo(x + 19, 105)
          ..lineTo(x - 292, 915)
          ..lineTo(x - 422, 915)
          ..close();
        canvas.drawPath(
          path,
          _gradient(_bounds, [
            glow.withValues(alpha: 0),
            glow.withValues(alpha: .153),
            glow.withValues(alpha: 0),
          ]),
        );
      }
    }
    _haze(531, 501, 267, light.withValues(alpha: .65));
    // Batch the blades and flowers by pigment. Density recedes with depth.
    final leaves = Path();
    final petals = List.generate(3, (_) => Path());
    for (var i = 0; i < 241; i++) {
      final d = _random.nextDouble();
      final x = 500 + _jitter(1000);
      final y = 552 + d * 460;
      if (trail.contains(Offset(x, y))) continue;
      final r = 1 + d * d * (8 + _jitter(9));
      final tip = Offset(x + _jitter(r * 4), y - r * 6);
      leaves
        ..moveTo(x - r * .4, y)
        ..quadraticBezierTo(x, y - 3 * r, tip.dx, tip.dy)
        ..lineTo(x + r * .54, y)
        ..close();
      if (!forest || i % 9 == 0) {
        petals[i % 3].addOval(
          Rect.fromCenter(
            center: tip,
            width: r * 2.2 * sx,
            height: r * 1.8 * sy,
          ),
        );
      }
    }
    canvas.drawPath(leaves, _color(const Color(0x94308e63)));
    for (var i = 0; i < petals.length; i++) {
      canvas.drawPath(
        petals[i],
        _color(
          [
            _tone(0xffffc243, .6),
            const Color(0xffffecdc),
            const Color(0xffc1a5fc),
          ][i],
        ),
      );
    }
  }

  void _cascade(double x, double y, double width, double bottom) {
    final half = width * .5;
    final pool = _tone(0xff58ebff, 1);
    final colors = rainbow
        ? _spectrum
        : [pool, Color.lerp(pool, Colors.white, .44)!, pool];
    final r = Rect.fromLTRB(x - half, y, x + half, bottom);
    final shape = Path()
      ..moveTo(x - half * .85, y)
      ..quadraticBezierTo(x - half * .62, y + 75, x - half, bottom)
      ..quadraticBezierTo(x, bottom + 12, x + half, bottom)
      ..quadraticBezierTo(x + half * .79, y + 48, x + half * .88, y)
      ..close();
    // Anchor the distant falls to a ledge, with their source in mist.
    if (y > 200) {
      final cliff = Path()
        ..moveTo(x - half * 1.9, 580)
        ..lineTo(x - half * 1.49, y + 56)
        ..lineTo(x - half * .93, y - 12)
        ..lineTo(x + half * .87, y - 16)
        ..lineTo(x + half * 1.45, y + 29)
        ..lineTo(x + half * 2, 580)
        ..close();
      canvas.drawPath(
        cliff,
        _gradient(cliff.getBounds(), [
          const Color(0xff385269),
          const Color(0xff0d2337),
        ]),
      );
      _haze(x, y, width * .86, pool.withValues(alpha: .41));
    }
    _haze(x, bottom, width * .95, pool.withValues(alpha: .45));
    canvas.drawPath(
      shape,
      _gradient(r, colors, across: true)..color = const Color(0xc0ffffff),
    );
    final spray = Path();
    for (var i = 0; i < 36; i++) {
      final edge = _jitter(half * 1.81);
      spray
        ..moveTo(x + edge * .88, y + _jitter(14))
        ..quadraticBezierTo(
          x + edge * .69,
          y + 83,
          x + edge,
          bottom + _jitter(24),
        );
    }
    _trace(spray, const Color(0x73eeffff), 1.6);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, bottom),
        width: width * 1.65,
        height: 31,
      ),
      _color(const Color(0x53cbffff)),
    );
    final reflection = Rect.fromLTRB(
      x - half,
      bottom,
      x + half,
      math.min(bottom + 136, 1000.0),
    );
    final ripples = Path();
    for (var i = 0; i < 55; i++) {
      final d = i / 55;
      final span = width * (.85 + _jitter(.36)) * (1 - d * .55);
      ripples.addOval(
        Rect.fromCenter(
          center: Offset(
            x + _jitter(width * (.21 + d * .61)),
            bottom + 136 * d,
          ),
          width: span,
          height: 6 - 4 * d,
        ),
      );
    }
    canvas.drawPath(
      ripples,
      _gradient(reflection, colors, across: true)
        ..color = const Color(0x36ffffff),
    );
    _glints(x, bottom, 104, const Color(0x88edffff));
  }

  void _grotto(PathsScene scene) {
    final passage = scene == PathsScene.passage;
    final falls = scene == PathsScene.falls;
    final accent = _tone(0xff59dce7, 1);
    _wash(0, 1000, [
      const Color(0xff0b152b),
      _tone(0xff356478, .33),
      const Color(0xff264455),
      const Color(0xff0b1930),
    ]);
    _haze(490, 434, 488, accent.withValues(alpha: .47));
    _ridge(399, 178, .72, const Color(0x9a183950));
    _ridge(484, 255, -.43, const Color(0xc011263c));
    _wash(575, 1000, [
      _tone(0xff275f78, .48),
      _tone(0xff163e55, .33),
      const Color(0xff040b20),
    ]);
    if (falls) {
      _cascade(288, 368, 147, 583);
      _cascade(680, 294, 142, 611);
      _cascade(489, 115, 306, 658);
    } else if (passage) {
      _haze(500, 565, 213, const Color(0xcaffffca));
      _cascade(504, 50, 495, 662);
    } else {
      _cascade(450, 319, 121, 556);
      _cascade(194, 103, 221, 661);
      _cascade(825, 143, 258, 643);
    }
    // The dark lip of the cavern masks the top of the near cascades.
    final ceiling = Path()
      ..moveTo(0, 0)
      ..lineTo(1000, 0)
      ..lineTo(1000, 630)
      ..lineTo(899, 421)
      ..lineTo(834, 235)
      ..lineTo(727, 191)
      ..lineTo(594, 130)
      ..lineTo(452, 151)
      ..lineTo(306, 129)
      ..lineTo(152, 202)
      ..lineTo(83, 486)
      ..lineTo(0, 680)
      ..close();
    canvas.drawPath(
      ceiling,
      _gradient(_bounds, [const Color(0xff071120), _tone(0xff234659, .19)]),
    );
    if (!falls) {
      for (var i = 0; i < 9; i++) {
        final d = i / 8;
        final x = 500 + math.sin(d * 6) * 58;
        final y = 596 + d * d * 411;
        final rock = Rect.fromCenter(
          center: Offset(x, y),
          width: 81 + d * d * 410,
          height: 9 + d * 58,
        );
        // Low, worn slabs. Build the rim and its shadow from one outline.
        final slab = Path();
        for (var j = 0; j < 16; j++) {
          final a = j * math.pi / 8;
          final px = x + rock.width * math.cos(a) * (.48 + _jitter(.11));
          final py = y + rock.height * math.sin(a) * (.41 + _jitter(.18));
          if (j == 0) {
            slab.moveTo(px, py);
          } else {
            slab.lineTo(px, py);
          }
        }
        slab.close();
        canvas.drawPath(
          slab.shift(Offset(0, 3 + d * 21)),
          _color(const Color(0xff081729)),
        );
        canvas.drawPath(
          slab,
          _gradient(rock, [_tone(0xff83b5b9, .47), const Color(0xff29405b)]),
        );
      }
    }
    _ridge(956, falls ? 193 : 405, .01, const Color(0xff061021));
    if (scene == PathsScene.cave) {
      for (var i = 0; i < 13; i++) {
        final x = (i.isEven ? 113 : 899) + _jitter(204);
        final y = 898 + _jitter(141);
        final dx = _jitter(170);
        final dy = 199 + _jitter(275);
        final tip = Offset(x + dx, y - dy);
        final prism = Path()
          ..moveTo(x - 33, y)
          ..lineTo(tip.dx - 24, tip.dy + 50)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(tip.dx + 29, tip.dy + 46)
          ..lineTo(x + 36, y)
          ..close();
        canvas.drawPath(
          prism,
          _gradient(prism.getBounds(), [
            Color.lerp(accent, Colors.white, .5)!,
            accent.withValues(alpha: .48),
            const Color(0xff091733),
          ]),
        );
        _trace(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(x, y),
          const Color(0x8cebfdff),
          2,
        );
      }
    }
  }
}
