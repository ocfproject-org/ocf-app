// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'quick_play_favorites.dart';

typedef JsonObject = Map<String, Object?>;

enum WebBackupScope { siteSettings, smartPlay, privateLibrary, unified }

class WebBackup {
  const WebBackup(this.scope, this.payload, [this._sections = const []]);

  final WebBackupScope scope;
  final JsonObject payload;
  final List<WebBackup> _sections;

  Iterable<WebBackup> get sections =>
      scope == WebBackupScope.unified ? _sections : [this];

  static const _libraryMaxBytes = 2 * 1024 * 1024;
  static const _settingsMaxBytes = 16 * 1024;
  static const _smartMaxBytes = 128 * 1024;
  // Keep the document picker and the website exporter aligned.
  static const maxBytes = _libraryMaxBytes + _settingsMaxBytes + _smartMaxBytes;

  static const _unifiedSections = {
    'settings': (WebBackupScope.siteSettings, _settingsMaxBytes),
    'smartPlay': (WebBackupScope.smartPlay, _smartMaxBytes),
    'library': (WebBackupScope.privateLibrary, _libraryMaxBytes),
  };

  static Future<WebBackup> read(File file) async {
    if (await file.length() > maxBytes) _invalid();
    final bytes = <int>[];
    await for (final chunk in file.openRead()) {
      if (bytes.length + chunk.length > maxBytes) _invalid();
      bytes.addAll(chunk);
    }
    return parse(utf8.decode(bytes));
  }

  static WebBackup parse(String text) =>
      _parse(text, _libraryMaxBytes, allowUnified: true);

  /// A native library may aggregate several imports within the app's existing
  /// four MiB store cap. That is not a website file import limit.
  static List<WebBackup> fromNativeLibrary(JsonObject state) {
    final root = _obj(state);
    final withoutNative = <String, Object?>{...root}
      ..remove('nativeLearned')
      ..remove('nativePersonalLearned')
      ..remove('nativePracticeConsent')
      ..remove('nativePracticeEvents')
      ..remove('nativeMorningPins')
      ..remove('nativeTimelineFavorites')
      ..remove('nativeQuickPlayFavorites')
      ..remove('nativeMorningAffirmations');
    _obj(
      withoutNative,
      'schema records flags custom favorites routine site smart',
    );
    nativeLearnedRows(root);
    nativePersonalLearnedIds(root);
    nativePracticeConsent(root);
    nativePracticeEvents(root);
    nativeMorningPins(root);
    nativeTimelineFavorites(root);
    nativeQuickPlayFavorites(root);
    nativeMorningAffirmations(root);
    if (root['schema'] != 1) _invalid();
    const nativeLimit = 4 * 1024 * 1024;
    if (utf8.encode(jsonEncode(root)).length > nativeLimit) _invalid();
    final private = _parse(
      jsonEncode({
        'schema': 5,
        'records': root['records'],
        'flags': root['flags'],
        'affirmations': {
          'custom': root['custom'],
          'favorites': root['favorites'],
        },
        'routine': root['routine'],
      }),
      nativeLimit,
    );
    WebBackup scope(Object? raw, WebBackupScope expected) {
      final decoded = _parse(jsonEncode(raw), nativeLimit);
      if (decoded.scope != expected) _invalid();
      return decoded;
    }

    return [
      private,
      if (root['site'] != null)
        scope(root['site'], WebBackupScope.siteSettings),
      if (root['smart'] != null) scope(root['smart'], WebBackupScope.smartPlay),
    ];
  }

