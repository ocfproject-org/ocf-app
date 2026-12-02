// SPDX-License-Identifier: Apache-2.0
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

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
  external int lastWordFrame;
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

enum NoiseColor { white, pink, brown }

/// The native audio callback, not this binding, owns the session clock.
final class NativeEngine {
  NativeEngine() : _lib = DynamicLibrary.open(_libraryName()) {
    _ptr = _lib
        .lookupFunction<
          Pointer<_Engine> Function(),
          Pointer<_Engine> Function()
        >(
          Platform.isAndroid ? 'ocf_android_shared_engine' : 'ocf_engine_new',
        )();
    if (_ptr == nullptr) throw StateError('Could not create audio engine.');
  }

  static String _libraryName() {
    if (Platform.isAndroid || Platform.isLinux) return 'libocf_engine.so';
    if (Platform.isWindows) {
      return File(Platform.resolvedExecutable).parent.uri
          .resolve('ocf_engine.dll')
          .toFilePath();
    }
    throw UnsupportedError('This preview supports Android, Linux and Windows.');
  }

  final DynamicLibrary _lib;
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

  void playNoise(NoiseColor color, double seconds, double fade) {
    _check(_play(_ptr, color.index, seconds, fade));
  }

  void playFile(String path, bool repeat, double seconds, double fade) {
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
        >('ocf_play_file');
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

  static Future<void> extractClipInBackground(
    String source,
    String destination,
    double from,
    double to,
  ) => Isolate.run(() => extractClip(source, destination, from, to));

  static Future<bool> extractTimelineWindow(
    String source,
    String destination,
    int fromFrame,
    int endFrame,
    int originalFrames,
  ) => Isolate.run(() {
    final extract = DynamicLibrary.open(_libraryName())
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
    final extract = DynamicLibrary.open(_libraryName())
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

  static double fileDuration(String path, {bool inspect = false}) {
    final lib = DynamicLibrary.open(_libraryName());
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
  }) {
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
      config.noise = noise?.index ?? -1;
      config.loopMask = loopMask;
      config.stopAfter = stopAfter;
      config.fade = fade;
      config.speechOffset = speechOffset;
      config.speechLength = speechLength;
      config.speechGap = speechGap;
      config.ambienceCrossfade = ambienceCrossfade;
      _check(play(_ptr, ptr));
    });
  }

  void playTimeline(
    List<NativeTimelineBlock> blocks,
    double limit,
    double fade, {
    List<({String path, int start})> sweeps = const [],
    ({int start, int lastWord})? wakingC1,
  }) {
    if (blocks.isEmpty ||
        blocks.length > 64 ||
        blocks.any((b) => b.voices.length > 8)) {
      throw const FormatException(
        'Add one to 64 blocks, with at most eight voice clips per block.',
      );
    }
    final play = _lib
        .lookupFunction<
          Int32 Function(
            Pointer<_Engine>,
            Pointer<_TimelineBlock>,
            Uint32,
            Double,
            Double,
            Pointer<_TimelineSweep>,
            Uint32,
            Pointer<_TimelineC1>,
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
          )
        >('ocf_play_timeline_effects');
    using((arena) {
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
        final voices = native.voices = arena<_TimelineVoice>(
          block.voices.length,
        );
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
      final waking = wakingC1 == null ? nullptr : arena<_TimelineC1>();
      if (wakingC1 != null) {
        waking.ref
          ..startFrame = wakingC1.start
          ..lastWordFrame = wakingC1.lastWord;
      }
      final code = play(
        _ptr,
        config,
        blocks.length,
        limit,
        fade,
        effects,
        sweeps.length,
        waking,
      );
      if (code != 0) {
        throw StateError(
          'Could not play the timeline (code $code). Check the audio files and block timing.',
        );
      }
    });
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
  void dispose() {
    if (!_closed && !Platform.isAndroid) _free(_ptr);
    _closed = true;
  }
}

final class _Recorder extends Opaque {}

final class NativeRecorder {
  NativeRecorder() : _lib = DynamicLibrary.open(NativeEngine._libraryName());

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
