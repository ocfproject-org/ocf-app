// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_swap_journal.dart';

void main() {
  late Directory root;
  late Directory scratch;
  final before = Uint8List.fromList(utf8.encode('{"fixture":"before"}'));
  final after = Uint8List.fromList(utf8.encode('{"fixture":"after"}'));

  String hash(Uint8List bytes) => AudioSwapJournal.digest({'': bytes})!;
  File live(String name) => File('${root.path}/$name');
  File stage(String name) => File('${scratch.path}/$name');
  Map<String, Object?> row(String path) => {
    'path': path,
    'before': hash(before),
    'after': hash(after),
  };

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-journal-cleanup-');
    addTearDown(() => root.delete(recursive: true));
    scratch = await Directory('${root.path}/.audio-swap-v1').create();
  });

  for (final settled in ['prepared', 'committed']) {
    test(
      '$settled cleanup tolerates a missing staged image when settled',
      () async {
        final desired = settled == 'committed' ? after : before;
        await live('saved-mix.json').writeAsBytes(desired);
        await stage('0-after').writeAsBytes(after);
        await stage('$settled.json')
            .writeAsString(jsonEncode([row('saved-mix.json')]));
        await AudioSwapJournal.recoverStartup(root);
        expect(await live('saved-mix.json').readAsBytes(), desired);
        expect(await scratch.exists(), isFalse);
      },
    );
  }

  for (final phase in ['prepared', 'committed']) {
    test('$phase missing required image refuses all live writes', () async {
      final rollingForward = phase == 'committed';
      final initial = rollingForward ? before : after;
      final desired = rollingForward ? after : before;
      await live('saved-mix.json').writeAsBytes(initial);
      await live('session-timeline.json').writeAsBytes(initial);
      await stage('1-${rollingForward ? 'after' : 'before'}')
          .writeAsBytes(desired);
      final receipt = stage('$phase.json');
      await receipt.writeAsString(
        jsonEncode([row('saved-mix.json'), row('session-timeline.json')]),
      );
      await expectLater(
        AudioSwapJournal.recoverStartup(root),
        throwsFormatException,
      );
      expect(await live('saved-mix.json').readAsBytes(), initial);
      expect(await live('session-timeline.json').readAsBytes(), initial);
      expect(await receipt.exists(), isTrue);
    });
  }

  test(
    'malformed digest or external target change is never discarded',
    () async {
      await live('saved-mix.json').writeAsBytes(after);
      final receipt = stage('committed.json');
      await receipt.writeAsString(
        jsonEncode([
          {...row('saved-mix.json'), 'before': 'not-a-sha256'},
        ]),
      );
      await expectLater(
        AudioSwapJournal.recoverStartup(root),
        throwsFormatException,
      );
      await receipt.writeAsString(jsonEncode([row('saved-mix.json')]));
      await live('saved-mix.json').writeAsString('external edit');
      await expectLater(
        AudioSwapJournal.recoverStartup(root),
        throwsFormatException,
      );
      expect(await live('saved-mix.json').readAsString(), 'external edit');
      expect(await receipt.exists(), isTrue);
    },
  );

  test('cleanup without a receipt never modifies live files', () async {
    await live('saved-mix.json').writeAsBytes(after);
    await stage('0-before').writeAsBytes(before);
    await stage('receipt.tmp')
        .writeAsString(jsonEncode([row('saved-mix.json')]));
    await AudioSwapJournal.recoverStartup(root);
    expect(await live('saved-mix.json').readAsBytes(), after);
    expect(await scratch.exists(), isFalse);
  });
}
