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

  test('sessions-only selection does not clear existing learned status', () async {
    final directory = await Directory.systemTemp.createTemp('ocf-backup-category-');
    addTearDown(() => directory.delete(recursive: true));
    final incoming = WebBackupStore(await Directory('${directory.path}/incoming').create());
    final target = WebBackupStore(await Directory('${directory.path}/target').create());
    final official = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    ).first;
    await target.setRecordingLearned(official, true);
    await incoming.setMorningPin('2' * 64, true);
    final selection = selectBackupLibrary(await incoming.load(), {BackupCategory.sessions});
    final review = await target.reviewNativeRestore(selection);
    await target.applyNativeRestore(review);
    expect(nativeMorningPins(await target.load()), ['2' * 64]);
    expect(nativeLearnedRows(await target.load()), hasLength(1));
  });
}
