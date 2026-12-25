// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

final f10 = LocalAudio(
  'a' * 64,
  'wav',
  'Synthetic F10',
  MediaRole.signalBed,
  60,
);
final f12 = LocalAudio(
  'b' * 64,
  'wav',
  'Synthetic F12',
  MediaRole.signalBed,
  60,
);
final voice = LocalAudio(
  'c' * 64,
  'wav',
  'Synthetic narration',
  MediaRole.narration,
  13,
);
final compact = LocalAudio(
  'd' * 64,
  'wav',
  'Synthetic compact bed',
  MediaRole.signalBed,
  4,
);
final library = {
  for (final audio in [f10, f12, voice, compact]) audio.key: audio,
};
SessionSegment segment(
  LocalAudio bed,
  int seconds,
  int focus, {
  double gain = .6,
  bool sweep = false,
  bool loop = true,
  List<SegmentVoice> voices = const [],
}) => SessionSegment(
  title: 'Focus $focus',
  bedKey: bed.key,
  voices: voices,
  bedGain: gain,
  loopBed: loop,
  focusLevel: focus,
  fixedFrames: seconds * timelineRate,
  sweepToNext: sweep,
);

ReusableTimeline fixture() => ReusableTimeline(
  settings: SessionTimeline(
    title: 'Shared sequence',
    blocks: [],
    background: TimelineBackground.pink,
  ),
  definitions: [
    ReusableBlockDefinition.fromSegment('F10', segment(f10, 45, 10)),
    ReusableBlockDefinition.fromSegment('F12', segment(f12, 8, 12)),
  ],
  placements: [
    TimelinePlacement(
      id: 'first',
      definitionId: 'F10',
      fixedFrames: 45 * timelineRate,
    ),
    TimelinePlacement(
      id: 'middle',
      definitionId: 'F12',
      fixedFrames: 8 * timelineRate,
    ),
    TimelinePlacement(
      id: 'last',
      definitionId: 'F10',
      fixedFrames: 12 * timelineRate,
    ),
  ],
  joins: [TimelinePlacementJoin(fromId: 'first', toId: 'middle', sweep: true)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('same stable F10 definition has two independent durations and a single ordered upward edge', () {
    final graph = fixture();
    final timeline = graph.compile(library);
    final durations = timeline.resolveDurations(library);
    expect(durations, [45, 8, 12].map((s) => s * timelineRate));
    expect(timeline.blocks.map((b) => b.bedKey), [f10.key, f12.key, f10.key]);
    expect(timeline.blocks.map((b) => b.sweepToNext), [true, false, false]);
    expect(timeline.resolveSweeps(durations), [
      (start: 15 * timelineRate, upward: true),
    ]);
    final raw = jsonDecode(jsonEncode(graph.toJson())) as Map<String, Object?>;
    final restored = ReusableTimeline.fromJson(raw);
    expect(restored.toJson(), graph.toJson());
    expect(restored.compile(library).toJson(), timeline.toJson());

    // Changing one occurrence's timing never changes either definition or
    // another occurrence. Editing the content updates intended shared uses.
    final changed = graph.replacePlacement(
      graph.placements.last.withDuration(fixedFrames: 20 * timelineRate),
    );
    expect(
      changed.compile(library).resolveDurations(library),
      [45, 8, 20].map((s) => s * timelineRate),
    );
    expect(
      changed.definitions.map((d) => d.toJson()),
      graph.definitions.map((d) => d.toJson()),
    );
    final edited = changed.replaceDefinition(
      ReusableBlockDefinition.fromSegment(
        'F10',
        segment(f10, 45, 10, gain: .25),
      ),
    );
    expect(edited.compile(library).blocks.map((b) => b.bedGain), [
      .25,
      .6,
      .25,
    ]);
    expect(
      edited.compile(library).resolveDurations(library),
      [45, 8, 20].map((s) => s * timelineRate),
    );

    // Explicit clone detaches only this placement.
    final detached = edited
        .cloneOccurrence('last', 'F10-copy')
        .replaceDefinition(
          ReusableBlockDefinition.fromSegment(
            'F10-copy',
            segment(f10, 45, 10, gain: .9),
          ),
        );
    expect(detached.placements.map((p) => p.definitionId), [
      'F10',
      'F12',
      'F10-copy',
    ]);
    expect(detached.compile(library).blocks.map((b) => b.bedGain), [
      .25,
      .6,
      .9,
    ]);
    expect(graph.compile(library).blocks.map((b) => b.bedGain), [.6, .6, .6]);
  });

  test('reorder removes stale directed edge and deliberate reassignment obeys sweep windows', () {
    final moved = fixture().reorder(['first', 'last', 'middle']);
    expect(moved.removedJoins.single.key, ('first', 'middle'));
    expect(moved.timeline.joins, isEmpty);
    final compiled = moved.timeline.compile(library);
    expect(compiled.resolveSweeps(compiled.resolveDurations(library)), isEmpty);
    final invalid = moved.timeline.withJoin(
      TimelinePlacementJoin(fromId: 'last', toId: 'middle', sweep: true),
    );
    expect(() => invalid.compile(library), throwsFormatException);
    final valid = invalid.replacePlacement(
      invalid.placements[1].withDuration(fixedFrames: 30 * timelineRate),
    );
    final timeline = valid.compile(library);
    expect(timeline.resolveSweeps(timeline.resolveDurations(library)), [
      (start: 45 * timelineRate, upward: true),
    ]);
    expect(
      () => moved.timeline.withJoin(
        TimelinePlacementJoin(fromId: 'first', toId: 'middle', sweep: true),
      ),
      throwsFormatException,
    );
  });

  test('voice-overrun and compact-bed guards are applied per materialized occurrence', () {
    final tooLong = fixture().replaceDefinition(
      ReusableBlockDefinition.fromSegment(
        'F10',
        segment(f10, 45, 10, voices: [SegmentVoice(voice.key, 0, .7)]),
      ),
    );
    expect(() => tooLong.compile(library), throwsFormatException);
    final resized = tooLong.replacePlacement(
      tooLong.placements.last.withDuration(fixedFrames: 13 * timelineRate),
    );
    expect(
      resized.compile(library).blocks.last.voices.single.audioKey,
      voice.key,
    );

    final compactContent = SessionSegment(
      title: 'Excerpt',
      bedKey: compact.key,
      bedOriginalKey: f10.key,
      bedOriginalFrames: 60 * timelineRate,
      bedWindowStart: 2 * timelineRate,
      bedOffsetFrames: timelineRate,
      loopBed: false,
      voices: [],
      fixedFrames: 2 * timelineRate,
      focusLevel: 10,
    );
    final graph = fixture().replaceDefinition(
      ReusableBlockDefinition.fromSegment('F10', compactContent),
    );
    expect(() => graph.compile(library), throwsFormatException);
    final reduced = graph
        .replacePlacement(
          graph.placements.first.withDuration(fixedFrames: 3 * timelineRate),
        )
        .replacePlacement(
          graph.placements.last.withDuration(fixedFrames: 3 * timelineRate),
        );
    // Remove the old sweep deliberately by moving its target; no unsupported
    // compact source is extended and all other settings remain present.
    final safe = reduced
        .reorder(['first', 'last', 'middle'])
        .timeline
        .compile(library);
    expect(safe.blocks[0].bedOriginalKey, f10.key);
    expect(safe.blocks[1].bedWindowStart, 2 * timelineRate);
    expect(safe.blocks[1].bedOffsetFrames, timelineRate);
    expect(safe.blocks[0].loopBed, isFalse);
  });

  test('legacy equal snapshots are not auto-linked and retain exact existing timeline JSON', () {
    final a = segment(f10, 45, 10);
    final b = segment(f12, 8, 12);
    final legacy = SessionTimeline(
      title: 'Legacy',
      blocks: [a, b, a],
      limitFrames: 0,
      bedTransitionFrames: 2 * timelineRate,
      background: TimelineBackground.brown,
      transitionCue: TimelineTransitionCue.chime,
      personalFunctionId: 'OCF-EXP-007',
      ending: TimelineEnding.leaveAsleep,
      endFadeFrames: timelineRate,
    );
    final graph = ReusableTimeline.fromLegacy(legacy);
    expect(graph.placements.map((p) => p.definitionId).toSet().length, 3);
    expect(graph.legacySnapshot(library).toJson(), legacy.toJson());
    expect(graph.compile(library).toJson()['schemaVersion'], 14);
    final changed = graph.replaceDefinition(
      ReusableBlockDefinition.fromSegment(
        graph.placements.first.definitionId,
        a.withLevels(bed: .3),
      ),
    );
    expect(changed.compile(library).blocks.map((r) => r.bedGain), [.3, .6, .6]);
    expect(legacy.blocks[0].bedGain, .6);
  });

  test('strict graph rejects invalid identities, dangling references and stale joins; v8 preserves heterogeneous settings', () {
    final graph = fixture();
    final raw = graph.toJson();
    final stale = TimelinePlacementJoin(
      fromId: 'last',
      toId: 'first',
      sweep: true,
    );
    final duplicate = graph.joins.single;
    for (final bad in [
      {...raw, 'schemaVersion': 9},
      {...raw, 'format': 'org.ocf.timeline'},
      {
        ...raw,
        'placements': [
          ...graph.placements.map((p) => p.toJson()),
          graph.placements.first.toJson(),
        ],
      },
      {
        ...raw,
        'definitions': [graph.definitions.last.toJson()],
      },
      {
        ...raw,
        'joins': [stale.toJson()],
      },
      {
        ...raw,
        'joins': [duplicate.toJson(), duplicate.toJson()],
      },
      {...raw, 'unknown': true},
      {
        ...raw,
        'placements': [
          {
            'id': '../../x',
            'definitionId': 'F10',
            'fixedFrames': 2,
            'tailFrames': 0,
          },
        ],
      },
    ]) {
      expect(() => ReusableTimeline.fromJson(bad), throwsFormatException);
    }
    final heterogeneous = graph.withJoin(
      TimelinePlacementJoin(
        fromId: 'first',
        toId: 'middle',
        sweep: true,
        cue: PlacementCue.gong,
        fade: PlacementFade.duration,
        fadeFrames: 2 * timelineRate,
      ),
    );
    final round = ReusableTimeline.fromJson(heterogeneous.toJson());
    expect(round.joins.single.cue, PlacementCue.gong);
    expect(round.joins.single.fadeFrames, 2 * timelineRate);
    expect(round.compile(library).arrangement!.resolvedJoins, [
      (cue: TimelineTransitionCue.gong, bedTransitionFrames: 2 * timelineRate),
      (cue: null, bedTransitionFrames: null),
    ]);
    expect(() => round.legacySnapshot(library), throwsFormatException);
    final uniform = round.withJoin(
      TimelinePlacementJoin(
        fromId: 'middle',
        toId: 'last',
        cue: PlacementCue.gong,
        fade: PlacementFade.duration,
        fadeFrames: 2 * timelineRate,
      ),
    );
    expect(
      uniform.legacySnapshot(library).transitionCue,
      TimelineTransitionCue.gong,
    );
    expect(
      uniform.legacySnapshot(library).bedTransitionFrames,
      2 * timelineRate,
    );
  });

  test('v14 graph survives working store, pack, full backup and exact ordered native plan', () async {
    final dir = await Directory.systemTemp.createTemp('ocf-linked-store-');
    addTearDown(() => dir.delete(recursive: true));
    final graph = fixture()
        .withJoin(
          TimelinePlacementJoin(
            fromId: 'first',
            toId: 'middle',
            sweep: true,
            cue: PlacementCue.chime,
            fade: PlacementFade.duration,
            fadeFrames: 2 * timelineRate,
          ),
        )
        .withJoin(
          TimelinePlacementJoin(
            fromId: 'middle',
            toId: 'last',
            cue: PlacementCue.gong,
            fade: PlacementFade.duration,
            fadeFrames: timelineRate ~/ 4,
          ),
        );
    final timeline = graph.compile(library);
    final store = TimelineStore(dir);
    await store.write(timeline, []);
    final reopened = (await store.read()).timeline;
    expect(reopened.toJson(), timeline.toJson());
    expect(reopened.arrangement!.placements.map((p) => p.id), [
      'first',
      'middle',
      'last',
    ]);
    final plan = await buildNativeTimelinePlan(
      reopened,
      ManagedLibrary(dir),
      library.values,
    );
    expect(plan.joins, [
      (bedTransitionFrames: 2 * timelineRate, cue: 1),
      (bedTransitionFrames: timelineRate ~/ 4, cue: 2),
    ]);
    expect(plan.durations, [45, 8, 12].map((s) => s * timelineRate));
    expect(plan.sweeps.single.start, 15 * timelineRate);
    final pack = PackRecipe(
      timeline.title,
      MixDraft()..noise = null,
      [f10, f12],
      {},
      {},
      timeline,
    ).encode();
    expect(
      pack['requiredCapabilities'],
      contains('ocf.timeline.reusable-placements.v1'),
    );
    expect(PackRecipe.decode(pack).timeline!.toJson(), timeline.toJson());
    expect(
      () => PackRecipe.decode({
        ...pack,
        'requiredCapabilities': (pack['requiredCapabilities'] as List)
            .where((c) => c != 'ocf.timeline.reusable-placements.v1')
            .toList(),
      }),
      throwsFormatException,
    );
    for (final bad in [
      {...timeline.toJson(), 'schemaVersion': 11},
      {...timeline.toJson(), 'blocks': <Object?>[]},
      {
        'schemaVersion': 14,
        'arrangement': {...graph.toJson(), 'settings': timeline.toJson()},
      },
    ]) {
      expect(() => SessionTimeline.fromJson(bad), throwsFormatException);
    }
    // Backup roundtrip with source-free linked content, no external fixture.
    final source = await Directory('${dir.path}/source').create();
    final target = await Directory('${dir.path}/target').create();
    final work = await Directory('${dir.path}/work').create();
    final hold = SessionSegment(
      title: 'Silent',
      voices: [],
      fixedFrames: timelineRate,
    );
    final silent = ReusableTimeline(
      settings: SessionTimeline(title: 'Silent linked', blocks: []),
      definitions: [ReusableBlockDefinition.fromSegment('hold', hold)],
      placements: [
        TimelinePlacement(
          id: 'p1',
          definitionId: 'hold',
          fixedFrames: timelineRate,
        ),
        TimelinePlacement(
          id: 'p2',
          definitionId: 'hold',
          fixedFrames: 2 * timelineRate,
        ),
      ],
      joins: [
        TimelinePlacementJoin(
          fromId: 'p1',
          toId: 'p2',
          cue: PlacementCue.chime,
        ),
      ],
    );
    final arranged = silent.compile({});
    await TimelineStore(source).write(arranged, []);
    final backup = await prepareNativeBackup(source: source, workParent: work);
    addTearDown(backup.dispose);
    final prepared = await prepareNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
    );
    addTearDown(prepared.dispose);
    expect(prepared.unresolvedMedia, 0);
    await prepared.apply();
    expect(
      (await TimelineStore(target).read()).timeline.toJson(),
      arranged.toJson(),
    );
  });
}
