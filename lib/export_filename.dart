// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

/// A suggested basename, not a user-chosen path. Preserve readable Unicode,
/// reject path separators and platform-reserved syntax, and bound UTF-8 bytes.
String sessionExportFilename(String title, {required bool zip}) =>
    _exportFilename(title, zip ? 'zip' : 'json');

String clipWavFilename(String title) => _exportFilename(
  title.replaceFirst(RegExp(r'\.wav$', caseSensitive: false), ''),
  'wav',
);

String timelineFlacFilename(String title) => _exportFilename(title, 'flac');

String officialMp3ExportFilename(String title) => _exportFilename(title, 'mp3');

String officialFlacExportFilename(String title) =>
    _exportFilename(title, 'flac');

/// Readable export names use the release's canonical function identity when
/// available, not the asset ID or text guessed from a title.
String officialRecordingExportStem({
  required String? functionId,
  required String title,
  required String locale,
  required String voice,
  required String edition,
}) {
  var readable = title.trim();
  if (functionId != null) {
    final prefix = RegExp(
      '^${RegExp.escape(functionId)}'
      r'(?:[\s:–—-]+|$)',
      caseSensitive: false,
    );
    readable = readable.replaceFirst(prefix, '').trim();
  }
  // Keep disambiguating fields even if a catalog title is unusually long.
  return [
    if (functionId != null) functionId,
    _boundedUtf8(readable.isEmpty ? 'Session' : readable, 82),
    _boundedUtf8(locale, 17),
    _boundedUtf8(voice, 42),
    _boundedUtf8(edition, 16),
  ].join(' - ');
}

String _exportFilename(String title, String extension) {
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
  final name = _boundedUtf8(stem, 180).replaceAll(RegExp(r'[. ]+$'), '');
  return '$name.$extension';
}

String _boundedUtf8(String value, int maxBytes) {
  final bounded = StringBuffer();
  var bytes = 0;
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    bytes += utf8.encode(char).length;
    if (bytes > maxBytes) break;
    bounded.write(char);
  }
  return bounded.toString();
}
