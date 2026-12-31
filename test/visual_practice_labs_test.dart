// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/visual_practice_labs.dart';

void main() {
  test('normal configuration never exposes native Labs feature', () async {
    expect(visualPracticeLabsBuild, isFalse);
    expect(await installedVisualPracticeLabs(), isFalse);
  });
  test(
    'bounded appearance round trips the stable selection, rejects tamper',
    () {
      final prefs = const VisualPracticePreferences().copyWith(
        color: BallColor.lilac,
        size: BallSize.spacious,
        density: .7,
        motion: false,
      );
      final data = prefs.toJson();
      final got = VisualPracticePreferences.decode(jsonEncode(data));
      expect(got.toJson(), data);
      expect(got.appearanceSelection()['object_id'], 'energy-ball-labs');
      expect(
        got.copyWith(color: BallColor.blue).appearanceSelection()['object_id'],
        got.appearanceSelection()['object_id'],
      );
      expect(
        VisualPracticePreferences.decode(jsonEncode({...data, 'density': 2}))
            .color,
        BallColor.gold,
      );
      expect(
        VisualPracticePreferences.decode(
          jsonEncode({...data, 'path': '/tmp/foreign'}),
        ).color,
        BallColor.gold,
      );
      expect(
        VisualPracticePreferences.decode(
          jsonEncode({
            ...data,
            'selection': {'asset': 'https://example.org'},
          }),
        ).color,
        BallColor.gold,
      );
    },
  );
  test(
    'local preferences remain isolated, bounded, atomic and refuse links',
    () async {
      final root = await Directory.systemTemp.createTemp('visual-prefs-');
      addTearDown(() => root.delete(recursive: true));
      final a = await Directory('${root.path}/labs').create();
      final b = await Directory('${root.path}/preview').create();
      final store = LocalVisualPracticePreferences(a);
      await store.save(const VisualPracticePreferences(color: BallColor.green));
      expect((await store.load()).color, BallColor.green);
      expect(
        (await LocalVisualPracticePreferences(b).load()).color,
        BallColor.gold,
      );
      expect(await b.list().toList(), isEmpty);
      final path = File('${a.path}/visual-practice-labs-v1.json');
      await path.writeAsString('x' * 2050);
      expect((await store.load()).color, BallColor.gold);
      await path.delete();
      final unrelated = await File('${b.path}/unrelated')
          .writeAsString('intact');
      await Link(path.path).create(unrelated.path);
      expect((await store.load()).color, BallColor.gold);
      await expectLater(
        store.save(const VisualPracticePreferences()),
        throwsA(isA<FileSystemException>()),
      );
      expect(await unrelated.readAsString(), 'intact');
    },
  );
  testWidgets(
    'manual retained and withdrawal paths, explicit no image, save and reload',
    (tester) async {
      final root = await tester.runAsync(
        () => Directory.systemTemp.createTemp('visual-page-'),
      );
      addTearDown(() => root!.delete(recursive: true));
      final store = LocalVisualPracticePreferences(root!);
      tester.view.physicalSize = const Size(480, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> mount({String lang = 'en'}) async {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(lang),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
              home: VisualPracticeLabsPage(store: store),
            ),
          );
          for (
            var i = 0;
            i < 20 &&
                find
                    .byKey(const Key('visual-practice-canvas'))
                    .evaluate()
                    .isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        await tester.pumpAndSettle();
      }

      Future<void> tap(String text) async {
        final findText = find.text(text);
        await tester.scrollUntilVisible(
          findText,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(findText);
        await tester.pumpAndSettle();
      }

      await mount();
      expect(find.text('Small sun at heart center'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      final fullscreen = find.byTooltip('Fullscreen / controls');
      final play = find.byKey(const Key('visual-play-pause'));
      await tester.tap(fullscreen);
      await tester.pump();
      final canvas = find.byKey(const Key('visual-practice-canvas'));
      final element = tester.element(canvas);
      final bounds = tester.getRect(canvas);
      await tester.pump(const Duration(seconds: 4));
      expect(fullscreen.hitTestable(), findsNothing);
      expect(play.hitTestable(), findsNothing);
      expect(tester.element(canvas), same(element));
      expect(tester.getRect(canvas), bounds);
      await tester.tapAt(bounds.center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(fullscreen.hitTestable(), findsOneWidget);
      await tester.tap(fullscreen);
      await tester.pump();
      expect(find.text('Ready'), findsOneWidget);
      await tap('Manual steps');
      await tap('Expand around body');
      expect(find.text('Whole body surrounded'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('visual-play-pause')))
            .onPressed,
        isNull,
      );
      await tap('Keep established');
      expect(find.text('Same sphere kept established'), findsOneWidget);
      await tap('Draw back through heart');
      expect(find.text('Visualization withdrawn'), findsOneWidget);
      await tester.tap(find.byKey(const Key('visual-reset')));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tap('No image');
        for (var i = 0; i < 15; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      expect((await tester.runAsync(store.load))!.color, BallColor.none);
      expect(find.text('Appearance saved on this device.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await mount(lang: 'es');
      final option = find.widgetWithText(ChoiceChip, 'Sin imagen');
      await tester.scrollUntilVisible(
        option,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<ChoiceChip>(option).selected, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'automatic Play/Pause resumes exact stage; safe persistent controls at large text',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('visual-ux-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                padding: const EdgeInsets.only(bottom: 32),
                viewPadding: const EdgeInsets.only(bottom: 32),
              ),
              child: child!,
            ),
            home: VisualPracticeLabsPage(
              store: LocalVisualPracticePreferences(root),
            ),
          ),
        );
        for (
          var i = 0;
          i < 25 &&
              find.byKey(const Key('visual-play-pause')).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      final play = find.byKey(const Key('visual-play-pause')),
          reset = find.byKey(const Key('visual-reset'));
      expect(tester.getRect(play).bottom, lessThanOrEqualTo(608));
      expect(tester.getRect(reset).bottom, lessThanOrEqualTo(608));
      expect(find.byTooltip('Save appearance'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.text('Ready'), findsOneWidget);
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 100));
      expect(find.text('Expanding around whole body'), findsOneWidget);
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Expanding around whole body'), findsOneWidget);
      expect(find.text('Paused — visual held'), findsOneWidget);
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 160));
      expect(find.text('Turning — sphere established'), findsOneWidget);
      expect(find.text('Same sphere kept established'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(find.text('Paused — visual held'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Paused — visual held'), findsOneWidget);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(find.text('Small sun at heart center'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'state-specific available hints follow paused expansion and withdrawal, then reset ready',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('visual-next-state-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.physicalSize = const Size(480, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: VisualPracticeLabsPage(
              store: LocalVisualPracticePreferences(root),
            ),
          ),
        );
        for (
          var i = 0;
          i < 25 &&
              find.byKey(const Key('visual-play-pause')).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      final play = find.byKey(const Key('visual-play-pause')),
          reset = find.byKey(const Key('visual-reset'));
      String hint() =>
          tester.widget<Text>(find.byKey(const Key('visual-next-stage'))).data!;
      expect(find.text('Ready'), findsOneWidget);
      expect(hint(), 'Next: Play to expand the sphere');
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 100));
      expect(hint(), 'Expansion in progress. Pause to hold it.');
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(hint(), 'Play to resume expansion');
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 160));
      expect(
        hint(),
        'Pause or Keep to hold the sphere; withdrawal is optional.',
      );
      await tester.tap(play);
      await tester.pump();
      expect(hint(), 'Play to turn, Keep to hold, or Withdraw.');
      final withdraw = find.text('Draw back through heart');
      await tester.ensureVisible(withdraw);
      await tester.tap(withdraw);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(hint(), 'Withdrawal in progress. Pause to hold it.');
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(hint(), 'Play to resume withdrawal');
      expect(find.text('Drawing back through heart'), findsOneWidget);
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Finished — withdrawn'), findsOneWidget);
      expect(hint(), 'Reset to start again');
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(hint(), 'Next: Play to expand the sphere');
      expect(tester.takeException(), isNull);
    },
  );
}
