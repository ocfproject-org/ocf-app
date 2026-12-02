// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

/// A suggested basename, not a user-chosen path. Preserve readable Unicode,
/// reject path separators and platform-reserved syntax, and bound UTF-8 bytes.
String sessionExportFilename(String title, {required bool zip}) {
  var stem = title
      .replaceAll(
        RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F\u202A-\u202E\u2066-\u2069]'),
        '_',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
  if (stem.isEmpty) stem = 'OCF session';
  if (RegExp(
    r'^(CON|PRN|AUX|NUL|COM[0-9¹²³]|LPT[0-9¹²³])(?:\.|$)',
    caseSensitive: false,
  ).hasMatch(stem)) {
    stem = 'OCF $stem';
  }
  final bounded = StringBuffer();
  var bytes = 0;
  for (final rune in stem.runes) {
    final char = String.fromCharCode(rune);
    bytes += utf8.encode(char).length;
    if (bytes > 180) break;
    bounded.write(char);
  }
  final name = bounded.toString().replaceAll(RegExp(r'[. ]+$'), '');
  return '$name.${zip ? 'zip' : 'json'}';
}
