// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/function_catalog_preview.dart';
import 'package:ocf_preview/function_text_preview_panel.dart';
import 'package:ocf_preview/official_function_guide.dart';

void main() {
  const functionId = 'OCF-FND-001';
  const flags =
      functionTextPreviewEnabled &&
      spanishCatalogPreviewEnabled &&
      ptBrCatalogPreviewEnabled;
  testWidgets(
    'both localized non-Nutricia guides hand off the exact ID and locale',
    (tester) async {
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      final opened = <(String, String)>[];
      await tester.binding.setSurfaceSize(const Size(960, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: OfficialFunctionGuidePage(
            content: guides,
            id: functionId,
            preparationId: 'OCF-FND-002',
            hasRecording: const {},
            onRecordDraft: (id, locale) async => opened.add((id, locale)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      for (final (locale, label, record) in [
        ('es', 'Español · borrador', 'Grabar mi propia sesión'),
        (
          'pt-BR',
          'Português (Brasil) · rascunho',
          'Gravar minha própria sessão',
        ),
      ]) {
        final catalog = (await tester.runAsync(
          () => FunctionCatalogPreview.load(locale),
        ))!;
        final draft = catalog.function(functionId);
        expect(catalog.canSelfRecord(functionId), isTrue);
        await tester.ensureVisible(find.text(label));
        await tester.runAsync(() async {
          await tester.tap(find.text(label));
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining(draft.title), findsWidgets);
        final cue = find.text(draft.cues.first.display);
        await tester.scrollUntilVisible(cue, 220);
        expect(cue, findsWidgets);
        final action = find.text(record);
        await tester.scrollUntilVisible(action, 400);
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(opened.last, (functionId, locale));
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      expect(opened, [(functionId, 'es'), (functionId, 'pt-BR')]);
      expect(tester.takeException(), isNull);
    },
    skip: !flags,
  );
}
