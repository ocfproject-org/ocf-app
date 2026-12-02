// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

Future<void> preparePlayback() async {
  if (!Platform.isAndroid) return;
  const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  final granted = await channel.invokeMethod<bool>('preparePlayback');
  if (granted != true)
    throw StateError(
      'Android could not give OCF audio focus. Try again when other audio is paused.',
    );
}
