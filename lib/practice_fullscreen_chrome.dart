// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';
import 'desktop_guided_viewport.dart' show desktopGuidedHostProof, desktopGuidedHostProduction;
import 'tv_route_focus.dart';

const _practiceSystemBars = MethodChannel('org.ocfproject.ocf.labs/system-bars');

/// Desktop Flutter's platform BackButtonIcon omits its semantic label.
/// Keep the native back behavior/appearance and provide the localized name.
Widget practiceLabeledBackButton(BuildContext context, {VoidCallback? onPressed}) {
  if (defaultTargetPlatform != TargetPlatform.linux &&
      defaultTargetPlatform != TargetPlatform.windows) {
    return BackButton(onPressed: onPressed);
  }
  final label = MaterialLocalizations.of(context).backButtonTooltip;
  // Expose the actual callback on the one named desktop button, just as
  // the other guided chrome controls do. The nested Box's native AT-SPI
  // Back node otherwise has a button role but no available action.
  final button = practiceDesktopIconButton(
    tooltip: label,
    icon: Icon(Icons.arrow_back, semanticLabel: label),
    onPressed: onPressed ?? () => Navigator.maybePop(context),
  );
  if (!desktopGuidedHostProof || desktopGuidedHostProduction ||
      defaultTargetPlatform != TargetPlatform.linux) return button;
  final route = ModalRoute.of(context);
  final mode = switch (route?.settings.name) {
    'play/visual-practice-labs/box' => 'box',
    'play/visual-practice-labs/box-3d' => 'box-3d',
    _ => null,
  };
  if (mode == null || route == null) return button;
  // Only the isolated native proof build, and only the two real Box routes.
  // The Linux accessibility bridge has neither action nor component geometry
  // for the nested Back control. Observe its actual current RenderBox in
  // physical client pixels; the host still must match the owned window and
  // visible semantic control and perform a real pointer click and route readback.
  return AnimatedBuilder(animation: Listenable.merge([route.animation, route.secondaryAnimation]),
      child: button, builder: (buttonContext, child) {
    final current = ModalRoute.isCurrentOf(buttonContext) == true;
    if (current) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!buttonContext.mounted || ModalRoute.isCurrentOf(buttonContext) != true ||
          route.animation?.status != AnimationStatus.completed ||
          route.secondaryAnimation?.status != AnimationStatus.dismissed) return;
      final box = buttonContext.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return;
      final view = View.of(buttonContext);
      final dpr = view.devicePixelRatio;
      final a = box.localToGlobal(Offset.zero) * dpr;
      final b = box.localToGlobal(Offset(box.size.width, 0)) * dpr;
      final c = box.localToGlobal(Offset(0, box.size.height)) * dpr;
      final v = view.physicalSize;
      if (![a.dx,a.dy,b.dx,b.dy,c.dx,c.dy,v.width,v.height].every((n) => n.isFinite) ||
          (a.dy-b.dy).abs()>.5 || (a.dx-c.dx).abs()>.5) return;
      final l=a.dx.round(), t=a.dy.round(), r=b.dx.round(), bottom=c.dy.round();
      final vw=v.width.round(), vh=v.height.round();
      if (l<0 || t<0 || r-l<16 || bottom-t<16 || r-l>128 || bottom-t>128 ||
          r>vw || bottom>vh || vw>4096 || vh>4096) return;
      debugPrint('OCF_GUIDED_BOX_BACK_RECT $mode $l,$t,${r-l},${bottom-t},$vw,$vh');
    });
    return child!;
  });
}

/// A changing visual elapsed-time label needs its own desktop semantic
/// node, rather than merging into the surrounding lesson/scroll controls.
/// Retain the exact visible text, its layout, and mobile behavior.
Widget practiceDesktopClock(Text text) {
  if (defaultTargetPlatform != TargetPlatform.linux &&
      defaultTargetPlatform != TargetPlatform.windows) return text;
  final label = text.data;
  if (label == null) return text;
  return Semantics(container: true, excludeSemantics: true, label: label, child: text);
}

