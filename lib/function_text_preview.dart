// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'function_guide_locales.dart';

final _functionId = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
final _commandId = RegExp(r'^OCF-CMD-[A-Z0-9-]+$');
final _digest = RegExp(r'^[0-9a-f]{64}$');
final _control = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]',
);

typedef PreviewCue = ({
  String id,
  String role,
  String display,
  String spoken,
  String label,
  String explanation,
  String usage,
  List<String> steps,
});
typedef PreviewScriptSection = ({
  String key,
  String role,
  int repetitions,
  String text,
});

/// An explicit provisional reference. It is not an OfficialGuide, recording,
/// transcript, or session recipe, and cannot replace any of those.
final class FunctionTextPreview {
  const FunctionTextPreview._({
    required this.locale,
    required this.functionId,
    required this.title,
    required this.description,
    required this.cues,
    required this.sections,
    required this.uses,
    required this.safetyNotes,
    required this.triggerConditions,
    required this.relatedFunctions,
  });

  final String locale, functionId, title, description;
  final List<PreviewCue> cues;
  final List<PreviewScriptSection> sections;
  final List<String> uses, safetyNotes, triggerConditions;
  final List<({String id, String text})> relatedFunctions;

  /// The caller supplies the exact values from a trusted pinned preview
  /// inventory. This function does not fetch data or infer a locale.
  static FunctionTextPreview read(
    List<int> bytes, {
    required String expectedLocale,
    required String expectedFunctionId,
    required String expectedPayloadSha256,
    required Set<String> expectedCommandIds,
  }) {
    if (bytes.length > 256 * 1024 ||
        !_digest.hasMatch(expectedPayloadSha256) ||
        sha256.convert(bytes).toString() != expectedPayloadSha256) {
      _invalid('Preview payload does not match its pinned digest.');
    }
    final data = _object(jsonDecode(utf8.decode(bytes)), const {
      'schema',
      'status',
      'scope',
      'production_authorized',
      'official_audio_available',
      'locale',
      'function_id',
      'source',
      'guide',
      'script_sections',
    });
    if (data['schema'] != 'ocf-function-text-preview/v1' ||
        data['status'] != 'provisional' ||
        data['scope'] != 'function-sections-only' ||
        data['production_authorized'] != false ||
        data['official_audio_available'] != false ||
        expectedLocale == canonicalFunctionGuideLocale ||
        expectedLocale != normalizeFunctionGuideLocale(expectedLocale) ||
        data['locale'] != expectedLocale ||
        !_functionId.hasMatch(expectedFunctionId) ||
        data['function_id'] != expectedFunctionId) {
      _invalid('An exact-locale provisional function preview is required.');
    }
    final source = _object(data['source'], const {'file', 'sha256'});
    final file = _string(source['file'], 160);
    if (!file.startsWith('$expectedFunctionId-') ||
        !file.endsWith('.yaml') ||
        file.contains('/') ||
        file.contains(RegExp(r'\\')) ||
        !_digest.hasMatch(_string(source['sha256'], 64))) {
      _invalid('Invalid preview source identity.');
    }
    final guide = _object(data['guide'], const {
      'title',
      'description',
      'commands',
      'uses',
      'safety_notes',
      'trigger_conditions',
      'related_functions',
    });
    final ids = <String>{};
    final cues = <PreviewCue>[];
    for (final value in _list(guide['commands'], 64)) {
      final cue = _object(value, const {
        'id',
        'role',
        'display_cue',
        'spoken_cue',
        'label',
        'explanation',
        'usage',
        'steps',
      });
      final id = _string(cue['id'], 128);
      if (!_commandId.hasMatch(id) ||
          !expectedCommandIds.contains(id) ||
          !ids.add(id)) {
        _invalid('Unknown or repeated preview command.');
      }
      cues.add((
        id: id,
        role: _string(cue['role'], 40),
        display: _string(cue['display_cue'], 512),
        spoken: _string(cue['spoken_cue'], 512),
        label: _string(cue['label'], 512),
        explanation: _string(cue['explanation'], 12000),
        usage: _string(cue['usage'], 12000),
        steps: List.unmodifiable(
          _list(cue['steps'], 64, allowEmpty: true).map((value) {
            final step = _object(value, const {'id', 'text'});
            _string(step['id'], 128);
            return _string(step['text'], 12000);
          }),
        ),
      ));
    }
    if (ids.length != expectedCommandIds.length) {
      _invalid('Incomplete preview command coverage.');
    }
    final sections = <PreviewScriptSection>[];
    for (final value in _list(data['script_sections'], 128)) {
      final part = _object(value, const {'key', 'role', 'repetitions', 'text'});
      final key = _string(part['key'], 192);
      final count = part['repetitions'];
      if (count is! int || count < 1 || count > 100) {
        _invalid('Invalid preview repetition count.');
      }
      sections.add((
        key: key,
        role: _string(part['role'], 80),
        repetitions: count,
        text: _string(part['text'], 24000),
      ));
    }
    return FunctionTextPreview._(
      locale: expectedLocale,
      functionId: expectedFunctionId,
      title: _string(guide['title'], 512),
      description: _string(guide['description'], 12000),
      cues: List.unmodifiable(cues),
      sections: List.unmodifiable(sections),
      uses: _texts(guide['uses']),
      safetyNotes: _texts(guide['safety_notes']),
      triggerConditions: _texts(guide['trigger_conditions']),
      relatedFunctions: List.unmodifiable(
        _list(guide['related_functions'], 64, allowEmpty: true).map((value) {
          final row = _object(value, const {'id', 'text'});
          final id = _string(row['id'], 128);
          if (!_functionId.hasMatch(id)) _invalid('Invalid related function.');
          return (id: id, text: _string(row['text'], 12000));
        }),
      ),
    );
  }
}

Never _invalid(String message) => throw FormatException(message);

Map<String, Object?> _object(Object? value, Set<String> keys) {
  if (value is! Map<String, Object?> ||
      value.length != keys.length ||
      !keys.containsAll(value.keys)) {
    _invalid('Unexpected preview fields.');
  }
  return value;
}

List<String> _texts(Object? value) => List.unmodifiable(
  _list(value, 64, allowEmpty: true).map((item) => _string(item, 12000)),
);

List<Object?> _list(Object? value, int max, {bool allowEmpty = false}) {
  if (value is! List<Object?> ||
      (!allowEmpty && value.isEmpty) ||
      value.length > max) {
    _invalid('Invalid preview list.');
  }
  return value;
}

String _string(Object? value, int max) {
  if (value is! String ||
      value.length > max ||
      value.trim().isEmpty ||
      _control.hasMatch(value)) {
    _invalid('Invalid preview text.');
  }
  return value;
}
