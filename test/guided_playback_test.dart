// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/guided_playback.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/preparation_art.dart';
import 'package:ocf_preview/visual_recording_cues.dart';
import 'package:ocf_preview/visual_practice_labs.dart';
import 'package:ocf_preview/visual_practice_modules.dart';
import 'package:ocf_preview/guided_visual_slots.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

SessionSegment typedPrep(PreparationPart part, int seconds) =>
    PreparationStep(
      part: part,
      option: PreparationOption.full,
      mode: PreparationMode.silent,
      durationFrames: seconds * timelineRate,
    ).compileBlocks({}).single;

SessionSegment hold(int level, int seconds) => SessionSegment(
  title: 'Localized title is deliberately irrelevant',
  voices: const [],
  fixedFrames: seconds * timelineRate,
  focusLevel: level,
);

SessionSegment unknown(int seconds) => SessionSegment(
  title: 'REBAL / Energy Ball',
  voices: const [],
  fixedFrames: seconds * timelineRate,
);

void main() {
  test('exact compiled preparation identity, durations, caps, gaps and seeks', () {
    final prep = typedPrep(PreparationPart.energyBall, 10);
    expect(guidedPreparationSlot(prep), GuidedPreparationSlot.energyBall);
    expect(guidedPreparationSlot(prep.rename('Changed entirely')), GuidedPreparationSlot.energyBall);
    expect(guidedPreparationSlot(prep.withLevels()), GuidedPreparationSlot.energyBall);
    expect(guidedPreparationSlot(SessionSegment.fromJson(prep.toJson())), persistGuidedVisualMetadata ? GuidedPreparationSlot.energyBall : null);
    final timeline = SessionTimeline(title: 'Test', blocks: [
      typedPrep(PreparationPart.box, 5), prep, unknown(5), hold(15, 10), hold(21, 20),
    ]);
    final plan = GuidedPlaybackPlan.fromTimeline(
      timeline, [5, 10, 5, 10, 20].map((s) => s * timelineRate).toList(),
      35 * timelineRate,
    )!;
    expect(plan.totalFrames, 35 * timelineRate);
    expect(plan.at(0)?.slot, 'part.preparation');
    expect(plan.at(4.99)?.slot, 'part.preparation');
    expect(plan.at(5)?.slot, 'part.energy-ball');
    expect(plan.at(15), isNull);
    expect(plan.at(20)?.slot, 'focus.15');
    expect(plan.at(30)?.slot, 'focus.21');
    expect(plan.at(35), isNull);
    expect(plan.at(5)?.slot, 'part.energy-ball');
    expect(plan.at(double.nan), isNull);
    // Actual editable durations and order, not catalog recording timestamps.
    final revised = SessionTimeline(title:'Reordered',blocks:[
      typedPrep(PreparationPart.energyBall,32), unknown(3),
      typedPrep(PreparationPart.box,7).rename('Renamed box'), hold(15,18),
    ]);
    final rebuilt=GuidedPlaybackPlan.fromTimeline(revised,revised.resolveDurations({}),0)!;
    expect(rebuilt.at(31.999)?.slot,'part.energy-ball');
    expect(rebuilt.at(32),isNull);
    expect(rebuilt.at(35)?.slot,'part.preparation');
    expect(rebuilt.at(42)?.slot,'focus.15');
    expect(rebuilt.at(40)?.slot,'part.preparation'); // seek back after reorder
    final customHold = withGuidedFocusLevel(unknown(10), 49);
    expect(GuidedPlaybackPlan.fromTimeline(SessionTimeline(title: 'Local explicit hold', blocks: [customHold]), [10 * timelineRate], 0)!.at(0)?.slot, 'focus.49');
    expect(guidedFocusLevel(customHold.withLevels()), 49);
    expect(GuidedPlaybackPlan.fromTimeline(timeline, [10], 0), isNull);
    expect(GuidedPlaybackPlan.fromTimeline(SessionTimeline(title: 'No cues', blocks: [unknown(5)]), [5 * timelineRate], 0), isNull);
    expect(GuidedPlaybackPlan.fromTimeline(timeline, [5,10,5,10,20].map((s)=>s*timelineRate).toList(), 2 * timelineRate)!.at(2), isNull);
  });

  testWidgets('guided scene labels, ambient distinction and exact cue next marker in five locales', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-five-locales-')))!;
    addTearDown(() => root.delete(recursive: true));
    final plan = GuidedPlaybackPlan.fromRecording(VerifiedRecordingVisualCues.decodeReviewed(reviewedRecordingVisualCueRecords.first));
    final expected = <(Locale, String, String, String, String, String, String)>[
      (const Locale('en'), 'Guided Visualization', 'Auto', 'Star field', 'Nebula', 'Light tunnel', 'Ambient visual · next verified cue 0:49'),
      (const Locale('es'), 'Visualización guiada', 'Auto', 'Campo estelar', 'Nebulosa', 'Túnel de luz', 'Visual ambiental · próxima señal verificada 0:49'),
      (const Locale('pt', 'BR'), 'Visualização guiada', 'Auto', 'Campo estelar', 'Nebulosa', 'Túnel de luz', 'Visual ambiente · próximo sinal verificado 0:49'),
      (const Locale('fr'), 'Visualisation guidée', 'Auto', 'Champ étoilé', 'Nébuleuse', 'Tunnel de lumière', 'Visuel ambiant · prochain repère vérifié 0:49'),
      (const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'), '引导可视化', '自动', '星空', '星云', '光之隧道', '环境画面 · 下一个已验证提示 0:49'),
    ];
    // Forced UI locale verifies the new Labs copy, not whole-app admission.
    for (final e in expected) {
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), locale: e.$1,
          supportedLocales: [e.$1], localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: GuidedPlaybackPage(root: root, plan: plan, forceLightweight: true,
            readTransport: () => (seconds: 8.0, active: true, playing: true))));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      for (final text in [e.$2,e.$3,e.$4,e.$5,e.$6,e.$7]) {
        expect(find.text(text), findsOneWidget, reason: '${e.$1}: $text');
      }
      await tester.pumpWidget(const SizedBox()); await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('unmapped playback always offers ambient scenes, live switch, pause, seek and reopen choice', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-unmapped-')))!;
    addTearDown(() => root.delete(recursive: true));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 760);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    final plan = GuidedPlaybackPlan.withoutVerifiedCues(2198.0);
    GuidedTransport transport = (seconds: 8, active: true, playing: true);
    var choice = GuidedSceneChoice.automatic;
    var toggles = 0;
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(home: GuidedPlaybackPage(root: root, plan: plan,
        initialChoice: choice, onChoice: (v) => choice = v, forceLightweight: true,
        readTransport: () => transport, onToggle: () => toggles++)));
      await tester.pump();
    }
    await open();
    final surface = find.byType(GuidedCosmicSurface);
    expect(surface, findsOneWidget);
    expect(find.text('Ambient visual · not synchronized to narration'), findsOneWidget);
    expect(tester.widget<GuidedCosmicSurface>(surface).scene, GuidedSceneChoice.stars);
    await tester.ensureVisible(find.byKey(const Key('guided-scene-nebula')));
    await tester.tap(find.byKey(const Key('guided-scene-nebula')));
    await tester.pump();
    expect(choice, GuidedSceneChoice.nebula);
    expect(tester.widget<GuidedCosmicSurface>(surface).scene, GuidedSceneChoice.nebula);
    expect(toggles, 0);
    transport = (seconds: 72, active: true, playing: false);
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.widget<GuidedCosmicSurface>(surface).seconds, 72);
    await tester.pumpWidget(const SizedBox());
    await open();
    expect(tester.widget<GuidedCosmicSurface>(surface).scene, GuidedSceneChoice.nebula);
    await tester.ensureVisible(find.byKey(const Key('guided-scene-lightTunnel')));
    await tester.tap(find.byKey(const Key('guided-scene-lightTunnel')));
    await tester.pump();
    expect(tester.widget<GuidedCosmicSurface>(surface).scene, GuidedSceneChoice.lightTunnel);
    await tester.ensureVisible(find.byKey(const Key('guided-scene-automatic')));
    await tester.tap(find.byKey(const Key('guided-scene-automatic')));
    await tester.pump();
    expect(tester.widget<GuidedCosmicSurface>(surface).scene, GuidedSceneChoice.stars);
    final original = tester.element(surface);
    final full = find.byKey(const Key('guided-fullscreen'));
    await tester.tap(full);
    await tester.pump();
    expect(tester.getRect(surface), const Rect.fromLTWH(0, 0, 390, 760));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    expect(full.hitTestable(), findsNothing);
    expect(tester.getRect(surface), const Rect.fromLTWH(0, 0, 390, 760));
    tester.view.physicalSize = const Size(760, 390);
    tester.view.padding = const FakeViewPadding(right: 48, top: 24);
    tester.view.viewPadding = const FakeViewPadding(right: 48, top: 24);
    await tester.pump();
    expect(tester.getRect(surface), const Rect.fromLTWH(0, 0, 760, 390));
    expect(tester.element(surface), same(original));
    expect(tester.widget<GuidedCosmicSurface>(surface).seconds, 72);
    expect(toggles, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('real exact map opens at 0:08 and transitions to cue scenes, gaps and back-seek', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-recording-')))!;
    addTearDown(() => root.delete(recursive: true));
    final record = VerifiedRecordingVisualCues.decodeReviewed(reviewedRecordingVisualCueRecords.first);
    final plan = GuidedPlaybackPlan.fromRecording(record);
    GuidedTransport transport = (seconds: 8, active: true, playing: true);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: GuidedPlaybackPage(root: root, plan: plan,
        forceLightweight: true, readTransport: () => transport)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('Ambient visual · next verified cue 0:49'), findsOneWidget);
    Future<void> tick(double seconds, {bool playing = false}) async {
      transport = (seconds: seconds, active: true, playing: playing);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
      await tester.pump();
    }
    await tick(55);
    expect(find.byType(GuidedBlockBox), findsOneWidget);
    expect(find.text('Open the box'), findsOneWidget);
    await tick(80);
    expect(find.text('Place concerns inside'), findsOneWidget);
    await tick(120);
    expect(find.text('Close the box'), findsOneWidget);
    await tick(150);
    expect(find.byType(GuidedCosmicSurface), findsOneWidget);
    await tick(679);
    expect(find.byType(GuidedBlockEnergyBall), findsOneWidget);
    expect(find.text('Begin at the heart center · 0%'), findsOneWidget);
    await tick(714);
    final middle = tester.widget<GuidedBlockEnergyBall>(find.byType(GuidedBlockEnergyBall)).cyclePositionMs!;
    await tick(720);
    expect(tester.widget<GuidedBlockEnergyBall>(find.byType(GuidedBlockEnergyBall)).cyclePositionMs!, greaterThan(middle));
    await tick(978);
    expect(find.textContaining('Optional action shown'), findsOneWidget);
    await tick(989);
    expect(find.byType(GuidedCosmicSurface), findsOneWidget);
    await tick(679);
    expect(find.text('Begin at the heart center · 0%'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('reviewed 36:38 recording ring follows live transport and reduced motion', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-ring-')))!;
    addTearDown(() => root.delete(recursive: true));
    final offer = OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync())
        .singleWhere((o) => o.functionId == 'OCF-EXP-007' && o.edition == '0.3.0');
    final record = reviewedRecordingCuesFor(offer, OfficialRecordingFormat.mp3)!;
    final plan = GuidedPlaybackPlan.fromRecording(record);
    GuidedTransport clock = (seconds: 255, active: true, playing: true);
    Widget page({bool reduced = false}) => MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduced), child: child!),
      home: GuidedPlaybackPage(root: root, plan: plan, forceLightweight: true, readTransport: () => clock),
    );
    await tester.pumpWidget(page());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump();
    PreparationArtPainter painter() => tester.widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter).whereType<PreparationArtPainter>().single;
    expect(painter().recordingPhase, 'relax-jaw-neck');
    Future<void> tick(double seconds, {bool playing = false}) async {
      clock = (seconds: seconds, active: true, playing: playing);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
    }
    final relax = record.cues.where((c) => c.scene == RecordingVisualScene.relaxation);
    for (final region in relax) {
      await tick(region.startMs / 1000, playing: true);
      expect(painter().recordingPhase, region.phase);
      expect(painter().seconds, closeTo(0, .0001));
      await tick((region.endMs - 1) / 1000);
      expect(painter().recordingPhase, region.phase);
      final paused = painter().seconds;
      await tester.pump(const Duration(milliseconds: 600));
      expect(painter().seconds, paused);
    }
    await tick(255); // Backwards seek to the reported jaw / neck moment.
    expect(painter().recordingPhase, 'relax-jaw-neck');
    await tester.pumpWidget(page(reduced: true));
    expect(painter().reduced, isTrue);
    expect(painter().seconds, 0);
    await tick(402, playing: true);
    expect(painter().recordingPhase, 'relax-lower-legs-feet');
    expect(painter().seconds, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('actual Preparation Learning regular recording renderer and explicit unsynced fallback', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-preparation-actual-')))!;
    addTearDown(() => root.delete(recursive:true));
    final offer=OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync()).firstWhere((o)=>o.isPreparation && o.edition=='0.3.0');
    final plan=GuidedPlaybackPlan.fromRecording(reviewedRecordingCuesFor(offer,OfficialRecordingFormat.mp3)!);
    GuidedTransport clock=(seconds:0,active:true,playing:false);
    int toggles=0;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home:GuidedPlaybackPage(root:root,plan:plan,
        forceLightweight:true,readTransport:()=>clock,onToggle:()=>toggles++)));
      await Future<void>.delayed(const Duration(milliseconds:120));
    });
    await tester.pump();
    Future<void> tick(double second) async {
      clock=(seconds:second,active:true,playing:false);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds:180)));
      await tester.pump();
    }
    for(final slot in ['part.body-comfort','part.preparation','part.relaxation','part.focus-ten']) {
      final cue=plan.cues.firstWhere((c)=>c.slot==slot);
      await tick((cue.startFrame+cue.endFrame)/2/timelineRate);
      if(slot=='part.preparation') {
        expect(find.byType(GuidedBlockBox),findsOneWidget);
      } else {
        final painters=tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((w)=>w.painter).whereType<PreparationArtPainter>();
        expect(painters.single.slot,slot);
      }
      expect(find.text('Recording synchronized · verified narration cues'),findsOneWidget);
    }
    final prep=plan.cues.first;
    await tick((prep.startFrame+prep.endFrame)/2/timelineRate);
    expect(find.byKey(const ValueKey('guided-prep-part.body-comfort')),findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('guided-scene-preparation')));
    await tester.tap(find.byKey(const Key('guided-scene-preparation')));
    await tester.pump();
    expect(find.text('Preparation illustration · not synchronized to narration'),findsOneWidget);
    expect(find.text('Recording synchronized · verified narration cues'),findsNothing);
    expect(toggles,0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(),isNull);
  });

  testWidgets('one live visual route follows transport, gaps, pause, seek and release without changing audio', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-playback-')))!;
    addTearDown(() => root.delete(recursive: true));
    final timeline = SessionTimeline(title: 'Typed', blocks: [
      typedPrep(PreparationPart.box, 5), typedPrep(PreparationPart.energyBall, 10), unknown(5), hold(15, 10),
    ]);
    final plan = GuidedPlaybackPlan.fromTimeline(
      timeline, [5, 10, 5, 10].map((s) => s * timelineRate).toList(), 0,
    )!;
    GuidedTransport transport = (seconds: 0, active: true, playing: true);
    int toggles = 0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 760);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: GuidedPlaybackPage(
        root: root,
        plan: plan,
        forceLightweight: true,
        readTransport: () => transport,
        onToggle: () => toggles++,
      )));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.byKey(const Key('guided-current-block')), findsOneWidget);
    expect(find.byKey(const Key('guided-live-background')), findsOneWidget);
    expect(toggles, 0);
    transport = (seconds: 6, active: true, playing: true);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Energy Ball'), findsOneWidget);
    final ballCanvas = find.byKey(const Key('guided-energy-ball-canvas'));
    await tester.ensureVisible(find.byKey(const Key('guided-scene-nebula')));
    await tester.tap(find.byKey(const Key('guided-scene-nebula')));
    await tester.pump();
    expect(ballCanvas, findsNothing);
    expect(find.byType(GuidedCosmicSurface), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('guided-scene-automatic')));
    await tester.tap(find.byKey(const Key('guided-scene-automatic')));
    await tester.pump();
    expect(ballCanvas, findsOneWidget);

    expect(find.text('Begin at the heart center · 0%'), findsOneWidget);
    final startPainter = tester.widget<CustomPaint>(ballCanvas).painter!;
    transport = (seconds: 7.7, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Expand around the body · 50%'), findsOneWidget);
    final middlePainter = tester.widget<CustomPaint>(ballCanvas).painter!;
    expect(middlePainter.shouldRepaint(startPainter), isTrue);
    transport = (seconds: 8.6, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Expand around the body · 80%'), findsOneWidget);
    expect(tester.widget<CustomPaint>(ballCanvas).painter!.shouldRepaint(middlePainter), isTrue,
        reason: 'Radius changes within the same phase must trigger a real repaint');
    await tester.ensureVisible(find.byKey(const Key('guided-style-rebal')));
    await tester.tap(find.byKey(const Key('guided-style-rebal')));
    await tester.pump();
    expect(find.byType(GuidedBlockRebal), findsNothing);
    transport = (seconds: 11, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Let the field circulate · 100%'), findsOneWidget);
    expect(ballCanvas, findsOneWidget);
    expect(find.byType(GuidedBlockRebal), findsOneWidget);
    transport = (seconds: 14, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Draw the sphere back toward the heart · 50%'), findsOneWidget);
    expect(ballCanvas, findsOneWidget);
    transport = (seconds: 17, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.byKey(const Key('guided-no-cue')), findsOneWidget);
    expect(find.byKey(const Key('guided-live-background')), findsNothing);
    transport = (seconds: 23, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Focus 15'), findsOneWidget);
    await tester.tap(find.byKey(const Key('guided-fullscreen')));
    await tester.pump();
    expect(find.byKey(const Key('guided-current-block')), findsNothing);
    final canvas = find.byKey(const Key('guided-live-background'));
    expect(canvas, findsOneWidget);
    final original = tester.element(canvas);
    final rect = tester.getRect(canvas);
    expect(rect, const Rect.fromLTWH(0, 0, 390, 760), reason: 'fullscreen fills even status and navigation insets');
    final exit = find.byKey(const Key('guided-fullscreen'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    expect(exit.hitTestable(), findsNothing);
    expect(tester.getRect(canvas), rect);
    expect(tester.element(canvas), same(original));
    await tester.tapAt(rect.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(exit.hitTestable(), findsOneWidget);
    expect(tester.element(canvas), same(original));
    tester.view.physicalSize = const Size(760,390);
    tester.view.padding = const FakeViewPadding(right: 48, top: 24);
    tester.view.viewPadding = const FakeViewPadding(right: 48, top: 24);
    await tester.pump();
    expect(tester.getRect(canvas), const Rect.fromLTWH(0, 0, 760, 390));
    expect(tester.element(canvas), same(original));
    expect(tester.getRect(exit).right, lessThanOrEqualTo(712));
    await tester.tap(exit);
    await tester.pump();
    tester.view.physicalSize = const Size(760,390);
    await tester.pump();
    expect(find.text('Focus 15'), findsOneWidget);
    transport = (seconds: 6, active: true, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.text('Energy Ball'), findsOneWidget);
    transport = (seconds: 0, active: false, playing: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 170)));
    await tester.pump();
    expect(find.byKey(const Key('guided-no-cue')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(toggles, 0);
    expect(tester.takeException(), isNull);
  });
}
