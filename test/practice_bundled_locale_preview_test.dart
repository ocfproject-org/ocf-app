// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_reader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final preview =
      Platform.environment['OCF_VERIFY_PRIVATE_AFFIRMATION_BUNDLE'] == '1';
  test(
    'private bundle includes the exact affirmation assets at runtime paths',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets();
      const paths = [
        'assets/practice/affirmations-es.json',
        'assets/practice/affirmations-pt-BR.json',
      ];
      for (final path in paths) {
        expect(assets.contains(path), preview);
      }
      if (!preview) return;
      final en = await loadPracticeCatalog();
      for (final (locale, id, text, path) in [
        (
          const Locale('es', 'MX'),
          'public:p-a2a3910c16a75dee57f4',
          'Soy la pareja perfecta para mi pareja perfecta.',
          paths[0],
        ),
        (
          const Locale('pt', 'BR'),
          'public:p-da4203cc3963c907b426',
          'Minha carreira perfeita está chegando até mim agora.',
          paths[1],
        ),
      ]) {
        final catalog = await loadPracticeCatalog(locale: locale);
        expect(
          catalog.lines.map((row) => row['id']),
          en.lines.map((row) => row['id']),
        );
        expect(
          catalog.lines.singleWhere((row) => row['id'] == id)['text'],
          text,
        );
        final archived = catalog.lines.firstWhere(
          (row) => row['archived'] == true,
        );
        final library = <String, Object?>{
          'favorites': [id, archived['id'], 'local:synthetic'],
          'custom': [
            {
              'id': 'local:synthetic',
              'category': 'calm',
              'text': 'My own words: á / ç',
            },
          ],
        };
        expect(
          morningAffirmationScript(library, catalog),
          "$text\n\n${archived['text']}\n\nMy own words: á / ç",
        );
        expect((await rootBundle.load(path)).lengthInBytes, greaterThan(10000));
      }
      expect(
        (await loadPracticeCatalog(locale: const Locale('pt', 'PT'))).lines,
        en.lines,
      );
    },
  );
}
