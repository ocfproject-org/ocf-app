// SPDX-License-Identifier: Apache-2.0
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'labs_measured_stereo.dart';

typedef NativeTimelineSweep = ({String path, int start});
typedef NativeTimelineC1 = ({int start, int end});
typedef NativeTimelineJoin = ({int bedTransitionFrames, int cue});

typedef NativeIntervalCue = ({int blockIndex,int periodFrames,int kind,double gain,String? path});

final class _IntervalCue extends Struct {
  @Uint32() external int blockIndex;
  @Uint64() external int periodFrames;
  @Uint32() external int kind;
  @Float() external double gain;
  external Pointer<Utf8> path;
}
Pointer<_IntervalCue> _allocateIntervals(Arena arena,List<NativeIntervalCue> cues) {
  if(cues.isEmpty) return nullptr;
  final out=arena<_IntervalCue>(cues.length);
  for(final (i,cue) in cues.indexed) {
    out[i]..blockIndex=cue.blockIndex..periodFrames=cue.periodFrames
      ..kind=cue.kind..gain=cue.gain..path=cue.path?.toNativeUtf8(allocator:arena)??nullptr;
  }
  return out;
}

Pointer<_TimelineJoin> _allocateJoins(Arena arena, List<NativeTimelineJoin> joins,
    List<NativeTimelineBlock> blocks) {
  if (joins.isEmpty) return nullptr;
  if (joins.length != blocks.length - 1 || joins.any((j) =>
      j.cue < 0 || j.cue > 2 || (j.bedTransitionFrames != 0 &&
      (j.bedTransitionFrames < 12000 || j.bedTransitionFrames > 480000)))) {
    throw const FormatException('Invalid native timeline joins.');
  }
  final native = arena<_TimelineJoin>(joins.length);
  for (final (i, join) in joins.indexed) {
    native[i]
      ..bedTransitionFrames = join.bedTransitionFrames
      ..cue = join.cue;
  }
  return native;
}

T _withTimeline<T>(
  List<NativeTimelineBlock> blocks,
  List<NativeTimelineSweep> sweeps,
  List<NativeTimelineC1> windows,
  T Function(
    Arena,
    Pointer<_TimelineBlock>,
    Pointer<_TimelineSweep>,
    Pointer<_TimelineC1>,
  )
  apply,
) {
  if (blocks.isEmpty ||
      blocks.length > 64 ||
      blocks.any((b) => b.voices.length > 8)) {
    throw const FormatException(
      'Add one to 64 blocks, with at most eight voice clips per block.',
    );
  }
  return using((arena) {
    final config = arena<_TimelineBlock>(blocks.length);
    for (final (i, block) in blocks.indexed) {
      final native = config[i];
      native
        ..bed = block.bed?.toNativeUtf8(allocator: arena) ?? nullptr
        ..frames = block.frames
        ..bedGain = block.bedGain
        ..bedOffset = block.bedOffset
        ..bedWindowStart = block.bedWindowStart
        ..bedOriginalFrames = block.bedOriginalFrames
        ..bedRepeat = block.bedRepeat ? 1 : 0
        ..voiceCount = block.voices.length;
      if (block.voices.isEmpty) {
        native.voices = nullptr;
        continue;
      }
      final voices = native.voices = arena<_TimelineVoice>(block.voices.length);
      for (final (j, voice) in block.voices.indexed) {
        voices[j]
          ..path = voice.path.toNativeUtf8(allocator: arena)
          ..startFrame = voice.startFrame
          ..gain = voice.gain;
      }
    }
    final effects = sweeps.isEmpty
        ? nullptr
        : arena<_TimelineSweep>(sweeps.length);
    for (final (index, sweep) in sweeps.indexed) {
      effects[index]
        ..path = sweep.path.toNativeUtf8(allocator: arena)
        ..startFrame = sweep.start;
    }
    if (windows.length > 65) {
      throw const FormatException('Too many waking signals.');
    }
    final waking = windows.isEmpty
        ? nullptr
        : arena<_TimelineC1>(windows.length);
    for (final (i, window) in windows.indexed) {
      waking[i]
        ..startFrame = window.start
        ..endFrame = window.end;
    }
    return apply(arena, config, effects, waking);
  });
}

final class _Engine extends Opaque {}

final class _Mix extends Struct {
  @Array(3)
  external Array<Pointer<Utf8>> files;
  @Array(4)
  external Array<Float> gains;
  @Int32()
  external int noise;
  @Uint32()
  external int loopMask;
  @Double()
  external double stopAfter;
  @Double()
  external double fade;
  @Double()
  external double speechOffset;
  @Double()
  external double speechLength;
  @Double()
  external double speechGap;
  @Double()
  external double ambienceCrossfade;
}

final class _TimelineVoice extends Struct {
  external Pointer<Utf8> path;
  @Uint64()
  external int startFrame;
  @Float()
  external double gain;
}

final class _TimelineBlock extends Struct {
  external Pointer<Utf8> bed;
  @Uint64()
  external int frames;
  external Pointer<_TimelineVoice> voices;
  @Uint32()
  external int voiceCount;
  @Uint32()
  external int bedRepeat;
  @Float()
  external double bedGain;
  @Uint64()
  external int bedOffset;
  @Uint64()
  external int bedWindowStart;
  @Uint64()
  external int bedOriginalFrames;
}

final class _TimelineC1 extends Struct {
  @Uint64()
  external int startFrame;
  @Uint64()
  external int endFrame;
}

final class _TimelineJoin extends Struct {
  @Uint64()
  external int bedTransitionFrames;
  @Uint32()
  external int cue;
}

final class _TimelineSweep extends Struct {
  external Pointer<Utf8> path;
  @Uint64()
  external int startFrame;
}

typedef NativeTimelineVoice = ({String path, int startFrame, double gain});
typedef NativeTimelineBlock = ({
  String? bed,
  int frames,
  List<NativeTimelineVoice> voices,
  bool bedRepeat,
  double bedGain,
  int bedOffset,
  int bedWindowStart,
  int bedOriginalFrames,
});

enum PlaybackState { stopped, playing, paused, expired, failed }

final class TimelineMixUnsupported extends FormatException {
  const TimelineMixUnsupported()
      : super('This audio engine does not support silent blocks, background sounds, or transition sounds.');
}

// Stored names and the first three ABI indices are stable. Natural sounds
// use a bundled file in the same configurable lane, never a noise generator.
enum NoiseColor {
  white, pink, brown, rain, ocean, sweepingPink, rainFieldV1, oceanFieldV1, seaFieldV1;
  bool get isNatural => this == rain || this == ocean || isFieldRecording;
  bool get isFieldRecording => this == rainFieldV1 || this == oceanFieldV1 || this == seaFieldV1;

  // The natural-sound UI indices are not native generator codes.
  int get nativeCode => switch (this) {
    white => 0,
    pink => 1,
    brown => 2,
    rain || ocean || rainFieldV1 || oceanFieldV1 || seaFieldV1 => -1,
    sweepingPink => 3,
  };
}

/// The native audio callback, not this binding, owns the session clock.
final class NativeEngine {
  NativeEngine({bool independent = false})
    : _lib = _openLibrary(),
      _ownsEngine = independent || !Platform.isAndroid {
    _ptr = _lib
        .lookupFunction<
          Pointer<_Engine> Function(),
          Pointer<_Engine> Function()
        >(_ownsEngine ? 'ocf_engine_new' : 'ocf_android_shared_engine')();
    if (_ptr == nullptr) throw StateError('Could not create audio engine.');
  }

