// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'guided_native_viewport.dart';

import 'paths_copy.dart';
import 'paths_model.dart';
import 'paths_surface.dart';
import 'paths_labs.dart';

const _pathsLabsBuild = bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS');

/// Compose one authored landscape behind the *existing* Flutter practice
/// painter. The painter omits its old opaque backdrop only when Paths is
/// actually selected. Never stack two native WebViews.
class PathsForegroundFrame extends StatefulWidget {
  const PathsForegroundFrame({
    super.key,
    required this.root,
    required this.slot,
    required this.running,
    required this.builder,
    this.fullscreen = false,
    this.position,
    this.duration,
    this.loop = false,
    this.manualMotion = false,
    this.forceControls = false,
  });
  final Directory root;
  final String slot;
  final bool running, fullscreen, loop, manualMotion, forceControls;
  final double Function()? position;
  final double? duration;
  final Widget Function(bool landscapeVisible) builder;
  @override
  State<PathsForegroundFrame> createState() => _PathsForegroundFrameState();
}

class _PathsForegroundFrameState extends State<PathsForegroundFrame>
    with WidgetsBindingObserver {
  late final _store = PathsMapStore(widget.root);
  PathsMap? _map;
  Timer? _timer;
  final Stopwatch _wall = Stopwatch()..start();
  int _wallLast = 0;
  double _seconds = 0, _previous = 0, _offset = 0;
  bool _visible = true, _manualRun = true;
  bool get _admitted =>
      widget.forceControls || (_pathsLabsBuild && guidedDetailedPlatformAvailable);
  bool get _playing =>
      _visible && (widget.running || (widget.manualMotion && _manualRun));
  @override
  void initState() {
    super.initState();
    if (!_admitted) return;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  Future<void> _load() async {
    final map = await _store.load();
    if (mounted) setState(() => _map = map);
  }

  void _tick() {
    final now = _wall.elapsedMicroseconds,
        delta = _wallLast == 0 ? 0.0 : (now - _wallLast) / 1e6;
    _wallLast = now;
    if (!mounted ||
        _map?.forForeground(widget.slot) == null ||
        !_visible ||
        !(ModalRoute.of(context)?.isCurrent ?? true))
      return;
    final current = widget.position?.call();
    double next = _seconds;
    if (current != null && current.isFinite) {
      final d = widget.duration;
      if (d != null && d > 0 && current < _previous) {
        if (widget.running &&
            widget.loop &&
            _previous > d * .9 &&
            current < d * .15)
          _offset += d;
        else
          _offset = 0; // a deliberate seek or reset, not an inferred loop.
      }
      _previous = current;
      next = _offset + current;
    } else if (_playing) {
      next += delta;
    }
    if (next != _seconds) setState(() => _seconds = next.clamp(0.0, 1e7));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !pathsGenuineBackground(state))
      return;
    _wallLast = _wall.elapsedMicroseconds;
    if (mounted) setState(() => _visible = state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_admitted) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _save(PathsMap next) async {
    try {
      await _store.save(next);
      if (mounted) setState(() => _map = next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(pathsCopy(context, 'failure'))));
    }
  }

  Future<void> _choose() async {
    final original = _map;
    if (original == null) return;
    final decision = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .8,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                pathsCopy(c, 'background'),
                style: Theme.of(c).textTheme.titleLarge,
              ),
              Text(pathsCopy(c, 'overlayNote')),
              for (final key in [
                'off',
                'saved',
                ...PathsScene.values.map((s) => s.name),
              ])
                ListTile(
                  key: ValueKey('paths-foreground-$key'),
                  title: Text(pathsCopy(c, key)),
                  trailing: original.foregroundChoice(widget.slot) == key
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(c, key),
                ),
              ListTile(
                title: Text(pathsCopy(c, 'mapEditor')),
                leading: const Icon(Icons.tune),
                onTap: () => Navigator.pop(c, 'edit'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || decision == null) return;
    if (decision == 'edit') {
      final updated = await showModalBottomSheet<PathsMap>(
        context: context,
        isScrollControlled: true,
        builder: (_) =>
            PathsSettingsSheet(initial: original, slot: widget.slot),
      );
      if (updated != null && mounted) await _save(updated);
    } else {
      await _save(original.setForeground(widget.slot, decision));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_admitted) return widget.builder(false);
    final map = _map?.forForeground(widget.slot);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (map != null)
          PathsSurface(
            key: const Key('paths-foreground-live'),
            map: map,
            slot: widget.slot,
            seconds: _seconds,
            running: _playing,
            forceLightweight: widget.forceControls,
          ),
        if (map != null)
          IgnorePointer(child: widget.builder(true))
        else
          widget.builder(false),
        if (!widget.fullscreen)
          Positioned(
            top: 4,
            left: 4,
            child: Material(
              color: Theme.of(context).colorScheme.surface
                  .withValues(alpha: .86),
              borderRadius: BorderRadius.circular(12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (MediaQuery.textScalerOf(context).scale(14) > 21)
                    IconButton(
                      key: const Key('paths-foreground-picker'),
                      tooltip: pathsCopy(context, 'background'),
                      onPressed: _map == null ? null : _choose,
                      icon: const Icon(Icons.landscape),
                    )
                  else
                    TextButton.icon(
                      key: const Key('paths-foreground-picker'),
                      onPressed: _map == null ? null : _choose,
                      icon: const Icon(Icons.landscape),
                      label: Text(pathsCopy(context, 'background')),
                    ),
                  if (map != null && widget.manualMotion)
                    IconButton(
                      tooltip: pathsCopy(
                        context,
                        _manualRun ? 'pause' : 'play',
                      ),
                      onPressed: () => setState(() => _manualRun = !_manualRun),
                      icon: Icon(_manualRun ? Icons.pause : Icons.play_arrow),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
