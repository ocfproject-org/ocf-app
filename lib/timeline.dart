// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'media.dart';
import 'session_artwork.dart';

const timelineRate = 48000;
const timelineMaxFrames = 86400 * timelineRate;
const timelineMaxBlocks = 64;
const timelineMaxVoices = 8;
const selectableFocusLevels = [10, 11, 12, 15, 20];
const focusSweepBefore = 30 * timelineRate;
const focusSweepAfter = 4 * timelineRate;
typedef TimelineSweep = ({int start, bool upward});
const wakingC1Tail = 30 * timelineRate;

enum TimelineEnding { unchanged, leaveAsleep, wakingC1 }

typedef WakingC1Markers = ({int returned, int closer, int lastWord});
typedef WakingC1Window = ({int start, int lastWord});

const _maxDocumentBytes = 256 * 1024 + ((maxPortableArtwork + 2) ~/ 3) * 4;

final _mediaKey = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');

String _title(Object? value) {
  if (value is! String || value.trim().isEmpty || value.trim().length > 120) {
    throw const FormatException('Use a name between 1 and 120 characters.');
  }
  return value.trim();
}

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
  }) : title = _title(title),
       bedKey = bedKey == null ? null : _source(bedKey),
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
       tailFrames = _frames(tailFrames) {
    if (bedKey == null && (loopBed || voices.isEmpty) ||
        fixedFrames == null && voices.isEmpty ||
        fixedFrames != null && tailFrames != 0 ||
        bedKey == null && hasBedRange ||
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
  }

  final String title;
  final int? focusLevel;
  final bool sweepToNext;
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

  SessionSegment rename(String name) => SessionSegment(
    title: name,
    bedKey: bedKey,
    loopBed: loopBed,
    bedGain: bedGain,
    bedOffsetFrames: bedOffsetFrames,
    bedWindowStart: bedWindowStart,
    bedOriginalFrames: bedOriginalFrames,
    bedOriginalKey: bedOriginalKey,
    voices: voices,
    fixedFrames: fixedFrames,
    tailFrames: tailFrames,
    focusLevel: focusLevel,
    sweepToNext: sweepToNext,
  );

  Iterable<String> get sources sync* {
    if (bedKey != null) yield bedKey!;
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
    return SessionSegment(
      title: _title(data['title']),
      bedKey: data['bed'] == null ? null : _source(data['bed']),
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
    );
  }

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
    if (sweepToNext) 'sweepToNext': true,
  };
}

