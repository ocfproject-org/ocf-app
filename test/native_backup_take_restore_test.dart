// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/native_backup_record_patch.dart';
import 'package:ocf_preview/native_backup_takes.dart';
import 'package:ocf_preview/personal_takes.dart';

void main() {
  late Directory scratch, stage, installed;
  late PersonalTakeIndex source, target;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-take-restore-test-');
    stage = await Directory('${scratch.path}/stage').create();
    installed = await Directory('${scratch.path}/installed').create();
    source = PersonalTakeIndex(stage);
    target = PersonalTakeIndex(installed);
  });
  tearDown(() => scratch.delete(recursive: true));

  TakePrompt prompt(String name, {String words = 'Test prompt'}) =>
      personalPrompt(
        resource: 'hplus.shared.$name',
        locale: 'en-US',
        sourceRevision: 'a' * 64,
        wording: words,
      );

  Future<LocalAudio> writeAudio(Directory root, String text) async {
    final bytes = utf8.encode(text);
    final item = LocalAudio(
      sha256.convert(bytes).toString(),
      'wav',
      'Synthetic bytes',
      MediaRole.narration,
      1,
    );
    final folder = await Directory('${root.path}/media')
        .create(recursive: true);
    final file = await File('${folder.path}/${item.key}').writeAsBytes(bytes);
    await File('${file.path}.json').writeAsString(jsonEncode(item.toJson()));
    return item;
  }

  test(
    'merge keeps local conflict and restores two prompts sharing one asset',
    () async {
      final key = prompt('conflict');
      final other = prompt('target-only');
      final incoming = await writeAudio(stage, 'shared');
      final existing = await writeAudio(installed, 'local');
      final shared = await writeAudio(installed, 'shared');
      final first = prompt('shared-one');
      const words = 'Recorded in my own words';
      final second = prompt('shared-two', words: words);
      await source.accept(key, incoming);
      await source.accept(first, incoming);
      await source.accept(second, incoming, wording: words);
      await target.accept(key, existing);
      final review = await reviewBackupTakes(
        staged: stage,
        destination: target,
      );
      expect(review.conflicts.keys, [key]);
      await target.accept(other, existing); // Unrelated writes remain intact.
      await target.restoreMissing(
        additions: review.additions,
        expected: review.expected,
      );
      expect(await PersonalTakeIndex(installed).read(), {
        key: existing.key,
        other: existing.key,
        first: shared.key,
        second: shared.key,
      });
      expect((await target.entries())[second]?.wording, words);
      expect(await Directory('${installed.path}/media').list().length, 4);
      final repeat = await reviewBackupTakes(
        staged: stage,
        destination: target,
      );
      final index = File('${installed.path}/personal-accepted-takes.json');
      final bytes = await index.readAsBytes();
      await target.restoreMissing(
        additions: repeat.additions,
        expected: repeat.expected,
      );
      expect(await index.readAsBytes(), bytes);
    },
  );

  test(
    'missing or corrupted installed media changes no existing prompt index',
    () async {
      final newKey = prompt('additional');
      final localKey = prompt('existing');
      final incoming = await writeAudio(stage, 'incoming');
      final existing = await writeAudio(installed, 'local');
      await source.accept(newKey, incoming);
      await target.accept(localKey, existing);
      final review = await reviewBackupTakes(
        staged: stage,
        destination: target,
      );
      final index = File('${installed.path}/personal-accepted-takes.json');
      final before = await index.readAsBytes();
      Future<void> apply() => target.restoreMissing(
        additions: review.additions,
        expected: review.expected,
      );
      await expectLater(apply(), throwsFormatException);
      await writeAudio(installed, 'incoming');
      await File('${installed.path}/media/${incoming.key}')
          .writeAsString('corrupt');
      await expectLater(apply(), throwsFormatException);
      expect(await index.readAsBytes(), before);
    },
  );

  test(
    'a recorder write to a reviewed empty slot makes the ticket stale',
    () async {
      final key = prompt('new-slot');
      final incoming = await writeAudio(stage, 'incoming');
      final recorded = await writeAudio(installed, 'new local take');
      await source.accept(key, incoming);
      final review = await reviewBackupTakes(
        staged: stage,
        destination: target,
      );
      await writeAudio(installed, 'incoming');
      final save = target.accept(key, recorded);
      await expectLater(
        save.then(
          (_) => target.restoreMissing(
            additions: review.additions,
            expected: review.expected,
          ),
        ),
        throwsFormatException,
      );
      expect(await target.read(), {key: recorded.key});
    },
  );
  test(
    'builds an unapplied index using staged media and exact local bytes',
    () async {
      final conflict = prompt('keep-local');
      const words = 'Record my reusable line';
      final addition = prompt('new-slot', words: words);
      final incoming = await writeAudio(stage, 'backup audio');
      final local = await writeAudio(installed, 'local audio');
      await source.accept(conflict, incoming);
      await source.accept(addition, incoming, wording: words);
      await target.accept(conflict, local);
      final index = File('${installed.path}/personal-accepted-takes.json');
      final prior = await index.readAsBytes();
      final review = await reviewBackupTakes(
        staged: stage,
        destination: target,
      );
      Future<NativeBackupRecordPatch?> prepare() => target.prepareNativePatch(
        additions: review.additions,
        expected: review.expected,
        stagedMedia: stage,
      );
      final patch = (await prepare())!;
      expect(patch.record, NativeBackupRecord.acceptedTakes);
      expect(patch.beforeBytes, prior);
      await patch.verifyCurrent(installed);
      final rows =
          (jsonDecode(utf8.decode(patch.afterBytes)) as Map)['takes'] as List;
      expect(rows.map((row) => row['audio']), [local.key, incoming.key]);
      expect(rows.last['wording'], words);
      expect(await index.readAsBytes(), prior);
      expect(
        await File('${installed.path}/media/${incoming.key}').exists(),
        isFalse,
      );

      await File('${stage.path}/media/${incoming.key}')
          .writeAsString('corrupted!');
      await expectLater(prepare(), throwsFormatException);
      expect(await index.readAsBytes(), prior);
      await target.accept(addition, local, wording: words);
      await expectLater(patch.verifyCurrent(installed), throwsFormatException);
      await expectLater(prepare(), throwsFormatException);
      expect(await target.read(), {conflict: local.key, addition: local.key});
    },
  );
}
