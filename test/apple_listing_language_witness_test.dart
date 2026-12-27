// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/language_store.dart';

import '../packaging/apple/listing-capture/language_witness.dart';

ListingInitialLanguageWitness initial({
  OcfLanguage expected = OcfLanguage.english,
  OcfLanguage persisted = OcfLanguage.english,
  OcfLanguage selected = OcfLanguage.english,
  Locale locale = const Locale('en'),
  bool error = false,
  bool readFailed = false,
}) => ListingInitialLanguageWitness(
  expected: expected,
  persisted: persisted,
  selected: selected,
  locale: locale,
  languageError: error,
  readFailed: readFailed,
);

Map<String, Object?> capture(
  ListingInitialLanguageWitness witness, {
  OcfLanguage persisted = OcfLanguage.english,
  OcfLanguage selected = OcfLanguage.english,
  Locale locale = const Locale('en'),
  Locale route = const Locale('en'),
  bool error = false,
  bool readFailed = false,
  bool warning = false,
  bool modal = false,
  bool settings = false,
  OcfLanguage? settingsSelection,
}) => witness.verifyCapture(
  persisted: persisted,
  selected: selected,
  locale: locale,
  routeLocale: route,
  languageError: error,
  readFailed: readFailed,
  warningVisible: warning,
  modalVisible: modal,
  settingsCapture: settings,
  settingsSelection: settingsSelection,
);

void main() {
  test('all five explicit choices produce exact warning-free evidence', () {
    for (final choice in OcfLanguage.values.where(
      (v) => v != OcfLanguage.device,
    )) {
      final initial = ListingInitialLanguageWitness(
        expected: choice,
        persisted: choice,
        selected: choice,
        locale: choice.locale!,
        languageError: false,
        readFailed: false,
      );
      final proof = initial.verifyCapture(
        persisted: choice,
        selected: choice,
        locale: choice.locale!,
        routeLocale: choice.locale!,
        languageError: false,
        readFailed: false,
        warningVisible: false,
        modalVisible: false,
        settingsCapture: true,
        settingsSelection: choice,
      );
      expect(proof['expected_choice'], choice.name);
      expect(proof['initial_locale'], choice.locale!.toLanguageTag());
      expect(proof['settings_selection'], choice.name);
    }
  });
  test(
    'same English locale via device fallback fails initial explicit witness',
    () {
      expect(() => initial(selected: OcfLanguage.device), throwsStateError);
      expect(() => initial(persisted: OcfLanguage.device), throwsStateError);
      expect(() => initial(error: true), throwsStateError);
      expect(() => initial(readFailed: true), throwsStateError);
      expect(() => initial(locale: const Locale('es')), throwsStateError);
      expect(
        () => initial(
          expected: OcfLanguage.device,
          persisted: OcfLanguage.device,
          selected: OcfLanguage.device,
        ),
        throwsStateError,
      );
    },
  );
  test(
    'same English locale and fallback after initial proof still fails capture',
    () {
      final witness = initial();
      expect(
        () => capture(witness, selected: OcfLanguage.device),
        throwsStateError,
      );
      expect(
        () => capture(witness, persisted: OcfLanguage.device),
        throwsStateError,
      );
      expect(() => capture(witness, error: true), throwsStateError);
      expect(() => capture(witness, readFailed: true), throwsStateError);
      expect(() => capture(witness, warning: true), throwsStateError);
      expect(() => capture(witness, modal: true), throwsStateError);
      expect(
        () => capture(witness, route: const Locale('es')),
        throwsStateError,
      );
      expect(
        () => capture(witness, locale: const Locale('es')),
        throwsStateError,
      );
    },
  );
  test(
    'Settings explicitly compares the visible dropdown and requires its enum',
    () {
      final witness = initial();
      expect(() => capture(witness, settings: true), throwsStateError);
      expect(
        () => capture(
          witness,
          settings: true,
          settingsSelection: OcfLanguage.device,
        ),
        throwsStateError,
      );
      expect(
        () => capture(witness, settingsSelection: OcfLanguage.english),
        throwsStateError,
      );
      expect(
        capture(
          witness,
          settings: true,
          settingsSelection: OcfLanguage.english,
        )['settings_selection'],
        'english',
      );
      expect(capture(witness)['settings_selection'], isNull);
    },
  );
}
