// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/bundled_function_guide_locales.dart';

const _indexPath = 'assets/catalog/documentation-index.json';
const _draftPrefix = 'assets/catalog/function-locales-draft';
const _reviewedPrefix = 'assets/catalog/function-locales-reviewed';

class _TestAssets extends CachingAssetBundle {
  _TestAssets(this.assets);
  final Map<String, List<int>> assets;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage({
        for (final path in assets.keys) path: <Object>[],
      })!;
    }
    return Uint8List.fromList(assets[key]!).buffer.asByteData();
  }
}

void main() {
  final index = File(_indexPath).readAsBytesSync();
  final pinned = jsonDecode(utf8.decode(index)) as Map<String, dynamic>;
  final english = (pinned['functions'] as List).cast<Map<String, dynamic>>();
  final ids = english.map((row) => row['function_id']).toSet();

  test('both contributor drafts cover the exact 59-function revision', () {
    for (final tag in ['es', 'pt-BR']) {
      final draft = jsonDecode(
        File('$_draftPrefix/$tag.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(draft['locale'], tag);
      expect(draft['status'], 'translation-draft');
      expect(draft['source']['sha256'], sha256.convert(index).toString());
      expect(draft['source']['catalog_source_commit'], pinned['source_commit']);
      final rows = (draft['functions'] as List).cast<Map<String, dynamic>>();
      expect(rows, hasLength(59));
      expect(rows.map((row) => row['function_id']).toSet(), ids);
      for (final row in rows) {
        expect(row['title'], isNotEmpty);
        expect(row['description'], isNotEmpty);
      }
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      isNot(contains(_draftPrefix)),
    );
  });

  test(
    'offline loader ignores drafts and stale or mislabeled review packs',
    () async {
      List<int> pack(String tag, {bool stale = false}) => utf8.encode(
        jsonEncode({
          'schema_version': 1,
          'locale': tag,
          'status': 'reviewed',
          'source_locale': 'en-US',
          'source_commit': pinned['source_commit'],
          'source_sha256': stale ? '0' * 64 : sha256.convert(index).toString(),
          'reviewed_by': 'Synthetic test fixture (not a published review)',
          'reviewed_on': '2026-12-07',
          'functions': [
            {
              'function_id': 'OCF-FND-001',
              'title': 'Acceso a la energía',
              'description':
                  'Texto de prueba para comprobar la selección de idioma.',
            },
          ],
        }),
      );
      final result = await loadBundledFunctionGuideLocales(
        _TestAssets({
          _indexPath: index,
          '$_draftPrefix/es.json': pack('es'),
          '$_reviewedPrefix/de.json': pack('ar'),
          '$_reviewedPrefix/es.json': pack('es', stale: true),
          '$_reviewedPrefix/pt-BR.json': pack('pt-BR'),
        }),
      );
      expect(result.availableLocales, ['en-US', 'pt-BR']);
      expect(result.resolve('OCF-FND-001', 'es-MX')?.contentLocale, 'en-US');
      expect(result.resolve('OCF-FND-001', 'pt-BR')?.contentLocale, 'pt-BR');
      expect(
        result.resolve('OCF-FND-001', 'pt-BR')?.guide.cues,
        result.resolve('OCF-FND-001', 'en-US')?.guide.cues,
      );
    },
  );
}
