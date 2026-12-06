// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('org.ocfproject.ocf.preview/files');
int _presentation = 0;

/// A title marks a new session. Resuming leaves the existing metadata intact.
Future<int?> preparePlayback({String? title, String? subtitle}) async {
  if (!Platform.isAndroid) return null;
  final token = title == null ? null : ++_presentation;
  final granted = await _channel.invokeMethod<bool>('preparePlayback', {
    if (token != null) 'token': token,
    if (title != null) 'title': title,
    if (subtitle != null) 'subtitle': subtitle,
  });
  if (granted != true) {
    throw StateError(
      'Android could not give OCF audio focus. Try again when other audio is paused.',
    );
  }
  return token;
}

Future<void> updatePlaybackArtwork(int? token, Uint8List? cover) async {
  if (!Platform.isAndroid ||
      token == null ||
      cover == null ||
      cover.isEmpty ||
      cover.length > 2 * 1024 * 1024)
    return;
  try {
    await _channel.invokeMethod<void>('updatePlaybackArtwork', {
      'token': token,
      'cover': cover,
    });
  } on Exception {
    // Notification artwork must never affect playback or transport.
  }
}
