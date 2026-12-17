// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Morning script distinguishes app restore from selective sharing',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-morning-migration-',
      );
      addTearDown(() => root.delete(recursive: true));
      Future<WebBackupStore> store(String name) async =>
          WebBackupStore(await Directory('${root.path}/$name').create());
      Future<JsonObject> restore(WebBackupStore target, JsonObject data) async {
        await target.applyNativeRestore(await target.reviewNativeRestore(data));
        return WebBackupStore(target.root).load();
      }

      final source = await store('source');
      final catalog = await loadPracticeCatalog();
      final visible = catalog.lines.firstWhere(
        (row) => row['archived'] != true,
      );
      final archived = catalog.lines.firstWhere(
        (row) => row['archived'] == true,
      );
      const personalText = 'My own words: á / ç';
      final personal = await source.saveCustomAffirmation(
        text: personalText,
        category: 'calm',
      );
      final ordered = [
        personal,
        archived['id'] as String,
        visible['id'] as String,
      ];
      for (final id in ordered.reversed) {
        await source.setAffirmationFavorite(id, true);
      }
      await source.saveRoutine([], [], affirmationDraft: ordered);
      final snapshot = await source.load();
      final shared = selectBackupLibrary(
        snapshot,
        BackupCategory.values.toSet(),
      );
      final expected = [
        personalText,
        archived['text'],
        visible['text'],
      ].join('\n\n');

      final full = await restore(await store('full'), snapshot);
      expect(nativeMorningAffirmations(full), ordered);
      expect(morningAffirmationScript(full, catalog), expected);

      final selected = await restore(await store('selective'), shared);
      expect(nativeMorningAffirmations(selected), isNull);
      expect(selected['favorites'], unorderedEquals(ordered));
      expect(morningAffirmationScript(selected, catalog), isNot(expected));

      final existing = await store('existing');
      final own = await existing.saveCustomAffirmation(
        text: 'Keep my own order',
        category: 'calm',
      );
      await existing.saveRoutine([], [], affirmationDraft: [own]);
      expect(
        morningAffirmationScript(await restore(existing, shared), catalog),
        'Keep my own order',
      );

      await source.saveRoutine(
        [],
        [],
        affirmationBaseline: ordered,
        affirmationDraft: [],
      );
      final blank = await restore(await store('blank'), await source.load());
      expect(nativeMorningAffirmations(blank), isEmpty);
      expect(blank['favorites'], unorderedEquals(ordered));
      expect(morningAffirmationScript(blank, catalog), isNull);
    },
  );
}
