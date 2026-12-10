// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/native_backup_takes.dart';
import 'package:ocf_preview/personal_takes.dart';

void main() {
  late Directory root, staged, target;
  late PersonalTakeIndex source, destination;

  TakePrompt slot(String suffix, {String words = 'Default'}) => personalPrompt(
    resource: 'hplus.shared.$suffix',
    locale: 'en-US',
    sourceRevision: 'a' * 64,
    wording: words,
  );

  Future<LocalAudio> put(String syntheticBytes) async {
    final bytes = utf8.encode(syntheticBytes);
    final item = LocalAudio(
      sha256.convert(bytes).toString(),
      'wav',
      'Synthetic test bytes',
      MediaRole.narration,
      1,
    );
    final media = await Directory('${staged.path}/media')
        .create(recursive: true);
    await File('${media.path}/${item.key}').writeAsBytes(bytes);
    await File('${media.path}/${item.key}.json')
        .writeAsString(jsonEncode(item.toJson()));
    return item;
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-backup-take-review-');
    staged = await Directory('${root.path}/incoming').create();
    target = await Directory('${root.path}/target').create();
    source = PersonalTakeIndex(staged);
    destination = PersonalTakeIndex(target);
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'review preserves distinct prompts sharing one payload and unused wording',
    () async {
      final shared = await put('shared payload');
      final unused = await put('unused by every session');
      final original = slot('open');
      final second = slot('close');
      const wording = 'My own opener.';
      final edited = slot('open', words: wording);
      final localOnly = slot('local-only');
      await source.accept(original, shared);
      await source.accept(second, shared);
      await source.accept(edited, unused, wording: wording);
      await destination.accept(original, unused);
      await destination.accept(second, shared);
      await destination.accept(localOnly, unused);
      final targetIndex = File('${target.path}/personal-accepted-takes.json');
      final before = await targetIndex.readAsBytes();

      final plan = await reviewBackupTakes(
        staged: staged,
        destination: destination,
      );
      expect(plan.additions, {edited: (audio: unused.key, wording: wording)});
      expect(plan.conflicts, {
        original: (
          existing: (audio: unused.key, wording: null),
          incoming: (audio: shared.key, wording: null),
        ),
      });
      expect(plan.unchanged, 1);
      expect(plan.verifiedMedia, {shared.key, unused.key});
      expect(await destination.read(), {
        original: unused.key,
        second: shared.key,
        localOnly: unused.key,
      });
      expect(await targetIndex.readAsBytes(), before);
      expect(await target.list().length, 1);
    },
  );

  test(
    'a corrupt or missing conflicting payload prevents any review or writes',
    () async {
      final incoming = await put('payload before corruption');
      final existing = await put('a target choice');
      final key = slot('open');
      await source.accept(key, incoming);
      await destination.accept(key, existing);
      final damaged = File('${staged.path}/media/${incoming.key}');
      await damaged.writeAsString('different bytes');
      await expectLater(
        reviewBackupTakes(staged: staged, destination: destination),
        throwsFormatException,
      );
      await damaged.delete();
      await expectLater(
        reviewBackupTakes(staged: staged, destination: destination),
        throwsFormatException,
      );
      expect(await destination.read(), {key: existing.key});
      expect(await target.list().length, 1);
    },
  );

  test('empty incoming index does not create destination data', () async {
    final plan = await reviewBackupTakes(
      staged: staged,
      destination: destination,
    );
    expect(plan.additions, isEmpty);
    expect(plan.conflicts, isEmpty);
    expect(plan.verifiedMedia, isEmpty);
    expect(await target.list().length, 0);
  });
}