  static DynamicLibrary _openLibrary() {
    if (Platform.isIOS || Platform.isMacOS) {
      return DynamicLibrary.executable();
    }
    return DynamicLibrary.open(_libraryName());
  }

  static String _libraryName() {
    if (Platform.isAndroid || Platform.isLinux) return 'libocf_engine.so';
    if (Platform.isWindows) {
      return File(Platform.resolvedExecutable).parent.uri
          .resolve('ocf_engine.dll')
          .toFilePath();
    }
    throw UnsupportedError('Native audio is unavailable on this platform.');
  }

  final DynamicLibrary _lib;
  final bool _ownsEngine;
  late final Pointer<_Engine> _ptr;
  late final _play = _lib
      .lookupFunction<
        Int32 Function(Pointer<_Engine>, Int32, Double, Double),
        int Function(Pointer<_Engine>, int, double, double)
      >('ocf_play_noise');
  late final _master = _lib
      .lookupFunction<
        Void Function(Pointer<_Engine>, Float),
        void Function(Pointer<_Engine>, double)
      >('ocf_master');
  late final _state = _command('ocf_state');
  late final _pause = _command('ocf_pause');
  late final _resume = _command('ocf_resume');
  late final _stop = _command('ocf_stop');
  late final _remaining = _lib
      .lookupFunction<
        Double Function(Pointer<_Engine>),
        double Function(Pointer<_Engine>)
      >('ocf_remaining');
  late final _trackCompleted = _command('ocf_track_completed');
  late final _practicePlay = _lib
      .lookupFunction<
        Int32 Function(Pointer<_Engine>, Pointer<Utf8>, Uint64),
        int Function(Pointer<_Engine>, Pointer<Utf8>, int)
      >('ocf_play_practice_file');
  late final _practiceReceipt = _lib
      .lookupFunction<
        Uint64 Function(Pointer<_Engine>),
        int Function(Pointer<_Engine>)
      >('ocf_take_practice_receipt');
  late final _wholeTrackReceipt = _command('ocf_take_whole_track_receipt');
  late final _wholeTimelineReceipt =
      _command('ocf_take_whole_timeline_receipt');
  late final _trackElapsed = _lib
      .lookupFunction<
        Double Function(Pointer<_Engine>),
        double Function(Pointer<_Engine>)
      >('ocf_track_elapsed');
  late final _trackDuration = _lib
      .lookupFunction<
        Double Function(Pointer<_Engine>),
        double Function(Pointer<_Engine>)
      >('ocf_track_duration');
  late final _timelineElapsed = _lib
      .lookupFunction<
        Double Function(Pointer<_Engine>),
        double Function(Pointer<_Engine>)
      >('ocf_timeline_elapsed');
  late final _timelineDuration = _lib
      .lookupFunction<
        Double Function(Pointer<_Engine>),
        double Function(Pointer<_Engine>)
      >('ocf_timeline_duration');
  late final _timelineSeek = _lib
      .lookupFunction<
        Int32 Function(Pointer<_Engine>, Double),
        int Function(Pointer<_Engine>, double)
      >('ocf_timeline_seek');
  late final _seekStatus = _command('ocf_track_seek_state');
  late final _seek = _lib
      .lookupFunction<
        Int32 Function(Pointer<_Engine>, Double),
        int Function(Pointer<_Engine>, double)
      >('ocf_track_seek');

  late final _free = _lib
      .lookupFunction<
        Void Function(Pointer<_Engine>),
        void Function(Pointer<_Engine>)
      >('ocf_engine_free');
  bool _closed = false;

  int Function(Pointer<_Engine>) _command(String name) =>
      _lib.lookupFunction<
        Int32 Function(Pointer<_Engine>),
        int Function(Pointer<_Engine>)
      >(name);
  void _check(int code) {
    if (code != 0) {
      throw StateError(
        'Could not control audio output (code $code). Check your output device.',
      );
    }
  }

  PlaybackState get state => PlaybackState.values[_state(_ptr)];
  double get remaining => _remaining(_ptr);
  bool get trackCompleted => _trackCompleted(_ptr) != 0;
  bool takeWholeTrackReceipt() => _wholeTrackReceipt(_ptr) != 0;
  double get trackElapsed => _trackElapsed(_ptr);
  double get trackDuration => _trackDuration(_ptr);
  double get playbackDuration => _timelineDuration(_ptr) > 0
      ? _timelineDuration(_ptr)
      : _trackDuration(_ptr);
  double get timelineElapsed => _timelineElapsed(_ptr);
  int get seekStatus => _seekStatus(_ptr);
  void seekTo(double seconds) => _check(
    _timelineDuration(_ptr) > 0
        ? _timelineSeek(_ptr, seconds)
        : _seek(_ptr, seconds),
  );

  /// Visual routes serialize committed seeks while native prebuffering is
  /// pending. A racing MA_BUSY is backpressure; every other error is real.
  bool tryVisualPracticeSeek(double seconds) {
    // Visual audio always owns a native timeline. Do not redirect a stale
    // visual request to an unrelated single-track transport.
    final code = _timelineSeek(_ptr, seconds);
    if (code == -19) return false; // MA_BUSY
    _check(code);
    return true;
  }

  void playNoise(NoiseColor color, double seconds, double fade) {
    if (color.isNatural) throw ArgumentError.value(color, 'color');
    _check(_play(_ptr, color.nativeCode, seconds, fade));
  }

  void playPracticeFile(String path, int id) => using(
    (arena) =>
        _check(_practicePlay(_ptr, path.toNativeUtf8(allocator: arena), id)),
  );

  int takePracticeReceipt() => _practiceReceipt(_ptr);

  bool takeWholeTimelineReceipt() => _wholeTimelineReceipt(_ptr) != 0;

  void playFile(String path, bool repeat, double seconds, double fade) =>
      _playFile('ocf_play_file', path, repeat, seconds, fade);

  /// Full recordings do not need the mixing margin retained by preview tools.
  void playRecording(String path, bool repeat, double seconds, double fade) =>
      _playFile('ocf_play_recording', path, repeat, seconds, fade);

  void _playFile(
    String symbol,
    String path,
    bool repeat,
    double seconds,
    double fade,
  ) {
    final play = _lib
        .lookupFunction<
          Int32 Function(
            Pointer<_Engine>,
            Pointer<Utf8>,
            Int32,
            Double,
            Double,
          ),
          int Function(Pointer<_Engine>, Pointer<Utf8>, int, double, double)
        >(symbol);
    using(
      (arena) => _check(
        play(
          _ptr,
          path.toNativeUtf8(allocator: arena),
          repeat ? 1 : 0,
          seconds,
          fade,
        ),
      ),
    );
  }

  void playFileExcerpt(String path, double from, double to) {
    final play = _lib
        .lookupFunction<
          Int32 Function(Pointer<_Engine>, Pointer<Utf8>, Double, Double),
          int Function(Pointer<_Engine>, Pointer<Utf8>, double, double)
        >('ocf_play_file_excerpt');
    using(
      (arena) =>
          _check(play(_ptr, path.toNativeUtf8(allocator: arena), from, to)),
    );
  }

