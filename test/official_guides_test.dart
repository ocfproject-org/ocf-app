// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_guides.dart';

Map<String, Object?> entry() => {
  'function_id': 'OCF-FND-004',
  'href': 'functions/OCF-FND-004/',
  'title': 'Relax',
  'description': 'Relax your body and mind.',
  'primary_category_label': 'Foundations',
  'cues': ['Plus Relax'],
  'search_terms': ['Try it before a session.'],
};

List<int> body(List<Object?> rows) => utf8.encode(
  jsonEncode({
    'schema_version': 1,
    'source_commit': 'a' * 40,
    'functions': rows,
  }),
);

void main() {
  test('Reads website guide text and handles optional fields', () {
    final guides = OfficialGuide.read(body([entry()]));
    final relax = guides['OCF-FND-004']!;
    expect(relax.description, 'Relax your body and mind.');
    expect(relax.category, 'Foundations');
    expect(relax.cues.single, 'Plus Relax');
    expect(relax.examples.single, 'Try it before a session.');
    expect(guides['preparation-learning'], isNull);
  });

  test('Rejects duplicate or mismatched guide identities', () {
    expect(
      () => OfficialGuide.read(body([entry(), entry()])),
      throwsFormatException,
    );
    expect(
      () => OfficialGuide.read(
        body([
          {
            ...entry(),
            'href': 'https://untrusted.invalid/functions/OCF-FND-004/',
          },
        ]),
      ),
      throwsFormatException,
    );
  });

  test('Reads a separate bounded offline guide cache', () async {
    final root = await Directory.systemTemp.createTemp('ocf-guide-cache-');
    try {
      expect(await OfficialTransfer.cachedGuides(root), isEmpty);
      final cache = await Directory('${root.path}/catalog-cache').create();
      final file = await File('${cache.path}/documentation-index.json')
          .writeAsBytes(body([entry()]));
      expect(
        (await OfficialTransfer.cachedGuides(root)).keys.single,
        'OCF-FND-004',
      );
      await file.writeAsString('{incomplete');
      expect(await OfficialTransfer.cachedGuides(root), isEmpty);
      await file.writeAsBytes(List.filled(256 * 1024 + 1, 0));
      expect(await OfficialTransfer.cachedGuides(root), isEmpty);
    } finally {
      await root.delete(recursive: true);
    }
  });

  final path = Platform.environment['OCF_PUBLIC_BROWSE_FIXTURES'];
  test(
    'Current public recording and documentation payloads interoperate',
    () async {
      final recordings = OfficialAudio.browse(
        await File('$path/catalog.json').readAsBytes(),
      );
      final guides = OfficialGuide.read(
        await File('$path/documentation-index.json').readAsBytes(),
      );
      final english = recordings.where((offer) => offer.locale == 'en-US');
      expect(english.length, greaterThan(50));
      expect(english.every((offer) => offer.durationSeconds != null), isTrue);
      expect(
        english
            .where((offer) => !offer.isPreparation)
            .every((offer) => guides[offer.functionId] != null),
        isTrue,
      );
      expect(guides['OCF-FND-004']?.description, isNotEmpty);
    },
    skip: path == null,
  );
}
