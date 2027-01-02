// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'guided_native_viewport.dart';

import 'guided_tv_remote.dart';
import 'tv_presentation.dart';
import 'visual_practice_labs.dart';
import 'energy_bar_audio.dart';
import 'visual_audio_seek.dart';
import 'practice_fullscreen_chrome.dart';
import 'engine.dart';
import 'visual_guided_pacing.dart';

// Canonical source: docs/third-party/energy-bar/lesson.json and translations.json.
const energyBarLessonJson =
    r'''{"id":"stillwater-energy-bar-learn","version":1,"locale":"en-US","duration":80,"units":"seconds","timebase":"Original OCF demonstration. No recorded audio timestamps.","entry":"Focus 10","cues":[{"start":0,"id":"arrive","title":"Settle","text":"Begin in Focus 10. Bring your attention to one open hand."},{"start":3,"id":"point","title":"Find the point","text":"Imagine a white point of light just above your palm."},{"start":7,"id":"line","title":"Draw a line","text":"Let the light stretch gently in both directions."},{"start":11,"id":"form","title":"Give it depth","text":"Round out the line until you sense a cylinder of light."},{"start":15,"id":"hold","title":"Hold the bar","text":"Draw it closer. Sense its warmth, weight or vibration."},{"start":18,"id":"turn","title":"Explore the shape","text":"Turn the bar slowly. Notice its round ends and its length."},{"start":23,"id":"orange","title":"Orange","text":"Fill the bar with orange, then let it clear to white.","color":"#ff7519","reset":26.4},{"start":28,"id":"yellow","title":"Yellow","text":"Bring in yellow. Notice its quality, then return to white.","color":"#ffe32a","reset":31.4},{"start":33,"id":"green","title":"Green","text":"Let the bar glow green, then bring back the white light.","color":"#2df99b","reset":36.4},{"start":38,"id":"blue","title":"Blue","text":"Choose a vivid blue. Let it settle back into white.","color":"#208aff","reset":41.4},{"start":43,"id":"red","title":"Red","text":"Explore a clear red, then restore the white light.","color":"#ff243c","reset":46.4},{"start":48,"id":"switch","title":"Switch the light","text":"Hold the bar steady. Dim it, then light it again at an easy pace."},{"start":57,"id":"charge","title":"Build the charge","text":"Imagine the pulses speeding up. Let your breath keep its own pace."},{"start":65,"id":"steady","title":"Steady white","text":"Feel one smooth current in a steady bar of white light."},{"start":69,"id":"release","title":"Release and observe","text":"Let go. Draw back a little and notice the glow around the bar."},{"start":74,"id":"float","title":"Keep it available","text":"Let it float free. Remember where to find it when you want it again."}]}''';
const energyBarTranslationsJson =
    r'''{"es":{"arrive":["Prepárate","Comienza en Focus 10. Lleva tu atención a una mano abierta."],"point":["Encuentra el punto","Imagina un punto blanco de luz justo encima de tu palma."],"line":["Traza una línea","Deja que la luz se extienda suavemente en ambas direcciones."],"form":["Dale profundidad","Redondea la línea hasta percibir un cilindro de luz."],"hold":["Sostén la barra","Acércala. Percibe su calor, su peso o su vibración."],"turn":["Explora la forma","Gira la barra lentamente. Nota sus extremos redondos y su longitud."],"orange":["Naranja","Llena la barra de naranja y deja que vuelva al blanco."],"yellow":["Amarillo","Introduce el amarillo. Nota su cualidad y vuelve al blanco."],"green":["Verde","Deja que la barra brille en verde y recupera la luz blanca."],"blue":["Azul","Elige un azul vivo. Deja que retorne al blanco."],"red":["Rojo","Explora un rojo claro y restaura la luz blanca."],"switch":["Alterna la luz","Mantén la barra estable. Atenúala e ilumínala nuevamente a un ritmo tranquilo."],"charge":["Aumenta la carga","Imagina que los pulsos se aceleran. Deja que tu respiración siga su propio ritmo."],"steady":["Blanco estable","Percibe una corriente suave en una barra de luz blanca estable."],"release":["Suelta y observa","Suéltala. Retrocede un poco y nota el resplandor alrededor de la barra."],"float":["Mantenla disponible","Deja que flote libremente. Recuerda dónde encontrarla cuando la quieras de nuevo."]},"pt":{"arrive":["Acomode-se","Comece em Focus 10. Leve sua atenção a uma mão aberta."],"point":["Encontre o ponto","Imagine um ponto branco de luz logo acima da palma da mão."],"line":["Trace uma linha","Deixe a luz se estender suavemente nas duas direções."],"form":["Dê profundidade","Arredonde a linha até perceber um cilindro de luz."],"hold":["Segure a barra","Aproxime-a. Perceba seu calor, peso ou vibração."],"turn":["Explore a forma","Gire a barra lentamente. Observe suas extremidades arredondadas e seu comprimento."],"orange":["Laranja","Preencha a barra com laranja e deixe-a voltar ao branco."],"yellow":["Amarelo","Introduza o amarelo. Perceba sua qualidade e volte ao branco."],"green":["Verde","Deixe a barra brilhar em verde e traga de volta a luz branca."],"blue":["Azul","Escolha um azul vivo. Deixe-o voltar ao branco."],"red":["Vermelho","Explore um vermelho nítido e restaure a luz branca."],"switch":["Alterne a luz","Mantenha a barra firme. Atenue-a e ilumine-a novamente em ritmo tranquilo."],"charge":["Aumente a carga","Imagine os pulsos acelerando. Deixe sua respiração seguir seu próprio ritmo."],"steady":["Branco constante","Sinta uma corrente suave em uma barra de luz branca constante."],"release":["Solte e observe","Solte-a. Afaste-se um pouco e observe o brilho ao redor da barra."],"float":["Mantenha-a disponível","Deixe-a flutuar livremente. Lembre-se de onde encontrá-la quando a quiser novamente."]},"fr":{"arrive":["Installez-vous","Commencez en Focus 10. Portez votre attention sur une main ouverte."],"point":["Trouvez le point","Imaginez un point de lumière blanche juste au-dessus de votre paume."],"line":["Tracez une ligne","Laissez la lumière s’étendre doucement dans les deux directions."],"form":["Donnez du volume","Arrondissez la ligne jusqu’à percevoir un cylindre de lumière."],"hold":["Tenez la barre","Rapprochez-la. Percevez sa chaleur, son poids ou sa vibration."],"turn":["Explorez la forme","Faites tourner la barre lentement. Remarquez ses extrémités arrondies et sa longueur."],"orange":["Orange","Remplissez la barre d’orange, puis laissez-la redevenir blanche."],"yellow":["Jaune","Introduisez le jaune. Percevez sa qualité, puis revenez au blanc."],"green":["Vert","Laissez la barre briller en vert, puis ramenez la lumière blanche."],"blue":["Bleu","Choisissez un bleu vif. Laissez-le revenir au blanc."],"red":["Rouge","Explorez un rouge net, puis rétablissez la lumière blanche."],"switch":["Alternez la lumière","Tenez la barre immobile. Atténuez sa lumière, puis rallumez-la à un rythme tranquille."],"charge":["Augmentez la charge","Imaginez les pulsations qui accélèrent. Laissez votre respiration suivre son propre rythme."],"steady":["Blanc constant","Percevez un courant doux dans une barre de lumière blanche constante."],"release":["Lâchez et observez","Lâchez-la. Reculez un peu et remarquez la lueur autour de la barre."],"float":["Gardez-la disponible","Laissez-la flotter librement. Souvenez-vous où la retrouver quand vous en aurez envie."]}}''';
