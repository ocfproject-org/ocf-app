// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Editable text-only interchange, distinct from an official catalog or session.
const customFunctionFormat = 'org.ocfproject.custom-function';
const customFunctionCapability = 'ocf.custom-function.recipe.v1';
const customFunctionByteLimit = 128 * 1024;
const customFunctionCueLimit = 32;

final _customId = RegExp(
  r'^ocf\.custom\.[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
);
final _digest = RegExp(r'^[a-f0-9]{64}$');
final _commit = RegExp(r'^[a-f0-9]{40}$');
final _locale = RegExp(r'^[a-z]{2,3}(?:-[a-zA-Z0-9]{2,8}){0,3}$');
final _cueId = RegExp(r'^cue\.[a-z][a-z0-9-]{0,47}$');
final _templateId = RegExp(r'^ocf\.starter\.[a-z][a-z0-9-]{0,63}$');

bool isCustomFunctionIdentity(String value) =>
    _customId.stringMatch(value) == value;
bool isCustomFunctionRevision(String value) =>
    _digest.stringMatch(value) == value;

Never _invalid(String field) =>
    throw FormatException('Invalid custom function: $field.');

Map<String, Object?> _object(Object? value, Set<String> fields, String name) {
  if (value is! Map<String, Object?> ||
      value.length != fields.length ||
      !fields.every(value.containsKey)) {
    _invalid(name);
  }
  return value;
}

List<Object?> _array(Object? value, int limit, String name) {
  if (value is! List<Object?> || value.length > limit) _invalid(name);
  return value;
}

String _text(Object? value, int limit, String name, {bool empty = false}) {
  if (value is! String ||
      (!empty && value.trim().isEmpty) ||
      value.length > limit) {
    _invalid(name);
  }
  // Preserve exact Unicode and line breaks, rejecting control characters and
  // unpaired UTF-16 code units that would hash as replacement characters.
  for (var i = 0; i < value.length; i++) {
    final c = value.codeUnitAt(i);
    if (c >= 0xd800 && c <= 0xdbff) {
      if (++i == value.length ||
          value.codeUnitAt(i) < 0xdc00 ||
          value.codeUnitAt(i) > 0xdfff) {
        _invalid(name);
      }
    } else if ((c >= 0xdc00 && c <= 0xdfff) ||
        (c < 32 && c != 9 && c != 10 && c != 13) ||
        c == 127) {
      _invalid(name);
    }
  }
  return value;
}

String _match(Object? value, RegExp pattern, String name) {
  if (value is! String || pattern.stringMatch(value) != value) {
    _invalid(name);
  }
  return value;
}

String customFunctionDigest(String text) =>
    sha256.convert(utf8.encode(text)).toString();

Object? _sortedJson(Object? value) {
  if (value is Map<String, Object?>) {
    final keys = value.keys.toList()..sort();
    return {for (final key in keys) key: _sortedJson(value[key])};
  }
  if (value is List<Object?>) return value.map(_sortedJson).toList();
  return value;
}

String customFunctionCanonicalJson(Object? value) =>
    jsonEncode(_sortedJson(value));

/// Reject duplicate object names (including escape-equivalent names) and
/// excessive nesting before jsonDecode can silently discard such names.
class _JsonShape {
  _JsonShape(this.source);
  final String source;
  int at = 0;

  void check() {
    _value(0);
    _space();
    if (at != source.length) _invalid('JSON');
  }

  void _space() {
    while (at < source.length &&
        const [9, 10, 13, 32].contains(source.codeUnitAt(at))) {
      at++;
    }
  }

  bool _take(String token) {
    _space();
    if (source.startsWith(token, at)) {
      at += token.length;
      return true;
    }
    return false;
  }

  void _must(String token) {
    if (!_take(token)) _invalid('JSON');
  }

  String _string() {
    _space();
    final start = at;
    _must('"');
    while (at < source.length) {
      final c = source.codeUnitAt(at++);
      if (c == 34) {
        final value = jsonDecode(source.substring(start, at));
        if (value is! String) _invalid('JSON string');
        return value;
      }
      if (c == 92 && at < source.length) at++;
    }
    _invalid('JSON string');
  }