class SessionTimeline {
  SessionTimeline({
    required String title,
    required List<SessionSegment> blocks,
    int limitFrames = 0,
    this.ending = TimelineEnding.unchanged,
    this.wakingMarkers,
  }) : title = _title(title),
       blocks = List.unmodifiable(
         _list(blocks, timelineMaxBlocks).cast<SessionSegment>(),
       ),
       limitFrames = _frames(limitFrames) {
    final markers = wakingMarkers;
    if ((ending == TimelineEnding.wakingC1) != (markers != null)) {
      throw const FormatException('Waking C1 needs all three timing markers.');
    }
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

  final String title;
  final List<SessionSegment> blocks;
  final int limitFrames;
  final TimelineEnding ending;
  final WakingC1Markers? wakingMarkers;
  bool get hasEndingSettings => ending != TimelineEnding.unchanged;
  bool get hasFocusSettings => blocks.any((b) => b.hasFocusSettings);
  bool get hasBedRanges => blocks.any((b) => b.hasBedRange);
  Set<String> get sources => {for (final block in blocks) ...block.sources};

  List<int> resolveDurations(Map<String, LocalAudio> library) {
    final durations = [
      for (final block in blocks) block.resolveFrames(library),
    ];
    _frames(durations.fold<int>(0, (int sum, d) => sum + d));
    resolveWakingC1(durations);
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
      if (!block.sweepToNext) continue;
      final current = block.focusLevel!;
      final next = index + 1 < blocks.length
          ? blocks[index + 1].focusLevel
          : null;
      if (next == null || next == current || next == 20) {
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
      output.add((start: start, upward: next > current));
      priorEnd = end;
    }
    return output;
  }

  WakingC1Window? resolveWakingC1(List<int> durations) {
    final sweeps = resolveSweeps(durations);
    final markers = wakingMarkers;
    if (markers == null) return null;
    final total = durations.fold<int>(0, (a, b) => a + b);
    final limit = limitFrames == 0 ? total : math.min(total, limitFrames);
    final end = markers.lastWord + wakingC1Tail;
    if (end > limit) {
      final short = ((end - limit) / timelineRate).toStringAsFixed(3);
      throw FormatException(
        'Waking C1 needs 30 seconds after the last spoken word. Add or allow at least $short more seconds, or turn the signal off.',
      );
    }
    var cursor = 0;
    for (final (index, block) in blocks.indexed) {
      cursor += durations[index];
      if (block.focusLevel == 20 && cursor > markers.returned) {
        throw const FormatException(
          'Waking C1 cannot run during or before a Focus 20 sleep block. Put the waking return after that block or choose Leave asleep.',
        );
      }
    }
    if (sweeps.any(
      (s) =>
          s.start < end &&
          markers.closer < s.start + focusSweepBefore + focusSweepAfter,
    )) {
      throw const FormatException(
        'Waking C1 overlaps a stereo sweep. Adjust the ending timing or turn off that sweep.',
      );
    }
    return (start: markers.closer, lastWord: markers.lastWord);
  }

  factory SessionTimeline.fromJson(Map<String, Object?> data) {
    final version = data['schemaVersion'];
    if (version != 1 && version != 2 && version != 3 && version != 4) {
      throw const FormatException('This timeline format is not supported.');
    }
    final ending = switch (data['ending']) {
      null => TimelineEnding.unchanged,
      'leaveAsleep' => TimelineEnding.leaveAsleep,
      'wakingC1' => TimelineEnding.wakingC1,
      _ => throw const FormatException('Unknown timeline ending.'),
    };
    if ((version != 4 && data.containsKey('ending')) ||
        (data.containsKey('wakingMarkers') !=
            (ending == TimelineEnding.wakingC1))) {
      throw const FormatException(
        'Invalid ending settings for this timeline format.',
      );
    }
    final markerData = ending == TimelineEnding.wakingC1
        ? _object(data['wakingMarkers'])
        : null;
    final timeline = SessionTimeline(
      ending: ending,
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
    if (version == 1 && timeline.hasBedRanges) {
      throw const FormatException('Bed ranges require timeline format 2.');
    }
    if ((version == 1 || version == 2) && timeline.hasFocusSettings) {
      throw const FormatException('Focus settings require timeline format 3.');
    }
    return timeline;
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': hasEndingSettings
        ? 4
        : hasFocusSettings
        ? 3
        : hasBedRanges
        ? 2
        : 1,
    'title': title,
    'blocks': blocks.map((b) => b.toJson()).toList(),
    'limitFrames': limitFrames,
    if (hasEndingSettings) 'ending': ending.name,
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
class TimelineStore {
  TimelineStore(this.root);
  final Directory root;
  File get _file => File('${root.path}/session-timeline.json');

  Future<
    ({
      SessionTimeline timeline,
      List<SessionSegment> presets,
      Uint8List? artwork,
    })
  >
  read() async {
    if (!await _file.exists()) {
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
        data['schemaVersion'] != 3) {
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
    return (
      timeline: SessionTimeline.fromJson(_object(data['timeline'])),
      artwork: artwork,
      presets: List<SessionSegment>.unmodifiable(
        _list(
          data['presets'],
          timelineMaxBlocks,
        ).map((value) => SessionSegment.fromJson(_object(value))),
      ),
    );
  }

  Future<void> write(
    SessionTimeline timeline,
    List<SessionSegment> presets, {
    Uint8List? artwork,
  }) async {
    if (artwork != null) await verifyPortableArtwork(artwork);
    final json = jsonEncode({
      'schemaVersion': timeline.hasEndingSettings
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
