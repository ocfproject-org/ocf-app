// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/welcome.dart';

class _MemoryWelcome implements WelcomeStore {
  bool dismissed = false;
  bool failSave = false;

  @override
  Future<bool> isDismissed() async => dismissed;

  @override
  Future<void> dismiss() async {
    if (failSave) throw const FileSystemException('test failure');
    dismissed = true;
  }
}

OcfPreview _app(WelcomeStore store) => OcfPreview(
  welcome: store,
  createEngine: () => throw StateError('Not needed to show the tour'),
);

void main() {
  for (final (layout, width) in [('compact', 380.0), ('wide', 800.0)]) {
    testWidgets('system Back from Settings returns to Play ($layout)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_app(_MemoryWelcome()..dismissed = true));
      await tester.pumpAndSettle();
      expect(
        find.byType(NavigationRail),
        width > 640 ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Open quick tour'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Browse official recordings'), findsOneWidget);
    });
  }

  test(
    'local marker starts absent and persists independently of the store',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-welcome-test-');
      addTearDown(() => root.delete(recursive: true));
      final store = LocalWelcomeStore(root: root);
      expect(await store.isDismissed(), isFalse);
      await store.dismiss();
      await store.dismiss();
      expect(await LocalWelcomeStore(root: root).isDismissed(), isTrue);
      expect(await root.list().length, 1);
    },
  );

  testWidgets('tour is optional and stays reopenable after completion', (
    tester,
  ) async {
    final store = _MemoryWelcome();
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    expect(find.text('Browse official recordings'), findsOneWidget);
    expect(find.text('Take a quick tour'), findsOneWidget);
    await tester.tap(find.text('Take a quick tour'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to OCF Preview'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.dismissed, isFalse);

    await tester.tap(find.text('Take a quick tour'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Done'), 150);
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(store.dismissed, isTrue);
    expect(find.text('Take a quick tour'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    expect(find.text('Take a quick tour'), findsNothing);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open quick tour'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to OCF Preview'), findsOneWidget);
  });

  testWidgets('failed dismissal is visible and retryable', (tester) async {
    final store = _MemoryWelcome()..failSave = true;
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save your choice. Try again.'), findsOneWidget);
    expect(find.text('Browse official recordings'), findsOneWidget);
    store.failSave = false;
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Take a quick tour'), findsNothing);
  });

  testWidgets('tour Done is tappable with large text and system navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    await tester.pumpWidget(const MaterialApp(home: WelcomePage()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Done'), 150);
    await tester.ensureVisible(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Done').hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(FilledButton)).dy,
      lessThanOrEqualTo(432),
    );
    expect(tester.takeException(), isNull);
  });
}
