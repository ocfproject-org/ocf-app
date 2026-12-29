// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
              child: child,
            );
          },
        ),
      ),
    );
  }
}

/// A single-line search field must not trap a four-way television remote.
/// Use the normal editor on handheld and desktop layouts; on TV, vertical
/// arrows leave the editor (horizontal arrows still move the text cursor),
/// and the IME Search action moves to the next visible control.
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
  final _focus = FocusNode(debugLabel: 'TV search field');
  late final _ownedController = TextEditingController(text: widget.initialValue);
  TextEditingController get _controller => widget.controller ?? _ownedController;

  void _complete() {
    _controller.clearComposing();
    if (!_focus.focusInDirection(TraversalDirection.down) && !_focus.nextFocus()) {
      _focus.unfocus();
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _ownedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tv = MediaQuery.navigationModeOf(context) == NavigationMode.directional;
    final field = TextField(
      focusNode: _focus,
      controller: _controller,
      decoration: widget.decoration,
      enabled: widget.enabled,
      textInputAction: tv ? TextInputAction.search : widget.textInputAction,
      onEditingComplete: tv ? _complete : null,
      onChanged: widget.onChanged,
    );
    if (!tv) return field;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
          TraversalDirection.down, ignoreTextFields: false),
        SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
          TraversalDirection.up, ignoreTextFields: false),
      },
      child: field,
    );
  }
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