  static Future<void> extractClipInBackground(
    String source,
    String destination,
    double from,
    double to,
  ) => Isolate.run(() => extractClip(source, destination, from, to));

  static Future<bool> extractSourceFlac(String source,String destination,double from,double to) =>
    Isolate.run(() {
      final extract = _openLibrary().lookupFunction<
        Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Double,Double),
        int Function(Pointer<Utf8>,Pointer<Utf8>,double,double)>('ocf_extract_source_flac');
      final code=using((arena)=>extract(source.toNativeUtf8(allocator:arena),
        destination.toNativeUtf8(allocator:arena),from,to));
      if(code==1)return false;
      if(code!=0)throw const FormatException('Could not extract lossless audio.');
      return true;
    });

  static Future<bool> encodeRecordingFlac(String source,String destination) =>
    Isolate.run(() {
      final encode = _openLibrary().lookupFunction<
        Int32 Function(Pointer<Utf8>,Pointer<Utf8>),
        int Function(Pointer<Utf8>,Pointer<Utf8>)>('ocf_encode_recording_flac');
      final result=using((arena)=>encode(source.toNativeUtf8(allocator:arena),
        destination.toNativeUtf8(allocator:arena)));
      if(result==1)return false;
      if(result!=0)throw const FormatException('Could not verify lossless recording.');
      return true;
    });

  static Future<bool> extractTimelineWindow(
    String source,
    String destination,
    int fromFrame,
    int endFrame,
    int originalFrames,
  ) => Isolate.run(() {
    final extract = _openLibrary()
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Uint64, Uint64, Uint64),
          int Function(Pointer<Utf8>, Pointer<Utf8>, int, int, int)
        >('ocf_extract_timeline_window');
    return using(
      (arena) =>
          extract(
            source.toNativeUtf8(allocator: arena),
            destination.toNativeUtf8(allocator: arena),
            fromFrame,
            endFrame,
            originalFrames,
          ) ==
          0,
    );
  });

  static void extractClip(
    String source,
    String destination,
    double from,
    double to,
  ) {
    final extract = _openLibrary()
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Double, Double),
          int Function(Pointer<Utf8>, Pointer<Utf8>, double, double)
        >('ocf_extract_clip');
    final code = using(
      (arena) => extract(
        source.toNativeUtf8(allocator: arena),
        destination.toNativeUtf8(allocator: arena),
        from,
        to,
      ),
    );
    if (code != 0) {
      throw const FormatException(
        'Could not extract that range. Check the start, end, and available space.',
      );
    }
  }

  static Future<Float32List> clipViewInBackground(
    String path,
    double from,
    double to,
    int columns,
    int bands,
  ) => Isolate.run(() => _clipView(path, from, to, columns, bands));

  static Float32List _clipView(
    String path,
    double from,
    double to,
    int columns,
    int bands,
  ) {
    final lib = _openLibrary();
    final inspect = lib
        .lookupFunction<
          Int32 Function(
            Pointer<Utf8>,
            Double,
            Double,
            Uint32,
            Uint32,
            Pointer<Float>,
          ),
          int Function(Pointer<Utf8>, double, double, int, int, Pointer<Float>)
        >('ocf_clip_view');
    final size = columns * (bands == 0 ? 2 : bands);
    return using((arena) {
      final output = arena<Float>(size);
      if (inspect(
            path.toNativeUtf8(allocator: arena),
            from,
            to,
            columns,
            bands,
            output,
          ) !=
          0) {
        throw const FormatException('This audio view could not be decoded.');
      }
      return Float32List.fromList(output.asTypedList(size));
    });
  }

  static Future<double> probeExcerptInBackground(String path) =>
      Isolate.run(() => fileDuration(path));

  static int audioStorageAvailable(String path) {
    final lib=_openLibrary();
    if(!lib.providesSymbol('ocf_audio_storage_available'))return -1;
    final check=lib.lookupFunction<Int64 Function(Pointer<Utf8>),int Function(Pointer<Utf8>)>('ocf_audio_storage_available');
    return using((arena)=>check(path.toNativeUtf8(allocator:arena)));
  }

  static int decodeSelectedAudio(String source, String output, {required bool ogg, String? cancelPath}) {
    final lib = _openLibrary();
    if (cancelPath != null) {
      if (!lib.providesSymbol('ocf_normalize_selected_audio_v2')) return -1;
      final decode = lib.lookupFunction<
        Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Int32, Pointer<Utf8>),
        int Function(Pointer<Utf8>, Pointer<Utf8>, int, Pointer<Utf8>)
      >('ocf_normalize_selected_audio_v2');
      return using((arena) => decode(source.toNativeUtf8(allocator: arena),
        output.toNativeUtf8(allocator: arena), ogg ? 1 : 0,
        cancelPath.toNativeUtf8(allocator: arena)));
    }
    if (!lib.providesSymbol('ocf_normalize_selected_audio')) return -1;
    final decode = lib.lookupFunction<
        Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Int32),
        int Function(Pointer<Utf8>, Pointer<Utf8>, int)
    >('ocf_normalize_selected_audio');
    return using((arena) => decode(source.toNativeUtf8(allocator: arena),
        output.toNativeUtf8(allocator: arena), ogg ? 1 : 0));
  }

  static double fileDuration(String path, {bool inspect = false}) {
    final lib = _openLibrary();
    final duration = lib
        .lookupFunction<
          Double Function(Pointer<Utf8>),
          double Function(Pointer<Utf8>)
        >(inspect ? 'ocf_inspect_file' : 'ocf_file_duration');
    return using((arena) => duration(path.toNativeUtf8(allocator: arena)));
  }

  void playMix({
    required List<String?> files,
    required List<double> gains,
    required NoiseColor? noise,
    required int loopMask,
    required double stopAfter,
    required double fade,
    required double speechOffset,
    required double speechLength,
    required double speechGap,
    required double ambienceCrossfade,
    DateTime? endAt,
    String? ambiencePath,
    bool reserveQuickPrimaryHeadroom = false,
    NativeIntervalCue? intervalCue,
  }) {
    if ((noise?.isNatural == true) != (ambiencePath != null) ||
        (ambiencePath != null && endAt != null)) {
      throw const FormatException('Invalid bundled mix background.');
    }
    if (ambiencePath != null && !_lib.providesSymbol('ocf_play_mix_ambience')) {
      throw const TimelineMixUnsupported();
    }
    // A wall deadline follows the system clock even while paused. A positive
    // stopAfter can end playback sooner. Ordinary mixes keep the pause-aware
    // audio timer when endAt is null.
    final play = _lib
        .lookupFunction<
          Int32 Function(Pointer<_Engine>, Pointer<_Mix>),
          int Function(Pointer<_Engine>, Pointer<_Mix>)
        >('ocf_play_mix');
    using((arena) {
      final ptr = arena<_Mix>();
      final config = ptr.ref;
      for (var i = 0; i < 3; i++) {
        config.files[i] = files[i]?.toNativeUtf8(allocator: arena) ?? nullptr;
      }
      for (var i = 0; i < 4; i++) {
        config.gains[i] = gains[i];
      }
      config.noise = noise?.nativeCode ?? -1;
      config.loopMask = loopMask;
      config.stopAfter = stopAfter;
      config.fade = fade;
      config.speechOffset = speechOffset;
      config.speechLength = speechLength;
      config.speechGap = speechGap;
      config.ambienceCrossfade = ambienceCrossfade;
      if(intervalCue!=null) {
        if(ambiencePath!=null||!_lib.providesSymbol('ocf_play_quick_mix_v2')) {
          throw const FormatException('This playback engine does not support interval reminders.');
        }
        final playInterval=_lib.lookupFunction<
          Int32 Function(Pointer<_Engine>,Pointer<_Mix>,Int64,Uint32,Pointer<_IntervalCue>),
          int Function(Pointer<_Engine>,Pointer<_Mix>,int,int,Pointer<_IntervalCue>)
        >('ocf_play_quick_mix_v2');
        _check(playInterval(_ptr,ptr,endAt?.millisecondsSinceEpoch??0,
          reserveQuickPrimaryHeadroom?1:0,_allocateIntervals(arena,[intervalCue])));
      } else if (reserveQuickPrimaryHeadroom) {
        if (ambiencePath != null ||
            !_lib.providesSymbol('ocf_play_quick_mix')) {
          throw const TimelineMixUnsupported();
        }
        final playQuick = _lib
            .lookupFunction<
              Int32 Function(Pointer<_Engine>, Pointer<_Mix>, Int64),
              int Function(Pointer<_Engine>, Pointer<_Mix>, int)
            >('ocf_play_quick_mix');
        _check(playQuick(_ptr, ptr, endAt?.millisecondsSinceEpoch ?? 0));
      } else if (ambiencePath != null) {
        final playAmbience = _lib.lookupFunction<
          Int32 Function(Pointer<_Engine>, Pointer<_Mix>, Pointer<Utf8>),
          int Function(Pointer<_Engine>, Pointer<_Mix>, Pointer<Utf8>)
        >('ocf_play_mix_ambience');
        _check(playAmbience(_ptr, ptr, ambiencePath.toNativeUtf8(allocator: arena)));
      } else if (endAt == null) {
        _check(play(_ptr, ptr));
      } else {
        final playUntil = _lib
            .lookupFunction<
              Int32 Function(Pointer<_Engine>, Pointer<_Mix>, Int64),
              int Function(Pointer<_Engine>, Pointer<_Mix>, int)
            >('ocf_play_mix_until');
        _check(playUntil(_ptr, ptr, endAt.millisecondsSinceEpoch));
      }
    });
  }

  void playTimeline(
    List<NativeTimelineBlock> blocks,
    double limit,
    double fade, {
    List<({String path, int start})> sweeps = const [],
    NativeTimelineC1? wakingC1,
    List<NativeTimelineC1> wakingWindows = const [],
    int? bedTransitionFrames,
    int mixFlags = 0,
    String? ambiencePath,
    int? endFadeFrames,
    List<NativeTimelineJoin> joins = const [],
    List<NativeIntervalCue> intervals=const [],
  }) {
    final needsV8 = joins.isNotEmpty;
    if (needsV8 && !_lib.providesSymbol('ocf_play_timeline_effects_v8')) {
      throw const FormatException('This playback engine does not support independent timeline joins.');
    }
    final needsV7 = endFadeFrames != null;
    if (needsV7 && !_lib.providesSymbol('ocf_play_timeline_effects_v7')) {
      throw const FormatException('This playback engine does not support a final timeline fade.');
    }
    final needsV5 = mixFlags != 0 || blocks.any((b) => b.bed == null && b.voices.isEmpty);
    final needsV6 = ambiencePath != null;
    if (needsV6 && !_lib.providesSymbol('ocf_play_timeline_effects_v6')) {
      throw const TimelineMixUnsupported();
    }
    if (needsV5 && !_lib.providesSymbol('ocf_play_timeline_effects_v5')) {
      throw const TimelineMixUnsupported();
    }
    if (bedTransitionFrames != null &&
        !_lib.providesSymbol('ocf_play_timeline_effects_v4')) {
      throw const FormatException(
        'This playback engine does not support adjustable bed transitions.',
      );
    }
    final play = bedTransitionFrames == null
        ? _lib.lookupFunction<
            Int32 Function(
              Pointer<_Engine>,
              Pointer<_TimelineBlock>,
              Uint32,
              Double,
              Double,
              Pointer<_TimelineSweep>,
              Uint32,
              Pointer<_TimelineC1>,
              Uint32,
            ),
            int Function(
              Pointer<_Engine>,
              Pointer<_TimelineBlock>,
              int,
              double,
              double,
              Pointer<_TimelineSweep>,
              int,
              Pointer<_TimelineC1>,
              int,
            )
          >('ocf_play_timeline_effects_v3')
        : null;
    final playWithTransition = bedTransitionFrames != null
        ? _lib.lookupFunction<
            Int32 Function(
              Pointer<_Engine>,
              Pointer<_TimelineBlock>,
              Uint32,
              Double,
              Double,
              Pointer<_TimelineSweep>,
              Uint32,
              Pointer<_TimelineC1>,
              Uint32,
              Uint64,
            ),
            int Function(
              Pointer<_Engine>,
              Pointer<_TimelineBlock>,
              int,
              double,
              double,
              Pointer<_TimelineSweep>,
              int,
              Pointer<_TimelineC1>,
              int,
              int,
            )
          >('ocf_play_timeline_effects_v4')
        : null;
    final playWithMix = needsV5
        ? _lib.lookupFunction<
            Int32 Function(
              Pointer<_Engine>,
              Pointer<_TimelineBlock>,
              Uint32,
              Double,
              Double,
              Pointer<_TimelineSweep>,
              Uint32,
              Pointer<_TimelineC1>,
              Uint32,
              Uint64,
              Uint32,
            ),
            int Function(
              Pointer<_Engine>,
              Pointer<_TimelineBlock>,
              int,
              double,
              double,
              Pointer<_TimelineSweep>,
              int,
              Pointer<_TimelineC1>,
              int,
              int,
              int,
            )
          >('ocf_play_timeline_effects_v5')
        : null;
    final playWithAmbience = needsV6
        ? _lib.lookupFunction<
            Int32 Function(Pointer<_Engine>, Pointer<_TimelineBlock>, Uint32,
                Double, Double, Pointer<_TimelineSweep>, Uint32,
                Pointer<_TimelineC1>, Uint32, Uint64, Uint32, Pointer<Utf8>),
            int Function(Pointer<_Engine>, Pointer<_TimelineBlock>, int,
                double, double, Pointer<_TimelineSweep>, int,
                Pointer<_TimelineC1>, int, int, int, Pointer<Utf8>)
          >('ocf_play_timeline_effects_v6')
        : null;
    final playWithEndFade = needsV7
        ? _lib.lookupFunction<
            Int32 Function(Pointer<_Engine>, Pointer<_TimelineBlock>, Uint32,
                Double, Double, Pointer<_TimelineSweep>, Uint32,
                Pointer<_TimelineC1>, Uint32, Uint64, Uint32, Pointer<Utf8>, Uint64),
            int Function(Pointer<_Engine>, Pointer<_TimelineBlock>, int,
                double, double, Pointer<_TimelineSweep>, int,
                Pointer<_TimelineC1>, int, int, int, Pointer<Utf8>, int)
          >('ocf_play_timeline_effects_v7')
        : null;
    if(intervals.isNotEmpty && !_lib.providesSymbol('ocf_play_timeline_effects_v9')) {
      throw const FormatException('This playback engine does not support interval reminders.');
    }
    final playWithIntervals = intervals.isNotEmpty
        ? _lib.lookupFunction<
            Int32 Function(Pointer<_Engine>, Pointer<_TimelineBlock>, Uint32,
                Double, Double, Pointer<_TimelineSweep>, Uint32,
                Pointer<_TimelineC1>, Uint32, Uint64, Uint32, Pointer<Utf8>, Uint64,
                Pointer<_TimelineJoin>, Uint32, Pointer<_IntervalCue>, Uint32),
            int Function(Pointer<_Engine>, Pointer<_TimelineBlock>, int,
                double, double, Pointer<_TimelineSweep>, int,
                Pointer<_TimelineC1>, int, int, int, Pointer<Utf8>, int,
                Pointer<_TimelineJoin>, int, Pointer<_IntervalCue>, int)
          >('ocf_play_timeline_effects_v9')
        : null;
    final playWithJoins = needsV8
        ? _lib.lookupFunction<
            Int32 Function(Pointer<_Engine>, Pointer<_TimelineBlock>, Uint32,
                Double, Double, Pointer<_TimelineSweep>, Uint32,
                Pointer<_TimelineC1>, Uint32, Uint64, Uint32, Pointer<Utf8>, Uint64,
                Pointer<_TimelineJoin>, Uint32),
            int Function(Pointer<_Engine>, Pointer<_TimelineBlock>, int,
                double, double, Pointer<_TimelineSweep>, int,
                Pointer<_TimelineC1>, int, int, int, Pointer<Utf8>, int,
                Pointer<_TimelineJoin>, int)
          >('ocf_play_timeline_effects_v8')
        : null;
    final windows = [if (wakingC1 != null) wakingC1, ...wakingWindows];
    _withTimeline(blocks, sweeps, windows, (arena, config, effects, waking) {
      final code = playWithIntervals != null
          ? playWithIntervals(_ptr,config,blocks.length,limit,fade,effects,sweeps.length,
              waking,windows.length,bedTransitionFrames??0,mixFlags,
              ambiencePath?.toNativeUtf8(allocator:arena)??nullptr,endFadeFrames??0,
              _allocateJoins(arena,joins,blocks),joins.length,
              _allocateIntervals(arena,intervals),intervals.length)
          : needsV8
          ? playWithJoins!(
              _ptr, config, blocks.length, limit, fade, effects, sweeps.length,
              waking, windows.length, bedTransitionFrames ?? 0, mixFlags,
              ambiencePath?.toNativeUtf8(allocator: arena) ?? nullptr,
              endFadeFrames ?? 0, _allocateJoins(arena, joins, blocks), joins.length,
            )
          : needsV7
          ? playWithEndFade!(
              _ptr, config, blocks.length, limit, fade, effects, sweeps.length,
              waking, windows.length, bedTransitionFrames ?? 0, mixFlags,
              ambiencePath?.toNativeUtf8(allocator: arena) ?? nullptr,
              endFadeFrames,
            )
          : needsV6
          ? playWithAmbience!(
              _ptr, config, blocks.length, limit, fade, effects, sweeps.length,
              waking, windows.length, bedTransitionFrames ?? 0, mixFlags,
              ambiencePath.toNativeUtf8(allocator: arena),
            )
          : needsV5
          ? playWithMix!(
              _ptr, config, blocks.length, limit, fade, effects, sweeps.length,
              waking, windows.length, bedTransitionFrames ?? 0, mixFlags,
            )
          : bedTransitionFrames == null
          ? play!(
              _ptr,
              config,
              blocks.length,
              limit,
              fade,
              effects,
              sweeps.length,
              waking,
              windows.length,
            )
          : playWithTransition!(
              _ptr,
              config,
              blocks.length,
              limit,
              fade,
              effects,
              sweeps.length,
              waking,
              windows.length,
              bedTransitionFrames,
            );
      if (code != 0) {
        throw StateError(
          'Could not play the timeline (code $code). Check the audio files and block timing.',
        );
      }
    });
  }

  bool get supportsGuidedVisualMix =>
      _lib.providesSymbol('ocf_play_guided_visual_mix_v1') &&
      _lib.providesSymbol('ocf_guided_visual_mix_gain_v1');

  /// Guided visual transport: one absolute timeline with three independent
  /// source lanes. Ordinary timeline APIs and their mix semantics are unchanged.
  void playVisualPracticeMix(NativeTimelineBlock block, {
    String? ambiencePath,
    required double ambienceGain,
  }) {
    if (!_lib.providesSymbol('ocf_play_guided_visual_mix_v1')) {
      throw const TimelineMixUnsupported();
    }
    if (!ambienceGain.isFinite || ambienceGain < 0 || ambienceGain > 1) {
      throw const FormatException('Invalid visual ambience level.');
    }
    final play = _lib.lookupFunction<
      Int32 Function(Pointer<_Engine>, Pointer<_TimelineBlock>, Pointer<Utf8>, Float),
      int Function(Pointer<_Engine>, Pointer<_TimelineBlock>, Pointer<Utf8>, double)
    >('ocf_play_guided_visual_mix_v1');
    _withTimeline([block], const [], const [], (arena, config, _, _) {
      _check(play(_ptr, config, ambiencePath?.toNativeUtf8(allocator: arena) ?? nullptr, ambienceGain));
    });
  }

  void setVisualPracticeGain(int lane, double value) {
    if (lane < 0 || lane > 2 || !value.isFinite || value < 0 || value > 1 ||
        !_lib.providesSymbol('ocf_guided_visual_mix_gain_v1')) {
      throw const FormatException('Invalid or unsupported visual audio level.');
    }
    final gain = _lib.lookupFunction<
      Int32 Function(Pointer<_Engine>, Uint32, Float),
      int Function(Pointer<_Engine>, int, double)
    >('ocf_guided_visual_mix_gain_v1');
    _check(gain(_ptr, lane, value));
  }

  void setGain(int lane, double value) {
    final gain = _lib
        .lookupFunction<
          Void Function(Pointer<_Engine>, Uint32, Float),
          void Function(Pointer<_Engine>, int, double)
        >('ocf_gain');
    gain(_ptr, lane, value);
  }

  void pause() => _check(_pause(_ptr));
  void resume() => _check(_resume(_ptr));
  void stop() => _check(_stop(_ptr));
  void setVolume(double volume) => _master(_ptr, volume);

  LabsVisualAudioTap openLabsVisualAudio() => LabsVisualAudioTap._(this);

  LabsMeasuredStereoTap? openLabsMeasuredStereo() {
    if (!labsMeasuredAnalysisEnabled || _closed) return null;
    try {
      final tap = _NativeMeasuredStereoTap(this);
      return (enable: tap.enable, read: tap.read, dispose: tap.dispose);
    } on ArgumentError {
      return null; // Optional symbols may be absent on other platforms.
    }
  }

  void dispose() {
    if (!_closed && _ownsEngine) _free(_ptr);
    _closed = true;
  }
}

