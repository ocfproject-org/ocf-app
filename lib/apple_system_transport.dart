// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'engine.dart';

const appleSystemTransportChannel = MethodChannel(
  'org.ocfproject.ocf/apple-system-transport',
);

// Keep production disabled until the native simulator/controller acceptance
// run is independently reviewed. The proof define admits the isolated test
// build only; it does not change how the primary engine owns audio.
const appleSystemTransportProof = bool.fromEnvironment(
  'OCF_APPLE_SYSTEM_TRANSPORT_PROOF',
);

enum AppleTransportAction { play, pause, toggle, seek, stop }

typedef AppleTransportHandler = bool Function(
  AppleTransportAction action,
  double? position,
);

/// A presentation-only bridge for the primary session. No audio ownership,
/// path/artwork transfer or secondary player is provided by this channel.
class AppleSystemTransport {
  AppleSystemTransport({
    MethodChannel channel = appleSystemTransportChannel,
    bool? enabled,
  }) : _channel = channel,
       enabled =
           enabled ??
           (kDebugMode &&
               appleSystemTransportProof &&
               (Platform.isIOS || Platform.isMacOS));

  final MethodChannel _channel;
  final bool enabled;
  AppleTransportHandler? _handler;
  static int _nextSession = 0;
  int _session = 0;
  int _revision = 0;
  bool _closed = false;
  ({PlaybackState state, bool busy, bool seekable})? _gate;
  Map<String, Object>? _last;

  void attach(AppleTransportHandler handler) {
    if (!enabled || _closed) return;
    _handler = handler;
    _channel.setMethodCallHandler(_onCall);
  }

  /// Invalidate remote commands from the previous engine session, even if a
  /// replacement begins with the same title/state and no intervening idle tick.
  void newSession() {
    if (!enabled || _closed) return;
    _session = ++_nextSession;
    _gate = null;
    final hadPresentation = _last != null;
    _last = null;
    _revision++;
    if (hadPresentation) {
      _send('clear', {'session': _session, 'revision': _revision});
    }
  }

  void publish({
    required PlaybackState state,
    required bool busy,
    required String safeTitle,
    required double position,
    required double duration,
    required bool seeking,
  }) {
    if (!enabled || _closed || _handler == null) return;
    final active =
        state == PlaybackState.playing || state == PlaybackState.paused;
    if (!active) {
      if (_last != null || _gate != null) {
        _session = ++_nextSession;
        _revision++;
        _last = null;
        _gate = null;
        _send('clear', {'session': _session, 'revision': _revision});
      }
      return;
    }
    if (_session == 0) newSession();
    final finiteTimeline =
        duration.isFinite && duration > 0 && position.isFinite && position >= 0;
    final seekable = finiteTimeline && !seeking;
    final gate = (state: state, busy: busy, seekable: seekable);
    if (_gate != gate) {
      _revision++;
      _gate = gate;
    }
    final snapshot = <String, Object>{
      'session': _session,
      'revision': _revision,
      'title': safeTitle,
      'playing': state == PlaybackState.playing,
      'busy': busy,
      'seekable': seekable,
      if (finiteTimeline) 'position': position.clamp(0, duration).toDouble(),
      if (finiteTimeline) 'duration': duration,
    };
    if (_last != null &&
        snapshot.length == _last!.length &&
        snapshot.entries.every((entry) => _last![entry.key] == entry.value)) {
      return;
    }
    _last = snapshot;
    _send('publish', snapshot);
  }

  Future<Object?> _onCall(MethodCall call) async {
    if (_closed || call.method != 'command' || call.arguments is! Map) {
      return false;
    }
    final args = call.arguments as Map;
    final gate = _gate;
    if (args['session'] != _session ||
        args['revision'] != _revision ||
        gate == null ||
        gate.busy ||
        _last == null ||
        _handler == null) {
      return false;
    }
    final action = AppleTransportAction.values
        .where((value) => value.name == args['action'])
        .firstOrNull;
    if (action == null) return false;
    final rawPosition = args['position'];
    final position = rawPosition is num ? rawPosition.toDouble() : null;
    if (action == AppleTransportAction.play &&
            gate.state != PlaybackState.paused ||
        action == AppleTransportAction.pause &&
            gate.state != PlaybackState.playing ||
        action == AppleTransportAction.seek &&
            (!gate.seekable ||
                position == null ||
                !position.isFinite ||
                position < 0 ||
                position > (_last!['duration'] as double))) {
      return false;
    }
    if (action != AppleTransportAction.seek && rawPosition != null)
      return false;
    return _handler!(action, position);
  }

  void _send(String operation, Map<String, Object> arguments) {
    unawaited(
      _channel.invokeMethod<void>(operation, arguments).catchError((Object _) {
        // System transport must never interrupt listening.
      }),
    );
  }

  void dispose() {
    if (!enabled || _closed) return;
    _closed = true;
    _handler = null;
    _gate = null;
    _last = null;
    _session = ++_nextSession;
    _revision++;
    _send('clear', {'session': _session, 'revision': _revision});
    _channel.setMethodCallHandler(null);
  }
}
