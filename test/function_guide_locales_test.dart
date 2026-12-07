// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/function_guide_locales.dart';

const _first = 'OCF-BOD-003';
const _second = 'OCF-FND-004';
const _third = 'OCF-SLP-005';

List<int> _index() => utf8.encode(
  jsonEncode({
    'schema_version': 1,
    'source_commit': 'a' * 40,
    'functions': [
      {
        'function_id': _first,
        'href': 'functions/$_first/',
        'title': 'Comfort',
        'description': 'In this example, say Plus Comfort.',
        'primary_category_label': 'Body',
        'cues': ['Plus Comfort'],
        'search_terms': ['release tension'],
      },
      {
        'function_id': _second,
        'href': 'functions/$_second/',
        'title': 'Relax',
        'description': 'Make room for attention.',
        'cues': ['Plus Relax'],
      },
      {
        'function_id': _third,
        'href': 'functions/$_third/',
        'title': 'Sleep Easy',
        'description': 'An example guide without reviewed translations.',
      },
    ],
  }),
);

// Synthetic fixture only. These strings and attestations are never shipped.
const _es = {
  'function_id': _first,
  'title': 'Comodidad',
  'description': 'En este ejemplo, di Plus Comfort.',
};
const _esMx = {
  'function_id': _second,
  'title': 'Relajación',
  'description': 'Haz espacio para la atención.',
};
const _ptBr = {
  'function_id': _first,
  'title': 'Conforto',
  'description': 'Neste exemplo, diga Plus Comfort.',
};

List<int> _pack(
  FunctionGuideLocales base,
  String locale,
  List<Map<String, Object>> functions, {
  Map<String, Object?> edits = const {},
}) => utf8.encode(
  jsonEncode({
    'schema_version': 1,
    'locale': locale,
    'status': 'reviewed',
    'source_locale': 'en-US',
    'source_commit': base.sourceCommit,
    'source_sha256': base.sourceSha256,
    'reviewed_by': 'Synthetic test reviewer',
    'reviewed_on': '2026-12-07',
    'functions': functions,
    ...edits,
  }),
);