final class _Recorder extends Opaque {}

/// One bounded consumer of an optional native Labs-only playback copy.
/// Normal builds never resolve the optional native symbols.
final class LabsVisualAudioTap {
  LabsVisualAudioTap._(this._engine)
    : _enable = _engine._lib
          .lookupFunction<
            Void Function(Pointer<_Engine>, Int32),
            void Function(Pointer<_Engine>, int)
          >('ocf_labs_visual_enable'),
      _read = _engine._lib
          .lookupFunction<
            Uint32 Function(Pointer<_Engine>, Pointer<Float>, Uint32),
            int Function(Pointer<_Engine>, Pointer<Float>, int)
          >('ocf_labs_visual_read'),
      _buffer = calloc<Float>(1024);

  final NativeEngine _engine;
  final void Function(Pointer<_Engine>, int) _enable;
  final int Function(Pointer<_Engine>, Pointer<Float>, int) _read;
  final Pointer<Float> _buffer;
  bool _closed = false;

  void enable(bool enabled) {
    if (!_closed && !_engine._closed) _enable(_engine._ptr, enabled ? 1 : 0);
  }

  Float32List? read() {
    if (_closed || _engine._closed) return null;
    final frames = _read(_engine._ptr, _buffer, 512);
    return frames == 0
        ? null
        : Float32List.fromList(_buffer.asTypedList(frames * 2));
  }

