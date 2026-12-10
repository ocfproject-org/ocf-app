// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_inventory.dart';

Map<String, Object?> row(String path, String contents) {
  final bytes = utf8.encode(contents);
  return {
    'path': path,
    'bytes': bytes.length,
    'sha256': sha256.convert(bytes).toString(),
  };
}

NativeBackupInventory inventory(List<Object?> files, {Object version = 1}) =>
    NativeBackupInventory.decode(
      utf8.encode(
        jsonEncode({
          'format': 'ocf-native-backup',
          'version': version,
          'files': files,
        }),
      ),
    );

void main() {
  test(
    'accepts only bounded portable paths, not cache or local-path settings',
    () {
      expect(
        inventory([
          row('appearance-v1.txt', 'dark\n'),
          row('welcome-v1-dismissed', ''),
        ]).entries,
        hasLength(2),
      );
      for (final name in [
        '../appearance-v1.txt',
        'media\\bad.wav',
        'official-offline/track.mp3',
        'catalog-cache/catalog.json',
        'recording-drafts/voice.wav',
        'export-location.json',
        'smart-play-settings/asset-${'A' * 64}.json',
      ]) {
        expect(() => inventory([row(name, 'x')]), throwsFormatException);
      }
      expect(
        () => inventory([row('appearance-v1.txt', 'x' * 17)]),
        throwsFormatException,
      );
      expect(() => inventory([], version: 1.0), throwsFormatException);
    },
  );

  test('rejects duplicates, missing media pairs and pack manifests, and wrong audio hash', () {
    final voice = 'synthetic audio';
    final hash = sha256.convert(utf8.encode(voice));
    final path = 'media/$hash.wav';
    final audio = row(path, voice);
    final metadata = row('$path.json', '{}');
    expect(inventory([audio, metadata]).entries, hasLength(2));
    expect(() => inventory([audio, metadata, metadata]), throwsFormatException);
    expect(() => inventory([audio]), throwsFormatException);
    expect(() => inventory([metadata]), throwsFormatException);
    expect(
      () => inventory([row(path, 'different'), metadata]),
      throwsFormatException,
    );
    final cover = row('session-packs/${'a' * 64}/artwork/cover.png', 'x');
    expect(() => inventory([cover]), throwsFormatException);
  });

  test(
    'archive membership exact; stage rejects corruption and linked files',
    () async {
      final scratch = await Directory.systemTemp.createTemp(
        'ocf-native-inventory-',
      );
      addTearDown(() => scratch.delete(recursive: true));
      const path = 'session-timeline.json';
      final index = inventory([row(path, 'synthetic')]);
      index.requireExactPayload([path]);
      expect(() => index.requireExactPayload([]), throwsFormatException);
      expect(
        () => index.requireExactPayload([path, path]),
        throwsFormatException,
      );
      expect(
        () => index.requireExactPayload([path, 'cache']),
        throwsFormatException,
      );
      final file = await File('${scratch.path}/$path')
          .writeAsString('synthetic');
      await index.verifyStage(scratch);
      await file.writeAsString('corrupted');
      await expectLater(index.verifyStage(scratch), throwsFormatException);
      if (!Platform.isWindows) {
        final other = await file.rename('${scratch.path}/other');
        await Link('${scratch.path}/$path').create(other.path);
        await other.writeAsString('synthetic');
        await expectLater(index.verifyStage(scratch), throwsFormatException);
      }
    },
  );
}
