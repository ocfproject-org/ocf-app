// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'guided_native_viewport.dart';

import 'guided_tv_remote.dart';
import 'energy_bar_audio.dart';
import 'visual_audio_seek.dart';
import 'practice_fullscreen_chrome.dart';
import 'engine.dart';
import 'visual_guided_pacing.dart';
import 'portable_store_access.dart';

const lightBoxViewType = 'org.ocfproject.ocf.labs/light-and-box';

/// Deliberate audio playback survives transient focus changes (rotation/IME)
/// and its local picker. A genuinely hidden/backgrounded route still pauses
/// without any automatic audio restart.
bool lightBoxShouldPauseAudio(
  AppLifecycleState state, {
  required bool pickerActive,
}) =>
    !pickerActive &&
    (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached);

enum LightBoxScene { trip, box }

extension LightBoxSceneInfo on LightBoxScene {
  GuidedPracticeScene get pacingScene => this == LightBoxScene.trip
      ? GuidedPracticeScene.focusFlight
      : GuidedPracticeScene.conversionBox3D;
  VisualAudioScene get audioScene => this == LightBoxScene.trip
      ? VisualAudioScene.focusFlight
      : VisualAudioScene.conversionBox3D;
}

const flightColors = <Color>[
  Color(0xff338dff),
  Color(0xffff3027),
  Color(0xffffce2b),
  Color(0xffffa0bc),
  Color(0xff20ed80),
  Color(0xffab52ff),
  Color(0xfffff8e9),
];
String flightColorName(BuildContext c, int i) => [
  pacingCopy(c, 'Blue', 'Azul', 'Azul', 'Bleu', '蓝色'),
  pacingCopy(c, 'Red', 'Rojo', 'Vermelho', 'Rouge', '红色'),
  pacingCopy(c, 'Yellow', 'Amarillo', 'Amarelo', 'Jaune', '黄色'),
  pacingCopy(c, 'Soft rose', 'Rosa suave', 'Rosa suave', 'Rose doux', '柔粉色'),
  pacingCopy(c, 'Green', 'Verde', 'Verde', 'Vert', '绿色'),
  pacingCopy(c, 'Purple', 'Morado', 'Roxo', 'Violet', '紫色'),
  pacingCopy(c, 'White', 'Blanco', 'Branco', 'Blanc', '白色'),
][i.clamp(0, 6)];

/// Pure bounded visual session clock. The host advances it with actual monotonic
/// elapsed time, never with a media file or a presumed recording cue.
class LightBoxClock {
  LightBoxClock([this.pacing = const GuidedPracticePacing()]) {
    _validate(pacing);
  }
  static void _validate(GuidedPracticePacing p) {
    if (p.seconds < GuidedPracticePacing.minSeconds ||
        p.seconds > GuidedPracticePacing.maxSeconds)
      throw ArgumentError.value(p.seconds, 'seconds');
  }

  GuidedPracticePacing pacing;
  double position = 0;
  bool running = false;
  bool finalFramePending = false;
  double get progress => (position / pacing.seconds).clamp(0.0, 1.0);
  int get flightPhase => (progress * 7 + 1e-9).floor().clamp(0, 6);
  void seek(double seconds) {
    if (seconds.isFinite) {
      position = seconds.clamp(0.0, pacing.seconds.toDouble());
      finalFramePending = false;
    }
  }

  void play() {
    if (position >= pacing.seconds) position = 0;
    finalFramePending = false;
    running = true;
  }

  void pause() => running = false;
  void reset() {
    running = false;
    position = 0;
    finalFramePending = false;
  }

  void retime(GuidedPracticePacing value) {
    _validate(value);
    final current = progress;
    pacing = value;
    seek(current * value.seconds);
  }

  void advance(double delta) {
    if (!running || !delta.isFinite || delta < 0) return;
    final next = position + delta;
    if (next >= pacing.seconds && !pacing.loop) {
      position = pacing.seconds.toDouble();
      running = false;
      finalFramePending = true;
    } else {
      position = visualCyclePosition(next, pacing);
    }
  }

  void acknowledgeFinalFrame() => finalFramePending = false;

  void stepFlight(int delta) {
    pause();
    seek((flightPhase + delta).clamp(0, 6) * pacing.seconds / 7);
  }
}

/// Only bounded, data-only status crosses the native bridge. Phase labels may
/// be personal: never include them in logs or diagnostics.
class LightBoxStatus {
  const LightBoxStatus(
    this.progress,
    this.revision,
    this.manual,
    this.phaseIndex,
    this.phaseCount,
    this.phaseLabel,
    this.pickerActive,
    this.playing,
  );
  final double progress;
  final int revision, phaseIndex, phaseCount;
  final bool manual, pickerActive, playing;
  final String phaseLabel;
  static LightBoxStatus? parse(Object? raw, LightBoxScene scene) {
    if (raw is! String || raw.length > 4096) return null;
    try {
      final x = jsonDecode(raw);
      if (x is! Map || x['mode'] != scene.name || x['ready'] != true)
        return null;
      final p = x['progress'],
          r = x['manualRevision'],
          i = x['phaseIndex'],
          count = x['phaseCount'],
          label = x['phaseLabel'];
      if (p is! num ||
          !p.isFinite ||
          p < 0 ||
          p > 1 ||
          r is! int ||
          r < 0 ||
          i is! int ||
          count is! int ||
          count < 1 ||
          count > 16 ||
          i < 0 ||
          i >= count ||
          label is! String ||
          label.length > 128 ||
          x['manual'] is! bool ||
          x['pickerActive'] is! bool ||
          x['playing'] is! bool)
        return null;
      return LightBoxStatus(
        p.toDouble(),
        r,
        x['manual'] as bool,
        i,
        count,
        label,
        x['pickerActive'] as bool,
        x['playing'] as bool,
      );
    } catch (_) {
      return null;
    }
  }
}

