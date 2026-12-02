// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';

void main() {
  test(
    'verifies exact artwork identity, ignores lookalikes and rejects tampering',
    () {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
      );
      final provenance = {
        'master_sha256': 'c' * 64,
        'source_manifest_sha256': 'e' * 64,
      };
      final cover = {
        'format': 'png',
        'provenance': provenance,
        'remote_filename': 'true-cover.png',
        'sha256': sha256.convert(png).toString(),
        'size_bytes': png.length,
      };
      final recording = {
        'asset_id': 'asset-${'a' * 64}',
        'format': 'mp3',
        'remote_filename': 'audio.mp3',
        'sha256': 'b' * 64,
        'size_bytes': 100,
        'provenance': provenance,
        'session': {
          'title': 'Comfort',
          'function_id': officialDemoFunction,
          'kind': 'function',
          'locale': 'en-US',
          'edition': '0.3.0',
          'voice_name': 'Test voice',
        },
      };
      final fake = {
        ...cover,
        'remote_filename': 'audio.png',
        'provenance': {...provenance, 'source_manifest_sha256': 'f' * 64},
      };

      (OfficialAudio, List<int>) input(List<Object> candidates) {
        final bytes = utf8.encode(
          jsonEncode({
            'schema_version': 1,
            'repository': 'ocfproject-org/open-consciousness-functions-audio',
            'tag': 'audio-0.3.0',
            'source_commit': 'd' * 40,
            'edition': '0.3.0',
            'assets': [recording, ...candidates],
          }),
        );
        return (
          OfficialAudio.fromJson({
            'assetId': recording['asset_id'],
            'title': 'Comfort',
            'functionId': officialDemoFunction,
            'tag': 'audio-0.3.0',
            'edition': '0.3.0',
            'locale': 'en-US',
            'voice': 'Test voice',
            'sha256': recording['sha256'],
            'bytes': recording['size_bytes'],
            'filename': recording['remote_filename'],
            'sourceCommit': 'd' * 40,
            'manifestSha256': sha256.convert(bytes).toString(),
          }),
          bytes,
        );
      }

      final (asset, manifest) = input([fake, cover]);
      final art = asset.artworkFromManifest(manifest)!;
      expect(art.url.pathSegments.last, 'true-cover.png');
      expect(art.verifiedPng(png), png);
      expect(() => art.verifiedPng([...png]..[40] ^= 1), throwsFormatException);
      expect(
        () => asset.artworkFromManifest([...manifest, 32]),
        throwsFormatException,
      );
      final unsafe = {...cover, 'remote_filename': '../other.png'};
      final oversized = {...cover, 'size_bytes': 3 * 1024 * 1024};
      for (final candidates in <List<Object>>[
        [fake],
        [cover, cover],
        [unsafe],
        [oversized],
      ]) {
        final (asset, bytes) = input(candidates);
        expect(asset.artworkFromManifest(bytes), isNull);
      }
    },
  );

  final fixtures = Platform.environment['OCF_ARTWORK_FIXTURES'];
  test(
    'all catalog recordings resolve to the matching published artwork',
    () {
      final root = fixtures!;
      final catalog = OfficialAudio.browse(
        File('$root/catalog.json').readAsBytesSync(),
      );
      final manifests = <String, List<int>>{};
      final artByEdition = <String, Set<String>>{};
      for (final entry in catalog) {
        final bytes = manifests.putIfAbsent(
          entry.tag,
          () => File('$root/${entry.tag}.json').readAsBytesSync(),
        );
        final art = entry.artworkFromManifest(bytes);
        expect(art, isNotNull, reason: '${entry.edition}: ${entry.title}');
        artByEdition
            .putIfAbsent(entry.edition, () => {})
            .add(art!.url.toString());
      }
      expect(catalog.length, 178);
      expect(artByEdition.map((key, value) => MapEntry(key, value.length)), {
        '0.3.0': 60,
        '0.2.0': 59,
        '0.1.0': 59,
      });
    },
    skip: fixtures == null
        ? 'Set OCF_ARTWORK_FIXTURES to public release fixtures.'
        : false,
  );
}
