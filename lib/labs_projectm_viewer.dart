// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  final _focus = FocusNode(debugLabel: 'Eyes Open canvas');
  Timer? _timer;
  bool _visible = true;
  bool _assisted = false;
  bool _containsControlFocus = false;

  @override
  void initState() {
    super.initState();
    _setImmersive(true);
    FocusManager.instance.addListener(_focusChanged);
    widget.menuOpen.addListener(_arm);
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
    _arm();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _assisted = MediaQuery.accessibleNavigationOf(context);
    if (_assisted) _visible = true;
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

  void _show() {
    if (!_visible) setState(() => _visible = true);
    _arm();
  }

  @override
  void dispose() {
    _setImmersive(false);
    _timer?.cancel();
    FocusManager.instance.removeListener(_focusChanged);
    widget.menuOpen.removeListener(_arm);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff0e1320),
    body: Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (_visible || event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        final directional =
            MediaQuery.navigationModeOf(context) == NavigationMode.directional;
        // A TV remote has no touch surface or Tab key. The first directional
        // or select press reveals hidden chrome; the next can move/activate
        // a control without changing audio or starting a visual effect.
        if (key == LogicalKeyboardKey.tab ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.space ||
            (directional &&
                const [
                  LogicalKeyboardKey.select,
                  LogicalKeyboardKey.arrowUp,
                  LogicalKeyboardKey.arrowDown,
                  LogicalKeyboardKey.arrowLeft,
                  LogicalKeyboardKey.arrowRight,
                ].contains(key))) {
          _show();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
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
                onTap: _show,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _show,
                ),
              ),
            if (_visible)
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
