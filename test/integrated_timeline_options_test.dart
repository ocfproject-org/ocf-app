// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

void main() {
  final background = LocalAudio(
    'a' * 64,
    'wav',
    'Test ambience',
    MediaRole.ambience,
    2,
  );
  final bed = LocalAudio('b' * 64, 'wav', 'Test bed', MediaRole.signalBed, 60);
  final lead = SessionSegment(
    title: 'Lead',
    bedKey: bed.key,
    loopBed: true,
    voices: [],
    fixedFrames: 60 * timelineRate,
    userSweepDirection: UserStereoSweep.up,
  );
  final hold = SessionSegment(
    title: 'Next',
    bedKey: bed.key,
    loopBed: true,
    voices: [],
    fixedFrames: 30 * timelineRate,
  );
  final both = SessionTimeline(
    title: 'Both',
    blocks: [lead, hold],
    backgroundAudioKey: background.key,
  );
  final sweep = SessionTimeline(title: 'Sweep', blocks: [lead, hold]);
  final custom = SessionTimeline(
    title: 'Background',
    blocks: [hold],
    backgroundAudioKey: background.key,
  );

  test('both capabilities round trip under a distinct direct schema while v15 and v16 retain their exact meaning', () {
    expect(custom.toJson()['schemaVersion'], 15);
    expect(sweep.toJson()['schemaVersion'], 16);
    expect(both.toJson()['schemaVersion'], 17);
    for (final candidate in [custom, sweep, both]) {
      expect(
        SessionTimeline.fromJson(candidate.toJson()).toJson(),
        candidate.toJson(),
      );
    }
    expect(
      () => SessionTimeline.fromJson({...both.toJson(), 'schemaVersion': 15}),
      throwsFormatException,
    );
    expect(
      () => SessionTimeline.fromJson({...both.toJson(), 'schemaVersion': 16}),
      throwsFormatException,
    );
    expect(
      () => SessionTimeline.fromJson({...custom.toJson(), 'schemaVersion': 17}),
      throwsFormatException,
    );
    expect(
      () => SessionTimeline.fromJson({...sweep.toJson(), 'schemaVersion': 17}),
      throwsFormatException,
    );
    expect(both.resolveDurations({bed.key: bed, background.key: background}), [
      60 * timelineRate,
      30 * timelineRate,
    ]);
    expect(both.sources, {bed.key, background.key});
    final linked = SessionTimeline.fromArrangement(
      ReusableTimeline.fromLegacy(both),
    );
    expect(linked.toJson()['schemaVersion'], 14);
    expect(linked.arrangement!.toJson()['schemaVersion'], 2);
    expect(linked.arrangement!.settings.toJson()['schemaVersion'], 15);
    expect(linked.blocks.first.userSweepDirection, UserStereoSweep.up);
    expect(linked.backgroundAudioKey, background.key);
    expect(SessionTimeline.fromJson(linked.toJson()).toJson(), linked.toJson());
  });
  test('working timeline and replacement preserve combined and linked independent settings', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-combined-timeline-',
    );
    addTearDown(() => root.delete(recursive: true));
    final store = TimelineStore(root);
    for (final candidate in [
      both,
      SessionTimeline.fromArrangement(ReusableTimeline.fromLegacy(both)),
    ]) {
      await store.write(candidate, []);
      final reopened = (await store.read()).timeline;
      expect(reopened.toJson(), candidate.toJson());
      final replacement = reopened.replaceBackgroundAudio(bed.key);
      expect(replacement.backgroundAudioKey, bed.key);
      expect(replacement.blocks.first.userSweepDirection, UserStereoSweep.up);
      expect(replacement.arrangement != null, candidate.arrangement != null);
      expect(
        SessionTimeline.fromJson(replacement.toJson()).toJson(),
        replacement.toJson(),
      );
    }
  });

  test('portable pack requires both capabilities; neither may be stripped from direct or linked recipe', () {
    for (final candidate in [
      both,
      SessionTimeline.fromArrangement(ReusableTimeline.fromLegacy(both)),
    ]) {
      final raw = PackRecipe(
        candidate.title,
        MixDraft()..noise = null,
        [background, bed],
        {background.key, bed.key},
        {},
        candidate,
      ).encode();
      final caps = (raw['requiredCapabilities'] as List).cast<String>();
      expect(
        caps,
        containsAll([
          'ocf.timeline.custom-background.v1',
          'ocf.timeline.user-stereo-sweep.v1',
        ]),
      );
      expect(PackRecipe.decode(raw).timeline!.toJson(), candidate.toJson());
      for (final cap in [
        'ocf.timeline.custom-background.v1',
        'ocf.timeline.user-stereo-sweep.v1',
      ]) {
        expect(
          () => PackRecipe.decode({
            ...raw,
            'requiredCapabilities': caps.where((item) => item != cap).toList(),
          }),
          throwsFormatException,
        );
      }
    }
  });
}