  void dispose() {
    if (_closed) return;
    enable(false);
    _closed = true;
    calloc.free(_buffer);
  }
}

final class _NativeMeasuredSpectrum extends Struct {
  @Uint64()
  external int firstFrame;
  @Uint32()
  external int sampleRate;
  @Uint32()
  external int pairCount;
  @Uint32()
  external int modulationCount;
  @Uint32()
  external int ambiguous;
  @Array(24)
  external Array<Double> leftHz;
  @Array(24)
  external Array<Double> rightHz;
  @Array(2)
  external Array<Uint32> modulationChannel;
  @Array(2)
  external Array<Double> modulationCarrierHz;
  @Array(2)
  external Array<Double> modulationRateHz;
  @Array(2)
  external Array<Double> modulationDepth;
}

final class _NativeMeasuredStereoTap {
  _NativeMeasuredStereoTap(this.engine)
    : enableNative = engine._lib
          .lookupFunction<
            Int32 Function(Pointer<_Engine>, Int32),
            int Function(Pointer<_Engine>, int)
          >('ocf_labs_analysis_enable'),
      readNative = engine._lib
          .lookupFunction<
            Int32 Function(Pointer<_Engine>, Pointer<_NativeMeasuredSpectrum>),
            int Function(Pointer<_Engine>, Pointer<_NativeMeasuredSpectrum>)
          >('ocf_labs_analysis_spectrum'),
      buffer = calloc<_NativeMeasuredSpectrum>();

