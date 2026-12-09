// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Temporary, process-only QA overlay. It cannot become a production language
/// choice or write the user's language preference.
enum OcfUiLocalePreview {
  spanish(Locale('es'), 'BORRADOR'),
  brazilianPortuguese(Locale('pt', 'BR'), 'RASCUNHO');

  const OcfUiLocalePreview(this.locale, this.banner);
  final Locale locale;
  final String banner;

  static final current = resolve(
    release: kReleaseMode,
    provisional: const bool.fromEnvironment('OCF_PROVISIONAL_TEXT_PREVIEW'),
    requested: const String.fromEnvironment('OCF_UI_LOCALE_PREVIEW'),
  );

  static OcfUiLocalePreview? resolve({
    required bool release,
    required bool provisional,
    required String requested,
  }) {
    if (release || !provisional) return null;
    return switch (requested) {
      'es' => spanish,
      'pt-BR' => brazilianPortuguese,
      _ => null,
    };
  }
}
