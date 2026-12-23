// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/download_completion_notice.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/welcome.dart';

class _DismissedWelcome implements WelcomeStore {
  @override
  Future<bool> isDismissed() async => true;
  @override
  Future<void> dismiss() async {}
}

void main() {
  testWidgets('completion clears on a real tab change, X or timeout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final completion = DownloadCompletionNotice();
    addTearDown(completion.dismiss);
    const message = 'Saved for offline use: Focus 12';
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [completion],
        home: ListeningPage(
          createEngine: () => throw StateError('No native audio in this test'),
          themeMode: ThemeMode.system,
          onThemeChanged: null,
          welcome: _DismissedWelcome(),
          downloadCompletion: completion,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final libraryTab = find.widgetWithText(NavigationDestination, 'Library');
    final createTab = find.widgetWithText(NavigationDestination, 'Create');
    await tester.tap(libraryTab);
    await tester.pumpAndSettle();
    completion.show(message);
    await tester.pump();
    expect(find.text(message), findsOneWidget);
    await tester.tap(createTab);
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    await tester.tap(libraryTab);
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);

    completion.show(message);
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(find.text(message), findsNothing);

    completion.show(message);
    await tester.pump();
    expect(find.text(message), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text(message), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
