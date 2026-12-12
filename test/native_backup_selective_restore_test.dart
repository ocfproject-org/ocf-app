// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test('selected affirmation restore applies only after review and keeps pins and learned items', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-backup-select-restore-',
    );
    addTearDown(() => root.delete(recursive: true));
    final incomingDir = await Directory('${root.path}/incoming').create();
    final targetDir = await Directory('${root.path}/target').create();
    final work = await Directory('${root.path}/work').create();
    final archiveStore = WebBackupStore(incomingDir);
    final target = WebBackupStore(targetDir);
    final share = await archiveStore.saveCustomAffirmation(
      text: 'Shared words',
      category: 'letting-go',
    );
    final keep = await target.saveCustomAffirmation(
      text: 'Keep my words',
      category: 'letting-go',
    );
    await archiveStore.setMorningPin('a' * 64, true);
    await target.setMorningPin('b' * 64, true);
    await archiveStore.completePersonalFunction('OCF-BOD-001');
    await target.completePersonalFunction('OCF-BOD-002');
    await File('${incomingDir.path}/appearance-v1.txt').writeAsString('dark\n');
    await File('${targetDir.path}/appearance-v1.txt').writeAsString('light\n');
    final before = await target.load();

    final archive = await prepareNativeBackup(
      source: incomingDir,
      workParent: work,
    );
    final reviewed = await prepareSelectedNativeRestore(
      archive: archive.file,
      target: targetDir,
      workParent: work,
      categories: {BackupCategory.affirmations},
    );
    expect(await target.load(), before);
    expect(reviewed.groups.map((g) => g.id), ['website-library.json']);
    await reviewed.apply();
    final after = await target.load();
    expect(nativeMorningPins(after), ['b' * 64]);
    expect(nativePersonalLearnedIds(after), {'OCF-BOD-002'});
    expect(
      (after['custom'] as List).map((row) => row['id']),
      containsAll([keep, share]),
    );
    expect(
      await File('${targetDir.path}/appearance-v1.txt').readAsString(),
      'light\n',
    );
    await reviewed.dispose();

    final learned = await prepareSelectedNativeRestore(
      archive: archive.file,
      target: targetDir,
      workParent: work,
      categories: {BackupCategory.learned},
    );
    await learned.apply();
    final finalState = await target.load();
    expect(nativePersonalLearnedIds(finalState), {
      'OCF-BOD-001',
      'OCF-BOD-002',
    });
    expect(finalState['custom'], after['custom']);
    expect(nativeMorningPins(finalState), ['b' * 64]);
    await learned.dispose();
  });
}