const _view = 'org.ocfproject.ocf.labs/stillwater';

class EnergyBarLesson {
  EnergyBarLesson()
    : source = jsonDecode(energyBarLessonJson) as Map<String, dynamic>,
      translations =
          jsonDecode(energyBarTranslationsJson) as Map<String, dynamic>;
  final Map<String, dynamic> source, translations;
  List<dynamic> get cues => source['cues'] as List<dynamic>;
  double _scale = 1;
  double get duration => (source['duration'] as num).toDouble() * _scale;
  void retime(double seconds) {
    if (!seconds.isFinite || seconds < 80 || seconds > 3600)
      throw const FormatException('Lesson duration');
    _scale = seconds / 80;
  }

  Map<String, Object> get timing => {
    'duration': duration,
    'starts': [for (final c in cues) (c['start'] as num) * _scale],
    'resets': [
      for (final c in cues)
        if (c['color'] != null) (c['reset'] as num) * _scale,
    ],
  };
  int cueIndex(double seconds) {
    var i = 0;
    for (var j = 0; j < cues.length; j++) {
      if (seconds >= (cues[j]['start'] as num) * _scale) i = j;
    }
    return i;
  }

  String caption(int i, String language, int part) =>
      (translations[language]?[cues[i]['id']]?[part] ??
              cues[i][part == 0 ? 'title' : 'text'])
          as String;
  Color color(double seconds) {
    final cue = cues[cueIndex(seconds)] as Map<String, dynamic>;
    if (cue['color'] == null || seconds >= (cue['reset'] as num) * _scale)
      return const Color(0xffd0edff);
    return Color(
      0xff000000 | int.parse((cue['color'] as String).substring(1), radix: 16),
    );
  }

  double step(int i) {
    i = i.clamp(0, cues.length - 1).toInt();
    final c = cues[i];
    final start = (c['start'] as num).toDouble() * _scale;
    final end = i + 1 < cues.length
        ? (cues[i + 1]['start'] as num).toDouble() * _scale
        : duration;
    return start +
        (end - start) *
            (i == 0
                ? 0
                : c['color'] != null
                ? .34
                : c['id'] == 'switch'
                ? .16
                : .62);
  }
}

/// A silent, standalone visual lesson. Never starts or changes session audio.
class EnergyBarLabsPage extends StatefulWidget {
  const EnergyBarLabsPage({super.key, this.audio, this.root});
  final Directory? root;
  final EnergyBarAudioAccess? audio;
  @override
  State<EnergyBarLabsPage> createState() => _EnergyBarLabsPageState();
}

