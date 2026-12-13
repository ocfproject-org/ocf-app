// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/recording.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

Widget _host(Locale locale, Widget home) => MaterialApp(
  locale: locale,
  supportedLocales: _locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: const TextScaler.linear(2)),
    child: child!,
  ),
  home: home,
);

void main() {
  for (final (locale, heading, hint, empty) in const [
    (
      Locale('en'),
      'Choose a function',
      'Search functions',
      'No matching functions',
    ),
    (
      Locale('es'),
      'Elegir una función',
      'Buscar funciones',
      'No hay funciones que coincidan',
    ),
    (
      Locale('pt', 'BR'),
      'Escolher uma função',
      'Buscar funções',
      'Nenhuma função encontrada',
    ),
  ]) {
    testWidgets(
      'chooser displays $locale chrome and returns original identity',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 620));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final catalog = PersonalFunctionCatalog.decode(
          File('assets/personal/en-US.json').readAsStringSync(),
        );
        final original = catalog.functions.singleWhere(
          (f) => f.id == 'OCF-EXP-007',
        );
        PersonalFunctionPlan? selected;
        await tester.pumpWidget(
          _host(
            locale,
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    selected = await Navigator.of(context)
                        .push<PersonalFunctionPlan>(
                          MaterialPageRoute(
                            builder: (_) => PersonalFunctionPicker(
                              functions: catalog.functions,
                              selectedId: 'OCF-BOD-003',
                            ),
                          ),
                        );
                  },
                  child: const Text('Go'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Go'));
        await tester.pumpAndSettle();
        expect(find.text(heading), findsOneWidget);
        expect(find.text(hint), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'missing-id');
        await tester.pumpAndSettle();
        expect(find.text(empty), findsOneWidget);
        await tester.enterText(find.byType(TextField), ' ocf-exp-007 ');
        await tester.pumpAndSettle();
        await tester.tap(find.text(original.title));
        await tester.pumpAndSettle();
        expect(selected, same(original));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'English normal setup hands the exact edited script and identity to the recorder without recording',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-personal-locale-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final catalog = PersonalFunctionCatalog.decode(
        File('assets/personal/en-US.json').readAsStringSync(),
      );
      final starter = catalog.functions.singleWhere(
        (f) => f.id == 'OCF-BOD-003',
      );
      final prompt = catalog.prompts[starter.slots['opener']]!;
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _host(
            const Locale('en'),
            PersonalFunctionPage(library: ManagedLibrary(root), engine: engine),
          ),
        );
        for (
          var n = 0;
          n < 80 && find.text('Function template').evaluate().isEmpty;
          n++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
        expect(find.text('Personal Function'), findsOneWidget);
        expect(find.text('Function template'), findsOneWidget);
        final name = find.widgetWithText(TextField, 'Session name');
        await tester.scrollUntilVisible(
          name,
          88,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          tester.widget<TextField>(name).controller!.text,
          'My ${starter.title}',
        );
        final opener = find.widgetWithText(ListTile, 'Function opener');
        await _reveal(tester, opener);
        await tester.tap(opener);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          prompt.text,
        );
        const edited = 'Synthetic wording Ω — preserve exact UTF-8.';
        await tester.enterText(find.byType(TextField), edited);
        tester.testTextInput.hide();
        final record = find.widgetWithText(FilledButton, 'Open recorder');
        await _reveal(tester, record);
        await tester.tap(record);
        await tester.pumpAndSettle();
        final next = tester.widget<RecordingPage>(find.byType(RecordingPage));
        expect(next.guided!.name, '${starter.title}: Function opener');
        expect(next.guided!.wording, edited);
        expect(next.guided!.prompt, prompt.identity(edited));
        expect(find.text(edited), findsOneWidget);
        expect(root.listSync(), isEmpty);
        expect(tester.takeException(), isNull);
      });
    },
    skip: Platform.environment['OCF_TEST_PERSONAL_ASSEMBLY_LOCALES'] != '1',
  );
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  for (var n = 0; n < 30 && target.hitTestable().evaluate().isEmpty; n++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -125));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}
