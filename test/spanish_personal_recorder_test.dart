// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_function_page.dart';

void main() {
  test('preview entry uses a separate opt-in switch', () {
    expect(
      spanishPersonalRecordingPreview,
      const bool.fromEnvironment('OCF_SPANISH_PERSONAL_RECORDING_PREVIEW'),
    );
  });

  testWidgets('Spanish recorder setup opens the exact prompt with 200% text', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('ocf-spanish-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final engine = NativeEngine(independent: true);
    addTearDown(engine.dispose);
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: PersonalFunctionPage(
            library: ManagedLibrary(root),
            engine: engine,
            spanishDraft: true,
          ),
        ),
      );
      final title = find.text('0 of 40 required takes ready');
      for (var i = 0; i < 50 && title.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 20));
        await tester.drag(find.byType(ListView).first, const Offset(0, -220));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(title, findsOneWidget);
    });
    expect(find.text('Ending'), findsNothing);
    expect(find.text('Use a premixed preparation instead'), findsNothing);
    final body = find.text('Function body');
    await tester.scrollUntilVisible(body, 120);
    await tester.ensureVisible(body);
    await tester.pumpAndSettle();
    await tester.tap(body);
    await tester.pumpAndSettle();
    final words = tester.widget<TextField>(find.byType(TextField));
    expect(words.controller!.text, contains('Activa'));
    expect(words.controller!.text, isNot(contains('PLUS FOOD LESS')));
    expect(tester.takeException(), isNull);
  }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');

  testWidgets(
    'Brazilian Portuguese recorder setup opens the exact prompt with 200% text',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-pt-br-test-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: PersonalFunctionPage(
              library: ManagedLibrary(root),
              engine: engine,
              ptBrDraft: true,
            ),
          ),
        );
        final title = find.text('0 of 40 required takes ready');
        for (var i = 0; i < 50 && title.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
          await tester.drag(find.byType(ListView).first, const Offset(0, -220));
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(title, findsOneWidget);
      });
      expect(find.text('Ending'), findsNothing);
      expect(find.text('Use a premixed preparation instead'), findsNothing);
      final body = find.text('Function body');
      await tester.scrollUntilVisible(body, 120);
      await tester.ensureVisible(body);
      await tester.pumpAndSettle();
      await tester.tap(body);
      await tester.pumpAndSettle();
      final words = tester.widget<TextField>(find.byType(TextField));
      expect(words.controller!.text, contains('Ative'));
      expect(words.controller!.text, isNot(contains('PLUS FOOD LESS')));
      expect(words.controller!.text, isNot(contains('Activa')));
      expect(tester.takeException(), isNull);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
