// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/visual_energy_scene.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_scene_cues.dart';
import 'package:ocf_preview/visual_practice_centers.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

void main() {
  test('typed cue timeline deterministic seek and independently targeted animation', () {
    final track = VisualCueTrack.decode(sampleVisualCueScript);
    expect(
      VisualCueTrack.decode(jsonEncode(track.toJson())).toJson(),
      track.toJson(),
    );
    final a = track.frameAt(2500);
    expect(a.selected, CueCenter.root);
    expect(a.strengths[CueCenter.root], closeTo(.675, 1e-10));
    final b = track.frameAt(3500);
    expect(b.selected, CueCenter.heart);
    expect(b.strengths[CueCenter.heart], closeTo(.675, 1e-10));
    expect(b.motionElapsedMs[CueCenter.heart], 500);
    expect(b.motionElapsedMs[CueCenter.sacral], 0);
    expect(track.frameAt(4000).overlay, isTrue);
    expect(track.frameAt(6400).colors[CueCenter.throat], CueColor.white);
    expect(track.frameAt(8000).pose, HumanoidPose.supine);
    expect(track.frameAt(11500).motionElapsedMs[CueCenter.crown], 2000);
    expect(track.frameAt(12000).motionElapsedMs[CueCenter.crown], 2000);
    expect(track.frameAt(12000).strengths[CueCenter.throat], 0);
    expect(track.frameAt(3500).strengths, b.strengths);
    expect(track.frameAt(-1).positionMs, 0);
    expect(track.frameAt(100000).positionMs, 12000);
    expect(b.vortices((v) => v.id).where((v) => v.active).single.index, 3);
    expect(
      b
          .vortices((v) => v.id, reducedMotion: true)
          .every((v) => v.phaseOverride == 0),
      isTrue,
    );
  });
  test('cue decoder rejects arbitrary code/media, unknown targets, disorder and oversized tracks', () {
    final base = VisualCueTrack.decode(sampleVisualCueScript).toJson();
    Map<String, dynamic> row(Map<String, dynamic> v) => {
      ...base,
      'cues': [v],
    };
    for (final data in [
      {...base, 'audio_bed': 'foo'},
      row({'at_ms': 0, 'action': 'execute', 'code': 'evil'}),
      row({'at_ms': 0, 'action': 'select', 'center': 'unknown'}),
      row({
        'at_ms': 0,
        'action': 'pose',
        'pose': 'seated',
        'url': 'https://invalid',
      }),
      row({
        'at_ms': 11000,
        'action': 'transition',
        'center': 'chakra-root',
        'strength': 1,
        'duration_ms': 2000,
      }),
      {
        ...base,
        'cues': [
          {'at_ms': 2, 'action': 'rebal', 'enabled': true},
          {'at_ms': 1, 'action': 'rebal', 'enabled': false},
        ],
      },
      {
        ...base,
        'cues': List.filled(513, {
          'at_ms': 0,
          'action': 'rebal',
          'enabled': true,
        }),
      },
    ]) {
      expect(
        () => VisualCueTrack.decode(jsonEncode(data)),
        throwsFormatException,
      );
    }
    expect(() => VisualCueTrack.decode('x' * 65537), throwsFormatException);
  });
  test('session position, pause, seek, manual override, reset and no image are independent of bed', () {
    final b = VisualCuePlayback(VisualCueTrack.decode(sampleVisualCueScript));
    b.transport(positionMs: 3500, playing: true);
    expect(b.frame!.selected, CueCenter.heart);
    b.transport(positionMs: 3500, playing: false);
    b.transport(positionMs: 6500, playing: false);
    expect(b.frame!.selected, CueCenter.heart);
    expect(b.fieldPhase, 3500 / 12000);
    b.seek(6500);
    expect(b.frame!.selected, CueCenter.throat);
    b.manual(b.track.frameAt(1000));
    b.transport(positionMs: 9000, playing: true);
    expect(b.frame!.selected, CueCenter.root);
    expect(b.fieldPhase, 1000 / 12000);
    b.follow = true;
    expect(b.frame!.selected, CueCenter.crown);
    b.reducedMotion = true;
    expect(b.fieldPhase, 0);
    b.noImage = true;
    expect(b.frame, isNull);
    b.reset();
    expect(b.positionMs, 0);
    expect(b.frame, isNull);
    b.noImage = false;
    expect(b.frame!.selected, CueCenter.root);
  });
  test('bounded sustained-frame fallback, never for isolated slow frame', () {
    final b = SceneFrameBudget();
    expect(b.record(100000), isFalse);
    for (var i = 0; i < 11; i++) expect(b.record(10000), isFalse);
    for (var i = 0; i < 7; i++) expect(b.record(39000), isFalse);
    expect(b.record(39000), isTrue);
    expect(b.record(10000), isTrue);
    b.reset();
    expect(b.record(10000), isFalse);
  });
  test('closed 3D field and outward vortex geometry across every pose', () {
    for (final pose in HumanoidPose.values) {
      final a = toroidalPoint(0, 0, pose, 1, false),
          z = toroidalPoint(1, 0, pose, 1, false);
      expect([a.x, a.y, a.z], [z.x, z.y, z.z]);
      final down = toroidalPoint(.86, 0, pose, 1, false),
          up = toroidalPoint(.94, 0, pose, 1, false);
      expect(up.z, greaterThan(down.z));
      final r = toroidalPoint(.40, 0, pose, 1, true),
          l = toroidalPoint(.40, 0, pose, 1, false);
      expect(r.x, closeTo(-l.x, 1e-9));
      expect(r.z, l.z);
    }
    for (var i = 0; i < 7; i++) {
      final a = chakraAnchor(i), v = vortexPoint(i, 1, 0, 1);
      if (i == 0)
        expect(v.z, lessThan(a.z));
      else if (i == 6)
        expect(v.z, greaterThan(a.z));
      else
        expect(v.y, greaterThan(a.y));
    }
    expect(const EnergyPoint(0, 1, 0).transform(HumanoidPose.supine).z, 1);
  });
  test('v1 data remains readable and untouched, v2 scene settings independently save', () async {
    final root = await Directory.systemTemp.createTemp('scene-prefs-');
    addTearDown(() => root.delete(recursive: true));
    final oldCenter =
        CenterPreferences(
            appearances: {
              for (final c in SymbolicCenter.values)
                c: const CenterAppearance(color: CenterColor.neutral),
              SymbolicCenter.heart: const CenterAppearance(
                color: CenterColor.green,
              ),
            },
          ).toJson()
          ..['schema'] = 1
          ..remove('scene');
    final oldRebal = const RebalChoices(color: ModuleColor.lilac).toJson()
      ..['schema'] = 1
      ..remove('scene');
    final centerFile = File('${root.path}/visual-centers-labs-v1.json');
    final rebalFile = File('${root.path}/visual-rebal-labs-v1.json');
    await centerFile.writeAsString(jsonEncode(oldCenter));
    await rebalFile.writeAsString(jsonEncode(oldRebal));
    final cs = LocalCenterPreferences(root), rs = LocalModulePreferences(root);
    final c = await cs.load(), r = await rs.loadRebal();
    expect(c.appearances[SymbolicCenter.heart]!.color, CenterColor.green);
    expect(c.appearances[SymbolicCenter.root]!.color, CenterColor.neutral);
    expect(r.color, ModuleColor.lilac);
    await cs.save(
      c.copyWith(
        scene: const EnergySceneSettings(
          pose: HumanoidPose.supine,
          quality: SceneQuality.simple,
          overlay: true,
          overlayColor: OverlayColor.white,
          speed: .75,
        ),
      ),
    );
    await rs.saveRebal(
      r.copyWith(scene: const EnergySceneSettings(pose: HumanoidPose.standing)),
    );
    expect((await cs.load()).scene.pose, HumanoidPose.supine);
    expect((await cs.load()).scene.overlay, isTrue);
    expect((await rs.loadRebal()).scene.pose, HumanoidPose.standing);
    expect(await centerFile.readAsString(), jsonEncode(oldCenter));
    expect(await rebalFile.readAsString(), jsonEncode(oldRebal));
    expect(
      CenterPreferences().appearances[SymbolicCenter.throat]!.visualColor(
        SymbolicCenter.throat,
      ),
      chakraSpectrum[4],
    );
  });
  testWidgets(
    'real chakra route opens cue preview, seeks, overrides, hides and resets',
    (t) async {
      final root = await t.runAsync(
        () => Directory.systemTemp.createTemp('cue-ui-'),
      );
      addTearDown(() => root!.delete(recursive: true));
      t.view.physicalSize = const Size(480, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: VisualCentersPage(store: LocalCenterPreferences(root!)),
        ),
      );
      await t.runAsync(() async {
        for (
          var i = 0;
          i < 40 && find.byKey(const Key('center-canvas')).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.pump();
        }
      });
      await t.pumpAndSettle();
      final open = find.byKey(const Key('open-guided-visual-example'));
      await t.scrollUntilVisible(
        open,
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(open);
      await t.pumpAndSettle();
      await t.tap(open);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('guided-energy-scene')), findsOneWidget);
      String active() =>
          t.widget<Text>(find.byKey(const Key('guided-active-label'))).data!;
      expect(active(), 'Root');
      final slider = find.byKey(const Key('guided-position'));
      await t.ensureVisible(slider);
      final rect = t.getRect(slider);
      await t.tapAt(Offset(rect.left + rect.width * .39, rect.center.dy));
      await t.pumpAndSettle();
      expect(active(), 'Heart');
      final follow = find.byKey(const Key('guided-follow'));
      await t.scrollUntilVisible(
        follow,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await t.ensureVisible(follow);
      await t.pumpAndSettle();
      await t.tap(follow);
      await t.pumpAndSettle();
      final throat = find.widgetWithText(ChoiceChip, 'Throat');
      await t.scrollUntilVisible(
        throat,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await t.ensureVisible(throat);
      await t.pumpAndSettle();
      await t.tap(throat);
      await t.pumpAndSettle();
      expect(active(), 'Throat');
      final hide = find.byKey(const Key('guided-hide'));
      await t.scrollUntilVisible(
        hide,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await t.ensureVisible(hide);
      await t.pumpAndSettle();
      await t.tap(hide);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('guided-energy-scene')), findsNothing);
      expect(find.byKey(const Key('guided-no-image')), findsOneWidget);
      await t.ensureVisible(hide);
      await t.pumpAndSettle();
      await t.tap(hide);
      await t.pumpAndSettle();
      final reset = find.byKey(const Key('guided-reset'));
      await t.ensureVisible(reset);
      await t.tap(reset);
      await t.pumpAndSettle();
      expect(active(), 'Root');
      final play = find.byKey(const Key('guided-play-pause'));
      await t.ensureVisible(play);
      await t.tap(play);
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(play);
      await t.pumpAndSettle();
      final current = t.widget<Slider>(slider).value;
      await t.pump(const Duration(milliseconds: 500));
      expect(t.widget<Slider>(slider).value, current);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'a replacement model supplies its own stable anchors and field endpoints',
    () {
      final model = EnergyHumanoidModel(
        id: 'synthetic-model-contract',
        standingMesh: originalEnergyHumanoid.standingMesh,
        seatedMesh: originalEnergyHumanoid.seatedMesh,
        standingAnchors: [
          for (var i = 0; i < 7; i++) EnergyPoint(0, .11, i / 6 - .3),
        ],
        seatedAnchors: [
          for (var i = 0; i < 7; i++) EnergyPoint(0, .08, i / 6 - .4),
        ],
        standingFeet: const EnergyPoint(0, .1, -.9),
        seatedFeet: const EnergyPoint(0, .4, -.6),
      );
      expect(chakraAnchor(3, pose: HumanoidPose.seated, model: model).y, .08);
      expect(chakraAnchor(3, pose: HumanoidPose.standing, model: model).y, .11);
      expect(
        toroidalPoint(.86, 0, HumanoidPose.seated, 1, false, model: model).z,
        -.6,
      );
      expect(
        vortexPoint(4, 0, 0, 1, pose: HumanoidPose.standing, model: model).y,
        .11,
      );
    },
  );
  testWidgets(
    'explicit Simple and renderer-unavailable Auto use bounded fallback',
    (t) async {
      Widget page(SceneQuality quality, bool unavailable) => MaterialApp(
        home: Scaffold(
          body: AdaptiveEnergyView(
            quality: quality,
            running: false,
            autoFallback: unavailable,
            t: (en, es, pt, fr) => en,
            builder: (advanced, failed) => SizedBox(
              height: 100,
              child: Text(advanced ? 'Detailed body' : 'Simple body'),
            ),
          ),
        ),
      );
      await t.pumpWidget(page(SceneQuality.auto, true));
      await t.pumpAndSettle();
      expect(find.text('Simple body'), findsOneWidget);
      expect(find.byKey(const Key('energy-render-fallback')), findsOneWidget);
      await t.pumpWidget(page(SceneQuality.simple, false));
      await t.pumpAndSettle();
      expect(find.text('Simple body'), findsOneWidget);
      expect(find.byKey(const Key('energy-render-fallback')), findsNothing);
      await t.pumpWidget(page(SceneQuality.high, false));
      await t.pumpAndSettle();
      expect(find.text('Detailed body'), findsOneWidget);
    },
  );
  testWidgets(
    'real Chakra and REBAL posture, rendering and overlay controls persist',
    (t) async {
      final root = await t.runAsync(
        () => Directory.systemTemp.createTemp('scene-route-prefs-'),
      );
      addTearDown(() => root!.delete(recursive: true));
      t.view.physicalSize = const Size(480, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final cs = LocalCenterPreferences(root!),
          rs = LocalModulePreferences(root);
      Widget page(Widget home) => MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: home,
      );
      Future<void> load(Widget child, String canvas) async {
        await t.pumpWidget(page(child));
        await t.runAsync(() async {
          for (
            var i = 0;
            i < 40 && find.byKey(Key(canvas)).evaluate().isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await t.pump();
          }
        });
        await t.pumpAndSettle();
        expect(find.byKey(Key(canvas)), findsOneWidget);
      }

      Future<void> choose(String name) async {
        final item = find.widgetWithText(ChoiceChip, name);
        await t.scrollUntilVisible(
          item,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(item);
        await t.pumpAndSettle();
        await t.tap(item);
        await t.pumpAndSettle();
        expect(t.widget<ChoiceChip>(item).selected, isTrue);
      }

      Future<void> save() async {
        final saved = find.text('Appearance saved on this device.');
        expect(saved, findsNothing);
        await t.runAsync(() async {
          await t.tap(find.byTooltip('Save appearance'));
          // Wait for the real async disk-save acknowledgment, not an 80 ms
          // wall-clock guess on a busy hosted runner. Read the file only
          // after the page itself confirms the save; failure still fails.
          final deadline = DateTime.now().add(const Duration(seconds: 3));
          while (saved.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await t.pump();
          }
        });
        await t.pumpAndSettle();
        expect(saved, findsOneWidget);
      }

      await load(VisualCentersPage(store: cs), 'center-canvas');
      await choose('Lying down');
      await choose('Simple');
      final overlay = find.widgetWithText(
        SwitchListTile,
        'Show REBAL around all seven',
      );
      await t.scrollUntilVisible(
        overlay,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(overlay);
      await t.pumpAndSettle();
      await t.tap(overlay);
      await t.pumpAndSettle();
      await choose('Lilac');
      await save();
      final cp = (await t.runAsync(cs.load))!;
      expect(cp.scene.pose, HumanoidPose.supine);
      expect(cp.scene.quality, SceneQuality.simple);
      expect(cp.scene.overlay, isTrue);
      expect(cp.scene.overlayColor, OverlayColor.lilac);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await load(VisualCentersPage(store: cs), 'center-canvas');
      final painter =
          t.widget<CustomPaint>(find.byKey(const Key('center-canvas'))).painter
              as CenterPainter;
      expect(painter.scene.pose, HumanoidPose.supine);
      expect(painter.advanced, isFalse);
      expect(painter.scene.overlay, isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await load(VisualRebalPage(store: rs), 'visual-rebal-canvas');
      await choose('Standing');
      await choose('Detailed 3D');
      await choose('Fine strands');
      await save();
      final rp = (await t.runAsync(rs.loadRebal))!;
      expect(rp.scene.pose, HumanoidPose.standing);
      expect(rp.scene.quality, SceneQuality.high);
      expect(rp.scene.style, FieldStyle.threads);
      expect((await t.runAsync(cs.load))!.scene.pose, HumanoidPose.supine);
      expect(t.takeException(), isNull);
    },
  );
}
