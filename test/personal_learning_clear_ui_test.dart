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
    'Browse credits the underlying function and can clear personal credit independently',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(403, 897));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-learner-clear-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final store = WebBackupStore(root);
      await tester.runAsync(
        () => store.completePersonalFunction('OCF-EMG-002'),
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
      await tester.enterText(find.byType(TextFormField), 'OCF-EMG-002');
      await tester.pumpAndSettle();
      final function = find.descendant(
        of: find.widgetWithText(ListTile, 'Toxic Exposure Response'),
        matching: find.text('Toxic Exposure Response'),
      );
      Finder browseScroll() => find
          .descendant(
            of: find.byKey(const PageStorageKey('official-browse')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        function,
        180,
        scrollable: browseScroll(),
      );
      await tester.ensureVisible(function);
      await tester.pumpAndSettle();
      expect(function.hitTestable(), findsOneWidget);
      expect(
        find.byTooltip('Learned with your Personal Function'),
        findsOneWidget,
      );
      expect(find.byTooltip('Learned recording'), findsNothing);
      await tester.tap(function);
      await tester.pumpAndSettle();
      final learn = find.widgetWithText(
        OutlinedButton,
        'Mark this edition learned',
      );
      expect(find.text('Learned with your Personal Function'), findsOneWidget);
      expect(find.text('Unmark this edition as learned'), findsNothing);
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
      expect(state.hasPersonalMark('OCF-EMG-002'), isTrue);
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
      expect(state.hasPersonalMark('OCF-EMG-002'), isFalse);
      await tester.tap(find.byTooltip('Back to sessions'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        function,
        150,
        scrollable: browseScroll(),
      );
      expect(find.byTooltip('Learned recording'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
