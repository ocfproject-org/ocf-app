// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_reality_check.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/l10n/reality_check_strings.dart';
import 'package:ocf_preview/reminder_schedule.dart';

void main() {
  test('English app text matches delivery text for all built-in checks', () {
    final en = AppLocalizationsEn();
    expect(RealityCheckType.values, hasLength(12));
    for (final check in RealityCheckType.values) {
      expect(realityCheckCopy(en, check), (
        label: check.label,
        prompt: check.instruction,
      ));
    }
  });

  test(
    'draft UI translates built-ins without changing user text or wire data',
    () {
      final custom = CustomRealityCheck(
        id: 'custom_0123456789abcdef0123456789abcdef',
        title: 'Mi nota 🔑',
        prompt: 'Texto próprio: keep this intact.',
      );
      final selection = RealitySelection.withCustom(
        ['pinchNose', custom.id],
        RealityDelivery.together,
        catalog: [custom],
      );
      final wire = selection.localWire;
      for (final (strings, translated) in [
        (AppLocalizationsEs(), 'Tapar la nariz y respirar'),
        (AppLocalizationsPtBr(), 'Tapar o nariz e respirar'),
      ]) {
        expect(
          selectedRealityCheckLabel(strings, selection, 'pinchNose'),
          translated,
        );
        expect(
          selectedRealityCheckLabel(strings, selection, custom.id),
          custom.title,
        );
        expect(
          selectedRealityCheckPreview(strings, selection, [custom.id]),
          custom.prompt,
        );
        expect(
          selectedRealityCheckPreview(strings, selection, selection.ids),
          '$translated • ' + custom.title + ': ' + custom.prompt,
        );
        final flight = realityCheckCopy(strings, RealityCheckType.mentalFlight);
        expect(
          flight.prompt,
          contains(
            strings.localeName == 'es'
                ? 'Nunca saltes de verdad.'
                : 'Nunca pule de verdade.',
          ),
        );
        expect(selection.localWire, wire);
      }
    },
  );
}
