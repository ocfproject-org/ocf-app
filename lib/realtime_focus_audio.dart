// SPDX-License-Identifier: Apache-2.0
part of 'media.dart';

/// A compiled plan reference, never a path, hash, download or recording.
/// The registry is the intersection of the checked-in names and the plans
/// actually linked into this process. Older and file-only engines expose none.
final class RealtimeFocusAudio extends LocalAudio {
  static const _prefix = 'ocf-farfield:';
  static Map<String, RealtimeFocusAudio> _available = const {};
  static Map<String, RealtimeFocusAudio> get available => _available;

  static void configure(bool Function(String id) supports) {
    final plans = <String, RealtimeFocusAudio>{};
    for (final id in farfieldLiveCatalog.keys) {
      if (supports(id)) {
        final audio = RealtimeFocusAudio(id);
        plans[audio.key] = audio;
      }
    }
    _available = Map.unmodifiable(plans);
  }

  /// Reading portable metadata must also work on a file-only device.
  /// Only [available] may be used to start a stream.
  static bool known(Object? key) =>
      key is String &&
      key.startsWith(_prefix) &&
      farfieldLiveCatalog.containsKey(key.substring(_prefix.length));

  static RealtimeFocusAudio? describe(String key) =>
      known(key) ? RealtimeFocusAudio(key.substring(_prefix.length)) : null;

  factory RealtimeFocusAudio(String id, {String? displayTitle}) {
    final name = farfieldLiveCatalog[id];
    if (name == null) throw const FormatException('Unknown Farfield preset.');
    return RealtimeFocusAudio._(id, displayTitle ?? '$name · Farfield');
  }

  // Nominal file-style duration for the existing single-pass controls only.
  // Timed sessions and continuous playback are driven by the native clock.
  RealtimeFocusAudio._(this.presetId, String label)
    : super('', 'ffbd', label, MediaRole.signalBed, 1200);

  final String presetId;
  String get presetTitle => farfieldLiveCatalog[presetId]!;
  int? get focusLevel {
    final match = RegExp(r'^focus-([0-9]+)(?:-|$)').firstMatch(presetId);
    return match == null ? null : int.parse(match[1]!);
  }

  @override
  String get key => '$_prefix$presetId';
  String get nativeSource => key;

  @override
  Map<String, Object?> toJson() =>
      throw UnsupportedError('Live presets are referenced by ID only.');
}