class LightBoxLabsPage extends StatefulWidget {
  const LightBoxLabsPage({
    super.key,
    required this.root,
    required this.scene,
    this.audio,
    this.lightweightBuilder,
    this.forceLightweight = false,
    this.designOnly = false,
    this.testNativeOverride = false,
  }) : assert(!designOnly || (scene == LightBoxScene.box && audio == null));
  final Directory root;
  final LightBoxScene scene;
  final EnergyBarAudioAccess? audio;
  final WidgetBuilder? lightweightBuilder;

  /// Explicit no-WebGL route and widget regression path, never substitutes for
  /// an available native rendering engine.
  final bool forceLightweight;
  /// Reuse the full private editor without owning any practice audio.
  final bool designOnly;
  @visibleForTesting
  final bool testNativeOverride;
  @override
  State<LightBoxLabsPage> createState() => _LightBoxLabsPageState();
}

class _LightBoxLabsPageState extends State<LightBoxLabsPage>
    with WidgetsBindingObserver {
  final LightBoxClock _clock = LightBoxClock();
  // Only the painted star field needs sub-second refreshes on this route.
  // This is a repaint signal from the existing clock, not a second timer.
  final _flightFrames = ValueNotifier<double>(0);
  late final GuidedPracticePacingStore _store = GuidedPracticePacingStore(
    widget.root,
    widget.scene.pacingScene,
  );
  final _tvRemote = GuidedTvRemoteController();
  MethodChannel? _channel;
  Timer? _timer, _audioTimer;
  final Stopwatch _wall = Stopwatch()..start();
  int _lastMicros = 0, _pollCounter = 0, _generation = 0;
  double? _scrubValue;
  bool _ready = false,
      _pacingLoaded = false,
      _fallback = false,
      _busy = false,
      _sending = false,
      _full = false,
      _reduced = false,
      _systemReduced = false,
      _backgrounded = false,
      _audioBackgrounded = false,
      _manual = true,
      _pickerActive = false,
      _audioLoaded = false,
      _audioStarting = false,
      _audioOwned = false,
      _audioFailed = false;
  int? _revision;
  bool _designSaveFailed = false;
  File get _motionFile => File(
    widget.root.path +
        '/labs-light-box-' +
        widget.scene.name +
        '-motion-v1.json',
  );
  LightBoxStatus? _status;
  EnergyBarAudioPreferences _audio = const EnergyBarAudioPreferences();
  PlaybackState _audioState = PlaybackState.stopped;
  final _audioSeek = VisualAudioSeekQueue();
  double _audioElapsed = 0, _audioDuration = 0;

  String t(String en, String es, String pt, String fr, String zh) =>
      pacingCopy(context, en, es, pt, fr, zh);
  bool get _trip => widget.scene == LightBoxScene.trip;
  bool get _canControl =>
      _pacingLoaded &&
      (_ready || (_fallback && _trip)) &&
      !_busy &&
      !_pickerActive &&
      !_backgrounded;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fallback = widget.forceLightweight || (!guidedDetailedPlatformAvailable && !widget.testNativeOverride);
    unawaited(_load());
    _timer = Timer.periodic(
      const Duration(milliseconds: 40),
      (_) => unawaited(_tick()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.of(context).disableAnimations;
    if (reduced != _systemReduced) {
      _systemReduced = reduced;
      if (_ready) unawaited(_send('motion', _reduced || _systemReduced));
    }
  }

  Future<void> _load() async {
    try {
      final p = await _store.load();
      if (mounted) setState(() => _clock.retime(p));
    } catch (_) {}
    try {
      final reduce = await PortableStoreAccess.read(widget.root, () async {
        if (await FileSystemEntity.type(_motionFile.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await _motionFile.length() > 64)
          return false;
        final x = jsonDecode(await _motionFile.readAsString());
        return x is Map &&
            x.length == 2 &&
            x['schema'] == 1 &&
            x['reduce'] == true;
      });
      if (mounted) setState(() => _reduced = reduce);
    } catch (_) {}
    if (mounted) setState(() => _pacingLoaded = true);
    final a = widget.audio;
    if (a != null) {
      try {
        final value = await EnergyBarAudioStore(
          a.library.root,
          scene: widget.scene.audioScene,
        ).load();
        if (mounted) setState(() => _audio = value);
      } catch (_) {
        if (mounted) setState(() => _audioFailed = true);
      }
      if (mounted) setState(() => _audioLoaded = true);
    }
    if (_ready) await _applyPacing();
  }

  Future<Object?> _send(String method, [Object? value]) async {
    try {
      return await _channel?.invokeMethod<Object?>(method, value);
    } catch (_) {
      return null;
    }
  }

  Future<void> _applyPacing() async {
    if (!_ready) return;
    await _send('duration', _clock.pacing.seconds);
    await _send('loop', _clock.pacing.loop);
    await _send('motion', _reduced || _systemReduced);
    if (_trip || !_manual) await _send('position', _clock.position);
  }

  void _fail() {
    if (!mounted) return;
    _clock.pause();
    setState(() {
      _ready = false;
      _fallback = true;
    });
  }

  Future<void> _created(int id) async {
    if (Platform.isAndroid) _tvRemote.bind(id);
    final generation = ++_generation;
    final ch = MethodChannel(lightBoxViewType + '/' + id.toString());
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted || generation != _generation) return;
      if (call.method == 'unavailable') {
        _fail();
        return;
      }
      if (call.method == 'pickerActive' && call.arguments is bool) {
        final active = call.arguments as bool;
        setState(() => _pickerActive = active);
        if (active) await _pause();
      }
      if (call.method == 'manual') {
        await _pause();
        await _readState();
      }
    });
    final readyWindow=GuidedNativeReadyWindow(70);
    for (var i = 0; readyWindow.allowsAttempt(i); i++) {
      if (!mounted || generation != _generation || _fallback) return;
      if (await readyWindow.invoke(() => _send('ready')) == true) {
        if (!mounted || generation != _generation) return;
        if (widget.designOnly) {
          await _send('pause');
          // Complete the atomic private restore before making Save available.
          // A first-time editor has no saved design and uses the viewer default.
          await _send('restoreDesignAndWait');
          if (!mounted || generation != _generation || _fallback) return;
        }
        setState(() => _ready = true);
        await _applyPacing();
        await _send('presentationFullscreen', _full);
        if (_clock.running) {
          _clock.pause();
          await _send('pause');
        }
        await _readState();
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (mounted && generation == _generation) _fail();
  }

  Future<void> _readState() async {
    if (!_ready) return;
    final native = LightBoxStatus.parse(await _send('status'), widget.scene);
    if (!mounted || native == null) return;
    final changed =
        (_revision != null && _revision != native.revision) ||
        (_clock.running && !native.playing && !_busy);
    _revision = native.revision;
    _manual = native.manual;
    final old = _status;
    _status = native;
    if (changed) {
      _clock.pause();
      _clock.seek(native.progress * _clock.pacing.seconds);
      await _send('pause');
    }
    if (changed ||
        old?.phaseIndex != native.phaseIndex ||
        old?.phaseLabel != native.phaseLabel ||
        old?.phaseCount != native.phaseCount ||
        _pickerActive != native.pickerActive) {
      if (mounted) setState(() => _pickerActive = native.pickerActive);
    }
  }

  Future<void> _tick() async {
    if (!mounted) return;
    final now = _wall.elapsedMicroseconds;
    final dt = (now - _lastMicros) / 1000000.0;
    _lastMicros = now;
    if (_backgrounded || _busy || _pickerActive) return;
    final before = _clock.position.floor(), running = _clock.running;
    final previousPhase = _trip ? _clock.flightPhase : 0;
    _clock.advance(dt);
    if (_fallback && _trip && running && !_reduced && !_systemReduced) {
      _flightFrames.value = _clock.progress;
    }
    if (_clock.position.floor() != before ||
        _clock.running != running ||
        (_trip && previousPhase != _clock.flightPhase)) {
      if (mounted) setState(() {});
    }
    if (!_ready || _sending) return;
    _sending = true;
    try {
      if (++_pollCounter % 5 == 0) await _readState();
      if (!mounted || !_ready) return;
      // A slow WebView may have been sending an earlier frame when the
      // actual host clock completed. Keep the final white/closed endpoint
      // pending until the exact position and pause were actually accepted.
      if (_clock.finalFramePending) {
        if (await _send('position', _clock.position) != true ||
            await _send('pause') != true) {
          _fail();
          return;
        }
        _clock.acknowledgeFinalFrame();
      } else if (_clock.running) {
        if (await _send('position', _clock.position) != true) _fail();
      }
    } finally {
      _sending = false;
    }
  }

  Future<void> _pause() async {
    _clock.pause();
    if (mounted) setState(() {});
    if (_ready) await _send('pause');
  }

  Future<void> _toggle() async {
    if (!_canControl) return;
    if (_clock.running) {
      await _pause();
      return;
    }
    _busy = true;
    try {
      _clock.play();
      _manual = false;
      _lastMicros = _wall.elapsedMicroseconds;
      if (_ready && await _send('play') != true) {
        _fail();
        return;
      }
      if (_ready) await _send('position', _clock.position);
    } finally {
      _busy = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _seek(double seconds) async {
    if (!_canControl) return;
    _busy = true;
    try {
      _clock.pause();
      _clock.seek(seconds);
      _manual = false;
      if (_ready) {
        await _send('pause');
        await _send('position', _clock.position);
        await _readState();
      }
    } finally {
      _busy = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _step(int delta) async {
    if (!_canControl) return;
    if (_trip) {
      _clock.stepFlight(delta);
      await _seek(_clock.position);
      return;
    }
    _busy = true;
    try {
      await _pause();
      if (_ready && await _send('step', delta) == true) {
        final s = LightBoxStatus.parse(await _send('status'), widget.scene);
        if (s != null) {
          _status = s;
          _revision = s.revision;
          _manual = s.manual;
          _clock.seek(s.progress * _clock.pacing.seconds);
        }
      }
    } finally {
      _busy = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _reset() async {
    if (!_canControl) return;
    await _seek(0);
    if (_ready) await _send('resetCamera');
  }

  Future<void> _editPacing() async {
    if (!_canControl) return;
    await _pause();
    if (!mounted) return;
    final p = await showPracticePacing(context, _clock.pacing);
    if (p == null || !mounted) return;
    setState(() => _clock.retime(p));
    try {
      await _store.save(p);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not save practice pacing.',
                'No se pudo guardar el ritmo.',
                'Não foi possível salvar o ritmo.',
                'Impossible d’enregistrer le rythme.',
                '无法保存练习节奏。',
              ),
            ),
          ),
        );
    }
    await _applyPacing();
  }

  Future<void> _presentation() async {
    if (mounted) setState(() => _full = !_full);
    if (_ready) await _send('presentationFullscreen', _full);
  }

  Future<void> _motion() async {
    setState(() => _reduced = !_reduced);
    if (_ready) await _send('motion', _reduced || _systemReduced);
    try {
      await PortableStoreAccess.write(widget.root, () async {
        final kind = await FileSystemEntity.type(
          _motionFile.path,
          followLinks: false,
        );
        if (kind != FileSystemEntityType.file &&
            kind != FileSystemEntityType.notFound)
          throw const FileSystemException('Motion setting unavailable');
        final dir = await widget.root.createTemp('.light-box-motion-');
        try {
          final file = await File(dir.path + '/setting').writeAsString(
            jsonEncode({'schema': 1, 'reduce': _reduced}),
            flush: true,
          );
          await file.rename(_motionFile.path);
        } finally {
          await dir.delete(recursive: true);
        }
      });
    } catch (_) {}
  }

  Future<void> _editAudio() async {
    final a = widget.audio;
    if (a == null || _audioOwned || _audioStarting) return;
    await _pause();
    if (!mounted) return;
    final settings = await Navigator.of(context)
        .push<EnergyBarAudioPreferences>(
          MaterialPageRoute(
            builder: (_) => EnergyBarAudioSettings(
              access: a,
              initial: _audio,
              scene: widget.scene.audioScene,
            ),
          ),
        );
    if (settings != null && mounted)
      setState(() {
        _audio = settings;
        _audioFailed = false;
      });
  }

  Future<void> _startAudio() async {
    final a = widget.audio;
    if (a == null || _audioOwned || _audioStarting || !_audio.hasAudio) return;
    _audioSeek.reset();
    setState(() {
      _audioStarting = true;
      _audioFailed = false;
    });
    try {
      final media = await a.resolve(_audio);
      final duration = stillwaterAudioDuration(_audio, media.narration);
      if (!await a.start(_audio, duration, widget.scene.audioScene)) {
        if (mounted) setState(() => _audioFailed = true);
        return;
      }
      if (!mounted) {
        a.engine.stop();
        a.changed();
        return;
      }
      _audioOwned = true;
      _audioDuration = duration;
      _audioElapsed = 0;
      if (_audioBackgrounded && a.engine.state == PlaybackState.playing) {
        a.engine.pause();
        a.changed();
      }
      _audioPoll();
      _audioTimer?.cancel();
      _audioTimer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _audioPoll(),
      );
    } catch (_) {
      if (mounted) setState(() => _audioFailed = true);
    } finally {
      if (mounted) setState(() => _audioStarting = false);
    }
  }

  void _audioPoll() {
    final a = widget.audio;
    if (!mounted || !_audioOwned || a == null) return;
    try {
      final state = a.engine.state, elapsed = a.engine.timelineElapsed;
      final seekable = state == PlaybackState.playing || state == PlaybackState.paused;
      if (!seekable) _audioSeek.reset();
      final seekFailed = seekable && _audioSeek.poll(
        a.engine.seekStatus,
        (value) => !_audioBackgrounded && a.engine.tryVisualPracticeSeek(value),
      );
      if (seekFailed || state != _audioState ||
          (elapsed.isFinite && (state == PlaybackState.playing
              ? elapsed.floor() != _audioElapsed.floor()
              : (elapsed - _audioElapsed).abs() >= .001))) {
        setState(() {
          _audioState = state;
          if (elapsed.isFinite)
            _audioElapsed = elapsed.clamp(0.0, _audioDuration);
          if (state == PlaybackState.expired) _audioElapsed = _audioDuration;
          if (state == PlaybackState.failed || seekFailed) _audioFailed = true;
        });
      }
      if (state == PlaybackState.expired ||
          state == PlaybackState.stopped ||
          state == PlaybackState.failed)
        _audioTimer?.cancel();
    } catch (_) {
      _audioTimer?.cancel();
      if (mounted) setState(() => _audioFailed = true);
    }
  }

  Future<void> _toggleAudio() async {
    final a = widget.audio;
    if (a == null) return;
    if (!_audioOwned) {
      await _startAudio();
      return;
    }
    try {
      if (a.engine.state == PlaybackState.playing) {
        a.engine.pause();
        a.changed();
        _audioPoll();
      } else if (a.engine.state == PlaybackState.paused) {
        await a.resume();
        _audioPoll();
      } else {
        _stopAudio();
        await _startAudio();
      }
    } catch (_) {
      if (mounted) setState(() => _audioFailed = true);
    }
  }

  void _stopAudio() {
    _audioSeek.reset();
    _audioTimer?.cancel();
    if (_audioOwned) {
      try {
        widget.audio?.engine.stop();
        widget.audio?.changed();
      } catch (_) {}
    }
    _audioOwned = false;
    if (mounted)
      setState(() {
        _audioState = PlaybackState.stopped;
        _audioElapsed = 0;
      });
  }

  void _seekAudio(double seconds) {
    if (!mounted || _audioBackgrounded || ModalRoute.of(context)?.isCurrent == false) return;
    if (!_audioOwned) return;
    try {
      _audioSeek.request(seconds);
      _audioPoll();
    } catch (_) {
      if (mounted) setState(() => _audioFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted)
        setState(() {
          _backgrounded = false;
          _audioBackgrounded = false;
        });
      _lastMicros = _wall.elapsedMicroseconds;
      if (_ready) unawaited(_send('resume'));
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _backgrounded = true;
      unawaited(_pause());
      if (_ready) unawaited(_send('suspend'));
      // A transient focus change is not a request to stop separately
      // selected audio. Only genuine backgrounding enforces a pause.
      if (lightBoxShouldPauseAudio(state, pickerActive: _pickerActive))
        _audioBackgrounded = true;
      if (_audioBackgrounded &&
          _audioOwned &&
          widget.audio?.engine.state == PlaybackState.playing) {
        try {
          widget.audio?.engine.pause();
          widget.audio?.changed();
          _audioPoll();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    _audioSeek.reset();
    _tvRemote.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _timer?.cancel();
    _audioTimer?.cancel();
    _flightFrames.dispose();
    _channel?.setMethodCallHandler(null);
    unawaited(_send('pause'));
    if (_audioOwned) {
      try {
        widget.audio?.engine.stop();
        widget.audio?.changed();
      } catch (_) {}
    }
    super.dispose();
  }

  Widget _visual() {
    if (_fallback) {
      if (_trip) {
        final phase = _clock.flightPhase;
        return Container(
          key: const Key('light-box-fallback'),
          color: const Color(0xff07111c),
          alignment: Alignment.center,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      key: const Key('light-box-flight-sky'),
                      painter: LightweightFlightPainter(
                        clock: _clock,
                        reduced: _reduced || _systemReduced,
                        frames: _flightFrames,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * .40,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Focus ' +
                                  (15 + phase).toString() +
                                  ' · ' +
                                  flightColorName(context, phase),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 18,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t(
                                'Lightweight color display. Interactive 3D is unavailable.',
                                'Vista sencilla de color. El 3D interactivo no está disponible.',
                                'Vista simples de cor. O 3D interativo está indisponível.',
                                'Affichage de couleur simple. La 3D interactive est indisponible.',
                                '简易颜色显示。交互式 3D 不可用。',
                              ),
                              style: const TextStyle(color: Color(0xffc7daea)),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      }
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(
                  '3D unavailable on this device.',
                  '3D no disponible en este dispositivo.',
                  '3D indisponível neste dispositivo.',
                  '3D indisponible sur cet appareil.',
                  '此设备不支持 3D。',
                ),
              ),
              if (widget.lightweightBuilder != null)
                FilledButton(
                  onPressed: () {
                    unawaited(_pause());
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: widget.lightweightBuilder!,
                      ),
                    );
                  },
                  child: Text(
                    t(
                      'Open lightweight box',
                      'Abrir caja sencilla',
                      'Abrir caixa simples',
                      'Ouvrir la boîte simple',
                      '打开简易盒子',
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return Stack(
      children: [
        GuidedTvRemoteSurface(
          controller: _tvRemote,
          ready: _ready,
          enabled: Platform.isAndroid,
          child: GuidedNativeViewport(
            key: const ValueKey('light-box-platform-view'),
            viewType: lightBoxViewType,
            creationParams: {'mode': widget.scene.name, 'locale': Localizations.localeOf(context).languageCode},
            onCreated: _created,
            onUnavailable: _fail,
          ),
        ),
        if (!_ready) const Center(child: CircularProgressIndicator()),
      ],
    );
  }

  Widget _audioControls({required bool compact}) {
    if (widget.audio == null || (_full && !_audioOwned))
      return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            if (!_full)
              OutlinedButton(
                onPressed: _audioLoaded && !_audioOwned && !_audioStarting
                    ? _editAudio
                    : null,
                child: Text(
                  t(
                    'Audio settings',
                    'Ajustes de audio',
                    'Configurações de áudio',
                    'Réglages audio',
                    '音频设置',
                  ),
                ),
              ),
            if (_audioOwned)
              VisualAudioVolumeButton(access: widget.audio!, settings: _audio,
                scene: widget.scene.audioScene, onSaved: (value) {
                  if (mounted) setState(() => _audio = value);
                }),
            FilledButton(
              onPressed:
                  _audioLoaded &&
                      !_audioStarting &&
                      (_audioOwned || _audio.hasAudio)
                  ? _toggleAudio
                  : null,
              child: Text(
                _audioOwned
                    ? (_audioState == PlaybackState.playing
                          ? t(
                              'Pause audio',
                              'Pausar audio',
                              'Pausar áudio',
                              'Mettre le son en pause',
                              '暂停音频',
                            )
                          : t(
                              'Resume / replay audio',
                              'Reanudar / repetir audio',
                              'Retomar / repetir áudio',
                              'Reprendre / rejouer le son',
                              '继续／重播音频',
                            ))
                    : t(
                        'Play optional audio',
                        'Reproducir audio opcional',
                        'Reproduzir áudio opcional',
                        'Lire le son facultatif',
                        '播放可选音频',
                      ),
              ),
            ),
            if (_audioOwned)
              OutlinedButton(
                onPressed: _stopAudio,
                child: Text(
                  t(
                    'Stop audio',
                    'Detener audio',
                    'Parar áudio',
                    'Arrêter le son',
                    '停止音频',
                  ),
                ),
              ),
          ],
        ),
        if (_audioOwned && !_full && !compact && _audioDuration > 0)
          VisualAudioPositionSlider(
            position: _audioElapsed,
            duration: _audioDuration,
            onSeek: _seekAudio,
            showLabel: false,
          ),
        if (_audioOwned)
          Text(
            practiceClock(_audioElapsed) +
                ' / ' +
                practiceClock(_audioDuration),
          ),
        if (_audioFailed)
          Text(
            t(
              'Audio unavailable.',
              'Audio no disponible.',
              'Áudio indisponível.',
              'Son indisponible.',
              '音频不可用。',
            ),
          ),
      ],
    );
  }

  Future<void> _saveAndReturn() async {
    if (!_ready || _busy || _pickerActive) return;
    setState(() { _busy = true; _designSaveFailed = false; });
    final saved = await _send('saveDesignAndWait') == true;
    if (!mounted) return;
    setState(() { _busy = false; _designSaveFailed = !saved; });
    if (saved) Navigator.of(context).pop(true);
  }

  Widget _designEditor() => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: Text(t(
        'Personalize Energy Conversion Box', 'Personalizar caja de conversión de energía',
        'Personalizar caixa de conversão de energia', 'Personnaliser la boîte de conversion d’énergie',
        '自定义能量转换盒',
      ))),
      body: SafeArea(child: Column(children: [
        Expanded(child: AbsorbPointer(absorbing: !_ready && !_fallback || _busy, child: _visual())),
        if (MediaQuery.viewInsetsOf(context).bottom == 0 && _designSaveFailed)
          ConstrainedBox(constraints: const BoxConstraints(maxHeight: 80),
            child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(t(
                'Could not save this design. Wait for any picture or design operation to finish and try again.',
                'No se pudo guardar el diseño. Espera a que termine la operación y vuelve a intentarlo.',
                'Não foi possível salvar o desenho. Aguarde a operação terminar e tente novamente.',
                'Impossible d’enregistrer le modèle. Attendez la fin de l’opération et réessayez.',
                '无法保存设计。请等待图片或设计操作完成后重试。',
              ), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            )),
        if (MediaQuery.viewInsetsOf(context).bottom == 0)
          Padding(padding: const EdgeInsets.all(8), child: FilledButton(
            key: const Key('guided-box-save-return'),
            onPressed: _ready && !_busy && !_pickerActive ? _saveAndReturn : null,
            child: Text(t('Save design and return', 'Guardar diseño y volver',
              'Salvar desenho e voltar', 'Enregistrer et revenir', '保存设计并返回')),
          )),
      ])),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.designOnly) return _designEditor();
    final title = _trip
        ? 'Focus 15 → 21'
        : t(
            'Energy Conversion Box · 3D',
            'Caja de conversión de energía · 3D',
            'Caixa de conversão de energia · 3D',
            'Boîte de conversion d’énergie · 3D',
            '能量转换盒 · 3D',
          );
    final keyboard = MediaQuery.of(context).viewInsets.bottom > 0;
    final compact = MediaQuery.sizeOf(context).height < 520;
    final phase = _trip
        ? 'Focus ' +
              (15 + _clock.flightPhase).toString() +
              ' · ' +
              flightColorName(context, _clock.flightPhase)
        : (_status?.phaseLabel ?? '');
    final header = AppBar(
        leading: practiceDesktopLeading(context),
        title: Text(title),
        actions: [
          if (!_full)
            PracticePacingIcon(
              pacing: _clock.pacing,
              onPressed: _canControl ? _editPacing : null,
            ),
          IconButton(
            tooltip: t(
              'Fullscreen / controls',
              'Pantalla completa / controles',
              'Tela cheia / controles',
              'Plein écran / commandes',
              '全屏 / 控件',
            ),
            onPressed: _presentation,
            icon: Icon(_full ? Icons.fullscreen_exit : Icons.fullscreen),
          ),
          if (!_full)
            IconButton(
              tooltip: t(
                'Reduce motion',
                'Reducir movimiento',
                'Reduzir movimento',
                'Réduire les animations',
                '减少动态效果',
              ),
              onPressed: _systemReduced ? null : _motion,
              icon: Icon(
                (_reduced || _systemReduced)
                    ? Icons.motion_photos_off
                    : Icons.motion_photos_on,
              ),
            ),
        ],
    );
    return PopScope(
      canPop: !_full,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _full && !_tvRemote.active && !_tvRemote.entering) unawaited(_presentation());
      },
      child: PracticeFullscreenChrome(fullscreen: _full,
        builder: (context, controlsVisible) => Scaffold(
        appBar: _full ? null : header,
        body: SafeArea(top: !_full, bottom: !_full, left: !_full, right: !_full,
          child: PracticeStageLayout(fullscreen: _full, controlsVisible: controlsVisible,
            topFraction: .52, bottomFraction: .40,
            visual: KeyedSubtree(key: const ValueKey('light-box-native-slot'), child: _visual()),
            top: Material(color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: _full ? .88 : 1),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_full) SizedBox(height: header.preferredSize.height, child: header),
                Flexible(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!_full && !keyboard && !compact)
              Text(
                t(
                  'Independent visual practice. No verified recording cue timestamps.',
                  'Práctica visual independiente. Sin marcas de tiempo verificadas.',
                  'Prática visual independente. Sem tempos de gravação verificados.',
                  'Pratique visuelle indépendante. Aucun repère audio vérifié.',
                  '独立视觉练习。尚无已验证的录音提示时间。',
                ),
                textAlign: TextAlign.center,
              )
            else
              const SizedBox.shrink(),
            if (!keyboard)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: compact ? 76 : 180),
                child: SingleChildScrollView(
                  child: _audioControls(compact: compact),
                ),
              )
            else
              const SizedBox.shrink(),
                ]))),
              ]),
            ),
            bottom: Material(color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: _full ? .88 : 1),
              child: SingleChildScrollView(
                key: const Key('light-box-bottom-controls'),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_trip && !_full && !keyboard && !compact)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: ChoiceChip(
                          label: Text(
                            (15 + i).toString() +
                                ' · ' +
                                flightColorName(context, i),
                          ),
                          selected: _clock.flightPhase == i,
                          avatar: CircleAvatar(
                            backgroundColor: flightColors[i],
                          ),
                          onSelected: _canControl
                              ? (_) => _seek(i * _clock.pacing.seconds / 7)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            if (!keyboard)
              practiceDesktopClock(Text(
                practiceClock(_scrubValue ?? _clock.position) +
                    ' / ' +
                    practiceClock(_clock.pacing.seconds.toDouble()) +
                    ' · ' +
                    phase,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )),
            if (!keyboard)
              Slider(
                key: const Key('light-box-position'),
                value: (_scrubValue ?? _clock.position).clamp(
                  0.0,
                  _clock.pacing.seconds.toDouble(),
                ),
                max: _clock.pacing.seconds.toDouble(),
                onChangeStart: _canControl
                    ? (v) {
                        unawaited(_pause());
                        setState(() => _scrubValue = v);
                      }
                    : null,
                onChanged: _canControl
                    ? (v) => setState(() => _scrubValue = v)
                    : null,
                onChangeEnd: _canControl
                    ? (v) {
                        setState(() => _scrubValue = null);
                        unawaited(_seek(v));
                      }
                    : null,
              ),
            if (!keyboard)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                children: [
                  IconButton(
                    tooltip: t(
                      'Previous step',
                      'Paso anterior',
                      'Etapa anterior',
                      'Étape précédente',
                      '上一步',
                    ),
                    icon: Icon(Icons.skip_previous, semanticLabel: t('Previous step', 'Paso anterior', 'Etapa anterior', 'Étape précédente', '上一步')),
                    onPressed:
                        _canControl &&
                            (_trip
                                ? _clock.flightPhase > 0
                                : (_status?.phaseIndex ?? 0) > 0)
                        ? _stepPrevious
                        : null,
                  ),
                  FilledButton(
                    key: const Key('light-box-play'),
                    onPressed: _canControl ? _toggle : null,
                    child: Text(
                      _clock.running
                          ? t('Pause', 'Pausar', 'Pausar', 'Pause', '暂停')
                          : _clock.position >= _clock.pacing.seconds
                          ? t('Replay', 'Repetir', 'Repetir', 'Rejouer', '重播')
                          : t('Play', 'Iniciar', 'Iniciar', 'Démarrer', '播放'),
                    ),
                  ),
                  IconButton(
                    tooltip: t(
                      'Next step',
                      'Paso siguiente',
                      'Próxima etapa',
                      'Étape suivante',
                      '下一步',
                    ),
                    icon: Icon(Icons.skip_next, semanticLabel: t('Next step', 'Paso siguiente', 'Próxima etapa', 'Étape suivante', '下一步')),
                    onPressed:
                        _canControl &&
                            (_trip
                                ? _clock.flightPhase < 6
                                : (_status?.phaseIndex ?? 0) <
                                      (_status?.phaseCount ?? 2) - 1)
                        ? _stepNext
                        : null,
                  ),
                  IconButton(
                    tooltip: t(
                      'Reset',
                      'Reiniciar',
                      'Reiniciar',
                      'Réinitialiser',
                      '重置',
                    ),
                    icon: Icon(Icons.restart_alt, semanticLabel: t('Reset', 'Reiniciar', 'Reiniciar', 'Réinitialiser', '重置')),
                    onPressed: _canControl ? _reset : null,
                  ),
                ],
              ),
                ]),
              ),
            ),
          ),
        ),
      )),
    );
  }

  void _stepPrevious() => unawaited(_step(-1));
  void _stepNext() => unawaited(_step(1));
}

