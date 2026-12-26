// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/foundation.dart';

/// Do not enable before the legal/contact/provider review, translated
/// copy and matching public HTTPS route are admitted for the exact release.
const appleLegalPagesApproved = false;

bool usesAppleLegalPages(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

String appleLegalLocale(String locale) => switch (locale.replaceAll('_', '-')) {
  'es' => 'es',
  'pt-BR' => 'pt-BR',
  'fr' => 'fr',
  _ => 'en',
};

String applePrivacyTitle(String locale) => switch (appleLegalLocale(locale)) {
  'en' => 'Apple app privacy policy',
  'es' => 'Política de privacidad de la app para Apple',
  'pt-BR' => 'Política de privacidade do app para Apple',
  'fr' => 'Politique de confidentialité de l’app Apple',
  _ => 'Apple app privacy policy',
};

String appleSupportTitle(String locale) => switch (appleLegalLocale(locale)) {
  'en' => 'Apple app support',
  'es' => 'Ayuda de la app para Apple',
  'pt-BR' => 'Suporte do app para Apple',
  'fr' => 'Assistance de l’app Apple',
  _ => 'Apple app support',
};

String appleLegalPending(String locale) => switch (appleLegalLocale(locale)) {
  'en' =>
    'The Apple app privacy policy is under review. It is not published yet.',
  'es' => 'La política de privacidad de la app para Apple está en revisión. Todavía no se ha publicado.',
  'pt-BR' => 'A política de privacidade do app para Apple está em revisão. Ainda não foi publicada.',
  'fr' => 'La politique de confidentialité de l’app Apple est en cours de révision. Elle n’est pas encore publiée.',
  _ => 'The Apple app privacy policy is under review. It is not published yet.',
};

String appleLegalAsset(String locale, {required bool support}) {
  final language = appleLegalLocale(locale);
  final suffix = language == 'en' ? '' : '-$language';
  final kind = support ? 'support' : 'privacy';
  return 'assets/legal/apple-$kind$suffix.md';
}

String appleLegalUrl(String locale, {required bool support}) {
  final language = appleLegalLocale(locale);
  final prefix = language == 'en' ? '' : '${language.toLowerCase()}/';
  final kind = support ? 'support' : 'privacy';
  return 'https://ocfproject.org/${prefix}apple-$kind/';
}
