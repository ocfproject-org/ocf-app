// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'media.dart';
import 'guided_visual_slots.dart';
import 'session_artwork.dart';
import 'template_origin.dart';
import 'portable_store_access.dart';
import 'timeline_reusable_blocks.dart';

const timelineRate = 48000;
const timelineMaxFrames = 86400 * timelineRate;
const timelineMaxBlocks = 64;
const timelineMaxVoices = 8;
const selectableFocusLevels = [10, 11, 12, 15, 20, 21];
const focusSweepBefore = 30 * timelineRate;
const focusSweepAfter = 4 * timelineRate;
typedef TimelineSweep = ({int start, bool upward});

/// An explicitly user-directed, bed-independent directional texture overlay.
/// Uses the existing real stereo overlay, not a verified Focus transition.
enum UserStereoSweep { up, down }

UserStereoSweep? decodeUserStereoSweep(Object? value) => switch (value) {
  'up' => UserStereoSweep.up,
  'down' => UserStereoSweep.down,
  _ => throw const FormatException('Invalid user stereo sweep direction.'),
};
const wakingC1Tail = 30 * timelineRate;
const timelineBedTransitionMinFrames = timelineRate ~/ 4;
const timelineBedTransitionMaxFrames = 10 * timelineRate;
const timelineEndFadeMaxFrames = 300 * timelineRate;

int _endFade(Object? value) {
  if (value is! int ||
      value < timelineRate ||
      value > timelineEndFadeMaxFrames) {
    throw const FormatException('End fade must be between 1 and 300 seconds.');
  }
  return value;
}

int _bedTransition(Object? value) {
  if (value is! int ||
      value < timelineBedTransitionMinFrames ||
      value > timelineBedTransitionMaxFrames) {
    throw const FormatException(
      'Bed transition fade must be between 0.25 and 10 seconds.',
    );
  }
  return value;
}

enum TimelineBackground {
  white,
  pink,
  brown,
  rain,
  ocean,
  sweepingPink,
  rainFieldV1,
  oceanFieldV1,
  seaFieldV1;

  bool get isNatural => this == rain || this == ocean || isFieldRecording;
  bool get isFieldRecording =>
      this == rainFieldV1 || this == oceanFieldV1 || this == seaFieldV1;

  // Low nibble: 0 = no procedural background; bundled files use a separate path.
  int get nativeMixFlag => switch (this) {
    white => 1,
    pink => 2,
    brown => 3,
    rain || ocean || rainFieldV1 || oceanFieldV1 || seaFieldV1 => 0,
    sweepingPink => 4,
  };
}

enum TimelineTransitionCue { chime, gong }

enum TimelineEnding { unchanged, leaveAsleep, wakingC1 }

typedef WakingC1Markers = ({int returned, int closer, int lastWord});
typedef WakingC1Window = ({int start, int end});

const _maxDocumentBytes = 256 * 1024 + ((maxPortableArtwork + 2) ~/ 3) * 4;

final _mediaKey = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');

String _title(Object? value) {
  if (value is! String || value.trim().isEmpty || value.trim().length > 120) {
    throw const FormatException('Use a name between 1 and 120 characters.');
  }
  return value.trim();
}

String _bedSource(Object? value) => RealtimeFocusAudio.known(value) ? value as String : _source(value);

String _source(Object? value) {
  if (value is! String || !_mediaKey.hasMatch(value)) {
    throw const FormatException('Select an audio file from the library.');
  }
  return value;
}

int _frames(Object? value, {int min = 0}) {
  if (value is! int || value < min || value > timelineMaxFrames) {
    throw const FormatException('Set a time between zero and 24 hours.');
  }
  return value;
}

double _gain(Object? value) {
  if (value is! num || !value.isFinite || value < 0 || value > 1) {
    throw const FormatException('Set audio levels between zero and 100%.');
  }
  return value.toDouble();
}

Map<String, Object?> _object(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('This timeline item has an invalid format.');
  }
  return value;
}

List<Object?> _list(Object? value, int limit) {
  if (value is! List<Object?> || value.length > limit) {
    throw const FormatException(
      'This timeline has too many items or is invalid.',
    );
  }
  return value;
}

int timelineFramesForSeconds(double value) {
  if (!value.isFinite || value < 0 || value > 86400) {
    throw const FormatException('Set a time between zero and 24 hours.');
  }
  return (value * timelineRate).round();
}

class SegmentVoice {
  SegmentVoice(String key, int offset, double level)
    : audioKey = _source(key),
      startFrame = _frames(offset),
      gain = _gain(level);

  final String audioKey;
  final int startFrame;
  final double gain;

  factory SegmentVoice.fromJson(Map<String, Object?> data) => SegmentVoice(
    _source(data['source']),
    _frames(data['startFrame']),
    _gain(data['gain']),
  );

  Map<String, Object?> toJson() => {
    'source': audioKey,
    'startFrame': startFrame,
    'gain': gain,
  };
}

/// Immutable recipe, with no file paths and no copied audio data. Null
/// duration fits the latest voice end plus the specified tail; each offset
/// carries its own lead-in. The library's measured length is never stretched.
enum IntervalCueKind { chime, gong, audioFile }

