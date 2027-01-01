// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';
import 'package:ocf_preview/visual_practice_centers.dart';
import 'package:ocf_preview/visual_practice_labs.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

void main() {
  test('seven source anchors and stable independent appearance identities', () {
    expect(SymbolicCenter.values.map((c) => (c.id, c.z)), [
      ('chakra-root', -.60),
      ('chakra-sacral', -.36),
      ('chakra-solar-plexus', -.08),
      ('chakra-heart', .22),
      ('chakra-throat', .48),
      ('chakra-third-eye', .78),
      ('chakra-crown', 1.0),
    ]);
    var p = CenterPreferences(mode: CenterSequenceMode.progressive);
    expect(p.sequence, SymbolicCenter.values);
    expect(p.motion, isFalse);
    for (final c in SymbolicCenter.values) {
      final custom = CenterAppearance(
        color: CenterColor.values[c.index + 1],
        material: CenterMaterial.translucent,
        texture: CenterTexture.subtleRays,
      );
      p = p.copyWith(center: c, appearance: custom);
      expect(custom.selection(c)['object_id'], c.id);
      expect(
        custom.selection(c)['appearance'],
        containsPair('style', 'abstract-field'),
      );
    }
    expect(
      CenterPreferences.decode(jsonEncode(p.toJson())).toJson(),
      p.toJson(),
    );
    expect(
      p
          .copyWith(
            mode: CenterSequenceMode.individual,
            individual: SymbolicCenter.heart,
          )
          .sequence,
      [SymbolicCenter.heart],
    );
    for (final c in SymbolicCenter.values) {
      expect(p.appearances[c]!.color, CenterColor.values[c.index + 1]);
    }
    final forged = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    forged['centers']['chakra-root']['selection']['object_id'] = 'chakra-heart';
    expect(
      CenterPreferences.decode(jsonEncode(forged)).mode,
      CenterSequenceMode.individual,
    );
    expect(
      CenterPreferences.decode(jsonEncode({...p.toJson(), 'external': 'bad'}))
          .mode,
      CenterSequenceMode.individual,
    );
    expect(
      CenterPreferences.decode('invalid')
          .appearances[SymbolicCenter.root]!
          .color,
      CenterColor.traditional,
    );
  });

  test('local center prefs bounded, isolated and refuse links', () async {
    final root = await Directory.systemTemp.createTemp('visual-centers-local-');
    addTearDown(() => root.delete(recursive: true));
    final store = LocalCenterPreferences(root);
    final separate = LocalModulePreferences(root);
    await separate.saveBox(const BoxChoices(material: BoxMaterial.stone));
    final p = CenterPreferences(motion: true).copyWith(
      center: SymbolicCenter.crown,
      appearance: const CenterAppearance(color: CenterColor.violet),
    );
    await store.save(p);
    expect((await store.load()).toJson(), p.toJson());
    expect((await separate.loadBox()).material, BoxMaterial.stone);
    final file = File('${root.path}/visual-centers-labs-v2.json');
    await file.writeAsString('x' * 8193);
    expect((await store.load()).motion, isFalse);
    await file.delete();
    final target = await File('${root.path}/unrelated').writeAsString('keep');
    await Link(file.path).create(target.path);
    await expectLater(store.save(p), throwsA(isA<FileSystemException>()));
    expect((await store.load()).motion, isFalse);
    expect(await target.readAsString(), 'keep');
  });

  testWidgets(
    'actual ordinary qualification Play entry is gated and opens silent visual practice without engine',
    (t) async {
      final root = await _temp(t);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      await t.runAsync(() async {
        await welcome.dismiss();
        await stereo.dismiss();
      });
      Widget page(bool marked) => ListeningPage(
        visualPracticeLabs: marked,
        createEngine: () => throw StateError('intentionally unavailable'),
        openLibrary: () async => ManagedLibrary(root),
        welcome: welcome,
        stereoPrompt: stereo,
        themeMode: ThemeMode.system,
        onThemeChanged: null,
      );
      await _mount(t, page(false));
      await t.pumpAndSettle();
      final entry = find.widgetWithText(
        OutlinedButton,
        'Visual practice',
      );
      expect(entry, findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await _mount(t, page(true));
      await t.runAsync(() async {
        for (var i = 0; i < 50; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.pump();
          if (entry.evaluate().isNotEmpty &&
              t.widget<OutlinedButton>(entry).onPressed != null)
            break;
        }
      });
      await t.scrollUntilVisible(
        entry,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(entry);
      await t.pumpAndSettle();
      expect(t.widget<OutlinedButton>(entry).onPressed, isNotNull);
      await t.tap(entry);
      await t.pumpAndSettle();
      final centers = find.text('Seven chakra centers');
      await t.scrollUntilVisible(
        centers,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(centers);
      await t.pumpAndSettle();
      await t.tap(centers);
      await _loaded(t);
      expect(_painter(t).center, SymbolicCenter.root);
      expect(t.takeException(), isNull);
      // Leave the real app route without persisting any practice data.
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'actual Labs route manually steps, holds, resets and reopens saved per-center choices',
    (t) async {
      final root = await _temp(t);
      final store = LocalCenterPreferences(root);
      await _mount(t, VisualPracticeModulesHome(root: root));
      await t.tap(find.text('Seven chakra centers'));
      await _loaded(t);
      expect(_painter(t).center, SymbolicCenter.root);
      expect(_painter(t).clock.value, 0);
      expect(_painter(t).appearance.color, CenterColor.traditional);
      await _choice(t, 'All seven (timed or manual)');
      await _choice(t, 'Red');
      await _choice(t, 'Translucent');
      await _choice(t, 'Subtle rays');
      await _top(t);
      expect(_painter(t).appearance.color, CenterColor.red);
      expect(_painter(t).appearance.material, CenterMaterial.translucent);
      expect(_painter(t).appearance.texture, CenterTexture.subtleRays);
      // Go to the next center via persistent bottom controls while scrolled.
      await t.tap(find.byKey(const Key('center-next')));
      await t.pumpAndSettle();
      await _choice(t, 'Orange');
      await t.runAsync(() async {
        await t.tap(find.byTooltip('Save appearance'));
        for (
          var i = 0;
          i < 50 &&
              !await File('${root.path}/visual-centers-labs-v2.json').exists();
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.pump();
        }
        await t.pump();
      });
      final saved = (await t.runAsync(store.load))!;
      expect(saved.appearances[SymbolicCenter.root]!.color, CenterColor.red);
      expect(
        saved.appearances[SymbolicCenter.sacral]!.color,
        CenterColor.orange,
      );
      expect(
        saved.appearances[SymbolicCenter.root]!.texture,
        CenterTexture.subtleRays,
      );
      await t.tap(find.byKey(const Key('center-reset')));
      await t.pumpAndSettle();
      await _top(t);
      expect(_painter(t).center, SymbolicCenter.root);
      expect(_painter(t).appearance.color, CenterColor.red);
      for (final center in SymbolicCenter.values.skip(1)) {
        await t.tap(find.byKey(const Key('center-next')));
        await t.pump();
        expect(_painter(t).center, center);
      }
      expect(
        t.widget<IconButton>(find.byKey(const Key('center-next'))).onPressed,
        isNull,
      );
      await t.tap(find.byKey(const Key('center-reset')));
      await t.pumpAndSettle();
      expect(_painter(t).center, SymbolicCenter.root);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await _mount(t, VisualCentersPage(store: store));
      await _loaded(t);
      expect(_painter(t).appearance.color, CenterColor.red);
      await t.tap(find.byKey(const Key('center-next')));
      await t.pumpAndSettle();
      expect(_painter(t).appearance.color, CenterColor.orange);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'individual crown with abstract view preserves identity through color and texture',
    (t) async {
      final root = await _temp(t);
      final store = LocalCenterPreferences(root);
      await _mount(t, VisualCentersPage(store: store));
      await _loaded(t);
      await _choice(t, 'Crown');
      await _top(t);
      expect(_painter(t).center, SymbolicCenter.crown);
      expect(
        t.widget<IconButton>(find.byKey(const Key('center-next'))).onPressed,
        isNull,
      );
      final neutral = await _pixels(t);
      await _choice(t, 'Violet');
      await _top(t);
      expect(_painter(t).center.id, 'chakra-crown');
      final violet = await _pixels(t);
      expect(listEquals(neutral, violet), isFalse);
      await _choice(t, 'Soft light');
      await _top(t);
      final light = await _pixels(t);
      expect(listEquals(violet, light), isFalse);
      await _choice(t, 'Soft flow');
      await _top(t);
      final flow = await _pixels(t);
      expect(listEquals(light, flow), isFalse);
      await _choice(t, 'Abstract');
      await _top(t);
      expect(_painter(t).representation, CenterRepresentation.abstract);
      expect(_painter(t).center, SymbolicCenter.crown);
      expect(listEquals(flow, await _pixels(t)), isFalse);
      await _choice(t, 'No image');
      await _top(t);
      expect(find.byKey(const Key('center-canvas')), findsNothing);
      expect(find.byKey(const Key('center-no-image')), findsOneWidget);
      await _choice(t, 'Illustrated');
      await _top(t);
      expect(_painter(t).appearance.color, CenterColor.violet);
      expect(listEquals(flow, await _pixels(t)), isTrue);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'motion starts only on request, freezes exactly on pause/background/system reduction',
    (t) async {
      final root = await _temp(t);
      final store = LocalCenterPreferences(root);
      await t.runAsync(
        () => store.save(
          CenterPreferences(motion: true, mode: CenterSequenceMode.progressive),
        ),
      );
      await _mount(t, VisualCentersPage(store: store));
      await _loaded(t);
      expect(_painter(t).clock.value, 0);
      final initialPixels = await _pixels(t);
      await t.pump(const Duration(seconds: 3));
      expect(_painter(t).clock.value, 0);
      await t.tap(find.byKey(const Key('center-toggle')));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(_painter(t).clock.value, greaterThan(0));
      expect(_painter(t).scale, inInclusiveRange(.97, 1.03));
      expect(listEquals(initialPixels, await _pixels(t)), isFalse);
      await t.tap(find.byKey(const Key('center-toggle')));
      await t.pump();
      final held = _painter(t).clock.value;
      final heldPixels = await _pixels(t);
      await t.pump(const Duration(seconds: 20));
      expect(_painter(t).clock.value, held);
      expect(listEquals(heldPixels, await _pixels(t)), isTrue);
      expect(_painter(t).center, SymbolicCenter.root);
      await t.tap(find.byKey(const Key('center-toggle')));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(_painter(t).clock.value, isNot(held));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      final backgroundHeld = _painter(t).clock.value;
      await t.pump(const Duration(seconds: 20));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(_painter(t).clock.value, backgroundHeld);
      await t.tap(find.byKey(const Key('center-reset')));
      await t.pump();
      expect(_painter(t).clock.value, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();

      await _mount(t, VisualCentersPage(store: store), still: true);
      await _loaded(t);
      await t.tap(find.byKey(const Key('center-toggle')));
      await t.pump();
      await t.pump(const Duration(seconds: 20));
      expect(_painter(t).clock.value, 0);
      expect(find.textContaining('Static practice'), findsOneWidget);
      await t.tap(find.byKey(const Key('center-next')));
      await t.pump();
      expect(_painter(t).center, SymbolicCenter.sacral);
      expect(t.takeException(), isNull);
    },
  );

  for (final (locale, language) in const [
    (Locale('en'), 'en'),
    (Locale('es'), 'es'),
    (Locale('pt', 'BR'), 'pt'),
    (Locale('fr'), 'fr'),
  ]) {
    testWidgets(
      '$language 320px/200% 3-button safe-area static and no-image route',
      (t) async {
        final root = await _temp(t);
        final store = LocalCenterPreferences(root);
        await t.runAsync(
          () => store.save(
            CenterPreferences(
              mode: CenterSequenceMode.progressive,
              representation: CenterRepresentation.none,
            ),
          ),
        );
        final c = CenterCopy(VisualPracticeCopy(language));
        await _mount(
          t,
          VisualPracticeModulesHome(root: root),
          locale: locale,
          small: true,
          still: true,
        );
        await t.scrollUntilVisible(
          find.text(c.title),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(find.text(c.title));
        await t.pumpAndSettle();
        await t.tap(find.text(c.title));
        await _loaded(t, key: 'center-no-image');
        expect(find.byKey(const Key('center-canvas')), findsNothing);
        expect(find.text(c.noImage), findsOneWidget);
        expect(
          find.text(
            '${c.centerName(SymbolicCenter.root)} — ${c.centerReference(SymbolicCenter.root)}',
          ),
          findsOneWidget,
        );
        for (final key in [
          'center-previous',
          'center-toggle',
          'center-reset',
          'center-next',
        ]) {
          final r = t.getRect(find.byKey(Key(key)));
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(320));
          expect(r.bottom, lessThanOrEqualTo(592));
        }
        await t.tap(find.byKey(const Key('center-toggle')));
        await t.pump();
        expect(find.textContaining(c.staticActive), findsOneWidget);
        await t.tap(find.byKey(const Key('center-next')));
        await t.pump();
        expect(
          find.text(
            '${c.centerName(SymbolicCenter.sacral)} — ${c.centerReference(SymbolicCenter.sacral)}',
          ),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('center-toggle')));
        await t.pumpAndSettle();
        expect(find.textContaining(c.base.paused), findsOneWidget);
        await t.tap(find.byKey(const Key('center-reset')));
        await t.pumpAndSettle();
        expect(find.textContaining(c.base.ready), findsOneWidget);
        expect(t.takeException(), isNull);
        // Real Flutter raster at the same small/large-text layout, with
        // animation allowed. This is not an Android hardware claim.
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        await t.runAsync(() => store.save(CenterPreferences(motion: true)));
        await _mount(
          t,
          VisualCentersPage(store: store),
          locale: locale,
          small: true,
        );
        await _loaded(t);
        final before = await _pixels(t);
        await t.tap(find.byKey(const Key('center-toggle')));
        await t.pump();
        await t.pump(const Duration(seconds: 2));
        expect(listEquals(before, await _pixels(t)), isFalse);
        for (final key in [
          'center-previous',
          'center-toggle',
          'center-reset',
          'center-next',
        ]) {
          final r = t.getRect(find.byKey(Key(key)));
          expect(r.right, lessThanOrEqualTo(320));
          expect(r.bottom, lessThanOrEqualTo(592));
        }
        await t.tap(find.byKey(const Key('center-toggle')));
        await t.pump();
        final stillPixels = await _pixels(t);
        await t.pump(const Duration(seconds: 3));
        expect(listEquals(stillPixels, await _pixels(t)), isTrue);
        expect(t.takeException(), isNull);
      },
    );
  }
}

CenterPainter _painter(WidgetTester t) =>
    t.widget<CustomPaint>(find.byKey(const Key('center-canvas'))).painter!
        as CenterPainter;

Future<Directory> _temp(WidgetTester t) async {
  final d = (await t.runAsync(
    () => Directory.systemTemp.createTemp('center-widget-'),
  ))!;
  addTearDown(() => d.delete(recursive: true));
  return d;
}

Future<void> _mount(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en'),
  bool small = false,
  bool still = false,
}) async {
  t.view.physicalSize = small ? const Size(320, 640) : const Size(480, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          textScaler: TextScaler.linear(small ? 2 : 1),
          padding: small ? const EdgeInsets.only(bottom: 48) : EdgeInsets.zero,
          viewPadding: small
              ? const EdgeInsets.only(bottom: 48)
              : EdgeInsets.zero,
        ),
        child: child!,
      ),
      home: child,
    ),
  );
  await t.pump();
}

Future<void> _loaded(WidgetTester t, {String key = 'center-canvas'}) async {
  await t.runAsync(() async {
    for (var i = 0; i < 50 && find.byKey(Key(key)).evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await t.pump();
    }
  });
  await t.pumpAndSettle();
  expect(find.byKey(Key(key)), findsOneWidget);
}

Future<void> _choice(WidgetTester t, String label) async {
  final f = find.widgetWithText(ChoiceChip, label);
  await t.scrollUntilVisible(f, 220, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
  expect(t.widget<ChoiceChip>(f).selected, isTrue);
}

Future<void> _top(WidgetTester t) async {
  // Advanced controls add real scroll extent. Return to the first visible
  // canvas/placeholder rather than assuming one fixed scroll distance.
  final scroll = find.byType(Scrollable).first;
  final first = find.byKey(const Key('center-canvas'));
  final none = find.byKey(const Key('center-no-image'));
  for (
    var i = 0;
    i < 8 && first.evaluate().isEmpty && none.evaluate().isEmpty;
    i++
  ) {
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await t.pumpAndSettle();
  }
  final target = first.evaluate().isNotEmpty ? first : none;
  await t.scrollUntilVisible(target, -240, scrollable: scroll);
  await t.ensureVisible(target);
  await t.pumpAndSettle();
}

Future<Uint8List> _pixels(WidgetTester t) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('center-render-boundary')),
  );
  return (await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
      return Uint8List.fromList(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  }))!;
}
