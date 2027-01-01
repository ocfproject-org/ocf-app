// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// A newly pushed TV menu must have a visible focus target before the first
/// directional key. Let Flutter's explicit autofocus and restored focus win;
/// only fill an otherwise empty current route scope. Never activate a control.
class TelevisionRouteFocus extends NavigatorObserver {
  static final _waiting = <TelevisionRouteFocus>{};
  static bool _frameObserverInstalled = false;
  ModalRoute<dynamic>? _pending;
  Route<dynamic>? _top;
  final _lastControl = <Route<dynamic>, WeakReference<FocusNode>>{};
  WeakReference<FocusNode>? _restoreTarget;
  bool _listening = false;

  void _rememberFocus([Route<dynamic>? route]) {
    final current = route ?? _top;
    if (current is! ModalRoute<dynamic>) return;
    final context = current.subtreeContext;
    final node = FocusManager.instance.primaryFocus;
    if (context == null ||
        !context.mounted ||
        node == null ||
        node is FocusScopeNode)
      return;
    final scope = _televisionScope(context);
    if (scope == null || !node.ancestors.contains(scope)) return;
    _lastControl[current] = WeakReference(node);
  }

  void _focusChanged() {
    _rememberFocus();
    final route = _top;
    // A current, explicitly focusing popup must own the remote. An opener
    // may disappear during an async dialog preflight (e.g. update notice),
    // allowing the background page to reclaim focus after the initial push.
    if (route is! PopupRoute<dynamic> ||
        !route.isCurrent ||
        !route.requestFocus)
      return;
    final context = route.subtreeContext;
    if (context == null || !context.mounted) return;
    final scope = _televisionScope(context);
    if (scope == null) return;
    final primary = FocusManager.instance.primaryFocus;
    if (primary == scope || (primary?.ancestors.contains(scope) ?? false))
      return;
    if (!identical(_pending, route)) _watch(route);
    // A real escaped-focus event warrants one frame, not continual polling.
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (!_listening) {
      _listening = true;
      FocusManager.instance.addListener(_focusChanged);
    }
    if (previousRoute != null) _rememberFocus(previousRoute);
    _top = route;
    // The existing root shell deliberately selects its active rail item.
    if (previousRoute != null) _watch(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) _lastControl.remove(oldRoute);
    if (identical(oldRoute, _top) && newRoute != null) {
      _top = newRoute;
      _watch(newRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _lastControl.remove(route);
    _top = previousRoute;
    _clear();
    // Normally Flutter restores the opener. A few dialogs explicitly clear
    // their caller's FocusScope before pushing, so recover the last actual
    // control only if the returning route is still left at its scope.
    final remembered = _lastControl[previousRoute];
    if (previousRoute != null && remembered?.target != null) {
      _watch(previousRoute, restore: remembered);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _lastControl.remove(route);
    if (identical(route, _pending)) _clear();
    if (identical(route, _top)) _top = previousRoute;
  }

  void dispose() {
    _clear();
    _top = null;
    _lastControl.clear();
    if (_listening) FocusManager.instance.removeListener(_focusChanged);
    _listening = false;
  }

  void _clear() {
    _pending = null;
    _restoreTarget = null;
    _waiting.remove(this);
  }

  void _watch(Route<dynamic> route, {WeakReference<FocusNode>? restore}) {
    _clear();
    if (route is! ModalRoute<dynamic> || !route.requestFocus) return;
    _pending = route;
    _restoreTarget = restore;
    _waiting.add(this);
    if (!_frameObserverInstalled) {
      _frameObserverInstalled = true;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        if (_waiting.isEmpty) return;
        // Wait only on real rendered frames, including asynchronous menu
        // contents. No timer, polling, or additional frames while loading.
        SchedulerBinding.instance.addPostFrameCallback((_) {
          for (final observer in _waiting.toList()) {
            observer._tryInitialFocus();
          }
        });
      });
    }
  }

  void _tryInitialFocus() {
    final route = _pending;
    if (route == null || !route.isCurrent) {
      _clear();
      return;
    }
    final context = route.subtreeContext;
    if (context == null ||
        !context.mounted ||
        route.animation?.status != AnimationStatus.completed)
      return;
    final scope = _televisionScope(context);
    if (scope == null) {
      _clear();
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    // Don't steal focus from an explicit autofocus target, interactive reader,
    // fullscreen canvas, or a control the user has already reached.
    final ownsFocus =
        primary == scope || (primary?.ancestors.contains(scope) ?? false);
    if (primary != null && primary is! FocusScopeNode && ownsFocus) {
      _clear();
      return;
    }
    // Only a current popup that explicitly requests focus may reclaim it
    // from an underlying control. Full routes and non-focusing overlays keep
    // their existing focus contract; no background focus is ever requested.
    if (!ownsFocus && (route is! PopupRoute<dynamic> || !route.requestFocus))
      return;
    if (_restoreTarget != null) {
      final opener = _restoreTarget!.target;
      _clear();
      if (opener != null &&
          opener.ancestors.contains(scope) &&
          _visibleControl(opener, initial: false))
        opener.requestFocus();
      return;
    }
    final candidates = scope.traversalDescendants.where(
      (node) => _visibleControl(node),
    );
    if (candidates.isEmpty) {
      if (!ownsFocus && scope.canRequestFocus) scope.requestFocus();
      return;
    }
    // Scaffold builds bottom controls before its body. Reading order chooses
    // the first visible body control instead of a footer action.
    final target = _InitialReadingOrder().order(candidates, scope).first;
    _clear();
    target.requestFocus();
  }
}

FocusScopeNode? _televisionScope(BuildContext context) {
  try {
    // This observer runs outside build; don't register inherited dependencies.
    final media = context.getInheritedWidgetOfExactType<MediaQuery>()?.data;
    return media?.navigationMode == NavigationMode.directional
        ? FocusScope.of(context, createDependency: false)
        : null;
  } on FlutterError {
    return null;
  }
}

/// Restore an actionable control after a television-only fullscreen reveal.
/// Use the same visibility checks and reading order as ordinary route entry.
bool focusFirstVisibleTelevisionDescendant(FocusNode root) {
  final scope = root.enclosingScope;
  if (scope == null || !root.hasPrimaryFocus) return false;
  var candidates = root.traversalDescendants.where(_visibleControl).toList();
  if (candidates.isEmpty) {
    candidates = root.traversalDescendants
        .where((node) => _visibleControl(node, initial: false)).toList();
  }
  if (candidates.isNotEmpty) {
    _InitialReadingOrder().order(candidates, scope).first.requestFocus();
    return true;
  }
  return false;
}

class _InitialReadingOrder extends ReadingOrderTraversalPolicy {
  Iterable<FocusNode> order(
    Iterable<FocusNode> candidates,
    FocusScopeNode scope,
  ) => sortDescendants(candidates, scope);
}

bool _visibleControl(FocusNode node, {bool initial = true}) {
  final context = node.context;
  if (node is FocusScopeNode ||
      context == null ||
      !context.mounted ||
      !node.canRequestFocus ||
      node.skipTraversal)
    return false;
  try {
    // Don't initially focus the Back/help affordances or a raw text editor. TV
    // search traversal stops are not editors: they require explicit Select.
    if (context.widget is EditableText ||
        context.findAncestorWidgetOfExactType<EditableText>() != null ||
        context.findAncestorWidgetOfExactType<TextField>() != null ||
        context.findAncestorWidgetOfExactType<TextFormField>() != null ||
        (initial && context.findAncestorWidgetOfExactType<AppBar>() != null))
      return false;
    final render = context.findRenderObject();
    if (render is! RenderBox || !render.attached || !render.hasSize)
      return false;
    final bounds = node.rect;
    if (!bounds.isFinite || bounds.width < 8 || bounds.height < 8) return false;
    for (
      RenderObject? ancestor = render;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (!ancestor.attached ||
          (ancestor is RenderOffstage && ancestor.offstage) ||
          (ancestor is RenderOpacity && ancestor.opacity == 0) ||
          (ancestor is RenderAnimatedOpacity && ancestor.opacity.value == 0))
        return false;
      if (ancestor is RenderAbstractViewport ||
          ancestor is RenderClipRect ||
          ancestor is RenderClipRRect) {
        final clip = MatrixUtils.transformRect(
          ancestor.getTransformTo(null),
          ancestor.paintBounds,
        );
        if (!clip.contains(bounds.center)) return false;
      }
    }
    return true;
  } on FlutterError {
    return false;
  }
}
