// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

class _ModuleRouteObserver extends NavigatorObserver {
  Route<dynamic>? last;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    last = route;
    super.didPush(route, previousRoute);
  }
}

void main() {
  for (final platform in [TargetPlatform.windows, TargetPlatform.android]) {
    testWidgets('module route preserves navigation and uses desktop atomic transition ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('module-route-')))!;
      addTearDown(() => root.delete(recursive: true));
      final observer = _ModuleRouteObserver();
      await _mount(tester, VisualPracticeModulesHome(root: root), observer: observer);
      final semantics = tester.ensureSemantics();
      try {
        await tester.tap(find.text('Energy Conversion Box'));
        // The Box loads its local preference asynchronously. Use the same
        // bounded real-I/O loading helper as the existing route regression,
        // rather than settling a continuously scheduled loading animation.
        await _loaded(tester, 'visual-box-canvas');
        final route = observer.last! as MaterialPageRoute<void>;
        expect(route.settings.name, 'play/visual-practice-labs/box');
        expect(route.maintainState, isTrue);
        if (platform == TargetPlatform.windows) {
          expect(route.transitionDuration, Duration.zero);
          expect(route.reverseTransitionDuration, Duration.zero);
          expect(route.allowSnapshotting, isFalse);
        } else {
          expect(route.transitionDuration, greaterThan(Duration.zero));
          expect(route.allowSnapshotting, isTrue);
        }
        expect(find.text('Your selected box is closed.'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(VisualPracticeModulesHome), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally { semantics.dispose(); debugDefaultTargetPlatformOverride = null; }
    });
  }

  testWidgets('Windows nested Box detailed style uses the same atomic Material route', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('box-nested-route-')))!;
    addTearDown(() => root.delete(recursive: true));
    final observer = _ModuleRouteObserver();
    try {
      await _mount(tester, VisualBoxPage(store: LocalModulePreferences(root), advancedBuilder: (_) => const Scaffold(body: Text('Nested detail fixture'))), observer: observer);
      await _loaded(tester, 'visual-box-canvas');
      await _tap(tester, 'Detailed 3D style');
      final route = observer.last! as MaterialPageRoute<void>;
      expect(route.settings.name, 'play/visual-practice-labs/box-3d');
      expect(route.transitionDuration, Duration.zero);
      expect(route.reverseTransitionDuration, Duration.zero);
      expect(route.allowSnapshotting, isFalse);
      expect(find.text('Nested detail fixture'), findsOneWidget);
    } finally { debugDefaultTargetPlatformOverride = null; }
  });

  testWidgets('save appearance proof finds the enabled button, not its tooltip wrapper', (tester) async {
    var saved = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(appBar: AppBar(actions: [
      IconButton(tooltip: 'Save appearance', onPressed: () => saved = true, icon: const Icon(Icons.save_outlined)),
    ]))));
    final save = find.byWidgetPredicate((widget) => widget is IconButton && widget.tooltip == 'Save appearance');
    expect(save, findsOneWidget);
    expect(tester.widget<IconButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    expect(saved, isTrue);
  });

  test(
    'stable exact box selection and bounded REBAL purpose/direction contract',
    () {
      final box = const BoxChoices().copyWith(
        style: BoxStyle.stoneCoffer,
        material: BoxMaterial.stone,
        texture: BoxTexture.stoneGrain,
        color: ModuleColor.blue,
      );
      expect(
        BoxChoices.decode(jsonEncode(box.toJson())).toJson(),
        box.toJson(),
      );
      expect(box.selection['object_id'], 'conversion-box-labs');
      expect((box.selection['appearance'] as Map)['style'], 'stone-coffer');
      expect(
        box.copyWith(color: ModuleColor.gold).selection['object_id'],
        box.selection['object_id'],
      );
      expect(
        BoxChoices.decode(jsonEncode({...box.toJson(), 'extra': 'bad'})).style,
        BoxStyle.classicChest,
      );
      expect(
        BoxChoices.decode(jsonEncode({...box.toJson(), 'texture': 'remote'}))
            .texture,
        BoxTexture.woodGrain,
      );
      final heal = const RebalChoices(
        purpose: RebalPurpose.healing,
        direction: RebalDirection.leftToRight,
      );
      expect(heal.visualColor.r, closeTo(.55, .00001));
      expect(heal.visualColor.b, closeTo(.85, .00001));
      expect(
        const RebalChoices(purpose: RebalPurpose.protection).visualColor,
        Colors.white,
      );
      expect(
        heal.copyWith(color: ModuleColor.blue).visualColor,
        ModuleColor.blue.color,
      );
      expect(
        RebalChoices.decode(jsonEncode(heal.toJson())).toJson(),
        heal.toJson(),
      );
      expect(heal.selection['object_id'], 'rebal-labs');
      expect(
        RebalChoices.decode(
          jsonEncode({...heal.toJson(), 'direction': 'wrong'}),
        ).direction,
        RebalDirection.rightToLeft,
      );
      final rightToLeft = heal.copyWith(direction: RebalDirection.rightToLeft);
      expect(rebalPath(0, heal).z, 1);
      expect(rebalPath(1, heal).z, 1);
      expect(rebalPath(.15, heal).segment, 'outside-down');
      expect(rebalPath(.75, heal).segment, 'feet-return');
      expect(rebalPath(.9, heal).segment, 'inner-return');
      expect(rebalPath(.9, heal).z, -1);
      for (final t in [.2, .3, .5, .7]) {
        expect(
          rebalPath(t, heal).x,
          closeTo(-rebalPath(t, rightToLeft).x, 1e-10),
        );
        expect(
          rebalPath(t, heal).y,
          closeTo(rebalPath(t, rightToLeft).y, 1e-10),
        );
        expect(
          rebalPath(t, heal).z,
          closeTo(rebalPath(t, rightToLeft).z, 1e-10),
        );
      }
      expect(() => rebalPath(-1, heal), throwsArgumentError);
    },
  );
  test(
    'module preference files separate, reject external path and symlink',
    () async {
      final root = await Directory.systemTemp.createTemp('visual-modules-');
      addTearDown(() => root.delete(recursive: true));
      final store = LocalModulePreferences(root);
      await store.saveBox(const BoxChoices(material: BoxMaterial.metal));
      await store.saveRebal(const RebalChoices(purpose: RebalPurpose.healing));
      expect((await store.loadBox()).material, BoxMaterial.metal);
      expect((await store.loadRebal()).purpose, RebalPurpose.healing);
      final box = File('${root.path}/visual-box-labs-v1.json');
      await box.writeAsString('x' * 4097);
      expect((await store.loadBox()).material, BoxMaterial.wood);
      await box.delete();
      final target = await File('${root.path}/protected')
          .writeAsString('intact');
      await Link(box.path).create(target.path);
      expect((await store.loadBox()).material, BoxMaterial.wood);
      await expectLater(
        store.saveBox(const BoxChoices()),
        throwsA(isA<FileSystemException>()),
      );
      expect(await target.readAsString(), 'intact');
      expect((await store.loadRebal()).purpose, RebalPurpose.healing);
    },
  );
  testWidgets('All lightweight practice routes remain clickable above compact system navigation at 200 percent', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('labs-compact-buttons-')))!;
    addTearDown(() => root.delete(recursive: true));
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (route, canvas, control) in [
      ('Energy Ball', 'visual-practice-canvas', find.byKey(const Key('visual-reset'))),
      ('Energy Conversion Box', 'visual-box-canvas', find.widgetWithText(OutlinedButton, 'Reset')),
      ('REBAL circulation', 'visual-rebal-canvas', find.byTooltip('Reset')),
      ('Seven chakra centers', 'center-canvas', find.byKey(const Key('center-next'))),
    ]) {
      await _mount(tester, LightweightVisualPracticeHome(root: root));
      tester.view.physicalSize = const Size(600, 320);
      tester.view.padding = const FakeViewPadding(right: 48, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(right: 48, bottom: 24);
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pump();
      final entry = find.text(route);
      if (entry.evaluate().isEmpty) await tester.scrollUntilVisible(entry, 120);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      expect(entry.hitTestable(), findsOneWidget);
      expect(tester.getRect(entry).bottom, lessThanOrEqualTo(296));
      await tester.tap(entry.hitTestable());
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && control.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(control, findsOneWidget, reason: '$route ($canvas)');
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      expect(control.hitTestable(), findsOneWidget, reason: route);
      expect(tester.getRect(control).bottom, lessThanOrEqualTo(296), reason: route);
      expect(tester.getRect(control).right, lessThanOrEqualTo(552), reason: route);
      await tester.tap(control.hitTestable());
      await tester.pump();
      expect(tester.takeException(), isNull, reason: route);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'module selector navigates to Box; same selection survives actions and save/reopen',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('visual-box-widget-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      await _mount(tester, VisualPracticeModulesHome(root: root));
      expect(find.byKey(const Key('visual-practice-guide')), findsNothing);
      await tester.tap(find.text('Energy Conversion Box'));
      await _loaded(tester, 'visual-box-canvas');
      expect(find.text('Your selected box is closed.'), findsOneWidget);
      expect(find.text('Use Save to keep your appearance.'), findsOneWidget);
      await _tap(tester, 'Stone coffer');
      await _tap(tester, 'Metal');
      await _tap(tester, 'Brushed');
      await _tap(tester, 'Blue');
      await tester.tap(find.text('Open selected box'));
      await tester.pumpAndSettle();
      expect(find.text('The same box is open.'), findsOneWidget);
      await _tap(tester, 'Place symbolic concern');
      expect(find.text('Symbol placed inside the box.'), findsOneWidget);
      await _tap(tester, 'Close securely');
      expect(find.text('The same box is securely closed.'), findsOneWidget);
      await _tap(tester, 'Turn away');
      expect(
        find.text('Box remains closed; turn away and settle.'),
        findsOneWidget,
      );
      final material = find.widgetWithText(ChoiceChip, 'Metal');
      await tester.scrollUntilVisible(
        material,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<ChoiceChip>(material).selected, isTrue);
      expect(tester.widget<ChoiceChip>(material).onSelected, isNull);
      await _saveAndWait(tester, () => tester.tap(find.byTooltip('Save appearance')));
      final data = await tester.runAsync(LocalModulePreferences(root).loadBox);
      expect(data!.style, BoxStyle.stoneCoffer);
      expect(data.material, BoxMaterial.metal);
      expect(data.texture, BoxTexture.brushed);
      expect(data.color, ModuleColor.blue);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await _mount(tester, VisualBoxPage(store: LocalModulePreferences(root)));
      await _loaded(tester, 'visual-box-canvas');
      final style = find.widgetWithText(ChoiceChip, 'Stone coffer');
      await tester.scrollUntilVisible(
        style,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<ChoiceChip>(style).selected, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'REBAL visual-purpose color, direction, reduced motion, save and restore',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('visual-rebal-widget-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      await _mount(tester, VisualPracticeModulesHome(root: root));
      await tester.tap(find.text('REBAL circulation'));
      await _loaded(tester, 'visual-rebal-canvas');
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Start circulation'),
            )
            .onPressed,
        isNull,
      );
      await _tap(tester, 'Healing (suggested purple)');
      await _tap(tester, 'Blue');
      await _tap(tester, 'Left to right');
      await _tap(tester, 'Abstract');
      await _saveAndWait(tester, () => _tap(tester, 'Save appearance'));
      final p = await tester.runAsync(LocalModulePreferences(root).loadRebal);
      expect(p!.purpose, RebalPurpose.healing);
      expect(p.color, ModuleColor.blue);
      expect(p.direction, RebalDirection.leftToRight);
      expect(p.representation, Representation.abstract);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await _mount(
        tester,
        VisualRebalPage(store: LocalModulePreferences(root)),
      );
      await _loaded(tester, 'visual-rebal-canvas');
      final direction = find.widgetWithText(ChoiceChip, 'Left to right');
      await tester.scrollUntilVisible(
        direction,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<ChoiceChip>(direction).selected, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _mount(WidgetTester tester, Widget child, {NavigatorObserver? observer}) async {
  tester.view.physicalSize = const Size(480, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: child,
      navigatorObservers: [if (observer != null) observer],
    ),
  );
  await tester.pump();
}

Future<void> _loaded(WidgetTester tester, String key) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 30 && find.byKey(Key(key)).evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump();
    }
  });
  await tester.pumpAndSettle();
  expect(find.byKey(Key(key)), findsOneWidget);
}

Future<void> _tap(
  WidgetTester tester,
  String label, [
  double scroll = 220,
]) async {
  final item = find.text(label);
  await tester.scrollUntilVisible(
    item,
    scroll,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(item);
  await tester.pumpAndSettle();
}

/// The actual save can outlast a frame or a fixed delay under concurrent I/O.
/// Await its public completion message before reading the on-disk preferences.
Future<void> _saveAndWait(
  WidgetTester tester,
  Future<void> Function() tapSave,
) async {
  final saved = find.text('Appearance saved on this device.');
  final failed = find.text('Could not read or save appearance. Try again.');
  expect(saved, findsNothing);
  await tester.runAsync(() async {
    await tapSave();
    final deadline = Stopwatch()..start();
    while (saved.evaluate().isEmpty &&
        failed.evaluate().isEmpty &&
        deadline.elapsed < const Duration(seconds: 5)) {
      // Allow the real async flush + rename to complete, then observe UI.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump();
    }
    expect(failed, findsNothing);
    expect(saved, findsOneWidget);
  });
}
