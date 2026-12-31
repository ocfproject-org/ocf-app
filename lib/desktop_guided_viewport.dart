// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'desktop_guided_documents.dart';

const desktopGuidedHostChannel = MethodChannel(
  'org.ocfproject.ocf/desktop-guided-native',
);
// Independent opt-in: ordinary builds never enable an unqualified desktop host.
const desktopGuidedHostProof = bool.fromEnvironment(
  'OCF_DESKTOP_GUIDED_HOST_PROOF',
);
const desktopGuidedHostProduction = bool.fromEnvironment(
  'OCF_DESKTOP_GUIDED_HOST_PRODUCTION',
);
const desktopGuidedHostMarked =
    desktopGuidedHostProof != desktopGuidedHostProduction;

Future<bool> desktopGuidedHostAvailable() async {
  if (!desktopGuidedHostMarked || !(Platform.isLinux || Platform.isWindows)) {
    return false;
  }
  try {
    return await desktopGuidedHostChannel.invokeMethod<Object?>(
          desktopGuidedHostProduction ? 'productionCapability' : 'capability',
        ) ==
        true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// The real approved WebGL scene is rendered by the native browser host into
/// an external texture. Flutter therefore retains clipping, foreground and
/// fullscreen chrome ordering; no HWND/GTK overlay can cover other controls.
class DesktopGuidedViewport extends StatefulWidget {
  const DesktopGuidedViewport({
    super.key,
    required this.viewType,
    required this.creationParams,
    required this.onCreated,
    this.onUnavailable,
  });

  final String viewType;
  final Map<String, Object> creationParams;
  final ValueChanged<int> onCreated;
  final VoidCallback? onUnavailable;

  @override
  State<DesktopGuidedViewport> createState() => _DesktopGuidedViewportState();
}

class _DesktopGuidedViewportState extends State<DesktopGuidedViewport>
    with WidgetsBindingObserver {
  final _focus = FocusNode(debugLabel: 'Detailed visual surface');
  int? _id, _texture;
  bool _failed = false, _creating = false, _visible = true;
  int _generation = 0;
  Size? _sentSize;
  bool? _sentVisible;
  DesktopGuidedDocuments? _documents;
  MethodChannel? _documentChannel, _view;
  Timer? _poll;
  bool _polling = false;
  final Map<int, int> _buttons = {};
  final _proofStages = <String>{};
  void _proofStage(String stage) {
    if (desktopGuidedHostProof && !desktopGuidedHostProduction &&
        Platform.isLinux && _proofStages.add(stage)) {
      debugPrint('OCF_GUIDED_VIEWPORT_STAGE $stage');
    }
  }


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _visible =
        state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    if (!_visible) {
      _buttons.clear();
      _focus.unfocus();
    }
    _scheduleLayout();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleLayout();
  }

  void _scheduleLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_layout());
    });
  }

  Future<void> _layout() async {
    if (_failed || !mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) {
      _proofStage('layout-no-bounds');
      return;
    }
    final logical = box.size;
    if (logical.width < 2 || logical.height < 2) {
      _proofStage('layout-too-small');
      return;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final scale = math.min(
      dpr,
      math.min(1920.0 / logical.width, 1080.0 / logical.height),
    );
    final size = Size(
      math.max(2, (logical.width * scale).round()).toDouble(),
      math.max(2, (logical.height * scale).round()).toDouble(),
    );
    final visible = _visible && (ModalRoute.isCurrentOf(context) ?? true);
    if (_id == null) {
      if (_creating || !visible) {
        _proofStage(_creating ? 'create-pending' : 'layout-not-current');
        return;
      }
      _proofStage('create-start');
      _creating = true;
      final generation = _generation;
      try {
        final result = await desktopGuidedHostChannel
            .invokeMapMethod<String, Object?>('create', {
              'viewType': widget.viewType,
              'creationParams': widget.creationParams,
              'width': size.width.toInt(),
              'height': size.height.toInt(),
            });
        _proofStage('create-reply');
        final id = result?['id'], texture = result?['textureId'];
        if (id is! int || id < 0 || texture is! int || texture < 0) {
          throw const FormatException('Invalid desktop renderer identity');
        }
        if (!mounted || generation != _generation) {
          await desktopGuidedHostChannel.invokeMethod<void>('dispose', id);
          return;
        }
        _id = id;
        _sentSize = size;
        _sentVisible = true;
        _view = MethodChannel('${widget.viewType}/$id');
        if (widget.viewType == 'org.ocfproject.ocf.labs/light-and-box' &&
            widget.creationParams['mode'] == 'box') {
          final docs = DesktopGuidedDocuments(id, _view!);
          _documents = docs;
          _documentChannel =
              MethodChannel('org.ocfproject.ocf/desktop-guided-documents/$id')
                ..setMethodCallHandler((call) async {
                  if (call.method != 'operate' || call.arguments is! String) {
                    throw MissingPluginException();
                  }
                  return docs.operate(call.arguments as String);
                });
          _poll = Timer.periodic(const Duration(milliseconds: 250), (_) {
            unawaited(_takeDocumentRequest());
          });
        }
        if (!mounted) return;
        setState(() => _texture = texture);
        _proofStage('on-created');
        widget.onCreated(id);
        _scheduleLayout();
      } catch (_) {
        if (mounted && generation == _generation) _fail('create');
      } finally {
        _creating = false;
      }
      return;
    }
    var operation = 'resize';
    try {
      if (_sentSize != size) {
        _sentSize = size;
        await desktopGuidedHostChannel.invokeMethod<void>('resize', {
          'id': _id,
          'width': size.width.toInt(),
          'height': size.height.toInt(),
        });
      }
      if (_sentVisible != visible) {
        operation = 'visibility';
        _sentVisible = visible;
        await desktopGuidedHostChannel.invokeMethod<void>('visibility', {
          'id': _id,
          'visible': visible,
        });
        if (!visible) _focus.unfocus();
      }
    } catch (_) {
      if (mounted) _fail(operation);
    }
  }

  Future<void> _takeDocumentRequest() async {
    if (_polling ||
        _failed ||
        _sentVisible != true ||
        _documents?.busy != false ||
        _view == null)
      return;
    _polling = true;
    try {
      final kind = await _view!.invokeMethod<String>('takeRequest');
      if (kind != null && mounted) await _documents!.operate(kind);
    } catch (_) {
      // Readiness and disposal may race the periodic poll. The scene-level
      // native readiness/failure handshake owns that state.
    } finally {
      _polling = false;
    }
  }

  void _fail(String stage) {
    if (_failed || !mounted) return;
    if (desktopGuidedHostProof && !desktopGuidedHostProduction && Platform.isLinux) {
      debugPrint('OCF_GUIDED_VIEWPORT_FAILURE $stage');
    }
    setState(() => _failed = true);
    widget.onUnavailable?.call();
  }

  Future<void> _input(Map<String, Object?> event) async {
    if (_id == null || _failed || _sentVisible != true) return;
    try {
      await desktopGuidedHostChannel.invokeMethod<void>('input', {
        'id': _id,
        ...event,
      });
    } catch (_) {
      if (mounted) _fail('input');
    }
  }

  void _pointer(PointerEvent e, String kind, [Offset? scroll]) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return;
    final point = box.globalToLocal(e.position);
    if (!point.dx.isFinite || !point.dy.isFinite) return;
    if (kind == 'down') {
      _focus.requestFocus();
      _buttons[e.pointer] = e.buttons;
    }
    final buttons = _buttons[e.pointer] ?? e.buttons;
    if (kind == 'up' || kind == 'cancel') _buttons.remove(e.pointer);
    unawaited(
      _input({
        'kind': kind,
        'x': (point.dx / box.size.width).clamp(0.0, 1.0),
        'y': (point.dy / box.size.height).clamp(0.0, 1.0),
        'buttons': buttons & 7,
        'pressed': e.buttons & 7,
        if (scroll != null) 'dx': scroll.dx.clamp(-1200.0, 1200.0),
        if (scroll != null) 'dy': scroll.dy.clamp(-1200.0, 1200.0),
      }),
    );
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_failed || !_focus.hasPrimaryFocus) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      // Tab stays inside the detailed document for local editor navigation;
      // Escape always returns native input to surrounding Flutter controls.
      if (event is KeyDownEvent) _focus.unfocus();
      return KeyEventResult.handled;
    }
    final key = event.logicalKey.keyLabel;
    if (key.isEmpty || key.length > 48) return KeyEventResult.ignored;
    final character = event.character;
    unawaited(
      _input({
        'kind': event is KeyUpEvent ? 'keyUp' : 'keyDown',
        'key': key,
        'text': character != null && character.length <= 16 ? character : '',
        'shift': HardwareKeyboard.instance.isShiftPressed,
        'control': HardwareKeyboard.instance.isControlPressed,
        'alt': HardwareKeyboard.instance.isAltPressed,
        'meta': HardwareKeyboard.instance.isMetaPressed,
      }),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    _scheduleLayout();
    final locale = widget.creationParams['locale'];
    if (_failed)
      return Center(
        child: Text(switch (locale) {
          'es' => 'Vista detallada no disponible',
          'pt' => 'Visualização detalhada indisponível',
          'fr' => 'Vue détaillée indisponible',
          'zh' => '精细画面不可用',
          _ => 'Detailed view unavailable',
        }),
      );
    return Semantics(
      label: switch (locale) {
        'es' =>
          'Vista detallada. Escape vuelve a los controles de la aplicación.',
        'pt' =>
          'Visualização detalhada. Escape volta aos controles do aplicativo.',
        'fr' => 'Vue détaillée. Échap revient aux commandes de l’application.',
        'zh' => '精细画面。按 Escape 返回应用控件。',
        _ => 'Detailed view. Escape returns to app controls.',
      },
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _pointer(e, 'down'),
          onPointerMove: (e) => _pointer(e, 'move'),
          onPointerHover: (e) => _pointer(e, 'move'),
          onPointerUp: (e) => _pointer(e, 'up'),
          onPointerCancel: (e) => _pointer(e, 'cancel'),
          onPointerSignal: (e) {
            if (e is PointerScrollEvent) _pointer(e, 'scroll', e.scrollDelta);
          },
          child: _texture == null
              ? const SizedBox.expand()
              : Texture(textureId: _texture!),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _documents?.dispose();
    _documentChannel?.setMethodCallHandler(null);
    _focus.dispose();
    final id = _id;
    if (id != null) {
      unawaited(
        desktopGuidedHostChannel
            .invokeMethod<void>('dispose', id)
            .catchError((Object _) {}),
      );
    }
    super.dispose();
  }
}
