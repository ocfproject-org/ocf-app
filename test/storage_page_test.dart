// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/storage_page.dart';

void main() {
  testWidgets('local storage names its return to Settings', (tester) async {
    final root = Directory.systemTemp.createTempSync('ocf-storage-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) =>
                        StoragePage(root: root, playbackBusy: () => false),
                  ),
                ),
                child: const Text('Manage local storage'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Manage local storage'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
      }
      expect(find.bySemanticsLabel('Back to Settings'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Manage local storage'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
