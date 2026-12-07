// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_record_patch.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

JsonObject fixture(String file) => jsonDecode(
  File('test/fixtures/web-migration/$file.json').readAsStringSync(),
) as JsonObject;

void main() {
  late Directory scratch;
  late WebBackupStore source, installed;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-native-web-merge-');
    source = WebBackupStore(await Directory('${scratch.path}/source').create());
    installed = WebBackupStore(
      await Directory('${scratch.path}/target').create(),
    );
  });
  tearDown(() => scratch.delete(recursive: true));

  Future<void> load(WebBackupStore target, JsonObject data) async =>
      target.apply(await target.preview(WebBackup.parse(jsonEncode(data))));

  test(
    'merges learned items and preserves local settings and both personal lines',
    () async {
      final private = fixture('private-library-v5');
      final site = fixture('site-preferences-v1');
      final smart = fixture('smart-play-preferences-v1');
      await load(source, private);
      await load(source, site);
      await load(source, smart);
      await load(installed, {...site, 'theme': 'dark'});
      final own = fixture('private-library-v5');
      (own['affirmations'] as JsonObject)['custom'] = [
        {
          ...((own['affirmations'] as JsonObject)['custom'] as List).single
              as JsonObject,
          'text': 'A locally saved line.',
        },
      ];
      await load(installed, {...own, 'records': []});
      final prior = await installed.load();
      final staged = await source.load();
      final review = await installed.reviewNativeRestore(staged);
      expect(review.counts.conflicts, 2);
      expect(await installed.load(), prior);
      // The reviewed ticket owns its input rather than references to UI data.
      staged['records'] = [];
      await installed.applyNativeRestore(review);
      final merged = await installed.load();
      expect((merged['site'] as JsonObject)['theme'], 'dark');
      expect(merged['smart'], smart);
      expect(merged['records'], private['records']);
      final lines = (merged['custom'] as List).cast<JsonObject>();
      expect(lines.map((x) => x['text']), [
        'A locally saved line.',
        'Café 漢字 🧠 é',
      ]);
      expect(merged['favorites'], lines.map((x) => x['id']).toList());
      final bytes = await File('${installed.root.path}/website-library.json')
          .readAsBytes();
      await installed.applyNativeRestore(
        await installed.reviewNativeRestore(await source.load()),
      );
      expect(
        await File('${installed.root.path}/website-library.json').readAsBytes(),
        bytes,
      );
    },
  );

  test(
    'malformed nested records and stale tickets fail without changes',
    () async {
      await load(source, fixture('private-library-v5'));
      final staged = await source.load();
      await expectLater(
        installed.reviewNativeRestore({
          ...staged,
          'records': [<String, Object?>{}],
        }),
        throwsFormatException,
      );
      final review = await installed.reviewNativeRestore(staged);
      await load(installed, fixture('site-preferences-v1'));
      final prior = await installed.load();
      await expectLater(
        installed.applyNativeRestore(review),
        throwsFormatException,
      );
      expect(await installed.load(), prior);
    },
  );
  test('stages exact before and merged after bytes, without publishing', () async {
    await load(source, fixture('private-library-v5'));
    await load(installed, fixture('site-preferences-v1'));
    final file = File('${installed.root.path}/website-library.json');
    // Noncanonical original bytes must be available for exact rollback.
    await file.writeAsString(
      const JsonEncoder.withIndent(' ').convert(await installed.load()),
    );
    final before = await file.readAsBytes();
    final staged = await source.load();
    final ticket = await installed.reviewNativeRestore(staged);
    final patch = (await installed.prepareNativePatch(ticket))!;
    expect(patch.record, NativeBackupRecord.websiteLibrary);
    expect(patch.beforeBytes, before);
    expect(await file.readAsBytes(), before);
    await patch.verifyCurrent(installed.root);
    final after = jsonDecode(utf8.decode(patch.afterBytes)) as JsonObject;
    expect(after['records'], staged['records']);
    expect(after['site'], (await installed.load())['site']);
    expect(() => patch.afterBytes[0] = 1, throwsUnsupportedError);

    // Semantically harmless whitespace edits are still an exact-byte conflict.
    final text = utf8.decode(before);
    await file.writeAsString(text.replaceFirst('\n', ' '));
    expect(await file.length(), before.length);
    await expectLater(
      patch.verifyCurrent(installed.root),
      throwsFormatException,
    );
    await installed.applyNativeRestore(ticket);
    expect(await file.readAsBytes(), patch.afterBytes);
    expect(
      await installed.prepareNativePatch(
        await installed.reviewNativeRestore(staged),
      ),
      isNull,
    );
  });

  test('an absent store differs from an occupied path', () async {
    await load(source, fixture('private-library-v5'));
    final ticket = await installed.reviewNativeRestore(await source.load());
    final patch = (await installed.prepareNativePatch(ticket))!;
    expect(patch.before, isNull);
    await patch.verifyCurrent(installed.root);
    final file = File('${installed.root.path}/website-library.json');
    expect(await file.exists(), isFalse);
    await file.writeAsString('other bytes');
    await expectLater(
      patch.verifyCurrent(installed.root),
      throwsFormatException,
    );
    expect(await file.readAsString(), 'other bytes');
  });
}