  final NativeEngine engine;
  final int Function(Pointer<_Engine>, int) enableNative;
  final int Function(Pointer<_Engine>, Pointer<_NativeMeasuredSpectrum>)
  readNative;
  final Pointer<_NativeMeasuredSpectrum> buffer;
  bool closed = false;

  bool enable(bool enabled) =>
      !closed &&
      !engine._closed &&
      enableNative(engine._ptr, enabled ? 1 : 0) == 0;

  LabsMeasuredStereoReading? read() {
    if (closed || engine._closed || readNative(engine._ptr, buffer) != 1)
      return null;
    final row = buffer.ref;
    if (row.sampleRate != 48000 ||
        row.pairCount > 24 ||
        row.modulationCount > 2) {
      return null;
    }
    return LabsMeasuredStereoReading(
      pairs: [
        for (var i = 0; i < row.pairCount; i++)
          (leftHz: row.leftHz[i], rightHz: row.rightHz[i]),
      ],
      ambiguous: row.ambiguous != 0,
      am:
          row.modulationCount == 1 &&
              row.modulationChannel[0] <= 1 &&
              row.modulationRateHz[0].isFinite &&
              row.modulationRateHz[0] >= .65 &&
              row.modulationRateHz[0] <= 20
          ? (channel: row.modulationChannel[0], rateHz: row.modulationRateHz[0])
          : null,
    );
  }

  void dispose() {
    if (closed) return;
    enable(false);
    closed = true;
    calloc.free(buffer);
  }
}

final class NativeRecorder {
  NativeRecorder() : _lib = _openRecorderLibrary();

  static DynamicLibrary _openRecorderLibrary() => NativeEngine._openLibrary();

  final DynamicLibrary _lib;
  Pointer<_Recorder> _handle = nullptr;
  bool get active => _handle != nullptr;

  void start(String path) {
    if (active) throw StateError('A recording is already running.');
    final start = _lib
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Pointer<Pointer<_Recorder>>),
          int Function(Pointer<Utf8>, Pointer<Pointer<_Recorder>>)
        >('ocf_record_start');
    using((arena) {
      final ptr = arena<Pointer<_Recorder>>();
      final result = start(path.toNativeUtf8(allocator: arena), ptr);
      if (result != 0) {
        throw StateError(
          'Could not open the microphone or recording file (code $result).',
        );
      }
      _handle = ptr.value;
    });
  }

  void finish() {
    if (!active) return;
    final finish = _lib
        .lookupFunction<
          Int32 Function(Pointer<_Recorder>),
          int Function(Pointer<_Recorder>)
        >('ocf_record_finish');
    final ptr = _handle;
    _handle = nullptr;
    final result = finish(ptr);
    if (result != 0)
      throw StateError('Recording could not finish cleanly (code $result).');
  }
}

typedef _ExportProgress = Int32 Function(Uint64, Uint64, Pointer<Void>);
typedef _RenderFlacNative = Int32 Function(
  Pointer<_TimelineBlock>,
  Uint32,
  Pointer<_TimelineSweep>,
  Uint32,
  Uint64,
  Uint64,
  Pointer<_TimelineC1>,
  Uint32,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  Uint32,
  Pointer<NativeFunction<_ExportProgress>>,
  Pointer<Void>,
);
typedef _RenderFlacDart = int Function(
  Pointer<_TimelineBlock>,
  int,
  Pointer<_TimelineSweep>,
  int,
  int,
  int,
  Pointer<_TimelineC1>,
  int,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  int,
  Pointer<NativeFunction<_ExportProgress>>,
  Pointer<Void>,
);
typedef _RenderFlacTransitionNative = Int32 Function(
  Pointer<_TimelineBlock>,
  Uint32,
  Pointer<_TimelineSweep>,
  Uint32,
  Uint64,
  Uint64,
  Pointer<_TimelineC1>,
  Uint32,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  Uint32,
  Pointer<NativeFunction<_ExportProgress>>,
  Pointer<Void>,
  Uint64,
);
typedef _RenderFlacTransitionDart = int Function(
  Pointer<_TimelineBlock>,
  int,
  Pointer<_TimelineSweep>,
  int,
  int,
  int,
  Pointer<_TimelineC1>,
  int,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  int,
  Pointer<NativeFunction<_ExportProgress>>,
  Pointer<Void>,
  int,
);