/// Optional reminder on the elapsed playback clock within one bed block.
final class IntervalFocusCue {
  IntervalFocusCue({required this.minutes, required this.kind, this.audioKey,
    double gain = .35}) : gain = _gain(gain) {
    if(minutes<1 || minutes>60 || (kind==IntervalCueKind.audioFile)!=(audioKey!=null)) {
      throw const FormatException('Choose a reminder sound and interval from 1 to 60 minutes.');
    }
    if(audioKey != null) _bedSource(audioKey);
  }
  final int minutes;
  final IntervalCueKind kind;
  final String? audioKey;
  final double gain;
  static const maxSeconds=8;
  // The reminder is a short independent sound, not another continuous lane.
  static const liveSeconds = 4;
  bool accepts(LocalAudio? audio) => audio != null && audio.key == audioKey &&
      (audio is RealtimeFocusAudio || audio.seconds <= maxSeconds);
  String nativePath(ManagedLibrary library, LocalAudio audio) =>
      audio is RealtimeFocusAudio
          ? '${audio.nativeSource}?frames=${liveSeconds * timelineRate}'
          : library.pathOf(audio);
  int get frames => minutes*60*timelineRate;
  Map<String,Object?> toJson()=>{'minutes':minutes,'kind':kind.name,'gain':gain,
    if(audioKey!=null) 'audio':audioKey};
  factory IntervalFocusCue.fromJson(Object? value) {
    final data=_object(value);
    if(data.keys.any((k)=>!{'minutes','kind','gain','audio'}.contains(k)) ||
        data['minutes'] is! int || data['kind'] is! String) {
      throw const FormatException('Invalid interval reminder.');
    }
    final kind=IntervalCueKind.values.where((k)=>k.name==data['kind']).firstOrNull;
    if(kind==null) throw const FormatException('Unknown reminder sound.');
    if((kind==IntervalCueKind.audioFile)!=data.containsKey('audio')) throw const FormatException('Invalid reminder source.');
    return IntervalFocusCue(minutes:data['minutes'] as int,kind:kind,
      gain:_gain(data['gain']),audioKey:data['audio']==null?null:_bedSource(data['audio']));
  }
}

class SessionSegment {
  SessionSegment({
    required String title,
    String? bedKey,
    bool loopBed = false,
    double bedGain = .65,
    int bedOffsetFrames = 0,
    int bedWindowStart = 0,
    int bedOriginalFrames = 0,
    String? bedOriginalKey,
    required List<SegmentVoice> voices,
    int? fixedFrames,
    int tailFrames = 0,
    this.focusLevel,
    this.sweepToNext = false,
    this.userSweepDirection,
    this.intervalCue,
    int? exitSignalFrames,
  }) : title = _title(title),
       bedKey = bedKey == null ? null : _bedSource(bedKey),
       loopBed = loopBed,
       bedGain = _gain(bedGain),
       bedOffsetFrames = _frames(bedOffsetFrames),
       bedWindowStart = _frames(bedWindowStart),
       bedOriginalFrames = _frames(bedOriginalFrames),
       bedOriginalKey = bedOriginalKey == null ? null : _source(bedOriginalKey),
       voices = List.unmodifiable(
         _list(voices, timelineMaxVoices).cast<SegmentVoice>(),
       ),
       fixedFrames = fixedFrames == null ? null : _frames(fixedFrames, min: 2),
       tailFrames = _frames(tailFrames),
       exitSignalFrames = exitSignalFrames == null
           ? null
           : _frames(exitSignalFrames, min: timelineRate) {
    if (bedKey == null && (loopBed || intervalCue!=null) ||
        fixedFrames == null && voices.isEmpty ||
        fixedFrames != null && tailFrames != 0 ||
        (bedKey == null || RealtimeFocusAudio.known(bedKey)) && hasBedRange ||
        bedWindowStart > 0 && bedWindowStart >= bedOriginalFrames ||
        (bedOriginalFrames != 0) != (this.bedOriginalKey != null) ||
        bedOriginalFrames != 0 && !(this.bedKey?.endsWith('.wav') ?? false)) {
      throw const FormatException(
        'Choose a bed and duration, or add voice to fit.',
      );
    }
    if (focusLevel != null && !selectableFocusLevels.contains(focusLevel) ||
        sweepToNext && (focusLevel == null || focusLevel == 20)) {
      throw const FormatException(
        'Choose a supported awake Focus level for the outgoing sweep.',
      );
    }
    if (sweepToNext && userSweepDirection != null) {
      throw const FormatException(
        'Choose either a Focus sweep or a user stereo sweep.',
      );
    }
    if (this.exitSignalFrames != null &&
        (sweepToNext || userSweepDirection != null)) {
      throw const FormatException(
        'Choose either an exit signal or a stereo sweep at this block’s end.',
      );
    }
  }

  final String title;
  final int? focusLevel;
  final bool sweepToNext;
  final UserStereoSweep? userSweepDirection;
  final IntervalFocusCue? intervalCue;
  final int? exitSignalFrames;
  bool get hasFocusSettings => focusLevel != null || sweepToNext;
  final String? bedKey;
  final bool loopBed;
  final double bedGain;
  final int bedOffsetFrames;
  final int bedWindowStart;
  final int bedOriginalFrames;
  final String? bedOriginalKey;
  bool get hasBedRange => bedOffsetFrames != 0 || bedOriginalFrames != 0;

  final List<SegmentVoice> voices;
  final int? fixedFrames;
  final int tailFrames;

  // Construction requires a fixed duration when no source is selected.
  bool get isSourceFree => bedKey == null && voices.isEmpty;

  SessionSegment rename(String name) => _copy(title: name);

  /// Sets absolute gains only on audio lanes present in this block.
  SessionSegment withLevels({double? bed, double? voice}) =>
      _copy(bed: bed, voice: voice);

  SessionSegment _copy({String? title, double? bed, double? voice}) =>
      copyGuidedBlockIdentity(SessionSegment(
        title: title ?? this.title,
        bedKey: bedKey,
        loopBed: loopBed,
        bedGain: bedKey == null ? bedGain : bed ?? bedGain,
        bedOffsetFrames: bedOffsetFrames,
        bedWindowStart: bedWindowStart,
        bedOriginalFrames: bedOriginalFrames,
        bedOriginalKey: bedOriginalKey,
        voices: voice == null
            ? voices
            : [
                for (final clip in voices)
                  SegmentVoice(clip.audioKey, clip.startFrame, voice),
              ],
        fixedFrames: fixedFrames,
        tailFrames: tailFrames,
        focusLevel: focusLevel,
        sweepToNext: sweepToNext,
        userSweepDirection: userSweepDirection,
        intervalCue: intervalCue,
        exitSignalFrames: exitSignalFrames,
      ), this);

  Iterable<String> get sources sync* {
    if (bedKey != null) yield bedKey!;
    if (intervalCue?.audioKey case final key?) yield key;
    for (final voice in voices) {
      yield voice.audioKey;
    }
  }

