// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'tv_text_input.dart';

/// Only Android's native device type, not a landscape phone or wide window,
/// enables TV presentation. A missing platform bridge keeps ordinary layout.
Future<bool> detectAndroidTelevision({
  MethodChannel channel = const MethodChannel(
    'org.ocfproject.ocf/device-presentation',
  ),
}) async {
  try {
    return await channel
            .invokeMethod<bool>('isTelevision')
            .timeout(const Duration(seconds: 1)) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  } on TimeoutException {
    return false;
  }
}

/// Applies the ten-foot presentation to every route, including dialogs.
/// In particular, Flutter's directional navigation mode lets Up/Down leave
/// a slider while Left/Right change its value. Without it a four-way remote
/// can become trapped on a volume/seek slider (all four arrows adjust it).
class TelevisionPresentation extends StatelessWidget {
  const TelevisionPresentation({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SafeArea(
        // Keep controls inside the TV overscan-safe area, even when the device
        // reports no system insets. Do not override larger system safe areas.
        minimum: EdgeInsets.symmetric(
          horizontal: constraints.maxWidth * .05,
          vertical: constraints.maxHeight * .05,
        ),
        child: Builder(
          builder: (context) {
            final safeMedia = MediaQuery.of(context);
            return MediaQuery(
              data: safeMedia.copyWith(
                navigationMode: NavigationMode.directional,
                // Never shrink larger accessibility text (including nonlinear
                // platform scaling); the floor is TV-specific.
                textScaler: safeMedia.textScaler.clamp(minScaleFactor: 1.2),
              ),
              child: _TelevisionFocusOutline(child: child),
            );
          },
        ),
      ),
    );
  }
}

/// Draw a single, high-contrast focus outline over the actual selected
/// Material control, including overlay routes and controls whose own focus
/// tint is subtle. This never participates in hit testing or semantics.
class _TelevisionFocusOutline extends StatefulWidget {
  const _TelevisionFocusOutline({required this.child});
  final Widget child;

  @override
  State<_TelevisionFocusOutline> createState() =>
      _TelevisionFocusOutlineState();
}

// An ancestor can hide or move a still-focused child inside its own repaint
// boundary. Observe geometry after real frames, but never request new frames
// when it is unchanged. One callback serves all live TV roots and retains no
// disposed widget.
final _focusFrameChecks = <VoidCallback>{};
bool _focusFrameObserverInstalled = false;

class _TelevisionFocusOutlineState extends State<_TelevisionFocusOutline>
    with WidgetsBindingObserver {
  final _paintKey = GlobalKey();
  final _repaint = ValueNotifier<int>(0);
  ({Rect rect, Rect clip})? _lastGeometry;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
    WidgetsBinding.instance.addObserver(this);
    _focusFrameChecks.add(_checkFrameGeometry);
    if (!_focusFrameObserverInstalled) {
      _focusFrameObserverInstalled = true;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        if (_focusFrameChecks.isEmpty) return;
        // Run after layout/paint, when a changed geometry may safely
        // request the one extra frame needed to erase or move its ring.
        SchedulerBinding.instance.addPostFrameCallback((_) {
          for (final check in _focusFrameChecks.toList()) {
            check();
          }
        });
      });
    }
  }

  void _focusChanged() {
    if (mounted) _repaint.value++;
  }

  void _checkFrameGeometry() {
    if (!mounted) return;
    final geometry = _televisionOutlineGeometry(_paintKey);
    if (geometry == _lastGeometry) return;
    _lastGeometry = geometry;
    _focusChanged();
  }

  @override
  void didChangeMetrics() => _focusChanged();

  @override
  void dispose() {
    _focusFrameChecks.remove(_checkFrameGeometry);
    FocusManager.instance.removeListener(_focusChanged);
    WidgetsBinding.instance.removeObserver(this);
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _focusChanged();
          return false;
        },
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            _focusChanged();
            return false;
          },
          child: CustomPaint(
            key: _paintKey,
            foregroundPainter: _TelevisionFocusPainter(_paintKey, _repaint),
            child: widget.child,
          ),
        ),
      );
}