/// Desktop AT-SPI can expose the labeled Icon child without the actual
/// button role or action. Give the real IconButton one explicit accessible
/// node on desktop, preserving pointer, keyboard and tooltip behavior.
Widget practiceDesktopIconButton({
  Key? key,
  required String tooltip,
  required VoidCallback? onPressed,
  required Widget icon,
  Color? color,
}) {
  final button = IconButton(
    key: key, tooltip: tooltip, onPressed: onPressed, icon: icon, color: color,
  );
  if (defaultTargetPlatform != TargetPlatform.linux &&
      defaultTargetPlatform != TargetPlatform.windows) {
    return button;
  }
  return Semantics(
    container: true,
    excludeSemantics: true,
    label: tooltip,
    button: true,
    enabled: onPressed != null,
    onTap: onPressed,
    child: button,
  );
}

/// Leave standard automatic leading behavior alone outside desktop routes.
Widget? practiceDesktopLeading(BuildContext context) {
  if ((defaultTargetPlatform == TargetPlatform.linux ||
       defaultTargetPlatform == TargetPlatform.windows) &&
      ModalRoute.of(context)?.canPop == true) {
    return practiceLabeledBackButton(context);
  }
  return null;
}

/// Window chrome is owned only by the current, foreground fullscreen route.
/// The existing Android Visualizer channel hides both status and navigation
/// bars, with transient bars available by edge swipe. No app audio is touched.
class PracticeImmersiveScope extends StatefulWidget {
  const PracticeImmersiveScope({super.key, required this.fullscreen, required this.child});
  final bool fullscreen;
  final Widget child;
  @override
  State<PracticeImmersiveScope> createState() => _PracticeImmersiveScopeState();
}

