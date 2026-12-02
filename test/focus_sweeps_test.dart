// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/focus_sweeps.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fake = LocalAudio('a' * 64, 'wav', 'Bed', MediaRole.signalBed, 1);
  final fixture = Platform.environment['OCF_MEDIA_FIXTURES'];
  int seconds(int n) => n * timelineRate;
  SessionSegment block(
    int level,
    int length, {
    bool sweep = false,
    LocalAudio? media,
  }) => SessionSegment(
    title: 'Level $level sample',
    bedKey: (media ?? fake).key,
    loopBed: true,
    voices: [],
    bedGain: .24,
    fixedFrames: seconds(length),
    focusLevel: level,
    sweepToNext: sweep,
  );
  SessionTimeline timeline(List<SessionSegment> blocks, {int limit = 0}) =>
      SessionTimeline(
        title: 'Stereo sweep demo',
        blocks: blocks,
        limitFrames: seconds(limit),
      );

  test('focus sweep derives exact direction and uses a 30 second lead plus 4 second tail', () {
    final t = timeline([
      block(10, 35, sweep: true),
      block(11, 35, sweep: true),
      block(10, 6),
    ]);
    final durations = t.resolveDurations({fake.key: fake});
    expect(t.resolveSweeps(durations), [
      (start: seconds(5), upward: true),
      (start: seconds(40), upward: false),
    ]);
    expect(SessionTimeline.fromJson(t.toJson()).toJson(), t.toJson());
    expect(
      timeline([block(10, 35), block(11, 35)])
          .resolveSweeps(durations.take(2).toList()),
      isEmpty,
    );
  });

  test('sleep, same-level, truncated, overlapping, or absent-next-block sweeps are rejected', () {
    for (final blocks in [
      [block(10, 35, sweep: true), block(20, 20)],
      [block(10, 35, sweep: true), block(10, 20)],
      [block(10, 29, sweep: true), block(11, 30)],
      [block(11, 35, sweep: true), block(10, 3)],
      [block(11, 35, sweep: true)],
      [block(10, 35, sweep: true), block(11, 33, sweep: true), block(12, 10)],
    ]) {
      expect(
        () => timeline(blocks).resolveDurations({fake.key: fake}),
        throwsFormatException,
      );
    }
    final toEleven = [block(10, 35, sweep: true), block(11, 20)];
    expect(
      () => timeline(toEleven, limit: 38).resolveDurations({fake.key: fake}),
      throwsFormatException,
    );
    expect(timeline(toEleven, limit: 39).resolveDurations({fake.key: fake}), [
      seconds(35),
      seconds(20),
    ]);
    expect(() => block(20, 30, sweep: true), throwsFormatException);
  });

  test('bundled effects verify offline, are deduplicated, and replace a damaged cached copy', () async {
    final temp = await Directory.systemTemp.createTemp('ocf-sweep-assets-');
    addTearDown(() => temp.delete(recursive: true));
    final plan = [
      (start: 0, upward: true),
      (start: 3, upward: false),
      (start: 9, upward: true),
    ];
    final files = await resolveFocusSweepAssets(temp, plan);
    expect(files.first.path, files.last.path);
    expect(files.first.path, isNot(files[1].path));
    expect(files.map((f) => f.start), [0, 3, 9]);
    await File(files.first.path).writeAsString('damaged');
    expect(await resolveFocusSweepAssets(temp, plan), files);
    expect(await File(files.first.path).length(), greaterThan(100000));
  });

  test('sweep portable recipe reopens offline without carrying duplicate system assets', () async {
    final temp = await Directory.systemTemp.createTemp('ocf-sweep-pack-');
    addTearDown(() => temp.delete(recursive: true));
    final sender = ManagedLibrary(Directory('${temp.path}/sender'));
    final receiver = ManagedLibrary(Directory('${temp.path}/receiver'));
    final bed = await sender.importFile(
      File('$fixture/test.wav'),
      'Synthetic bed.wav',
      MediaRole.signalBed,
    );
    final t = timeline([
      block(10, 35, sweep: true, media: bed),
      block(11, 35, sweep: true, media: bed),
      block(10, 6, media: bed),
    ]);
    final recipe = PackRecipe(
      t.title,
      MixDraft()..noise = null,
      [bed],
      {bed.key},
      {},
      t,
    );
    final exported = File('${temp.path}/sweep.zip');
    await SessionPack.export(exported, recipe, sender, zip: true);
    final result = await SessionPack.preview(exported, receiver, zip: true);
    expect(result.included, 1);
    expect(result.missing, isEmpty);
    expect(result.recipe.timeline!.toJson(), t.toJson());
    expect(result.recipe.encode()['requiredCapabilities'], [
      'ocf.timeline.v1',
      'ocf.timeline.focus-sweep.v1',
    ]);
    final demo = Platform.environment['OCF_SWEEP_DEMO'];
    if (demo != null) await exported.copy(demo);
    await result.cancel();
  }, skip: fixture == null);
}
