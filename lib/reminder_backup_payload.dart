// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'reminder_platform.dart';
import 'reminder_schedule.dart';

/// A portable setup, not a queue of already-armed Android alarms.
final class ReminderBackupPayload {
  ReminderBackupPayload._(this.rules, this._sound);

  static const archivePath = 'reminder-setup-v1.json';
  static const maxWavBytes = 44 + 48000 * 2 * 2 * 8;
  static const maxBytes = 3 * 1024 * 1024;
  final List<ReminderRule> rules;
  final Uint8List? _sound;

  Uint8List? get sound => _sound == null ? null : Uint8List.fromList(_sound);
  String? get customToneId {
    for (final rule in rules) {
      if (rule.action == ReminderAction.bedtime &&
          isCustomBedtimeSound(rule.toneId)) {
        return rule.toneId;
      }
    }
    return null;
  }

  factory ReminderBackupPayload.create(
    Iterable<ReminderRule> rules, {
    Uint8List? sound,
  }) {
    final result = ReminderBackupPayload._(List.unmodifiable(rules), sound);
    return ReminderBackupPayload.decode(result.encode());
  }

  List<int> encode() => utf8.encode(
    jsonEncode({
      'schema': 1,
      'rules': [for (final rule in rules) rule.toJson()],
      if (_sound case final bytes?) 'bedtimeWav': base64Encode(bytes),
    }),
  );

  factory ReminderBackupPayload.decode(List<int> bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) _invalid();
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, Object?> ||
        json.keys.any(
          (key) => !{'schema', 'rules', 'bedtimeWav'}.contains(key),
        ) ||
        json['schema'] != 1 ||
        json['schema'] is! int ||
        json['rules'] is! List) {
      _invalid();
    }
    final rules = json['rules'] as List;
    if (rules.length > 5 ||
        rules.any((rule) => rule is! Map<String, Object?>)) {
      _invalid();
    }
    String part(bool bedtime) => jsonEncode({
      'schema': 1,
      'rules': [
        for (final rule in rules.cast<Map<String, Object?>>())
          if ((rule['id'] == 'bedtime') == bedtime) rule,
      ],
    });
    final checked = List<ReminderRule>.unmodifiable([
      ...LocalReminderRules.decodeRules(part(false)),
      ...LocalReminderRules.decodeRules(part(true), bedtime: true),
    ]);
    final raw = json['bedtimeWav'];
    final expected = ReminderBackupPayload._(checked, null).customToneId;
    if (expected == null) {
      if (json.containsKey('bedtimeWav')) _invalid();
      return ReminderBackupPayload._(checked, null);
    }
    if (raw is! String ||
        raw.length > ((maxWavBytes + 2) ~/ 3) * 4 ||
        raw.length % 4 != 0) {
      _invalid();
    }
    final wav = base64Decode(raw);
    if (base64Encode(wav) != raw) _invalid();
    if (!isNormalizedWav(wav) ||
        'clip-${sha256.convert(wav).toString().substring(0, 24)}' != expected) {
      _invalid();
    }
    return ReminderBackupPayload._(checked, wav);
  }

  static bool isNormalizedWav(Uint8List wav) {
    if (wav.length <= 44 || wav.length > maxWavBytes) return false;
    final data = ByteData.sublistView(wav);
    bool at(int i, String text) {
      for (var j = 0; j < text.length; j++) {
        if (wav[i + j] != text.codeUnitAt(j)) return false;
      }
      return true;
    }

    int u16(int i) => data.getUint16(i, Endian.little);
    int u32(int i) => data.getUint32(i, Endian.little);
    final channels = u16(22), rate = u32(24), stride = channels * 2;
    final length = wav.length - 44;
    final headerOk =
        at(0, 'RIFF') &&
        u32(4) == wav.length - 8 &&
        at(8, 'WAVEfmt ') &&
        u32(16) == 16 &&
        u16(20) == 1 &&
        (channels == 1 || channels == 2) &&
        rate >= 8000 &&
        rate <= 48000 &&
        u32(28) == rate * stride &&
        u16(32) == stride &&
        u16(34) == 16 &&
        at(36, 'data') &&
        u32(40) == length &&
        length % stride == 0 &&
        length >= (rate ~/ 20) * stride &&
        length <= rate * stride * 8;
    if (!headerOk) return false;
    var audible = false;
    final frames = length ~/ stride;
    final fade = rate ~/ 100;
    for (var frame = 0; frame < frames; frame++) {
      final remaining = frames - 1 - frame;
      final edge = frame < remaining ? frame : remaining;
      final limit = edge >= fade ? 8192 : (8192 * edge) ~/ fade;
      for (var ch = 0; ch < channels; ch++) {
        final amplitude = data
            .getInt16(44 + frame * stride + ch * 2, Endian.little)
            .abs();
        if (amplitude > limit) return false;
        audible |= amplitude != 0;
      }
    }
    return audible;
  }

  static Never _invalid() =>
      throw const FormatException('Invalid portable reminder setup.');
}
