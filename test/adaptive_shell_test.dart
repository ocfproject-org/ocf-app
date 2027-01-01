// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction, SemanticsFlag;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/adaptive_shell.dart';
import 'package:ocf_preview/mini_player.dart';

void main() {
  testWidgets('desktop rail destination is an enabled real semantic action', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1080, 890));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (platform, size) in [
      (TargetPlatform.linux, const Size(1080, 890)),
      (TargetPlatform.windows, const Size(1080, 890)),
      (TargetPlatform.linux, const Size(380, 720)),
      (TargetPlatform.windows, const Size(380, 720)),
    ]) {
      await tester.binding.setSurfaceSize(size);
      debugDefaultTargetPlatformOverride = platform;
      final semantics = tester.ensureSemantics();
      try {
        var selected = 0;
        await tester.pumpWidget(MaterialApp(home: StatefulBuilder(builder: (_, setState) => Scaffold(
          body: AdaptiveShell(selectedIndex: selected, onSelected: (index) => setState(() => selected = index),
            transport: const SizedBox.shrink(), content: Text('Selected tab $selected')),
        ))));
        await tester.pump();
        final node = tester.getSemantics(find.text('Library'));
        final data = node.getSemanticsData();
        expect(data.hasFlag(SemanticsFlag.hasEnabledState), isTrue);
        expect(data.hasFlag(SemanticsFlag.isEnabled), isTrue);
        expect(data.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pump();
        expect(selected, 1);
        expect(find.text('Selected tab 1'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      } finally {
        semantics.dispose();
        debugDefaultTargetPlatformOverride = null;
      }
    }
  });

  testWidgets('desktop Tab traverses the rail before its page content', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1080, 890));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdaptiveShell(
            selectedIndex: 0,
            onSelected: (_) {},
            transport: const SizedBox.shrink(),
            content: Align(
              alignment: Alignment.topCenter,
              child: OutlinedButton(
                onPressed: () {},
                child: const Text('Body'),
              ),
            ),
          ),
        ),
      ),
    );

    bool inRail() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<NavigationRail>() !=
        null;
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(inRail(), isTrue, reason: 'Rail destination ${i + 1}');
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(inRail(), isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<OutlinedButton>(),
      isNotNull,
    );
  });

  testWidgets('resize preserves editing focus and active transport', (
    tester,
  ) async {
    final editorFocus = FocusNode();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    addTearDown(editorFocus.dispose);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(380, 720));
    var toggles = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdaptiveShell(
            selectedIndex: 1,
            onSelected: (_) {},
            transport: MiniPlayer(
              title: 'Test session',
              status: 'Playing',
              paused: false,
              open: () {},
              toggle: () => toggles++,
            ),
            content: ListView(
              controller: scroll,
              children: [
                TextField(focusNode: editorFocus),
                for (var i = 0; i < 30; i++) ListTile(title: Text('Item $i')),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'in-progress search');
    final editable = tester.state<EditableTextState>(find.byType(EditableText));

    for (final size in [
      const Size(950, 275),
      const Size(560, 300),
      const Size(380, 720),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final wide = size.width > 500;
      expect(find.byType(NavigationRail), wide ? findsOneWidget : findsNothing);
      expect(find.byType(NavigationBar), wide ? findsNothing : findsOneWidget);
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(editable),
      );
      expect(editable.widget.controller.text, 'in-progress search');
      expect(editorFocus.hasFocus, isTrue);
      expect(find.text('Test session'), findsOneWidget);
    }
    // A focused editor may legitimately scroll into view on resize. Test
    // preservation of a manually scrolled position with no editor focused.
    editorFocus.unfocus();
    await tester.pumpAndSettle();
    scroll.jumpTo(112);
    for (final size in [const Size(950, 275), const Size(380, 720)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, 112);
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
    }
    expect(toggles, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
