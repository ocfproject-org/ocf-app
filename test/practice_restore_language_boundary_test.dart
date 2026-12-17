// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test(
    'full and Settings-only restore preserve the receiver language',
    () async {
      final scratch = await Directory.systemTemp.createTemp(
        'ocf-locale-archive-',
      );
      addTearDown(() => scratch.delete(recursive: true));
      final source = await Directory('${scratch.path}/source').create();
      final target = await Directory('${scratch.path}/target').create();
      final work = await Directory('${scratch.path}/work').create();
      await LocalLanguageStore(root: source).save(OcfLanguage.spanish);
      await LocalLanguageStore(root: target).save(OcfLanguage.english);
      final sourceLibrary = WebBackupStore(source);
      const personal = 'Mis palabras: á, ç y 心.';
      final key = await sourceLibrary.saveCustomAffirmation(
        text: personal,
        category: 'calm',
      );
      await File('${source.path}/appearance-v1.txt').writeAsString('dark\n');

      final backup = await prepareNativeBackup(
        source: source,
        workParent: work,
      );
      addTearDown(backup.dispose);
      final reviewed = await prepareNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
      );
      expect(
        await LocalLanguageStore(root: target).load(),
        OcfLanguage.english,
      );
      await reviewed.apply();
      await reviewed.dispose();
      expect(
        await LocalLanguageStore(root: target).load(),
        OcfLanguage.english,
      );

      Future<Object?> savedWords() async {
        final stored = await WebBackupStore(target).load();
        return (stored['custom'] as List).singleWhere(
          (row) => row['id'] == key,
        )['text'];
      }

      expect(await savedWords(), personal);

      await LocalLanguageStore(root: target)
          .save(OcfLanguage.brazilianPortuguese);
      final settings = await prepareSelectedNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
        categories: {BackupCategory.settings},
      );
      await settings.apply();
      await settings.dispose();
      expect(
        await LocalLanguageStore(root: target).load(),
        OcfLanguage.brazilianPortuguese,
      );
      expect(await savedWords(), personal);
    },
  );
}
