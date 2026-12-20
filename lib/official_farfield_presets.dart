// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

const officialPresetReleaseTag = 'farfield-presets-0.1.0';

/// A separate pinned list of steady preset derivatives. These are not
/// official narrated recordings or new numbered Focus levels.
class OfficialFarfieldPreset {
  const OfficialFarfieldPreset._({
    required this.id,
    required this.title,
    required this.asset,
    required this.bytes,
    required this.sha,
  });

  final String id, title, asset, sha;
  final int bytes;

  static const seconds = 1200;
  static final _numberedFocus = RegExp(r'^focus-([1-9][0-9]?)(?:-|$)');

  /// Group a derivative with its numbered bed without using its display title.
  int? get relatedFocusLevel {
    final match = _numberedFocus.firstMatch(id);
    return match == null ? null : int.parse(match.group(1)!);
  }

  static List<OfficialFarfieldPreset> decode(String raw) {
    if (raw.length > 65536) {
      throw const FormatException('Farfield preset catalog is too large.');
    }
    final value = jsonDecode(raw);
    if (value is! Map ||
        value.length != 3 ||
        value['schema'] != 1 ||
        value['tag'] != officialPresetReleaseTag ||
        value['presets'] is! List) {
      throw const FormatException('Invalid Farfield preset catalog.');
    }
    final seenIds = <String>{};
    final seenSha = <String>{};
    final presets = <OfficialFarfieldPreset>[];
    for (final row in value['presets'] as List) {
      if (row is! Map || row.length != 6) {
        throw const FormatException('Invalid Farfield preset entry.');
      }
      final id = row['id'];
      final title = row['title'];
      final asset = row['asset'];
      final bytes = row['bytes'];
      final sha = row['sha256'];
      if (id is! String ||
          !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(id) ||
          id.length > 64 ||
          !seenIds.add(id) ||
          title is! String ||
          title.isEmpty ||
          title.length > 100 ||
          title.trim() != title ||
          title.codeUnits.any((value) => value < 32 || value == 127) ||
          asset != 'ocf-preset-$id-farfield-20m-steady-loop.flac' ||
          bytes is! int ||
          bytes <= 0 ||
          bytes > 1073741824 ||
          sha is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
          !seenSha.add(sha) ||
          row['seconds'] != seconds) {
        throw const FormatException('Invalid Farfield preset asset or timing.');
      }
      presets.add(
        OfficialFarfieldPreset._(
          id: id,
          title: title,
          asset: asset as String,
          bytes: bytes,
          sha: sha,
        ),
      );
    }
    return List.unmodifiable(presets);
  }
}