typedef _RenderFlacMixNative = Int32 Function(
  Pointer<_TimelineBlock>,
  Uint32,
  Pointer<_TimelineSweep>,
  Uint32,
  Uint64,
  Uint64,
  Pointer<_TimelineC1>,
  Uint32,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  Uint32,
  Pointer<NativeFunction<_ExportProgress>>,
  Pointer<Void>,
  Uint64,
  Uint32,
);
typedef _RenderFlacMixDart = int Function(
  Pointer<_TimelineBlock>,
  int,
  Pointer<_TimelineSweep>,
  int,
  int,
  int,
  Pointer<_TimelineC1>,
  int,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  int,
  Pointer<NativeFunction<_ExportProgress>>,
  Pointer<Void>,
  int,
  int,
);

typedef _RenderFlacAmbienceNative = Int32 Function(
  Pointer<_TimelineBlock>, Uint32, Pointer<_TimelineSweep>, Uint32,
  Uint64, Uint64, Pointer<_TimelineC1>, Uint32, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, Uint32, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  Uint64, Uint32, Pointer<Utf8>,
);
typedef _RenderFlacAmbienceDart = int Function(
  Pointer<_TimelineBlock>, int, Pointer<_TimelineSweep>, int,
  int, int, Pointer<_TimelineC1>, int, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, int, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  int, int, Pointer<Utf8>,
);

typedef _RenderFlacEndFadeNative = Int32 Function(
  Pointer<_TimelineBlock>, Uint32, Pointer<_TimelineSweep>, Uint32,
  Uint64, Uint64, Pointer<_TimelineC1>, Uint32, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, Uint32, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  Uint64, Uint32, Pointer<Utf8>, Uint64,
);
typedef _RenderFlacEndFadeDart = int Function(
  Pointer<_TimelineBlock>, int, Pointer<_TimelineSweep>, int,
  int, int, Pointer<_TimelineC1>, int, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, int, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  int, int, Pointer<Utf8>, int,
);

typedef _RenderFlacJoinsNative = Int32 Function(
  Pointer<_TimelineBlock>, Uint32, Pointer<_TimelineSweep>, Uint32,
  Uint64, Uint64, Pointer<_TimelineC1>, Uint32, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, Uint32, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  Uint64, Uint32, Pointer<Utf8>, Uint64, Pointer<_TimelineJoin>, Uint32,
);
typedef _RenderFlacJoinsDart = int Function(
  Pointer<_TimelineBlock>, int, Pointer<_TimelineSweep>, int,
  int, int, Pointer<_TimelineC1>, int, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, int, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  int, int, Pointer<Utf8>, int, Pointer<_TimelineJoin>, int,
);

typedef _RenderFlacIntervalsNative = Int32 Function(
  Pointer<_TimelineBlock>, Uint32, Pointer<_TimelineSweep>, Uint32,
  Uint64, Uint64, Pointer<_TimelineC1>, Uint32, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, Uint32, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  Uint64, Uint32, Pointer<Utf8>, Uint64, Pointer<_TimelineJoin>, Uint32, Pointer<_IntervalCue>, Uint32,
);
typedef _RenderFlacIntervalsDart = int Function(
  Pointer<_TimelineBlock>, int, Pointer<_TimelineSweep>, int,
  int, int, Pointer<_TimelineC1>, int, Pointer<Utf8>, Pointer<Utf8>,
  Pointer<Uint8>, int, Pointer<NativeFunction<_ExportProgress>>, Pointer<Void>,
  int, int, Pointer<Utf8>, int, Pointer<_TimelineJoin>, int, Pointer<_IntervalCue>, int,
);

final class NativeFlacExport {
  NativeFlacExport() : _lib = NativeEngine._openLibrary() {
    _token = _lib
        .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
          'ocf_export_cancel_new',
        )();
    if (_token == nullptr)
      throw StateError('Could not start the audio export.');
  }

  static void publishFile(String staged, String target) {
    final code = publishNewLocalFile(staged, target);
    if (code == -8) {
      throw const FormatException(
        'A file already has that name. Choose a new name.',
      );
    }
    if (code != 0) {
      throw const FormatException(
        'Could not save the finished audio in that folder.',
      );
    }
  }

  /// Publish a regular file staged on the same filesystem without replacing a
  /// destination. The native ABI name predates other uses of this operation.
  static int publishNewLocalFile(String staged, String target) {
    final lib = NativeEngine._openLibrary();
    final publish = lib
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Pointer<Utf8>),
          int Function(Pointer<Utf8>, Pointer<Utf8>)
        >('ocf_publish_timeline_flac');
    return using(
      (arena) => publish(
        staged.toNativeUtf8(allocator: arena),
        target.toNativeUtf8(allocator: arena),
      ),
    );
  }

  final DynamicLibrary _lib;
  late final Pointer<Void> _token;
  bool _started = false;
  bool _closed = false;

  void cancel() {
    if (_closed) return;
    _lib.lookupFunction<
      Void Function(Pointer<Void>),
      void Function(Pointer<Void>)
    >('ocf_export_cancel_request')(_token);
  }

  // The request can be issued once. The receive port owns the token until
  // the worker exits, including an unexpected error or isolate shutdown.
  Future<bool> render({
    required List<NativeTimelineBlock> blocks,
    required List<NativeTimelineSweep> sweeps,
    required NativeTimelineC1? waking,
    List<NativeTimelineC1> wakingWindows = const [],
    required int stop,
    required int fade,
    int? bedTransitionFrames,
    int mixFlags = 0,
    String? ambiencePath,
    int? endFadeFrames,
    List<NativeTimelineJoin> joins = const [],
    List<NativeIntervalCue> intervals=const [],
    required String path,
    required String title,
    required Uint8List cover,
    required void Function(int, int) onProgress,
  }) async {
    if (_started) throw StateError('This audio export has already started.');
    _started = true;
    final port = ReceivePort();
    try {
      final needsV5 = mixFlags != 0 || blocks.any((b) => b.bed == null && b.voices.isEmpty);
      if(intervals.isNotEmpty && !_lib.providesSymbol('ocf_render_timeline_flac_v9')) {
        throw const FormatException('This audio exporter does not support interval reminders.');
      }
      if (joins.isNotEmpty && !_lib.providesSymbol('ocf_render_timeline_flac_v8')) {
        throw const FormatException('This audio exporter does not support independent timeline joins.');
      }
      if (endFadeFrames != null && !_lib.providesSymbol('ocf_render_timeline_flac_v7')) {
        throw const FormatException('This audio exporter does not support a final timeline fade.');
      }
      if (ambiencePath != null && !_lib.providesSymbol('ocf_render_timeline_flac_v6')) {
        throw const TimelineMixUnsupported();
      }
      if (needsV5 && !_lib.providesSymbol('ocf_render_timeline_flac_v5')) {
        throw const TimelineMixUnsupported();
      }
      if (bedTransitionFrames != null &&
          !_lib.providesSymbol('ocf_render_timeline_flac_v4')) {
        throw const FormatException(
          'This audio exporter does not support adjustable bed transitions.',
        );
      }
      await Isolate.spawn(
        _renderFlac,
        (
          announce: port.sendPort,
          blocks: blocks,
          sweeps: sweeps,
          waking: [if (waking != null) waking, ...wakingWindows],
          stop: stop,
          fade: fade,
          bedTransitionFrames: bedTransitionFrames,
          mixFlags: mixFlags,
          ambiencePath: ambiencePath,
          endFadeFrames: endFadeFrames,
          joins: joins,
          intervals: intervals,
          needsV5: needsV5,
          path: path,
          title: title,
          cover: TransferableTypedData.fromList([cover]),
          token: _token.address,
        ),
        onExit: port.sendPort,
        onError: port.sendPort,
        debugName: 'OCF timeline FLAC export',
      );
      int? code;
      await for (final event in port) {
        if (event == null) break;
        if (event is int) code = event;
        if (event case (int position, int total)) {
          // Progress observers cannot interrupt token lifetime.
          try {
            onProgress(position, total);
          } catch (_) {}
        }
      }
      if (code == 0) return true;
      if (code == -51) return false;
      throw StateError(
        'Could not render the session audio (code ${code ?? "unknown"}).',
      );
    } finally {
      port.close();
      _closed = true;
      _lib.lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('ocf_export_cancel_free')(_token);
    }
  }
}

