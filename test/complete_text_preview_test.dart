// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/complete_text_preview.dart';

void main() {
  final bytes = File(nativeScriptPreviewAsset).readAsBytesSync();

  test('pinned native-order Spanish text has all 43 paragraphs', () {
    final complete = CompleteTextPreview.read(
      bytes,
      expectedDigest: nativeScriptPreviewDigest,
    );
    expect(complete.paragraphs, hasLength(43));
    expect(
      complete.paragraphs.any(
        (text) => text.contains('Activa el modo de menor retención'),
      ),
      isTrue,
    );
    expect(
      complete.paragraphs.any(
        (text) => text.contains('Activa el cierre del acceso a Once'),
      ),
      isTrue,
    );
    expect(
      complete.paragraphs.every((text) => !text.contains('Plus Eleven')),
      isTrue,
    );
  });

  test('rejects altered payload even before parsing', () {
    expect(
      () => CompleteTextPreview.read([
        ...bytes,
        32,
      ], expectedDigest: nativeScriptPreviewDigest),
      throwsFormatException,
    );
  });

  test('template, locale, and text-only flags cannot be substituted', () {
    for (final change in <String, Object>{
      'locale': 'pt-BR',
      'official_audio_available': true,
      'template': {
        'id': 'OCF-TPL-SESSION-HPLUS-LOCKED-007',
        'version': '7.0.0',
        'revision': 'OCF-SHARED-SESSION-003',
      },
    }.entries) {
      final body = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      body[change.key] = change.value;
      final updated = utf8.encode(jsonEncode(body));
      expect(
        () => CompleteTextPreview.read(
          updated,
          expectedDigest: sha256.convert(updated).toString(),
        ),
        throwsFormatException,
      );
    }
  });
}
