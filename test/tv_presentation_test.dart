// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/adaptive_shell.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/labs_projectm_viewer.dart';
import 'package:ocf_preview/l10n/library_copy.dart';
import 'package:ocf_preview/library_action_issue.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/tv_presentation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('TV disabled action is skipped and becomes focusable when enabled', (tester) async {
    final before = FocusNode(), action = FocusNode(), after = FocusNode();
    addTearDown(before.dispose); addTearDown(action.dispose); addTearDown(after.dispose);
    Widget app(bool enabled) => MaterialApp(
      home: Builder(builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(navigationMode: NavigationMode.directional),
        child: Scaffold(body: Builder(builder: (context) => Column(children: [
          TextButton(focusNode: before, onPressed: () {}, child: const Text('Before')),
          televisionAction(context, enabled: enabled, child: FilledButton(
            focusNode: action, onPressed: enabled ? () {} : null,
            child: const Text('Play lesson with audio'),
          )),
          TextButton(focusNode: after, onPressed: () {}, child: const Text('After')),
        ]))),
      )),
    );
    await tester.pumpWidget(app(false));
    before.requestFocus(); await tester.pump();
    expect(action.canRequestFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); await tester.pumpAndSettle();
    expect(after.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(app(true));
    before.requestFocus(); await tester.pump();
    expect(action.canRequestFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); await tester.pumpAndSettle();
    expect(action.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(const SizedBox());
  });


  testWidgets('TV level slider reserves outside ring clearance for labels', (
    tester,
  ) async {
    for (final tv in [false, true]) {
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            navigationMode: tv
                ? NavigationMode.directional
                : NavigationMode.traditional,
          ),
          child: Scaffold(body: Column(children: [
            const Text('Volume label'),
            LevelSlider(label: 'Volume', value: .4, onChanged: (_) {}),
            const Text('Volume explanation'),
          ])),
        )),
      ));
      final slider = tester.getRect(find.byType(Slider));
      final top = tester.getRect(find.text('Volume label'));
      final bottom = tester.getRect(find.text('Volume explanation'));
      expect(slider.top - top.bottom, tv ? greaterThanOrEqualTo(8) : 0);
      expect(bottom.top - slider.bottom, tv ? greaterThanOrEqualTo(8) : 0);
    }
  });

  test(
    'TV detection reads the native capability and fails safely if absent',
    () async {
      const channel = MethodChannel('ocf/test/device-presentation');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'isTelevision');
        return true;
      });
      expect(await detectAndroidTelevision(channel: channel), isTrue);
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      expect(await detectAndroidTelevision(channel: channel), isFalse);
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(code: 'unsupported');
      });
      expect(await detectAndroidTelevision(channel: channel), isFalse);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await detectAndroidTelevision(channel: channel), isFalse);
    },
  );

  test('TV document stub is a recoverable localized picker error', () async {
    const channel = MethodChannel('ocf/test/tv-picker');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    expect(await ManagedLibrary.androidAudioSelection(channel), isNull);
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'tv_document_picker_unavailable');
    });
    late final LibraryActionException issue;
    try {
      await ManagedLibrary.androidAudioSelection(channel);
      fail(
        'A known TV placeholder cannot be treated as ordinary cancellation.',
      );
    } on LibraryActionException catch (error) {
      issue = error;
    }
    expect(issue.issue, LibraryActionIssue.televisionPickerUnavailable);
    for (final locale in const [
      Locale('en'),
      Locale('es'),
      Locale('fr'),
      Locale('pt', 'BR'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    ]) {
      final copy = await AppLocalizations.delegate.load(locale);
      expect(
        libraryActionMessage(copy, issue),
        copy.libraryTelevisionPickerUnavailable,
      );
      expect(copy.libraryTelevisionPickerUnavailable, isNotEmpty);
    }
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'denied');
    });
    await expectLater(
      ManagedLibrary.androidAudioSelection(channel),
      throwsA(isA<PlatformException>()),
    );
  });

  test(
    'TV navigation and storage guidance is complete in every admitted language',
    () async {
      for (final locale in const [
        Locale('en'),
        Locale('es'),
        Locale('fr'),
        Locale('pt', 'BR'),
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      ]) {
        final copy = await AppLocalizations.delegate.load(locale);
        final start = appHelpGuides(copy).first;
        final section = start.sections.singleWhere(
          (s) => s.id == 'tv-navigation',
        );
        expect(section.title, copy.helpTelevisionTitle);
        expect(section.blocks.map((b) => b.text), [
          copy.helpTelevisionNavigation,
          copy.helpTelevisionStorage,
        ]);
        expect(section.blocks.every((b) => b.text.isNotEmpty), isTrue);
      }
    },
  );

  testWidgets('TV focus outline does not paint over the selected control left edge', (tester) async {
    await tester.binding.setSurfaceSize(const Size(960,540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const frame = Key('tv-edge-frame');
    final focus = FocusNode(debugLabel: 'Unpadded control');
    addTearDown(focus.dispose);
    await tester.pumpWidget(RepaintBoundary(key: frame, child: MaterialApp(
      builder: (_, child) => TelevisionPresentation(child: child!),
      home: Scaffold(body: Center(child: Focus(focusNode: focus,
        child: const SizedBox(width: 220, height: 48,
          child: ColoredBox(color: Color(0xff00c080))))),
      ),
    )));
    focus.requestFocus();
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    final rect = focus.rect.shift(-boundary.localToGlobal(Offset.zero));
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        List<int> pixel(int x,int y) => List.generate(4,(i) => data.getUint8((y*image.width+x)*4+i));
        final y = rect.center.dy.floor();
        return [pixel(rect.left.ceil()+1,y), pixel(rect.left.ceil()-4,y)];
      } finally {image.dispose();}
    });
    expect(pixels![0], [0,192,128,255], reason: 'Keep unpadded labels and content unobscured');
    expect(pixels[1], [255,255,255,255], reason: 'The visible high-contrast ring remains outside the content');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TV has overscan-safe controls and never shrinks larger text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late MediaQueryData television;
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: TelevisionPresentation(child: child!),
          ),
          home: Builder(
            builder: (context) {
              television = MediaQuery.of(context);
              return const SizedBox.expand(key: ValueKey('tv-safe'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(television.navigationMode, NavigationMode.directional);
      expect(television.textScaler.scale(10), scale == 1 ? 12 : 20);
      expect(
        tester.getRect(find.byKey(const ValueKey('tv-safe'))),
        const Rect.fromLTRB(48, 27, 912, 513),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'text-only Help is readable with the remote, including the TV guide',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: const Scaffold(body: AppHelpButton(AppHelpTopic.listen)),
        ),
      );
      await tester.tap(find.byType(AppHelpButton));
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'TV reading surface',
      );
      final tvTitle = find.text('Android TV and Google TV');
      expect(tvTitle.hitTestable(), findsNothing);
      for (var i = 0; i < 4 && tvTitle.hitTestable().evaluate().isEmpty; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(tvTitle.hitTestable(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.pixels, lessThan(scroll.position.maxScrollExtent));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('single-line TV search keeps cursor editing and exits both ways', (tester) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final above = FocusNode();
    final below = FocusNode();
    final controller = TextEditingController();
    addTearDown(above.dispose);
    addTearDown(below.dispose);
    addTearDown(controller.dispose);
    for (final tv in [false, true]) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(tv),
        builder: (_, child) => tv ? TelevisionPresentation(child: child!) : child!,
        home: Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          FilledButton(focusNode: above, onPressed: () {}, child: const Text('Above')),
          SizedBox(width: 480, child: TelevisionSearchField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Search'),
            onChanged: (_) {},
          )),
          FilledButton(focusNode: below, onPressed: () {}, child: const Text('Below')),
        ]))),
      ));
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.tap(field);
      await tester.enterText(field, 'Focus 11');
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      expect(controller.text, 'Focus 11');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      if (tv) {
        expect(below.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasFocus, isFalse, reason: 'TV can traverse search without editing');
        expect(tester.testTextInput.isVisible, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(above.hasFocus, isTrue);
      } else {
        expect(editor.focusNode.hasFocus, isTrue, reason: 'ordinary editing stays unchanged');
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('four-way remote adjusts slider and exits using Up or Down', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final above = FocusNode();
    final slider = FocusNode();
    final below = FocusNode();
    addTearDown(above.dispose);
    addTearDown(slider.dispose);
    addTearDown(below.dispose);
    var value = .5;
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TelevisionPresentation(child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    focusNode: above,
                    onPressed: () {},
                    child: const Text('Above'),
                  ),
                  SizedBox(
                    width: 280,
                    child: Slider(
                      focusNode: slider,
                      value: value,
                      onChanged: (next) => setState(() => value = next),
                    ),
                  ),
                  FilledButton(
                    focusNode: below,
                    onPressed: () => selected++,
                    child: const Text('Below'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    above.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(slider.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(value, greaterThan(.5));
    expect(slider.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(below.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(selected, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(slider.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(above.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'TV remote reveals fullscreen visualizer controls without activation',
    (tester) async {
      final menuOpen = ValueNotifier<bool>(false);
      addTearDown(menuOpen.dispose);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const bars = MethodChannel('org.ocfproject.ocf.labs/system-bars');
      messenger.setMockMethodCallHandler(bars, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(bars, null));
      var activations = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: LabsProjectMViewer(
            texture: const ColoredBox(color: Colors.black),
            showControlsLabel: 'Show visualizer controls',
            menuOpen: menuOpen,
            controls: FilledButton(
              onPressed: () => activations++,
              child: const Text('Pause'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pause'), findsOneWidget);
      for (final key in [
        LogicalKeyboardKey.select,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
      ]) {
        await tester.pump(const Duration(seconds: 4));
        expect(find.text('Pause'), findsNothing);
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Pause'), findsOneWidget);
        expect(
          activations,
          0,
          reason: 'First remote press reveals controls only.',
        );
        await tester.pump(const Duration(seconds: 4));
        expect(
          find.text('Pause'),
          findsOneWidget,
          reason: 'Actual focused controls stay visible until explicit hide',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'TV hide Visualizer controls',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(find.text('Pause'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('TV rail activates Library and Settings without a touch or Tab', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TelevisionPresentation(child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => AdaptiveShell(
              selectedIndex: selected,
              onSelected: (value) => setState(() => selected = value),
              transport: const SizedBox.shrink(),
              content: Align(
                alignment: Alignment.topLeft,
                child: OutlinedButton(
                  onPressed: () {},
                  child: Text('Page $selected'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<NavigationRail>(),
      isNotNull,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(find.text('Page 1'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(selected, 3);
    expect(find.text('Page 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<OutlinedButton>(),
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
}
