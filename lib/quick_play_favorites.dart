// SPDX-License-Identifier: Apache-2.0
import 'media.dart';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'timeline.dart';

/// A named, local-only Quick Play configuration. Audio references are
/// Library keys or compiled Farfield IDs, never provider URLs or external paths.
/// A wall-clock stop stores a clock minute, not yesterday's expired instant.
class QuickPlayFavorite {
  QuickPlayFavorite({
    required this.name,
    required this.sourceKey,
    required this.focusSource,
    required this.loop,
    required this.background,
    required this.primaryGain,
    required this.backgroundGain,
    required this.loopBackground,
    this.backgroundKey,
    this.durationSeconds,
    this.wallMinute,
    this.intervalCue,
  }) {
    if (name.trim() != name ||
        name.isEmpty ||
        name.length > 120 ||
        (!_mediaKey.hasMatch(sourceKey) && !RealtimeFocusAudio.known(sourceKey)) ||
        !_backgrounds.contains(background) ||
        (background == 'customFile') != (backgroundKey != null) ||
        (backgroundKey != null && !_mediaKey.hasMatch(backgroundKey!) && !RealtimeFocusAudio.known(backgroundKey)) ||
        !_gain(primaryGain) ||
        !_gain(backgroundGain) ||
        (durationSeconds != null &&
            (durationSeconds! < 60 ||
                durationSeconds! > 86400 ||
                durationSeconds! % 60 != 0)) ||
        (wallMinute != null && (wallMinute! < 0 || wallMinute! >= 1440)) ||
        (durationSeconds != null && wallMinute != null) ||
        (!loop && durationSeconds == null && wallMinute == null)) {
      throw const FormatException('Invalid Quick Play favorite.');
    }
  }

  static final _mediaKey = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');
  static const _backgrounds = {
    'none',
    'pink',
    'brown',
    'white',
    'rain',
    'ocean',
    'sweepingPink',
    'rainFieldV1',
    'oceanFieldV1',
    'seaFieldV1',
    'customFile',
  };
  static bool _gain(double gain) => gain.isFinite && gain >= 0 && gain <= 1;

  final String name, sourceKey, background;
  final String? backgroundKey;
  final bool focusSource, loop, loopBackground;
  final double primaryGain, backgroundGain;
  final int? durationSeconds, wallMinute;
  final IntervalFocusCue? intervalCue;

  Set<String> get mediaKeys => {
    sourceKey,
    if (backgroundKey != null) backgroundKey!,
    if(intervalCue?.audioKey case final key?) key,
  };

  Map<String, Object?> toJson() => {
    'name': name,
    'sourceKey': sourceKey,
    'focusSource': focusSource,
    'loop': loop,
    'background': background,
    'primaryGain': primaryGain,
    'backgroundGain': backgroundGain,
    'loopBackground': loopBackground,
    'backgroundKey': backgroundKey,
    'durationSeconds': durationSeconds,
    'wallMinute': wallMinute,
    if(intervalCue!=null) 'intervalCue':intervalCue!.toJson(),
  };

  String get id => sha256.convert(utf8.encode(jsonEncode(toJson()))).toString();

  factory QuickPlayFavorite.fromJson(Object? raw) {
    if (raw is! Map<String, Object?> ||
        raw.length != (raw.containsKey('intervalCue')?12:11) ||
        raw['name'] is! String ||
        raw['sourceKey'] is! String ||
        raw['focusSource'] is! bool ||
        raw['loop'] is! bool ||
        raw['background'] is! String ||
        raw['primaryGain'] is! num ||
        raw['backgroundGain'] is! num ||
        raw['loopBackground'] is! bool ||
        !raw.containsKey('backgroundKey') ||
        !(raw['backgroundKey'] == null || raw['backgroundKey'] is String) ||
        !raw.containsKey('durationSeconds') ||
        !(raw['durationSeconds'] == null || raw['durationSeconds'] is int) ||
        !raw.containsKey('wallMinute') ||
        !(raw['wallMinute'] == null || raw['wallMinute'] is int)) {
      throw const FormatException('Invalid Quick Play favorite.');
    }
    return QuickPlayFavorite(
      name: raw['name'] as String,
      sourceKey: raw['sourceKey'] as String,
      focusSource: raw['focusSource'] as bool,
      loop: raw['loop'] as bool,
      background: raw['background'] as String,
      primaryGain: (raw['primaryGain'] as num).toDouble(),
      backgroundGain: (raw['backgroundGain'] as num).toDouble(),
      loopBackground: raw['loopBackground'] as bool,
      backgroundKey: raw['backgroundKey'] as String?,
      durationSeconds: raw['durationSeconds'] as int?,
      wallMinute: raw['wallMinute'] as int?,
      intervalCue:raw.containsKey('intervalCue')?IntervalFocusCue.fromJson(raw['intervalCue']):null,
    );
  }
}

const maxQuickPlayFavorites = 500;

List<QuickPlayFavorite> nativeQuickPlayFavorites(Map<String, Object?> state) {
  if (!state.containsKey('nativeQuickPlayFavorites')) return const [];
  final raw = state['nativeQuickPlayFavorites'];
  if (raw is! List || raw.length > maxQuickPlayFavorites) {
    throw const FormatException('Invalid Quick Play favorites.');
  }
  final favorites = raw.map(QuickPlayFavorite.fromJson).toList();
  if (favorites.map((item) => item.id).toSet().length != favorites.length) {
    throw const FormatException('Duplicate Quick Play favorite.');
  }
  return List.unmodifiable(favorites);
}
