// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'morning_cue_catalog.dart';
import 'web_backup.dart';

/// Bind an explicitly admitted display-only catalog to the exact originals
/// already supplied by this app. This never creates or changes a portable row.
MorningCuePresentation? Function(JsonObject) historicalMorningDisplay(
  String raw, {
  required String locale,
  required String payloadSha256,
  required String originalCatalogSha256,
  required Iterable<MorningCueChoice> originals,
}) {
  final prefix = switch (locale) {
    'es' => 'Activa: ',
    'pt-BR' => 'Ative: ',
    'fr' => 'Active : ',
    'zh-Hans' => '启动',
    _ => null,
  };
  if (prefix == null) return (_) => null;
  Never invalid() =>
      throw const FormatException('Unexpected historical cue display catalog.');
  final bytes = utf8.encode(raw);
  if (bytes.length > 128 * 1024 ||
      sha256.convert(bytes).toString() != payloadSha256)
    invalid();
  final payload = jsonDecode(raw);
  if (payload is! JsonObject ||
      payload['schema'] != 'ocf-historical-morning-cues/v1' ||
      payload['status'] != 'provisional-reading-translation')
    invalid();
  final source = payload['source'];
  final conventions = payload['conventions'];
  final rows = payload['rows'];
  if (source is! JsonObject ||
      source['sha256'] != originalCatalogSha256 ||
      conventions is! JsonObject ||
      rows is! JsonObject)
    invalid();
  final copy = conventions[locale];
  if (copy is! JsonObject) invalid();
  String readText(Object? value, int max) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > max ||
        value.codeUnits.any((c) => c < 32 || c == 127))
      invalid();
    return value;
  }

  final note = readText(copy['label'], 100);
  final originalLabel = readText(copy['originalLabel'], 100);
  final english = <String, String>{};
  for (final choice in originals) {
    final row = choice.row;
    if (row['kind'] != 'hplus') continue;
    final command = row['command'];
    final text = row['text'];
    if (command is! String || text is! String || english.containsKey(command)) {
      invalid();
    }
    english[command] = text;
  }
  if (english.length != 65 ||
      rows.length != english.length ||
      !english.keys.every(rows.containsKey))
    invalid();
  final presentations = <String, MorningCuePresentation>{};
  for (final entry in english.entries) {
    final pair = rows[entry.key];
    if (pair is! JsonObject ||
        (pair.length != 2 && pair.length != 3 && pair.length != 4) ||
        !pair.containsKey('es') ||
        !pair.containsKey('pt-BR') ||
        (pair.length >= 3 && !pair.containsKey('fr')) ||
        (pair.length == 4 && !pair.containsKey('zh-Hans')) ||
        (locale == 'fr' && !pair.containsKey('fr')) ||
        (locale == 'zh-Hans' && !pair.containsKey('zh-Hans')))
      invalid();
    final display = pair[locale];
    if (display is! JsonObject || display.length != 2) invalid();
    final title = readText(display['title'], 120);
    final text = readText(display['cue'], 240);
    if (!text.startsWith(prefix)) invalid();
    presentations[entry.key] = (
      text: text,
      label: '$title · $note · $originalLabel: ${entry.value}',
    );
  }
  return (row) {
    final key = row['command'];
    if (row['kind'] != 'hplus' ||
        key is! String ||
        !english.containsKey(key) ||
        row['text'] != english[key])
      return null;
    return presentations[key];
  };
}
