// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/energy_ball_cycle.dart';
import 'package:ocf_preview/guided_playback.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/stillwater_labs.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/visual_recording_cues.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';
import 'package:ocf_preview/visual_practice_labs.dart';
import 'package:ocf_preview/visual_practice_modules.dart';

void main() {
  testWidgets('actual mapped surround and optional hold keep moving at fixed extent and preserve saved poses', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('guided-held-energy-field-')))!;
    addTearDown(() => root.delete(recursive: true));
    await tester.runAsync(() async {
      await LocalStillwaterAppearance(root).save(const StillwaterAppearance(pose:'standing'));
      await LocalModulePreferences(root).saveRebal(const RebalChoices(
        scene: EnergySceneSettings(pose: HumanoidPose.supine),
      ));
    });
    final plan = OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync())
        .map((offer) => reviewedRecordingCuesFor(offer,OfficialRecordingFormat.mp3))
        .whereType<VerifiedRecordingVisualCues>()
        .map(GuidedPlaybackPlan.fromRecording)
        .firstWhere((p) => p.cues.any((c)=>c.recordingPhase=='surround') &&
            p.cues.any((c)=>c.recordingPhase=='optional-hold'));
    final around = plan.cues.firstWhere((c) => c.recordingPhase == 'surround');
    final hold = plan.cues.firstWhere((c) => c.recordingPhase == 'optional-hold');
    final start = around.startFrame / timelineRate + 1;
    GuidedTransport transport = (seconds:start, active:true, playing:true);
    int toggles = 0;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: GuidedPlaybackPage(root:root,plan:plan,
        forceLightweight:true,readTransport:()=>transport,onToggle:()=>toggles++)));
      await Future<void>.delayed(const Duration(milliseconds:160));
    });
    await tester.pump();
    GuidedBlockEnergyBall ball() => tester.widget(find.byType(GuidedBlockEnergyBall));
    Future<void> tick(double time, {bool playing=true}) async {
      transport = (seconds:time,active:true,playing:playing);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds:170)));
      await tester.pump();
    }
    expect(ball().pose, HumanoidPose.standing);
    expect(ball().playing,isTrue);
    expect(ball().elapsedSeconds,start);
    final aroundSample = ball().cyclePositionMs!;
    expect(EnergyBallCycle.atPosition(aroundSample).expansion,closeTo(.78,1e-8));
    await tick(start+3);
    expect(ball().cyclePositionMs,aroundSample);
    expect(ball().elapsedSeconds,start+3);
    expect(ball().playing,isTrue);
    await tick(start+3,playing:false);
    expect(ball().playing,isFalse);
    expect(ball().elapsedSeconds,start+3);
    final holdTime = hold.startFrame / timelineRate + .2;
    await tick(holdTime);
    expect(ball().playing,isTrue);
    expect(ball().cyclePositionMs,EnergyBallCycle.retainStartMs);
    await tester.ensureVisible(find.byKey(const Key('guided-style-rebal')));
    await tester.tap(find.byKey(const Key('guided-style-rebal')));
    await tester.pump();
    expect(ball().pose,HumanoidPose.supine);
    final overlay = tester.widget<GuidedBlockRebal>(find.byType(GuidedBlockRebal));
    expect(overlay.preferences.scene.pose,ball().pose);
    expect(overlay.overlayOnly,isTrue);
    expect(overlay.playing,isTrue);
    expect(overlay.elapsedSeconds,holdTime);
    await tick(holdTime+.2);
    expect(ball().cyclePositionMs,EnergyBallCycle.retainStartMs);
    expect(ball().elapsedSeconds,holdTime+.2);
    await tick(start,playing:false);
    expect(ball().cyclePositionMs,aroundSample);
    expect(ball().elapsedSeconds,start);
    expect(ball().playing,isFalse);
    expect(toggles,0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(),isNull);
  });
}
