// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/function_text_preview.dart';

const _ids = {'OCF-CMD-BOD-010-PRIMARY', 'OCF-CMD-BOD-010-FOOD-LESS'};

List<int> _fixture(String locale) =>
    File('test/fixtures/text_preview/nutricia-$locale.json').readAsBytesSync();

FunctionTextPreview _read(
  List<int> bytes, {
  String locale = 'es',
  String? sha,
}) => FunctionTextPreview.read(
  bytes,
  expectedLocale: locale,
  expectedFunctionId: 'OCF-BOD-010',
  expectedPayloadSha256: sha ?? sha256.convert(bytes).toString(),
  expectedCommandIds: _ids,
);

void main() {
  for (final locale in ['es', 'pt-BR']) {
    test('reads actual provisional Nutricia source in $locale', () {
      final preview = _read(_fixture(locale), locale: locale);
      expect(preview.locale, locale);
      expect(preview.cues.map((cue) => cue.id), _ids.toList());
      expect(
        preview.cues.last.spoken,
        startsWith(locale == 'es' ? 'Activa' : 'Ative'),
      );
      expect(preview.sections.map((s) => s.role), [
        'opener',
        'function-body',
        'closer',
      ]);
      expect(preview.sections.map((s) => s.repetitions), [1, 4, 1]);
    });
  }
  test('locale mismatch and payload mismatch fail closed', () {
    final bytes = _fixture('es');
    expect(() => _read(bytes, locale: 'pt-BR'), throwsFormatException);
    expect(
      () => _read(bytes, sha: sha256.convert(_fixture('pt-BR')).toString()),
      throwsFormatException,
    );
  });

  test('preview cannot advertise audio, ship a timeline or lose a mode', () {
    final bytes = _fixture('es');
    Map<String, dynamic> data() =>
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    for (final changed in [
      data()..['official_audio_available'] = true,
      data()..['production_authorized'] = true,
      data()..['timeline'] = <Object?>[],
      data()..['guide']['commands'].removeLast(),
    ]) {
      expect(
        () => _read(utf8.encode(jsonEncode(changed))),
        throwsFormatException,
      );
    }
  });
}
