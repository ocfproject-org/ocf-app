// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  testWidgets(
    'clear the Personal Function mark from real browsing, preserving the official mark',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(403, 897));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-learner-clear-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final store = WebBackupStore(root);
      await tester.runAsync(
        () => store.completePersonalFunction('OCF-SLP-002'),
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: OfficialPage(
            library: ManagedLibrary(root),
            engine: engine,
            onStarted: (_, _, {temporary, metadataToken}) =>
                fail('No playback needed'),
          ),
        ),
      );
      Future<void> waitFor(Finder finder) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        expect(finder, findsOneWidget);
      }

      await waitFor(find.text('Search sessions'));
      await tester.enterText(find.byType(TextFormField), 'OCF-SLP-002');
      await tester.pumpAndSettle();
      final sleep = find.descendant(
        of: find.widgetWithText(ListTile, 'Sleep'),
        matching: find.text('Sleep'),
      );
      Finder browseScroll() => find
          .descendant(
            of: find.byKey(const PageStorageKey('official-browse')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(sleep, 180, scrollable: browseScroll());
      await tester.ensureVisible(sleep);
      await tester.pumpAndSettle();
      expect(sleep.hitTestable(), findsOneWidget);
      await tester.tap(sleep);
      await tester.pumpAndSettle();
      final learn = find.widgetWithText(
        OutlinedButton,
        'Mark this edition learned',
      );
      await tester.ensureVisible(learn);
      await tester.pumpAndSettle();
      await tester.tap(learn);
      final unmark = find.widgetWithText(
        OutlinedButton,
        'Unmark this edition as learned',
      );
      await waitFor(unmark);
      const label = 'Clear Personal Function learned mark';
      final clear = find.widgetWithText(TextButton, label);
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Other learned marks, listening history, recordings, and sessions will stay',
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      var state = ImportedLearning((await tester.runAsync(store.load))!);
      expect(state.hasPersonalMark('OCF-SLP-002'), isTrue);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, label));
      await tester.runAsync(() async {
        for (var i = 0; i < 120 && clear.evaluate().isNotEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(clear, findsNothing);
      expect(unmark, findsOneWidget);
      state = ImportedLearning((await tester.runAsync(store.load))!);
      expect(state.hasPersonalMark('OCF-SLP-002'), isFalse);
      await tester.tap(find.byTooltip('Back to sessions'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(sleep, 150, scrollable: browseScroll());
      expect(find.byTooltip('Learned recording'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
