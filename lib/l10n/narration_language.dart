// SPDX-License-Identifier: Apache-2.0
import 'dart:ui';

/// Spoken script and cue language is independent of interface language.
/// Only locales with supported script sources should be explicitly tagged.
Locale? narrationLanguage(String? tag) => switch (tag) {
  'en-US' => const Locale('en', 'US'),
  'es' => const Locale('es'),
  'pt-BR' => const Locale('pt', 'BR'),
  _ => null,
};