  void _value(int depth) {
    if (depth > 16) _invalid('JSON nesting');
    if (_take('{')) {
      final keys = <String>{};
      if (_take('}')) return;
      do {
        final key = _string();
        if (!keys.add(key)) _invalid('duplicate JSON field');
        _must(':');
        _value(depth + 1);
      } while (_take(','));
      _must('}');
    } else if (_take('[')) {
      if (_take(']')) return;
      do {
        _value(depth + 1);
      } while (_take(','));
      _must(']');
    } else if (at < source.length && source.codeUnitAt(at) == 34) {
      _string();
    } else {
      final start = at;
      while (at < source.length &&
          !const [9, 10, 13, 32, 44, 93, 125].contains(source.codeUnitAt(at))) {
        at++;
      }
      if (start == at) _invalid('JSON value');
      jsonDecode(source.substring(start, at));
    }
  }
}

enum CustomFunctionSlot { opener, body, closer }

/// Usage is declared by explicit slot references. Neither display nor spoken
/// phrases are generated or inserted automatically.
class CustomFunctionCue {
  factory CustomFunctionCue({
    required String id,
    required String role,
    required String display,
    required String spoken,
    String pronunciation = '',
  }) => CustomFunctionCue._(
    _match(id, _cueId, 'cue id'),
    _text(role, 80, 'cue role'),
    _text(display, 160, 'display cue'),
    _text(spoken, 160, 'spoken cue'),
    _text(pronunciation, 160, 'pronunciation', empty: true),
  );

  CustomFunctionCue._(
    this.id,
    this.role,
    this.display,
    this.spoken,
    this.pronunciation,
  );

  factory CustomFunctionCue.fromJson(Object? value) {
    final row = _object(value, {
      'id',
      'role',
      'display',
      'spoken',
      'pronunciation',
    }, 'cue');
    return CustomFunctionCue._(
      _match(row['id'], _cueId, 'cue id'),
      _text(row['role'], 80, 'cue role'),
      _text(row['display'], 160, 'display cue'),
      _text(row['spoken'], 160, 'spoken cue'),
      _text(row['pronunciation'], 160, 'pronunciation', empty: true),
    );
  }

  final String id, role, display, spoken, pronunciation;

  Map<String, Object?> toJson() => {
    'id': id,
    'role': role,
    'display': display,
    'spoken': spoken,
    'pronunciation': pronunciation,
  };
}

class CustomFunctionWording {
  factory CustomFunctionWording(String text, Iterable<String> cueIds) {
    final ids = cueIds.take(customFunctionCueLimit + 1).toList();
    if (ids.length > customFunctionCueLimit ||
        ids.toSet().length != ids.length) {
      _invalid('slot cue references');
    }
    for (final id in ids) {
      _match(id, _cueId, 'slot cue reference');
    }
    return CustomFunctionWording._(
      _text(text, 16000, 'slot wording'),
      List.unmodifiable(ids),
    );
  }

  CustomFunctionWording._(this.text, this.cueIds);

  factory CustomFunctionWording.fromJson(Object? value) {
    final row = _object(value, {'text', 'cueIds', 'wordingSha256'}, 'slot');
    final result = CustomFunctionWording(
      _text(row['text'], 16000, 'slot wording'),
      _array(
        row['cueIds'],
        customFunctionCueLimit,
        'slot cues',
      ).map((id) => _match(id, _cueId, 'slot cue reference')),
    );
    if (row['wordingSha256'] != result.wordingSha256) _invalid('slot digest');
    return result;
  }

  final String text;
  final List<String> cueIds;
  String get wordingSha256 => customFunctionDigest(text);

  Map<String, Object?> toJson() => {
    'text': text,
    'cueIds': cueIds,
    'wordingSha256': wordingSha256,
  };
}

/// An exact dependency, never an official function origin/learning identity.
/// An imported recipe can be inspected without its matching local template.
class CustomFunctionTemplateRef {
  factory CustomFunctionTemplateRef({
    required String id,
    required int version,
    required String canonicalSourceRevision,
    required String digest,
    required String locale,
  }) {
    if (version < 1 || version > 10000) _invalid('template version');
    return CustomFunctionTemplateRef._(
      _match(id, _templateId, 'template id'),
      version,
      _match(canonicalSourceRevision, _commit, 'template source'),
      _match(digest, _digest, 'template digest'),
      _match(locale, _locale, 'template locale'),
    );
  }

