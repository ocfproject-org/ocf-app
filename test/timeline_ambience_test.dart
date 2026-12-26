// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('natural custom mixes keep independent gain, portable capability and backup', () async {
    final root = await Directory.systemTemp.createTemp('ocf-mix-ambience-');
    addTearDown(() => root.delete(recursive: true));
    final work = await Directory('${root.path}/work').create();
    final source = await Directory('${root.path}/source').create();
    for (final kind in NoiseColor.values.where((n) => n.isNatural)) {
      final mix = MixDraft()..noise = kind;
      mix.gains[3] = .57;
      mix.muted[3] = true;
      final encoded = mix.encode();
      expect(encoded['schemaVersion'], kind.isFieldRecording ? 4 : 2);
      expect(MixDraft.decode(encoded).encode(), encoded);
      expect(() => MixDraft.decode({...encoded, 'schemaVersion': 1}), throwsFormatException);
      expect(() => MixDraft.decode({...encoded, 'noise': 'pink'}), throwsFormatException);
      await mix.save(source);
      expect((await MixDraft.load(source))!.encode(), encoded);
      final recipe = PackRecipe('Natural mix', mix, [], {}).encode();
      expect(recipe['requiredCapabilities'], ['ocf.mix.v1', 'ocf.mix.bundled-ambience.v1', if (kind.isFieldRecording) 'ocf.background.field-recordings.v1']);
      if (kind.isFieldRecording) {
        expect(() => MixDraft.decode({...encoded, 'schemaVersion': 2}), throwsFormatException);
        expect(() => PackRecipe.decode({...recipe, 'requiredCapabilities': ['ocf.mix.v1', 'ocf.mix.bundled-ambience.v1']}), throwsFormatException);
      }
      expect(PackRecipe.decode(recipe).mix.encode(), encoded);
      expect(() => PackRecipe.decode({...recipe, 'requiredCapabilities': ['ocf.mix.v1']}), throwsFormatException);
      final target = await Directory('${root.path}/${kind.name}').create();
      final backup = await prepareNativeBackup(source: source, workParent: work);
      try {
        final restore = await prepareNativeRestore(archive: backup.file, target: target, workParent: work);
        try {
          await restore.apply();
          expect((await MixDraft.load(target))!.encode(), encoded);
        } finally { await restore.dispose(); }
      } finally { await backup.dispose(); }
    }
    expect(MixDraft().encode()['schemaVersion'], 1);
  });

  test('rain and ocean retain schema, portable selection and actual bundled bytes', () async {
    final root = await Directory.systemTemp.createTemp('ocf-timeline-ambience-');
    addTearDown(() => root.delete(recursive: true));
    final work = await Directory('${root.path}/work').create();
    final source = await Directory('${root.path}/source').create();
    final hold = SessionSegment(title: 'Hold', voices: [], fixedFrames: 96000);
    for (final (kind, file) in [
      (TimelineBackground.rain, 'rain.flac'),
      (TimelineBackground.ocean, 'ocean-surf.flac'),
      (TimelineBackground.rainFieldV1, 'rain-field-v1.flac'),
      (TimelineBackground.oceanFieldV1, 'ocean-field-v1.flac'),
      (TimelineBackground.seaFieldV1, 'sea-field-v1.flac'),
    ]) {
      final timeline = SessionTimeline(
        title: kind.name,
        blocks: [hold, hold],
        background: kind,
        transitionCue: TimelineTransitionCue.chime,
        bedTransitionFrames: timelineRate,
      );
      final encoded = timeline.toJson();
      expect(encoded['schemaVersion'], kind.isFieldRecording ? 13 : 10);
      if (kind.isFieldRecording) expect(() => SessionTimeline.fromJson({...encoded, 'schemaVersion': 10}), throwsFormatException);
      expect(encoded['background'], kind.name);
      expect(SessionTimeline.fromJson(encoded).toJson(), encoded);
      expect(() => SessionTimeline.fromJson({...encoded, 'schemaVersion': 9}), throwsFormatException);
      expect(() => SessionTimeline.fromJson({...encoded, 'background': 'white'}), throwsFormatException);
      expect(timeline.sources, isEmpty);
      final store = TimelineStore(source);
      await store.write(timeline, []);
      final stored = await store.read();
      expect(stored.timeline.toJson(), encoded);
      final plan = await buildNativeTimelinePlan(stored.timeline, ManagedLibrary(source), []);
      expect(plan.mixFlags, 0x10);
      expect(plan.durations, [96000, 96000]);
      expect(await File(plan.ambiencePath!).readAsBytes(), await File('assets/ambience/$file').readAsBytes());
      expect((await ManagedLibrary(source).list()), isEmpty);
      final recipe = PackRecipe(timeline.title, MixDraft()..noise = null, [], {}, {}, timeline).encode();
      expect(recipe['requiredCapabilities'], [
        'ocf.timeline.v1', 'ocf.timeline.bed-transition.v1', 'ocf.timeline.bundled-ambience.v1',
        if (kind.isFieldRecording) 'ocf.background.field-recordings.v1',
      ]);
      if (kind.isFieldRecording) expect(() => PackRecipe.decode({...recipe, 'requiredCapabilities': ['ocf.timeline.v1', 'ocf.timeline.bed-transition.v1', 'ocf.timeline.bundled-ambience.v1']}), throwsFormatException);
      expect(PackRecipe.decode(recipe).timeline!.toJson(), encoded);
      expect(() => PackRecipe.decode({...recipe, 'requiredCapabilities': ['ocf.timeline.v1', 'ocf.timeline.bed-transition.v1']}), throwsFormatException);
      final target = await Directory('${root.path}/${kind.name}').create();
      final backup = await prepareNativeBackup(source: source, workParent: work);
      try {
        final restore = await prepareNativeRestore(archive: backup.file, target: target, workParent: work);
        try {
          expect(restore.unresolvedMedia, 0);
          await restore.apply();
          expect((await TimelineStore(target).read()).timeline.toJson(), encoded);
          expect(await Directory('${target.path}/cache/quick-play-ambience').exists(), isFalse);
        } finally { await restore.dispose(); }
      } finally { await backup.dispose(); }
    }
    final old = SessionTimeline(title: 'Pink', blocks: [hold], background: TimelineBackground.pink);
    final plan = await buildNativeTimelinePlan(old, ManagedLibrary(source), []);
    expect(old.toJson()['schemaVersion'], 9);
    expect(plan.ambiencePath, isNull);
    expect(plan.mixFlags, 2);
  });
}
