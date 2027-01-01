// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';

const _systemBars = MethodChannel('org.ocfproject.ocf.labs/system-bars');

/// Owns only full-screen presentation chrome, not the renderer or player.
class LabsProjectMViewer extends StatefulWidget {
  const LabsProjectMViewer({
    super.key,
    required this.texture,
    required this.controls,
    required this.showControlsLabel,
    required this.menuOpen,
  });

  final Widget texture;
  final Widget controls;
  final String showControlsLabel;
  final ValueNotifier<bool> menuOpen;

  @override
  State<LabsProjectMViewer> createState() => _LabsProjectMViewerState();
}

class _LabsProjectMViewerState extends State<LabsProjectMViewer> {
  final _focus = TelevisionPassiveSurfaceFocusNode(debugLabel: 'Eyes Open canvas');
  final _controlsScope = FocusScopeNode(debugLabel: 'TV Visualizer controls');
  final _hideFocus = FocusNode(debugLabel: 'TV hide Visualizer controls');
  FocusNode? _lastControlFocus;
  bool _television = false, _focusQueued = false, _restoreAfterMenu = false;
  Timer? _timer;
  bool _visible = true;
  bool _assisted = false;
  bool _containsControlFocus = false;

  @override
  void initState() {
    super.initState();
    _setImmersive(true);
    FocusManager.instance.addListener(_focusChanged);
    widget.menuOpen.addListener(_menuChanged);
  }

