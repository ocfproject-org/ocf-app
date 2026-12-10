// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

import 'function_guide_locales.dart';
import 'l10n/ui_locale_preview.dart';

const _prefix = 'assets/catalog/guide-supplement-reviewed/';
const _keys = {
  'schema_version',
  'status',
  'locale',
  'source_locale',
  'source_commit',
  'guide_sha256',
  'worksheet_sha256',
  'reviewed_by',
  'reviewed_on',
  'fields',
};
final _unsafe = RegExp(
  r'[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]',
);
final _digest = RegExp(r'^[0-9a-f]{64}$');
final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool _plain(Object? text, int limit) =>
    text is String &&
    text.isNotEmpty &&
    text.runes.length <= limit &&
    text.trim() == text &&
    !_unsafe.hasMatch(text);

/// Review-gated display text for one exact canonical guide. It cannot
/// supply link targets, cue overrides, audio identity or guide ordering.
class GuideSupplementLocales {
  GuideSupplementLocales._(
    this.guideDigest,
    this._source,
    this._packs,
    this._draftLocales,
  );
  final String guideDigest;
  final Set<String> _draftLocales;
  final String _source;
  final Map<String, Map<String, String>> _packs;

  factory GuideSupplementLocales.english(String source) =>
      GuideSupplementLocales._(
        sha256.convert(utf8.encode(source)).toString(),
        source,
        const {},
        const {},
      );

  bool matches(String source) => source == _source;

  static Future<GuideSupplementLocales> load(
    AssetBundle bundle,
    String source,
  ) async {
    var result = GuideSupplementLocales.english(source);
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    for (final locale in firstFunctionGuideLocales) {
      final path = '$_prefix$locale.json';
      if (!manifest.listAssets().contains(path)) continue;
      try {
        result = result.withReviewed(locale, await bundle.loadString(path));
      } on FormatException {
        // Reject a whole invalid pack without hiding another reviewed locale.
      } on FlutterError {
        // A missing optional asset must not prevent English guides opening.
      }
    }
    final previewTag = OcfUiLocalePreview.current?.locale.toLanguageTag();
    if (previewTag != null && !result._packs.containsKey(previewTag)) {
      try {
        result = result.withDraft(
          previewTag,
          await bundle.loadString(
            'assets/catalog/function-locales-draft/guide-supplement-$previewTag.json',
          ),
        );
      } on FormatException {
        // Stale or malformed draft data never shadows the canonical guide.
      } on FlutterError {
        // The preview still opens if the optional asset is absent.
      }
    }
    return result;
  }

