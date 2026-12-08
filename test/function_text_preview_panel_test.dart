// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' show LocaleStringAttribute;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/complete_text_preview.dart';
import 'package:ocf_preview/official_function_guide.dart';

const _enabled = bool.fromEnvironment('OCF_PROVISIONAL_TEXT_PREVIEW');

void main() {
  testWidgets('only enabled builds open both provisional languages', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      void tagged(Finder finder, String words, Locale locale) {
        final label = tester
            .getSemantics(finder)
            .getSemanticsData()
            .attributedLabel;
        final matches = label.attributes
            .whereType<LocaleStringAttribute>()
            .where(
              (a) =>
                  a.locale == locale &&
                  label.string.substring(a.range.start, a.range.end) == words,
            );
        expect(
          matches,
          hasLength(1),
          reason: '${label.string}, ${label.attributes}',
        );
      }

      tester.view.physicalSize = const Size(400, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: OfficialFunctionGuidePage(
            content: guides,
            id: 'OCF-BOD-010',
            stackCue: 'Plus Food Less',
            preparationId: 'OCF-FND-001',
            hasRecording: const {'OCF-BOD-010'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final preview = find.text('Translation preview');
      if (!_enabled) {
        expect(preview, findsNothing);
        expect(find.text('Español'), findsNothing);
        expect(find.text('Full Spanish session script'), findsNothing);
        return;
      }
      expect(preview, findsOneWidget);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      final full = find.text('Full Spanish session script').hitTestable();
      await tester.scrollUntilVisible(full, 190);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(full);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(AppBar, 'Full Spanish session script'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Optional stages, playback, and recording are not included.',
        ),
        findsOneWidget,
      );
      final fullScript = CompleteTextPreview.read(
        File(nativeScriptPreviewAsset).readAsBytesSync(),
        expectedDigest: nativeScriptPreviewDigest,
      );
      final reader = find.byKey(const ValueKey('full-spanish-script-scroll'));
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: reader, matching: find.byType(Scrollable)),
      );
      final last = find.text(fullScript.paragraphs.last);
      expect(last, findsOneWidget);
      expect(tester.getRect(reader).overlaps(tester.getRect(last)), isFalse);
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(reader).overlaps(tester.getRect(last)), isTrue);
      tagged(last, fullScript.paragraphs.last, const Locale('es'));
      expect(find.byType(SelectionArea), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final (language, cue, locale) in [
        ('Español', 'Activa el modo de menor retención', const Locale('es')),
        (
          'Português (Brasil)',
          'Ative o modo de menor retenção',
          const Locale('pt', 'BR'),
        ),
      ]) {
        final choice = find.text(language).hitTestable();
        await tester.scrollUntilVisible(choice, 190);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(choice);
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(AppBar, 'Translation preview'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(find.text('Spoken cue: $cue'), 200);
        final spoken = find.text('Spoken cue: $cue');
        expect(spoken, findsOneWidget);
        tagged(spoken, cue, locale);
        expect(find.text('Plus Food Less'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.scrollUntilVisible(find.text('Plus Food Less'), 200);
      expect(find.text('Selected stack cue'), findsOneWidget);
      expect(find.text('Plus Food Less'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
