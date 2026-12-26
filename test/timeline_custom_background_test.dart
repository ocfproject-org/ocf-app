// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bed = LocalAudio('a' * 64, 'wav', 'Synthetic ambience', MediaRole.ambience, 1);
  final voice = LocalAudio('b' * 64, 'wav', 'Synthetic narration', MediaRole.narration, 1);
  final hold = SessionSegment(title: 'Hold', voices: [], fixedFrames: timelineRate * 2);
  final legacy = SessionTimeline(title: 'Timeline', blocks: [hold], background: TimelineBackground.rain);
  final custom = SessionTimeline(title: 'Timeline', blocks: [hold], backgroundAudioKey: bed.key);
  test('custom background is a mutually exclusive, strictly versioned source', () {
    final raw = custom.toJson();
    expect(raw['schemaVersion'], 15);
    expect(raw['backgroundAudioKey'], bed.key);
    expect(raw.containsKey('background'), isFalse);
    expect(SessionTimeline.fromJson(raw).toJson(), raw);
    expect(legacy.toJson()['schemaVersion'], 10);
    expect(legacy.toJson().containsKey('backgroundAudioKey'), isFalse);
    expect(SessionTimeline.fromJson(legacy.toJson()).toJson(), legacy.toJson());
    for (final invalid in [
      {...raw, 'schemaVersion': 10},
      {...raw, 'background': 'rain'},
      {...raw, 'backgroundAudioKey': null},
      {...raw}..remove('backgroundAudioKey'),
    ]) {
      expect(() => SessionTimeline.fromJson(invalid), throwsFormatException);
    }
    expect(() => custom.resolveDurations({}), throwsFormatException);
    final incompatible = LocalAudio(bed.key, 'wav', 'Voice', MediaRole.narration, 1);
    expect(() => custom.resolveDurations({bed.key: incompatible}), throwsFormatException);
    expect(custom.resolveDurations({bed.key: bed}), [timelineRate * 2]);
    expect(custom.sources, {bed.key});
    final linked = SessionTimeline.fromArrangement(ReusableTimeline.fromLegacy(custom));
    expect(linked.sources, {bed.key});
    expect(linked.backgroundAudioKey, bed.key);
    expect(SessionTimeline.fromJson(linked.toJson()).toJson(), linked.toJson());
    expect(linked.replaceBackgroundAudio(voice.key).backgroundAudioKey, voice.key);
  });
  test('portable recipe demands capability and exact custom media', () {
    final raw = PackRecipe(custom.title, MixDraft()..noise = null, [bed], {bed.key}, {}, custom).encode();
    expect(raw['requiredCapabilities'], ['ocf.timeline.v1', 'ocf.timeline.custom-background.v1']);
    expect(PackRecipe.decode(raw).timeline!.toJson(), custom.toJson());
    expect(() => PackRecipe.decode({...raw, 'requiredCapabilities': ['ocf.timeline.v1']}), throwsFormatException);
    expect(() => PackRecipe.decode({...raw, 'media': []}), throwsFormatException);
  });
  test('working reference survives reopen and blocks removal; native plan uses real path', () async {
    final root = await Directory.systemTemp.createTemp('ocf-custom-background-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    await TimelineStore(root).write(custom, []);
    final reopened = (await TimelineStore(root).read()).timeline;
    expect(reopened.toJson(), custom.toJson());
    final guard = await findAudioReferences(root, {bed.key}, openMix: {});
    expect(guard!.kinds, contains(AudioReferenceKind.workingTimelineBackground));
    final plan = await buildNativeTimelinePlan(reopened, library, [bed]);
    expect(plan.ambiencePath, library.pathOf(bed));
    expect(plan.mixFlags & 15, 0);
    expect(plan.durations, [timelineRate * 2]);
    expect(() => buildNativeTimelinePlan(reopened, library, [voice]), throwsFormatException);
  });
}
