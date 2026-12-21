// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/web_backup.dart';

const _oldCommit = '98d675d701b905ae73816c2ede24c4566569fea6';
String _uuid(int i) =>
    '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}';

JsonObject _older(
  MorningCueChoice choice,
  int index, {
  String? text,
  String? role,
  String locale = 'en-US',
}) {
  final guide = choice.row['guide'] as JsonObject;
  final source = guide['snapshot'] as JsonObject;
  final command = choice.row['command'];
  final fields = source['fields'] as JsonObject;
  final snapshot = {
    ...source,
    'fields': {
      ...fields,
      'description': 'Older snapshot fixture context; same cue.',
      if (text != null) 'command.$command.spoken_cue': text,
      if (role != null) 'command.$command.role': role,
    },
  };
  return {
    ...choice.row,
    'id': _uuid(index),
    'origin': index.isEven ? 'learned' : 'current',
    'guide': {
      'commit': _oldCommit,
      'locale': locale,
      'snapshot': snapshot,
      'fingerprint': backupDigest(snapshot),
    },
  };
}

JsonObject _parseRoutine(List<JsonObject> rows, {int schema = 4}) =>
    WebBackup.parse(
      jsonEncode({
        'schema': schema,
        'records': <Object?>[],
        'flags': <Object?>[],
        'affirmations': {'custom': <Object?>[], 'favorites': <Object?>[]},
        'routine': rows,
      }),
    ).payload;

void main() {
  final canonical = parseMorningCues(
    File('assets/practice/morning-cues.json').readAsStringSync(),
    const {},
  );
  final functions = canonical
      .where((item) => item.row['kind'] == 'function')
      .toList();
  final historic = canonical.firstWhere((item) => item.row['kind'] == 'hplus');
  final custom = {'kind': 'custom', 'id': _uuid(100), 'text': '¡My cue! 茶'};

  List<MorningCueChoice> mockLocalized(String tag) => [
    for (final choice in functions)
      (
        title: '$tag title ${choice.row['subject']}',
        text: '$tag stable ${choice.row['command']}',
        group: choice.group,
        row: choice.row,
      ),
  ];

  test('all eligible commands from old valid schema-4/5 snapshots localize by command', () {
    expect(functions, hasLength(62));
    final routine = [
      for (final (i, choice) in functions.indexed) _older(choice, i + 1),
    ];
    final batches = [
      _parseRoutine(routine.take(45).toList()),
      _parseRoutine([
        ...routine.skip(45),
        {...historic.row, 'id': _uuid(99)},
        custom,
      ], schema: 5),
    ];
    for (final tag in ['es', 'pt-BR']) {
      final localized = mockLocalized(tag);
      final apply = morningCuePresentation(canonical, localized);
      for (final batch in batches) {
        final unchanged = canonicalJson(batch);
        for (final row in (batch['routine'] as List).cast<JsonObject>()) {
          if (row['kind'] != 'function') {
            expect(apply(row), isNull);
            continue;
          }
          final target = localized.singleWhere(
            (x) => x.row['command'] == row['command'],
          );
          expect(apply(row), (text: target.text, label: target.title));
        }
        expect(canonicalJson(batch), unchanged);
      }
    }
  });

  test(
    'do not guess missing/retired IDs or alter different known commands',
    () {
      final targets = mockLocalized('es');
      final apply = morningCuePresentation(canonical, targets);
      final primary = functions.singleWhere(
        (x) => x.row['command'] == 'OCF-CMD-EXP-005-PRIMARY',
      );
      final observe = functions.singleWhere(
        (x) => x.row['command'] == 'OCF-CMD-EXP-005-OBSERVE',
      );
      final suspend = functions.singleWhere(
        (x) => x.row['command'] == 'OCF-CMD-EXP-005-SUSPEND',
      );
      for (final choice in [primary, observe, suspend]) {
        final old = _older(choice, 1);
        expect(apply(old)?.text, 'es stable ${choice.row['command']}');
      }
      final missing = _older(primary, 1)..remove('command');
      expect(apply(missing), isNull);
      expect(() => _parseRoutine([missing]), throwsFormatException);
      expect(
        apply({..._older(primary, 2), 'command': 'OCF-CMD-EXP-005-RETIRED'}),
        isNull,
      );
      expect(apply(_older(observe, 3, text: primary.text)), isNull);
      expect(apply(_older(primary, 4, role: 'mode')), isNull);
      expect(
        apply(_older(primary, 5, locale: 'en_US'))?.text,
        'es stable OCF-CMD-EXP-005-PRIMARY',
      );
      expect(apply(_older(primary, 6, locale: 'pt-PT')), isNull);
      expect(
        apply(_older(primary, 7, text: 'Historically different wording')),
        isNull,
      );
    },
  );
}

String canonicalJson(JsonObject row) => canonical(row);
