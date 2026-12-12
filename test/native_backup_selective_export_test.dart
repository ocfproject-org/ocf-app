// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test('affirmations export stays below the unselected bed size and excludes other data', () async {
    final root = await Directory.systemTemp.createTemp('ocf-selective-export-');
    addTearDown(() => root.delete(recursive: true));
    final source = await Directory('${root.path}/source').create();
    final work = await Directory('${root.path}/work').create();
    final media = await Directory('${source.path}/media').create();
    final bed = File('${media.path}/${'b' * 64}.wav');
    final handle = await bed.open(mode: FileMode.writeOnly);
    await handle.truncate(8 << 20);
    await handle.close();
    final store = WebBackupStore(source);
    final id = await store.saveCustomAffirmation(
      text: 'Shared words',
      category: 'letting-go',
    );
    await store.setMorningPin('a' * 64, true);
    await store.completePersonalFunction('OCF-BOD-001');
    await File('${source.path}/appearance-v1.txt').writeAsString('dark');
    final backup = await prepareNativeBackup(
      source: source,
      workParent: work,
      categories: {BackupCategory.affirmations},
      maxStagedBytes: 4096,
      inspectAudio: (_) async => fail('An unselected audio path was inspected'),
    );
    expect(backup.bytes, lessThan(4096));
    final staged = await NativeBackupArchive.read(
      archive: backup.file,
      workParent: work,
    );
    expect(staged.inventory.entries.keys, ['website-library.json']);
    final data = await WebBackupStore(staged.stage).load();
    expect(nativeMorningPins(data), isEmpty);
    expect(nativePersonalLearnedIds(data), isEmpty);
    expect((data['custom'] as List).single['id'], id);
    expect(await bed.length(), 8 << 20);
    expect(nativeMorningPins(await store.load()), ['a' * 64]);
    await staged.stage.delete(recursive: true);
    await backup.dispose();
    expect(await work.list().toList(), isEmpty);
  });
}
