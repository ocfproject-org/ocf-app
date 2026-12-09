// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'function_text_preview.dart';

const spanishCatalogPreviewEnabled = bool.fromEnvironment(
  'OCF_SPANISH_CATALOG_PREVIEW',
);
const _asset = 'assets/previews/spanish-function-catalog.json';
const _sha256 =
    'd6218ee9435ca843f4be5461e7ee759fd72b2ad08fd958af3ee1e85f9330a99c';
const _revision = '6c2be67e432879f3f938bc261a6e2c207c749a3d';
final _id = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
final _unsafe = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]',
);

/// Explicit internal Spanish text/personal recording only. Neither locale
/// selection nor the official recording/edition resolver reads this catalog.
final class SpanishCatalogPreview {
  SpanishCatalogPreview._(this.timingSha256, this._rows, this.prompts);

  final String timingSha256;
  final Map<String, Object?> _rows;
  final Map<String, String> prompts;

  String get revision => _revision;
  Iterable<String> get functionIds => _rows.keys;

  static Future<SpanishCatalogPreview>? _loaded;
  static Future<SpanishCatalogPreview> load() {
    if (!spanishCatalogPreviewEnabled) {
      throw const FormatException('Spanish catalog preview is disabled.');
    }
    return _loaded ??= _read();
  }

  static Future<SpanishCatalogPreview> _read() async {
    final data = await rootBundle.load(_asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (bytes.length > 2 * 1024 * 1024 ||
        sha256.convert(bytes).toString() != _sha256) {
      throw const FormatException('Unexpected Spanish catalog digest.');
    }
    final asset = _map(jsonDecode(utf8.decode(bytes)));
    final rows = _map(asset['functions']);
    if (asset['schema'] != 'ocf-app-spanish-draft/v1' ||
        asset['locale'] != 'es' ||
        asset['status'] != 'provisional' ||
        asset['productionAuthorized'] != false ||
        asset['coreRevision'] != _revision ||
        rows.isEmpty ||
        rows.length > 59 ||
        rows.keys.any((id) => !_id.hasMatch(id))) {
      throw const FormatException('Unexpected Spanish catalog identity.');
    }
    final prompts = _map(asset['prompts']);
    return SpanishCatalogPreview._(
      _text(asset['timingSha256']),
      Map.unmodifiable(rows),
      Map.unmodifiable({
        for (final row in prompts.entries) row.key: _text(row.value),
      }),
    );
  }

  bool canSelfRecord(String id) =>
      _rows.containsKey(id) && _map(_rows[id])['selfRecord'] == true;

  FunctionTextPreview function(String id) {
    final row = _map(_rows[id]);
    final commands = row['commands'];
    if (commands is! List<Object?> ||
        commands.isEmpty ||
        commands.length > 64) {
      throw const FormatException('Invalid Spanish command inventory.');
    }
    final ids = commands.map(_text).toSet();
    if (ids.length != commands.length) {
      throw const FormatException('Duplicate Spanish command identity.');
    }
    return FunctionTextPreview.read(
      utf8.encode(_text(row['payload'], maxLength: 256 * 1024, json: true)),
      expectedLocale: 'es',
      expectedFunctionId: id,
      expectedPayloadSha256: _text(row['sha256']),
      expectedCommandIds: ids,
    );
  }
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException('Malformed provisional Spanish catalog.');
}

String _text(Object? value, {int maxLength = 24000, bool json = false}) {
  if (value is String &&
      value.length <= maxLength &&
      value.trim().isNotEmpty &&
      !_unsafe.hasMatch(value) &&
      (json || (!value.contains('{{') && !value.contains('}}')))) {
    return value;
  }
  throw const FormatException('Malformed provisional Spanish text.');
}