  int resolveFrames(Map<String, LocalAudio> library) {
    if (bedKey != null && !library.containsKey(bedKey)) {
      throw FormatException('Restore the missing bed for “$title”.');
    }
    if (bedKey case final key? when hasBedRange) {
      final available = timelineFramesForSeconds(library[key]!.seconds);
      if (bedOffsetFrames >= available ||
          bedOriginalFrames != 0 &&
              available > bedOriginalFrames - bedWindowStart) {
        throw FormatException(
          'The bed start or range is unavailable in “$title”.',
        );
      }
    }
    if(intervalCue?.audioKey case final key?) {
      final source=library[key];
      if(!intervalCue!.accepts(source)) {
        throw FormatException('Restore a reminder sound of at most eight seconds for “$title”.');
      }
    }
    var lastSpeech = 0;
    for (final voice in voices) {
      final source = library[voice.audioKey];
      if (source == null) {
        throw FormatException('Restore the missing voice clip for “$title”.');
      }
      final span = timelineFramesForSeconds(source.seconds);
      lastSpeech = math.max(lastSpeech, voice.startFrame + span);
    }
    if (fixedFrames case final limit?) {
      if (lastSpeech > limit) {
        throw FormatException('A voice clip runs past the end of “$title”.');
      }
    }
    final duration = fixedFrames ?? _frames(lastSpeech + tailFrames, min: 2);
    if (bedOriginalFrames != 0) {
      final included = timelineFramesForSeconds(library[bedKey]!.seconds);
      if (duration > included - bedOffsetFrames &&
          (loopBed || included < bedOriginalFrames - bedWindowStart)) {
        throw FormatException(
          '“$title” needs more audio than this compact copy includes. Choose the full bed or shorten the block.',
        );
      }
    }
    return duration;
  }

  factory SessionSegment.fromJson(Map<String, Object?> data) {
    if (data['loopBed'] is! bool ||
        data['focusLevel'] != null && data['focusLevel'] is! int ||
        data.containsKey('sweepToNext') && data['sweepToNext'] is! bool) {
      throw const FormatException('This segment has invalid loop settings.');
    }
    final segment = SessionSegment(
      title: _title(data['title']),
      bedKey: data['bed'] == null ? null : _bedSource(data['bed']),
      loopBed: data['loopBed'] as bool,
      bedGain: _gain(data['bedGain']),
      bedOffsetFrames: data.containsKey('bedOffsetFrames')
          ? _frames(data['bedOffsetFrames'])
          : 0,
      bedWindowStart: data.containsKey('bedWindowStart')
          ? _frames(data['bedWindowStart'])
          : 0,
      bedOriginalKey: data['bedOriginalKey'] == null
          ? null
          : _source(data['bedOriginalKey']),
      bedOriginalFrames: data.containsKey('bedOriginalFrames')
          ? _frames(data['bedOriginalFrames'])
          : 0,
      voices: _list(
        data['voices'],
        timelineMaxVoices,
      ).map((v) => SegmentVoice.fromJson(_object(v))).toList(),
      fixedFrames: data['fixedFrames'] == null
          ? null
          : _frames(data['fixedFrames'], min: 2),
      tailFrames: _frames(data['tailFrames']),
      focusLevel: data['focusLevel'] as int?,
      sweepToNext: data['sweepToNext'] == true,
      userSweepDirection: data.containsKey('userSweepDirection')
          ? decodeUserStereoSweep(data['userSweepDirection'])
          : null,
      intervalCue: data.containsKey('intervalCue') ? IntervalFocusCue.fromJson(data['intervalCue']) : null,
      exitSignalFrames: data.containsKey('exitSignalFrames')
          ? _frames(data['exitSignalFrames'], min: timelineRate)
          : null,
    );
    if (data.containsKey('visualPreparation') || data.containsKey('visualFocusLevel')) {
      throw const FormatException('Unversioned visual block identity.');
    }
    if (!data.containsKey('visualGuidance')) return segment;
    final visual = data['visualGuidance'];
    if (!persistGuidedVisualMetadata || visual is! Map<String, Object?> ||
        visual['schemaVersion'] != 1 ||
        visual.keys.any((key) => !const {'schemaVersion', 'preparation', 'focusLevel'}.contains(key)) ||
        (!visual.containsKey('preparation') && !visual.containsKey('focusLevel'))) {
      throw const FormatException('Unsupported visual block identity.');
    }
    final prep = visual['preparation'];
    final slot = GuidedPreparationSlot.values.where((slot) => slot.name == prep).firstOrNull;
    final visualFocus = visual['focusLevel'];
    if (visual.containsKey('preparation') && slot == null ||
        visual.containsKey('focusLevel') && (visualFocus is! int || visualFocus < 1 || visualFocus > 49 ||
            segment.focusLevel != null && segment.focusLevel != visualFocus)) {
      throw const FormatException('Invalid visual block identity.');
    }
    return withGuidedFocusLevel(withGuidedPreparationSlot(segment, slot), visualFocus as int?);
  }

  bool get hasGuidedVisualMetadata => persistGuidedVisualMetadata &&
      (guidedPreparationSlot(this) != null || guidedFocusLevel(this) != null);

  Map<String, Object?> toJson() => {
    'title': title,
    'bed': bedKey,
    'loopBed': loopBed,
    'bedGain': bedGain,
    if (bedOffsetFrames != 0) 'bedOffsetFrames': bedOffsetFrames,
    if (bedOriginalFrames != 0) 'bedOriginalFrames': bedOriginalFrames,
    if (bedOriginalKey != null) 'bedOriginalKey': bedOriginalKey,
    if (bedWindowStart != 0) 'bedWindowStart': bedWindowStart,
    'voices': voices.map((v) => v.toJson()).toList(),
    'fixedFrames': fixedFrames,
    'tailFrames': tailFrames,
    if (focusLevel != null) 'focusLevel': focusLevel,
    if (hasGuidedVisualMetadata)
      'visualGuidance': {
        'schemaVersion': 1,
        if (guidedPreparationSlot(this) case final slot?) 'preparation': slot.name,
        if (guidedFocusLevel(this) case final level?) 'focusLevel': level,
      },
    if (sweepToNext) 'sweepToNext': true,
    if (userSweepDirection != null)
      'userSweepDirection': userSweepDirection!.name,
    if (intervalCue != null) 'intervalCue': intervalCue!.toJson(),
    if (exitSignalFrames != null) 'exitSignalFrames': exitSignalFrames,
  };
}

