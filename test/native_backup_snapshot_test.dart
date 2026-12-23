// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';

void main() {
  late Directory scratch, source, work;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-backup-source-test-');
    source = await Directory('${scratch.path}/source').create();
    work = await Directory('${scratch.path}/work').create();
  });
  tearDown(() => scratch.delete(recursive: true));

  Future<File> put(String relative, String value) async {
    final file = File('${source.path}/$relative');
    await file.parent.create(recursive: true);
    return file.writeAsString(value);
  }

  test(
    'snapshots allowed data and leaves cache, drafts and credentials out',
    () async {
      const voice = 'synthetic unused voice payload';
      final hash = sha256.convert(utf8.encode(voice));
      final voicePath = 'media/$hash.wav';
      final pair = '$voicePath.json';
      final pack = 'session-packs/${'a' * 64}';
      final smart = 'smart-play-settings/asset-${'a' * 64}.json';
      final kept = {
        'appearance-v1.txt': 'dark\n',
        'session-timeline.json': '{}',
        'personal-accepted-takes.json': '{}',
        'website-library.json': '{}',
        voicePath: voice,
        pair: '{}',
        '$pack/session.json': '{}',
        '$pack/artwork/cover.png': 'synthetic image',
        smart: '{}',
        'smart-play-settings/default-v1.json': '{"relaxation":"short"}',
      };
      for (final item in kept.entries) {
        await put(item.key, item.value);
      }
      for (final path in [
        'official-offline/cache.mp3',
        'recording-drafts/unaccepted.wav',
        'export-location.json',
        'credential-not-a-portable-file.txt',
        'catalog-cache/catalog.json',
      ]) {
        await put(path, 'sentinel outside snapshot');
      }
      final snapshot = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      expect(snapshot.inventory.entries.keys, unorderedEquals(kept.keys));
      final archive = await NativeBackupArchive.write(
        payload: snapshot.stage,
        inventory: snapshot.inventory,
        workParent: work,
      );
      final recovered = await NativeBackupArchive.read(
        archive: archive,
        workParent: work,
      );
      for (final item in kept.entries) {
        expect(
          await File('${recovered.stage.path}/${item.key}').readAsString(),
          item.value,
        );
        expect(
          await File('${source.path}/${item.key}').readAsString(),
          item.value,
        );
      }
    },
  );

  test(
    'rejects a missing pair and rolls back only the temporary work',
    () async {
      const voice = 'synthetic';
      final hash = sha256.convert(utf8.encode(voice));
      final file = await put('media/$hash.wav', voice);
      await expectLater(
        NativeBackupSnapshot.capture(source: source, workParent: work),
        throwsFormatException,
      );
      expect(await work.list().length, 0);
      expect(await file.readAsString(), voice);
    },
  );

  test('cancellation mid-capture removes the partial snapshot', () async {
    final file = await put('session-timeline.json', 'x' * 140000);
    var checks = 0;
    await expectLater(
      NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
        cancelled: () => ++checks == 5,
      ),
      throwsA(isA<NativeBackupCancelled>()),
    );
    expect(await work.list().length, 0);
    expect(await file.length(), 140000);
  });

  test(
    'a portable file appearing during capture invalidates the snapshot',
    () async {
      await put('session-timeline.json', 'x' * 140000);
      final separateChange = File('${source.path}/appearance-v1.txt');
      var checks = 0;
      await expectLater(
        NativeBackupSnapshot.capture(
          source: source,
          workParent: work,
          cancelled: () {
            if (++checks == 4) separateChange.writeAsStringSync('light\n');
            return false;
          },
        ),
        throwsFormatException,
      );
      expect(await work.list().length, 0);
      expect(await separateChange.readAsString(), 'light\n');
    },
  );

  test(
    'same-size live edit during copy fails and leaves no snapshot',
    () async {
      final sourceFile = await put('appearance-v1.txt', 'dark\n');
      final previous = await sourceFile.lastModified();
      var edited = false;
      await expectLater(
        NativeBackupSnapshot.capture(
          source: source,
          workParent: work,
          onProgress: (copied, total) {
            if (copied == 0 || edited) return;
            edited = true;
            sourceFile.writeAsStringSync('light');
            sourceFile.setLastModifiedSync(
              previous.subtract(const Duration(seconds: 1)),
            );
          },
        ),
        throwsFormatException,
      );
      expect(edited, isTrue);
      expect(await work.list().length, 0);
      expect(await sourceFile.readAsString(), 'light');
    },
  );

  test('rejects a portable link instead of reading through it', () async {
    if (Platform.isWindows) return;
    final ignored = await put('ignored', 'not portable');
    await Link('${source.path}/appearance-v1.txt').create(ignored.path);
    await expectLater(
      NativeBackupSnapshot.capture(source: source, workParent: work),
      throwsFormatException,
    );
    expect(await work.list().length, 0);
    expect(await ignored.readAsString(), 'not portable');
  });
}