typedef _FlacWork = ({
  SendPort announce,
  List<NativeTimelineBlock> blocks,
  List<NativeTimelineSweep> sweeps,
  List<NativeTimelineC1> waking,
  int stop,
  int fade,
  int? bedTransitionFrames,
  int mixFlags,
  String? ambiencePath,
  int? endFadeFrames,
  List<NativeTimelineJoin> joins,
  List<NativeIntervalCue> intervals,
  bool needsV5,
  String path,
  String title,
  TransferableTypedData cover,
  int token,
});

void _renderFlac(_FlacWork job) {
  final lib = NativeEngine._openLibrary();
  final active = lib
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('ocf_export_cancel_active');
  final bedTransitionFrames = job.bedTransitionFrames;
  final render = bedTransitionFrames == null
      ? lib.lookupFunction<_RenderFlacNative, _RenderFlacDart>(
          'ocf_render_timeline_flac_v3',
        )
      : null;
  final renderWithTransition = bedTransitionFrames != null
      ? lib.lookupFunction<
          _RenderFlacTransitionNative,
          _RenderFlacTransitionDart
        >('ocf_render_timeline_flac_v4')
      : null;
  final renderWithMix = job.needsV5
      ? lib.lookupFunction<_RenderFlacMixNative, _RenderFlacMixDart>(
          'ocf_render_timeline_flac_v5',
        )
      : null;
  final renderWithAmbience = job.ambiencePath != null
      ? lib.lookupFunction<_RenderFlacAmbienceNative, _RenderFlacAmbienceDart>(
          'ocf_render_timeline_flac_v6',
        )
      : null;
  final renderWithEndFade = job.endFadeFrames != null
      ? lib.lookupFunction<_RenderFlacEndFadeNative, _RenderFlacEndFadeDart>(
          'ocf_render_timeline_flac_v7',
        )
      : null;
  final renderWithIntervals=job.intervals.isNotEmpty
      ? lib.lookupFunction<_RenderFlacIntervalsNative,_RenderFlacIntervalsDart>('ocf_render_timeline_flac_v9'):null;
  final renderWithJoins = job.joins.isNotEmpty
      ? lib.lookupFunction<_RenderFlacJoinsNative, _RenderFlacJoinsDart>(
          'ocf_render_timeline_flac_v8',
        )
      : null;
  final token = Pointer<Void>.fromAddress(job.token);
  final cover = job.cover.materialize().asUint8List();
  final interval = Stopwatch()..start();
  final progress = NativeCallable<_ExportProgress>.isolateLocal((
    int pos,
    int total,
    Pointer<Void> _,
  ) {
    if (active(token) == 0) return 0;
    if (total > 0 &&
        (pos == 0 || pos == total || interval.elapsedMilliseconds >= 120)) {
      job.announce.send((pos, total));
      interval.reset();
    }
    return 1;
  }, exceptionalReturn: 0);
  try {
    final code = _withTimeline(job.blocks, job.sweeps, job.waking, (
      arena,
      config,
      effects,
      waking,
    ) {
      final art = arena<Uint8>(cover.length);
      art.asTypedList(cover.length).setAll(0, cover);
      return renderWithIntervals != null
          ? renderWithIntervals(config,job.blocks.length,effects,job.sweeps.length,job.stop,
              job.fade,waking,job.waking.length,job.path.toNativeUtf8(allocator:arena),
              job.title.toNativeUtf8(allocator:arena),art,cover.length,progress.nativeFunction,token,
              bedTransitionFrames??0,job.mixFlags,job.ambiencePath?.toNativeUtf8(allocator:arena)??nullptr,
              job.endFadeFrames??0,_allocateJoins(arena,job.joins,job.blocks),job.joins.length,
              _allocateIntervals(arena,job.intervals),job.intervals.length)
          : renderWithJoins != null
          ? renderWithJoins(
              config, job.blocks.length, effects, job.sweeps.length, job.stop,
              job.fade, waking, job.waking.length,
              job.path.toNativeUtf8(allocator: arena), job.title.toNativeUtf8(allocator: arena),
              art, cover.length, progress.nativeFunction, token, bedTransitionFrames ?? 0,
              job.mixFlags, job.ambiencePath?.toNativeUtf8(allocator: arena) ?? nullptr,
              job.endFadeFrames ?? 0, _allocateJoins(arena, job.joins, job.blocks), job.joins.length,
            )
          : renderWithEndFade != null
          ? renderWithEndFade(
              config, job.blocks.length, effects, job.sweeps.length, job.stop,
              job.fade, waking, job.waking.length,
              job.path.toNativeUtf8(allocator: arena), job.title.toNativeUtf8(allocator: arena),
              art, cover.length, progress.nativeFunction, token, bedTransitionFrames ?? 0,
              job.mixFlags, job.ambiencePath?.toNativeUtf8(allocator: arena) ?? nullptr,
              job.endFadeFrames!,
            )
          : renderWithAmbience != null
          ? renderWithAmbience(
              config, job.blocks.length, effects, job.sweeps.length, job.stop,
              job.fade, waking, job.waking.length,
              job.path.toNativeUtf8(allocator: arena), job.title.toNativeUtf8(allocator: arena),
              art, cover.length, progress.nativeFunction, token, bedTransitionFrames ?? 0,
              job.mixFlags, job.ambiencePath!.toNativeUtf8(allocator: arena),
            )
          : job.needsV5
          ? renderWithMix!(
              config, job.blocks.length, effects, job.sweeps.length, job.stop,
              job.fade, waking, job.waking.length,
              job.path.toNativeUtf8(allocator: arena), job.title.toNativeUtf8(allocator: arena),
              art, cover.length, progress.nativeFunction, token, bedTransitionFrames ?? 0,
              job.mixFlags,
            )
          : bedTransitionFrames == null
          ? render!(
              config,
              job.blocks.length,
              effects,
              job.sweeps.length,
              job.stop,
              job.fade,
              waking,
              job.waking.length,
              job.path.toNativeUtf8(allocator: arena),
              job.title.toNativeUtf8(allocator: arena),
              art,
              cover.length,
              progress.nativeFunction,
              token,
            )
          : renderWithTransition!(
              config,
              job.blocks.length,
              effects,
              job.sweeps.length,
              job.stop,
              job.fade,
              waking,
              job.waking.length,
              job.path.toNativeUtf8(allocator: arena),
              job.title.toNativeUtf8(allocator: arena),
              art,
              cover.length,
              progress.nativeFunction,
              token,
              bedTransitionFrames,
            );
    });
    job.announce.send(code);
  } finally {
    progress.close();
  }
}