  CustomFunctionTemplateRef._(
    this.id,
    this.version,
    this.canonicalSourceRevision,
    this.digest,
    this.locale,
  );

  factory CustomFunctionTemplateRef.fromJson(Object? value) {
    final row = _object(value, {
      'id',
      'version',
      'canonicalSourceRevision',
      'digest',
      'locale',
    }, 'template');
    final version = row['version'];
    if (version is! int) _invalid('template version');
    return CustomFunctionTemplateRef(
      id: _match(row['id'], _templateId, 'template id'),
      version: version,
      canonicalSourceRevision: _match(
        row['canonicalSourceRevision'],
        _commit,
        'template source',
      ),
      digest: _match(row['digest'], _digest, 'template digest'),
      locale: _match(row['locale'], _locale, 'template locale'),
    );
  }

  final String id, canonicalSourceRevision, digest, locale;
  final int version;

  Map<String, Object?> toJson() => {
    'id': id,
    'version': version,
    'canonicalSourceRevision': canonicalSourceRevision,
    'digest': digest,
    'locale': locale,
  };

  bool matches(CustomFunctionTemplateRef other) =>
      customFunctionCanonicalJson(toJson()) ==
      customFunctionCanonicalJson(other.toJson());
}

/// Text-only immutable revision. Shared preparation settings, media and take
/// references need later explicit integration capabilities; reject unknown
/// fields/capabilities rather than silently losing playback behavior.
class CustomFunctionRecipe {
  factory CustomFunctionRecipe.create({
    required String title,
    String description = '',
    required CustomFunctionTemplateRef template,
    required Map<CustomFunctionSlot, CustomFunctionWording> slots,
    required Iterable<CustomFunctionCue> cues,
  }) => CustomFunctionRecipe._validated(
    id: newId(),
    parentRevision: null,
    title: title,
    description: description,
    locale: template.locale,
    template: template,
    slots: slots,
    cues: cues,
  );

  static String newId() {
    final rng = Random.secure();
    final bytes = List.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'ocf.custom.' +
        hex.substring(0, 8) +
        '-' +
        hex.substring(8, 12) +
        '-' +
        hex.substring(12, 16) +
        '-' +
        hex.substring(16, 20) +
        '-' +
        hex.substring(20);
  }

  factory CustomFunctionRecipe._validated({
    required String id,
    required String? parentRevision,
    required String title,
    required String description,
    required String locale,
    required CustomFunctionTemplateRef template,
    required Map<CustomFunctionSlot, CustomFunctionWording> slots,
    required Iterable<CustomFunctionCue> cues,
  }) {
    _match(id, _customId, 'custom identity');
    if (parentRevision != null)
      _match(parentRevision, _digest, 'parent revision');
    _text(title, 120, 'title');
    _text(description, 4000, 'description', empty: true);
    _match(locale, _locale, 'script locale');
    if (locale != template.locale) _invalid('template locale mismatch');
    final list = cues.take(customFunctionCueLimit + 1).toList();
    if (list.length > customFunctionCueLimit ||
        list.map((cue) => cue.id).toSet().length != list.length ||
        slots.length != CustomFunctionSlot.values.length ||
        !CustomFunctionSlot.values.every(slots.containsKey)) {
      _invalid('slots or cues');
    }
    final ids = list.map((cue) => cue.id).toSet();
    final referenced = slots.values.expand((wording) => wording.cueIds).toSet();
    if (ids.length != referenced.length || !ids.containsAll(referenced)) {
      _invalid('unresolved or unused cue references');
    }
    final result = CustomFunctionRecipe._(
      id,
      parentRevision,
      title,
      description,
      locale,
      template,
      Map.unmodifiable(slots),
      List.unmodifiable(list),
    );
    if (utf8.encode(result.encode()).length > customFunctionByteLimit) {
      _invalid('recipe size');
    }
    return result;
  }

