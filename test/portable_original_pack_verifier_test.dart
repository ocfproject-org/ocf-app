// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/portable_original_pack_verifier.dart';

String fixture({String? changeAt, String? replacement}) {
  final entries = <String>[
    for (var i = 0; i < originalPresetCount; i++)
      '${'a' * 64} Milkdrop-Original/fixture-$i.milk',
    for (var i = 0; i < originalTextureCount; i++)
      '${'b' * 64} textures/fixture-$i.png',
  ];
  if (changeAt != null) {
    final index = entries.indexWhere((s) => s.endsWith(' $changeAt'));
    entries[index] = replacement!;
  }
  return '$originalArchiveIdentity\n${entries.join('\n')}\n';
}

void main() {
  test('structural canonical digest is stable across ordering and CRLF, not admission', () {
    final original = fixture();
    final lines = original.trimRight().split('\n');
    final reordered =
        '${lines.first}\r\n${lines.skip(1).toList().reversed.join('\r\n')}\r\n';
    expect(
      canonicalOriginalManifestDigest(original),
      canonicalOriginalManifestDigest(reordered),
    );
    expect(
      canonicalOriginalManifestDigest(original),
      isNot(pinnedOriginalManifestSha256),
    );
  });
  test('strict all-file counts, archive identity and no Windows/case/path collisions', () {
    final original = fixture();
    expect(
      () => canonicalOriginalManifestDigest(
        original.replaceFirst(originalArchiveIdentity, 'fake'),
      ),
      throwsFormatException,
    );
    expect(
      () => canonicalOriginalManifestDigest(
        original.replaceFirst(
          '${'a' * 64} Milkdrop-Original/fixture-0.milk\n',
          '',
        ),
      ),
      throwsFormatException,
    );
    for (final invalid in [
      '../escape.milk',
      'C:\\file.milk',
      'CON.milk',
      'aux.txt.milk',
      'file.milk:stream',
      'bad?.milk',
      'file.milk ',
      'a/b.milk',
      'é.milk',
      'FIXTURE-1.MILK',
    ]) {
      expect(
        () => canonicalOriginalManifestDigest(
          fixture(
            changeAt: 'Milkdrop-Original/fixture-0.milk',
            replacement: '${'a' * 64} Milkdrop-Original/$invalid',
          ),
        ),
        throwsFormatException,
        reason: invalid,
      );
    }
    expect(
      () => canonicalOriginalManifestDigest(
        fixture(
          changeAt: 'Milkdrop-Original/fixture-0.milk',
          replacement: '${'G' * 64} Milkdrop-Original/fixture-0.milk',
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => canonicalOriginalManifestDigest(
        fixture(
          changeAt: 'Milkdrop-Original/fixture-0.milk',
          replacement: '${'a' * 64} textures/extra.png',
        ),
      ),
      throwsFormatException,
    );
  });
  test(
    'a structurally valid invented manifest cannot return a verified catalog',
    () async {
      final temp = await Directory.systemTemp.createTemp('ocf-pack-fixture-');
      addTearDown(() => temp.delete(recursive: true));
      final active = Directory(
        '${temp.path}${Platform.pathSeparator}.milkdrop-active-v1',
      );
      await active.create();
      await Directory(
        '${active.path}${Platform.pathSeparator}Milkdrop-Original',
      ).create();
      await Directory('${active.path}${Platform.pathSeparator}textures')
          .create();
      final manifest = File('${active.path}${Platform.pathSeparator}manifest');
      await manifest.writeAsString(fixture());
      await expectLater(
        verifyPortableOriginalPack(temp),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('exact pinned'),
          ),
        ),
      );
      // No bytes were acquired/extracted and no source cache changed.
      expect(await manifest.readAsString(), fixture());
      final extra = File('${active.path}${Platform.pathSeparator}extra');
      await extra.writeAsString('unrecognized');
      await expectLater(
        verifyPortableOriginalPack(temp),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Unexpected'),
          ),
        ),
      );
      expect(await extra.readAsString(), 'unrecognized');
    },
  );
}
