// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/practice_reader.dart';

void main() {
  for (final (locale, question, choose, heading, tip) in const [
    (
      Locale('en'),
      'Am I dreaming?',
      'Choose check and reminders',
      'Build the habit',
      'Make odd moments your cue',
    ),
    (
      Locale('es'),
      '¿Estoy soñando?',
      'Elegir una comprobación y recordatorios',
      'Crea el hábito',
      'Usa los momentos extraños como señal',
    ),
    (
      Locale('pt', 'BR'),
      'Estou sonhando?',
      'Escolher uma checagem e lembretes',
      'Crie o hábito',
      'Use momentos estranhos como sinal',
    ),
  ]) {
    testWidgets('native Reality Check guide renders in $locale', (tester) async {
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
          home: PracticeReader(
            destination: PracticeReaderDestination.reality,
            loadLibrary: () async => {},
            loadCatalog: () async => (
              categories: <String, String>{},
              lines: <Map<String, Object?>>[],
            ),
            importBackup: () async {},
            openRealitySettings: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(question), findsOneWidget);
      await tester.ensureVisible(find.text(choose));
      expect(find.text(choose), findsOneWidget);
      await tester.ensureVisible(find.text(heading));
      await tester.tap(find.text(heading));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(tip));
      expect(find.text(tip), findsOneWidget);
      if (locale.languageCode != 'en') {
        expect(find.text('Build the habit'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
