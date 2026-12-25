// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'function_guide_locales.dart';

typedef LocalizedCueProse = ({
  String usage,
  String explanation,
  List<String> steps,
});
const _prefix = 'assets/catalog/cue-locales-reviewed/';

/// Optional reviewed overlays for the exact English guide file. The
/// current release ships none. Titles, recordings and spoken cues are
/// completely separate and are never read from these overlays.
class CueProseLocales {
  CueProseLocales._(this._english, this._packs);
  final String _english;
  final Map<String, Map<String, LocalizedCueProse>> _packs;

  factory CueProseLocales.english(String raw) =>
      CueProseLocales._(raw, const {});

  static Future<CueProseLocales> load(AssetBundle bundle, String raw) async {
    var result = CueProseLocales.english(raw);
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    final paths =
        manifest
            .listAssets()
            .where((p) => p.startsWith(_prefix) && p.endsWith('.json'))
            .toList()
          ..sort();
    for (final path in paths) {
      final tag = path.substring(_prefix.length, path.length - 5);
      if (normalizeFunctionGuideLocale(tag) != tag) continue;
      try {
        result = result.withReviewed(tag, await bundle.loadString(path));
      } on FormatException {
        // Never allow a stale or draft pack to break the English guide.
      }
    }
    return result;
  }

  CueProseLocales withReviewed(String locale, String raw) {
    Never reject() =>
        throw const FormatException('Invalid reviewed cue prose.');
    if (raw.length > 1024 * 1024 ||
        normalizeFunctionGuideLocale(locale) != locale ||
        locale == canonicalFunctionGuideLocale ||
        _packs.containsKey(locale)) {
      reject();
    }
    final english = jsonDecode(_english) as Map<String, dynamic>;
    final data = jsonDecode(raw);
    final reviewedOn = data is Map ? data['reviewed_on'] : null;
    if (data is! Map ||
        data['schema_version'] != 1 ||
        data['status'] != 'reviewed' ||
        data['locale'] != locale ||
        data['source_locale'] != canonicalFunctionGuideLocale ||
        data['source_commit'] != english['source'] ||
        data['guide_sha256'] !=
            sha256.convert(utf8.encode(_english)).toString() ||
        data['reviewed_by'] is! String ||
        (data['reviewed_by'] as String).trim().isEmpty ||
        reviewedOn is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(reviewedOn) ||
        DateTime.tryParse('${reviewedOn}T00:00:00Z')
                ?.toIso8601String()
                .substring(0, 10) !=
            reviewedOn ||
        data['commands'] is! List) {
      reject();
    }
    final canonical = <String, ({String function, Map<String, dynamic> cmd})>{};
    final cueNames = <String>{};
    for (final entry in (english['guides'] as Map).entries) {
      for (final cmd in entry.value['commands'] as List) {
        final key = cmd['command_id'];
        if (key is! String || canonical.containsKey(key)) reject();
        canonical[key] = (
          function: entry.key as String,
          cmd: cmd as Map<String, dynamic>,
        );
        cueNames.add(cmd['cue'] as String);
      }
    }
    final rows = data['commands'] as List;
    if (rows.length != canonical.length) reject();
    final localized = <String, LocalizedCueProse>{};
    for (final row in rows) {
      if (row is! Map || row['command_id'] is! String) reject();
      final id = row['command_id'] as String;
      final base = canonical[id];
      if (base == null ||
          localized.containsKey(id) ||
          row['function_id'] != base.function ||
          row['spoken_cue_do_not_translate'] != base.cmd['cue'] ||
          row['status_do_not_change'] != base.cmd['status'] ||
          row['text'] is! Map) {
        reject();
      }
      final steps = (base.cmd['steps'] as List).cast<String>();
      final expected = {
        for (final k in ['usage', 'explanation'])
          if ((base.cmd[k] as String).isNotEmpty) k: base.cmd[k] as String,
        for (final (i, step) in steps.indexed) 'step_${i + 1}': step,
      };
      final texts = row['text'] as Map;
      if (texts.length != expected.length) reject();
      final translated = <String, String>{};
      for (final entry in expected.entries) {
        final pair = texts[entry.key];
        if (pair is! Map ||
            pair.length != 2 ||
            pair['source'] != entry.value ||
            pair['translation'] is! String) {
          reject();
        }
        final value = pair['translation'] as String;
        if (value.trim().isEmpty ||
            value.length > 4000 ||
            RegExp(
              r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u202A-\u202E\u2066-\u2069]',
            ).hasMatch(value)) {
          reject();
        }
        for (final cue in cueNames) {
          final literal = RegExp(
            '(?<![A-Za-z0-9_])${RegExp.escape(cue)}(?![A-Za-z0-9_])',
          );
          if (literal.allMatches(entry.value).length !=
              literal.allMatches(value).length)
            reject();
        }
        translated[entry.key] = value;
      }
      localized[id] = (
        usage: translated['usage'] ?? '',
        explanation: translated['explanation'] ?? '',
        steps: List.unmodifiable([
          for (var index = 1; index <= steps.length; index++)
            translated['step_$index']!,
        ]),
      );
    }
    return CueProseLocales._(
      _english,
      Map<String, Map<String, LocalizedCueProse>>.unmodifiable({
        ..._packs,
        locale: Map<String, LocalizedCueProse>.unmodifiable(localized),
      }),
    );
  }

  LocalizedCueProse? resolve(String? commandId, String locale) =>
      resolveWithLocale(commandId, locale)?.text;

  /// Expose the actual matched pack locale rather than the requested UI locale.
  ({LocalizedCueProse text, String locale})? resolveWithLocale(
    String? commandId,
    String locale,
  ) {
    if (commandId == null) return null;
    var tag = normalizeFunctionGuideLocale(locale);
    while (tag != null) {
      final value = _packs[tag]?[commandId];
      if (value != null) return (text: value, locale: tag);
      final i = tag.lastIndexOf('-');
      tag = i < 0 ? null : tag.substring(0, i);
    }
    return null;
  }
}
