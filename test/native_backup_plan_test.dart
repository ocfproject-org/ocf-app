// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_inventory.dart';
import 'package:ocf_preview/native_backup_plan.dart';

void main() {
  late Directory scratch, target;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-backup-plan-test-');
    target = await Directory('${scratch.path}/target').create();
  });
  tearDown(() => scratch.delete(recursive: true));

  NativeBackupInventory incoming(Map<String, String> files) =>
      NativeBackupInventory.decode(
        utf8.encode(
          jsonEncode({
            'format': 'ocf-native-backup',
            'version': 1,
            'files': [
              for (final item in files.entries)
                {
                  'path': item.key,
                  'bytes': utf8.encode(item.value).length,
                  'sha256': sha256.convert(utf8.encode(item.value)).toString(),
                },
            ],
          }),
        ),
      );

  Future<File> put(String path, String text) async {
    final file = File('${target.path}/$path');
    await file.parent.create(recursive: true);
    return file.writeAsString(text);
  }

  test(
    'groups audio sidecars and packs; default never replaces local settings',
    () async {
      const content = 'synthetic';
      final key = sha256.convert(utf8.encode(content));
      final media = 'media/$key.wav';
      final pack = 'session-packs/${'b' * 64}';
      await put('appearance-v1.txt', 'dark\n');
      await put('welcome-v1-dismissed', '1\n');
      await put(media, content);
      await put('$pack/session.json', 'local recipe');
      final review = await NativeBackupPlan.prepare(
        target: target,
        inventory: incoming({
          'appearance-v1.txt': 'light\n',
          'welcome-v1-dismissed': '1\n',
          'saved-mix.json': '{}',
          media: content,
          '$media.json': 'new metadata',
          '$pack/session.json': 'incoming recipe',
          '$pack/artwork/cover.png': 'cover',
          'personal-accepted-takes.json': '{}',
          'website-library.json': '{}',
        }),
      );
      final dispositions = {for (final g in review.groups) g.id: g.disposition};
      expect(dispositions, {
        'appearance-v1.txt': BackupRestoreDisposition.keepExisting,
        'welcome-v1-dismissed': BackupRestoreDisposition.identical,
        'saved-mix.json': BackupRestoreDisposition.add,
        media: BackupRestoreDisposition.keepExisting,
        pack: BackupRestoreDisposition.keepExisting,
        'personal-accepted-takes.json':
            BackupRestoreDisposition.requiresRecordMerge,
        'website-library.json': BackupRestoreDisposition.requiresRecordMerge,
      });
      expect(review.newFiles, ['saved-mix.json']);
      expect(
        await File('${target.path}/appearance-v1.txt').readAsString(),
        'dark\n',
      );
      expect(await File('${target.path}/$media.json').exists(), isFalse);
      await review.verifyCurrent(target);
    },
  );

  test(
    'change at equal size or new conflicting file forces a new review',
    () async {
      await put('appearance-v1.txt', 'dark\n');
      final inventory = incoming({
        'appearance-v1.txt': 'light\n',
        'saved-mix.json': '{}',
      });
      var review = await NativeBackupPlan.prepare(
        target: target,
        inventory: inventory,
      );
      await put('appearance-v1.txt', 'none\n');
      await expectLater(review.verifyCurrent(target), throwsFormatException);
      review = await NativeBackupPlan.prepare(
        target: target,
        inventory: inventory,
      );
      await put('saved-mix.json', '{}');
      await expectLater(review.verifyCurrent(target), throwsFormatException);
      review = await NativeBackupPlan.prepare(
        target: target,
        inventory: inventory,
      );
      expect(review.newFiles, isEmpty);
      await put('unrelated-note', 'leave it alone');
      await review.verifyCurrent(target);
    },
  );

  test(
    'a preexisting or newly occupied session folder cannot be replaced',
    () async {
      final pack = 'session-packs/${'a' * 64}';
      final inventory = incoming({'$pack/session.json': 'incoming'});
      final review = await NativeBackupPlan.prepare(
        target: target,
        inventory: inventory,
      );
      expect(review.newFiles, ['$pack/session.json']);
      final original = await put('$pack/unrelated', 'original');
      await expectLater(review.verifyCurrent(target), throwsFormatException);
      final refreshed = await NativeBackupPlan.prepare(
        target: target,
        inventory: inventory,
      );
      expect(refreshed.newFiles, isEmpty);
      expect(
        refreshed.groups.single.disposition,
        BackupRestoreDisposition.keepExisting,
      );
      expect(await original.readAsString(), 'original');
    },
  );

  test(
    'a linked destination is refused without reading another folder',
    () async {
      if (Platform.isWindows) return;
      final outside = await Directory('${scratch.path}/outside').create();
      await Link('${target.path}/smart-play-settings').create(outside.path);
      await expectLater(
        NativeBackupPlan.prepare(
          target: target,
          inventory: incoming({
            'smart-play-settings/asset-${'a' * 64}.json': '{}',
          }),
        ),
        throwsFormatException,
      );
      expect(await outside.list().length, 0);
    },
  );
}
