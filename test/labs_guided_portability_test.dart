// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/guided_playback.dart';
import 'package:ocf_preview/guided_visual_slots.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

const capability = 'ocf.timeline.labs-visual-guidance.v1';
void main() {
  test('Labs visual identity is versioned and capability-bound, old untyped stays playable', () {
    final legacy = SessionSegment(title:'Energy Ball', voices:[], fixedFrames: 2*timelineRate);
    final typed = withGuidedPreparationSlot(
      SessionSegment(title:'My original block', voices:[], fixedFrames: 2*timelineRate),
      GuidedPreparationSlot.energyBall);
    final old = SessionTimeline(title:'Old', blocks:[legacy]);
    expect(GuidedPlaybackPlan.fromTimeline(old,[2*timelineRate],0), isNull);
    final timeline = SessionTimeline(title:'Typed', blocks:[typed]);
    final recipe = PackRecipe(timeline.title, MixDraft(), [], {}, {}, timeline).encode();
    final raw = typed.toJson();
    if (persistGuidedVisualMetadata) {
      expect(raw['visualGuidance'], {'schemaVersion':1,'preparation':'energyBall'});
      expect(recipe['requiredCapabilities'], contains(capability));
      expect(PackRecipe.decode(recipe).timeline!.toJson(), timeline.toJson());
      expect(() => PackRecipe.decode({...recipe,'requiredCapabilities': ['ocf.timeline.v1']}), throwsFormatException);
      final linked = SessionTimeline.fromArrangement(ReusableTimeline.fromLegacy(timeline));
      expect(PackRecipe.decode(PackRecipe(linked.title,MixDraft(),[],{}, {},linked).encode()).timeline!.toJson(), linked.toJson());
    } else {
      expect(raw.containsKey('visualGuidance'), isFalse);
      expect(recipe['requiredCapabilities'], isNot(contains(capability)));
      expect(() => PackRecipe.decode({...recipe,'requiredCapabilities':['ocf.timeline.v1',capability]}), throwsFormatException);
    }
    for (final bad in [
      {'schemaVersion':2,'preparation':'energyBall'},
      {'schemaVersion':1,'preparation':'madeUp'},
      {'schemaVersion':1,'preparation':null},
      {'schemaVersion':1,'focusLevel':null},
      {'schemaVersion':1},
      {'schemaVersion':1,'preparation':'energyBall','other':true},
    ]) {
      expect(() => SessionSegment.fromJson({...legacy.toJson(),'visualGuidance':bad}), throwsFormatException);
    }
    expect(() => SessionSegment.fromJson({...legacy.toJson(),'visualPreparation':'energyBall'}), throwsFormatException);
    expect(() => PackRecipe.decode({...PackRecipe(old.title,MixDraft(),[],{}, {},old).encode(),
      'requiredCapabilities':['ocf.timeline.v1',capability]}), throwsFormatException);
  });
  test('typed automatic and fixed timing survive reorder, cold save and fresh-library ZIP restore', () async {
    final root = await Directory.systemTemp.createTemp('ocf-labs-guided-portable-');
    addTearDown(() => root.delete(recursive:true));
    final source = ManagedLibrary(Directory('${root.path}/source'));
    final target = ManagedLibrary(Directory('${root.path}/target'));
    final count = 3*timelineRate;
    final wave = ByteData(44+count*4);
    void label(int offset,String value) {
      for (final (index,code) in value.codeUnits.indexed) {
        wave.setUint8(offset+index,code);
      }
    }
    label(0,'RIFF'); wave.setUint32(4,36+count*4,Endian.little);
    label(8,'WAVE'); label(12,'fmt '); wave.setUint32(16,16,Endian.little);
    wave.setUint16(20,1,Endian.little); wave.setUint16(22,2,Endian.little);
    wave.setUint32(24,timelineRate,Endian.little); wave.setUint32(28,timelineRate*4,Endian.little);
    wave.setUint16(32,4,Endian.little); wave.setUint16(34,16,Endian.little);
    label(36,'data'); wave.setUint32(40,count*4,Endian.little);
    final file = await File('${root.path}/synthetic.wav').writeAsBytes(wave.buffer.asUint8List());
    final voice = await source.importFile(file,'Synthetic timing fixture.wav',MediaRole.narration);
    final auto = withGuidedPreparationSlot(SessionSegment(title:'Typed A', voices:[SegmentVoice(voice.key,0,.5)]),GuidedPreparationSlot.box);
    final fixed = withGuidedPreparationSlot(SessionSegment(title:'Typed B', voices:[SegmentVoice(voice.key,0,.5)],fixedFrames:5*timelineRate),GuidedPreparationSlot.energyBall);
    final untyped = SessionSegment(title:'Energy Ball', voices:[], fixedFrames:2*timelineRate);
    final original = SessionTimeline(title:'Journey',blocks:[auto,fixed,untyped]);
    final changed = SessionTimeline(title:'Journey',blocks:[
      copyGuidedBlockIdentity(SessionSegment.fromJson({...fixed.toJson(),'fixedFrames':6*timelineRate}),fixed),untyped,auto,
    ]);
    expect(original.blocks.first.fixedFrames,isNull);
    final duration = changed.resolveDurations({voice.key:voice});
    expect(duration,[6*timelineRate,2*timelineRate,count]);
    await TimelineStore(source.root).write(changed,[]);
    final cold = (await TimelineStore(source.root).read()).timeline;
    expect(cold.toJson(),changed.toJson());
    final zip = File('${root.path}/journey.zip');
    await SessionPack.export(zip,PackRecipe(cold.title,MixDraft(),[voice],{voice.key},{},cold),source,zip:true);
    expect(await target.list(),isEmpty);
    // The native picker copies this exact archive into the target's private
    // intake. The Android app-data alias need not share the canonical prefix.
    final intake = await Directory('${target.root.path}/intake').create(recursive: true);
    await zip.copy('${intake.path}/ocf-123456789.zip');
    final alias = await Link('${root.path}/target-alias').create(target.root.path);
    final staged = await target.androidIntakeDocument({
      'path': '${alias.path}/intake/ocf-123456789.zip',
      'name': 'journey.zip',
    }, artwork: false);
    final preview = await SessionPack.preview(staged,target,zip:true);
    expect(preview.missing,isEmpty);
    await preview.install(target);
    final restored = preview.recipe.timeline!;
    final installed = (await target.list()).single;
    expect(installed.sha256,voice.sha256);
    await TimelineStore(target.root).write(restored,[]);
    final reopened = (await TimelineStore(target.root).read()).timeline;
    final restoredDurations = reopened.resolveDurations({installed.key:installed});
    expect(restoredDurations,duration);
    expect(reopened.toJson(),changed.toJson());
    final plan = GuidedPlaybackPlan.fromTimeline(reopened,restoredDurations,0)!;
    expect(plan.at(0)!.slot,'part.energy-ball');
    expect(plan.at(5.99)!.slot,'part.energy-ball');
    expect(plan.at(6),isNull);
    expect(plan.at(7.99),isNull);
    expect(plan.at(8)!.slot,'part.preparation');
    expect(plan.at(10.99)!.slot,'part.preparation');
    expect(plan.at(11),isNull);
  }, skip: !persistGuidedVisualMetadata ? 'Labs-only portable guidance' : false);
}