  CustomFunctionRecipe._(
    this.id,
    this.parentRevision,
    this.title,
    this.description,
    this.locale,
    this.template,
    this.slots,
    this.cues,
  );

  factory CustomFunctionRecipe.decode(String source) {
    if (utf8.encode(source).length > customFunctionByteLimit) {
      _invalid('recipe size');
    }
    _JsonShape(source).check();
    final row = _object(jsonDecode(source), {
      'format',
      'schemaVersion',
      'requiredCapabilities',
      'id',
      'revision',
      'parentRevision',
      'title',
      'description',
      'locale',
      'template',
      'slots',
      'cues',
      'provenance',
    }, 'recipe envelope');
    final caps = _array(row['requiredCapabilities'], 1, 'capabilities');
    if (row['format'] != customFunctionFormat ||
        row['schemaVersion'] is! int ||
        row['schemaVersion'] != 1 ||
        caps.length != 1 ||
        caps.single != customFunctionCapability ||
        row['provenance'] != 'custom-community') {
      _invalid('unsupported format, capability or provenance');
    }
    final slots = _object(row['slots'], {
      for (final s in CustomFunctionSlot.values) s.name,
    }, 'slots');
    final parent = row['parentRevision'];
    final result = CustomFunctionRecipe._validated(
      id: _match(row['id'], _customId, 'custom identity'),
      parentRevision: parent == null ? null : _match(parent, _digest, 'parent'),
      title: _text(row['title'], 120, 'title'),
      description: _text(row['description'], 4000, 'description', empty: true),
      locale: _match(row['locale'], _locale, 'script locale'),
      template: CustomFunctionTemplateRef.fromJson(row['template']),
      slots: {
        for (final s in CustomFunctionSlot.values)
          s: CustomFunctionWording.fromJson(slots[s.name]),
      },
      cues: _array(
        row['cues'],
        customFunctionCueLimit,
        'cues',
      ).map(CustomFunctionCue.fromJson),
    );
    if (row['revision'] != result.revision ||
        result.parentRevision == result.revision) {
      _invalid('revision digest');
    }
    return result;
  }

  final String id, title, description, locale;
  final String? parentRevision;
  final CustomFunctionTemplateRef template;
  final Map<CustomFunctionSlot, CustomFunctionWording> slots;
  final List<CustomFunctionCue> cues;

  Map<String, Object?> _unsignedJson() => {
    'format': customFunctionFormat,
    'schemaVersion': 1,
    'requiredCapabilities': [customFunctionCapability],
    'id': id,
    'parentRevision': parentRevision,
    'title': title,
    'description': description,
    'locale': locale,
    'template': template.toJson(),
    'slots': {
      for (final s in CustomFunctionSlot.values) s.name: slots[s]!.toJson(),
    },
    'cues': cues.map((cue) => cue.toJson()).toList(),
    'provenance': 'custom-community',
  };

  String get revision =>
      customFunctionDigest(customFunctionCanonicalJson(_unsignedJson()));
  Map<String, Object?> toJson() => {..._unsignedJson(), 'revision': revision};
  String encode() => customFunctionCanonicalJson(toJson());

  /// No-op edits preserve the original revision; changed edits retain lineage.
  CustomFunctionRecipe revise({
    String? title,
    String? description,
    Map<CustomFunctionSlot, CustomFunctionWording>? slots,
    Iterable<CustomFunctionCue>? cues,
  }) {
    final updated = CustomFunctionRecipe._validated(
      id: id,
      parentRevision: parentRevision,
      title: title ?? this.title,
      description: description ?? this.description,
      locale: locale,
      template: template,
      slots: slots ?? this.slots,
      cues: cues ?? this.cues,
    );
    if (updated.revision == revision) return this;
    return CustomFunctionRecipe._validated(
      id: id,
      parentRevision: revision,
      title: updated.title,
      description: updated.description,
      locale: locale,
      template: template,
      slots: updated.slots,
      cues: updated.cues,
    );
  }

  CustomFunctionRecipe clone() => CustomFunctionRecipe._validated(
    id: newId(),
    parentRevision: revision,
    title: title,
    description: description,
    locale: locale,
    template: template,
    slots: slots,
    cues: cues,
  );
}
