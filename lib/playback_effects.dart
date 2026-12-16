// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';

typedef PlaybackEffects = ({String route, bool spatial, bool mono});

final playbackEffects = PlaybackEffectsGuard(_readPlaybackEffects);

Future<PlaybackEffects?> _readPlaybackEffects() async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  final row = await channel.invokeMapMethod<String, Object?>(
    'detectedPlaybackEffects',
  );
  final route = row?['route'];
  final spatial = row?['spatial'] == true;
  final mono = row?['mono'] == true;
  if (route is! String || (!spatial && !mono)) return null;
  return (route: route, spatial: spatial, mono: mono);
}

/// Foreground session starts only; no history, permission, or settings writes.
final class PlaybackEffectsGuard {
  PlaybackEffectsGuard(this.read);

  final Future<PlaybackEffects?> Function() read;
  PlaybackEffects? _accepted;
  bool _showing = false;

  Future<bool> allow(BuildContext context) async {
    PlaybackEffects? state;
    try {
      state = await read().timeout(const Duration(milliseconds: 500));
    } on Exception {
      // An unavailable probe must never block or warn.
    }
    if (!context.mounted) return false;
    if (state == null || (!state.spatial && !state.mono)) {
      _accepted = null;
      return true;
    }
    if (_accepted == state && state.route.isNotEmpty) return true;
    if (_showing) return false;
    _accepted = null;
    _showing = true;
    try {
      final copy = ocfStrings(context);
      final detail = [
        if (state.spatial) copy.playbackEffectsSpatial,
        if (state.mono) copy.playbackEffectsMono,
        copy.playbackEffectsRecommendation,
      ].join(' ');
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(copy.playbackEffectsTitle),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(copy.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(copy.playbackEffectsContinue),
            ),
          ],
        ),
      );
      if (proceed == true) _accepted = state;
      return proceed == true && context.mounted;
    } finally {
      _showing = false;
    }
  }
}
