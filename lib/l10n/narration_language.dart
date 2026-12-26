// SPDX-License-Identifier: Apache-2.0
import 'dart:ui';

/// Spoken script/source language is independent of interface language.
/// Only explicitly supported source identities receive a language tag.
Locale? narrationLanguage(String? tag) => switch (tag) {
  'en-US' => const Locale('en', 'US'),
  'es' => const Locale('es'),
  'pt-BR' => const Locale('pt', 'BR'),
  'fr' => const Locale('fr'),
  'zh-Hans' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  _ => null,
};