class _EnergyBarLabsPageState extends State<EnergyBarLabsPage>
    with WidgetsBindingObserver {
  final lesson = EnergyBarLesson();
  GuidedPracticePacing _pacing = const GuidedPracticePacing();
  bool _pacingLoaded = false, _full = false;
  double _silentOrigin = 0;
  final _tvRemote = GuidedTvRemoteController();
  MethodChannel? _channel;
  Timer? _timer, _audioTimer;
  EnergyBarAudioPreferences _audioSettings = const EnergyBarAudioPreferences();
  bool _audioActive = false,
      _audioStarting = false,
      _audioLoaded = false,
      _audioError = false,
      _frameSending = false;
  int? _pendingFrame, _lastHostFrame;
  bool _backgrounded = false;
  PlaybackState _guidedState = PlaybackState.stopped;
  final _audioSeek = VisualAudioSeekQueue();
  int _generation = 0;
  bool _ready = false,
      _simple = false,
      _hidden = false,
      _systemStill = false,
      _still = false,
      _left = false,
      _closeup = true;
  String _pose = 'seated';
  double _position = 0;
  bool get _running => _timer != null;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAudio());
    unawaited(_loadPacing());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.of(context).disableAnimations;
    if (still != _systemStill) {
      _systemStill = still;
      if (still) _still = true;
      unawaited(_send('lessonReducedMotion', still));
    }
  }


  GuidedPracticePacingStore? get _pacingStore {
    final root = widget.root ?? widget.audio?.library.root;
    return root == null ? null : GuidedPracticePacingStore(root, GuidedPracticeScene.energyBar);
  }

  Future<void> _loadPacing() async {
    try {
      final loaded = await _pacingStore?.load() ?? const GuidedPracticePacing();
      final p = loaded.seconds < 120 ? loaded.copyWith(seconds: 120) : loaded;
      if (!mounted) return;
      lesson.retime(p.seconds.toDouble());
      setState(() => _pacing = p);
      await _send('lessonTiming', jsonEncode(lesson.timing));
    } catch (_) {} finally {
      if (mounted) setState(() => _pacingLoaded = true);
    }
  }

  Future<void> _editPacing() async {
    _stop();
    if (mounted) setState(() {});
    final p = await showPracticePacing(context, _pacing, minMinutes: 2);
    if (p == null || !mounted) return;
    try {
      await _pacingStore?.save(p);
      if (!mounted) return;
      final fraction = _position / lesson.duration;
      lesson.retime(p.seconds.toDouble());
      setState(() {
        _pacing = p;
        _position = fraction * lesson.duration;
      });
      if (_ready && await _send('lessonTiming', jsonEncode(lesson.timing)) != true) {
        await _fallback(true);
      }
      _lastHostFrame = null;
      _queueHostFrame();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pacingCopy(context, 'Practice pacing was not saved', 'No se guardó el ritmo', 'O ritmo não foi salvo', 'Le rythme n’a pas été enregistré', '未保存练习节奏'))));
    }
  }

  Future<void> _loadAudio() async {
    final access = widget.audio;
    if (access == null) return;
    try {
      final settings = await EnergyBarAudioStore(access.library.root).load();
      if (mounted) setState(() => _audioSettings = settings);
    } catch (_) {
      if (mounted) setState(() => _audioError = true);
    } finally {
      if (mounted) setState(() => _audioLoaded = true);
    }
  }

  Future<void> _editAudio() async {
    final access = widget.audio;
    if (access == null || _audioActive || _audioStarting) return;
    _stop();
    await _send('pause');
    if (!mounted) return;
    final settings = await Navigator.of(context)
        .push<EnergyBarAudioPreferences>(
          MaterialPageRoute(
            builder: (_) =>
                EnergyBarAudioSettings(access: access, initial: _audioSettings),
          ),
        );
    if (settings != null && mounted)
      setState(() {
        _audioSettings = settings;
        _audioError = false;
      });
  }

  Future<void> _startAudio() async {
    final access = widget.audio;
    if (access == null ||
        _audioActive ||
        _audioStarting ||
        !_audioSettings.hasAudio)
      return;
    _stop();
    if (!mounted) return;
    _audioSeek.reset();
    setState(() {
      _audioStarting = true;
      _audioError = false;
    });
    // An unavailable or stalled renderer must never prevent audio start.
    unawaited(_send('pause'));
    try {
      final resolved = await access.resolve(_audioSettings);
      final duration = math.max(_pacing.seconds.toDouble(), resolved.narration?.seconds ?? 0.0);
      lesson.retime(duration);
      if (!await access.start(
        _audioSettings,
        duration,
        VisualAudioScene.energyBar,
      )) {
        lesson.retime(_pacing.seconds.toDouble());
        if (mounted) setState(() => _audioError = true);
        return;
      }
      if (!mounted) {
        access.engine.stop();
        access.changed();
        return;
      }
      _audioActive = true;
      _lastHostFrame = null;
      if (_backgrounded && access.engine.state == PlaybackState.playing) {
        access.engine.pause();
        access.changed();
      }
      _position = 0;
      _startAudioPoll();
      if (_ready && (await _send('lessonTiming', jsonEncode(lesson.timing)) != true || await _send('lessonGuided', true) != true)) await _fallback(true);
    } catch (_) {
      if (_audioActive) {
        try {
          access.engine.stop();
          access.changed();
        } catch (_) {}
      }
      _audioActive = false;
      lesson.retime(_pacing.seconds.toDouble());
      if (mounted) setState(() => _audioError = true);
    } finally {
      if (mounted) setState(() => _audioStarting = false);
    }
  }

  void _startAudioPoll() {
    _audioTimer?.cancel();
    if (!_audioActive) return;
    _audioTick();
    if (_backgrounded ||
        _guidedState == PlaybackState.expired ||
        _guidedState == PlaybackState.stopped ||
        _guidedState == PlaybackState.failed)
      return;
    _audioTimer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _audioTick(),
    );
  }

  /// The shared native timeline's full elapsed position, never a source-local
  /// clock, is authoritative. A looping bed or ended narration cannot reset it.
  void _audioTick() {
    final access = widget.audio;
    if (!mounted || !_audioActive || access == null) return;
    try {
      final previousState = _guidedState;
      final previousPosition = _position;
      final state = access.engine.state;
      final seekable = state == PlaybackState.playing || state == PlaybackState.paused;
      if (!seekable) _audioSeek.reset();
      final seekFailed = seekable && _audioSeek.poll(
        access.engine.seekStatus,
        (value) => !_backgrounded && access.engine.tryVisualPracticeSeek(value),
      );
      _guidedState = state;
      final elapsed = access.engine.timelineElapsed;
      if (elapsed.isFinite && elapsed >= 0)
        _position = elapsed.clamp(0, lesson.duration).toDouble();
      if (state == PlaybackState.expired) _position = lesson.duration;
      if (seekFailed) _audioError = true;
      if (state == PlaybackState.failed) {
        _audioError = true;
        _audioTimer?.cancel();
      }
      _queueHostFrame();
      // Native frames retain sub-second precision, visible/accessibility
      // clocks update once per second playing and exactly when paused.
      if (seekFailed || state != previousState ||
          (state == PlaybackState.playing
              ? _position.floor() != previousPosition.floor()
              : (_position - previousPosition).abs() >= .001))
        setState(() {});
      if (state == PlaybackState.expired || state == PlaybackState.stopped)
        _audioTimer?.cancel();
    } catch (_) {
      _audioTimer?.cancel();
      setState(() => _audioError = true);
    }
  }

  void _queueHostFrame() {
    if (!_ready || _simple) return;
    final frame = (_position * 1000).round();
    if (_lastHostFrame == frame) return;
    _lastHostFrame = frame;
    _pendingFrame = frame;
    if (!_frameSending) unawaited(_drainHostFrames());
  }

  Future<void> _drainHostFrames() async {
    _frameSending = true;
    final generation = _generation;
    try {
      while (mounted &&
          generation == _generation &&
          _pendingFrame != null) {
        final pos = _pendingFrame!;
        _pendingFrame = null;
        if (await _send('lessonPosition', pos) != true && mounted && generation == _generation) {
          await _fallback(true);
          break;
        }
      }
    } finally {
      _frameSending = false;
      if (mounted && _pendingFrame != null && _ready)
        unawaited(_drainHostFrames());
    }
  }

  Future<void> _toggleAudio() async {
    final access = widget.audio;
    if (access == null || !_audioActive || _audioStarting) return;
    try {
      if (access.engine.state == PlaybackState.playing) {
        access.engine.pause();
        access.changed();
        _audioTick();
      } else if (access.engine.state == PlaybackState.paused) {
        await access.resume();
        _startAudioPoll();
      } else {
        await _stopAudio();
        await _startAudio();
      }
    } catch (_) {
      if (mounted) setState(() => _audioError = true);
    }
  }

  Future<void> _stopAudio() async {
    final access = widget.audio;
    if (!_audioActive || access == null) return;
    _audioSeek.reset();
    _audioTimer?.cancel();
    _audioTimer = null;
    try {
      access.engine.stop();
      access.changed();
    } catch (_) {}
    _audioActive = false;
    _pendingFrame = null;
    _lastHostFrame = null;
    // Keep the same step/proportion when leaving an extended guided run.
    final fraction = _position / lesson.duration;
    lesson.retime(_pacing.seconds.toDouble());
    _position = (fraction * lesson.duration).clamp(0, lesson.duration).toDouble();
    if (mounted) setState(() {});
    await _send('lessonTiming', jsonEncode(lesson.timing));
    await _send('lessonGuided', true);
    await _send('lessonPosition', (_position * 1000).round());
  }

  void _seekAudio(double value) {
    if (!mounted || _backgrounded || ModalRoute.of(context)?.isCurrent == false) return;
    final access = widget.audio;
    if (!_audioActive || access == null) return;
    try {
      _audioSeek.request(value);
      _startAudioPoll();
    } catch (_) {
      setState(() => _audioError = true);
    }
  }

  Future<Object?> _send(String method, [Object? value]) async {
    try {
      return await _channel?.invokeMethod<Object?>(method, value).timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }

  Future<void> _options() async {
    await _send(
      'lessonOptions',
      jsonEncode({
        'left': _left,
        'closeup': _closeup,
        'reduce': _still,
        'hidden': _hidden,
      }),
    );
  }

  Future<void> _readViewerOptions() async {
    final raw = await _send('status');
    if (raw is! String) return;
    try {
      final status = jsonDecode(raw) as Map<String, dynamic>;
      _pose = status['pose'] as String;
      _left = status['hand'] == 'left';
      _still = _systemStill || status['reducedMotion'] == true;
      _closeup = status['closeup'] != false;
    } catch (_) {}
  }

  Future<void> _created(int id) async {
    if (Platform.isAndroid) _tvRemote.bind(id);
    final channel = MethodChannel('$_view/$id');
    final generation = ++_generation;
    _lastHostFrame = null;
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'unavailable' &&
          mounted &&
          generation == _generation) {
        _fallback(true);
      }
    });
    final readyWindow=GuidedNativeReadyWindow(70);
    for (var i = 0; readyWindow.allowsAttempt(i); i++) {
      if (!mounted || generation != _generation) return;
      if (await readyWindow.invoke(() => _send('ready')) == true) {
        await _send('presentationFullscreen', _full);
        await _send('lessonReducedMotion', _systemStill);
        await _options();
        if (await _send('lessonTiming', jsonEncode(lesson.timing)) != true ||
            await _send('lessonGuided', true) != true ||
            await _send('lessonPosition', (_position * 1000).round()) != true) {
          await _fallback(true);
          return;
        }
        await _send(
          'appearance',
          jsonEncode({
            'pose': _pose,
            'field': 'off',
            'expansion': 1,
            'chakra': 'off',
            'system': 'off',
            'labels': true,
            'overlay': false,
            'clockwise': false,
            'speed': 1,
            'tint': 'multi',
            'quality': 'auto',
            'region': 'all',
          }),
        );
        if (mounted && generation == _generation) setState(() => _ready = true);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (mounted && generation == _generation) _fallback(true);
  }

  Future<void> _fallback(bool simple) async {
    _stop();
    if (simple && _ready) {
      await _send('pause');
      await _readViewerOptions();
    }
    if (!mounted) return;
    _generation++;
    _channel?.setMethodCallHandler(null);
    _channel = null;
    setState(() {
      _ready = false;
      _simple = simple;
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _seek(double value) {
    if (_audioActive) {
      _seekAudio(value);
      return;
    }
    _stop();
    setState(() => _position = value.clamp(0, lesson.duration).toDouble());
    _queueHostFrame();
  }

  void _play() {
    if (_audioActive) {
      unawaited(_toggleAudio());
      return;
    }
    if (_running) {
      _stop();
      setState(() {});
      return;
    }
    if (_position >= lesson.duration) _position = 0;
    _silentOrigin = _position;
    _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) return;
      final elapsed = _silentOrigin + timer.tick * .05;
      final ended = !_pacing.loop && elapsed >= lesson.duration;
      setState(() => _position = ended ? lesson.duration : visualCyclePosition(elapsed, _pacing));
      _queueHostFrame();
      if (ended) {
        _stop();
        setState(() {});
      }
    });
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backgrounded = state != AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      unawaited(_send('resume'));
      if (_audioActive) _startAudioPoll();
      return;
    }
    _stop();
    if (_audioActive) {
      final access = widget.audio;
      try {
        if (access?.engine.state == PlaybackState.playing) {
          access!.engine.pause();
          access.changed();
        }
        _audioTick();
      } catch (_) {}
      _audioTimer?.cancel();
    }
    if (mounted) setState(() {});
    unawaited(_send('suspend'));
  }

  @override
  void dispose() {
    _audioSeek.reset();
    _tvRemote.dispose();
    _generation++;
    _stop();
    _audioTimer?.cancel();
    if (_audioActive) {
      try {
        widget.audio?.engine.stop();
        widget.audio?.changed();
      } catch (_) {}
    }
    _channel?.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context);
    final canStartAudio =
        _audioLoaded && _audioSettings.hasAudio && !_audioStarting;
    String t(String en, String es, String pt, String fr) =>
        base.t(en, es, pt, fr);
    final header = AppBar(
        leading: practiceDesktopLeading(context),
        title: Text(
          t(
            'Learn Energy Bar Tool',
            'Aprende la barra de energía',
            'Aprenda a barra de energia',
            'Apprendre la barre d’énergie',
          ),
        ),
        actions: [
          IconButton(
            tooltip: pacingCopy(context, 'Fullscreen / controls', 'Pantalla completa / controles', 'Tela cheia / controles', 'Plein écran / commandes', '全屏 / 控件'),
            onPressed: () { setState(() => _full = !_full); unawaited(_send('presentationFullscreen', _full)); },
            icon: Icon(_full ? Icons.fullscreen_exit : Icons.fullscreen),
          ),
          IconButton(
            tooltip: t(
              'Hide / show imagery',
              'Ocultar / mostrar imágenes',
              'Ocultar / mostrar imagens',
              'Masquer / afficher les images',
            ),
            onPressed: () async {
              _stop();
              if (_ready) await _readViewerOptions();
              if (!mounted) return;
              setState(() => _hidden = !_hidden);
              await _options();
            },
            icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
          ),
          IconButton(
            tooltip: t(
              'Switch 3D / lightweight',
              'Cambiar 3D / sencillo',
              'Alternar 3D / simples',
              'Basculer 3D / simple',
            ),
            onPressed: () => _fallback(!_simple),
            icon: const Icon(Icons.layers_outlined),
          ),
        ],
    );
    return PopScope(
      canPop: !_full,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _full && !_tvRemote.active && !_tvRemote.entering) {
          setState(() => _full = false);
          unawaited(_send('presentationFullscreen', false));
        }
      },
      child: PracticeFullscreenChrome(fullscreen: _full,
        builder: (context, controlsVisible) => Scaffold(
        appBar: _full ? null : header,
        body: SafeArea(top: !_full, bottom: !_full, left: !_full, right: !_full,
          child: PracticeStageLayout(fullscreen: _full, controlsVisible: controlsVisible,
            topFraction: .65, bottomFraction: 0,
            bottom: const SizedBox.shrink(),
            top: Material(color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: _full ? .88 : 1),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_full) SizedBox(height: header.preferredSize.height, child: header),
                Flexible(child: SingleChildScrollView(
                  key: const Key('energy-bar-top-controls'),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!_full) Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                t(
                  'Focus 10 · Symbolic lesson. Audio is optional; Focus-bed selection stays independent.',
                  'Focus 10 · Lección simbólica. Audio opcional y nivel Focus independiente.',
                  'Focus 10 · Lição simbólica. Áudio opcional e nível Focus independente.',
                  'Focus 10 · Leçon symbolique. Son facultatif et niveau Focus indépendant.',
                ),
              ),
            ),
            if (!_full) PracticePacingButton(pacing: _pacing, onPressed: _pacingLoaded && !_audioStarting && !_audioActive ? _editPacing : null),
            if (!_full && widget.audio != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('energy-bar-audio-settings'),
                          onPressed:
                              _audioLoaded && !_audioActive && !_audioStarting
                              ? _editAudio
                              : null,
                          icon: const Icon(Icons.tune),
                          label: Text(
                            t(
                              'Audio settings',
                              'Ajustes de audio',
                              'Ajustes de áudio',
                              'Réglages audio',
                            ),
                          ),
                        ),
                        if (!_audioActive)
                          televisionAction(
                            context,
                            enabled: canStartAudio,
                            child: FilledButton(
                              key: const Key('energy-bar-play-audio'),
                              onPressed: canStartAudio ? _startAudio : null,
                              child: Text(
                                t(
                                  'Play lesson with audio',
                                  'Lección con audio',
                                  'Lição com áudio',
                                  'Leçon avec audio',
                                ),
                              ),
                            ),
                          ),
                        if (_audioActive) ...[
                          VisualAudioVolumeButton(access: widget.audio!, settings: _audioSettings, scene: VisualAudioScene.energyBar, onSaved: (value) { if (mounted) setState(() => _audioSettings = value); }),
                          FilledButton(
                            key: const Key('energy-bar-audio-pause-resume'),
                            onPressed: _toggleAudio,
                            child: Text(
                              _guidedState == PlaybackState.playing
                                  ? t('Pause', 'Pausa', 'Pausa', 'Pause')
                                  : t(
                                      'Resume / replay',
                                      'Reanudar / repetir',
                                      'Retomar / repetir',
                                      'Reprendre / rejouer',
                                    ),
                            ),
                          ),
                          OutlinedButton(
                            key: const Key('energy-bar-stop-audio'),
                            onPressed: _stopAudio,
                            child: Text(
                              t(
                                'Stop audio',
                                'Detener audio',
                                'Parar áudio',
                                'Arrêter le son',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_audioStarting) const LinearProgressIndicator(),
                    if (_audioError)
                      Text(
                        t(
                          'Could not start lesson audio. Check your selected files and output.',
                          'No se pudo iniciar el audio. Comprueba los archivos y la salida.',
                          'Não foi possível iniciar o áudio. Verifique os arquivos e a saída.',
                          'Impossible de démarrer le son. Vérifiez les fichiers et la sortie.',
                        ),
                      ),
                    if (_audioActive) ...[
                      VisualAudioPositionSlider(
                        sliderKey: const Key('energy-bar-guided-position'),
                        position: _position,
                        duration: lesson.duration,
                        onSeek: _seekAudio,
                      ),
                      Text(
                        '${_position.toStringAsFixed(1)} / ${lesson.duration.toStringAsFixed(0)} s · ${lesson.caption(lesson.cueIndex(_position), base.language, 0)}',
                      ),
                    ],
                  ],
                ),
              ),
            if (_full && _audioActive)
              Wrap(spacing: 8, children: [
                VisualAudioVolumeButton(access: widget.audio!, settings: _audioSettings, scene: VisualAudioScene.energyBar, onSaved: (value) { if (mounted) setState(() => _audioSettings = value); }),
                FilledButton(onPressed: _toggleAudio, child: Text(_guidedState == PlaybackState.playing ? t('Pause','Pausa','Pausa','Pause') : t('Resume / replay','Reanudar / repetir','Retomar / repetir','Reprendre / rejouer'))),
                OutlinedButton(onPressed: _stopAudio, child: Text(t('Stop audio','Detener audio','Parar áudio','Arrêter le son'))),
              ]),
            if ((!_simple || _full) && !_audioActive)
              Column(mainAxisSize: MainAxisSize.min, children: [
                practiceDesktopClock(Text('${practiceClock(_position)} / ${practiceClock(lesson.duration)} · ${lesson.caption(lesson.cueIndex(_position), base.language, 0)}')),
                Slider(key: const Key('energy-bar-position'), min: 0,
                  max: lesson.duration, value: _position.clamp(0, lesson.duration).toDouble(), onChanged: _seek),
                Wrap(spacing: 4, children: [
                  if (!_full) PopupMenuButton<int>(tooltip: pacingCopy(context, 'Choose a step', 'Elegir un paso', 'Escolher uma etapa', 'Choisir une étape', '选择步骤'), icon: const Icon(Icons.list), onSelected: (i) => _seek(lesson.step(i)), itemBuilder: (_) => [for (var i=0;i<lesson.cues.length;i++) PopupMenuItem(value:i, child:Text(lesson.caption(i,base.language,0)))]),
                  IconButton(tooltip: t('Previous', 'Anterior', 'Anterior', 'Précédent'), icon: Icon(Icons.skip_previous, semanticLabel: t('Previous', 'Anterior', 'Anterior', 'Précédent')), onPressed: lesson.cueIndex(_position) == 0 ? null : () => _seek(lesson.step(lesson.cueIndex(_position)-1))),
                  FilledButton(key: const Key('energy-bar-practice-play'), onPressed: _ready && _pacingLoaded ? _play : null, child: Text(_running ? t('Pause','Pausa','Pausa','Pause') : t('Play','Iniciar','Iniciar','Démarrer'))),
                  IconButton(tooltip: t('Next', 'Siguiente', 'Próxima', 'Suivant'), icon: Icon(Icons.skip_next, semanticLabel: t('Next', 'Siguiente', 'Próxima', 'Suivant')), onPressed: lesson.cueIndex(_position) == lesson.cues.length-1 ? null : () => _seek(lesson.step(lesson.cueIndex(_position)+1))),
                  IconButton(tooltip: t('Restart','Reiniciar','Reiniciar','Recommencer'), icon: Icon(Icons.restart_alt, semanticLabel: t('Restart','Reiniciar','Reiniciar','Recommencer')), onPressed: () => _seek(0)),
                ]),
              ]),
                  ]),
                )),
              ]),
            ),
            visual: _simple
              ? LayoutBuilder(builder: (context, constraints) => ListView(
                  padding: _full ? EdgeInsets.zero : const EdgeInsets.all(16),
                  children: [
                    if (!_hidden)
                      SizedBox(
                        height: _full ? constraints.maxHeight : 168,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            key: const Key('energy-bar-lightweight-art'),
                            painter: LightweightBarPainter(
                              lesson: lesson,
                              seconds: _position,
                            ),
                          ),
                        ),
                      ),
                    if (!_full) ...[
                    if (!_hidden) const SizedBox(height: 12),
                    Text(
                      lesson.caption(
                        lesson.cueIndex(_position),
                        base.language,
                        0,
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      lesson.caption(
                        lesson.cueIndex(_position),
                        base.language,
                        1,
                      ),
                    ),
                    Slider(
                      value: _position,
                      max: lesson.duration,
                      onChanged: _seek,
                      label: '${_position.toStringAsFixed(1)} s',
                    ),
                    Text(
                      '${_position.toStringAsFixed(1)} / ${lesson.duration.toStringAsFixed(0)} s',
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          onPressed: _play,
                          child: Text(
                            _running
                                ? t('Pause', 'Pausa', 'Pausa', 'Pause')
                                : t('Play', 'Iniciar', 'Iniciar', 'Démarrer'),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: lesson.cueIndex(_position) == 0
                              ? null
                              : () => _seek(
                                  lesson.step(lesson.cueIndex(_position) - 1),
                                ),
                          child: Text(
                            t('Previous', 'Anterior', 'Anterior', 'Précédent'),
                          ),
                        ),
                        OutlinedButton(
                          onPressed:
                              lesson.cueIndex(_position) ==
                                  lesson.cues.length - 1
                              ? null
                              : () => _seek(
                                  lesson.step(lesson.cueIndex(_position) + 1),
                                ),
                          child: Text(
                            t('Next', 'Siguiente', 'Próxima', 'Suivant'),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => _seek(0),
                          child: Text(
                            t(
                              'Restart',
                              'Reiniciar',
                              'Reiniciar',
                              'Recommencer',
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!_full) DropdownButton<int>(
                      value: lesson.cueIndex(_position),
                      isExpanded: true,
                      items: [
                        for (var i = 0; i < lesson.cues.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(lesson.caption(i, base.language, 0)),
                          ),
                      ],
                      onChanged: (i) {
                        if (i != null) _seek(lesson.step(i));
                      },
                    ),
                    if (!_full) Text(
                      t(
                        'Lightweight view: static bar and all lesson steps. Switch back to 3D for pose, hand and close-up controls.',
                        'Vista sencilla: barra estática y todos los pasos. Vuelve a 3D para controles de postura, mano y primer plano.',
                        'Vista simples: barra estática e todas as etapas. Volte ao 3D para controlar postura, mão e close.',
                        'Vue simple : barre statique et toutes les étapes. Revenez en 3D pour la posture, la main et le gros plan.',
                      ),
                    ),
                    ],
                  ],
                ))
            : Stack(
                  children: [
                    GuidedTvRemoteSurface(
                      controller: _tvRemote,
                      ready: _ready,
                      enabled: Platform.isAndroid,
                      child: GuidedNativeViewport(
                        viewType: _view,
                        creationParams: {'locale': base.language, 'mode': 'energyBar'},
                        onCreated: _created,
                        onUnavailable: () => unawaited(_fallback(true)),
                      ),
                    ),
                    if (!_ready)
                      const Center(child: CircularProgressIndicator()),
                  ],
                ),
          ),
        ),
      )),
    );
  }
}

