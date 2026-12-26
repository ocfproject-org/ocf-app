// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

void main() {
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
  testWidgets(
    'module selector navigates to Box; same selection survives actions and save/reopen',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('visual-box-widget-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      await _mount(tester, VisualPracticeModulesHome(root: root));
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
      await tester.runAsync(() async {
        await _tap(tester, 'Save appearance');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await tester.pump();
      });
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
      await tester.runAsync(() async {
        await _tap(tester, 'Save appearance');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await tester.pump();
      });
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

Future<void> _mount(WidgetTester tester, Widget child) async {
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