class _PracticeImmersiveScopeState extends State<PracticeImmersiveScope>
    with WidgetsBindingObserver {
  static _PracticeImmersiveScopeState? _owner;
  bool _foreground = true, _current = true, _accessible = false, _keyboard = false;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _accessible = MediaQuery.accessibleNavigationOf(context);
    _keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    _sync();
  }

  @override
  void didUpdateWidget(covariant PracticeImmersiveScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _set(bool value) => unawaited(_practiceSystemBars.invokeMethod<void>(
    'immersive', value,
  ).catchError((Object _) {
    // Other platforms and builds without the optional channel keep their bars.
  }));

  void _sync() {
    final shouldHide = widget.fullscreen && _foreground && _current &&
        !_accessible && !_keyboard;
    if (shouldHide) {
      final hadOwner = _owner != null;
      _owner = this;
      if (!hadOwner) _set(true);
    } else if (identical(_owner, this)) {
      _owner = null;
      _set(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (identical(_owner, this)) {
      _owner = null;
      _set(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Fullscreen imagery fills the window including cutouts; only the controls
/// reserve gesture/cutout space. Non-fullscreen layout is unchanged.
EdgeInsets practiceOverlayInsets(BuildContext context) {
  final media = MediaQuery.of(context);
  final safe = media.viewPadding;
  final gestures = media.systemGestureInsets;
  return EdgeInsets.fromLTRB(
    safe.left > gestures.left ? safe.left : gestures.left,
    safe.top > gestures.top ? safe.top : gestures.top,
    safe.right > gestures.right ? safe.right : gestures.right,
    safe.bottom > gestures.bottom ? safe.bottom : gestures.bottom,
  );
}

class PracticeOverlayInsets extends StatelessWidget {
  const PracticeOverlayInsets({super.key, required this.fullscreen,
    this.top = true, this.bottom = true, required this.child});
  final bool fullscreen, top, bottom;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!fullscreen) return child;
    final safe = practiceOverlayInsets(context);
    // An overlay already owns these physical insets. Its nested AppBar or
    // SafeArea must not reserve the same padding again inside a fixed-height
    // toolbar: that clips its title, Back button and actions on Android.
    // If top/bottom are delegated to Scaffold, leave those insets intact.
    return Padding(
      padding: EdgeInsets.fromLTRB(safe.left, top ? safe.top : 0,
        safe.right, bottom ? safe.bottom : 0),
      child: MediaQuery.removePadding(
        context: context, removeLeft: true, removeRight: true,
        removeTop: top, removeBottom: bottom, child: child,
      ),
    );
  }
}

/// A stable visual slot with optional controls above and below. Switching to
/// fullscreen overlays both controls instead of resizing or remounting art.
class PracticeStageLayout extends StatelessWidget {
  const PracticeStageLayout({super.key, required this.fullscreen,
    required this.controlsVisible, required this.visual,
    required this.top, required this.bottom,
    this.topFraction = .65, this.bottomFraction = .45});
  final bool fullscreen, controlsVisible;
  final Widget visual, top, bottom;
  final double topFraction, bottomFraction;
  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
    // A TV remote can focus native viewer controls behind the overlay. While
    // controls are visible, give both layers distinct screen space on TV.
    // Touch/desktop fullscreen remains an overlay; hidden TV chrome restores
    // the entire stage.
    delegate: _PracticeStageDelegate(
      fullscreen &&
          !(controlsVisible &&
              MediaQuery.navigationModeOf(context) == NavigationMode.directional),
      topFraction, bottomFraction,
    ),
    children: [
      LayoutId(id: 0, child: visual),
      LayoutId(id: 1, child: PracticeChromeVisibility(visible: controlsVisible,
        child: PracticeOverlayInsets(fullscreen: fullscreen, bottom: false,
          child: top))),
      LayoutId(id: 2, child: PracticeChromeVisibility(visible: controlsVisible,
        child: PracticeOverlayInsets(fullscreen: fullscreen, top: false,
          child: bottom))),
    ],
  );
}

class _PracticeStageDelegate extends MultiChildLayoutDelegate {
  _PracticeStageDelegate(this.fullscreen, this.topFraction, this.bottomFraction);
  final bool fullscreen;
  final double topFraction, bottomFraction;
  @override
  void performLayout(Size size) {
    final top = layoutChild(1, BoxConstraints(minWidth: size.width,
      maxWidth: size.width, maxHeight: size.height * topFraction));
    final bottom = layoutChild(2, BoxConstraints(minWidth: size.width,
      maxWidth: size.width, maxHeight: (size.height * bottomFraction)
        .clamp(0.0, fullscreen ? size.height : size.height - top.height).toDouble()));
    final height = fullscreen ? size.height :
        (size.height - top.height - bottom.height).clamp(0.0, size.height).toDouble();
    layoutChild(0, BoxConstraints.tight(Size(size.width, height)));
    positionChild(0, Offset(0, fullscreen ? 0 : top.height));
    positionChild(1, Offset.zero);
    positionChild(2, Offset(0, size.height - bottom.height));
  }
  @override
  bool shouldRelayout(covariant _PracticeStageDelegate oldDelegate) =>
      fullscreen != oldDelegate.fullscreen || topFraction != oldDelegate.topFraction ||
      bottomFraction != oldDelegate.bottomFraction;
}

/// Transport callbacks may consult this as defense-in-depth against a late
/// platform-view click that bypasses the normal Flutter pointer hit test.
class PracticeChromeActionGate {
  bool _interactive = true, _authorized = true;
  bool get allowsControlActions => _interactive && _authorized;
  void _set(bool interactive, {required bool authorized}) {
    _interactive = interactive;
    _authorized = authorized;
  }
  void _authorize() {
    if (_interactive) _authorized = true;
  }
}

/// Keeps presentation chrome independent of the visual surface and playback.
/// Entering fullscreen starts a fresh three-second inactivity window; only
/// chrome visibility changes, never the mounted canvas or media transport.
class PracticeFullscreenChrome extends StatefulWidget {
  const PracticeFullscreenChrome({
    super.key,
    required this.fullscreen,
    required this.builder,
    this.actionGate,
  });

  final PracticeChromeActionGate? actionGate;
  final bool fullscreen;
  final Widget Function(BuildContext context, bool controlsVisible) builder;

  @override
  State<PracticeFullscreenChrome> createState() => _PracticeFullscreenChromeState();
}

class _PracticeFullscreenChromeState extends State<PracticeFullscreenChrome> {
  final _focus = TelevisionPassiveSurfaceFocusNode(debugLabel: 'Guided visual practice');
  final _pointers = <int>{};
  Timer? _timer, _interactionGuard;
  bool _visible = true, _accessible = false, _current = true;
  bool _revealOnRelease = false, _interactive = true;

  bool get _keyboardFocus => _focus.hasFocus && !_focus.hasPrimaryFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
    FocusManager.instance.addHighlightModeListener(_highlightChanged);
  }

  void _focusChanged() {
    if (_keyboardFocus) {
      if (_interactive) widget.actionGate?._authorize();
      _show();
    } else {
      _arm();
    }
  }

  void _highlightChanged(FocusHighlightMode _) => _focusChanged();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _accessible = MediaQuery.accessibleNavigationOf(context);
    _current = ModalRoute.isCurrentOf(context) ?? true;
    if (_accessible || !_current) {
      _interactionGuard?.cancel();
      _visible = true;
      _interactive = true;
      widget.actionGate?._set(true, authorized: true);
    }
    _arm();
  }

  @override
  void didUpdateWidget(covariant PracticeFullscreenChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.fullscreen != oldWidget.fullscreen) {
      _interactionGuard?.cancel();
      _visible = true;
      _interactive = true;
      widget.actionGate?._set(true, authorized: true);
      _pointers.clear();
      _revealOnRelease = false;
      _arm();
    }
  }

  void _arm() {
    _timer?.cancel();
    if (!widget.fullscreen || !_visible || _accessible || !_current ||
        _keyboardFocus || _pointers.isNotEmpty) return;
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() {
        _visible = false;
        _interactive = false;
        widget.actionGate?._set(false, authorized: false);
      });
    });
  }

  void _show({bool afterRevealGesture = false}) {
    if (!_visible && _revealOnRelease && _pointers.isNotEmpty) return;
    if (!_visible && mounted) {
      _interactionGuard?.cancel();
      final guarded = afterRevealGesture && !_accessible;
      setState(() {
        _visible = true;
        _interactive = !guarded;
        widget.actionGate?._set(!guarded, authorized: !guarded);
      });
      if (guarded) {
        // Android can replay a hybrid-platform-view tap after the original
        // pointer-up. Reveal visually now, but the newly visible buttons may
        // not receive replayed input during the entrance fade. A later
        // deliberate tap on fully revealed controls works normally.
        _interactionGuard = Timer(const Duration(milliseconds: 240), () {
          if (mounted && _visible) setState(() {
            _interactive = true;
            // Keep the hybrid mobile replay defense: its reveal gesture can
            // deliver a delayed onPressed after the original pointer-up.
            // Linux/Windows use a Flutter Texture, not that hybrid surface;
            // a real independent assistive-technology action must work once
            // the fade settles, without an extra physical pointer gesture.
            final desktopTexture = defaultTargetPlatform == TargetPlatform.linux ||
                defaultTargetPlatform == TargetPlatform.windows;
            widget.actionGate?._set(true, authorized: desktopTexture);
          });
        });
      }
    }
    _arm();
  }

  void _restoreTvControlAfterReveal([int remainingFrames = 4]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_visible || !_focus.hasPrimaryFocus) return;
      if (!focusFirstVisibleTelevisionDescendant(_focus) && remainingFrames > 0) {
        // AnimatedOpacity begins at zero. Observe the real fade frames until
        // a control is visible; don't focus hidden controls or poll a timer.
        _restoreTvControlAfterReveal(remainingFrames - 1);
      }
    });
  }

  void _pointerEnd(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty && _revealOnRelease) {
      _revealOnRelease = false;
      // Android hybrid platform views can change the Flutter hit target
      // within a pointer sequence when chrome is rebuilt on pointer down.
      // Keep hidden controls excluded until the entire reveal gesture ends.
      // Native canvas orbit/pinch still receives all of its original events.
      scheduleMicrotask(() {
        if (mounted && _pointers.isEmpty) _show(afterRevealGesture: true);
      });
    } else {
      _arm();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _interactionGuard?.cancel();
    widget.actionGate?._set(false, authorized: false);
    FocusManager.instance.removeListener(_focusChanged);
    FocusManager.instance.removeHighlightModeListener(_highlightChanged);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PracticeImmersiveScope(
    fullscreen: widget.fullscreen,
    child: Focus(
    focusNode: _focus,
    // On television the ordinary guided page must open on an actionable
    // control, not the invisible whole-stage key sink. Keep the fullscreen
    // reveal sink available without inserting it into D-pad traversal.
    autofocus: widget.fullscreen ||
        MediaQuery.navigationModeOf(context) != NavigationMode.directional,
    skipTraversal: MediaQuery.navigationModeOf(context) == NavigationMode.directional,
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent) return KeyEventResult.ignored;
      if (!widget.fullscreen || _visible) {
        if (_interactive) widget.actionGate?._authorize();
        return KeyEventResult.ignored;
      }
      if (event.logicalKey == LogicalKeyboardKey.tab ||
          event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.space ||
          (MediaQuery.navigationModeOf(context) == NavigationMode.directional &&
              const [LogicalKeyboardKey.select, LogicalKeyboardKey.arrowUp,
                LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowLeft,
                LogicalKeyboardKey.arrowRight].contains(event.logicalKey))) {
        _show();
        if (MediaQuery.navigationModeOf(context) == NavigationMode.directional) {
          _restoreTvControlAfterReveal();
        }
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _pointers.add(event.pointer);
        if (widget.fullscreen && !_visible) {
          _revealOnRelease = true;
          _timer?.cancel();
        } else {
          if (_interactive) widget.actionGate?._authorize();
          _show();
        }
      },
      onPointerUp: _pointerEnd,
      onPointerCancel: _pointerEnd,
      onPointerHover: (_) => _show(),
      onPointerSignal: (_) => _show(),
      child: _PracticeChromeInteraction(
        allowed: !widget.fullscreen || _interactive,
        child: widget.builder(context, !widget.fullscreen || _visible),
      ),
    ),
  ));
}

