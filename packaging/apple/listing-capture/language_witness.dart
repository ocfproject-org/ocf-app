// SPDX-License-Identifier: Apache-2.0
// Credential-free listing review guard only. Never changes the app's language.
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/language_store.dart';

/// A route locale alone is insufficient: Follow device can resolve to English
/// even when loading an explicit stored English choice timed out.
class ListingInitialLanguageWitness {
  ListingInitialLanguageWitness({
    required this.expected,
    required this.persisted,
    required this.selected,
    required this.locale,
    required this.languageError,
    required this.readFailed,
  }) {
    _checkExplicit(
      expected,
      persisted,
      selected,
      locale,
      languageError,
      readFailed,
    );
  }

  final OcfLanguage expected, persisted, selected;
  final Locale locale;
  final bool languageError, readFailed;

  static void _checkExplicit(
    OcfLanguage expected,
    OcfLanguage persisted,
    OcfLanguage selected,
    Locale locale,
    bool error,
    bool readFailed,
  ) {
    if (expected == OcfLanguage.device ||
        persisted != expected ||
        selected != expected ||
        locale != expected.locale ||
        error ||
        readFailed) {
      throw StateError(
        'Listing explicit language witness failed: expected '
        '${expected.name}, persisted ${persisted.name}, selected ${selected.name}, '
        'locale ${locale.toLanguageTag()}, languageError=$error, readFailed=$readFailed',
      );
    }
  }

  /// Recheck the real persisted choice, underlying ListeningPage state, current
  /// route locale and absence of warning/modal at each native capture handshake.
  Map<String, Object?> verifyCapture({
    required OcfLanguage persisted,
    required OcfLanguage selected,
    required Locale locale,
    required Locale routeLocale,
    required bool languageError,
    required bool readFailed,
    required bool warningVisible,
    required bool modalVisible,
    required bool settingsCapture,
    OcfLanguage? settingsSelection,
  }) {
    _checkExplicit(
      expected,
      persisted,
      selected,
      locale,
      languageError,
      readFailed,
    );
    if (routeLocale != expected.locale ||
        warningVisible ||
        modalVisible ||
        (settingsCapture
            ? settingsSelection != expected
            : settingsSelection != null)) {
      throw StateError(
        'Listing route language/status witness failed: route '
        '${routeLocale.toLanguageTag()}, warning=$warningVisible, modal=$modalVisible, '
        'settings choice=${settingsSelection?.name}',
      );
    }
    return {
      'expected_choice': expected.name,
      'initial_persisted_choice': this.persisted.name,
      'initial_selected_choice': this.selected.name,
      'initial_locale': this.locale.toLanguageTag(),
      'initial_language_error': this.languageError,
      'initial_language_read_failed': this.readFailed,
      'persisted_choice': persisted.name,
      'selected_choice': selected.name,
      'observed_locale': locale.toLanguageTag(),
      'route_locale': routeLocale.toLanguageTag(),
      'language_error': languageError,
      'language_read_failed': readFailed,
      'language_warning_visible': warningVisible,
      'modal_visible': modalVisible,
      'settings_selection': settingsSelection?.name,
    };
  }
}
