// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';

/// A route-scoped screen claim independent of its scene renderer and audio
/// service. Hosts without this optional display-only channel are unchanged.
class GuidedScreenAwake {
  static const _channel = MethodChannel(
    'org.ocfproject.ocf/guided-screen-awake',
  );
  static int _nextOwner = 0;
  final int _owner = ++_nextOwner;
  bool _enabled = false;

  void set(bool enabled) {
    if (_enabled == enabled) return;
    _enabled = enabled;
    unawaited(_send(enabled));
  }

  Future<void> _send(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('set', {
        'owner': _owner,
        'enabled': enabled,
      });
    } on MissingPluginException {
      // A host without screen-awake support must still play normally.
    } on PlatformException {
      // An optional display feature must not interrupt native audio.
    }
  }
}