class SessionTimeline {
  SessionTimeline({
    required String title,
    required List<SessionSegment> blocks,
    int limitFrames = 0,
    this.ending = TimelineEnding.unchanged,
    this.wakingMarkers,
    this.wakingTailFrames,
    this.templateOrigin,
    this.personalFunctionId,
    this.bedTransitionFrames,
    this.endFadeFrames,
    this.background,
    String? backgroundAudioKey,
    this.transitionCue,
  }) : title = _title(title),
       blocks = List.unmodifiable(
         _list(blocks, timelineMaxBlocks).cast<SessionSegment>(),
       ),
       limitFrames = _frames(limitFrames),
       backgroundAudioKey = backgroundAudioKey == null
           ? null
           : _bedSource(backgroundAudioKey),
       arrangement = null {
    if (background != null && this.backgroundAudioKey != null) {
      throw const FormatException(
        'Choose one continuous timeline background source.',
      );
    }
    if (bedTransitionFrames != null) _bedTransition(bedTransitionFrames);
    if (endFadeFrames != null) _endFade(endFadeFrames);
    final personalId = personalFunctionId;
    if (personalId != null &&
        (templateOrigin != null ||
            !RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$').hasMatch(personalId))) {
      throw const FormatException('Invalid Personal Function identity.');
    }
    final markers = wakingMarkers;
    final tail = wakingTailFrames;
    if ((ending == TimelineEnding.wakingC1) !=
            (markers != null || tail != null) ||
        (markers != null && tail != null)) {
      throw const FormatException('Choose one Waking C1 timing method.');
    }
    if (tail != null) _frames(tail, min: timelineRate);
    if (markers != null) {
      _frames(markers.returned);
      _frames(markers.closer);
      _frames(markers.lastWord, min: 1);
      if (markers.returned > markers.closer ||
          markers.closer >= markers.lastWord) {
        throw const FormatException(
          'Put the closer after the waking return, and its last word after the closer starts.',
        );
      }
    }
  }

  /// An explicitly converted editable arrangement, persisted separately
  /// from legacy snapshot timelines. Playback always gets exact materialized
  /// blocks from its definitions and stable placement IDs.
  SessionTimeline.fromArrangement(ReusableTimeline graph)
    : arrangement = graph,
      title = graph.settings.title,
      blocks = List.unmodifiable(graph.materializeBlocks()),
      limitFrames = graph.settings.limitFrames,
      ending = graph.settings.ending,
      wakingMarkers = graph.settings.wakingMarkers,
      wakingTailFrames = graph.settings.wakingTailFrames,
      templateOrigin = graph.settings.templateOrigin,
      personalFunctionId = graph.settings.personalFunctionId,
      bedTransitionFrames = graph.settings.bedTransitionFrames,
      endFadeFrames = graph.settings.endFadeFrames,
      background = graph.settings.background,
      backgroundAudioKey = graph.settings.backgroundAudioKey,
      transitionCue = graph.settings.transitionCue;

  final ReusableTimeline? arrangement;
  final String title;
  final List<SessionSegment> blocks;
  final int limitFrames;
  final TimelineEnding ending;
  final WakingC1Markers? wakingMarkers;
  final int? wakingTailFrames;
  final TemplateOrigin? templateOrigin;

  /// An explicit maximum for joins between adjacent beds. Null keeps Auto.
  final int? bedTransitionFrames;

  /// Optional shared stereo fade at natural completion. Early time limits
  /// retain their existing timer fade and do not use this preference.
  final int? endFadeFrames;

  /// Optional mix lanes. Null keeps existing recipes and playback unchanged.
  final TimelineBackground? background;

  /// Optional managed audio key for a custom continuous background.
  /// Mutually exclusive with procedural/bundled [background].
  final String? backgroundAudioKey;
  final TimelineTransitionCue? transitionCue;

  /// Optional learning metadata for sessions created without an official
  /// recording source. It has no effect on playback format or eligibility.
  final String? personalFunctionId;
  String? get practicedFunctionId =>
      templateOrigin?.functionId ?? personalFunctionId;
  bool get hasEndingSettings => ending != TimelineEnding.unchanged;
  bool get hasFocusSettings => blocks.any((b) => b.hasFocusSettings);
  bool get hasUserSweeps => blocks.any((b) => b.userSweepDirection != null);
  bool get hasGuidedVisualMetadata => persistGuidedVisualMetadata &&
      (blocks.any((b) => b.hasGuidedVisualMetadata) ||
       (arrangement?.definitions.any((d) => d.hasGuidedVisualMetadata) ?? false));
  bool get hasIntervalCues => arrangement?.hasIntervalSettings ??
      blocks.any((b)=>b.intervalCue!=null);
  bool get hasExitSignals => blocks.any((b) => b.exitSignalFrames != null);
  bool get hasBedRanges => blocks.any((b) => b.hasBedRange);
  bool get hasSourceFreeBlocks => blocks.any((b) => b.isSourceFree);
  bool get _usesV12 => background == TimelineBackground.sweepingPink;
  bool get _usesV13 => background?.isFieldRecording ?? false;
  bool get _usesV10 => (background?.isNatural ?? false) && !_usesV13;
  bool get _usesV9 =>
      background != null || transitionCue != null || hasSourceFreeBlocks;
  Set<String> get sources => {
    if (backgroundAudioKey case final key?) key,
    for (final block in blocks) ...block.sources,
    ...?arrangement?.definitionSources,
  };

  /// Replace a reviewed custom background reference without changing block or
  /// placement identity, timing or other global settings.
  SessionTimeline replaceBackgroundAudio(String replacementKey) {
    if (backgroundAudioKey == null) {
      throw const FormatException('This timeline has no custom background.');
    }
    if (arrangement case final graph?) {
      return SessionTimeline.fromArrangement(
        graph.withSettings(
          graph.settings.replaceBackgroundAudio(replacementKey),
        ),
      );
    }
    return SessionTimeline(
      title: title,
      blocks: blocks,
      limitFrames: limitFrames,
      ending: ending,
      wakingMarkers: wakingMarkers,
      wakingTailFrames: wakingTailFrames,
      templateOrigin: templateOrigin,
      personalFunctionId: personalFunctionId,
      bedTransitionFrames: bedTransitionFrames,
      endFadeFrames: endFadeFrames,
      backgroundAudioKey: replacementKey,
      transitionCue: transitionCue,
    );
  }

  List<int> resolveDurations(Map<String, LocalAudio> library) {
    if (backgroundAudioKey case final key?) {
      final item = library[key];
      if (item == null ||
          !const {
            MediaRole.ambience,
            MediaRole.signalBed,
          }.contains(item.role)) {
        throw const FormatException(
          'Restore the missing or incompatible timeline background audio.',
        );
      }
    }
    final durations = [
      for (final block in blocks) block.resolveFrames(library),
    ];
    final total = _frames(durations.fold<int>(0, (int sum, d) => sum + d));
    final windows = resolveWakingWindows(durations);
    if (endFadeFrames case final fade?) {
      if (fade > total) {
        throw const FormatException('End fade is longer than the timeline.');
      }
      if (limitFrames == 0 || limitFrames >= total) {
        final start = total - fade;
        if (windows.any((window) => window.end > start) ||
            resolveSweeps(durations).any(
              (sweep) =>
                  sweep.start + focusSweepBefore + focusSweepAfter > start,
            )) {
          throw const FormatException(
            'End fade overlaps a waking signal or Focus sweep. Shorten the fade or add a later block.',
          );
        }
        // The native planner checks the actual onset as well. A bed join
        // may start the cue earlier than the nominal block boundary.
        final joins = arrangement?.resolvedJoins;
        var boundary = 0;
        for (var i = 0; i + 1 < durations.length; i++) {
          boundary += durations[i];
          final cue = joins == null ? transitionCue : joins[i].cue;
          if (cue == null) continue;
          final span = cue == TimelineTransitionCue.gong
              ? timelineRate * 7 ~/ 10
              : timelineRate * 38 ~/ 100;
          if (boundary + span > start) {
            throw const FormatException(
              'End fade overlaps a transition sound. Shorten the fade or add a later block.',
            );
          }
        }
      }
    }
    return durations;
  }

  List<TimelineSweep> resolveSweeps(List<int> durations) {
    if (durations.length != blocks.length) {
      throw const FormatException('The timeline timing is incomplete.');
    }
    final output = <TimelineSweep>[];
    final total = durations.fold<int>(0, (a, b) => a + b);
    final limit = limitFrames == 0 ? total : math.min(total, limitFrames);
    var cursor = 0, priorEnd = 0;
    for (final (index, block) in blocks.indexed) {
      final length = durations[index];
      cursor += length;
      final user = block.userSweepDirection;
      if (!block.sweepToNext && user == null) continue;
      if (index + 1 >= blocks.length) {
        throw FormatException(
          user == null
              ? '“${block.title}” needs a different awake Focus level in the next block for its sweep.'
              : '“${block.title}” needs a next block for its stereo sweep.',
        );
      }
      final current = block.focusLevel;
      final next = blocks[index + 1].focusLevel;
      if (user == null && (next == null || next == current || next == 20)) {
        throw FormatException(
          '“${block.title}” needs a different awake Focus level in the next block for its sweep.',
        );
      }
      final start = cursor - focusSweepBefore;
      final end = cursor + focusSweepAfter;
      if (length < focusSweepBefore || durations[index + 1] < focusSweepAfter) {
        throw FormatException(
          '“${block.title}” needs 30 seconds before the join and 4 seconds in the next block for its sweep.',
        );
      }
      if (start < priorEnd || end > limit) {
        throw FormatException(
          'The sweep after “${block.title}” overlaps another sweep or the time limit. Adjust the timeline or turn off the sweep.',
        );
      }
      output.add((
        start: start,
        upward: user == null ? next! > current! : user == UserStereoSweep.up,
      ));
      priorEnd = end;
    }
    return output;
  }

  List<WakingC1Window> resolveWakingWindows(List<int> durations) {
    final endingWindow = resolveWakingC1(durations);
    if (!hasExitSignals) return [if (endingWindow != null) endingWindow];
    final sweeps = resolveSweeps(durations);
    final total = durations.fold<int>(0, (sum, length) => sum + length);
    final limit = limitFrames == 0 ? total : math.min(total, limitFrames);
    final windows = <WakingC1Window>[];
    var cursor = 0;
    for (final (i, length) in durations.indexed) {
      final start = cursor;
      cursor += length;
      // An early stop must not trigger the cue for an unfinished block.
      if (cursor > limit) break;
      final block = blocks[i];
      final tail = block.exitSignalFrames;
      if (tail == null) continue;
      if (cursor == limit && ending == TimelineEnding.leaveAsleep) {
        throw const FormatException(
          'Turn off the last block’s exit signal to leave the session asleep.',
        );
      }
      final window = (start: math.max(start, cursor - tail), end: cursor);
      if (sweeps.any(
        (s) =>
            s.start < window.end &&
            window.start < s.start + focusSweepBefore + focusSweepAfter,
      )) {
        throw FormatException(
          'The exit signal in “${block.title}” overlaps a stereo sweep.',
        );
      }
      if (endingWindow != null &&
          endingWindow.start < window.end &&
          window.start < endingWindow.end) {
        throw FormatException(
          'The exit signal in “${block.title}” overlaps the session’s waking return.',
        );
      }
      windows.add(window);
    }
    if (endingWindow != null) windows.add(endingWindow);
    windows.sort((a, b) => a.start.compareTo(b.start));
    return windows;
  }

  WakingC1Window? resolveWakingC1(List<int> durations) {
    final sweeps = resolveSweeps(durations);
    final markers = wakingMarkers;
    final tail = wakingTailFrames;
    if (markers == null && tail == null) return null;
    final total = durations.fold<int>(0, (a, b) => a + b);
    final limit = limitFrames == 0 ? total : math.min(total, limitFrames);
    if (tail != null) {
      var blockStart = 0;
      for (final (i, duration) in durations.indexed) {
        final blockEnd = blockStart + duration;
        if (limit <= blockEnd) {
          if (blocks[i].focusLevel == 20) {
            throw const FormatException(
              'The last playable block is Focus 20 sleep. Choose Leave asleep or add an awake ending.',
            );
          }
          final start = math.max(blockStart, limit - tail);
          if (sweeps.any(
            (s) =>
                s.start < limit &&
                start < s.start + focusSweepBefore + focusSweepAfter,
          )) {
            throw const FormatException(
              'The waking signal would overlap a stereo sweep. Shorten its duration or turn off the sweep.',
            );
          }
          return (start: start, end: limit);
        }
        blockStart = blockEnd;
      }
      throw const FormatException(
        'Add a final block for the Waking C1 signal.',
      );
    }
    final legacy = markers!;
    final end = legacy.lastWord + wakingC1Tail;
    if (end > limit) {
      final short = ((end - limit) / timelineRate).toStringAsFixed(3);
      throw FormatException(
        'Waking C1 needs 30 seconds after the last spoken word. Add or allow at least $short more seconds, or turn the signal off.',
      );
    }
    var cursor = 0;
    for (final (index, block) in blocks.indexed) {
      cursor += durations[index];
      if (block.focusLevel == 20 && cursor > legacy.returned) {
        throw const FormatException(
          'Waking C1 cannot run during or before a Focus 20 sleep block. Put the waking return after that block or choose Leave asleep.',
        );
      }
    }
    if (sweeps.any(
      (s) =>
          s.start < end &&
          legacy.closer < s.start + focusSweepBefore + focusSweepAfter,
    )) {
      throw const FormatException(
        'Waking C1 overlaps a stereo sweep. Adjust the ending timing or turn off that sweep.',
      );
    }
    return (start: legacy.closer, end: end);
  }

  factory SessionTimeline.fromJson(Map<String, Object?> data) {
    final version = data['schemaVersion'];
    if (version == 14 || version == 19) {
      if (data.length != 2 || !data.containsKey('arrangement')) {
        throw const FormatException('Invalid linked timeline envelope.');
      }
      final timeline=SessionTimeline.fromArrangement(
        ReusableTimeline.fromJson(_object(data['arrangement'])),
      );
      if((version==19)!=timeline.hasIntervalCues) throw const FormatException('Invalid linked reminder format.');
      return timeline;
    }
    if (data.containsKey('arrangement')) {
      throw const FormatException(
        'Linked timelines require timeline format 14.',
      );
    }
    if (version != 1 &&
        version != 2 &&
        version != 3 &&
        version != 4 &&
        version != 5 &&
        version != 6 &&
        version != 7 &&
        version != 8 &&
        version != 9 &&
        version != 10 &&
        version != 11 &&
        version != 12 &&
        version != 13 &&
        version != 15 &&
        version != 16 &&
        version != 17 && version != 18) {
      throw const FormatException('This timeline format is not supported.');
    }
    final hasEndFade = data.containsKey('endFadeFrames');
    if ((version == 11 && !hasEndFade) ||
        (version != 11 &&
            version != 12 &&
            version != 13 &&
            version != 15 &&
            version != 16 &&
            version != 17 && version != 18 &&
            hasEndFade)) {
      throw const FormatException('Invalid timeline end fade format.');
    }
    final hasBedTransition = data.containsKey('bedTransitionFrames');
    if (version != 9 &&
        version != 10 &&
        version != 11 &&
        version != 12 &&
        version != 13 &&
        version != 15 &&
        version != 16 &&
        version != 17 && version != 18 &&
        (version == 8) != hasBedTransition) {
      throw const FormatException('Invalid timeline bed transition format.');
    }
    final hasBackground = data.containsKey('background');
    final hasCustomBackground = data.containsKey('backgroundAudioKey');
    if (version != 18 && (version == 15 || version == 17) != hasCustomBackground ||
        (hasCustomBackground && hasBackground)) {
      throw const FormatException('Invalid custom timeline background format.');
    }
    final hasCue = data.containsKey('transitionCue');
    final background = switch (data['background']) {
      null when !hasBackground => null,
      'white' => TimelineBackground.white,
      'pink' => TimelineBackground.pink,
      'brown' => TimelineBackground.brown,
      'rain' => TimelineBackground.rain,
      'ocean' => TimelineBackground.ocean,
      'sweepingPink' => TimelineBackground.sweepingPink,
      'rainFieldV1' => TimelineBackground.rainFieldV1,
      'oceanFieldV1' => TimelineBackground.oceanFieldV1,
      'seaFieldV1' => TimelineBackground.seaFieldV1,
      _ => throw const FormatException('Unknown timeline background.'),
    };
    final transitionCue = switch (data['transitionCue']) {
      null when !hasCue => null,
      'chime' => TimelineTransitionCue.chime,
      'gong' => TimelineTransitionCue.gong,
      _ => throw const FormatException('Unknown timeline transition cue.'),
    };
    final ending = switch (data['ending']) {
      null => TimelineEnding.unchanged,
      'leaveAsleep' => TimelineEnding.leaveAsleep,
      'wakingC1' => TimelineEnding.wakingC1,
      _ => throw const FormatException('Unknown timeline ending.'),
    };
    final hasTail = data.containsKey('wakingTailFrames');
    final hasMarkers = data.containsKey('wakingMarkers');
    if ((version != 4 &&
            version != 5 &&
            version != 6 &&
            version != 7 &&
            version != 8 &&
            version != 9 &&
            version != 10 &&
            version != 11 &&
            version != 12 &&
            version != 13 &&
            version != 15 &&
            version != 16 &&
            version != 17 && version != 18 &&
            data.containsKey('ending')) ||
        (version == 5 && !hasTail) ||
        (hasTail &&
            version != 5 &&
            version != 6 &&
            version != 7 &&
            version != 8 &&
            version != 9 &&
            version != 10 &&
            version != 11 &&
            version != 12 &&
            version != 13 &&
            version != 15 &&
            version != 16 &&
            version != 17 && version != 18) ||
        (hasTail && ending != TimelineEnding.wakingC1) ||
        (hasMarkers != (ending == TimelineEnding.wakingC1 && !hasTail))) {
      throw const FormatException(
        'Invalid ending settings for this timeline format.',
      );
    }
    final markerData = hasMarkers ? _object(data['wakingMarkers']) : null;
    final personalId = data['personalFunctionId'];
    if (data.containsKey('personalFunctionId') && personalId is! String) {
      throw const FormatException('Invalid Personal Function identity.');
    }
    final hasOrigin = data.containsKey('templateOrigin');
    if (version != 10 && version != 8 &&
        version != 9 &&
        version != 10 &&
        version != 11 &&
        version != 12 &&
        version != 13 &&
        version != 15 &&
        version != 16 &&
        version != 17 && version != 18 &&
        (version == 7) != hasOrigin) {
      throw const FormatException('Invalid custom template provenance format.');
    }
    final timeline = SessionTimeline(
      personalFunctionId: personalId as String?,
      background: background,
      backgroundAudioKey: hasCustomBackground
          ? _bedSource(data['backgroundAudioKey'])
          : null,
      transitionCue: transitionCue,
      endFadeFrames: hasEndFade ? _endFade(data['endFadeFrames']) : null,
      bedTransitionFrames: hasBedTransition
          ? _bedTransition(data['bedTransitionFrames'])
          : null,
      templateOrigin: hasOrigin
          ? TemplateOrigin.fromJson(_object(data['templateOrigin']))
          : null,
      ending: ending,
      wakingTailFrames: hasTail
          ? _frames(data['wakingTailFrames'], min: timelineRate)
          : null,
      wakingMarkers: markerData == null
          ? null
          : (
              returned: _frames(markerData['returned']),
              closer: _frames(markerData['closer']),
              lastWord: _frames(markerData['lastWord']),
            ),
      title: _title(data['title']),
      blocks: _list(
        data['blocks'],
        timelineMaxBlocks,
      ).map((b) => SessionSegment.fromJson(_object(b))).toList(),
      limitFrames: _frames(data['limitFrames']),
    );
    if (version != 18 && (version == 16 || version == 17) != timeline.hasUserSweeps) {
      throw const FormatException('Invalid user stereo sweep format.');
    }
    if (version != 15 && version != 16 && version != 17 && version != 18 &&
        ((version == 13) != timeline._usesV13 ||
            (version == 12) != timeline._usesV12 ||
            (version != 11 &&
                ((version == 10) != timeline._usesV10 ||
                    ((version == 9 ||
                            version == 10 ||
                            version == 12 ||
                            version == 13) !=
                        timeline._usesV9))))) {
      throw const FormatException('Invalid timeline mix settings format.');
    }
    if (version == 1 && timeline.hasBedRanges) {
      throw const FormatException('Bed ranges require timeline format 2.');
    }
    if ((version == 1 || version == 2) && timeline.hasFocusSettings) {
      throw const FormatException('Focus settings require timeline format 3.');
    }
    if (version != 7 &&
        version != 8 &&
        version != 9 &&
        version != 10 &&
        version != 11 &&
        version != 12 &&
        version != 13 &&
        version != 15 &&
        version != 16 &&
        version != 17 && version != 18 &&
        ((version == 6) != timeline.hasExitSignals)) {
      throw const FormatException('Invalid per-block exit signal format.');
    }
    if((version==18)!=timeline.hasIntervalCues) throw const FormatException('Invalid interval reminder format.');
    return timeline;
  }

  Map<String, Object?> toJson() => arrangement != null
      ? {'schemaVersion': hasIntervalCues ? 19 : 14, 'arrangement': arrangement!.toJson()}
      : {
          'schemaVersion': hasIntervalCues ? 18 : hasUserSweeps && backgroundAudioKey != null
              ? 17
              : hasUserSweeps
              ? 16
              : backgroundAudioKey != null
              ? 15
              : _usesV13
              ? 13
              : _usesV12
              ? 12
              : endFadeFrames != null
              ? 11
              : _usesV10
              ? 10
              : _usesV9
              ? 9
              : bedTransitionFrames != null
              ? 8
              : templateOrigin != null
              ? 7
              : hasExitSignals
              ? 6
              : wakingTailFrames != null
              ? 5
              : hasEndingSettings
              ? 4
              : hasFocusSettings
              ? 3
              : hasBedRanges
              ? 2
              : 1,
          'title': title,
          if (templateOrigin != null)
            'templateOrigin': templateOrigin!.toJson(),
          if (personalFunctionId != null)
            'personalFunctionId': personalFunctionId,
          if (bedTransitionFrames != null)
            'bedTransitionFrames': bedTransitionFrames,
          if (endFadeFrames != null) 'endFadeFrames': endFadeFrames,
          if (background != null) 'background': background!.name,
          if (backgroundAudioKey != null)
            'backgroundAudioKey': backgroundAudioKey,
          if (transitionCue != null) 'transitionCue': transitionCue!.name,
          'blocks': blocks.map((b) => b.toJson()).toList(),
          'limitFrames': limitFrames,
          if (hasEndingSettings) 'ending': ending.name,
          if (wakingTailFrames != null) 'wakingTailFrames': wakingTailFrames,
          if (wakingMarkers case final markers?)
            'wakingMarkers': {
              'returned': markers.returned,
              'closer': markers.closer,
              'lastWord': markers.lastWord,
            },
        };
}

/// One atomic app-owned save for the in-progress assembly and reusable
/// presets. Loading a preset and adding it keeps an immutable snapshot.
typedef WorkingTimeline = ({
  SessionTimeline timeline,
  List<SessionSegment> presets,
  Uint8List? artwork,
});

class WorkingTimelineChanged implements Exception {
  const WorkingTimelineChanged();
}

class TimelineStore {
  TimelineStore(this.root);
  final Directory root;
  File get _file => File('${root.path}/session-timeline.json');