  static WebBackup _parse(
    String text,
    int byteLimit, {
    bool allowUnified = false,
  }) {
    final byteLength = utf8.encode(text).length;
    if (byteLength > (allowUnified ? maxBytes : byteLimit)) _invalid();
    final root = _obj(
      jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text),
    );
    if (allowUnified && root['kind'] == 'ocf-site-backup') {
      _obj(root, 'kind schema sections');
      if (root['schema'] != 1) _invalid();
      final sections = _obj(root['sections']);
      if (sections.isEmpty ||
          !sections.keys.every(_unifiedSections.containsKey)) {
        _invalid();
      }
      final parsed = <WebBackup>[];
      for (final entry in _unifiedSections.entries) {
        if (!sections.containsKey(entry.key)) continue;
        final (scope, limit) = entry.value;
        final part = _obj(sections[entry.key]);
        final partBytes = utf8.encode(jsonEncode(part)).length;
        if (partBytes > limit) _invalid();
        final backup = _parseLegacy(part, partBytes);
        if (backup.scope != scope) _invalid();
        parsed.add(backup);
      }
      return WebBackup(
        WebBackupScope.unified,
        root,
        List<WebBackup>.unmodifiable(parsed),
      );
    }
    if (byteLength > byteLimit) _invalid();
    return _parseLegacy(root, byteLength);
  }

  static WebBackup _parseLegacy(JsonObject root, int byteLength) {
    final schema = root['schema'];
    if (root['kind'] == 'ocf-site-preferences') {
      _obj(root, 'schema kind theme edition format');
      if (schema != 1 ||
          byteLength > _settingsMaxBytes ||
          !{'system', 'light', 'dark', 'black'}.contains(root['theme']) ||
          !{'mp3', 'flac'}.contains(root['format']) ||
          (root['edition'] != 'latest' &&
              !_matches(root['edition'], _edition))) {
        _invalid();
      }
      return WebBackup(WebBackupScope.siteSettings, root);
    }
    if (root['kind'] == 'ocf-smart-play-preferences') {
      _obj(root, 'schema kind default sessions');
      if (schema != 1) _invalid();
      if (root['default'] != null) _smart(root['default']);
      final sessions = _obj(root['sessions']);
      if (sessions.length > 2000) _invalid();
      for (final row in sessions.entries) {
        if (!_matches(row.key, _smartSession)) _invalid();
        _smart(row.value);
      }
      return WebBackup(WebBackupScope.smartPlay, root);
    }
    if (schema is! int || schema < 1 || schema > 5) _invalid();
    _obj(root, switch (schema) {
      1 => 'schema records',
      2 => 'schema records flags',
      3 => 'schema records flags affirmations',
      _ => 'schema records flags affirmations routine',
    });
    final identities = <String>{};
    final ids = <Object?>{};
    for (final raw in _arr(root['records'], 500)) {
      final row = _record(raw);
      if (!ids.add(row['id']) || !identities.add(recordIdentity(row)))
        _invalid();
    }
    if (schema >= 2) {
      final flags = <String>{};
      for (final raw in _arr(root['flags'], 120)) {
        final flag = _obj(raw, 'subject kind');
        final subject = flag['subject'];
        if (!(subject == 'preparation:ocf' || _matches(subject, _function)) ||
            !{'favorite', 'todo'}.contains(flag['kind']) ||
            !flags.add(canonical(flag)))
          _invalid();
      }
    }
    if (schema >= 3) _affirmations(root['affirmations']);
    if (schema >= 4) {
      final unique = <Object?>{};
      for (final row in _arr(root['routine'], 50)) {
        final item = _routine(row, schema);
        if (!unique.add(item['id'])) _invalid();
      }
    }
    return WebBackup(WebBackupScope.privateLibrary, root);
  }
}

/// Native-only exact recording marks. They do not masquerade as a browser
/// mark with a (potentially unavailable) authored guide snapshot.
const maxNativeMorningPins = 500;

// Null means the original, website-compatible favorites view; an empty
// explicit selection means the user deliberately cleared My Morning.
List<String>? nativeMorningAffirmations(JsonObject state) {
  if (!state.containsKey('nativeMorningAffirmations')) return null;
  final personal =
      (state['custom'] as List?)
          ?.whereType<JsonObject>()
          .map((row) => row['id'])
          .toSet() ??
      {};
  final ids = <String>{};
  for (final id in _arr(state['nativeMorningAffirmations'], 3500)) {
    if (id is! String ||
        !(_matches(id, _public) ||
            (_matches(id, _custom) && personal.contains(id))) ||
        !ids.add(id))
      _invalid();
  }
  return ids.toList(growable: false);
}