/// A passive full-screen key sink, not a visible actionable control. The
/// focus node still owns keyboard/remote events; only its own TV outline is
/// omitted. Focusable descendants continue to receive the normal cue.
final class TelevisionPassiveSurfaceFocusNode extends FocusNode {
  TelevisionPassiveSurfaceFocusNode({super.debugLabel});
}

/// Explicit visual parts of the application's TV rail destinations. The
/// Material hit target and focus traversal remain untouched; its trailing
/// inter-destination spacing is not part of the painted outline.
class TelevisionRailOutlineScope extends InheritedWidget {
  const TelevisionRailOutlineScope({super.key, required this.parts, required super.child});

  final List<({GlobalKey icon, GlobalKey label})> parts;

  @override
  bool updateShouldNotify(TelevisionRailOutlineScope oldWidget) => parts != oldWidget.parts;
}

Rect _televisionRailVisualBounds(
  BuildContext focusContext,
  Rect target,
  Rect Function(RenderObject) localBounds,
) {
  try {
    final scope = focusContext.getInheritedWidgetOfExactType<TelevisionRailOutlineScope>();
    if (scope == null) return target;
    final matches = <Rect>[];
    for (final part in scope.parts) {
      final icon = part.icon.currentContext?.findRenderObject();
      final label = part.label.currentContext?.findRenderObject();
      if (icon is! RenderBox || label is! RenderBox ||
          !icon.attached || !label.attached || !icon.hasSize || !label.hasSize) continue;
      final iconBounds = localBounds(icon);
      final labelBounds = localBounds(label);
      if (!iconBounds.isFinite || !labelBounds.isFinite ||
          iconBounds.isEmpty || labelBounds.isEmpty) continue;
      final visual = iconBounds.expandToInclude(labelBounds);
      // Both explicit parts must be wholly inside the actual focused
      // destination. Do not infer an item by index, text, or rail dimensions.
      if (visual.left < target.left || visual.right > target.right ||
          visual.top < target.top || visual.bottom > target.bottom) continue;
      final top = visual.top - target.top;
      final bottom = target.bottom - visual.bottom;
      final padding = top < bottom ? top : bottom;
      // Keep the full destination width and the real icon + label. Balance
      // only the vertical breathing space; never expand beyond the hit area.
      matches.add(Rect.fromLTRB(target.left, visual.top - padding,
          target.right, visual.bottom + padding));
    }
    return matches.length == 1 ? matches.single : target;
  } on FlutterError {
    // An inactive route/rail may be between layout and focus notifications.
    return target;
  }
}

({Rect rect, Rect clip})? _televisionOutlineGeometry(GlobalKey paintKey) {
  final node = FocusManager.instance.primaryFocus;
  final context = node?.context;
  if (node is FocusScopeNode ||
      node is TelevisionPassiveSurfaceFocusNode ||
      context == null || !context.mounted)
    return null;
  RenderObject? focus, root;
  // A route can be removed between focus notification and this paint;
  // an inactive (but not unmounted yet) Element has no render object.
  try {
    focus = context.findRenderObject();
    root = paintKey.currentContext?.findRenderObject();
  } on FlutterError {
    return null;
  }
  if (focus is! RenderBox ||
      root is! RenderBox ||
      !focus.attached ||
      !root.attached ||
      !focus.hasSize ||
      !root.hasSize)
    return null;
  final rootBox = root;
  Rect localBounds(RenderObject render) {
    final global = MatrixUtils.transformRect(
      render.getTransformTo(null),
      render.paintBounds,
    );
    return Rect.fromPoints(
      rootBox.globalToLocal(global.topLeft),
      rootBox.globalToLocal(global.bottomRight),
    );
  }

  final target = localBounds(focus);
  final rect = _televisionRailVisualBounds(context, target, localBounds);
  if (!rect.isFinite || rect.width < 8 || rect.height < 8) return null;
  var clip = Offset.zero & rootBox.size;
  var withinRoot = false;
  // Hidden/offstage controls keep render objects temporarily during route
  // changes and fullscreen auto-hide: never paint a stale ring.
  for (
    RenderObject? ancestor = focus;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    if (!ancestor.attached ||
        (ancestor is RenderOffstage && ancestor.offstage) ||
        (ancestor is RenderOpacity && ancestor.opacity == 0) ||
        (ancestor is RenderAnimatedOpacity && ancestor.opacity.value == 0))
      return null;
    if (ancestor is RenderAbstractViewport ||
        ancestor is RenderClipRect ||
        ancestor is RenderClipRRect) {
      clip = clip.intersect(localBounds(ancestor));
    }
    if (identical(ancestor, rootBox)) {
      withinRoot = true;
      break;
    }
  }
  if (!withinRoot || clip.isEmpty || !clip.overlaps(rect)) return null;
  return (rect: rect, clip: clip);
}

