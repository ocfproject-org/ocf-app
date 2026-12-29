// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/lightweight_art.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_practice_centers.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

void main() {
  testWidgets(
    'phone portrait opens saved Simple centers and REBAL with their full controls',
    (t) async {
      final out = Platform.environment['OCF_LIGHT_ROUTES'];
      final root = (await t.runAsync(() async {
        if (out != null) {
          final fonts = Platform.environment['OCF_LIGHT_FONTS']!;
          final loader = FontLoader('Roboto');
          for (final variant in ['Regular', 'Medium', 'Bold']) {
            final bytes = await File('$fonts/Roboto-$variant.ttf')
                .readAsBytes();
            loader.addFont(Future.value(ByteData.sublistView(bytes)));
          }
          final symbols = File(
            '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
          );
          if (await symbols.exists()) {
            loader.addFont(
              Future.value(ByteData.sublistView(await symbols.readAsBytes())),
            );
          }
          await loader.load();
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
        }
        final dir = await Directory.systemTemp.createTemp('ocf-light-routes-');
        const scene = EnergySceneSettings(quality: SceneQuality.simple);
        await LocalCenterPreferences(dir).save(CenterPreferences(scene: scene));
        await LocalModulePreferences(dir)
            .saveRebal(const RebalChoices(scene: scene));
        await PracticePlate.watch(HumanoidPose.seated).load();
        return dir;
      }))!;
      addTearDown(() => root.delete(recursive: true));
      t.view.physicalSize = const Size(864, 1832);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final centers in [true, false]) {
        final key = centers ? 'center-canvas' : 'visual-rebal-canvas';
        final target = find.byKey(Key(key));
        const surface = Key('practice-capture');
        await t.pumpWidget(
          RepaintBoundary(
            key: surface,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: ocfTheme(Brightness.dark),
              home: centers
                  ? VisualCentersPage(store: LocalCenterPreferences(root))
                  : VisualRebalPage(store: LocalModulePreferences(root)),
            ),
          ),
        );
        await t.runAsync(() async {
          for (var i = 0; i < 80 && target.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await t.pump();
          }
        });
        await t.pumpAndSettle();
        expect(target, findsOneWidget);
        expect(t.takeException(), isNull);
        expect(PracticePlate.watch(HumanoidPose.seated).ready, isTrue);
        expect(t.getSize(target).shortestSide, greaterThan(300));
        if (out != null) {
          final boundary = t.renderObject<RenderRepaintBoundary>(
            find.byKey(surface),
          );
          await t.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            await File('$out/$key.png')
                .writeAsBytes(data!.buffer.asUint8List());
          });
        }
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
