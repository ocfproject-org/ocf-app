// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/practice_reader.dart';

void main() {
  const cases = [
    (
      Locale('en'),
      'Affirmations',
      'Search affirmations',
      'Add affirmation',
      'New affirmation',
      'Your affirmation',
      'Save affirmation',
      'My Morning',
      'Edit morning routine',
      'Add personal cue',
      'Add affirmations',
      'Choose affirmations',
    ),
    (
      Locale('es'),
      'Afirmaciones',
      'Buscar afirmaciones',
      'Añadir afirmación',
      'Nueva afirmación',
      'Tu afirmación',
      'Guardar afirmación',
      'Mi mañana',
      'Editar rutina de la mañana',
      'Añadir señal personal',
      'Añadir afirmaciones',
      'Elegir afirmaciones',
    ),
    (
      Locale('pt', 'BR'),
      'Afirmações',
      'Buscar afirmações',
      'Adicionar afirmação',
      'Nova afirmação',
      'Sua afirmação',
      'Salvar afirmação',
      'Minha manhã',
      'Editar rotina da manhã',
      'Adicionar comando pessoal',
      'Adicionar afirmações',
      'Escolher afirmações',
    ),
  ];
  const line = 'Exact test wording / ÁÉ';
  for (final c in cases) {
    testWidgets('practice and morning controls follow the selected locale', (
      tester,
    ) async {
      final (
        locale,
        page,
        search,
        add,
        dialog,
        field,
        save,
        morning,
        edit,
        cue,
        addLines,
        chooseLines,
      ) = c;
      Future<void> open(PracticeReaderDestination destination) async {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(destination),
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
              destination: destination,
              loadLibrary: () async => {},
              loadCatalog: () async => (
                categories: {'calm': 'Calm'},
                lines: [
                  {'id': 'public:sample', 'text': line, 'category': 'calm'},
                ],
              ),
              saveAffirmation: ({id, required text, required category}) async {
                expect(text, line);
                expect(category, 'calm');
                return 'custom:saved';
              },
              saveRoutine: (_, _) async {},
              saveRoutineWithAffirmations: (
                _,
                _, {
                affirmationBaseline,
                affirmationDraft,
              }) async {},
              importBackup: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await open(PracticeReaderDestination.affirmations);
      expect(find.text(page), findsWidgets);
      expect(find.text(search), findsOneWidget);
      await tester.tap(find.text(add));
      await tester.pumpAndSettle();
      expect(find.text(dialog), findsOneWidget);
      expect(find.text(field), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, line);
      await tester.tap(find.text(save));
      await tester.pumpAndSettle();
      expect(find.text(dialog), findsNothing);

      await open(PracticeReaderDestination.morning);
      expect(find.text(morning), findsWidgets);
      await tester.tap(find.text(edit));
      await tester.pumpAndSettle();
      expect(find.text(cue), findsOneWidget);
      await tester.tap(find.text(addLines));
      await tester.pumpAndSettle();
      expect(find.text(chooseLines), findsOneWidget);
      expect(find.text(search), findsOneWidget);
      expect(find.text(line), findsOneWidget);
    });
  }
}
