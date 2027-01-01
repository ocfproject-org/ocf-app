// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:ui' show ClipOp;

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
      (node is _TelevisionReaderFocusNode && node.compactCue) ||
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
    canvas.clipRect(geometry.rect, clipOp: ClipOp.difference);
    final outline = RRect.fromRectAndRadius(
      // The entire black/white stroke sits outside the control. A
      // foreground stroke inside the bounds obscures unpadded dropdown text.
      geometry.rect.inflate(4),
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

/// Disabled actions remain visible and accessible, but do not become dead
/// four-way remote stops. Enabled actions and non-TV layouts stay unchanged.
Widget televisionAction(BuildContext context, {required bool enabled, required Widget child}) =>
    MediaQuery.navigationModeOf(context) == NavigationMode.directional
    ? ExcludeFocus(excluding: !enabled, child: child)
    : child;

/// A TV-only traversal exclusion for read-only selectable prose. Touch
/// selection may still explicitly request focus; D-pad traversal stays on
/// the reader and actual buttons rather than entering the text cursor.
Widget televisionReadingText(BuildContext context, Widget child) =>
    MediaQuery.navigationModeOf(context) == NavigationMode.directional
        ? FocusTraversalGroup(descendantsAreTraversable: false, child: child)
        : child;

/// The guide's SelectionArea still supports pointer selection and every
/// descendant action. Only its non-editable selection-region stop is skipped.
class TelevisionReadingSelectionArea extends StatefulWidget {
  const TelevisionReadingSelectionArea({super.key, required this.child});
  final Widget child;
  @override
  State<TelevisionReadingSelectionArea> createState() => _TelevisionReadingSelectionAreaState();
}

class _TelevisionReadingSelectionAreaState extends State<TelevisionReadingSelectionArea> {
  final _focus = FocusNode(skipTraversal: true, debugLabel: 'TV reading text selection');
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => SelectionArea(
    focusNode: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? _focus : null,
    child: widget.child,
  );
}

/// An actionable reader with its own compact visible leading-edge cue.
/// This is not a passive canvas, and generic actionable controls keep their
/// usual high-contrast TV outline.
final class _TelevisionReaderFocusNode extends FocusNode {
  _TelevisionReaderFocusNode() : super(debugLabel: 'TV reading surface');
  bool compactCue = false;
}

/// Text-only reading surfaces must also be reachable without touch or a
/// keyboard PageDown key. When the text surface owns focus, Up/Down scroll
/// it by a readable interval; focused links and buttons keep normal traversal.
class TelevisionReaderScroll extends StatefulWidget {
  const TelevisionReaderScroll({
    super.key,
    required this.label,
    required this.child,
    this.autofocus = true,
    this.compactFocusCue = false,
  });

  final String label;
  final Widget child;
  final bool autofocus, compactFocusCue;

  /// An explicit TV reading action (such as expanding recorded wording) may
  /// return focus to its own existing reader, never to another route or a
  /// detached target. Pointer/touch expansion retains the normal behavior.
  static void focusAfterReadingAction(BuildContext context) {
    if (MediaQuery.navigationModeOf(context) != NavigationMode.directional ||
        FocusManager.instance.highlightMode != FocusHighlightMode.traditional) return;
    final current = Focus.maybeOf(context, scopeOk: true);
    final reader = current is _TelevisionReaderFocusNode ? current :
        current?.ancestors.whereType<_TelevisionReaderFocusNode>().firstOrNull;
    if (reader == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && ModalRoute.of(context)?.isCurrent == true &&
          reader.context != null && reader.canRequestFocus) reader.requestFocus();
    });
  }

  @override
  State<TelevisionReaderScroll> createState() => _TelevisionReaderScrollState();
}

class _TelevisionReaderScrollState extends State<TelevisionReaderScroll> {
  final _scroll = ScrollController();
  final _focus = _TelevisionReaderFocusNode();
  bool _actionOnRelease = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_readerFocusChanged);
  }

  void _readerFocusChanged() {
    if (!_focus.hasPrimaryFocus) _actionOnRelease = false;
  }

  @override
  void dispose() {
    _focus.removeListener(_readerFocusChanged);
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _scrollByRemote(FocusNode _, KeyEvent event) {
    if (!_focus.hasPrimaryFocus || !_scroll.hasClients) {
      _actionOnRelease = false;
      return KeyEventResult.ignored;
    }
    final selectionKey = event.logicalKey == LogicalKeyboardKey.select ||
        event.logicalKey == LogicalKeyboardKey.enter;
    if (widget.compactFocusCue && selectionKey) {
      if (event is KeyDownEvent) _actionOnRelease = true;
      if (event is KeyUpEvent && _actionOnRelease) {
        _actionOnRelease = false;
        _focusVisibleAction();
      }
      // Transfer focus on release so holding Select cannot activate the
      // newly focused action through a repeat of the original press.
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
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
      if (widget.compactFocusCue && direction > 0 &&
          _focusVisibleAction(last: true)) return KeyEventResult.handled;
      // Up at the beginning can leave the text for the ordinary Back target.
      return KeyEventResult.ignored;
    }
    _scroll.jumpTo(target);
    return KeyEventResult.handled;
  }

  bool _focusVisibleAction({bool last = false}) {
    final viewport = _focus.rect;
    final candidates = <({FocusNode node, Rect rect})>[];
    for (final node in _focus.traversalDescendants) {
      if (node is FocusScopeNode || !node.canRequestFocus || node.skipTraversal ||
          node.context == null) continue;
      try {
        final render = node.context!.findRenderObject();
        if (render is! RenderBox || !render.attached || !render.hasSize) continue;
        final rect = node.rect;
        if (!rect.isFinite || rect.isEmpty || !viewport.contains(rect.center) ||
            (rect.width >= viewport.width - 1 && rect.height >= viewport.height - 1)) continue;
        candidates.add((node: node, rect: rect));
      } on FlutterError {
        // A list child may have gone offstage during a scroll/focus change.
      }
    }
    candidates.sort((a,b) {
      final vertical = a.rect.center.dy.compareTo(b.rect.center.dy);
      return vertical == 0 ? a.rect.center.dx.compareTo(b.rect.center.dx) : vertical;
    });
    if (candidates.isEmpty) return false;
    // Transfer focus only. A second deliberate Select activates an actual
    // guide link or retry/control; reading input never triggers it itself.
    (last ? candidates.last : candidates.first).node.requestFocus();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.navigationModeOf(context) != NavigationMode.directional) {
      return widget.child;
    }
    _focus.compactCue = widget.compactFocusCue;
    return PrimaryScrollController(
      controller: _scroll,
      child: Semantics(
        label: widget.label,
        container: true,
        child: Focus(
          focusNode: _focus,
          autofocus: widget.autofocus,
          onKeyEvent: _scrollByRemote,
          child: ListenableBuilder(
            listenable: _focus,
            child: widget.child,
            builder: (context, child) => DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: widget.compactFocusCue
                    ? BorderDirectional(start: BorderSide(
                        color: _focus.hasPrimaryFocus
                            ? Theme.of(context).colorScheme.primary : Colors.transparent,
                        width: 4,
                      ))
                    : Border.all(
                        color: _focus.hasPrimaryFocus
                            ? Theme.of(context).colorScheme.primary : Colors.transparent,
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
