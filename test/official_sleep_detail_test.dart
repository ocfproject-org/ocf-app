// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/official_page.dart';

void main() {
  testWidgets('Sleep shows original playback after bundled template loads', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(403, 897);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final root = Directory.systemTemp.createTempSync('ocf-test-sleep-detail-');
    addTearDown(() => root.deleteSync(recursive: true));
    final engine = NativeEngine();
    addTearDown(engine.dispose);
    var starts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OfficialPage(
          library: ManagedLibrary(root),
          engine: engine,
          onCustomize: (_) {},
          onStarted: (_, _, {temporary, metadataToken}) => starts++,
          playVerifiedOfficial: (_, _, _) => starts++,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.2)),
          child: child!,
        ),
      ),
    );
    await tester.runAsync(() async {
      for (
        var i = 0;
        i < 160 && find.text('Search sessions').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 30));
      }
    });
    final surprise = find.widgetWithText(OutlinedButton, 'Surprise me');
    bool surpriseEnabled() =>
        tester.widget<OutlinedButton>(surprise).onPressed != null;
    await tester.enterText(find.byType(TextFormField), 'not-a-matching-title');
    await tester.pumpAndSettle();
    expect(surpriseEnabled(), isFalse);
    await tester.enterText(find.byType(TextFormField), 'OCF-SLP-002');
    await tester.pumpAndSettle();
    final selector = find.byType(DropdownButton<OfficialBrowseFilter>);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('To do').last);
    await tester.pumpAndSettle();
    expect(
      find.text('No sessions match this search and filter.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ListTile, 'Sleep'), findsNothing);
    expect(surpriseEnabled(), isFalse);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not learned').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Sleep'), findsOneWidget);
    expect(surpriseEnabled(), isTrue);
    await tester.ensureVisible(surprise);
    await tester.tap(surprise);
    await tester.runAsync(() async {
      for (
        var i = 0;
        i < 160 && find.text('Build an editable copy').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 30));
      }
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(FilledButton, 'Play'), findsOneWidget);
    expect(find.byTooltip('Back to sessions'), findsOneWidget);
    expect(starts, 0);
    expect(find.text('Build an editable copy'), findsOneWidget);
    // A saved ScrollPosition is a double. It must not be restored as the
    // expansion state of the cues disclosure when the detail remounts.
    expect(find.text('Cues'), findsOneWidget);
    expect(find.text('Plus Sleep'), findsOneWidget);
    expect(find.text('How to use the cue'), findsOneWidget);
    expect(find.text('1. Close your eyes.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, 'Play')).dy,
      lessThan(tester.getTopLeft(find.text('How to use the cue')).dy),
    );
    final more = find.text('More recording details');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    final detail = find.byKey(const PageStorageKey('official-detail'));
    await tester.drag(detail, const Offset(0, -590));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to sessions'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Sleep'));
    await tester.pumpAndSettle();
    await tester.drag(detail, const Offset(0, 640));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(FilledButton, 'Play'), findsOneWidget);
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
    await tester.runAsync(() async {
      for (var i = 0; i < 120 && unmark.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 30));
      }
    });
    expect(unmark, findsOneWidget);
    final todo = find.widgetWithText(FilterChip, 'To do');
    await tester.ensureVisible(todo);
    await tester.tap(todo);
    await tester.runAsync(() async {
      for (
        var i = 0;
        i < 120 && !tester.widget<FilterChip>(todo).selected;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 30));
      }
    });
    expect(tester.widget<FilterChip>(todo).selected, isTrue);
    await tester.tap(find.byTooltip('Back to sessions'));
    await tester.pumpAndSettle();
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('To do').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Sleep'), findsOneWidget);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Learned').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Sleep'), findsOneWidget);
    expect(find.byTooltip('Learned recording'), findsOneWidget);
    expect(find.text('Plus Sleep'), findsOneWidget);
    expect(find.textContaining('Learned recording'), findsNothing);
    // Widen the search: the learned filter still leaves only Sleep eligible.
    await tester.enterText(find.byType(TextFormField), '');
    await tester.pumpAndSettle();
    expect(find.text('1 session'), findsOneWidget);
    await tester.ensureVisible(surprise);
    await tester.tap(surprise);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Sleep'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Play'), findsOneWidget);
    expect(starts, 0);
    expect(tester.takeException(), isNull);
  }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');
}
