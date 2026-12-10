// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';

final officialGuideIndexUri = Uri.https(
  'ocfproject.org',
  '/documentation-index.json',
);

/// Presentation data from the website, never a source of playback URLs.
class OfficialGuide {
  const OfficialGuide({
    required this.title,
    required this.description,
    required this.category,
    required this.cues,
    required this.examples,
  });

  final String title, description, category;
  final List<String> cues, examples;

  static final _id = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');

  static Map<String, OfficialGuide> read(List<int> body) {
    final data = jsonDecode(utf8.decode(body));
    if (data is! Map<String, Object?> ||
        data['schema_version'] != 1 ||
        data['source_commit'] is! String ||
        !RegExp(r'^[a-f0-9]{40}$').hasMatch(data['source_commit'] as String)) {
      throw const FormatException('Unsupported OCF guide index.');
    }
    final entries = data['functions'];
    if (entries is! List || entries.isEmpty || entries.length > 1000) {
      throw const FormatException('Invalid OCF guide list.');
    }
    String text(Object? value, int max, {bool optional = false}) {
      if (value == null && optional) return '';
      if (value is! String ||
          value.length > max ||
          (!optional && value.trim().isEmpty)) {
        throw const FormatException('Invalid OCF guide text.');
      }
      return value.trim();
    }

    List<String> texts(Object? value) {
      if (value == null) return const [];
      if (value is! List || value.length > 100) {
        throw const FormatException('Invalid OCF guide details.');
      }
      return List.unmodifiable(value.map((term) => text(term, 2000)));
    }

    final result = <String, OfficialGuide>{};
    for (final entry in entries) {
      if (entry is! Map<String, Object?>) {
        throw const FormatException('Invalid OCF guide entry.');
      }
      final id = entry['function_id'];
      if (id is! String ||
          !_id.hasMatch(id) ||
          entry['href'] != 'functions/$id/' ||
          result.containsKey(id)) {
        throw const FormatException('Invalid or duplicate OCF guide identity.');
      }
      result[id] = OfficialGuide(
        title: text(entry['title'], 512),
        description: text(entry['description'], 2000, optional: true),
        category: text(entry['primary_category_label'], 512, optional: true),
        cues: texts(entry['cues']),
        examples: texts(entry['search_terms']),
      );
    }
    return Map.unmodifiable(result);
  }
}

/// Validated documentation and provenance for optional display overlays.
class OfficialGuideSnapshot {
  OfficialGuideSnapshot._(this.guides, this.sha256Hex);
  final Map<String, OfficialGuide> guides;
  final String sha256Hex;

  factory OfficialGuideSnapshot.read(List<int> body) => OfficialGuideSnapshot._(
    OfficialGuide.read(body),
    sha256.convert(body).toString(),
  );
}