/// A tunnel of light drawn entirely in Flutter. The original seven color
/// boundaries come from LightBoxClock. Motion is a function of that same
/// timeline, so seeking a frame is deterministic and pause is truly still.
class LightweightFlightPainter extends CustomPainter {
  LightweightFlightPainter({
    required this.clock,
    required this.reduced,
    Listenable? frames,
  }) : _progressAtBuild = clock.progress,
       _phaseAtBuild = clock.flightPhase,
       super(repaint: frames);

  final LightBoxClock clock;
  final bool reduced;
  final double _progressAtBuild;
  final int _phaseAtBuild;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    final unit = math.min(size.width, size.height);
    final horizon = Offset(size.width * .5, size.height * .39);
    final hue = flightColors[clock.flightPhase];
    final edge = Color.lerp(hue, Colors.white, .47)!;
    final seconds = reduced ? 0.0 : clock.position;
    final bend = seconds * .041;
    final paint = Paint();
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(
      bounds,
      paint
        ..shader = RadialGradient(
          radius: .94,
          colors: [
            Color.lerp(edge, Colors.white, .86)!,
            hue,
            Color.lerp(const Color(0xff0b1635), hue, .41)!,
            const Color(0xff101532),
            const Color(0xff050b18),
          ],
          stops: const [0, .073, .255, .53, 1],
        ).createShader(Rect.fromCircle(center: horizon, radius: unit * .5)),
    );

