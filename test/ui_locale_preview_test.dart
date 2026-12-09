// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../lib/l10n/language_store.dart';
import '../lib/l10n/ui_locale_preview.dart';

void main() {
  test('draft UI accepts only explicit exact debug/profile locale tags', () {
    OcfUiLocalePreview? select(String tag) => OcfUiLocalePreview.resolve(
      release: false,
      provisional: true,
      requested: tag,
    );

    expect(select('es')?.locale, const Locale('es'));
    expect(select('pt-BR')?.locale, const Locale('pt', 'BR'));
    for (final tag in ['', 'en', 'es-MX', 'pt', 'pt-PT', 'pt_BR', 'PT-br']) {
      expect(select(tag), isNull, reason: tag);
    }
  });

  test('release and unflagged apps cannot opt into draft UI languages', () {
    for (final tag in ['es', 'pt-BR']) {
      expect(
        OcfUiLocalePreview.resolve(
          release: true,
          provisional: true,
          requested: tag,
        ),
        isNull,
      );
      expect(
        OcfUiLocalePreview.resolve(
          release: false,
          provisional: false,
          requested: tag,
        ),
        isNull,
      );
    }
    expect(OcfLanguage.supportedLocales, [const Locale('en')]);
  });
}
