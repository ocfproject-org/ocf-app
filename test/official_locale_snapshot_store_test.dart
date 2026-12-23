// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official_locale_snapshot_store.dart';
import 'package:ocf_preview/portable_store_access.dart';

final _core = 'a' * 40;
final _audio = 'b' * 40;
const _tags = ['en-US', 'es', 'pt-BR'];
const _cue = 'OCF-CMD-EXP-999-PRIMARY';
const _newId = 'OCF-EXP-999';

LocaleSnapshotInput generation(
  int sequence, {
  bool add = false,
  String? wrongGeneration,
  String? tooNew,
  String? omitAddition,
  String? corrupt,
  bool rewriteEnglish = false,
}) {
  final input = <String, ({String sha256, Uint8List bytes})>{};
  for (final tag in _tags) {
    final raw = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'schema': 1,
          'minReader': tag == tooNew ? 2 : 1,
          'sequence': tag == wrongGeneration ? sequence - 1 : sequence,
          'locale': tag,
          'coreRevision': _core,
          'audioRevision': _audio,
          'sharedBlocks': [
            {'id': 'prepare', 'text': '$tag shared preparation'},
          ],
          'functions': [
            for (final index in [
              ...List<int>.generate(59, (i) => i + 1),
              if (add && tag != omitAddition) 999,
            ])
              _entry(index.toString().padLeft(3, '0'), tag)..addAll({
                if (rewriteEnglish && tag == 'en-US' && index == 1)
                  'title': 'Silently rewritten English',
              }),
          ],
        }),
      ),
    );
    input[tag] = (
      sha256: sha256.convert(raw).toString(),
      bytes: tag == corrupt
          ? Uint8List.sublistView(raw, 0, raw.length - 1)
          : raw,
    );
  }
  return LocaleSnapshotInput(
    sequence: sequence,
    coreRevision: _core,
    audioRevision: _audio,
    packs: input,
  );
}

Map<String, Object?> _entry(String number, String tag) {
  final command = 'OCF-CMD-EXP-$number-PRIMARY';
  return {
    'id': 'OCF-EXP-$number',
    'title': '$tag function $number',
    'commands': [
      {
        'id': command,
        'cue': '$tag cue $number',
        'spokenCue': '$tag cue $number',
      },
    ],
    'transcript': [
      {'ordinal': 0, 'text': null, 'commandId': null, 'sharedBlock': 'prepare'},
      {
        'ordinal': 1,
        'text': '$tag ordered transcript $number',
        'commandId': command,
        'sharedBlock': null,
      },
    ],
    'audio': <Object?>[],
  };
}

void main() {
  late Directory root;
  late LocaleSnapshotInput bundled;
  OfficialLocaleSnapshotStore open() => OfficialLocaleSnapshotStore(
    root: root,
    bundled: bundled,
    supportedReader: 1,
    verifiedAudio: (_, _, _) => false,
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp(
      'ocf-official-locale-store-test.',
    );
    bundled = generation(1);
  });
  tearDown(() => root.delete(recursive: true));

  test('same frozen generation backs search, detail, saved cue and reader after cold start', () async {
    final store = open();
    final old = await store.read();
    expect(old.sequence, 1);
    expect(old.forLocale('es').functions, hasLength(59));
    final b = await store.admit(generation(2, add: true));
    expect(b.sequence, 2);
    final cold = await open().read();
    expect(cold.sequence, 2);
    expect(old.cue('es', _newId, _cue), isNull);
    const saved = {'function': _newId, 'command': _cue};
    final wire = jsonEncode(saved);
    for (final tag in _tags) {
      final result = cold.search(tag, '$tag cue 999').single;
      final details = cold.forLocale(tag).functions[_newId]!;
      final cue = cold.cue(tag, saved['function']!, saved['command']!)!;
      expect(identical(result, details), isTrue);
      expect(details.title, cue.title);
      expect(details.commands.single, cue.command);
      expect(cue.command.id, _cue);
      expect(cue.command.spokenCue, '$tag cue 999');
      expect(details.transcript.map((row) => row.text), [
        '$tag shared preparation',
        '$tag ordered transcript 999',
      ]);
      expect(details.transcript.last.commandId, _cue);
      expect(details.audio, isEmpty);
      expect(
        cold.forLocale(tag).functions.keys.take(59),
        old.forLocale(tag).functions.keys,
      );
    }
    expect(jsonEncode(saved), wire);
    expect(() => cold.forLocale('pt-PT'), throwsArgumentError);
  });

  test(
    'stale, mixed, incompatible, missing or corrupt C keep cold B exact',
    () async {
      final store = open();
      await store.admit(generation(2, add: true));
      for (final bad in [
        generation(1, add: true),
        generation(2, add: true),
        generation(3, add: true, wrongGeneration: 'es'),
        generation(3, add: true, tooNew: 'pt-BR'),
        generation(3, add: true, omitAddition: 'es'),
        generation(3, add: true, corrupt: 'pt-BR'),
        generation(3, add: true, rewriteEnglish: true),
      ]) {
        await expectLater(store.admit(bad), throwsFormatException);
        final cold = await open().read();
        expect(cold.sequence, 2);
        expect(cold.cue('es', _newId, _cue)!.command.spokenCue, 'es cue 999');
      }
    },
  );

  test('an abandoned staging file and damaged latest generation are never selected', () async {
    final store = open();
    await store.admit(generation(2, add: true));
    await store.admit(generation(3, add: true));
    final dir = Directory('${root.path}/official-locale-snapshots-v1');
    final abandoned = await dir.createTemp('.incoming-');
    await File('${abandoned.path}/snapshot')
        .writeAsString('side-effect before rename');
    expect((await open().read()).sequence, 3);
    await File('${dir.path}/generation-0000000003.json')
        .writeAsString('truncated in cold cache');
    expect((await open().read()).sequence, 2);
    await File('${dir.path}/generation-0000000002.json')
        .writeAsString('truncated too');
    expect((await open().read()).sequence, 1);
  });

  test(
    'refresh and an exclusive backup cannot overlap in the managed root',
    () async {
      final store = open();
      await PortableStoreAccess.exclusive(root, () async {
        await expectLater(
          store.admit(generation(2, add: true)),
          throwsA(isA<PortableStoreBusy>()),
        );
        expect((await store.read()).sequence, 1);
      });
      expect((await store.admit(generation(2, add: true))).sequence, 2);
    },
  );
}
