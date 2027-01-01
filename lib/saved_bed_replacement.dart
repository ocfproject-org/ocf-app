// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;

import 'media.dart';
import 'timeline.dart';

typedef SavedBedBlock = ({int index, String title});

/// A compact excerpt carries a relation to its original and an encoded window.
/// A bulk replacement may not discard or silently reinterpret that relation.
({List<SavedBedBlock> direct, List<SavedBedBlock> linked}) savedBedUses(
  SessionTimeline timeline,
  String oldKey,
) => (
  direct: [
    for (final (index, block) in timeline.blocks.indexed)
      if (block.bedKey == oldKey && block.bedOriginalKey == null)
        (index: index, title: block.title),
  ],
  linked: [
    for (final (index, block) in timeline.blocks.indexed)
      if (block.bedOriginalKey == oldKey ||
          block.bedKey == oldKey && block.bedOriginalKey != null)
        (index: index, title: block.title),
  ],
);

bool isReplacementBed(LocalAudio audio) =>
    audio.role == MediaRole.signalBed || audio.role == MediaRole.ambience;

final class SavedBedDoesNotFit implements Exception {
  const SavedBedDoesNotFit(this.blocks);
  final List<SavedBedBlock> blocks;
}

/// Swap exactly the directly referenced bed; preserve every other field,
/// including offsets, looping, voices, timeline identity, and fixed timing.
SessionTimeline replaceSavedBeds(
  SessionTimeline timeline,
  String oldKey,
  String newKey,
  Map<String, LocalAudio> media,
) {
  final old = media[oldKey];
  final next = media[newKey];
  final uses = savedBedUses(timeline, oldKey).direct;
  if (old == null ||
      next == null ||
      oldKey == newKey ||
      !isReplacementBed(next) ||
      uses.isEmpty) {
    throw const FormatException('The selected bed or saved session changed.');
  }
  final durations = timeline.resolveDurations(media);
  final previousFrames = old is RealtimeFocusAudio ? timelineMaxFrames : timelineFramesForSeconds(old.seconds);
  final nextFrames = next is RealtimeFocusAudio ? timelineMaxFrames : timelineFramesForSeconds(next.seconds);
  final incompatible = <SavedBedBlock>[];
  for (final use in uses) {
    final block = timeline.blocks[use.index];
    final offset = block.bedOffsetFrames;
    // A short non-looping bed may already leave silence at the end. Do not
    // introduce extra silence, or move an offset automatically to make it fit.
    final needed = math.min(durations[use.index], previousFrames - offset);
    if (next is RealtimeFocusAudio && offset != 0 || offset >= nextFrames ||
        !block.loopBed && nextFrames - offset < needed) {
      incompatible.add(use);
    }
  }
  if (incompatible.isNotEmpty) {
    throw SavedBedDoesNotFit(List.unmodifiable(incompatible));
  }
  final indices = {for (final use in uses) use.index};
  final replacementBlocks = <SessionSegment>[
      for (final (index, block) in timeline.blocks.indexed)
        if (indices.contains(index))
          SessionSegment.fromJson({...block.toJson(), 'bed': newKey})
        else
          block,
    ];
  final graph = timeline.arrangement;
  final updated = graph != null
      ? SessionTimeline.fromArrangement(graph.replaceMaterializedContent(replacementBlocks))
      : SessionTimeline(
    title: timeline.title,
    blocks: replacementBlocks,
    limitFrames: timeline.limitFrames,
    ending: timeline.ending,
    wakingMarkers: timeline.wakingMarkers,
    wakingTailFrames: timeline.wakingTailFrames,
    bedTransitionFrames: timeline.bedTransitionFrames,
    endFadeFrames: timeline.endFadeFrames,
    background: timeline.background, backgroundAudioKey: timeline.backgroundAudioKey,
    transitionCue: timeline.transitionCue,
    templateOrigin: timeline.templateOrigin,
    personalFunctionId: timeline.personalFunctionId,
  );
  updated.resolveSweeps(updated.resolveDurations(media));
  return updated;
}
