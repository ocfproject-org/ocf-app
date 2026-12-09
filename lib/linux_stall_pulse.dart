// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Fixed marker only; no click coordinates, navigation data or error payloads.
void startLinuxStallPulse() {
  if (!Platform.isLinux) return;
  const channel = MethodChannel('org.ocfproject.ocf/linux-stall');
  var pending = false;
  Timer.periodic(const Duration(seconds: 1), (timer) async {
    if (pending) return;
    pending = true;
    try {
      await channel.invokeMethod<void>('beat');
    } on MissingPluginException {
      timer.cancel();
    } catch (_) {
      // Diagnostics must not affect normal playback or app error handlers.
    } finally {
      pending = false;
    }
  });
}
