// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'visual_guided_pacing.dart';

/// One native viewer's remote entry, explicit exit, and restored Flutter focus.
/// The touch UI and its platform view are byte-for-byte unchanged when the
/// application is not in Android television directional navigation mode.
final class GuidedTvRemoteController extends ChangeNotifier {
  final FocusNode focus = FocusNode(debugLabel: 'Detailed viewer remote entry');
  MethodChannel? _channel;
  bool _active = false, _entering = false, _disposed = false;
  bool get active => _active;
  bool get entering => _entering;
  void bind(int id) {
    if (_disposed) return;
    _channel?.setMethodCallHandler(null);
    if (_active || _entering) _restore();
    final channel = MethodChannel('org.ocfproject.ocf/guided-tv-remote/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'exit' && identical(channel, _channel) && !_disposed)
        _restore();
    });
  }

  Future<void> enter() async {
    final channel = _channel;
    if (channel == null || _active || _entering || _disposed) return;
    _entering = true;
    notifyListeners();
    try {
      final entered = await channel.invokeMethod<bool>('enter') == true;
      if (!_disposed && identical(channel, _channel)) {
        _active = entered;
      }
    } catch (_) {
    } finally {
      if (!_disposed) {
        _entering = false;
        notifyListeners();
      }
    }
  }

  void _restore() {
    _active = false;
    _entering = false;
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed && focus.context != null) focus.requestFocus();
    });
  }

  Future<void> leave() async {
    if (_disposed || (!_active && !_entering)) return;
    try {
      await _channel?.invokeMethod<bool>('leave');
    } catch (_) {
    } finally {
      if (!_disposed) _restore();
    }
  }

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (!_active) return KeyEventResult.ignored;
    final key = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => 'up',
      LogicalKeyboardKey.arrowDown => 'down',
      LogicalKeyboardKey.arrowLeft => 'left',
      LogicalKeyboardKey.arrowRight => 'right',
      LogicalKeyboardKey.select ||
      LogicalKeyboardKey.enter ||
      LogicalKeyboardKey.numpadEnter => 'select',
      LogicalKeyboardKey.escape || LogicalKeyboardKey.goBack => 'back',
      _ => null,
    };
    if (key == null) return KeyEventResult.ignored;
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      unawaited(_send(key, event is KeyRepeatEvent ? 6 : 0));
    }
    return KeyEventResult.handled;
  }

  Future<void> _send(String key, int repeat) async {
    try {
      await _channel?.invokeMethod<bool>('key', {'key': key, 'repeat': repeat});
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _channel?.setMethodCallHandler(null);
    focus.dispose();
    super.dispose();
  }
}

class GuidedTvRemoteSurface extends StatelessWidget {
  const GuidedTvRemoteSurface({
    super.key,
    required this.controller,
    required this.ready,
    required this.child,
    this.enabled = true,
  });
  final GuidedTvRemoteController controller;
  final bool ready;
  final bool enabled;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!enabled ||
        MediaQuery.navigationModeOf(context) != NavigationMode.directional)
      return child;
    String t(String en, String es, String pt, String fr, String zh) =>
        pacingCopy(context, en, es, pt, fr, zh);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => PopScope(
        canPop: !controller.active && !controller.entering,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) unawaited(controller.leave());
        },
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: controller.key,
          child: Column(
            children: [
              OutlinedButton.icon(
                key: const Key('guided-tv-remote-entry'),
                focusNode: controller.focus,
                onPressed: !ready || controller.entering
                    ? null
                    : controller.active
                    ? controller.leave
                    : controller.enter,
                icon: const Icon(Icons.settings_remote),
                label: Text(
                  controller.active
                      ? t(
                          'Viewer controls active · Back to exit',
                          'Controles activos · Atrás para salir',
                          'Controles ativos · Voltar para sair',
                          'Commandes actives · Retour pour quitter',
                          '查看器控制已启用 · 返回退出',
                        )
                      : t(
                          'Viewer controls (remote)',
                          'Controles del visor (mando)',
                          'Controles do visor (controle)',
                          'Commandes du viseur (télécommande)',
                          '查看器控制（遥控器）',
                        ),
                ),
              ),
              Expanded(
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  descendantsAreTraversable: false,
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
