// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('iPhone launch, help and truthful Apple audio capability', (
    tester,
  ) async {
    final navigator = find.byType(NavigationBar);
    final browse = find.text('Browse official recordings');

    app.main();
    await tester.pumpAndSettle();
    expect(navigator, findsOneWidget);
    expect(browse, findsOneWidget);
    final officialButton = find.ancestor(
      of: browse,
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(tester.widget<FilledButton>(officialButton).onPressed, isNull);
    // The current Apple target fails both gates. The async storage notice
    // replaces the earlier audio message in the root screen's single slot.
    expect(NativeEngine.new, throwsUnsupportedError);
    final storage = find.text('Local audio storage could not be opened.');
    await tester.scrollUntilVisible(storage, 180);
    expect(storage, findsOneWidget);

    await tester.tap(
      find.descendant(of: navigator, matching: find.text('Settings')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Listening help'));
    await tester.tap(find.text('Listening help'));
    await tester.pumpAndSettle();
    expect(find.text('Start here in the app'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'invisible');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Energy Ball'));
    await tester.tap(find.text('Energy Ball'));
    await tester.pumpAndSettle();
    expect(find.text('Energy Ball'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to previous help page'));
    await tester.pumpAndSettle();
    expect(find.text('Listening help'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to Settings'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(of: navigator, matching: find.text('Create')),
    );
    await tester.pumpAndSettle();
    final localAudio = find.widgetWithText(
      OutlinedButton,
      'Play local audio or noise',
    );
    final portability = find.widgetWithText(
      OutlinedButton,
      'Import or export a session',
    );
    expect(tester.widget<OutlinedButton>(localAudio).onPressed, isNull);
    await tester.scrollUntilVisible(portability, 140);
    expect(tester.widget<OutlinedButton>(portability).onPressed, isNull);
    expect(tester.takeException(), isNull);
    // ignore: avoid_print
    print('OCF_APPLE_NATIVE_PLAYBACK_NOT_TESTABLE');
    // ignore: avoid_print
    print('OCF_APPLE_SIMULATOR_UI_PASS');
  });
}
