// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/import_removal_journal.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/web_backup_store.dart';

const removedId =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const keepId =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

class InterruptedImportRemoval {
  InterruptedImportRemoval(this.root)
    : live = Directory('${root.path}/session-packs/$removedId'),
      work = Directory('${root.path}/session-packs/.import-removal-v1');
  final Directory root, live, work;
  final audio = [2, 7, 1, 8, 2, 8];
  Directory get staged => Directory('${work.path}/copy');
  WebBackupStore get settings => WebBackupStore(root);
  LocalAudio get clip => LocalAudio(
    sha256.convert(audio).toString(),
    'wav',
    'Recovered imported audio',
    MediaRole.narration,
    1,
  );

  Future<void> seed({
    required bool committed,
    bool stage = true,
    bool partial = false,
  }) async {
    await live.create(recursive: true);
    final recipe = PackRecipe(
      'Interrupted imported copy',
      MixDraft()..files[2] = clip.key,
      [clip],
      {clip.key},
      {},
    );
    final raw = utf8.encode(jsonEncode(recipe.encode()));
    await File('${live.path}/session.json').writeAsBytes(raw);
    final media = await Directory('${live.path}/media').create();
    await File('${media.path}/${clip.key}').writeAsBytes(audio);
    await File('${media.path}/${clip.key}.json')
        .writeAsString(jsonEncode(clip.toJson()));
    await settings.setMorningPin(removedId, true);
    await settings.setMorningPin(keepId, true);
    await work.create();
    await File('${work.path}/${committed ? 'committed' : 'prepared'}.json')
        .writeAsString(
          jsonEncode({
            'format': 'ocf-import-removal-v1',
            'id': removedId,
            'manifest': base64Encode(raw),
          }),
        );
    if (stage) await live.rename(staged.path);
    if (partial) {
      await File('${staged.path}/media/${clip.key}.json').delete();
      await File('${staged.path}/session.json').delete();
    }
  }
}

void main() {
  late Directory root;
  late InterruptedImportRemoval fixture;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-import-journal-test-');
    fixture = InterruptedImportRemoval(root);
  });
  tearDown(() => root.delete(recursive: true));

  for (final stage in [false, true]) {
    test(
      'prepared removal restores without changing pin order (stage: $stage)',
      () async {
        await fixture.seed(committed: false, stage: stage);
        final path = File(
          '${stage ? fixture.staged.path : fixture.live.path}/session.json',
        );
        final original = await path.readAsBytes();
        await ImportRemovalJournal.recoverAtStartup(root);
        await ImportRemovalJournal.recoverAtStartup(root);
        expect(await fixture.work.exists(), isFalse);
        expect(
          await File('${fixture.live.path}/session.json').readAsBytes(),
          original,
        );
        expect(await fixture.settings.morningPins(), [removedId, keepId]);
        expect(
          (await MorningSessionStore(ManagedLibrary(root)).load(removedId))
              .playable,
          isTrue,
        );
      },
    );
  }

  for (final pinRemoved in [false, true]) {
    test(
      'committed removal resumes after partial purge (pin removed: $pinRemoved)',
      () async {
        await fixture.seed(committed: true, partial: true);
        if (pinRemoved) await fixture.settings.setMorningPin(removedId, false);
        final sound = File('${fixture.staged.path}/media/${fixture.clip.key}');
        expect(await sound.exists(), isTrue);
        await ImportRemovalJournal.recoverAtStartup(root);
        await ImportRemovalJournal.recoverAtStartup(root);
        expect(await fixture.work.exists(), isFalse);
        expect(await fixture.live.exists(), isFalse);
        expect(await fixture.settings.morningPins(), [keepId]);
        expect(await sound.exists(), isFalse);
      },
    );
  }

  test('committed cleanup with no remaining copy is idempotent', () async {
    await fixture.seed(committed: true);
    await fixture.staged.delete(recursive: true); // Simulate completed purge.
    await fixture.settings.setMorningPin(removedId, false);
    await ImportRemovalJournal.recoverAtStartup(root);
    expect(await fixture.work.exists(), isFalse);
    expect(await fixture.settings.morningPins(), [keepId]);
  });

  test('unrecognized content and a live replacement fail closed', () async {
    await fixture.seed(committed: true);
    final extra = await File('${fixture.staged.path}/unrelated.txt')
        .writeAsString('keep whole');
    final clip = File('${fixture.staged.path}/media/${fixture.clip.key}');
    await expectLater(
      ImportRemovalJournal.recoverAtStartup(root),
      throwsFormatException,
    );
    expect(await extra.readAsString(), 'keep whole');
    expect(await clip.readAsBytes(), fixture.audio);
    expect(await fixture.settings.morningPins(), [removedId, keepId]);
    await extra.delete(); // Fixture cleanup only.
    await fixture.live.create();
    final replacement = await File('${fixture.live.path}/sentinel')
        .writeAsString('replacement');
    await expectLater(
      ImportRemovalJournal.recoverAtStartup(root),
      throwsFormatException,
    );
    expect(await replacement.readAsString(), 'replacement');
    expect(await clip.readAsBytes(), fixture.audio);
    expect(await fixture.settings.morningPins(), [removedId, keepId]);
  });

  test(
    'only its exact workspace is used and active write causes refusal',
    () async {
      final legacy = await Directory(
        '${root.path}/session-packs/.removed-import-legacy',
      ).create(recursive: true);
      final sentinel = await File('${legacy.path}/legacy')
          .writeAsString('untouched');
      await fixture.work.create();
      await File('${fixture.work.path}/prepare.tmp')
          .writeAsString('partial receipt');
      await expectLater(
        ImportRemovalJournal(root).recover(),
        throwsA(isA<PortableStoreBusy>()),
      );
      final entered = Completer<void>();
      final release = Completer<void>();
      final activity = PortableStoreAccess.write(root, () async {
        entered.complete();
        await release.future;
      });
      await entered.future;
      try {
        await expectLater(
          ImportRemovalJournal.recoverAtStartup(root),
          throwsA(isA<PortableStoreBusy>()),
        );
      } finally {
        release.complete();
        await activity;
      }
      expect(await fixture.work.exists(), isTrue);
      await ImportRemovalJournal.recoverAtStartup(root);
      expect(await fixture.work.exists(), isFalse);
      expect(await sentinel.readAsString(), 'untouched');
    },
  );
}
