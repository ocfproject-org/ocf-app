// SPDX-License-Identifier: Apache-2.0
import 'engine.dart';
import 'focus_sweeps.dart';
import 'media.dart';
import 'quick_play_ambience.dart';
import 'timeline.dart';

typedef NativeTimelinePlan = ({
  List<NativeTimelineBlock> blocks,
  List<NativeTimelineSweep> sweeps,
  List<NativeTimelineC1> waking,
  List<int> durations,
  int stop,
  int fade,
  int? endFadeFrames,
  List<NativeTimelineJoin> joins,
  List<NativeIntervalCue> intervals,
  int? bedTransitionFrames,
  int mixFlags,
  String? ambiencePath,
});

/// Eligibility only. The native engine must also confirm uninterrupted
/// natural completion before progress is written.
String? personalFunctionCompletionCandidate(
  SessionTimeline timeline, {
  required int stopFrames,
}) {
  if (stopFrames != 0 ||
      !timeline.blocks.any(
        (block) => block.voices.any((voice) => voice.gain > 0),
      )) {
    return null;
  }
  return timeline.practicedFunctionId;
}

/// One resolved plan for interactive playback and offline audio export.
Future<NativeTimelinePlan> buildNativeTimelinePlan(
  SessionTimeline timeline,
  ManagedLibrary library,
  Iterable<LocalAudio> media,
) async {
  // Resolve every plan again at playback/export. A portable recipe from
  // another device must never be interpreted as a filesystem path.
  final catalog = {
    for (final item in media) if (item is! RealtimeFocusAudio) item.key: item,
    ...RealtimeFocusAudio.available,
  };
  final durations = timeline.resolveDurations(catalog);
  final sweeps = await resolveFocusSweepAssets(
    library.root,
    timeline.resolveSweeps(durations),
  );
  final asset = switch (timeline.background) {
    TimelineBackground.rain => rainAmbienceAsset,
    TimelineBackground.ocean => oceanAmbienceAsset,
    TimelineBackground.rainFieldV1 => rainFieldV1Asset,
    TimelineBackground.oceanFieldV1 => oceanFieldV1Asset,
    TimelineBackground.seaFieldV1 => seaFieldV1Asset,
    _ => null,
  };
  final ambiencePath = timeline.backgroundAudioKey != null
      ? library.pathOf(catalog[timeline.backgroundAudioKey]!)
      : asset == null
      ? null
      : await quickPlayAmbiencePath(library.root, asset);
  final total = durations.fold<int>(0, (sum, length) => sum + length);
  // A longer cap must still play as a natural ending. Zero means no cap.
  final stop = timeline.limitFrames < total ? timeline.limitFrames : 0;
  String path(String key) => library.pathOf(catalog[key]!);
  final resolvedJoins = timeline.arrangement?.resolvedJoins;
  return (
    blocks: [
      for (final (i, block) in timeline.blocks.indexed)
        (
          bed: block.bedKey == null ? null : path(block.bedKey!),
          frames: durations[i],
          bedGain: block.bedGain,
          bedOffset: block.bedOffsetFrames,
          bedWindowStart: block.bedWindowStart,
          bedOriginalFrames: block.bedOriginalFrames,
          bedRepeat: block.loopBed,
          voices: [
            for (final voice in block.voices)
              (
                path: path(voice.audioKey),
                startFrame: voice.startFrame,
                gain: voice.gain,
              ),
          ],
        ),
    ],
    sweeps: sweeps,
    waking: timeline.resolveWakingWindows(durations),
    durations: durations,
    stop: stop,
    fade: stop <= timelineRate ? stop : timelineRate,
    endFadeFrames: timeline.endFadeFrames,
    intervals:[
      for(final (i,block) in timeline.blocks.indexed)
        if(block.intervalCue case final cue?)
          (blockIndex:i,periodFrames:cue.frames,kind:cue.kind.index+1,gain:cue.gain,
            path:cue.audioKey==null?null:cue.nativePath(library, catalog[cue.audioKey]!)),
    ],
    joins: <NativeTimelineJoin>[
      if (resolvedJoins != null)
        for (final join in resolvedJoins)
          (
            bedTransitionFrames: join.bedTransitionFrames ?? 0,
            cue: (join.cue?.index ?? -1) + 1,
          ),
    ],
    bedTransitionFrames: timeline.bedTransitionFrames,
    ambiencePath: ambiencePath,
    mixFlags:
        (timeline.background?.nativeMixFlag ?? 0) |
        (((timeline.transitionCue?.index ?? -1) + 1) << 4),
  );
}
