// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/settings_dropdown.dart';

void main() {
  testWidgets('dark codec popup keeps focus independent of the saved choice', (
    tester,
  ) async {
    final manager = FocusManager.instance;
    final previous = manager.highlightStrategy;
    addTearDown(() => manager.highlightStrategy = previous);
    manager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    final theme = ocfTheme(Brightness.dark);
    var saved = 'FLAC';
    var changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Center(
              child: SizedBox(
                width: 260,
                child: SettingsDropdown<String>(
                  options: const {'FLAC': 'FLAC', 'MP3': 'MP3'},
                  value: saved,
                  onChanged: (value) => setState(() {
                    saved = value!;
                    changes++;
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    Finder row(String value) => find.ancestor(
      of: find.text(value),
      matching: find.byType(DropdownMenuItem<String>),
    );
    Finder mark(String value) =>
        find.descendant(of: row(value), matching: find.byIcon(Icons.check));
    Finder edge(String value) => find.descendant(
      of: row(value),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).border != null,
      ),
    );

    await key(LogicalKeyboardKey.tab);
    await key(LogicalKeyboardKey.enter);
    expect(mark('FLAC'), findsOneWidget);
    await key(LogicalKeyboardKey.arrowDown);
    expect(edge('MP3'), findsOneWidget);
    expect(edge('FLAC'), findsNothing);
    expect(mark('FLAC'), findsOneWidget);
    expect(mark('MP3'), findsNothing);
    final highlight =
        (tester.widget<DecoratedBox>(edge('MP3')).decoration as BoxDecoration)
                .border!
            as Border;
    final menu = theme.colorScheme.surfaceContainerHigh.computeLuminance();
    expect(
      (highlight.top.color.computeLuminance() + .05) / (menu + .05),
      greaterThanOrEqualTo(3),
    );
    await key(LogicalKeyboardKey.escape);
    expect(find.byType(DropdownMenuItem<String>), findsNothing);
    expect(saved, 'FLAC');
    expect(changes, 0);

    // Escape returned focus to the trigger: Enter reopens without a tap.
    await key(LogicalKeyboardKey.enter);
    expect(mark('FLAC'), findsOneWidget);
    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.enter);
    expect(saved, 'MP3');
    expect(changes, 1);
    await key(LogicalKeyboardKey.enter);
    expect(mark('MP3'), findsOneWidget);
    expect(mark('FLAC'), findsNothing);
  });
}
