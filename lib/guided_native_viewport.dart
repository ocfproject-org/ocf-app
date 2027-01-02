// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'desktop_guided_viewport.dart';

const _marked = bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS');
const _appleChannel = MethodChannel('org.ocfproject.ocf/guided-apple');
const _appleDelivery = String.fromEnvironment('OCF_APPLE_GUIDED_DELIVERY');
const _appleDeliveryPurpose = String.fromEnvironment('OCF_APPLE_GUIDED_DELIVERY_PURPOSE');

@visibleForTesting
bool appleGuidedDeliveryMatches(String expected, String purpose, Map<String, String>? native) =>
    expected.isEmpty && purpose.isEmpty ? native == null :
    RegExp(r'^[a-f0-9]{64}$').hasMatch(expected) &&
    (purpose == 'delivery' || purpose == 'owner-rehearsal') &&
    native?.length == 2 && native?['digest'] == expected && native?['purpose'] == purpose;
bool _appleReady = false;
bool _desktopReady = false;
bool get _desktop => Platform.isLinux || Platform.isWindows;
bool get _apple => Platform.isIOS || Platform.isMacOS;

/// The native Apple mark and exact bundled runtime bytes must agree with the
/// Flutter mark. Unmarked or failed Apple views are not claimed as detailed.
Future<bool> initializeAppleGuidedViewport() async {
  _appleReady = false;
  if (!_marked || !_apple) return false;
  try {
    _appleReady = await _appleChannel.invokeMethod<bool>('available').timeout(const Duration(seconds: 15)) == true;
    if (_appleReady) {
      final native = await _appleChannel.invokeMapMethod<String, String>('deliveryBinding').timeout(const Duration(seconds: 15));
      _appleReady = appleGuidedDeliveryMatches(_appleDelivery, _appleDeliveryPurpose, native);
    }
  } on PlatformException {
    _appleReady = false;
  } on MissingPluginException {
    _appleReady = false;
  } on TimeoutException {
    _appleReady = false;
  } on TypeError {
    _appleReady = false;
  }
  return _appleReady;
}

/// The ordinary desktop Flutter mark and independent proof or production mark must
/// agree with the actual native host and verified bundled assets.
Future<bool> initializeDesktopGuidedViewport() async {
  _desktopReady = false;
  if (!_marked || !_desktop || !desktopGuidedHostMarked) return false;
  try {
    _desktopReady = await desktopGuidedHostAvailable().timeout(const Duration(seconds: 15));
  } on TimeoutException {
    _desktopReady = false;
  }
  return _desktopReady;
}

bool get guidedDesktopPlatformAvailable => _desktop && _desktopReady;
bool get guidedDetailedPlatformAvailable =>
    Platform.isAndroid || (_apple && _appleReady) || guidedDesktopPlatformAvailable;

/// Apple native navigation can make two real progress transitions: exact
/// response, then exact document finish. The native 12+24+8s hard bound
/// remains authoritative; this wall window only allows observing it plus a
/// small bridge margin. Existing Android/desktop attempt counts are unchanged.
class GuidedNativeReadyWindow {
  GuidedNativeReadyWindow(int legacyAttempts)
      : this._(legacyAttempts, _apple, _clock());
  @visibleForTesting
  GuidedNativeReadyWindow.testing(int legacyAttempts, bool apple, Duration Function() elapsed)
      : this._(legacyAttempts, apple, elapsed);
  GuidedNativeReadyWindow._(this._legacyAttempts, this._isApple, this._elapsed);
  static const appleBudget=Duration(seconds:46);
  static const _appleAttemptCap=320;
  final int _legacyAttempts;
  final bool _isApple;
  final Duration Function() _elapsed;
  static Duration Function() _clock() {
    final clock=Stopwatch()..start();
    return ()=>clock.elapsed;
  }
  bool allowsAttempt(int attempt) => _isApple
      ? attempt<_appleAttemptCap && _elapsed()<appleBudget
      : attempt<_legacyAttempts;
  Future<T?> invoke<T>(Future<T> Function() read) {
    if (!_isApple) return read();
    final remaining=appleBudget-_elapsed();
    if (remaining<=Duration.zero) return Future<T?>.value(null);
    // Only this Apple observation timeout maps to not-ready. Native errors
    // still propagate, and an expired request cannot later admit a renderer.
    return read().then<T?>((value)=>value).timeout(remaining,onTimeout:()=>null);
  }
}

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
    if (guidedDesktopPlatformAvailable) {
      return DesktopGuidedViewport(
        viewType: widget.viewType,
        creationParams: widget.creationParams,
        onCreated: _created,
        onUnavailable: widget.onUnavailable,
      );
    }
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