  Future<WorkingTimeline> read() => PortableStoreAccess.read(root, _read);

  /// Only a synthesized draft is eligible for localized default title copy.
  Future<({WorkingTimeline draft, bool isNew})> readForEditor() =>
      PortableStoreAccess.read(root, () async {
        final exists = await _file.exists();
        return (draft: await _read(exists: exists), isNew: !exists);
      });

  /// Commit only against the exact reviewed draft, never against a named
  /// session. Exclusive access prevents a competing save, removal or backup
  /// from changing the data between review validation and atomic write.
  Future<WorkingTimeline> updateWorking(
    WorkingTimeline reviewed,
    Future<SessionTimeline> Function(SessionTimeline current) update, {
    bool clearArtwork = false,
  }) => PortableStoreAccess.exclusive(root, () async {
    final current = await _read();
    if (jsonEncode(current.timeline.toJson()) !=
            jsonEncode(reviewed.timeline.toJson()) ||
        base64Encode(current.artwork ?? const []) !=
            base64Encode(reviewed.artwork ?? const [])) {
      throw const WorkingTimelineChanged();
    }
    final replacement = await update(current.timeline);
    final artwork = clearArtwork ? null : current.artwork;
    await _write(replacement, current.presets, artwork);
    return (timeline: replacement, presets: current.presets, artwork: artwork);
  });