  void _setImmersive(bool enabled) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // iOS uses Flutter's supported system overlay route. Restore the
      // ordinary app's overlays on close rather than trapping system chrome.
      unawaited(SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: enabled ? const [] : SystemUiOverlay.values,
      ).catchError((Object _) {}));
      return;
    }
    unawaited(
      _systemBars.invokeMethod<void>('immersive', enabled).catchError((
        Object _,
      ) {
        // Non-Labs builds and unsupported platforms keep their usual bars.
      }),
    );
  }

  void _focusChanged() {
    // Actual focused controls (not the canvas) stay visible for keyboard users.
    _containsControlFocus = _focus.hasFocus && !_focus.hasPrimaryFocus;
    if (_television) {
      final primary = FocusManager.instance.primaryFocus;
      if (primary != null &&
          primary != _hideFocus &&
          _controlsScope.traversalDescendants.contains(primary)) {
        _lastControlFocus = primary;
        _restoreAfterMenu = false;
      } else if (_visible &&
          !widget.menuOpen.value &&
          (_restoreAfterMenu || _controlsScope.hasPrimaryFocus)) {
        // Re-enabling a formerly hidden scope may temporarily restore the
        // scope itself. It is not an actionable remote target.
        _queueControlFocus();
      }
    }
    _arm();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _assisted = MediaQuery.accessibleNavigationOf(context);
    _television =
        MediaQuery.navigationModeOf(context) == NavigationMode.directional;
    if (_assisted) _visible = true;
    if (_television && _restoreAfterMenu) _queueControlFocus();
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    if (_assisted ||
        _containsControlFocus ||
        widget.menuOpen.value ||
        !_visible)
      return;
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  void _show({bool focusControls = false}) {
    if (!_visible) setState(() => _visible = true);
    if (_television && focusControls) _queueControlFocus();
    _arm();
  }

  void _menuChanged() {
    if (_television && !widget.menuOpen.value && _visible) {
      _restoreAfterMenu = true;
      _queueControlFocus();
    }
    _arm();
  }

  List<FocusNode> get _controlNodes => _controlsScope.traversalDescendants
      .where(
        (node) =>
            node.canRequestFocus && !node.skipTraversal && node.context != null,
      )
      .toList(growable: false);

  void _queueControlFocus() {
    if (_focusQueued) return;
    _focusQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusQueued = false;
      if (!mounted ||
          !_television ||
          !_visible ||
          widget.menuOpen.value ||
          ModalRoute.isCurrentOf(context) == false)
        return;
      final nodes = _controlNodes;
      if (nodes.isEmpty) return;
      final previous = _lastControlFocus;
      _focusActualControl(nodes.contains(previous) ? previous! : nodes.first);
      _restoreAfterMenu = false;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _hideControls() {
    if (!_television || _assisted || widget.menuOpen.value) return;
    _restoreAfterMenu = false;
    _focus.requestFocus();
    _timer?.cancel();
    setState(() => _visible = false);
  }

  void _focusActualControl(FocusNode node) {
    node.requestFocus();
    final target = node.context;
    if (target == null) return;
    // The TV label panel can wrap and scroll at narrow/large-text sizes.
    // Keep the real focused button on-screen without scrolling an already
    // visible control or changing the renderer's layout/state.
    unawaited(
      Scrollable.ensureVisible(
        target,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ).then((_) {
        if (mounted && target.mounted && node.hasPrimaryFocus) {
          return Scrollable.ensureVisible(
            target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          );
        }
      }),
    );
  }

  void _moveControl(
    FocusNode primary,
    List<FocusNode> nodes,
    TraversalDirection direction,
  ) {
    // The fullscreen canvas spans the whole screen, so the framework's
    // directional traversal can claim success while leaving the original
    // control focused. Rank only the actual visible overlay controls.
    final origin = primary.rect.center;
    final horizontal =
        direction == TraversalDirection.left ||
        direction == TraversalDirection.right;
    final forward =
        direction == TraversalDirection.down ||
        direction == TraversalDirection.right;
    FocusNode? next;
    var best = double.infinity;
    for (final node in nodes) {
      if (identical(node, primary)) continue;
      final delta = node.rect.center - origin;
      final main = (horizontal ? delta.dx : delta.dy) * (forward ? 1 : -1);
      final cross = (horizontal ? delta.dy : delta.dx).abs();
      if (main <= 1) continue;
      final score = main + cross * 3;
      if (score < best) {
        best = score;
        next = node;
      }
    }
    // A one-row or short wrapped overlay still has no D-pad dead end.
    next ??=
        nodes[(nodes.indexOf(primary) + (forward ? 1 : -1)) % nodes.length];
    _focusActualControl(next);
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    final key = event.logicalKey;
    final direction = switch (key) {
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      _ => null,
    };
    if (_television && !widget.menuOpen.value) {
      if (key == LogicalKeyboardKey.escape ||
          key == LogicalKeyboardKey.goBack) {
        if (event is KeyDownEvent) unawaited(Navigator.of(context).maybePop());
        return KeyEventResult.handled;
      }
      final primary = FocusManager.instance.primaryFocus;
      final nodes = _controlNodes;
      if (!_visible || !nodes.contains(primary)) {
        if (direction != null ||
            key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space ||
            key == LogicalKeyboardKey.tab) {
          // A canvas press must never activate an invisible or newly revealed
          // button. The next press operates the actual focused control.
          _show(focusControls: true);
          return KeyEventResult.handled;
        }
      } else if (direction != null) {
        _moveControl(primary!, nodes, direction);
        _arm();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (_visible || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.tab ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space) {
      _show();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _hideLabel(BuildContext context) =>
      switch (Localizations.localeOf(context).languageCode) {
        'es' => 'Ocultar controles del visualizador',
        'pt' => 'Ocultar controles do visualizador',
        'fr' => 'Masquer les commandes du visualiseur',
        'zh' => '隐藏可视化器控件',
        _ => 'Hide visualizer controls',
      };

  Widget _tvControls(BuildContext context) => Offstage(
    offstage: !_visible,
    child: ExcludeFocus(
      excluding: !_visible,
      child: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Material(
              color: const Color(0xff151922),
              textStyle: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Colors.white),
              borderRadius: BorderRadius.circular(12),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Shortcuts(
                  shortcuts: const {
                    SingleActivator(LogicalKeyboardKey.select):
                        ActivateIntent(),
                  },
                  child: FocusScope(
                    node: _controlsScope,
                    child: FocusTraversalGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          widget.controls,
                          if (!_assisted)
                            VisualizerTvControl(
                              label: _hideLabel(context),
                              showLabel: false,
                              child: OutlinedButton.icon(
                                focusNode: _hideFocus,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white70),
                                ),
                                onPressed: _hideControls,
                                icon: const Icon(Icons.visibility_off),
                                label: Text(_hideLabel(context)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _setImmersive(false);
    _timer?.cancel();
    FocusManager.instance.removeListener(_focusChanged);
    widget.menuOpen.removeListener(_menuChanged);
    _controlsScope.dispose();
    _hideFocus.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff0e1320),
    body: Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _key,
      child: Listener(
        onPointerDown: (_) => _show(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(child: widget.texture),
            if (!_visible)
              Semantics(
                button: true,
                label: widget.showControlsLabel,
                onTap: () => _show(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () => _show(),
                ),
              ),
            if (_television)
              _tvControls(context)
            else if (_visible)
              SafeArea(
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Listener(
                      onPointerDown: (_) => _arm(),
                      child: widget.controls,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Local TV overlay cue on the actual focusable button/menu trigger, never a
/// separate action. Thick light/black outline and visible label stay readable
/// over moving artwork; the foreground decoration cannot absorb input.
class VisualizerTvControl extends StatefulWidget {
  const VisualizerTvControl({
    super.key,
    required this.label,
    required this.child,
    this.showLabel = true,
  });
  final String label;
  final Widget child;
  final bool showLabel;

  @override
  State<VisualizerTvControl> createState() => _VisualizerTvControlState();
}

class _VisualizerTvControlState extends State<VisualizerTvControl> {
  final _cue = FocusNode(canRequestFocus: false, skipTraversal: true);
  @override
  void dispose() {
    _cue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _cue,
    includeSemantics: false,
    child: ListenableBuilder(
      listenable: _cue,
      builder: (context, child) => Stack(
        children: [
          // Never change the key or wrapper of the actual focusable child
          // when its ring changes: that would dispose its primary FocusNode.
          Padding(padding: const EdgeInsets.all(6), child: child),
          if (_cue.hasFocus)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const Key('visualizer-tv-focused-ring'),
                  decoration: BoxDecoration(
                    border: Border.all(
                      width: 4,
                      color: const Color(0xffffe15c),
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
        ],
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            widget.child,
            if (widget.showLabel)
              ExcludeSemantics(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
