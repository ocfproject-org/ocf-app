// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test('learned-only selection keeps marks without pins or practice consent', () async {
    final directory = await Directory.systemTemp.createTemp('ocf-backup-category-');
    addTearDown(() => directory.delete(recursive: true));
    final source = WebBackupStore(directory);
    final official = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    ).first;
    await source.setRecordingLearned(official, true);
    await source.setPracticeCounting(true);
    await source.setMorningPin('2' * 64, true);
    final selection = selectBackupLibrary(await source.load(), {BackupCategory.learned});
    expect(nativeLearnedRows(selection), hasLength(1));
    expect(nativeMorningPins(selection), isEmpty);
    expect(nativePracticeConsent(selection), isNull);
  });

  test('affirmation shares leave the recipient My Morning alone', () async {
    final directory = await Directory.systemTemp.createTemp('ocf-backup-category-');
    addTearDown(() => directory.delete(recursive: true));
    final incoming = WebBackupStore(await Directory('${directory.path}/incoming').create());
    final target = WebBackupStore(await Directory('${directory.path}/target').create());
    final share = await incoming.saveCustomAffirmation(
      text: 'Shared affirmation', category: 'letting-go',
    );
    final existing = await target.saveCustomAffirmation(
      text: 'Keep this affirmation', category: 'letting-go',
    );
    await incoming.setAffirmationFavorite(share, true);
    await incoming.saveRoutine([], [
      {
        'id': '11111111-1111-4111-8111-111111111111',
        'kind': 'hplus',
        'command': 'hplus-attention-booklet',
        'text': 'Unrelated private cue',
      },
    ], affirmationDraft: [share]);
    await target.saveRoutine([], [
      {
        'id': '22222222-2222-4222-8222-222222222222',
        'kind': 'custom',
        'text': 'Existing routine',
      },
    ], affirmationDraft: [existing]);
    await incoming.setMorningPin('2' * 64, true);
    await target.setMorningPin('3' * 64, true);
    final before = await target.load();
    final selection = selectBackupLibrary(
      await incoming.load(), {BackupCategory.affirmations},
    );
    expect(selection['routine'], isEmpty);
    expect(selection.containsKey('nativeMorningAffirmations'), isFalse);
    expect(selection.containsKey('nativeMorningPins'), isFalse);
    expect(
      selectNativeBackupPaths(
        {'website-library.json', 'session-timeline.json', 'saved-mix.json'},
        {BackupCategory.affirmations},
        sessionMedia: {},
        voiceMedia: {},
      ),
      {'website-library.json'},
    );
    final review = await target.reviewNativeRestore(selection);
    await target.applyNativeRestore(review);
    final after = await target.load();
    expect(after['routine'], before['routine']);
    expect(nativeMorningAffirmations(after), [existing]);
    expect(nativeMorningPins(after), ['3' * 64]);
    expect((after['custom'] as List).map((row) => row['id']), containsAll([existing, share]));
    expect(after['favorites'], contains(share));
  });

  test('sessions-only selection does not copy pins or clear learned status', () async {
    final directory = await Directory.systemTemp.createTemp('ocf-backup-category-');
    addTearDown(() => directory.delete(recursive: true));
    final incoming = WebBackupStore(await Directory('${directory.path}/incoming').create());
    final target = WebBackupStore(await Directory('${directory.path}/target').create());
    final official = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    ).first;
    await target.setRecordingLearned(official, true);
    await incoming.setMorningPin('2' * 64, true);
    await target.setMorningPin('3' * 64, true);
    final selection = selectBackupLibrary(await incoming.load(), {BackupCategory.sessions});
    expect(nativeMorningPins(selection), isEmpty);
    final review = await target.reviewNativeRestore(selection);
    await target.applyNativeRestore(review);
    expect(nativeMorningPins(await target.load()), ['3' * 64]);
    expect(nativeLearnedRows(await target.load()), hasLength(1));
  });
}
