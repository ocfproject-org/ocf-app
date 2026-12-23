// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official_locale_pack.dart';

final _core = '1' * 40;
final _audio = '2' * 40;

Map<String, Object?> _row(
  String id,
  String command, {
  List<Object?> audio = const [],
}) => {
  'id': id,
  'title': 'Título — $id',
  'commands': [
    {'id': command, 'cue': 'ACTIVA', 'spokenCue': 'Activa'},
  ],
  'transcript': [
    {'ordinal': 0, 'text': null, 'commandId': null, 'sharedBlock': 'prepare'},
    {
      'ordinal': 1,
      'text': 'Lee el guion.',
      'commandId': command,
      'sharedBlock': null,
    },
  ],
  'audio': audio,
};

Map<String, Object?> packet({
  int sequence = 2,
  int reader = 1,
  String locale = 'es',
  List<Object?>? rows,
}) => {
  'schema': 1,
  'minReader': reader,
  'sequence': sequence,
  'locale': locale,
  'coreRevision': _core,
  'audioRevision': _audio,
  'sharedBlocks': [
    {'id': 'prepare', 'text': 'Preparación compartida.'},
  ],
  'functions': rows ?? [_row('OCF-FND-001', 'OCF-CMD-FND-001-PRIMARY')],
};

OfficialLocalePack admit(
  Map<String, Object?> input, {
  OfficialLocalePack? previous,
  String locale = 'es',
  String? digest,
  String? audioRevision,
  int? sequence,
  bool Function(String, LocalePackAudio)? audio,
}) {
  final raw = Uint8List.fromList(utf8.encode(jsonEncode(input)));
  return OfficialLocalePack.read(
    raw,
    expectedLocale: locale,
    expectedSequence: sequence ?? input['sequence']! as int,
    expectedSha256: digest ?? sha256.convert(raw).toString(),
    expectedCoreRevision: _core,
    expectedAudioRevision: audioRevision ?? _audio,
    supportedReader: 1,
    resolveOfficialAudio: audio ?? (_, _) => false,
    previous: previous,
  );
}

void main() {
  test('adds a new canonical function without changing app schema or old identities', () {
    final rows = [
      for (var index = 1; index <= 59; index++)
        _row(
          'OCF-EXP-${index.toString().padLeft(3, '0')}',
          'OCF-CMD-EXP-${index.toString().padLeft(3, '0')}-PRIMARY',
        ),
    ];
    final old = admit(packet(sequence: 1, rows: rows));
    final next = admit(
      packet(rows: [...rows, _row('OCF-EXP-999', 'OCF-CMD-EXP-999-PRIMARY')]),
      previous: old,
    );
    expect(next.functions, hasLength(60));
    expect(next.functions.keys.take(59), old.functions.keys);
    final added = next.functions['OCF-EXP-999']!;
    expect(added.audio, isEmpty);
    expect(added.commands.single.id, 'OCF-CMD-EXP-999-PRIMARY');
    expect(added.transcript.first.sharedBlock, 'prepare');
    expect(added.transcript.first.text, 'Preparación compartida.');
    expect(added.transcript.last.commandId, added.commands.single.id);
    expect(old.functions, hasLength(59));
  });

  test('rejects stale revisions, wrong readers and hashes, and leaves last good object unchanged', () {
    final old = admit(packet());
    for (final bad in [
      () => admit(packet(sequence: 1), previous: old),
      () => admit({...packet(sequence: 3), 'schema': 2}, previous: old),
      () => admit({
        ...packet(sequence: 3),
        'coreRevision': 'f' * 40,
      }, previous: old),
      () => admit({...packet(sequence: 3), 'sharedBlocks': []}, previous: old),
      () => admit(packet(), previous: old),
      () => admit(packet(sequence: 3, reader: 2), previous: old),
      () => admit(packet(sequence: 3), previous: old, digest: 'b' * 64),
      () => admit(packet(sequence: 3), previous: old, audioRevision: 'f' * 40),
      () => admit(packet(sequence: 3), previous: old, sequence: 4),
      () => admit(packet(sequence: 3, locale: 'pt-PT'), locale: 'pt-PT'),
    ]) {
      expect(bad, throwsFormatException);
    }
    expect(old.sequence, 2);
    expect(old.functions.keys, ['OCF-FND-001']);
  });

  test('rejects stolen and removed command identities and mismatched transcript reference', () {
    final old = admit(packet(sequence: 1));
    final stolen = _row('OCF-EXP-999', 'OCF-CMD-FND-001-PRIMARY');
    final broken = _row('OCF-FND-001', 'OCF-CMD-FND-001-PRIMARY')
      ..['transcript'] = [
        {
          'ordinal': 0,
          'text': 'Test.',
          'commandId': 'OCF-CMD-FND-002-PRIMARY',
          'sharedBlock': null,
        },
      ];
    for (final rows in [
      [stolen],
      [_row('OCF-FND-001', 'OCF-CMD-FND-002-PRIMARY')],
      [_row('OCF-FND-001', 'OCF-CMD-FND-001-PRIMARY'), stolen],
      [broken],
    ]) {
      expect(
        () => admit(packet(rows: rows), previous: old),
        throwsFormatException,
      );
    }
  });

  test('rejects reordered transcript rows or commands without mutating current pack', () {
    final row = _row('OCF-FND-001', 'OCF-CMD-FND-001-PRIMARY');
    final commands = [
      ...(row['commands'] as List<Object?>),
      {
        'id': 'OCF-CMD-FND-001-SECONDARY',
        'cue': 'SEGUNDO',
        'spokenCue': 'Segundo',
      },
    ];
    final old = admit(
      packet(
        sequence: 1,
        rows: [
          {...row, 'commands': commands},
        ],
      ),
    );
    final reordered = {...row, 'commands': commands.reversed.toList()};
    expect(
      () => admit(packet(rows: [reordered]), previous: old),
      throwsFormatException,
    );
    final badTranscript = {
      ...row,
      'commands': commands,
      'transcript': (row['transcript'] as List<Object?>).reversed.toList(),
    };
    expect(
      () => admit(packet(rows: [badTranscript]), previous: old),
      throwsFormatException,
    );
    expect(
      old.functions.values.single.commands.first.id,
      'OCF-CMD-FND-001-PRIMARY',
    );
  });

  test('English recording is identified separately from translated content and independently verified', () {
    final english = {
      'assetId': 'audio-123',
      'edition': '0.3.0',
      'locale': 'en-US',
    };
    final input = packet(
      rows: [
        _row('OCF-FND-001', 'OCF-CMD-FND-001-PRIMARY', audio: [english]),
      ],
    );
    final verified = admit(
      input,
      audio: (id, ref) =>
          id == 'OCF-FND-001' &&
          ref.assetId == 'audio-123' &&
          ref.edition == '0.3.0' &&
          ref.locale == 'en-US',
    );
    expect(verified.functions.values.single.audio.single.locale, 'en-US');
    expect(() => admit(input), throwsFormatException);
    final falseTranslation = {...english, 'locale': 'es'};
    final withUrl = {...english, 'url': 'https://elsewhere.invalid/recording'};
    for (final ref in [falseTranslation, withUrl]) {
      final packetWithAudio = packet(
        rows: [
          _row('OCF-FND-001', 'OCF-CMD-FND-001-PRIMARY', audio: [ref]),
        ],
      );
      expect(
        () => admit(packetWithAudio, audio: (_, a) => a.locale == 'en-US'),
        throwsFormatException,
      );
    }
  });
}
