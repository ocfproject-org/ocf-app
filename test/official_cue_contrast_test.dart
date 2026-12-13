// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/official_page.dart';

double _contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance() + 0.05;
  final b = background.computeLuminance() + 0.05;
  return a > b ? a / b : b / a;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Official cue matches in Browse, detail and guide at 200% ($brightness)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(393, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-cue-contrast-');
        addTearDown(() => root.deleteSync(recursive: true));
        final engine = NativeEngine();
        addTearDown(engine.dispose);
        final guides = OfficialFunctionGuides.read(
          File('assets/catalog/function-guides.json').readAsStringSync(),
        );
        final theme = ocfTheme(brightness)
            .copyWith(platform: TargetPlatform.android);
        final colors = theme.colorScheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: OfficialPage(
              library: ManagedLibrary(root),
              engine: engine,
              onStarted: (_, _, {temporary, metadataToken}) {},
              loadFunctionGuides: () async => guides,
            ),
          ),
        );

        final search = find.byType(TextFormField);
        await tester.runAsync(() async {
          for (var i = 0; i < 160 && search.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        await tester.enterText(search, 'OCF-FND-001');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        final cue = find.text('Plus Energize');
        TextStyle expectCue(Color background) {
          final style = tester.widget<Text>(cue).style!;
          expect(style.color, colors.primary);
          expect(style.fontWeight, FontWeight.w600);
          expect(
            _contrast(style.color!, background),
            greaterThanOrEqualTo(4.5),
          );
          return style;
        }

        final scrollable = find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        );
        final result = find.text('Access to Energy');
        await tester.scrollUntilVisible(result, 160, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(cue, findsOneWidget);
        final listStyle = expectCue(colors.surfaceContainerHigh);
        expect(result.hitTestable(), findsOneWidget);
        await tester.tap(result);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(cue, 120, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(expectCue(colors.surface), listStyle);
        final heading = find.text('Cues');
        expect(
          tester.widget<Text>(heading).style?.color,
          isNot(colors.primary),
        );

        final guideButton = find.text('How to use this function');
        await tester.scrollUntilVisible(
          guideButton,
          160,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(guideButton);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(cue, 160, scrollable: scrollable);
        await tester.pumpAndSettle();
        expectCue(colors.surface);
        expect(tester.takeException(), isNull);
      },
      skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    );
  }
}
