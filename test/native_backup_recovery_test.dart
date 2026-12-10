// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/desktop_data_root.dart';
import 'package:ocf_preview/local_storage.dart';
import 'package:ocf_preview/native_backup_files.dart';

void main() {
  late Directory root, work;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-startup-restore-');
    work = await Directory('${root.path}/.ocf-backup-apply-test').create();
  });
  tearDown(() => root.delete(recursive: true));

  Future<void> journal(Map<String, String> files) async {
    await File('${work.path}/restore-ready.json').writeAsString(
      jsonEncode({
        'format': 'ocf-native-backup',
        'version': 1,
        'files': [
          for (final entry in files.entries)
            {
              'path': entry.key,
              'bytes': utf8.encode(entry.value).length,
              'sha256': sha256.convert(utf8.encode(entry.value)).toString(),
            },
        ],
      }),
    );
  }

  Future<File> put(Directory at, String path, String text) async {
    final file = File('${at.path}/$path');
    await file.parent.create(recursive: true);
    return file.writeAsString(text);
  }

  test(
    'closed process state rolls back renamed files and leaves existing data',
    () async {
      final pack = 'session-packs/${'a' * 64}';
      final recipe = '$pack/session.json';
      final cover = '$pack/artwork/cover.png';
      await journal({
        'appearance-v1.txt': 'dark',
        recipe: 'recipe',
        cover: 'cover',
        'saved-mix.json': 'not moved',
      });
      await put(root, 'appearance-v1.txt', 'dark');
      await put(root, recipe, 'recipe');
      await put(root, cover, 'cover');
      await put(work, 'saved-mix.json', 'not moved');
      final original = await put(root, 'unrelated', 'existing bytes');
      expect(await NativeBackupFiles.recoverInterrupted(root), 1);
      expect(await File('${root.path}/appearance-v1.txt').exists(), isFalse);
      expect(await Directory('${root.path}/$pack').exists(), isFalse);
      expect(await File('${root.path}/saved-mix.json').exists(), isFalse);
      expect(await original.readAsString(), 'existing bytes');
      expect(await work.exists(), isFalse);
      expect(await NativeBackupFiles.recoverInterrupted(root), 0);
    },
  );

  test(
    'ambiguous or changed target prevents recovery before any remove',
    () async {
      await journal({'appearance-v1.txt': 'dark', 'saved-mix.json': 'new'});
      final first = await put(root, 'appearance-v1.txt', 'dark');
      final other = await put(root, 'saved-mix.json', 'someone else wrote it');
      await expectLater(
        NativeBackupFiles.recoverInterrupted(root),
        throwsA(isA<BackupRecoveryBlocked>()),
      );
      expect(await first.readAsString(), 'dark');
      expect(await other.readAsString(), 'someone else wrote it');
      expect(await work.exists(), isTrue);
    },
  );

  test(
    'an unreadable restore receipt blocks startup without deleting it',
    () async {
      final receipt = await put(work, 'restore-ready.json', '{truncated');
      final original = await put(root, 'appearance-v1.txt', 'dark');
      await expectLater(
        NativeBackupFiles.recoverInterrupted(root),
        throwsA(isA<BackupRecoveryBlocked>()),
      );
      expect(await receipt.readAsString(), '{truncated');
      expect(await original.readAsString(), 'dark');
    },
  );

  test(
    'temporary cleanup cannot remove an unfinished restore receipt',
    () async {
      await journal({'appearance-v1.txt': 'dark'});
      final incomplete = await put(root, 'appearance-v1.txt', 'dark');
      final receipt = File('${work.path}/restore-ready.json');
      final before = await receipt.readAsBytes();
      final cache = await put(
        root,
        'smart-play-sources/${'a' * 64}.flac',
        'temp',
      );
      final pinned = await put(
        root,
        'official-offline/asset-${'b' * 64}.mp3',
        'offline',
      );
      final existing = await put(root, 'saved-mix.json', 'existing');
      final result = await LocalAudioStorage(root)
          .clear(playbackBusy: () => false, access: CacheAccess());
      expect(result, (bytes: 4, skipped: 0));
      expect(await cache.exists(), isFalse);
      expect(await pinned.readAsString(), 'offline');
      expect(await receipt.readAsBytes(), before);
      expect(await NativeBackupFiles.recoverInterrupted(root), 1);
      expect(await incomplete.exists(), isFalse);
      expect(await existing.readAsString(), 'existing');
      expect(await pinned.readAsString(), 'offline');
    },
  );

  test(
    'desktop recovers under the lease before a pending data-folder copy',
    () async {
      final other = await Directory.systemTemp.createTemp('ocf-restore-move-');
      addTearDown(() => other.delete(recursive: true));
      final control = Directory('${other.path}/control');
      final leased = <String>[];
      DesktopDataRoot openProcess() =>
          DesktopDataRoot(root, control, (path) async {
            await path.create(recursive: true);
            if (path.path == root.path &&
                await File('${work.path}/restore-ready.json').exists()) {
              expect(
                await File('${root.path}/appearance-v1.txt').readAsString(),
                'dark',
              );
            }
            leased.add(path.path);
          });
      final before = openProcess();
      await before.open();
      final destination = await before.schedule(root, other.path);
      await journal({'appearance-v1.txt': 'dark'});
      final incomplete = await put(root, 'appearance-v1.txt', 'dark');
      final existing = await put(root, 'saved-mix.json', 'existing');

      final after = openProcess();
      final opened = await after.open();
      expect(opened.path, destination);
      expect(
        leased,
        containsAllInOrder([control.path, root.path, destination]),
      );
      expect(await incomplete.exists(), isFalse);
      expect(await File('$destination/appearance-v1.txt').exists(), isFalse);
      expect(
        await File('$destination/saved-mix.json').readAsString(),
        'existing',
      );
      expect(await existing.readAsString(), 'existing');
      expect(
        await opened.list().any((e) => e.path.contains('.ocf-backup-')),
        isFalse,
      );
    },
  );

  test('ambiguous recovery blocks desktop open and leaves its pending move untouched', () async {
    final other = await Directory.systemTemp.createTemp('ocf-restore-hold-');
    addTearDown(() => other.delete(recursive: true));
    final control = Directory('${other.path}/control');
    DesktopDataRoot openProcess() => DesktopDataRoot(
      root,
      control,
      (path) async => path.create(recursive: true),
    );
    final before = openProcess();
    await before.open();
    final destination = await before.schedule(root, other.path);
    final location = File('${control.path}/location.json');
    final initial = await location.readAsBytes();
    await journal({'appearance-v1.txt': 'dark'});
    final modified = await put(root, 'appearance-v1.txt', 'light');

    await expectLater(
      openProcess().open(),
      throwsA(isA<FileSystemException>()),
    );
    expect(await modified.readAsString(), 'light');
    expect(await work.exists(), isTrue);
    expect(await Directory(destination).exists(), isFalse);
    expect(await location.readAsBytes(), initial);
  });

  test('retired and not-yet-ready stages never trigger a rollback', () async {
    await journal({'appearance-v1.txt': 'dark'});
    await work.rename('${root.path}/.ocf-backup-retired-test');
    await work.create();
    final existing = await put(root, 'appearance-v1.txt', 'dark');
    expect(await NativeBackupFiles.recoverInterrupted(root), 0);
    expect(await existing.readAsString(), 'dark');
  });
}
