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

  Future<PlaybackEffects?> _detect() async {
    try {
      final state = await read().timeout(const Duration(milliseconds: 500));
      return state != null && (state.spatial || state.mono) ? state : null;
    } on Exception {
      // An unavailable probe must never block or warn.
      return null;
    }
  }

  Future<bool> allow(BuildContext context) async {
    if (_showing) return false;
    _showing = true;
    try {
      var detected = await _detect();
      while (context.mounted) {
        final state = detected;
        if (state == null) {
          _accepted = null;
          return true;
        }
        if (_accepted == state && state.route.isNotEmpty) return true;
        _accepted = null;
        if (await _confirm(context, state) != true || !context.mounted) {
          return false;
        }
        // The user may switch outputs or change an effect while reading.
        detected = await _detect();
        if (!context.mounted) return false;
        if (detected == state) {
          _accepted = state;
          return true;
        }
      }
      return false;
    } finally {
      _showing = false;
    }
  }

  Future<bool?> _confirm(BuildContext context, PlaybackEffects state) {
    final copy = ocfStrings(context);
    final detail = [
      if (state.spatial) copy.playbackEffectsSpatial,
      if (state.mono) copy.playbackEffectsMono,
      copy.playbackEffectsRecommendation,
    ].join(' ');
    return showDialog<bool>(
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
  }
}