  Future<WorkingTimeline> resetWorking(WorkingTimeline reviewed) =>
      updateWorking(
        reviewed,
        (_) async => SessionTimeline(title: 'My timeline', blocks: []),
        clearArtwork: true,
      );

  Future<WorkingTimeline> _read({bool? exists}) async {
    if (!(exists ?? await _file.exists())) {
      return (
        timeline: SessionTimeline(title: 'My timeline', blocks: []),
        presets: <SessionSegment>[],
        artwork: null,
      );
    }
    if (await _file.length() > _maxDocumentBytes) {
      throw const FormatException('The saved timeline is too large.');
    }
    final data = _object(jsonDecode(await _file.readAsString()));
    if (data['schemaVersion'] != 1 &&
        data['schemaVersion'] != 2 &&
        data['schemaVersion'] != 3 &&
        data['schemaVersion'] != 4 &&
        data['schemaVersion'] != 5 &&
        data['schemaVersion'] != 6 &&
        data['schemaVersion'] != 7 &&
        data['schemaVersion'] != 8 &&
        data['schemaVersion'] != 9 && data['schemaVersion'] != 10) {
      throw const FormatException(
        'The timeline library version is not supported.',
      );
    }
    final encoded = data['coverPng'];
    Uint8List? artwork;
    if (encoded != null) {
      if (encoded is! String ||
          encoded.length > ((maxPortableArtwork + 2) ~/ 3) * 4) {
        throw const FormatException('The timeline cover is invalid.');
      }
      artwork = base64Decode(encoded);
      await verifyPortableArtwork(artwork);
    }
    final timeline = SessionTimeline.fromJson(_object(data['timeline']));
    final presets = List<SessionSegment>.unmodifiable(
      _list(
        data['presets'],
        timelineMaxBlocks,
      ).map((value) => SessionSegment.fromJson(_object(value))),
    );
    final version = data['schemaVersion'];
    final usesUserSweeps =
        timeline.hasUserSweeps ||
        presets.any((p) => p.userSweepDirection != null);
    final intervals=timeline.hasIntervalCues || presets.any((p)=>p.intervalCue!=null);
    if((version==10)!=intervals) throw const FormatException('Invalid saved reminder format.');
    if (version != 10 && (version == 9) != usesUserSweeps)
      throw const FormatException('Invalid saved user sweep format.');
    if (version != 10 && version != 9 && (version == 8) != presets.any((p) => p.isSourceFree)) {
      throw const FormatException('Invalid saved empty block preset format.');
    }
    if (version != 8 &&
        version != 9 &&
        (version == 7) != (timeline.bedTransitionFrames != null)) {
      throw const FormatException(
        'Invalid saved timeline bed transition format.',
      );
    }
    return (timeline: timeline, artwork: artwork, presets: presets);
  }

