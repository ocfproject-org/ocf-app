// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/saved_bed_replacement.dart';
import 'package:ocf_preview/timeline.dart';

import 'saved_bed_replacement_test.dart' show seedBedReplacementAudio;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('draft replacement and reset preserve named sessions, reusable blocks and media', () async {
    final root = await Directory.systemTemp.createTemp('ocf-test-draft-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final shelf = MorningSessionStore(library);
    final store = TimelineStore(root);
    final old = await seedBedReplacementAudio(root, 'Old bed', 20);
    final next = await seedBedReplacementAudio(root, 'New bed', 25);
    final short = await seedBedReplacementAudio(root, 'Short bed', 1);
    final voice = await seedBedReplacementAudio(
      root,
      'Voice',
      4,
      role: MediaRole.narration,
    );
    final direct = SessionSegment(
      title: 'Intro',
      bedKey: old.key,
      bedOffsetFrames: timelineRate * 2,
      fixedFrames: timelineRate * 7,
      voices: [SegmentVoice(voice.key, 0, .7)],
    );
    final unrelated = SessionSegment(
      title: 'Closer',
      bedKey: next.key,
      fixedFrames: timelineRate,
      voices: [],
    );
    final timeline = SessionTimeline(
      title: 'Independent draft',
      blocks: [direct, unrelated, direct],
    );
    final savedCopy = await shelf.saveTimeline(timeline);
    final keep = await shelf.saveTimeline(
      SessionTimeline(title: 'Keep this session', blocks: [unrelated]),
    );
    await shelf.pin(keep.id);
    await store.write(timeline, [direct]);
    await shelf.deleteLocalSession(savedCopy.id);
    final inventory = {for (final item in await library.list()) item.key: item};
    final reviewed = await store.read();
    await expectLater(
      store.updateWorking(
        reviewed,
        (current) async =>
            replaceSavedBeds(current, old.key, short.key, inventory),
      ),
      throwsA(isA<SavedBedDoesNotFit>()),
    );
    expect((await store.read()).timeline.toJson(), timeline.toJson());
    await store.updateWorking(
      reviewed,
      (current) async =>
          replaceSavedBeds(current, old.key, next.key, inventory),
    );
    final replaced = await TimelineStore(root).read();
    expect(replaced.timeline.blocks.map((b) => b.bedKey), [
      next.key,
      next.key,
      next.key,
    ]);
    expect(replaced.timeline.blocks.first.toJson(), {
      ...direct.toJson(),
      'bed': next.key,
    });
    expect(replaced.timeline.blocks[1].toJson(), unrelated.toJson());
    expect(replaced.presets.single.toJson(), direct.toJson());
    await expectLater(
      store.resetWorking(reviewed),
      throwsA(isA<WorkingTimelineChanged>()),
    );
    await store.resetWorking(replaced);
    final cold = await TimelineStore(root).read();
    expect(cold.timeline.blocks, isEmpty);
    expect(cold.presets.single.toJson(), direct.toJson());
    expect((await shelf.pinned()).single.id, keep.id);
    expect(
      (await shelf.load(keep.id)).recipe?.timeline?.blocks.single.toJson(),
      unrelated.toJson(),
    );
    expect(File('${root.path}/media/${old.key}').existsSync(), isTrue);
    await expectLater(
      RecordingRemoval(library).remove(old),
      throwsA(
        isA<AudioInUse>().having(
          (item) => item.blocks.single,
          'remaining preset',
          (
            timelineTitle: null,
            index: 0,
            blockTitle: direct.title,
            recipe: jsonEncode(direct.toJson()),
          ),
        ),
      ),
    );
    await store.write(cold.timeline, []);
    await RecordingRemoval(library).remove(old);
    expect(File('${root.path}/media/${old.key}').existsSync(), isFalse);
    expect(File('${root.path}/media/${voice.key}').existsSync(), isTrue);
  });
}