/// A still illustration for each teaching cue. Color transitions and white
/// resets share the lesson's retimed clock. There is no flashing charge cycle,
/// independent animation, asset decoding or WebView on this path.
class LightweightBarPainter extends CustomPainter {
  LightweightBarPainter({
    required EnergyBarLesson lesson,
    required double seconds,
  }) : cue = lesson.cues[lesson.cueIndex(seconds)]['id'] as String,
       color = lesson.color(seconds);

  final String cue;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final u = math.min(size.width / 2.1, size.height);
    final center = size.center(Offset.zero);
    final tint = Color.lerp(color, Colors.white, .57)!;
    final paint = Paint();
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(18)));
    canvas.drawRect(
      rect,
      paint
        ..shader = RadialGradient(
          colors: [
            Color.lerp(const Color(0xff192947), color, .12)!,
            const Color(0xff10203c),
            const Color(0xff070d1c),
          ],
          stops: const [0, .43, 1],
        ).createShader(Rect.fromCircle(center: center, radius: u)),
    );
    paint.shader = null;
    for (var i = 0; i < 42; i++) {
      canvas.drawCircle(
        Offset(
          size.width * ((i * .75487766 + .45) % 1),
          size.height * ((i * .56984029 + .11) % 1),
        ),
        i % 6 == 0 ? 1.03 : .55,
        paint..color = tint.withValues(alpha: .18 + .094 * (i % 5)),
      );
    }

    canvas.translate(center.dx, center.dy);
    canvas.scale(u);
    // The reflection stays anchored when the tool rises off the still plane.
    final reflection = Rect.fromCenter(
      center: const Offset(0, .294),
      width: cue == 'arrive' || cue == 'point' ? .55 : 1.27,
      height: .101,
    );
    final silk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .005
      ..color = tint.withValues(alpha: .23);
    canvas.drawOval(reflection, silk);
    canvas.drawOval(
      reflection.inflate(.023),
      silk..color = tint.withValues(alpha: .10),
    );
    canvas.save();
    canvas.translate(0, .294);
    canvas.scale(1, .077);
    _light(canvas, reflection.width * .54, color, .41);
    canvas.restore();

    if (cue == 'arrive') {
      // Settle before a point of white light is introduced.
      canvas.restore();
      return;
    }
    if (cue == 'point') {
      _light(canvas, .22, color, .92);
      _light(canvas, .09, Colors.white, .92);
      canvas.drawCircle(Offset.zero, .028, Paint()..color = Colors.white);
      canvas.restore();
      return;
    }

    final line = cue == 'line';
    final charge = cue == 'charge';
    final floating = cue == 'float' || cue == 'release';
    final dim = cue == 'switch';
    final halfLength = switch (cue) {
      'line' => .54,
      'form' => .62,
      'turn' => .58,
      'release' => .57,
      'float' => .48,
      _ => .71,
    };
    final radius = switch (cue) {
      'line' => .009,
      'form' => .07,
      'release' || 'float' => .075,
      _ => .101,
    };
    final brightness = dim ? .37 : 1.0;
    canvas.translate(0, floating ? -.121 : -.052);
    canvas.rotate(switch (cue) {
      'turn' => -.38,
      'hold' => -.115,
      'float' => .14,
      _ => 0.0,
    });
    canvas.save();
    canvas.scale(
      1,
      line
          ? .12
          : floating
          ? .54
          : .42,
    );
    _light(canvas, halfLength * 1.6, color, brightness * (charge ? .84 : .54));
    canvas.restore();

    final body = Rect.fromLTRB(-halfLength, -radius, halfLength, radius);
    final shape = RRect.fromRectAndRadius(body, Radius.circular(radius));
    final glass = Color.lerp(const Color(0xff12234b), color, brightness)!;
    final core = Color.lerp(glass, Colors.white, brightness * .84)!;
    final shadow = Color.lerp(glass, const Color(0xff182d60), .57)!;
    final highlight = Color.lerp(glass, Colors.white, brightness * .50)!;
    canvas.drawRRect(
      shape,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [highlight, glass, core, glass, shadow, highlight],
          stops: const [0, .16, .40, .61, .87, 1],
        ).createShader(body),
    );
    canvas.drawRRect(
      shape,
      silk
        ..strokeWidth = .006
        ..color = core.withValues(alpha: .88),
    );
    if (!line) {
      // A narrow, elliptical bevel on each end gives the cylinder depth.
      for (final side in [-1.0, 1.0]) {
        final end = Offset(side * (halfLength - radius), 0);
        final cap = Rect.fromCenter(
          center: end,
          width: radius * (cue == 'turn' ? 1.62 : .89),
          height: radius * 1.94,
        );
        canvas.drawOval(
          cap,
          paint
            ..shader = RadialGradient(
              center: const Alignment(-.26, -.39),
              radius: .99,
              colors: [core, glass, shadow],
            ).createShader(cap),
        );
        canvas.drawOval(cap, silk);
        canvas.drawOval(
          cap.deflate(.011),
          silk..color = core.withValues(alpha: .46),
        );
        silk.color = core.withValues(alpha: .88);
      }
      canvas.drawLine(
        Offset(-halfLength + radius * 1.8, -radius * .62),
        Offset(halfLength - radius * 1.8, -radius * .62),
        silk..strokeWidth = .009,
      );
      if (charge || floating || cue == 'steady') {
        final count = charge ? 7 : (floating ? 3 : 1);
        for (var i = 0; i < count; i++) {
          final x = (i - (count - 1) * .5) * (charge ? .164 : .248);
          final h = radius * (floating ? 4.55 : 3.08);
          canvas.drawOval(
            Rect.fromCenter(center: Offset(x, 0), width: h * .36, height: h),
            silk
              ..strokeWidth = .006
              ..color = tint.withValues(alpha: charge ? .63 : .36),
          );
        }
      }
    }
    canvas.restore();
  }

  void _light(Canvas canvas, double radius, Color color, double opacity) {
    final circle = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * .34),
            color.withValues(alpha: 0),
          ],
          stops: const [0, .43, 1],
        ).createShader(circle),
    );
  }

  @override
  bool shouldRepaint(covariant LightweightBarPainter old) =>
      old.cue != cue || old.color != color;
}