List<String> nativeMorningPins(JsonObject state) {
  if (!state.containsKey('nativeMorningPins')) return const [];
  final ids = <String>{};
  for (final id in _arr(state['nativeMorningPins'], maxNativeMorningPins)) {
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(id) ||
        !ids.add(id)) {
      _invalid();
    }
  }
  return ids.toList(growable: false);
}

/// Native-only references to saved timelines, independent of website flags,
/// affirmation favorites and My Morning. Missing references remain reviewable.
const maxNativeTimelineFavorites = 500;

List<String> nativeTimelineFavorites(JsonObject state) {
  if (!state.containsKey('nativeTimelineFavorites')) return const [];
  final ids = <String>{};
  for (final id in _arr(
    state['nativeTimelineFavorites'],
    maxNativeTimelineFavorites,
  )) {
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(id) ||
        !ids.add(id)) {
      _invalid();
    }
  }
  return ids.toList(growable: false);
}

/// Only canonical function IDs; never include the user's recording or title.
Set<String> nativePersonalLearnedIds(JsonObject state) {
  if (!state.containsKey('nativePersonalLearned')) return const {};
  final seen = <String>{};
  for (final value in _arr(state['nativePersonalLearned'], 500)) {
    if (value is! String || !_matches(value, _function) || !seen.add(value)) {
      _invalid();
    }
  }
  return seen;
}

List<JsonObject> nativeLearnedRows(JsonObject state) {
  if (!state.containsKey('nativeLearned')) return const [];
  final seen = <String>{};
  return [
    for (final value in _arr(state['nativeLearned'], 500))
      _nativeLearned(value, seen),
  ];
}

JsonObject _nativeLearned(Object? value, Set<String> seen) {
  final row = _obj(value, 'subject edition locale asset sha256');
  final subject = row['subject'];
  if (!(subject == 'preparation:ocf' || _matches(subject, _function)) ||
      !_matches(row['edition'], _edition) ||
      !_text(row['locale'], 32) ||
      !_matches(row['asset'], _asset) ||
      !_matches(row['sha256'], _sha256) ||
      !seen.add(canonical(row))) {
    _invalid();
  }
  return row;
}

final _practiceToken = RegExp(r'^[a-f0-9]{32}$');

/// Local consent belongs to this installation. Importing someone else's or
/// an earlier backup's practice events does not enable future logging.
String? nativePracticeConsent(JsonObject state) {
  if (!state.containsKey('nativePracticeConsent')) return null;
  final value = state['nativePracticeConsent'];
  if (!_matches(value, _practiceToken)) _invalid();
  return value as String;
}

/// Each natural completion has an independent ID, not a mutable aggregate.
/// Reviewed imports can therefore merge overlapping backups without
/// double-counting the same playback or discarding real repeats.
List<JsonObject> nativePracticeEvents(JsonObject state) {
  if (!state.containsKey('nativePracticeEvents')) return const [];
  final seen = <Object?>{};
  return [
    for (final value in _arr(state['nativePracticeEvents'], 8000))
      _nativePracticeEvent(value, seen),
  ];
}

JsonObject _nativePracticeEvent(Object? value, Set<Object?> seen) {
  final row = _obj(value, 'id recording');
  if (!_matches(row['id'], _practiceToken) || !seen.add(row['id'])) {
    _invalid();
  }
  _nativeLearned(row['recording'], {});
  return row;
}

Never _invalid() =>
    throw const FormatException('This is not a supported OCF website backup.');

JsonObject _obj(Object? value, [String keys = '']) {
  if (value is! JsonObject) _invalid();
  if (keys.isNotEmpty) {
    final fields = keys.split(' ');
    if (value.length != fields.length || !fields.every(value.containsKey))
      _invalid();
  }
  return value;
}

List<Object?> _arr(Object? value, int max) {
  if (value is! List<Object?> || value.length > max) _invalid();
  return value;
}

