// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/tv_presentation.dart';
import 'package:ocf_preview/tv_text_input.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/morning_cue_picker.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/labs_milkdrop_gallery.dart';

void main() {
  test('all four guided input sites use the shared remote-aware controls', () {
    final paths = File('lib/paths_labs.dart').readAsStringSync();
    final pacing = File('lib/visual_guided_pacing.dart').readAsStringSync();
    expect(RegExp(r'televisionTextFormField\(').allMatches(paths).length, 3);
    expect(RegExp(r'televisionTextField\(').allMatches(pacing).length, 1);
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || file.path.endsWith('/tv_text_input.dart')) continue;
      expect(RegExp(r'\bText(?:Form)?Field\(').hasMatch(file.readAsStringSync()), isFalse,
          reason: file.path);
    }
  });

  testWidgets('TV initial-value form submits actual edited text with remote Select',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final top = FocusNode();
    final bottom = FocusNode();
    addTearDown(top.dispose);
    addTearDown(bottom.dispose);
    final submitted = <String>[];
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => TelevisionPresentation(child: child!),
      home: Scaffold(body: Center(child: SizedBox(width: 450, child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(focusNode: top, onPressed: () {}, child: const Text('Above')),
          televisionTextFormField(
            initialValue: '10',
            keyboardType: TextInputType.number,
            onFieldSubmitted: submitted.add,
            decoration: const InputDecoration(labelText: 'Minutes'),
          ),
          FilledButton(focusNode: bottom, onPressed: () {}, child: const Text('Below')),
        ],
      )))),
    ));
    top.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(bottom.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText('25');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(submitted, ['25']);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(bottom.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'TV traversal through empty search never opens IME until explicit Select',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final above = FocusNode(), below = FocusNode();
      final text = TextEditingController();
      addTearDown(above.dispose);
      addTearDown(below.dispose);
      addTearDown(text.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    focusNode: above,
                    onPressed: () {},
                    child: const Text('Above'),
                  ),
                  SizedBox(
                    width: 480,
                    child: TelevisionSearchField(
                      controller: text,
                      decoration: const InputDecoration(labelText: 'Search'),
                      onChanged: (_) {},
                    ),
                  ),
                  FilledButton(
                    focusNode: below,
                    onPressed: () {},
                    child: const Text('Below'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      above.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(
        editor.focusNode.hasFocus,
        isFalse,
        reason: 'D-pad traversal must not enter editor',
      );
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(below.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('Focus 11');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      expect(text.text, 'Focus 11');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(below.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(below.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(
        LogicalKeyboardKey.goBack,
        physicalKey: PhysicalKeyboardKey.escape,
      );
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isFalse);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV input traversal',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(below.hasFocus, isTrue);
      expect(text.text, 'Focus 11');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(below.hasFocus, isTrue, reason: 'hardware Enter exits edit mode');
    },
  );
  testWidgets(
    'TV numeric form, multiline and ordinary mobile preserve editing/validation',
    (tester) async {
      final form = GlobalKey<FormState>();
      final name = TextEditingController();
      final numbers = TextEditingController(text: '4');
      final notes = TextEditingController(text: 'Example');
      final top = FocusNode(), bottom = FocusNode();
      addTearDown(name.dispose);
      addTearDown(numbers.dispose);
      addTearDown(notes.dispose);
      addTearDown(top.dispose);
      addTearDown(bottom.dispose);
      final values = <String>[];
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final tv in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(tv),
            builder: (_, child) =>
                tv ? TelevisionPresentation(child: child!) : child!,
            home: Scaffold(
              body: Form(
                key: form,
                child: Column(
                  children: [
                    FilledButton(
                      focusNode: top,
                      onPressed: () {},
                      child: const Text('Top'),
                    ),
                    televisionTextFormField(
                      key: const ValueKey('number'),
                      controller: numbers,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          int.tryParse(value ?? '') == null ? 'Invalid' : null,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Number'),
                      onChanged: values.add,
                    ),
                    televisionTextField(
                      key: const ValueKey('notes'),
                      controller: notes,
                      minLines: 1,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Notes'),
                    ),
                    televisionTextField(
                      key: const ValueKey('readonly'),
                      controller: name,
                      readOnly: true,
                      decoration: const InputDecoration(labelText: 'Read only'),
                    ),
                    FilledButton(
                      focusNode: bottom,
                      onPressed: () {},
                      child: const Text('Bottom'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byKey(const ValueKey('number'));
        expect(tester.widget<TextFormField>(field).controller, same(numbers));
        final numberEditor = tester.widget<EditableText>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        );
        if (tv) {
          top.requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(numberEditor.focusNode.hasFocus, isFalse);
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await tester.pumpAndSettle();
        } else {
          await tester.tap(field);
          await tester.pumpAndSettle();
        }
        expect(numberEditor.focusNode.hasFocus, isTrue);
        tester.testTextInput.enterText('12x');
        await tester.pumpAndSettle();
        expect(numbers.text, '12');
        expect(values.last, '12');
        expect(form.currentState!.validate(), isTrue);
        if (tv) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expect(numberEditor.focusNode.hasFocus, isFalse);
          expect(tester.testTextInput.isVisible, isFalse);
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await tester.pumpAndSettle();
          final notesField = find.byKey(const ValueKey('notes'));
          expect(tester.widget<TextField>(notesField).maxLines, 2);
          final noteEditor = tester.widget<EditableText>(
            find.descendant(
              of: notesField,
              matching: find.byType(EditableText),
            ),
          );
          expect(noteEditor.focusNode.hasFocus, isTrue);
          tester.testTextInput.enterText('Two\nlines');
          await tester.pumpAndSettle();
          expect(notes.text, 'Two\nlines');
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await tester.pumpAndSettle();
          expect(
            tester.testTextInput.isVisible,
            isFalse,
            reason: 'read-only input must not activate',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expect(bottom.hasFocus, isTrue);
        } else {
          expect(
            numberEditor.focusNode.hasFocus,
            isTrue,
            reason: 'ordinary touch remains editing',
          );
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'actual Help search traverses to a real result without entering IME',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final asset = File('assets/help/listening-help.json');
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: ListeningHelpPage(
            load: () async => ListeningHelp.parse(asset.readAsStringSync()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      // Starting from the route's real focus scope, tab to its search stop.
      for (
        var i = 0;
        i < 8 &&
            FocusManager.instance.primaryFocus?.debugLabel !=
                'TV input traversal';
        i++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV input traversal',
      );
      expect(editor.focusNode.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV input traversal',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('energy');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'energy');
      expect(find.byType(ListTile), findsWidgets);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dual contrast outline paints on actual light/dark TV button, list, slider and menu',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final capture = GlobalKey();
      final a = FocusNode(), b = FocusNode(), c = FocusNode();
      for (final node in [a, b, c]) {
        addTearDown(node.dispose);
      }
      Future<void> ring(FocusNode node) async {
        await tester.pumpAndSettle();
        expect(node.hasPrimaryFocus, isTrue);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(capture),
        );
        final position = boundary.globalToLocal(node.rect.topCenter);
        final pixels = await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            return (
              width: image.width,
              bytes: (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!,
            );
          } finally {
            image.dispose();
          }
        });
        expect(pixels, isNotNull);
        Color at(int dx, int dy) {
          final index =
              ((position.dy.round() + dy) * pixels!.width +
                  position.dx.round() +
                  dx) *
              4;
          return Color.fromARGB(
            pixels.bytes.getUint8(index + 3),
            pixels.bytes.getUint8(index),
            pixels.bytes.getUint8(index + 1),
            pixels.bytes.getUint8(index + 2),
          );
        }

        expect(at(0, -4), Colors.white, reason: 'persistent white focus stroke outside control');
        expect(at(0, -7), Colors.black, reason: 'contrasting dark focus stroke outside control');
      }

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: MaterialApp(
              key: ValueKey(brightness),
              theme: ocfTheme(brightness, television: true),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(highContrast: brightness == Brightness.dark),
                child: TelevisionPresentation(child: child!),
              ),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 420,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Builder(
                          builder: (context) => FilledButton(
                            focusNode: a,
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (dialog) => SimpleDialog(
                                title: const Text('Choose'),
                                children: [
                                  SimpleDialogOption(
                                    onPressed: () => Navigator.pop(dialog),
                                    child: const Text('Dialog option'),
                                  ),
                                ],
                              ),
                            ),
                            child: const Text('Button'),
                          ),
                        ),
                        ListTile(
                          focusNode: b,
                          title: const Text('List item'),
                          onTap: () {},
                        ),
                        Slider(focusNode: c, value: .5, onChanged: (_) {}),
                        PopupMenuButton<int>(
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 1,
                              child: Text('Menu option'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        a.requestFocus();
        await ring(a);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await ring(b);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await ring(c);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        final d = FocusManager.instance.primaryFocus!;
        expect(
          tester
              .getRect(find.byType(PopupMenuButton<int>))
              .contains(d.rect.center),
          isTrue,
        );
        await ring(d);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(find.text('Menu option'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        final menu = FocusManager.instance.primaryFocus;
        expect(menu, isNotNull);
        expect(menu, isNot(isA<FocusScopeNode>()));
        await ring(menu!);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Menu option'), findsNothing);
        await ring(d);
        await tester.binding.setSurfaceSize(const Size(800, 480));
        await ring(d); // focus geometry follows actual window resize
        a.requestFocus();
        await ring(a);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(find.text('Dialog option'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        final dialogOption = FocusManager.instance.primaryFocus!;
        expect(dialogOption, isNot(isA<FocusScopeNode>()));
        await ring(dialogOption);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(find.text('Dialog option'), findsNothing);
        await ring(a);
        await tester.binding.setSurfaceSize(const Size(960, 540));
      }
    },
  );
  testWidgets(
    'TV accessibility action and route Back exit editor before closing route',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final text = TextEditingController();
      addTearDown(text.dispose);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: const Scaffold(body: Text('Home')),
        ),
      );
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                child: TelevisionSearchField(
                  controller: text,
                  decoration: const InputDecoration(labelText: 'Search'),
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final named = find.bySemanticsLabel('Search');
      expect(named, findsOneWidget);
      final node = tester.getSemantics(find.byType(TextField));
      expect(node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
      node.owner!.performAction(node.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(editor.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byType(TextField),
        findsOneWidget,
        reason: 'Back exits editing, not the route',
      );
      expect(editor.focusNode.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.browserSearch);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.browserSearch);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets(
    'scrolling through actual form stops never opens IME and stale hidden focus has no ring',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = ScrollController();
      final top = FocusNode(), bottom = FocusNode();
      final capture = GlobalKey();
      bool hide = false;
      late StateSetter update;
      addTearDown(controller.dispose);
      addTearDown(top.dispose);
      addTearDown(bottom.dispose);
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: MaterialApp(
            builder: (_, child) => TelevisionPresentation(child: child!),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return ListView(
                    controller: controller,
                    children: [
                      FilledButton(
                        focusNode: top,
                        onPressed: () {},
                        child: const Text('Top'),
                      ),
                      for (var i = 0; i < 9; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: televisionTextFormField(
                            initialValue: 'Field $i',
                            decoration: InputDecoration(labelText: 'Field $i'),
                          ),
                        ),
                      Offstage(
                        offstage: hide,
                        child: FilledButton(
                          focusNode: bottom,
                          onPressed: () {},
                          child: const Text('Bottom'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      top.requestFocus();
      await tester.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isFalse);
      }
      expect(bottom.hasFocus, isTrue);
      expect(controller.offset, greaterThan(0));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(capture),
      );
      final point = boundary.globalToLocal(bottom.rect.topCenter);
      Future<Color> sample() async {
        final color = await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            final index =
                ((point.dy.round() - 4) * image.width + point.dx.round()) * 4;
            return Color.fromARGB(
              bytes.getUint8(index + 3),
              bytes.getUint8(index),
              bytes.getUint8(index + 1),
              bytes.getUint8(index + 2),
            );
          } finally {
            image.dispose();
          }
        });
        return color!;
      }

      expect(await sample(), Colors.white);
      update(() => hide = true);
      await tester.pumpAndSettle();
      expect(
        await sample(),
        isNot(Colors.white),
        reason: 'old focus ring must disappear on offstage control',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'actual morning cue picker and native-preset catalog search are remote-safe',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> focusSearch() async {
        for (
          var i = 0;
          i < 10 &&
              FocusManager.instance.primaryFocus?.debugLabel !=
                  'TV input traversal';
          i++
        ) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'TV input traversal',
        );
        expect(tester.testTextInput.isVisible, isFalse);
      }

      final bytes = File('assets/practice/morning-cues.json')
          .readAsStringSync();
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('morning'),
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: MorningCuePicker(
            load: () async => parseMorningCues(bytes, {}),
            existing: const {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await focusSearch();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV input traversal',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('Plus Focus');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Plus Focus'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      // Actual gallery route with an explicitly synthetic catalog and no
      // renderer/download. Search and selection are genuine widget actions.
      const channel = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => {
          'state': 'ready',
          'names': ['Alpha.milk', 'Beta.milk'],
        },
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      String? selected;
      final open = FocusNode();
      addTearDown(open.dispose);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('gallery'),
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => FilledButton(
                  focusNode: open,
                  onPressed: () async =>
                      selected = await showLabsMilkDropGallery(context),
                  child: const Text('Gallery'),
                ),
              ),
            ),
          ),
        ),
      );
      open.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      await focusSearch();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV input traversal',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('Beta');
      await tester.pumpAndSettle();
      expect(find.text('Alpha.milk'), findsNothing);
      expect(find.text('Beta.milk'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(selected, 'Beta.milk');
    },
  );

  test(
    'all nine shared search surfaces retain the single remote-aware editor',
    () {
      const screens = [
        'labs_milkdrop_gallery.dart',
        'listening_help.dart',
        'morning_cue_picker.dart',
        'morning_playback.dart',
        'morning_routine_editor.dart',
        'official_focus_beds.dart',
        'official_page.dart',
        'personal_function_page.dart',
        'practice_reader.dart',
      ];
      for (final screen in screens) {
        expect(
          RegExp(r'TelevisionSearchField\(')
              .allMatches(File('lib/$screen').readAsStringSync())
              .length,
          1,
          reason: screen,
        );
      }
    },
  );
}
