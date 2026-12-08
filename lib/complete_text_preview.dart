// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';

const nativeScriptPreviewAsset = 'assets/previews/nutricia-complete-es.json';
const nativeScriptPreviewSourceRevision =
    '101bb666ca87afffac54ffa39f9b120f2e84e571';
const nativeScriptPreviewDigest =
    '533f9bef9eaf054b443c2f653e6767df6b923952881f5e81d7e63e02c7a74bae';
const nativeScriptPreviewEventCount = 43;

final _unsafe = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]',
);

typedef ScriptPreviewEvent = ({
  String id,
  String section,
  String key,
  String text,
});

/// A versioned public draft. Its entries contain no timing or audio.
final class CompleteTextPreview {
  const CompleteTextPreview._(this.events);

  final List<ScriptPreviewEvent> events;

  List<String> get paragraphs => List.unmodifiable(events.map((e) => e.text));

  static CompleteTextPreview read(
    List<int> bytes, {
    required String expectedDigest,
  }) {
    if (bytes.length > 128 * 1024 ||
        sha256.convert(bytes).toString() != expectedDigest) {
      throw const FormatException(
        'Full script does not match the pinned draft.',
      );
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, Object?> ||
        data.length != 10 ||
        data['schema'] != 'ocf-complete-session-text-preview/v1' ||
        data['status'] != 'provisional' ||
        data['locale'] != 'es' ||
        data['function_id'] != 'OCF-BOD-010' ||
        data['scope'] != 'default-narration-text-only' ||
        data['production_authorized'] != false ||
        data['official_audio_available'] != false ||
        data['sources'] is! Map<String, Object?>) {
      throw const FormatException('Unexpected full-script scope.');
    }
    final template = data['template'];
    final events = data['events'];
    if (template is! Map<String, Object?> ||
        template.length != 3 ||
        template['id'] != 'OCF-TPL-SESSION-HPLUS-LOCKED-008' ||
        template['revision'] != 'OCF-SHARED-SESSION-003' ||
        template['version'] != '8.0.0' ||
        events is! List<Object?> ||
        events.length != nativeScriptPreviewEventCount) {
      throw const FormatException(
        'The exact native text sections are missing.',
      );
    }
    final ids = <String>{};
    final rows = <ScriptPreviewEvent>[];
    for (final event in events) {
      if (event is! Map<String, Object?> ||
          event.length != 6 ||
          event['id'] is! String ||
          event['key'] is! String ||
          event['section'] is! String ||
          event['source'] is! String ||
          event['state_cues'] is! List<Object?> ||
          !ids.add(event['id']! as String)) {
        throw const FormatException('Unexpected full-script entry.');
      }
      final text = event['text'];
      if (text is! String ||
          text.trim().isEmpty ||
          text.length > 24000 ||
          text.contains(_unsafe) ||
          text.contains('{{') ||
          text.contains('}}')) {
        throw const FormatException('Unresolved or invalid full-script text.');
      }
      rows.add((
        id: event['id']! as String,
        section: event['section']! as String,
        key: event['key']! as String,
        text: text,
      ));
    }
    if (ids.first != 'function-opener.block' ||
        ids.last != 'function-closer.block') {
      throw const FormatException('Unexpected full-script boundaries.');
    }
    return CompleteTextPreview._(List.unmodifiable(rows));
  }
}
