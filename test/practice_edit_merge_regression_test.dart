// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test('restore and repeated old imports preserve edits, order and alternate favorite', () async {
    final src = await Directory.systemTemp.createTemp('ocf-practice-edit-src-');
    final dst = await Directory.systemTemp.createTemp('ocf-practice-edit-dst-');
    addTearDown(() async {
      await src.delete(recursive: true);
      await dst.delete(recursive: true);
    });
    final initial = jsonDecode(
      File('test/fixtures/web-migration/site-backup-browser-v1.json')
          .readAsStringSync(),
    ) as JsonObject;
    final private =
        ((initial['sections'] as JsonObject)['library'] as JsonObject);
    final personal = ((private['affirmations'] as JsonObject)['custom'] as List)
        .cast<JsonObject>()
        .first;
    final id = personal['id'] as String;
    final previousText = personal['text'];
    final favorite =
        (private['affirmations'] as JsonObject)['favorites'] as List;
    if (!favorite.contains(id)) favorite.add(id);
    final extraCue = {
      'id': '00000000-0000-4000-8000-0000000000ee',
      'kind': 'custom',
      'text': 'Synthetic second morning cue',
    };
    (private['routine'] as List).add(extraCue);
    final input = WebBackup.parse(jsonEncode(initial));
    final source = WebBackupStore(src);
    await source.apply(await source.preview(input));
    await source.saveCustomAffirmation(
      id: id,
      text: 'Local revised line',
      category: personal['category'] as String,
    );
    final rows = ((await source.load())['routine'] as List).cast<JsonObject>();
    await source.saveRoutine(rows, rows.reversed.toList());
    final beforeRestore = await WebBackupStore(src).load();
    final target = WebBackupStore(dst);
    await target.applyNativeRestore(
      await target.reviewNativeRestore(beforeRestore),
    );
    expect((await target.load())['routine'], rows.reversed.toList());
    await target.apply(await target.preview(input));
    final first = await target.load();
    await target.apply(await target.preview(input));
    final second = await WebBackupStore(dst).load();
    expect(first, second);
    expect(second['routine'], rows.reversed.toList());
    final custom = (second['custom'] as List).cast<JsonObject>();
    expect(
      custom.where((row) => row['id'] == id).single['text'],
      'Local revised line',
    );
    final alternate = custom.where((row) => row['text'] == previousText).single;
    expect(alternate['id'], isNot(id));
    expect(second['favorites'], containsAll([id, alternate['id']]));
  });
}