class _TelevisionFocusPainter extends CustomPainter {
  _TelevisionFocusPainter(this.paintKey, Listenable changes)
    : super(repaint: changes);
  final GlobalKey paintKey;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = _televisionOutlineGeometry(paintKey);
    if (geometry == null) return;
    canvas.save();
    canvas.clipRect(geometry.clip);
    final outline = RRect.fromRectAndRadius(
      geometry.rect.deflate(2),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      outline,
      Paint()
        ..color = Colors.black
        ..strokeWidth = 8
        ..style = PaintingStyle.stroke,
    );
    canvas.drawRRect(
      outline,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TelevisionFocusPainter oldDelegate) => true;
}

/// A single-line search field must not trap a four-way television remote.
/// Use the normal editor on handheld and desktop layouts; on TV, focus its
/// non-editing traversal stop and activate explicitly before entering text.
class TelevisionSearchField extends StatefulWidget {
  const TelevisionSearchField({
    super.key,
    required this.decoration,
    required this.onChanged,
    this.controller,
    this.initialValue = '',
    this.enabled = true,
    this.textInputAction,
  });

  final InputDecoration decoration;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String initialValue;
  final bool enabled;
  final TextInputAction? textInputAction;

  @override
  State<TelevisionSearchField> createState() => _TelevisionSearchFieldState();
}

class _TelevisionSearchFieldState extends State<TelevisionSearchField> {
  late final _ownedController = TextEditingController(
    text: widget.initialValue,
  );
  TextEditingController get _controller =>
      widget.controller ?? _ownedController;

  @override
  void dispose() {
    _ownedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => televisionTextField(
    controller: _controller,
    decoration: widget.decoration,
    enabled: widget.enabled,
    textInputAction:
        MediaQuery.navigationModeOf(context) == NavigationMode.directional
        ? TextInputAction.search
        : widget.textInputAction,
    onChanged: widget.onChanged,
  );
}

/// Text-only reading surfaces must also be reachable without touch or a
/// keyboard PageDown key. When the text surface owns focus, Up/Down scroll
/// it by a readable interval; focused links and buttons keep normal traversal.
class TelevisionReaderScroll extends StatefulWidget {
  const TelevisionReaderScroll({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  State<TelevisionReaderScroll> createState() => _TelevisionReaderScrollState();
}

class _TelevisionReaderScrollState extends State<TelevisionReaderScroll> {
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'TV reading surface');

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _scrollByRemote(FocusNode _, KeyEvent event) {
    if (!_focus.hasPrimaryFocus ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        !_scroll.hasClients) {
      return KeyEventResult.ignored;
    }
    final position = _scroll.position;
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (direction == 0) return KeyEventResult.ignored;
    final target =
        (position.pixels + direction * position.viewportDimension * .65)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
    if ((target - position.pixels).abs() < .5) {
      return KeyEventResult.ignored;
    }
    _scroll.jumpTo(target);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.navigationModeOf(context) != NavigationMode.directional) {
      return widget.child;
    }
    return PrimaryScrollController(
      controller: _scroll,
      child: Semantics(
        label: widget.label,
        container: true,
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _scrollByRemote,
          child: ListenableBuilder(
            listenable: _focus,
            child: widget.child,
            builder: (context, child) => DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(
                  color: _focus.hasPrimaryFocus
                      ? Theme.of(context).colorScheme.primary
                      : Colors.transparent,
                  width: 2,
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
