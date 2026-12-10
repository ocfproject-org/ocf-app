// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_page.dart';

void main() {
  testWidgets(
    'official list and detail have named transport and Back actions',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final root = Directory.systemTemp.createTempSync('ocf-browse-a11y-');
        addTearDown(() => root.deleteSync(recursive: true));
        final engine = NativeEngine();
        addTearDown(engine.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                return Scaffold(
                  body: TextButton(
                    child: const Text('Browse'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OfficialPage(
                          library: ManagedLibrary(root),
                          engine: engine,
                          onStarted: (_, _, {temporary, metadataToken}) {},
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.tap(find.text('Browse'));
        await tester.runAsync(() async {
          await tester.pump();
          for (
            var attempt = 0;
            attempt < 120 && find.text('Search sessions').evaluate().isEmpty;
            attempt++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Back to Play'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), 'Energy Ball');
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel('Play latest Energy Ball'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(ListTile, 'Energy Ball'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Back to sessions'), findsOneWidget);
        await tester.tap(find.byTooltip('Back to sessions'));
        await tester.pumpAndSettle();
        expect(find.text('1 sessions'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'Energy Ball'), findsOneWidget);
        await tester.tap(find.byTooltip('Back to Play'));
        await tester.pumpAndSettle();
        expect(find.text('Browse'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