final _uuid = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
);
final _custom = RegExp(
  r'^custom:[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
);
final _public = RegExp(
  r'^(starter:[a-z-]+:[1-9][0-9]*|public:[a-z0-9][a-z0-9-]{0,79})$',
);
final _function = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
final _edition = RegExp(r'^\d+\.\d+\.\d+$');
final _asset = RegExp(r'^asset-[a-f0-9]{64}$');
final _sha1 = RegExp(r'^[a-f0-9]{40}$');
final _sha256 = RegExp(r'^[a-f0-9]{64}$');
final _tag = RegExp(r'^audio-\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?$');
final _date = RegExp(r'^\d{4}-\d\d-\d\d$');
final _marked = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$');
final _smartSession = RegExp(r'^[a-z0-9-]{1,120}$');
final _category = RegExp(r'^[a-z0-9][a-z0-9-]{0,79}$');
final _guideField = RegExp(
  r'^(description|command\.[A-Za-z0-9_.-]+|lifecycle\.(activation|persistence|release_command|trigger\.\d+|scope\.\d+\.(kind|activation|persistence|description))|safety\.\d+)$',
);

bool _matches(Object? v, RegExp pattern) {
  if (v is! String) return false;
  final match = pattern.firstMatch(v);
  return match != null && match.end == v.length;
}

bool _text(Object? value, int max, {bool multiline = true}) {
  if (value is! String || value.trim().isEmpty || value.length > max)
    return false;
  return !value.codeUnits.any(
    (c) => c == 127 || (c < 32 && !(multiline && [9, 10, 13].contains(c))),
  );
}

bool _actualDate(Object? value, {bool day = false}) {
  if (!_matches(value, day ? _date : _marked)) return false;
  final text = value as String;
  final time = DateTime.tryParse(day ? '${text}T00:00:00.000Z' : text);
  return time != null &&
      (day
              ? time.toIso8601String().substring(0, 10)
              : time.toIso8601String()) ==
          text;
}

String canonical(Object? value) => jsonEncode(_sorted(value));
Object? _sorted(Object? value) {
  if (value is List) return value.map(_sorted).toList();
  if (value is JsonObject) {
    final keys = value.keys.toList()..sort();
    return <String, Object?>{for (final key in keys) key: _sorted(value[key])};
  }
  return value;
}

String backupDigest(Object? value) =>
    sha256.convert(utf8.encode(canonical(value))).toString();
String recordIdentity(JsonObject row) => canonical({
  for (final key in ['subject', 'guide', 'recording', 'external'])
    key: row[key],
});

JsonObject _guide(Object? value) {
  final guide = _obj(value, 'commit locale fingerprint snapshot');
  final snapshot = _obj(guide['snapshot'], 'schema fields');
  final fields = _obj(snapshot['fields']);
  if (!_matches(guide['commit'], _sha1) ||
      !_matches(guide['fingerprint'], _sha256) ||
      !_text(guide['locale'], 32) ||
      snapshot['schema'] != 1 ||
      fields.length > 256 ||
      canonical(guide).length > 64000)
    _invalid();
  if (fields.entries.any(
        (e) => !_matches(e.key, _guideField) || !_text(e.value, 4096),
      ) ||
      backupDigest(snapshot) != guide['fingerprint'])
    _invalid();
  return fields;
}

