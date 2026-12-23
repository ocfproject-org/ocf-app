// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/morning_cue_picker.dart';

void main() {
  for (final (locale, heading, search, added) in [
    (const Locale('en'), 'Choose a guide cue', 'Search cues', 'Already added'),
    (
      const Locale('es'),
      'Elige una señal de la guía',
      'Buscar señales',
      'Ya añadida',
    ),
    (
      const Locale('pt', 'BR'),
      'Escolha um comando do guia',
      'Buscar comandos',
      'Já adicionado',
    ),
  ]) {
    testWidgets('picker localizes controls and keeps authored cue in $locale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final title = switch (locale.languageCode) {
        'es' => 'Atención (Plus Focus)',
        'pt' => 'Atenção (Plus Focus)',
        _ => 'Original recording',
      };
      final MorningCueChoice choice = (
        title: title,
        text: 'Plus Focus',
        group: 'Attention',
        row: {'kind': 'hplus', 'command': 'hplus-attention-booklet'},
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: const [
            Locale('en'),
            Locale('es'),
            Locale('pt', 'BR'),
          ],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (context, page) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: page!,
          ),
          home: MorningCuePicker(
            load: () async => [choice],
            existing: {'shared:plus-focus'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(heading), findsOneWidget);
      expect(find.text(search), findsOneWidget);
      await tester.tap(
        find.widgetWithText(
          ChoiceChip,
          locale.languageCode == 'en'
              ? 'Original Human Plus'
              : 'Human Plus original',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Plus Focus'), findsOneWidget);
      expect(find.text('$title · Attention · $added'), findsOneWidget);
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Plus Focus'))
            .enabled,
        isFalse,
      );
      final queries = switch (locale.languageCode) {
        'es' => ['Atención', 'Atencion', 'Atención', 'Plus Focus'],
        'pt' => ['Atenção', 'Atencao', 'Atenção', 'Plus Focus'],
        _ => ['Plus Focus'],
      };
      for (final query in queries) {
        await tester.enterText(find.byType(TextField), query);
        await tester.pumpAndSettle();
        final result = find.widgetWithText(ListTile, 'Plus Focus');
        expect(result, findsOneWidget, reason: query);
        expect(tester.widget<ListTile>(result).enabled, isFalse);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