  Future<void> write(
    SessionTimeline timeline,
    List<SessionSegment> presets, {
    Uint8List? artwork,
  }) =>
      PortableStoreAccess.write(root, () => _write(timeline, presets, artwork));

  Future<void> _write(
    SessionTimeline timeline,
    List<SessionSegment> presets,
    Uint8List? artwork,
  ) async {
    if (artwork != null) await verifyPortableArtwork(artwork);
    final json = jsonEncode({
      'schemaVersion':
          timeline.hasIntervalCues || presets.any((p)=>p.intervalCue!=null) ? 10 :
          timeline.hasUserSweeps ||
              presets.any((p) => p.userSweepDirection != null)
          ? 9
          : presets.any((p) => p.isSourceFree)
          ? 8
          : timeline.bedTransitionFrames != null
          ? 7
          : timeline.templateOrigin != null
          ? 6
          : timeline.hasExitSignals ||
                presets.any((p) => p.exitSignalFrames != null)
          ? 5
          : timeline.wakingTailFrames != null
          ? 4
          : timeline.hasEndingSettings
          ? 3
          : timeline.hasFocusSettings || presets.any((p) => p.hasFocusSettings)
          ? 2
          : 1,
      'timeline': timeline.toJson(),
      if (artwork != null) 'coverPng': base64Encode(artwork),
      'presets': _list(
        presets,
        timelineMaxBlocks,
      ).cast<SessionSegment>().map((p) => p.toJson()).toList(),
    });
    if (utf8.encode(json).length > _maxDocumentBytes) {
      throw const FormatException('The timeline library is too large.');
    }
    await root.create(recursive: true);
    final stage = await root.createTemp('.timeline-');
    try {
      final file = File('${stage.path}/timeline.json');
      await file.writeAsString(json, flush: true);
      await file.rename(_file.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }
}
