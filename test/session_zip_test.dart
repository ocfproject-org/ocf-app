// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/session_zip.dart';

void main() {
  test(
    'Stored ZIP round-trips media and rejects CRC damage and forged paths',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-pack-test');
      try {
        final metadata = await File('${root.path}/input.json')
            .writeAsString('{"example":true}');
        final media = await File('${root.path}/input.wav')
            .writeAsBytes(List<int>.generate(200000, (i) => i % 256));
        final name = 'media/${'a' * 64}.wav';
        final zip = File('${root.path}/pack.zip');
        SessionZip.write(zip, {'session.json': metadata, name: media});
        final stage = await Directory('${root.path}/valid').create();
        expect(SessionZip.extract(zip, stage), {'session.json', name});
        expect(
          await File('${stage.path}/$name').readAsBytes(),
          await media.readAsBytes(),
        );

        final content = await zip.readAsBytes();
        final broken = await File('${root.path}/broken.zip')
            .writeAsBytes(content.toList()..[50] ^= 1);
        final corrupted = await Directory('${root.path}/corrupted').create();
        expect(
          () => SessionZip.extract(broken, corrupted),
          throwsFormatException,
        );

        final unsafe = content.toList();
        // Forge both directory and header names while preserving their lengths.
        final marker = ascii.encode(name);
        for (var i = 0; i + marker.length <= unsafe.length; i++) {
          if (marker.indexed.every((p) => unsafe[i + p.$1] == p.$2)) {
            unsafe[i] = 46;
            unsafe[i + 1] = 46;
            unsafe[i + 2] = 47;
          }
        }
        final forged = await File('${root.path}/forged.zip')
            .writeAsBytes(unsafe);
        final blocked = await Directory('${root.path}/blocked').create();
        expect(
          () => SessionZip.extract(forged, blocked),
          throwsFormatException,
        );
        expect(await blocked.list().length, 0);
        expect(
          () => SessionZip.write(File('${root.path}/unsafe.zip'), {
            'session.json': metadata,
            '../escape.wav': media,
          }),
          throwsFormatException,
        );
      } finally {
        await root.delete(recursive: true);
      }
    },
  );
}
