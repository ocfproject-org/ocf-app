import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/l10n/language_store.dart';

class TestAppearanceStore implements AppearanceStore {
  ThemeMode choice = ThemeMode.system;
  @override
  Future<ThemeMode> load() async => choice;
  @override
  Future<void> save(ThemeMode mode) async => choice = mode;
}

class TestLanguageStore implements LanguageStore {
  OcfLanguage choice = OcfLanguage.device;
  @override
  Future<OcfLanguage> load() async => choice;
  @override
  Future<void> save(OcfLanguage value) async => choice = value;
}

void main() {
  test('device preference defaults to system and survives reload', () async {
    final temp = await Directory.systemTemp.createTemp('ocf-appearance-');
    addTearDown(() => temp.delete(recursive: true));
    final store = LocalAppearanceStore(root: temp);
    expect(await store.load(), ThemeMode.system);
    await store.save(ThemeMode.dark);
    expect(await LocalAppearanceStore(root: temp).load(), ThemeMode.dark);
    await store.save(ThemeMode.light);
    expect(await store.load(), ThemeMode.light);
    await store.save(ThemeMode.system);
    expect(await store.load(), ThemeMode.system);
    await File('${temp.path}/appearance-v1.txt').writeAsString('unknown');
    expect(await store.load(), ThemeMode.system);
    expect(await temp.list().map((entry) => entry.path).toList(), [
      '${temp.path}/appearance-v1.txt',
    ]);
  });

  test('official recording cards have strong text contrast in both themes', () {
    for (final mode in Brightness.values) {
      final scheme = ocfTheme(mode).colorScheme;
      final foreground = scheme.onSurface.computeLuminance();
      final background = scheme.surfaceContainerHigh.computeLuminance();
      final contrast = foreground > background
          ? (foreground + .05) / (background + .05)
          : (background + .05) / (foreground + .05);
      expect(contrast, greaterThanOrEqualTo(7), reason: mode.name);
    }
  });

  testWidgets('dark Settings makes the saved language and theme distinct', (
    tester,
  ) async {
    final appearance = TestAppearanceStore()..choice = ThemeMode.dark;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 830);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      OcfPreview(
        appearance: appearance,
        language: TestLanguageStore(),
        createEngine: () => throw StateError('offline test'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    Future<void> checkMenu<T>(String selected) async {
      final selector = find.byType(DropdownButton<T>);
      if (selector.evaluate().isEmpty) {
        await tester.scrollUntilVisible(selector, 120);
      }
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      final context = tester.element(selector);
      final theme = Theme.of(context);
      final dropdown = tester.widget<DropdownButton<T>>(selector);
      expect(dropdown.onChanged, isNotNull);
      expect(dropdown.value, isNotNull);
      final menu = dropdown.dropdownColor!;
      expect(menu, isNot(theme.colorScheme.surface));
      await tester.tap(selector);
      await tester.pumpAndSettle();
      final item = find.byType(DropdownMenuItem<T>);
      final popupLabel = find.descendant(
        of: item,
        matching: find.text(selected),
      );
      final row = find.ancestor(of: popupLabel, matching: item);
      final mark = find.descendant(of: row, matching: find.byIcon(Icons.check));
      expect(mark, findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      final color = tester.widget<Icon>(mark).color!;
      final focused = Color.alphaBlend(theme.focusColor, menu);
      double contrast(Color fg, Color bg) {
        final a = fg.computeLuminance(), b = bg.computeLuminance();
        return a >= b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
      }

      expect(contrast(color, focused), greaterThanOrEqualTo(3));
      expect(
        contrast(theme.colorScheme.onSurface, focused),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.selected == true,
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(popupLabel);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check), findsNothing);
    }

    await checkMenu<OcfLanguage>('Follow device');
    await checkMenu<ThemeMode>('Dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('System reacts live; explicit Light and Dark win and persist', (
    tester,
  ) async {
    final appearance = TestAppearanceStore();
    final dispatcher = tester.binding.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    // The behavior under test is theme persistence, not Settings scroll.
    // Give the full-size Settings page room for the expanded About card.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(460, 1100);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> launch() async {
      await tester.pumpWidget(
        OcfPreview(
          key: UniqueKey(),
          appearance: appearance,
          createEngine: () => throw StateError('offline test'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
    }

    Color surface() =>
        Theme.of(tester.element(find.text('Appearance'))).colorScheme.surface;

    Future<void> choose(String label) async {
      await tester.tap(find.byType(DropdownButton<ThemeMode>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await launch();
    expect(surface(), const Color(0xff050c21));
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(surface(), const Color(0xfff7f9ff));
    await choose('Dark');
    expect(appearance.choice, ThemeMode.dark);
    expect(surface(), const Color(0xff050c21));
    await launch();
    expect(surface(), const Color(0xff050c21));
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await choose('Light');
    expect(appearance.choice, ThemeMode.light);
    expect(surface(), const Color(0xfff7f9ff));
    await launch();
    expect(surface(), const Color(0xfff7f9ff));
    await choose('System');
    expect(appearance.choice, ThemeMode.system);
    expect(surface(), const Color(0xff050c21));
  });
}
