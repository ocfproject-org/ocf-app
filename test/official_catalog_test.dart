// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';

void main() {
  test('Multiple functions and Preparation Learning browse; alpha.8 cache survives', () async {
    const repo =
        'https://github.com/ocfproject-org/open-consciousness-functions-audio';
    const tag = 'audio-0.3.0';
    Map<String, Object> session(String title, String letter) {
      final name = '$letter.mp3';
      return {
        'title': title,
        'edition': '0.3.0',
        'locale': 'en-US',
        'voice_name': 'Voice',
        'assets': [
          {
            'asset_id': 'asset-${letter * 64}',
            'format': 'mp3',
            'sha256': 'd' * 64,
            'size_bytes': 10,
            'filename': name,
            'download_url': '$repo/releases/download/$tag/$name',
          },
        ],
      };
    }

    final catalog = {
      'schema_version': 3,
      'distribution_repository': repo,
      'releases': [
        {
          'tag': tag,
          'channel': 'stable',
          'version': '0.3.0',
          'source_ocf_commit': 'a' * 40,
          'publication_manifest_sha256': 'e' * 64,
          'functions': [
            {
              'function_id': 'OCF-BOD-003',
              'sessions': [session('Comfort', 'a')],
            },
            {
              'function_id': 'OCF-FND-004',
              'sessions': [session('Relax', 'b')],
            },
          ],
          'preparations': [
            {
              'session_kind': 'preparation-learning',
              'sessions': [session('Preparation Learning', 'c')],
            },
          ],
        },
        {'tag': 'private-draft', 'channel': 'draft'},
      ],
    };
    final items = OfficialAudio.browse(utf8.encode(jsonEncode(catalog)));
    expect(items.map((item) => item.title), [
      'Comfort',
      'Relax',
      'Preparation Learning',
    ]);
    expect(items.last.isPreparation, isTrue);
    final root = await Directory.systemTemp.createTemp('ocf-catalog-test-');
    try {
      final folder = await Directory('${root.path}/catalog-cache').create();
      await File('${folder.path}/offer.json')
          .writeAsString(jsonEncode(items.first.toJson()));
      final fetched = await OfficialTransfer.cachedCatalog(root);
      expect(fetched.single.assetId, items.first.assetId);
      await File('${folder.path}/catalog.json')
          .writeAsString(jsonEncode(catalog));
      expect((await OfficialTransfer.cachedCatalog(root)).length, 3);
    } finally {
      await root.delete(recursive: true);
    }
  });
}