    // Each sweep tapers to the vanishing point. The ribbons rotate as one
    // continuous layer, with no per-frame particle buffers or blur passes.
    canvas.save();
    canvas.translate(horizon.dx, horizon.dy);
    canvas.rotate(bend);
    final reach = size.longestSide;
    final strandBounds = Rect.fromCircle(center: Offset.zero, radius: unit);
    final filament = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.55, unit * .0017)
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: .55),
          edge.withValues(alpha: .42),
          hue.withValues(alpha: 0),
        ],
        stops: const [0, .28, .91],
      ).createShader(strandBounds);
    paint.shader = RadialGradient(
      colors: [
        Colors.white.withValues(alpha: .04),
        edge.withValues(alpha: .21),
        hue.withValues(alpha: .09),
        hue.withValues(alpha: 0),
      ],
      stops: const [0, .15, .39, .84],
    ).createShader(strandBounds);
    for (var i = 0; i < 9; i++) {
      final width = i.isEven ? .086 : .041;
      final ribbon = Path()
        ..moveTo(unit * .024, 0)
        ..cubicTo(
          unit * .17,
          unit * .018,
          unit * .28,
          -unit * .25,
          reach,
          -reach * .23,
        );
      canvas.drawPath(ribbon, filament);
      ribbon
        ..cubicTo(
          reach * .48,
          reach * (width - .21),
          unit * .2,
          unit * width,
          unit * .024,
          0,
        )
        ..close();
      canvas.drawPath(ribbon, paint);
      canvas.rotate(2 * math.pi / 9);
    }
    canvas.restore();

    // Depth increases outward. Soft fades at both ends hide the wrap, and
    // a small fixed seed keeps the stars stable across layout or orientation.
    paint
      ..shader = null
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 104; i++) {
      final z = (i * .754877666 + seconds * .052) % 1.0;
      final a = i * 2.39996323 + bend * .33;
      final zoom = z * z;
      final distance = unit * (.06 + zoom * (.62 + (i % 9) * .053));
      final ray = Offset(math.cos(a), math.sin(a));
      final end = horizon + ray * distance;
      if (!bounds.contains(end)) continue;
      final brightness = math.min(1.0, math.min(z * 5, (1 - z) * 6));
      paint
        ..color = (i % 4 == 0 ? edge : Colors.white).withValues(
          alpha: brightness * (.32 + .082 * (i % 7)),
        )
        ..strokeWidth = .62 + zoom * (i % 5 == 1 ? 1.75 : .88);
      final tail = reduced ? .1 : unit * (.001 + zoom * zoom * .038);
      canvas.drawLine(end - ray * tail, end, paint);
    }

    // A horizontal flare makes the central light easy to locate. The darker
    // lower third preserves text contrast, including on the white final step.
    final flare = Rect.fromCenter(
      center: horizon,
      width: unit * .79,
      height: unit * .012,
    );
    canvas.drawOval(
      flare,
      paint
        ..shader = const LinearGradient(
          colors: [Color(0x00ffffff), Colors.white, Color(0x00ffffff)],
        ).createShader(flare),
    );
    canvas.drawRect(
      bounds,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00050b18), Color(0xb5050b18), Color(0xff050b18)],
          stops: [.49, .66, 1],
        ).createShader(bounds),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LightweightFlightPainter old) =>
      old.reduced != reduced ||
      old._phaseAtBuild != _phaseAtBuild ||
      (!reduced && old._progressAtBuild != _progressAtBuild);
}
