// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/saved_bed_replacement.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup_store.dart';

Future<LocalAudio> seedBedReplacementAudio(
  Directory root,
  String name,
  double duration, {
  MediaRole role = MediaRole.signalBed,
}) async {
  final bytes = utf8.encode(name);
  final item = LocalAudio(
    sha256.convert(bytes).toString(),
    'wav',
    name,
    role,
    duration,
  );
  final dir = await Directory('${root.path}/media').create(recursive: true);
  final file = await File('${dir.path}/${item.key}').writeAsBytes(bytes);
  await File('${file.path}.json').writeAsString(jsonEncode(item.toJson()));
  return item;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bed-only replacement preserves all other fields and original media until explicit delete', () async {
    final root = await Directory.systemTemp.createTemp('ocf-bed-swap-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final shelf = MorningSessionStore(library);
    final old = await seedBedReplacementAudio(root, 'Focus 10 original', 16);
    final fresh = await seedBedReplacementAudio(root, 'Another bed', 22);
    final different = await seedBedReplacementAudio(root, 'Unrelated bed', 10);
    final voice = await seedBedReplacementAudio(
      root,
      'Keep my voice',
      1,
      role: MediaRole.narration,
    );
    final blocks = [
      SessionSegment(
        title: 'Part one',
        bedKey: old.key,
        focusLevel: 10,
        loopBed: true,
        bedGain: .24,
        bedOffsetFrames: 2 * timelineRate,
        fixedFrames: 9 * timelineRate,
        voices: [SegmentVoice(voice.key, timelineRate, .7)],
      ),
      SessionSegment(
        title: 'Other source',
        bedKey: different.key,
        focusLevel: 11,
        exitSignalFrames: timelineRate,
        fixedFrames: 3 * timelineRate,
        voices: [],
      ),
      SessionSegment(
        title: 'Part two',
        bedKey: old.key,
        bedGain: .12,
        fixedFrames: 4 * timelineRate,
        voices: [],
      ),
    ];
    final plan = SessionTimeline(
      title: 'Whole session',
      personalFunctionId: 'OCF-EMG-002',
      blocks: blocks,
      ending: TimelineEnding.leaveAsleep,
      limitFrames: 15 * timelineRate,
    );
    final selected = await shelf.saveTimeline(plan);
    final extra = await shelf.saveTimeline(
      SessionTimeline(title: 'Do not change me', blocks: [blocks[1]]),
    );
    final separate = TimelineStore(root);
    await separate.write(
      SessionTimeline(title: 'Working', blocks: [blocks[1]]),
      [blocks[1]],
    );
    final draft = File('${root.path}/session-timeline.json');
    final initialDraft = await draft.readAsBytes();
    await shelf.pin(extra.id);
    await shelf.pin(selected.id);
    final managedOld = (await library.list()).firstWhere(
      (item) => item.key == old.key,
    );
    await expectLater(
      RecordingRemoval(library).remove(managedOld),
      throwsA(isA<AudioInUse>()),
    );
    final revised = await shelf.replaceNamedTimelineBed(
      selected,
      oldKey: old.key,
      newKey: fresh.key,
    );
    final result = (await shelf.load(revised.id)).recipe!.timeline!;
    final expected = plan.toJson();
    expected['blocks'] = [
      {...blocks.first.toJson(), 'bed': fresh.key},
      blocks[1].toJson(),
      {...blocks.last.toJson(), 'bed': fresh.key},
    ];
    expect(result.toJson(), expected);
    expect(await WebBackupStore(root).morningPins(), [extra.id, revised.id]);
    expect(
      (await shelf.load(extra.id)).recipe!.timeline!.blocks.single.toJson(),
      blocks[1].toJson(),
    );
    expect(await draft.readAsBytes(), initialDraft);
    expect(await File(library.pathOf(managedOld)).exists(), isTrue);
    await expectLater(
      shelf.replaceNamedTimelineBed(
        selected,
        oldKey: old.key,
        newKey: fresh.key,
      ),
      throwsA(anyOf(isA<FormatException>(), isA<FileSystemException>())),
    );
    await RecordingRemoval(library).remove(managedOld);
    expect(await File(library.pathOf(managedOld)).exists(), isFalse);
    expect(await draft.readAsBytes(), initialDraft);
  });

  test('rejects incompatible beds and reports remaining compact and voice references', () async {
    final root = await Directory.systemTemp.createTemp('ocf-bed-ranges-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final shelf = MorningSessionStore(library);
    final old = await seedBedReplacementAudio(root, 'Original', 15);
    final fragment = await seedBedReplacementAudio(root, 'Compact WAV', 5);
    final shorter = await seedBedReplacementAudio(root, 'Too short', 6);
    final longer = await seedBedReplacementAudio(root, 'Longer', 24);
    final blocks = [
      SessionSegment(
        title: 'Offset',
        bedKey: old.key,
        bedOffsetFrames: 4 * timelineRate,
        fixedFrames: 6 * timelineRate,
        voices: [],
      ),
      SessionSegment(
        title: 'Linked excerpt',
        bedKey: fragment.key,
        bedWindowStart: 5 * timelineRate,
        bedOriginalFrames: 15 * timelineRate,
        bedOriginalKey: old.key,
        fixedFrames: 4 * timelineRate,
        voices: [],
      ),
      SessionSegment(
        title: 'Voice reference',
        fixedFrames: 15 * timelineRate,
        voices: [SegmentVoice(old.key, 0, .8)],
      ),
    ];
    final original = await shelf.saveTimeline(
      SessionTimeline(title: 'Range check', blocks: blocks),
    );
    await shelf.pin(original.id);
    await expectLater(
      shelf.replaceNamedTimelineBed(
        original,
        oldKey: old.key,
        newKey: shorter.key,
      ),
      throwsA(
        isA<SavedBedDoesNotFit>().having(
          (e) => e.blocks.single.title,
          'incompatible block',
          'Offset',
        ),
      ),
    );
    expect(await WebBackupStore(root).morningPins(), [original.id]);
    final revised = await shelf.replaceNamedTimelineBed(
      original,
      oldKey: old.key,
      newKey: longer.key,
    );
    final timeline = (await shelf.load(revised.id)).recipe!.timeline!;
    expect(timeline.blocks[1].toJson(), blocks[1].toJson());
    expect(timeline.blocks[2].toJson(), blocks[2].toJson());
    final managedOld = (await library.list()).firstWhere(
      (item) => item.key == old.key,
    );
    await expectLater(
      RecordingRemoval(library).remove(managedOld),
      throwsA(
        isA<AudioInUse>().having(
          (e) => e.sessions.single.id,
          'remaining named blocker',
          revised.id,
        ),
      ),
    );
    expect(await File(library.pathOf(managedOld)).exists(), isTrue);
  });
}
