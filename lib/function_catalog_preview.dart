// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'function_text_preview.dart';

const spanishCatalogPreviewEnabled = bool.fromEnvironment(
  'OCF_SPANISH_CATALOG_PREVIEW',
);
const ptBrCatalogPreviewEnabled = bool.fromEnvironment(
  'OCF_PT_BR_CATALOG_PREVIEW',
);
const ptBrPersonalRecordingPreview = bool.fromEnvironment(
  'OCF_PT_BR_PERSONAL_RECORDING_PREVIEW',
);
const _sources = {
  'es': (
    asset: 'assets/previews/spanish-function-catalog.json',
    sha: 'd6218ee9435ca843f4be5461e7ee759fd72b2ad08fd958af3ee1e85f9330a99c',
    revision: '6c2be67e432879f3f938bc261a6e2c207c749a3d',
    schema: 'ocf-app-spanish-draft/v1',
  ),
  'pt-BR': (
    asset: 'assets/previews/pt-br-function-catalog.json',
    sha: '846fecc4404cc697745f23e529e6a4c3dc0da66425fef6565894128371226a3a',
    revision: '4acd4c7617cea502bd81eee006473b10a12b33f0',
    schema: 'ocf-app-pt-br-draft/v1',
  ),
};
final _id = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
final _unsafe = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]',
);

/// Explicit internal provisional text/personal recording only. Neither locale
/// selection nor the official recording/edition resolver reads this catalog.
final class FunctionCatalogPreview {
  FunctionCatalogPreview._(
    this.locale,
    this.revision,
    this.timingSha256,
    this._rows,
    this.prompts,
  );

  final String timingSha256;
  final Map<String, Object?> _rows;
  final Map<String, String> prompts;

  final String locale, revision;
  Iterable<String> get functionIds => _rows.keys;

  static final _loaded = <String, Future<FunctionCatalogPreview>>{};
  static Future<FunctionCatalogPreview> load(String locale) {
    final enabled = switch (locale) {
      'es' => spanishCatalogPreviewEnabled,
      'pt-BR' => ptBrCatalogPreviewEnabled,
      _ => false,
    };
    if (!enabled) throw const FormatException('Catalog preview is disabled.');
    return _loaded.putIfAbsent(locale, () => _read(locale));
  }

  static Future<FunctionCatalogPreview> _read(String locale) async {
    final source = _sources[locale]!;
    final data = await rootBundle.load(source.asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (bytes.length > 2 * 1024 * 1024 ||
        sha256.convert(bytes).toString() != source.sha) {
      throw const FormatException('Unexpected draft catalog digest.');
    }
    final asset = _map(jsonDecode(utf8.decode(bytes)));
    final rows = _map(asset['functions']);
    if (asset['schema'] != source.schema ||
        asset['locale'] != locale ||
        asset['status'] != 'provisional' ||
        asset['productionAuthorized'] != false ||
        asset['coreRevision'] != source.revision ||
        rows.isEmpty ||
        rows.length != 59 ||
        rows.keys.any((id) => !_id.hasMatch(id))) {
      throw const FormatException('Unexpected draft catalog identity.');
    }
    final prompts = _map(asset['prompts']);
    return FunctionCatalogPreview._(
      locale,
      source.revision,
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
      throw const FormatException('Invalid draft command inventory.');
    }
    final ids = commands.map(_text).toSet();
    if (ids.length != commands.length) {
      throw const FormatException('Duplicate draft command identity.');
    }
    return FunctionTextPreview.read(
      utf8.encode(_text(row['payload'], maxLength: 256 * 1024, json: true)),
      expectedLocale: locale,
      expectedFunctionId: id,
      expectedPayloadSha256: _text(row['sha256']),
      expectedCommandIds: ids,
    );
  }
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException('Malformed provisional draft catalog.');
}

String _text(Object? value, {int maxLength = 24000, bool json = false}) {
  if (value is String &&
      value.length <= maxLength &&
      value.trim().isNotEmpty &&
      !_unsafe.hasMatch(value) &&
      (json || (!value.contains('{{') && !value.contains('}}')))) {
    return value;
  }
  throw const FormatException('Malformed provisional draft text.');
}
