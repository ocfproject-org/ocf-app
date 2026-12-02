// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;

import 'media.dart';
import 'timeline.dart';

typedef BedInterval = ({int start, int end});
typedef BedCoverage = ({int originalFrames, List<BedInterval> intervals});

/// Candidate media intervals for packaging editable blocks. Coverage includes
/// the uncapped assembly so removing a playback limit cannot reveal missing
/// audio. This is a plan, not a promise of a smaller archive: the encoder must
/// first preserve the native PCM and then compare actual output sizes.
Map<String, BedCoverage> planTimelineBedCoverage(
  SessionTimeline timeline,
  Map<String, LocalAudio> library,
) {
  final durations = timeline.resolveDurations(library);
  final full = <String>{};
  final ranges = <String, List<BedInterval>>{};
  final lengths = <String, int>{};
  final prefix = List<int>.filled(durations.length, 0);
  final advance = List<int>.filled(durations.length, 0);
  final continuation = List<int>.filled(durations.length, 0);
  // Match the native overlap geometry. Legacy compact windows keep their
  // existing mapping; any missing margin naturally takes the shorter path.
  const edge = timelineRate ~/ 100;
  const overlapMax = 3 * timelineRate ~/ 2;
  for (var i = 0; i + 1 < durations.length; i++) {
    final from = timeline.blocks[i];
    final to = timeline.blocks[i + 1];
    if (from.bedKey == null || to.bedKey == null) continue;
    final outLength = timelineFramesForSeconds(library[from.bedKey]!.seconds);
    final inLength = timelineFramesForSeconds(library[to.bedKey]!.seconds);
    final loops =
        from.loopBed &&
        (from.bedOriginalFrames == 0 ||
            (from.bedWindowStart == 0 && from.bedOriginalFrames == outLength));
    final outEnd = from.bedOffsetFrames + advance[i] + durations[i];
    if (!loops && outEnd > outLength) continue;
    final phase = loops ? outEnd % outLength : 0;
    final room = loops
        ? (phase < edge ? 0 : outLength - phase)
        : math.max(0, outLength - outEnd);
    final inRoom = inLength - to.bedOffsetFrames;
    final time = math.min(
      overlapMax,
      math.min(durations[i] ~/ 4, durations[i + 1] ~/ 4),
    );
    final overlap = math.min(time, math.min(room, inRoom));
    if (overlap > 0 && overlap >= math.min(time, timelineRate ~/ 2)) {
      continuation[i] = overlap;
    } else {
      final early = math.min(time, inRoom ~/ 2);
      if (early < edge) continue;
      if (to.bedOffsetFrames >= early) {
        prefix[i + 1] = early;
      } else {
        advance[i + 1] = early;
      }
    }
  }
  for (final (i, block) in timeline.blocks.indexed) {
    full.addAll(block.voices.map((v) => v.audioKey));
    final key = block.bedKey;
    if (key == null) continue;
    // A portable range already has an original envelope mapping. Do not
    // transform that mapping again, or shorten a cycle that playback reaches.
    if (block.bedOriginalFrames != 0) {
      full.add(key);
      continue;
    }
    final length = lengths.putIfAbsent(
      key,
      () => timelineFramesForSeconds(library[key]!.seconds),
    );
    final start = block.bedOffsetFrames - prefix[i];
    final wantedEnd =
        block.bedOffsetFrames + advance[i] + durations[i] + continuation[i];
    if (block.loopBed && wantedEnd > length) {
      full.add(key);
      continue;
    }
    final end = math.min(length, wantedEnd);
    if (start < end) {
      ranges.putIfAbsent(key, () => []).add((start: start, end: end));
    } else {
      full.add(key);
    }
  }
  return Map.unmodifiable({
    for (final (key, intervals) in ranges.entries.map(
      (e) => (e.key, mergeBedIntervals(e.value)),
    ))
      if (!full.contains(key) &&
          !(intervals.length == 1 &&
              intervals.first.start == 0 &&
              intervals.first.end == lengths[key]))
        key: (originalFrames: lengths[key]!, intervals: intervals),
  });
}

List<BedInterval> mergeBedIntervals(Iterable<BedInterval> source) {
  final ordered = source.toList()..sort((a, b) => a.start.compareTo(b.start));
  final merged = <BedInterval>[];
  for (final range in ordered) {
    if (range.start < 0 || range.start >= range.end) {
      throw ArgumentError.value(range, 'source', 'Invalid audio interval');
    }
    if (merged.isEmpty || merged.last.end < range.start) {
      merged.add(range);
    } else {
      final previous = merged.last;
      merged[merged.length - 1] = (
        start: previous.start,
        end: math.max(previous.end, range.end),
      );
    }
  }
  return List.unmodifiable(merged);
}
