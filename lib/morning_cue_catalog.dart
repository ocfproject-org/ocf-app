// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';

import 'web_backup.dart';
import 'web_backup_store.dart';

typedef MorningCueChoice = ({
  String title,
  String text,
  String group,
  JsonObject row,
});
typedef LoadMorningCues = Future<List<MorningCueChoice>> Function(JsonObject);

typedef MorningCuePresentation = ({String text, String label});
typedef LoadMorningCuePresentation =
    Future<MorningCuePresentation? Function(JsonObject)> Function();

/// Present the same known official command in the selected locale. Guide
/// revisions often change descriptions or other instructions without changing
/// a cue. Match the command's original locale, role and spoken words instead
/// of requiring the entire saved guide to match the current revision.
MorningCuePresentation? Function(JsonObject) morningCuePresentation(
  Iterable<MorningCueChoice> sources,
  Iterable<MorningCueChoice> localized,
) {
  final verified = {
    for (final choice in sources)
      if (_knownCue(choice.row) case final cue?) cue,
  };
  final translations = {
    for (final choice in localized)
      if (choice.row['kind'] == 'function')
        (choice.row['subject'], choice.row['command']): choice,
  };
  return (row) {
    final key = _knownCue(row);
    if (key == null || !verified.contains(key)) return null;
    final choice = translations[(row['subject'], row['command'])];
    return choice == null ? null : (text: choice.text, label: choice.title);
  };
}

final _guideRevision = RegExp(r'^[a-f0-9]{40}$');

(String, String, String, String, String)? _knownCue(JsonObject row) {
  final subject = row['subject'];
  final command = row['command'];
  final guide = row['guide'];
  if (row['kind'] != 'function' ||
      subject is! String ||
      command is! String ||
      guide is! JsonObject) {
    return null;
  }
  final locale = switch (guide['locale']) {
    'en' || 'en-US' || 'en_US' => 'en-US',
    'es' => 'es',
    'pt-BR' || 'pt_BR' => 'pt-BR',
    'fr' => 'fr',
    'zh-Hans' || 'zh_Hans' => 'zh-Hans',
    _ => null,
  };
  final commit = guide['commit'];
  final fingerprint = guide['fingerprint'];
  final snapshot = guide['snapshot'];
  if (locale == null ||
      commit is! String ||
      !_guideRevision.hasMatch(commit) ||
      fingerprint is! String ||
      snapshot is! JsonObject ||
      snapshot['schema'] != 1 ||
      backupDigest(snapshot) != fingerprint) {
    return null;
  }
  final fields = snapshot['fields'];
  if (fields is! JsonObject) return null;
  final role = fields['command.$command.role'];
  final spoken = fields['command.$command.spoken_cue'];
  if ((role != 'activation' && role != 'mode') || spoken is! String) {
    return null;
  }
  final words = spoken.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  if (words.isEmpty) return null;
  return (subject, command, locale, role as String, words);
}

String? morningChoiceKey(JsonObject row) {
  final kind = row['kind'];
  final command = row['command'];
  if (kind == 'hplus' && command == 'hplus-attention-booklet') {
    return 'shared:plus-focus';
  }
  if (kind == 'hplus') return canonical([kind, command, row['text']]);
  if (kind != 'function') return null;
  final guide = row['guide'] as JsonObject;
  final fields = (guide['snapshot'] as JsonObject)['fields'] as JsonObject;
  final value = fields['command.$command.spoken_cue'] as String;
  final words = value.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  if (command == 'OCF-CMD-FND-002-PRIMARY' &&
      guide['locale'] == 'en-US' &&
      words == 'plus focus') {
    return 'shared:plus-focus';
  }
  return canonical([kind, row['subject'], command, guide['locale'], words]);
}

Iterable<({String command, String text, String role})> _commands(
  JsonObject guide,
) sync* {
  final snapshot = guide['snapshot'] as JsonObject;
  final fields = snapshot['fields'] as JsonObject;
  for (final entry in fields.entries) {
    final match = RegExp(r'^command\.(OCF-CMD-[A-Z0-9-]+)\.spoken_cue$')
        .firstMatch(entry.key);
    final cue = entry.value;
    if (match == null || cue is! String || cue.trim().isEmpty) continue;
    final command = match[1]!;
    final role = fields['command.$command.role'];
    if (role == 'activation' || role == 'mode') {
      yield (command: command, text: cue, role: role as String);
    }
  }
}

Future<List<MorningCueChoice>> loadMorningCues(JsonObject saved) async =>
    parseMorningCues(
      await rootBundle.loadString('assets/practice/morning-cues.json'),
      saved,
    );

List<MorningCueChoice> parseMorningCues(String raw, JsonObject saved) {
  final catalog = jsonDecode(raw) as JsonObject;
  if (catalog['schema'] != 1)
    throw const FormatException('Unexpected cue catalog');
  final subjects = (catalog['subjects'] as JsonObject)
      .cast<String, JsonObject>();
  final choices = <MorningCueChoice>[];
  final ocfKeys = <String>{};
  void add(String subject, JsonObject guide, String origin, String group) {
    final current = subjects[subject];
    if (current == null) return;
    final eligible = _commands(current['guide'] as JsonObject)
        .map((x) => (x.command, x.role))
        .toSet();
    for (final choice in _commands(guide)) {
      if (!eligible.contains((choice.command, choice.role))) continue;
      final row = <String, Object?>{
        'kind': 'function',
        'subject': subject,
        'guide': guide,
        'command': choice.command,
        'origin': origin,
      };
      if (!ocfKeys.add(morningChoiceKey(row)!)) continue;
      choices.add((
        title: current['title'] as String,
        text: choice.text,
        group: group,
        row: row,
      ));
    }
  }

  for (final raw in (saved['records'] as List? ?? []).whereType<JsonObject>()) {
    final subject = raw['subject'];
    final guide = raw['guide'];
    if (subject is String && guide is JsonObject) {
      add(subject, guide, 'learned', 'OCF · learned guide');
    }
  }
  for (final row in (saved['flags'] as List? ?? []).whereType<JsonObject>()) {
    final subject = row['subject'] as String?;
    final current = subjects[subject];
    if (row['kind'] == 'favorite' && subject != null && current != null) {
      add(
        subject,
        current['guide'] as JsonObject,
        'current',
        'OCF · favorite function',
      );
    }
  }
  for (final entry in subjects.entries) {
    add(
      entry.key,
      entry.value['guide'] as JsonObject,
      'current',
      'OCF · current guide',
    );
  }
  for (final row in (catalog['originals'] as List).cast<JsonObject>()) {
    choices.add((
      title: row['title'] as String,
      text: row['text'] as String,
      group: 'Original Human Plus · ${row['evidence']}',
      row: {'kind': 'hplus', 'command': row['command'], 'text': row['text']},
    ));
  }
  // Reuse the portable format's ID, role, text and guide fingerprint checks.
  // Use one legal-size slice at a time; no catalog data is written to user storage.
  for (var at = 0; at < choices.length; at += 50) {
    WebBackup.parse(
      jsonEncode({
        'schema': 5,
        'records': <Object?>[],
        'flags': <Object?>[],
        'affirmations': {'custom': <Object?>[], 'favorites': <Object?>[]},
        'routine': [
          for (final entry in choices.skip(at).take(50).indexed)
            {
              ...entry.$2.row,
              'id':
                  '00000000-0000-4000-8000-${(at + entry.$1).toString().padLeft(12, '0')}',
            },
        ],
      }),
    );
  }
  return choices;
}

JsonObject newMorningCue(MorningCueChoice choice) => {
  ...choice.row,
  'id': newPracticeUuid(),
};