JsonObject _record(Object? value) {
  final row = _obj(value, 'id subject markedAt guide recording external');
  final subject = row['subject'];
  if (!_matches(row['id'], _uuid) ||
      !_actualDate(row['markedAt']) ||
      canonical(row).length > 64000)
    _invalid();
  if (_matches(subject, _function)) {
    _guide(row['guide']);
  } else if (!{'preparation:ocf', 'preparation:human-plus'}.contains(subject) ||
      row['guide'] != null) {
    _invalid();
  }
  if (subject == 'preparation:human-plus') {
    if (row['recording'] != null) _invalid();
    final external = _obj(row['external'], 'edition date');
    if (external['edition'] != null && !_text(external['edition'], 120) ||
        external['date'] != null && !_actualDate(external['date'], day: true))
      _invalid();
  } else if (row['external'] != null) {
    _invalid();
  }
  if (row['recording'] case final Object raw) {
    final recording = _obj(
      raw,
      'tag edition locale voice source_commit master_sha256 render_source assets',
    );
    if (!_matches(recording['tag'], _tag) ||
        !_matches(recording['edition'], _edition) ||
        !_text(recording['locale'], 32) ||
        !_text(recording['voice'], 100) ||
        (recording['source_commit'] != null &&
            !_matches(recording['source_commit'], _sha1)) ||
        (recording['master_sha256'] != null &&
            !_matches(recording['master_sha256'], _sha256)))
      _invalid();
    if (recording['render_source'] case final Object rawSource) {
      final source = _obj(rawSource, 'base_commit state snapshot_sha256');
      if (!{
            'committed',
            'clean',
            'frozen-working-tree',
          }.contains(source['state']) ||
          (source['base_commit'] != null &&
              !_matches(source['base_commit'], _sha1)) ||
          (source['snapshot_sha256'] != null &&
              !_matches(source['snapshot_sha256'], _sha256)))
        _invalid();
    }
    final assets = _arr(recording['assets'], 8);
    if (assets.isEmpty) _invalid();
    for (final rawAsset in assets) {
      final asset = _obj(rawAsset, 'id format sha256');
      if (!_matches(asset['id'], _asset) ||
          !_matches(asset['sha256'], _sha256) ||
          !{'flac', 'mp3'}.contains(asset['format']))
        _invalid();
    }
  } else if (subject == 'preparation:ocf') {
    _invalid();
  }
  return row;
}

void _affirmations(Object? value) {
  final set = _obj(value, 'custom favorites');
  final ids = <Object?>{};
  for (final raw in _arr(set['custom'], 1500)) {
    final line = _obj(raw, 'id text category');
    if (!_matches(line['id'], _custom) ||
        !_matches(line['category'], _category) ||
        !_text(line['text'], 500) ||
        (line['text'] as String).contains('\t') ||
        !ids.add(line['id']))
      _invalid();
  }
  final favorites = <Object?>{};
  for (final id in _arr(set['favorites'], 3500)) {
    if (!(ids.contains(id) || _matches(id, _public)) || !favorites.add(id))
      _invalid();
  }
}

JsonObject _routine(Object? value, int schema) {
  final row = _obj(value);
  if (!_matches(row['id'], _uuid)) _invalid();
  switch (row['kind']) {
    case 'custom':
      _obj(row, 'id kind text');
      if (!_text(row['text'], 500, multiline: false)) _invalid();
    case 'hplus':
      _obj(row, 'id kind command text');
      if (schema < 5 ||
          !_matches(row['command'], _smartSession) ||
          !(row['command'] as String).startsWith('hplus-') ||
          !_text(row['text'], 500, multiline: false))
        _invalid();
    case 'function':
      _obj(row, 'id kind subject command guide origin');
      if (!_matches(row['subject'], _function) ||
          !{'current', 'learned'}.contains(row['origin']))
        _invalid();
      final fields = _guide(row['guide']);
      final command = row['command'];
      final subject = row['subject'] as String;
      if (command is! String ||
          !command.startsWith('OCF-CMD-${subject.substring(4)}-') ||
          !_text(
            fields['command.$command.spoken_cue'],
            500,
            multiline: false,
          ) ||
          !{'mode', 'activation'}.contains(fields['command.$command.role']))
        _invalid();
    default:
      _invalid();
  }
  return row;
}

void _smart(Object? value) {
  final s = _obj(value, 'mode choices');
  if (!{'standard', 'full', 'experienced', 'advanced'}.contains(s['mode']))
    _invalid();
  final choices = _obj(s['choices']);
  if (choices.entries.any(
    (e) =>
        !{
          'preparation',
          'relaxation',
          'resonant-tuning',
          'energy-ball',
          'affirmation',
          'return',
        }.contains(e.key) ||
        !{'off', 'reminder', 'short', 'full'}.contains(e.value),
  ))
    _invalid();
}
