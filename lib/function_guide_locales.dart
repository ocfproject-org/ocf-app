// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'official_guides.dart';

const canonicalFunctionGuideLocale = 'en-US';

/// Authoring priorities only. Actual supported presentation locales come
/// from [FunctionGuideLocales.availableLocales], never from this list.
const firstFunctionGuideLocales = ['es', 'pt-BR'];

final _localeTag = RegExp(
  r'^([A-Za-z]{2,8})(?:-([A-Za-z]{4}))?(?:-([A-Za-z]{2}|[0-9]{3}))?'
  r'((?:-(?:[A-Za-z0-9]{5,8}|[0-9][A-Za-z0-9]{3}))*)$',
);
final _ymd = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _unsafePlainText = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u202A-\u202E\u2066-\u2069]',
);
const _maxIndexSize = 256 * 1024;
const _maxPackSize = 512 * 1024;

Never _invalid(String message) => throw FormatException(message);

/// Normalizes ordinary language/script/region/variant tags. Platform-style
/// underscores are accepted for preferences; published packs must already use
/// canonical casing and hyphens. Extensions, malformed tags and duplicate
/// variants do not select a locale.
String? normalizeFunctionGuideLocale(String? request) {
  if (request == null || request.isEmpty || request.length > 64) return null;
  final match = _localeTag.firstMatch(request.replaceAll('_', '-'));
  if (match == null) return null;
  final language = match[1]!.toLowerCase();
  final script = match[2]?.toLowerCase();
  final region = match[3]?.toUpperCase();
  final variants = match[4]!.isEmpty
      ? const <String>[]
      : match[4]!.substring(1).toLowerCase().split('-');
  if (variants.length != variants.toSet().length) return null;
  return [
    language,
    if (script != null) script[0].toUpperCase() + script.substring(1),
    if (region != null) region,
    ...variants,
  ].join('-');
}

enum FunctionGuideLocaleMatch { exact, parent, canonicalFallback }

class LocalizedFunctionGuide {
  const LocalizedFunctionGuide._(
    this.functionId,
    this.guide,
    this.contentLocale,
    this.match,
  );

  final String functionId;
  final OfficialGuide guide;
  final String contentLocale;
  final FunctionGuideLocaleMatch match;
}

class FunctionGuideLocaleCoverage {
  const FunctionGuideLocaleCoverage._(
    this.requestedLocale,
    this.total,
    this.exact,
    this.parent,
    this.canonicalFallback,
  );

  final String? requestedLocale;
  final int total, exact, parent, canonicalFallback;
}

typedef _GuideText = ({String title, String description});

/// Offline-ready locale overlays for the Browse Official title and
/// description. The canonical source is the already validated website guide
/// index; the current SHA-256 ties each reviewed pack to its exact text.
/// Cues, search examples, category and all recording/learned identities
/// remain canonical. A guide row is localized atomically or not at all.
class FunctionGuideLocales {
  FunctionGuideLocales._(
    this.sourceCommit,
    this.sourceSha256,
    this._canonical,
    this._reviewed,
  );

  factory FunctionGuideLocales.fromDocumentationIndex(List<int> body) {
    if (body.length > _maxIndexSize) _invalid('OCF guide index is too large.');
    final canonical = OfficialGuide.read(body);
    final envelope = jsonDecode(utf8.decode(body)) as Map<String, Object?>;
    return FunctionGuideLocales._(
      envelope['source_commit'] as String,
      sha256.convert(body).toString(),
      canonical,
      const {},
    );
  }

  final String sourceCommit, sourceSha256;
  final Map<String, OfficialGuide> _canonical;
  final Map<String, Map<String, _GuideText>> _reviewed;

  List<String> get availableLocales => List.unmodifiable([
    canonicalFunctionGuideLocale,
    ...(_reviewed.keys.toList()..sort()),
  ]);