/// Separate visual reveal from control hit testing during native input replay.
class _PracticeChromeInteraction extends InheritedWidget {
  const _PracticeChromeInteraction({required this.allowed, required super.child});
  final bool allowed;
  static bool allowedOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_PracticeChromeInteraction>()?.allowed ?? true;
  @override
  bool updateShouldNotify(_PracticeChromeInteraction oldWidget) =>
      allowed != oldWidget.allowed;
}

/// Excludes hidden controls from hit testing, focus, and accessibility without
/// unmounting them. This is important for in-session sliders and native views.
class PracticeChromeVisibility extends StatelessWidget {
  const PracticeChromeVisibility({
    super.key,
    required this.visible,
    required this.child,
  });
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    final interactive = visible && _PracticeChromeInteraction.allowedOf(context);
    return IgnorePointer(
      ignoring: !interactive,
      child: ExcludeFocus(
        excluding: !interactive,
        child: ExcludeSemantics(
          excluding: !interactive,
          child: AnimatedOpacity(
            duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
            opacity: visible ? 1 : 0,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// In compact or enlarged-text practice windows, keep every transport control
/// reachable without letting a populated footer occupy the entire viewport.
class PracticeCompactBottomBar extends StatelessWidget {
  const PracticeCompactBottomBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.height >= 600 ||
        (media.size.height >= 540 && media.textScaler.scale(16) < 24)) {
      return child;
    }
    final available = (media.size.height - media.padding.vertical -
        media.viewInsets.bottom).clamp(0.0, media.size.height).toDouble();
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: available * .45),
        child: SingleChildScrollView(child: child),
      ),
    );
  }
}

