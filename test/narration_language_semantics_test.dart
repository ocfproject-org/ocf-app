// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' show LocaleStringAttribute;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/narration_language.dart';
import 'package:ocf_preview/official_function_guide.dart';

void main() {
  test('only exact admitted source identities carry a language', () {
    expect(narrationLanguage('en-US'), const Locale('en', 'US'));
    expect(narrationLanguage('es'), const Locale('es'));
    expect(narrationLanguage('pt-BR'), const Locale('pt', 'BR'));
    expect(narrationLanguage('fr'), const Locale('fr'));
    for (final tag in [null, 'en', 'es-MX', 'pt-PT', 'fr-CA', '', 'invalid']) {
      expect(narrationLanguage(tag), isNull);
    }
  });

  for (final locale in const [
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    testWidgets('actual English fallback guide tags source, not $locale UI', (
      tester,
    ) async {

      await tester.binding.setSurfaceSize(const Size(600, 920));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final raw = File('assets/catalog/function-guides.json').readAsStringSync();
      final guides = OfficialFunctionGuides.read(raw);
      final guide = guides.guides['OCF-FND-001']!;
      final command = guide.commands.first;
      final copy = await AppLocalizations.delegate.load(locale);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: [const Locale('en'), locale],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: OfficialFunctionGuidePage(
            content: guides,
            id: 'OCF-FND-001',
            preparationId: 'OCF-FND-000',
            hasRecording: const {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> checkSource(String text) async {
        final target = find.text(text);
        if (target.hitTestable().evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 160);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        final label = tester.getSemantics(target).getSemanticsData().attributedLabel;
        expect(label.attributes.whereType<LocaleStringAttribute>().any(
          (attribute) => attribute.locale == const Locale('en', 'US') &&
            label.string.substring(attribute.range.start, attribute.range.end) == text,
        ), isTrue, reason: 'exact canonical English source text');
      }

      await checkSource(guide.title);
      await checkSource(guide.description);
      expect(tester.widget<Text>(find.text(copy.guideEnglishOnly)).locale, isNull);
      expect(tester.widget<Text>(find.text(copy.guideHowTo)).locale, isNull);
      await checkSource(command.cue);
      if (command.usage.isNotEmpty) await checkSource(command.usage);
      if (command.explanation.isNotEmpty) await checkSource(command.explanation);
      if (command.steps.isNotEmpty) await checkSource('1. ${command.steps.first}');
      expect(find.byType(SelectionArea), findsOneWidget);
    });
  }
}
