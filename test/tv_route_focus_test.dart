// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/adaptive_shell.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/tv_presentation.dart';
import 'package:ocf_preview/tv_route_focus.dart';

Future<void> key(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pumpAndSettle();
}

bool focused(WidgetTester t, Finder f) {
  final node = FocusManager.instance.primaryFocus;
  return node != null &&
      node is! FocusScopeNode &&
      node.rect.contains(t.getRect(f).center);
}

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary() : super(Directory.systemTemp);
  @override
  Future<List<LocalAudio>> list() async => [];
}

void main() {
  testWidgets('TV shell opens Quick Play then initially focuses Presets', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final observer = TelevisionRouteFocus();
    addTearDown(observer.dispose);
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        builder: (_, child) => TelevisionPresentation(child: child!),
        home: Scaffold(
          body: AdaptiveShell(
            selectedIndex: 0,
            onSelected: (_) {},
            transport: const SizedBox.shrink(),
            content: Builder(
              builder: (context) => Align(
                alignment: Alignment.topLeft,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => QuickPlayPage(
                        media: const [],
                        focusPicker: (_) => const Text('Fixture catalog'),
                      ),
                    ),
                  ),
                  child: const Text('Open Quick Play'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await key(t, LogicalKeyboardKey.arrowRight);
    expect(focused(t, find.text('Open Quick Play')), isTrue);
    await key(t, LogicalKeyboardKey.select);
    final preset = find.descendant(
      of: find.byKey(const ValueKey('quick-primary-source')),
      matching: find.text('Presets'),
    );
    expect(preset, findsOneWidget);
    expect(
      focused(t, preset),
      isTrue,
      reason: 'No extra Direction key should be needed',
    );
    expect(t.testTextInput.isVisible, isFalse);
    await key(t, LogicalKeyboardKey.select);
    expect(find.text('Fixture catalog'), findsOneWidget);
    await key(t, LogicalKeyboardKey.escape);
    expect(focused(t, preset), isTrue, reason: 'Back restores the opener');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(focused(t, find.text('Open Quick Play')), isTrue);
  });

  testWidgets(
    'real searchable Focus catalog starts at safe traversal stop, not editor',
    (t) async {
      await t.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final observer = TelevisionRouteFocus();
      addTearDown(observer.dispose);
      final catalog = await t.runAsync(loadQuickPlayFocusBeds);
      await t.pumpWidget(
        MaterialApp(
          navigatorObservers: [observer],
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: _EmptyLibrary(),
              load: () async => catalog!,
              searchable: true,
              onSelected: (_, _) => fail('focus must not select or download'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await key(t, LogicalKeyboardKey.arrowDown);
      await key(t, LogicalKeyboardKey.select);
      expect(find.byType(TelevisionSearchField), findsOneWidget);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV input traversal',
      );
      expect(t.testTextInput.isVisible, isFalse);
      await key(t, LogicalKeyboardKey.arrowDown);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot('TV explicit editor'),
      );
      expect(t.testTextInput.isVisible, isFalse);
      expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(focused(t, find.text('Choose an official Focus bed')), isTrue);
    },
  );

  testWidgets('late menu content receives first visible control only once', (
    t,
  ) async {
    final observer = TelevisionRouteFocus();
    addTearDown(observer.dispose);
    final pending = Completer<void>();
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    var activated = 0;
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        builder: (_, child) => TelevisionPresentation(child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: OutlinedButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Late menu')),
                    body: FutureBuilder<void>(
                      future: pending.future,
                      builder: (_, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done)
                          return const Text('Loading');
                        return Column(
                          children: [
                            const TextField(),
                            OutlinedButton(
                              focusNode: first,
                              onPressed: () => activated++,
                              child: const Text('First'),
                            ),
                            OutlinedButton(
                              focusNode: second,
                              onPressed: () => activated++,
                              child: const Text('Second'),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await key(t, LogicalKeyboardKey.select);
    expect(find.text('Loading'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
    pending.complete();
    await t.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    expect(t.testTextInput.isVisible, isFalse);
    expect(activated, 0);
    await key(t, LogicalKeyboardKey.arrowDown);
    expect(second.hasPrimaryFocus, isTrue);
    await t.pump(const Duration(seconds: 1));
    expect(second.hasPrimaryFocus, isTrue);
    expect(activated, 0);
  });

  testWidgets(
    'explicit autofocus wins; deliberate nonfocusing overlay stays unfocused',
    (t) async {
      final observer = TelevisionRouteFocus();
      addTearDown(observer.dispose);
      final explicit = FocusNode();
      final underneath = FocusNode();
      addTearDown(explicit.dispose);
      addTearDown(underneath.dispose);
      await t.pumpWidget(
        MaterialApp(
          navigatorObservers: [observer],
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: Builder(
            builder: (context) => Scaffold(
              body: OutlinedButton(
                focusNode: underneath,
                autofocus: true,
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (inner) => Scaffold(
                      body: Column(
                        children: [
                          OutlinedButton(
                            onPressed: () {},
                            child: const Text('Earlier'),
                          ),
                          OutlinedButton(
                            autofocus: true,
                            focusNode: explicit,
                            onPressed: () => showDialog<void>(
                              context: inner,
                              requestFocus: false,
                              builder: (_) => AlertDialog(
                                actions: [
                                  TextButton(
                                    onPressed: () {},
                                    child: const Text('Overlay option'),
                                  ),
                                ],
                              ),
                            ),
                            child: const Text('Explicit'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await key(t, LogicalKeyboardKey.select);
      expect(explicit.hasPrimaryFocus, isTrue);
      await key(t, LogicalKeyboardKey.select);
      expect(find.text('Overlay option'), findsOneWidget);
      expect(explicit.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('ordinary touch navigation is unchanged', (t) async {
    final observer = TelevisionRouteFocus();
    addTearDown(observer.dispose);
    final target = FocusNode();
    addTearDown(target.dispose);
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) => Scaffold(
            body: OutlinedButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    body: OutlinedButton(
                      onPressed: () {},
                      focusNode: target,
                      child: const Text('Target'),
                    ),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    expect(find.text('Target'), findsOneWidget);
    expect(target.hasPrimaryFocus, isFalse);
  });

  testWidgets('actual text-only Help retains its explicit reading focus', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final observer = TelevisionRouteFocus();
    addTearDown(observer.dispose);
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        builder: (_, child) => TelevisionPresentation(child: child!),
        home: const Scaffold(body: AppHelpButton(AppHelpTopic.listen)),
      ),
    );
    await t.tap(find.byType(AppHelpButton));
    await t.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'TV reading surface',
    );
    final scroll = t.state<ScrollableState>(find.byType(Scrollable).first);
    await key(t, LogicalKeyboardKey.arrowDown);
    expect(scroll.position.pixels, greaterThan(0));
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'TV reading surface',
    );
  });
}