/// Shared lightweight practice scaffold. The regular layout is unchanged;
/// fullscreen controls overlay the whole body and never resize it when hidden.
class PracticeFullscreenScaffold extends StatelessWidget {
  const PracticeFullscreenScaffold({
    super.key,
    required this.fullscreen,
    required this.onExitFullscreen,
    required this.appBar,
    required this.body,
    this.bottomNavigationBar,
  });

  final bool fullscreen;
  final VoidCallback onExitFullscreen;
  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !fullscreen,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && fullscreen) onExitFullscreen();
    },
    child: PracticeFullscreenChrome(
      fullscreen: fullscreen,
      builder: (context, visible) => Scaffold(
        extendBody: fullscreen,
        extendBodyBehindAppBar: fullscreen,
        appBar: PreferredSize(
          preferredSize: appBar.preferredSize,
          child: PracticeChromeVisibility(visible: visible,
            child: PracticeOverlayInsets(fullscreen: fullscreen, top: false, bottom: false,
              child: appBar)),
        ),
        body: Builder(builder: (bodyContext) {
          final media = MediaQuery.of(bodyContext);
          return MediaQuery(data: fullscreen ? media.removePadding(
            removeTop: true, removeBottom: true, removeLeft: true, removeRight: true,
          ) : media, child: body);
        }),
        bottomNavigationBar: bottomNavigationBar == null ? null :
            PracticeChromeVisibility(visible: visible,
              child: PracticeOverlayInsets(fullscreen: fullscreen, top: false,
                child: PracticeCompactBottomBar(child: bottomNavigationBar!))),
      ),
    ),
  );
}