  /// Accepts only provenance-matched packs with explicit review attestation.
  /// The caller must supply this artifact through its trusted release/bundled
  /// input. Review fields are a data contract, not a signature or substitute
  /// for the upstream review. No network requests are made here.
  FunctionGuideLocales withReviewedPack(List<int> body) {
    if (body.length > _maxPackSize)
      _invalid('OCF guide translation is too large.');
    final data = jsonDecode(utf8.decode(body));
    if (data is! Map<String, Object?> ||
        data['schema_version'] != 1 ||
        data['status'] != 'reviewed' ||
        data['source_locale'] != canonicalFunctionGuideLocale ||
        data['source_commit'] != sourceCommit ||
        data['source_sha256'] != sourceSha256 ||
        !_onlyKeys(data, const {
          'schema_version',
          'locale',
          'status',
          'source_locale',
          'source_commit',
          'source_sha256',
          'reviewed_by',
          'reviewed_on',
          'functions',
        })) {
      _invalid(
        'Guide translations must be reviewed against this exact English index.',
      );
    }
    final locale = data['locale'];
    if (locale is! String ||
        locale != normalizeFunctionGuideLocale(locale) ||
        locale == canonicalFunctionGuideLocale ||
        _reviewed.containsKey(locale)) {
      _invalid('Invalid, canonical or duplicate guide translation locale.');
    }
    _plainText(data['reviewed_by'], 128, multiline: false);
    final date = data['reviewed_on'];
    if (date is! String ||
        !_ymd.hasMatch(date) ||
        DateTime.tryParse('${date}T00:00:00Z')
                ?.toIso8601String()
                .substring(0, 10) !=
            date) {
      _invalid('Guide translation is missing a valid review date.');
    }
    final entries = data['functions'];
    if (entries is! List ||
        entries.isEmpty ||
        entries.length > _canonical.length) {
      _invalid('Invalid guide translation coverage.');
    }
    final translated = <String, _GuideText>{};
    for (final entry in entries) {
      if (entry is! Map<String, Object?> ||
          !_onlyKeys(entry, const {'function_id', 'title', 'description'})) {
        _invalid('A guide translation may contain only title and description.');
      }
      final id = entry['function_id'];
      if (id is! String ||
          !_canonical.containsKey(id) ||
          translated.containsKey(id)) {
        _invalid('Unknown or duplicate translated function.');
      }
      final base = _canonical[id]!;
      if (base.description.isEmpty) {
        _invalid('Cannot supply a new description for a function without one.');
      }
      final title = _plainText(entry['title'], 512, multiline: false);
      final description = _plainText(
        entry['description'],
        2000,
        multiline: true,
      );
      final baseText = '${base.title}\n${base.description}';
      final translatedText = '$title\n$description';
      for (final cue in base.cues) {
        final literal = RegExp(RegExp.escape(cue));
        if (literal.allMatches(baseText).length !=
            literal.allMatches(translatedText).length) {
          _invalid('Guide translations must preserve embedded canonical cues.');
        }
      }
      translated[id] = (title: title, description: description);
    }
    return FunctionGuideLocales._(
      sourceCommit,
      sourceSha256,
      _canonical,
      Map.unmodifiable({
        ..._reviewed,
        locale: Map<String, _GuideText>.unmodifiable(translated),
      }),
    );
  }

  LocalizedFunctionGuide? resolve(String functionId, String? requestedLocale) =>
      _resolve(functionId, normalizeFunctionGuideLocale(requestedLocale));

  LocalizedFunctionGuide? _resolve(String functionId, String? request) {
    final base = _canonical[functionId];
    if (base == null) return null;
    var candidate = request;
    while (candidate != null && candidate != canonicalFunctionGuideLocale) {
      final localized = _reviewed[candidate]?[functionId];
      if (localized != null) {
        return LocalizedFunctionGuide._(
          functionId,
          OfficialGuide(
            title: localized.title,
            description: localized.description,
            category: base.category,
            cues: base.cues,
            examples: base.examples,
          ),
          candidate,
          request == candidate
              ? FunctionGuideLocaleMatch.exact
              : FunctionGuideLocaleMatch.parent,
        );
      }
      final separator = candidate.lastIndexOf('-');
      candidate = separator == -1 ? null : candidate.substring(0, separator);
    }
    return LocalizedFunctionGuide._(
      functionId,
      base,
      canonicalFunctionGuideLocale,
      request == canonicalFunctionGuideLocale
          ? FunctionGuideLocaleMatch.exact
          : FunctionGuideLocaleMatch.canonicalFallback,
    );
  }

  FunctionGuideLocaleCoverage coverage(String? requestedLocale) {
    final request = normalizeFunctionGuideLocale(requestedLocale);
    var exact = 0, parent = 0, fallback = 0;
    for (final id in _canonical.keys) {
      switch (_resolve(id, request)!.match) {
        case FunctionGuideLocaleMatch.exact:
          exact++;
        case FunctionGuideLocaleMatch.parent:
          parent++;
        case FunctionGuideLocaleMatch.canonicalFallback:
          fallback++;
      }
    }
    return FunctionGuideLocaleCoverage._(
      request,
      _canonical.length,
      exact,
      parent,
      fallback,
    );
  }
}

bool _onlyKeys(Map<String, Object?> data, Set<String> expected) =>
    data.length == expected.length && data.keys.every(expected.contains);

String _plainText(Object? input, int limit, {required bool multiline}) {
  if (input is! String ||
      input.isEmpty ||
      input.length > limit ||
      input.trim().isEmpty ||
      _unsafePlainText.hasMatch(input) ||
      (!multiline && RegExp(r'[\n\r\t]').hasMatch(input))) {
    _invalid('Invalid guide translation text.');
  }
  return input.trim();
}