void main() {
  test('normalizes language script and region with no ambiguous aliases', () {
    expect(normalizeFunctionGuideLocale('PT_br'), 'pt-BR');
    expect(normalizeFunctionGuideLocale('ES-419'), 'es-419');
    expect(normalizeFunctionGuideLocale('zh_hAnt_tw'), 'zh-Hant-TW');
    expect(normalizeFunctionGuideLocale('sl-rozaj-biske'), 'sl-rozaj-biske');
    for (final bad in [
      null,
      '',
      'es-',
      'es--MX',
      'sl-rozaj-rozaj',
      'es!!',
      'es-MX-x-dev',
    ]) {
      expect(normalizeFunctionGuideLocale(bad), isNull);
    }
  });

  test('scope-limited guide text applies per function with visible fallback coverage', () {
    final canonical = FunctionGuideLocales.fromDocumentationIndex(_index());
    final languages = canonical
        .withReviewedPack(_pack(canonical, 'es', [_es]))
        .withReviewedPack(_pack(canonical, 'es-MX', [_esMx]))
        .withReviewedPack(_pack(canonical, 'pt-BR', [_ptBr]));
    expect(canonical.availableLocales, ['en-US']);
    expect(languages.availableLocales, ['en-US', 'es', 'es-MX', 'pt-BR']);

    final n = languages.resolve(_first, 'es-MX')!;
    expect(n.functionId, _first);
    expect(n.contentLocale, 'es');
    expect(n.match, FunctionGuideLocaleMatch.parent);
    expect(n.guide.title, 'Comodidad');
    expect(n.guide.description, 'En este ejemplo, di Plus Comfort.');
    expect(n.guide.category, 'Body');
    expect(n.guide.cues, ['Plus Comfort']);
    expect(n.guide.examples, ['release tension']);
    expect(languages.resolve(_second, 'es-MX')!.contentLocale, 'es-MX');
    expect(languages.resolve(_first, 'pt_BR')!.guide.title, 'Conforto');
    expect(languages.resolve(_first, 'pt-PT')!.guide.title, 'Comfort');
    expect(languages.resolve(_first, 'pt')!.contentLocale, 'en-US');
    expect(languages.resolve(_third, 'es-419')!.contentLocale, 'en-US');
    expect(languages.resolve(_third, 'invalid!')!.guide.title, 'Sleep Easy');
    expect(languages.resolve('OCF-XXX-001', 'es'), isNull);

    final coverage = languages.coverage('es-mx');
    expect(coverage.requestedLocale, 'es-MX');
    expect(
      (
        coverage.total,
        coverage.exact,
        coverage.parent,
        coverage.canonicalFallback,
      ),
      (3, 1, 1, 1),
    );
    expect(languages.coverage('en-US').exact, 3);
    expect(languages.coverage('pt-PT').canonicalFallback, 3);
  });

  test('unreviewed fixtures, stale provenance and malformed attestations do not count', () {
    final base = FunctionGuideLocales.fromDocumentationIndex(_index());
    for (final edits in [
      {'status': 'machine'},
      {'status': 'draft'},
      {'source_locale': 'es'},
      {'source_commit': 'b' * 40},
      {'source_sha256': 'f' * 64},
      {'reviewed_by': ''},
      {'reviewed_on': '2026-02-31'},
      {'reviewed_on': '2026-12-07\n'},
    ]) {
      expect(
        () => base.withReviewedPack(_pack(base, 'es', [_es], edits: edits)),
        throwsFormatException,
      );
    }
    final whitespaceUpdate = FunctionGuideLocales.fromDocumentationIndex([
      ..._index(),
      10,
    ]);
    expect(whitespaceUpdate.sourceCommit, base.sourceCommit);
    expect(whitespaceUpdate.sourceSha256, isNot(base.sourceSha256));
    expect(
      () => whitespaceUpdate.withReviewedPack(_pack(base, 'es', [_es])),
      throwsFormatException,
    );
    expect(base.coverage('es').canonicalFallback, 3);
    expect(base.coverage('es').exact, 0);
  });

  test('rejects missing text, duplicate identity, unsafe overrides and noncanonical pack locale', () {
    final base = FunctionGuideLocales.fromDocumentationIndex(_index());
    for (final functions in [
      [_es, _es],
      [
        {..._es, 'function_id': 'OCF-XXX-001'},
      ],
      [
        {..._es, 'title': ''},
      ],
      [
        {..._es, 'description': ' '},
      ],
      [
        {..._es, 'title': 'bad\nmultiline'},
      ],
      [
        {..._es, 'description': 'En este ejemplo, di Más Comodidad.'},
      ],
      [
        {..._es, 'description': 'Plus Comfort\u202E'},
      ],
      [
        {
          ..._es,
          'cues': ['Replaced'],
        },
      ],
      [
        {..._es, 'recording_url': 'https://example.invalid'},
      ],
    ]) {
      expect(
        () => base.withReviewedPack(_pack(base, 'es', functions)),
        throwsFormatException,
      );
    }
    for (final locale in ['ES', 'pt_br', 'en-US', 'es-XX-@']) {
      expect(
        () => base.withReviewedPack(_pack(base, locale, [_es])),
        throwsFormatException,
      );
    }
    final withEs = base.withReviewedPack(_pack(base, 'es', [_es]));
    expect(
      () => withEs.withReviewedPack(_pack(base, 'es', [_es])),
      throwsFormatException,
    );
  });

  test(
    'current bundled guide index can resolve either planned locale offline',
    () async {
      final body = await File('assets/catalog/documentation-index.json')
          .readAsBytes();
      final canonical = FunctionGuideLocales.fromDocumentationIndex(body);
      expect(canonical.availableLocales, ['en-US']);
      final english = canonical.coverage('en-US');
      expect(english.total, greaterThan(0));
      expect(english.exact, english.total);
      expect(firstFunctionGuideLocales, ['es', 'pt-BR']);
      for (final locale in firstFunctionGuideLocales) {
        final coverage = canonical.coverage(locale);
        expect(coverage.exact + coverage.parent, 0);
        expect(coverage.canonicalFallback, english.total);
        expect(canonical.resolve(_first, locale)?.contentLocale, 'en-US');
      }
    },
  );
}
