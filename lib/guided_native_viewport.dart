// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _marked = bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS');
const _appleChannel = MethodChannel('org.ocfproject.ocf/guided-apple');
bool _appleReady = false;
bool get _apple => Platform.isIOS || Platform.isMacOS;

/// The native Apple mark and exact bundled runtime bytes must agree with the
/// Flutter mark. Unmarked or failed Apple views are not claimed as detailed.
Future<bool> initializeAppleGuidedViewport() async {
  if (!_marked || !_apple) return false;
  try {
    _appleReady = await _appleChannel.invokeMethod<bool>('available').timeout(const Duration(seconds: 15)) == true;
  } on PlatformException {
    _appleReady = false;
  } on MissingPluginException {
    _appleReady = false;
  } on TimeoutException {
    _appleReady = false;
  }
  return _appleReady;
}

bool get guidedDetailedPlatformAvailable => Platform.isAndroid || (_apple && _appleReady);

/// Same typed platform-view channels and parameters; no audio is owned by the
/// viewport. Native iOS/macOS views use their actual embedded Darwin surfaces.
class GuidedNativeViewport extends StatefulWidget {
  const GuidedNativeViewport({super.key, required this.viewType,
    required this.creationParams, required this.onCreated, this.onUnavailable});
  final String viewType;
  final Map<String, Object> creationParams;
  final ValueChanged<int> onCreated;
  final VoidCallback? onUnavailable;
  @override
  State<GuidedNativeViewport> createState() => _GuidedNativeViewportState();
}

class _GuidedNativeViewportState extends State<GuidedNativeViewport> {
  int? _id;
  Timer? _creationDeadline;
  @override
  void initState() {
    super.initState();
    if (_apple) _creationDeadline = Timer(const Duration(seconds: 15), () {
      if (mounted && _id == null) widget.onUnavailable?.call();
    });
  }
  void _created(int id) {
    if (!mounted) {
      if (_apple) MethodChannel('${widget.viewType}/$id').invokeMethod<void>('dispose').catchError((Object _) {});
      return;
    }
    _creationDeadline?.cancel();
    _id = id;
    widget.onCreated(id);
  }
  @override
  void dispose() {
    _creationDeadline?.cancel();
    if (_apple && _id != null) {
      MethodChannel('${widget.viewType}/$_id').invokeMethod<void>('dispose')
          .catchError((Object _) {});
    }
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final gestures = <Factory<OneSequenceGestureRecognizer>>{
      Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
    };
    if (Platform.isIOS) {
      return UiKitView(viewType: widget.viewType, layoutDirection: TextDirection.ltr,
        creationParams: widget.creationParams, creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: gestures, onPlatformViewCreated: _created);
    }
    if (Platform.isMacOS) {
      return AppKitView(viewType: widget.viewType, layoutDirection: TextDirection.ltr,
        creationParams: widget.creationParams, creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: gestures, onPlatformViewCreated: _created);
    }
    // Preserve existing Android hybrid composition and widget-test messenger.
    return PlatformViewLink(viewType: widget.viewType,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController, gestureRecognizers: gestures,
        hitTestBehavior: PlatformViewHitTestBehavior.opaque),
      onCreatePlatformView: (p) => PlatformViewsService.initSurfaceAndroidView(
        id: p.id, viewType: widget.viewType, layoutDirection: TextDirection.ltr,
        creationParams: widget.creationParams, creationParamsCodec: const StandardMessageCodec())
        ..addOnPlatformViewCreatedListener(p.onPlatformViewCreated)
        ..addOnPlatformViewCreatedListener(_created)..create());
  }
}
