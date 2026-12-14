// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_reader.dart';

final class _PreviewBundle extends CachingAssetBundle {
  _PreviewBundle(this.files);
  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    if (!files.containsKey(key)) throw FormatException('Unexpected asset.');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(files[key]!)));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const englishAsset = 'assets/practice/affirmations.json';
  const esAsset = 'assets/practice/affirmations-es.json';
  const brAsset = 'assets/practice/affirmations-pt-BR.json';

  test(
    'unsupported Portugal locale uses the unchanged English catalog',
    () async {
      final canonical = await rootBundle.loadString(englishAsset);
      final catalog = await loadPracticeCatalog(
        locale: const Locale('pt', 'PT'),
        bundle: _PreviewBundle({englishAsset: canonical}),
      );
      expect(catalog, isNotNull);
      expect(catalog.lines, (await loadPracticeCatalog()).lines);
    },
  );

  test('same IDs with an obsolete source receipt fail closed', () async {
    final canonical = await rootBundle.loadString(englishAsset);
    final bundle = _PreviewBundle({
      englishAsset: canonical,
      esAsset: jsonEncode({
        'schema': 1,
        'locale': 'es',
        'sourceSha256': 'obsolete',
        'entries': {
          for (final row in (await loadPracticeCatalog()).lines)
            row['id']: 'Texto',
        },
      }),
    });
    await expectLater(
      loadPracticeCatalog(locale: const Locale('es'), bundle: bundle),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          'Affirmation translation source has changed.',
        ),
      ),
    );
  });

  final directory = Platform.environment['OCF_AFFIRMATION_DRAFT_FIXTURES'];
  test(
    'both full locale packs feed the same offline My Morning reading path',
    () async {
      final canonical = await rootBundle.loadString(englishAsset);
      final bundle = _PreviewBundle({
        englishAsset: canonical,
        esAsset: await File('$directory/packed-es.json').readAsString(),
        brAsset: await File('$directory/packed-pt-BR.json').readAsString(),
      });
      final en = await loadPracticeCatalog(
        locale: const Locale('en'),
        bundle: bundle,
      );
      final es = await loadPracticeCatalog(
        locale: const Locale('es', 'MX'),
        bundle: bundle,
      );
      final br = await loadPracticeCatalog(
        locale: const Locale('pt', 'BR'),
        bundle: bundle,
      );
      for (final catalog in [es, br]) {
        expect(catalog.lines, hasLength(779));
        expect(
          catalog.lines.map((row) => row['id']),
          en.lines.map((row) => row['id']),
        );
        expect(catalog.lines.first['text'], isNot(en.lines.first['text']));
        final library = <String, Object?>{
          'favorites': [catalog.lines.first['id'], 'local:custom'],
          'custom': [
            {'id': 'local:custom', 'category': 'calm', 'text': 'My own words'},
          ],
        };
        expect(
          morningAffirmationScript(library, catalog),
          "${catalog.lines.first['text']}\n\nMy own words",
        );
      }
    },
    skip: directory == null ? 'Supply both verified draft assets.' : false,
  );
}