  GuideSupplementLocales withReviewed(String locale, String raw) {
    Never reject() =>
        throw const FormatException('Invalid reviewed guide supplement.');
    if (!firstFunctionGuideLocales.contains(locale) ||
        _packs.containsKey(locale) ||
        raw.length > 512 * 1024 ||
        utf8.encode(raw).length > 512 * 1024)
      reject();
    final base = jsonDecode(_source) as Map<String, dynamic>;
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> ||
        data.length != _keys.length ||
        !data.keys.every(_keys.contains) ||
        data['schema_version'] is! int ||
        data['schema_version'] != 1 ||
        data['status'] != 'reviewed' ||
        data['locale'] != locale ||
        data['source_locale'] != canonicalFunctionGuideLocale ||
        data['source_commit'] != base['source'] ||
        data['guide_sha256'] != guideDigest ||
        data['worksheet_sha256'] is! String ||
        !_digest.hasMatch(data['worksheet_sha256'] as String) ||
        !_plain(data['reviewed_by'], 128) ||
        data['fields'] is! Map<String, dynamic>)
      reject();
    final day = data['reviewed_on'];
    if (day is! String ||
        !_day.hasMatch(day) ||
        day.startsWith('0000') ||
        DateTime.tryParse('${day}T00:00:00Z')
                ?.toIso8601String()
                .substring(0, 10) !=
            day)
      reject();
    return _validateAndAdd(
      locale,
      base,
      data['fields'] as Map<String, dynamic>,
    );
  }

  /// Draft-only display strings, never promoted to the reviewed schema.
  GuideSupplementLocales withDraft(String locale, String raw) {
    Never reject() =>
        throw const FormatException('Invalid draft guide supplement.');
    if (!firstFunctionGuideLocales.contains(locale) ||
        _packs.containsKey(locale) ||
        raw.length > 512 * 1024 ||
        utf8.encode(raw).length > 512 * 1024) {
      reject();
    }
    final base = jsonDecode(_source) as Map<String, dynamic>;
    final data = jsonDecode(raw);
    const keys = {
      'schema_version',
      'status',
      'locale',
      'source_locale',
      'source_commit',
      'guide_sha256',
      'fields',
    };
    if (data is! Map<String, dynamic> ||
        data.length != keys.length ||
        !data.keys.every(keys.contains) ||
        data['schema_version'] is! int ||
        data['schema_version'] != 1 ||
        data['status'] != 'translation-draft' ||
        data['locale'] != locale ||
        data['source_locale'] != canonicalFunctionGuideLocale ||
        data['source_commit'] != base['source'] ||
        data['guide_sha256'] != guideDigest ||
        data['fields'] is! List) {
      reject();
    }
    final fields = <String, dynamic>{};
    final draftRows = <String, Map<String, dynamic>>{};
    for (final row in data['fields'] as List) {
      if (row is! Map<String, dynamic> || row['address'] is! String) reject();
      final address = row['address'] as String;
      if (fields.containsKey(address)) reject();
      fields[address] = row['translation'];
      draftRows[address] = row;
    }
    return _validateAndAdd(locale, base, fields, draftRows: draftRows);
  }

  GuideSupplementLocales _validateAndAdd(
    String locale,
    Map<String, dynamic> base,
    Map<String, dynamic> fields, {
    Map<String, Map<String, dynamic>>? draftRows,
  }) {
    Never reject() =>
        throw const FormatException('Invalid guide supplement fields.');
    final expected = <String, String>{};
    final targets = <String, String>{};
    final overrides = <String, String>{};
    final cues = <String>{};
    void reasons(String path, List<dynamic> rows) {
      for (final (i, row) in rows.indexed) {
        final key = '$path/$i/reason';
        expected[key] = row['reason'] as String;
        targets[key] = row['id'] as String;
        if (row['cue'] case final String cue) overrides[key] = cue;
      }
    }

    for (final entry in (base['guides'] as Map<String, dynamic>).entries) {
      final detail = entry.value as Map<String, dynamic>;
      final path = '/guides/${entry.key}';
      if (detail['tip'] case final String tip when tip.isNotEmpty) {
        expected['$path/tip'] = tip;
      }
      for (final (i, text) in (detail['duration'] as List).indexed) {
        expected['$path/duration/$i'] = text as String;
      }
      reasons('$path/related', detail['related'] as List);
      for (final row in detail['commands'] as List) {
        if (row['cue'] case final String cue when cue.isNotEmpty) cues.add(cue);
      }
    }
    for (final (i, chain) in (base['chains'] as List).indexed) {
      final path = '/chains/$i';
      expected['$path/title'] = chain['title'] as String;
      reasons('$path/steps', chain['steps'] as List);
      reasons('$path/variations', chain['variations'] as List);
    }
    if (expected.isEmpty || expected.length != fields.length) reject();
    final cuePatterns = [
      for (final cue in cues)
        RegExp(
          r'(?<![\p{L}\p{N}_])' + RegExp.escape(cue) + r'(?![\p{L}\p{N}_])',
          unicode: true,
          caseSensitive: false,
        ),
    ];
    final result = <String, String>{};
    for (final entry in expected.entries) {
      if (draftRows != null) {
        final row = draftRows[entry.key];
        final target = targets[entry.key];
        final override = overrides[entry.key];
        if (row == null ||
            row.length !=
                3 + (target == null ? 0 : 1) + (override == null ? 0 : 1) ||
            row['source'] != entry.value ||
            row['function_id_do_not_change'] != target ||
            row['spoken_cue_do_not_translate'] != override) {
          reject();
        }
      }
      final value = fields[entry.key];
      if (!_plain(value, 2000)) reject();
      final text = value as String;
      for (final pattern in cuePatterns) {
        final original = pattern
            .allMatches(entry.value)
            .map((m) => m[0])
            .join('\n');
        final translated = pattern.allMatches(text).map((m) => m[0]).join('\n');
        if (original != translated) reject();
      }
      result[entry.key] = text;
    }
    return GuideSupplementLocales._(
      guideDigest,
      _source,
      Map.unmodifiable({
        ..._packs,
        locale: Map<String, String>.unmodifiable(result),
      }),
      Set.unmodifiable({..._draftLocales, if (draftRows != null) locale}),
    );
  }

  bool isDraft(String locale) => _draftLocales.contains(_resolveTag(locale));

  String? _resolveTag(String requestedLocale) {
    var locale = normalizeFunctionGuideLocale(requestedLocale);
    while (locale != null) {
      if (_packs.containsKey(locale)) return locale;
      final i = locale.lastIndexOf('-');
      locale = i < 0 ? null : locale.substring(0, i);
    }
    return null;
  }

  Map<String, String> resolve(String locale) =>
      _packs[_resolveTag(locale)] ?? const {};
}
