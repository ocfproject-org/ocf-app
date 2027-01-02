// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'guided_native_viewport.dart';
import 'desktop_guided_viewport.dart';

import 'guided_tv_remote.dart';
import 'portable_store_access.dart';
import 'visual_practice_labs.dart';
import 'visual_guided_pacing.dart';
import 'practice_fullscreen_chrome.dart';
import 'visual_scene_cues.dart';
import 'energy_ball_cycle.dart';
import 'energy_bar_audio.dart';
import 'visual_audio_seek.dart';
import 'engine.dart';

const stillwaterLabsBuild = bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS');
const _view = 'org.ocfproject.ocf.labs/stillwater';
const _poses = {'seated', 'standing', 'supine'},
    _fields = {'off', 'rebal', 'sphere'},
    _systems = {
      'off',
      'nerves',
      'circulation',
      'muscles-bones',
      'organs-glands',
      'combined',
    },
    _tints = {'multi', 'white', 'lilac', 'gold', 'blue', 'green'},
    _qualities = {'auto', 'full', 'balanced'};

Future<bool> installedStillwaterLabs() async {
  if (!stillwaterLabsBuild) return false;
  if (!Platform.isAndroid) return guidedDetailedPlatformAvailable;
  try {
    return await const MethodChannel('org.ocfproject.ocf.preview/files')
            .invokeMethod<bool>('stillwaterLabsAvailable') ==
        true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Local appearance only. No narration identity, position, arbitrary paths,
/// code, URL, audio, body measurements or personal data are persisted.
class StillwaterAppearance {
  const StillwaterAppearance({
    this.pose = 'seated',
    this.field = 'rebal',
    this.expansion = 1,
    this.chakra = 'all',
    this.system = 'off',
    this.labels = true,
    this.overlay = false,
    this.clockwise = false,
    this.speed = 1,
    this.tint = 'multi',
    this.quality = 'auto',
    this.region = 'all',
  });
  final String pose, field, chakra, system, tint, quality, region;
  final bool labels, overlay, clockwise;
  final double expansion, speed;
  Map<String, Object> toJson() => {
    'pose': pose,
    'field': field,
    'expansion': expansion,
    'chakra': chakra,
    'system': system,
    'labels': labels,
    'overlay': overlay,
    'clockwise': clockwise,
    'speed': speed,
    'tint': tint,
    'quality': quality,
    'region': region,
  };
  static StillwaterAppearance decode(String raw) {
    if (raw.length > 4096)
      throw const FormatException('Stillwater appearance bounds');
    final x = jsonDecode(raw);
    if (x is! Map<String, dynamic> || x.length != 12)
      throw const FormatException('Stillwater appearance');
    String choose(String k, Set<String> options) {
      final v = x[k];
      if (v is! String || !options.contains(v))
        throw const FormatException('Stillwater option');
      return v;
    }

    double number(String k, double lo, double hi) {
      final v = x[k];
      if (v is! num || !v.isFinite || v < lo || v > hi)
        throw const FormatException('Stillwater scalar');
      return v.toDouble();
    }

    return StillwaterAppearance(
      pose: choose('pose', _poses),
      field: choose('field', _fields),
      expansion: number('expansion', 0, 1),
      chakra: choose('chakra', {
        'off',
        'all',
        ...CueCenter.values.map((c) => c.id),
      }),
      system: choose('system', _systems),
      labels: x['labels'] as bool,
      overlay: x['overlay'] as bool,
      clockwise: x['clockwise'] as bool,
      speed: number('speed', .5, 1.5),
      tint: choose('tint', _tints),
      quality: choose('quality', _qualities),
      region: choose('region', {'all', ...cueBodyRegions}),
    );
  }
}

class LocalStillwaterAppearance {
  const LocalStillwaterAppearance(this.root);
  final Directory root;
  File get _file => File('${root.path}/stillwater-appearance-v1.json');
  Future<StillwaterAppearance> load() =>
      PortableStoreAccess.read(root, () async {
        if (await FileSystemEntity.type(_file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await _file.length() > 4096)
          return const StillwaterAppearance();
        try {
          return StillwaterAppearance.decode(await _file.readAsString());
        } catch (_) {
          return const StillwaterAppearance();
        }
      });
  Future<void> save(StillwaterAppearance value) => PortableStoreAccess.write(
    root,
    () async {
      final type = await FileSystemEntity.type(_file.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.file) {
        throw const FileSystemException(
          'Stillwater appearance destination unavailable',
        );
      }
      final temp = await root.createTemp('.stillwater-');
      try {
        final f = await File('${temp.path}/settings')
            .writeAsString(jsonEncode(value.toJson()), flush: true);
        await f.rename(_file.path);
      } finally {
        await temp.delete(recursive: true);
      }
    },
  );
}

/// One complete symbolic scene sample derived solely from an explicit session
/// position. The Android bridge validates the same closed set before invoking
/// the local viewer. No audio file, volume or Focus selection is read.
Map<String, Object> stillwaterFrame(
  VisualCueFrame frame, {
  bool reducedMotion = false,
  double? motionMs,
  bool playing = false,
}) => {
  'position_ms': frame.positionMs,
  // Cue position is normalized to the authored cycle; continuous field
  // circulation instead needs real elapsed time in the chosen duration.
  'motion_ms': reducedMotion ? 0 : (motionMs ?? frame.positionMs.toDouble()),
  'playing': playing && !reducedMotion,
  'pose': frame.pose.name,
  'field': frame.field.name,
  'expansion': reducedMotion
      ? (frame.expansion >= .5 ? 1 : 0)
      : frame.expansion,
  'overlay': frame.overlay,
  'selected': frame.selected.id,
  'system': frame.bodyMap.wire,
  'labels': frame.labels,
  'region': frame.region,
  'reducedMotion': reducedMotion,
  'centers': [
    for (final c in CueCenter.values)
      {
        'id': c.id,
        'strength': frame.strengths[c]!,
        'color':
            '#${(cueColor(c, frame.colors[c]!).toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}',
        'elapsed_ms': reducedMotion ? 0 : frame.motionElapsedMs[c]!,
      },
  ],
};

/// An optional long audio bed must never cause the finite sample guide to
/// wrap. The host uses absolute elapsed seconds and clamps at the final cue.
int stillwaterGuidePosition(double absoluteSeconds, int guideDurationMs) {
  if (!absoluteSeconds.isFinite || guideDurationMs <= 0) return 0;
  return (absoluteSeconds * 1000).round().clamp(0, guideDurationMs).toInt();
}

/// A paused seek must explicitly update the cue driver. Its transport
/// reducer intentionally freezes position while paused; use seek before
/// transport to rehydrate an absolute native timeline position.
void applyStillwaterAudioPosition(
  VisualCuePlayback playback,
  double absoluteSeconds, {
  required bool playing,
}) {
  final ms = stillwaterGuidePosition(
    absoluteSeconds,
    playback.track.durationMs,
  );
  playback.seek(ms);
  playback.transport(
    positionMs: ms,
    playing: playing && ms < playback.track.durationMs,
  );
}

/// Silent demonstration of every supplied effect layer, not an official
/// session, recording or inference. Future playback transport supplies real
/// section-position cues through the same frame adapter.
const stillwaterSampleCueScript = '''
{"schema":1,"scene":"energy-practice-v1","duration_ms":26000,"cues":[
{"at_ms":0,"action":"pose","pose":"seated"},
{"at_ms":0,"action":"rebal","enabled":true},
{"at_ms":0,"action":"select","center":"chakra-root"},
{"at_ms":0,"action":"activate","center":"chakra-root"},
{"at_ms":0,"action":"animate","center":"chakra-root","enabled":true},
{"at_ms":2000,"action":"select","center":"chakra-heart"},
{"at_ms":2000,"action":"activate","center":"chakra-heart"},
{"at_ms":2000,"action":"animate","center":"chakra-heart","enabled":true},
{"at_ms":4000,"action":"rebal","enabled":false},
{"at_ms":4000,"action":"field","field":"sphere"},
{"at_ms":4000,"action":"expansion","fraction":1,"duration_ms":3000},
{"at_ms":7000,"action":"labels","enabled":false},
{"at_ms":8000,"action":"expansion","fraction":0,"duration_ms":2000},
{"at_ms":10000,"action":"field","field":"off"},
{"at_ms":10000,"action":"pose","pose":"standing"},
{"at_ms":10000,"action":"deactivate","center":"chakra-root"},
{"at_ms":10000,"action":"deactivate","center":"chakra-sacral"},
{"at_ms":10000,"action":"deactivate","center":"chakra-solar-plexus"},
{"at_ms":10000,"action":"deactivate","center":"chakra-heart"},
{"at_ms":10000,"action":"deactivate","center":"chakra-throat"},
{"at_ms":10000,"action":"deactivate","center":"chakra-third-eye"},
{"at_ms":10000,"action":"deactivate","center":"chakra-crown"},
{"at_ms":10000,"action":"bodyMap","system":"nerves"},
{"at_ms":12000,"action":"bodyMap","system":"circulation"},
{"at_ms":14000,"action":"bodyMap","system":"muscles-bones"},
{"at_ms":16000,"action":"bodyMap","system":"organs-glands"},
{"at_ms":18000,"action":"bodyMap","system":"combined"},
{"at_ms":20000,"action":"region","region":"body-heart"},
{"at_ms":21000,"action":"bodyMap","system":"off"},
{"at_ms":21000,"action":"region","region":"all"},
{"at_ms":21000,"action":"pose","pose":"supine"},
{"at_ms":21000,"action":"rebal","enabled":true},
{"at_ms":22000,"action":"select","center":"chakra-crown"},
{"at_ms":22000,"action":"activate","center":"chakra-crown"},
{"at_ms":22000,"action":"animate","center":"chakra-crown","enabled":true},
{"at_ms":22000,"action":"labels","enabled":true},
{"at_ms":25000,"action":"animate","center":"chakra-crown","enabled":false}
]}''';

/// These are original visual practice cycles, not recording cue sheets.
enum StillwaterGuide { energyBall, rebal, demonstration }

/// Shared authored practice cycle. The caller supplies the actual visual clock
/// (self-paced or known typed block). Never interpret a recording timeline.
VisualCueTrack stillwaterBallTrack({
  String pose = 'seated',
  required bool rebal,
  bool hideCenters = false,
}) {
  final cues = <Map<String, Object>>[
    {'at_ms': 0, 'action': 'pose', 'pose': pose},
    {'at_ms': 0, 'action': 'labels', 'enabled': false},
    {'at_ms': 0, 'action': 'select', 'center': 'chakra-heart'},
    if (hideCenters)
      for (final center in CueCenter.values)
        {'at_ms': 0, 'action': 'deactivate', 'center': center.id},
    {'at_ms': 0, 'action': 'field', 'field': 'sphere'},
    {'at_ms': 0, 'action': 'rebal', 'enabled': false},
    {'at_ms': 0, 'action': 'expansion', 'fraction': 0, 'duration_ms': 0},
    {
      'at_ms': EnergyBallCycle.expandStartMs,
      'action': 'expansion',
      'fraction': 1,
      'duration_ms': EnergyBallCycle.retainStartMs - EnergyBallCycle.expandStartMs,
    },
    if (rebal)
      {'at_ms': EnergyBallCycle.retainStartMs, 'action': 'rebal', 'enabled': true},
    {
      'at_ms': EnergyBallCycle.withdrawStartMs,
      'action': 'expansion',
      'fraction': 0,
      'duration_ms': EnergyBallCycle.withdrawnStartMs - EnergyBallCycle.withdrawStartMs,
    },
    if (rebal)
      {'at_ms': EnergyBallCycle.withdrawnStartMs, 'action': 'rebal', 'enabled': false},
  ];
  return VisualCueTrack.decode(jsonEncode({
    'schema': 1,
    'scene': 'energy-practice-v1',
    'duration_ms': EnergyBallCycle.durationMs,
    'cues': cues,
  }));
}

VisualCueTrack stillwaterPracticeTrack(StillwaterGuide guide) =>
    guide == StillwaterGuide.demonstration
        ? VisualCueTrack.decode(stillwaterSampleCueScript)
        : stillwaterBallTrack(rebal: guide == StillwaterGuide.rebal);

String stillwaterGuideName(BuildContext context, StillwaterGuide guide) =>
    switch (guide) {
      StillwaterGuide.energyBall => pacingCopy(context, 'Energy Ball', 'Esfera de energía', 'Esfera de energia', 'Boule d’énergie', '能量球'),
      StillwaterGuide.rebal => 'REBAL',
      StillwaterGuide.demonstration => pacingCopy(context, 'All-effects demo', 'Demostración de efectos', 'Demonstração de efeitos', 'Démo des effets', '全部效果演示'),
    };

/// The phase boundaries match the independently authored visual track above.
/// No recording identity, timing receipt, or inferred narration is involved.
String stillwaterPracticePhase(BuildContext context, StillwaterGuide guide, int ms) {
  if (guide == StillwaterGuide.demonstration) {
    if (ms < 4000 || ms >= 21000) return pacingCopy(context, 'REBAL and chakra example', 'Ejemplo de REBAL y chakras', 'Exemplo de REBAL e chakras', 'Exemple REBAL et chakras', 'REBAL 与脉轮示例');
    if (ms < 10000) return pacingCopy(context, 'Energy Ball example', 'Ejemplo de esfera de energía', 'Exemplo de esfera de energia', 'Exemple de boule d’énergie', '能量球示例');
    return pacingCopy(context, 'Living Body Map example', 'Ejemplo de mapa del cuerpo vivo', 'Exemplo de mapa do corpo vivo', 'Exemple de carte du corps vivant', '生命身体图示例');
  }
  return energyBallPhaseLabel(context, EnergyBallCycle.atPosition(ms).phase,
      rebal: guide == StillwaterGuide.rebal);
}

/// Caption describes the authored visual phase only, not spoken instructions.
String energyBallPhaseLabel(BuildContext context, EnergyBallPhase phase,
    {bool rebal = false}) => switch (phase) {
  EnergyBallPhase.heart => pacingCopy(context, 'Begin at the heart center', 'Comienza en el centro del corazón', 'Comece no centro do coração', 'Commencez au centre du cœur', '从心口中心开始'),
  EnergyBallPhase.expanding => pacingCopy(context, 'Expand around the body', 'Expande alrededor del cuerpo', 'Expanda ao redor do corpo', 'Étendez autour du corps', '扩展至身体周围'),
  EnergyBallPhase.retained => rebal
      ? pacingCopy(context, 'Let the field circulate', 'Deja que el campo circule', 'Deixe o campo circular', 'Laissez le champ circuler', '让能量场循环')
      : pacingCopy(context, 'Keep the sphere established', 'Mantén la esfera establecida', 'Mantenha a esfera estabelecida', 'Gardez la boule en place', '保持能量球'),
  EnergyBallPhase.withdrawing => pacingCopy(context, 'Draw the sphere back toward the heart', 'Recoge la esfera hacia el corazón', 'Traga a esfera de volta ao coração', 'Ramenez la boule vers le cœur', '将能量球收回心口'),
  EnergyBallPhase.withdrawn => pacingCopy(context, 'Rest at the heart center', 'Descansa en el centro del corazón', 'Descanse no centro do coração', 'Reposez-vous au centre du cœur', '在心口中心休息'),
};

String stillwaterRecordingSyncNote(BuildContext context) => pacingCopy(
  context,
  'Recording sync is not available yet. It requires a verified cue map for the exact recording. The visual practice uses its own chosen timing, not spoken cues.',
  'La sincronización con grabaciones aún no está disponible. Requiere un mapa de señales verificado para la grabación exacta. La práctica visual usa su propio ritmo, no señales habladas.',
  'A sincronização com gravações ainda não está disponível. É necessário um mapa de sinais verificado para a gravação exata. A prática visual usa seu próprio ritmo, não sinais falados.',
  'La synchronisation avec un enregistrement n’est pas encore disponible. Elle requiert des repères vérifiés pour cet enregistrement précis. La pratique visuelle suit son propre rythme, pas les paroles.',
  '尚不支持录音同步。需要针对该录音的已验证提示时间表。视觉练习使用独立设定的时序，而不是语音提示。',
);

class StillwaterLabsPage extends StatefulWidget {
  const StillwaterLabsPage({
    super.key,
    required this.root,
    this.audio,
    this.lightweightBuilder,
    this.initialGuide,
  });
  final EnergyBarAudioAccess? audio;
  final WidgetBuilder? lightweightBuilder;
  final StillwaterGuide? initialGuide;
  final Directory root;
  @override
  State<StillwaterLabsPage> createState() => _StillwaterLabsPageState();
}

class _StillwaterLabsPageState extends State<StillwaterLabsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _store = LocalStillwaterAppearance(widget.root);
  late StillwaterGuide _guide = widget.initialGuide ?? StillwaterGuide.energyBall;
  late VisualCuePlayback _playback = VisualCuePlayback(stillwaterPracticeTrack(_guide));
  late final _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _playback.track.durationMs),
    animationBehavior: AnimationBehavior.preserve,
  );
  GuidedPracticePacing _pacing = const GuidedPracticePacing();
  late final _pacingStore = GuidedPracticePacingStore(widget.root, GuidedPracticeScene.stillwater);
  bool _pacingLoaded = false, _full = false, _followAudioClock = false;
  final _chromeActionGate = PracticeChromeActionGate();
  bool get _canUseChrome => !_full || _chromeActionGate.allowsControlActions;

  bool get _usingAudioClock => _audioActive && _guided && _followAudioClock;
  final _tvRemote = GuidedTvRemoteController();
  MethodChannel? _channel;
  bool _ready = false,
      _failed = false,
      _guided = false,
      _running = false,
      _systemStill = false;
  bool _hidden = false;
  bool _saving = false, _saved = false, _saveFailed = false, _sending = false;
  Map<String, Object>? _pending;
  int _lastSent = -1000, _generation = 0, _lastFrameAt = -1000000;
  bool _lastPlaying = false;
  final Stopwatch _frameWatch = Stopwatch()..start();
  final ValueNotifier<int> _guideRevision = ValueNotifier<int>(0);
  int _lastShownSecond = -1;
  EnergyBarAudioPreferences _audioSettings = const EnergyBarAudioPreferences();
  Timer? _audioTimer;
  bool _audioLoaded = false,
      _audioStarting = false,
      _audioActive = false,
      _audioError = false,
      _backgrounded = false;
  bool _lightweightOpen = false;
  double _audioPosition = 0, _audioDuration = 300;
  PlaybackState _audioState = PlaybackState.stopped;
  final _audioSeek = VisualAudioSeekQueue();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAudio());
    unawaited(_loadPacing());
    _clock.addListener(_tick);
    _clock.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && !_usingAudioClock) {
        if (_running && _pacing.loop) {
          _playback.reset();
          _clock.forward(from: 0);
          return;
        }
        _running = false;
        _playback.transport(
          positionMs: _playback.track.durationMs,
          playing: false,
        );
        _queue(force: true);
        setState(() {});
      }
    });
  }

  Future<void> _loadPacing() async {
    try {
      final p = await _pacingStore.load();
      if (!mounted) return;
      _clock.duration = Duration(seconds: p.seconds);
      setState(() => _pacing = p);
    } catch (_) {} finally {
      if (mounted) setState(() => _pacingLoaded = true);
    }
  }

  Future<void> _editPacing() async {
    _pause();
    final p = await showPracticePacing(context, _pacing);
    if (p == null || !mounted) return;
    try {
      await _pacingStore.save(p);
      if (!mounted) return;
      setState(() {
        _pacing = p;
        _clock.duration = Duration(seconds: p.seconds);
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pacingCopy(context, 'Practice pacing was not saved', 'No se guardó el ritmo', 'O ritmo não foi salvo', 'Le rythme n’a pas été enregistré', '未保存练习节奏'))));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    if (still != _systemStill) {
      _systemStill = still;
      _playback.reducedMotion = still;
      if (still && _running) _pause();
      if (still) _send('pause');
      if (_guided) _queue(force: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backgrounded = state != AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      if (!_lightweightOpen) _send('resume');
      if (_audioActive) _startAudioPoll();
      return;
    }
    if (_running) _pause();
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
    _send('suspend');
  }

  // Both visual routes share this same app-owned native engine, role-aware
  // picker, manifest/store discipline, and absolute-timeline audio plan.
  Future<void> _loadAudio() async {
    final access = widget.audio;
    if (access == null) return;
    try {
      final settings = await EnergyBarAudioStore(
        access.library.root,
        scene: VisualAudioScene.stillwater,
      ).load();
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
    if (_running) _pause();
    await _send('pause');
    if (!mounted) return;
    final settings = await Navigator.of(context)
        .push<EnergyBarAudioPreferences>(
          MaterialPageRoute(
            builder: (_) => EnergyBarAudioSettings(
              access: access,
              initial: _audioSettings,
              scene: VisualAudioScene.stillwater,
            ),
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
    _audioSeek.reset();
    setState(() {
      _audioStarting = true;
      _audioError = false;
    });
    try {
      final resolved = await access.resolve(_audioSettings);
      final duration = stillwaterAudioDuration(
        _audioSettings,
        resolved.narration,
      );
      if (!await access.start(
        _audioSettings,
        duration,
        VisualAudioScene.stillwater,
      )) {
        if (mounted) setState(() => _audioError = true);
        return;
      }
      if (!mounted) {
        access.engine.stop();
        access.changed();
        return;
      }
      _audioActive = true;
      _audioDuration = duration;
      _audioPosition = 0;
      if (_backgrounded && access.engine.state == PlaybackState.playing) {
        access.engine.pause();
        access.changed();
      }
      if (_usingAudioClock) {
        _clock.stop();
        _running = false;
        _clock.value = 0;
      }
      // Manual scene appearance, pose and its own animate/pause controls
      // are independent. Do not replace them or start a visual action.
      _startAudioPoll();
    } catch (_) {
      if (_audioActive) {
        try {
          access.engine.stop();
          access.changed();
        } catch (_) {}
      }
      _audioActive = false;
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
        _audioState == PlaybackState.stopped ||
        _audioState == PlaybackState.expired ||
        _audioState == PlaybackState.failed)
      return;
    _audioTimer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _audioTick(),
    );
  }

  void _audioTick() {
    final access = widget.audio;
    if (!mounted || !_audioActive || access == null) return;
    try {
      final previousState = _audioState;
      final previousPosition = _audioPosition;
      final state = access.engine.state;
      final seekable = state == PlaybackState.playing || state == PlaybackState.paused;
      if (!seekable) _audioSeek.reset();
      final seekFailed = seekable && _audioSeek.poll(
        access.engine.seekStatus,
        (value) => !_backgrounded && access.engine.tryVisualPracticeSeek(value),
      );
      _audioState = state;
      final elapsed = access.engine.timelineElapsed;
      if (elapsed.isFinite && elapsed >= 0)
        _audioPosition = elapsed.clamp(0, _audioDuration).toDouble();
      if (state == PlaybackState.expired) _audioPosition = _audioDuration;
      if (_usingAudioClock) {
        _clock.stop();
        _running = false;
        applyStillwaterAudioPosition(
          _playback,
          visualCyclePosition(_audioPosition, _pacing) /
              _pacing.seconds * (_playback.track.durationMs / 1000),
          playing: state == PlaybackState.playing,
        );
        // The native frame keeps full precision. The visible accessibility
        // slider updates at a whole-second cadence while playing, and exact
        // on a paused seek; do not flood Flutter on identical paused polls.
        final position = _playback.positionMs;
        final visible = state == PlaybackState.playing
            ? position ~/ 1000 * 1000
            : position;
        final value = visible / _playback.track.durationMs;
        if (_clock.value != value) _clock.value = value;
        _queue(force: state != previousState);
      }
      if (state == PlaybackState.failed || seekFailed) _audioError = true;
      if (state == PlaybackState.stopped ||
          state == PlaybackState.expired ||
          state == PlaybackState.failed)
        _audioTimer?.cancel();
      final changed = seekFailed ||
          state != previousState ||
          (state == PlaybackState.playing
              ? _audioPosition.floor() != previousPosition.floor()
              : (_audioPosition - previousPosition).abs() >= .001);
      if (changed) setState(() {});
    } catch (_) {
      _audioTimer?.cancel();
      setState(() => _audioError = true);
    }
  }

  Future<void> _toggleAudio() async {
    if (!_canUseChrome) return;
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
    if (!_canUseChrome) return;
    if (!_audioActive) return;
    _audioSeek.reset();
    final wasFollowing = _usingAudioClock;
    final lastPosition = _playback.positionMs;
    _audioTimer?.cancel();
    _audioTimer = null;
    try {
      widget.audio?.engine.stop();
      widget.audio?.changed();
    } catch (_) {}
    _audioActive = false;
    if (wasFollowing && mounted) {
      _pause();
      _playback.seek(lastPosition);
      _clock.value = lastPosition / _playback.track.durationMs;
      _queue(force: true);
    }
    if (mounted) setState(() {});
  }

  void _seekAudio(double value) {
    if (!mounted || _backgrounded || ModalRoute.of(context)?.isCurrent == false) return;
    if (!_canUseChrome) return;
    if (!_audioActive) return;
    try {
      _audioSeek.request(value);
      _startAudioPoll();
    } catch (_) {
      if (mounted) setState(() => _audioError = true);
    }
  }

  Future<void> _openLightweight() async {
    if (!_canUseChrome) return;
    final builder = widget.lightweightBuilder;
    if (builder == null) {
      Navigator.of(context).pop();
      return;
    }
    if (_running) _pause();
    await _send('suspend');
    if (!mounted) return;
    _lightweightOpen = true;
    // Audio remains owned by this still-mounted route while the original
    // lightweight practices are used. Back returns to its audio controls.
    try {
      await Navigator.of(context)
          .push<void>(MaterialPageRoute(builder: builder));
    } finally {
      _lightweightOpen = false;
      if (mounted && !_backgrounded) {
        await _send('resume');
        if (_guided) _queue(force: true);
      }
    }
  }

  Future<void> _send(String method, [Object? value]) async {
    try {
      await _channel?.invokeMethod<Object?>(method, value);
    } catch (_) {}
  }

  // A real desktop renderer can take longer to produce its first frame than
  // a mobile platform view, particularly with Mesa's software GPU. Match the
  // already-qualified standalone native renderer's 30 second readiness window.
  // No controls are enabled before BOTH native readiness and appearance apply.
  Future<void> _created(int id) async {
    if (Platform.isAndroid) _tvRemote.bind(id);
    final channel = MethodChannel('$_view/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'unavailable' && mounted)
        setState(() => _failed = true);
    });
    final generation = ++_generation;
    // Apple uses its independently qualified bounded native readiness window.
    // Preserve the existing desktop/Android path and its proof-only counters.
    if (Platform.isIOS || Platform.isMacOS) {
      final readyWindow=GuidedNativeReadyWindow(70);
      for (var i = 0; readyWindow.allowsAttempt(i); i++) {
        if (!mounted || generation != _generation || ((Platform.isIOS || Platform.isMacOS) && _failed)) return;
        try {
          if (await readyWindow.invoke(() => channel.invokeMethod<bool>('ready')) == true) {
            final prefs = await _store.load();
            if (!mounted || generation != _generation) return;
            final applied = await channel.invokeMethod<bool>(
              'appearance',
              jsonEncode(prefs.toJson()),
            );
            if (applied != true) continue;
            await _send('presentationFullscreen', _full);
            if (mounted && generation == _generation)
              setState(() => _ready = true);
            if (!_guided && widget.initialGuide != null) _toggleGuide();
            if (_guided) _queue(force: true);
            return;
          }
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      if (mounted && generation == _generation) setState(() => _failed = true);
      return;
    }
    final desktop = guidedDesktopPlatformAvailable;
    final stopwatch = Stopwatch()..start();
    var last = 'awaiting-ready';
    for (var i = 0; desktop ? stopwatch.elapsed < const Duration(seconds: 30) : i < 70; i++) {
      if (!mounted || generation != _generation || _failed) break;
      try {
        final pending = channel.invokeMethod<bool>('ready');
        final ready = desktop ? await pending.timeout(const Duration(seconds: 2)) : await pending;
        if (ready == true) {
          last = 'awaiting-appearance';
          final prefs = await _store.load();
          if (!mounted || generation != _generation || _failed) break;
          final applying = channel.invokeMethod<bool>(
            'appearance',
            jsonEncode(prefs.toJson()),
          );
          final applied = desktop ? await applying.timeout(const Duration(seconds: 2)) : await applying;
          if (applied == true) {
            final presentation = _send('presentationFullscreen', _full);
            if (desktop) {
              await presentation.timeout(const Duration(seconds: 2));
            } else {
              await presentation;
            }
            if (!mounted || generation != _generation || _failed) break;
            setState(() => _ready = true);
            if (!_guided && widget.initialGuide != null) _toggleGuide();
            if (_guided) _queue(force: true);
            if (desktop) unawaited(_reportDesktopReady(id, 'ready'));
            return;
          }
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (mounted && generation == _generation) {
      if (desktop) unawaited(_reportDesktopReady(id, last));
      setState(() => _failed = true);
    }
  }

  // Only the marked hosted native proof sees these fixed, bounded counters.
  // Never expose failure messages, paths, saved data or screen/audio content.
  Future<void> _reportDesktopReady(int id, String outcome) async {
    if (!desktopGuidedHostProof || desktopGuidedHostProduction || !Platform.isLinux) return;
    const fields = ['schemeServed', 'loadEvent', 'initAttempts', 'initResult',
      'failedCode', 'initialized', 'visible', 'snapshotAttempts', 'snapshotReturns',
      'snapshotErrors', 'noAllocation', 'mapped', 'realized', 'copyCalls', 'copyMissing',
      'copyPresented', 'frames'];
    try {
      final result = await desktopGuidedHostChannel.invokeMapMethod<String, int>(
        'proofEvidence', {'id': id},
      ).timeout(const Duration(seconds: 2));
      final numbers = fields.map((key) => (result?[key] ?? -1).clamp(-1, 1000000)).join(',');
      debugPrint('OCF_GUIDED_READY stillwater $outcome $numbers');
    } catch (_) {
      debugPrint('OCF_GUIDED_READY stillwater $outcome unavailable');
    }
  }

  void _tick() {
    if (_usingAudioClock) return;
    _playback.transport(
      positionMs: (_clock.value * _playback.track.durationMs).round(),
      playing: _running,
    );
    if (_guided) _queue();
  }

  void _queue({bool force = false}) {
    final f = _playback.frame;
    if (!_guided || !_ready || _lightweightOpen || f == null) return;
    final playing = _playback.playing;
    final actualSeconds = _usingAudioClock
        ? visualCyclePosition(_audioPosition, _pacing)
        : _clock.value * _pacing.seconds;
    final shownSecond = actualSeconds.floor();
    if (force || shownSecond != _lastShownSecond) {
      _lastShownSecond = shownSecond;
      _guideRevision.value++;
    }
    final elapsed = _frameWatch.elapsedMicroseconds;
    if (!force && elapsed - _lastFrameAt < 32000) return;
    if (!force && !playing && !_lastPlaying && f.positionMs == _lastSent) return;
    _lastFrameAt = elapsed;
    _lastSent = f.positionMs;
    _lastPlaying = playing;
    _pending = stillwaterFrame(
      f,
      reducedMotion: _systemStill,
      motionMs: actualSeconds * 1000,
      playing: playing,
    );
    if (!_sending) unawaited(_drain());
  }

  Future<void> _drain() async {
    _sending = true;
    final generation = _generation;
    try {
      while (mounted &&
          generation == _generation &&
          _guided &&
          _pending != null) {
        final frame = _pending!;
        _pending = null;
        final applied = await _channel?.invokeMethod<bool>(
          'frame',
          jsonEncode(frame),
        );
        if (applied != true)
          throw const FormatException('Viewer did not accept the guided state');
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _sending = false;
    }
  }

  void _toggleImage() {
    if (!_canUseChrome) return;
    if (!_ready) return;
    if (!_hidden && _running) _pause();
    setState(() => _hidden = !_hidden);
    _playback.noImage = _hidden;
    _send('hide', _hidden);
    if (!_hidden && _guided) _queue(force: true);
  }

  void _toggleGuide() {
    if (!_ready || _hidden) return;
    if (_guided) {
      _pause();
      _pending = null;
      _guided = false;
      _send('manual');
      setState(() {});
      return;
    }
    _guided = true;
    _playback.reset();
    _clock.value = 0;
    if (_usingAudioClock) _audioTick();
    _queue(force: true);
    setState(() {});
  }

  void _selectPractice(StillwaterGuide guide) {
    if (_guide == guide) return;
    _pause();
    _pending = null;
    _guide = guide;
    _playback = VisualCuePlayback(stillwaterPracticeTrack(guide))
      ..reducedMotion = _systemStill
      ..noImage = _hidden;
    _clock.value = 0;
    if (_usingAudioClock) _audioTick();
    _queue(force: true);
    setState(() {});
  }

  void _setFollowAudioClock(bool value) {
    if (_followAudioClock == value) return;
    final position = _playback.positionMs;
    _pause();
    _followAudioClock = value;
    _clock.value = position / _playback.track.durationMs;
    _playback.seek(position);
    if (_usingAudioClock) _audioTick();
    _queue(force: true);
    setState(() {});
  }

  Future<void> _chooseGuide() async {
    final selected = await showDialog<StillwaterGuide>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(pacingCopy(context, 'Choose a visual practice', 'Elige una práctica visual', 'Escolha uma prática visual', 'Choisissez une pratique visuelle', '选择视觉练习')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(pacingCopy(context, 'Self-paced: choose a duration, then play or pause the visual cycle.', 'A tu ritmo: elige una duración e inicia o pausa el ciclo visual.', 'No seu ritmo: escolha uma duração e inicie ou pause o ciclo visual.', 'À votre rythme : choisissez une durée, puis lancez ou mettez en pause le cycle visuel.', '自主节奏：选择时长，然后播放或暂停视觉循环。')),
              for (final guide in StillwaterGuide.values)
                TextButton(
                  key: ValueKey('stillwater-practice-${guide.name}'),
                  onPressed: () => Navigator.pop(context, guide),
                  child: Text(stillwaterGuideName(context, guide)),
                ),
              const Divider(),
              Text(stillwaterRecordingSyncNote(context)),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    _selectPractice(selected);
    if (!_guided) _toggleGuide();
  }

  void _play() {
    if (!_canUseChrome) return;
    if (_usingAudioClock) {
      unawaited(_toggleAudio());
      return;
    }
    if (_running) {
      _pause();
      return;
    }
    if (_clock.isCompleted) {
      _reset();
    }
    _running = true;
    _clock.forward();
    _playback.transport(positionMs: _playback.positionMs, playing: true);
    _queue(force: true);
    setState(() {});
  }

  void _pause() {
    _clock.stop();
    _playback.transport(
      positionMs: (_clock.value * _playback.track.durationMs).round(),
      playing: false,
    );
    _running = false;
    _queue(force: true);
    if (mounted) setState(() {});
  }

  void _reset() {
    if (!_canUseChrome) return;
    if (_usingAudioClock) {
      _seekAudio(0);
      return;
    }
    _clock.stop();
    _running = false;
    _playback.reset();
    _clock.value = 0;
    _queue(force: true);
    setState(() {});
  }

  void _seek(double seconds) {
    if (!_canUseChrome) return;
    if (_usingAudioClock) {
      _seekAudio(seconds);
      return;
    }
    final ms = (seconds / _pacing.seconds * _playback.track.durationMs).round();
    _playback.seek(ms);
    _clock.value = (seconds / _pacing.seconds).clamp(0.0, 1.0).toDouble();
    if (_running && !_clock.isCompleted) _clock.forward();
    _queue(force: true);
    setState(() {});
  }

  Future<void> _save() async {
    if (!_canUseChrome) return;
    if (_guided || !_ready) return;
    setState(() {
      _saving = true;
      _saved = false;
      _saveFailed = false;
    });
    try {
      final snapshot = await _channel?.invokeMethod<String>('snapshot');
      if (snapshot == null) throw const FormatException('Missing viewer state');
      await _store.save(StillwaterAppearance.decode(snapshot));
      if (mounted) setState(() => _saved = true);
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _tvRemote.dispose();
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _pending = null;
    _audioSeek.reset();
    _audioTimer?.cancel();
    if (_audioActive) {
      try {
        widget.audio?.engine.stop();
        widget.audio?.changed();
      } catch (_) {}
    }
    _channel?.setMethodCallHandler(null);
    _clock.dispose();
    _guideRevision.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context);
    String t(String en, String es, String pt, String fr) =>
        base.t(en, es, pt, fr);
    // Flutter tooltip semantics are not exposed as an accessible button name
    // on every desktop bridge. Keep the visible tooltip and explicit localized
    // icon label in sync so the same controls are discoverable by assistive tech.
    final fullscreenLabel = _full
        ? pacingCopy(context, 'Exit full screen', 'Salir de pantalla completa', 'Sair da tela cheia', 'Quitter le plein écran', '退出全屏')
        : pacingCopy(context, 'Full screen', 'Pantalla completa', 'Tela cheia', 'Plein écran', '全屏');
    final imageryLabel = _hidden
        ? t('Show imagery', 'Mostrar imágenes', 'Mostrar imagens', 'Afficher les images')
        : t('Hide imagery', 'Ocultar imágenes', 'Ocultar imagens', 'Masquer les images');
    final lightweightLabel = t('Lightweight views', 'Vistas sencillas', 'Vistas simples', 'Vues simples');
    final saveAppearanceLabel = t('Save appearance', 'Guardar apariencia', 'Salvar aparência', 'Enregistrer l’apparence');
    final header = AppBar(
        automaticallyImplyLeading: false,
        leading: ModalRoute.of(context)?.canPop == true ? practiceLabeledBackButton(context,
          onPressed: () {
            if (_canUseChrome) Navigator.maybePop(context);
          },
        ) : null,
        title: Text(_guided ? stillwaterGuideName(context, _guide) :
            pacingCopy(context, 'Detailed 3D', '3D detallado', '3D detalhado', '3D détaillée', '精细 3D')),
        actions: [
          practiceDesktopIconButton(tooltip: fullscreenLabel, onPressed: () { if (!_canUseChrome) return; setState(() => _full = !_full); unawaited(_send('presentationFullscreen', _full)); }, icon: Icon(_full ? Icons.fullscreen_exit : Icons.fullscreen, semanticLabel: fullscreenLabel)),
          practiceDesktopIconButton(
            tooltip: imageryLabel,
            onPressed: _ready ? _toggleImage : null,
            icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off, semanticLabel: imageryLabel),
          ),
          practiceDesktopIconButton(
            tooltip: lightweightLabel,
            onPressed: _openLightweight,
            icon: Icon(Icons.layers_outlined, semanticLabel: lightweightLabel),
          ),
          practiceDesktopIconButton(
            tooltip: saveAppearanceLabel,
            onPressed: !_ready || _saving || _guided ? null : _save,
            icon: Icon(Icons.save_outlined, semanticLabel: saveAppearanceLabel),
          ),
        ],
      );
    final audioControls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
            if (_full && _audioActive)
              Wrap(spacing: 8, children: [
                VisualAudioVolumeButton(access: widget.audio!, settings: _audioSettings, scene: VisualAudioScene.stillwater, canInteract: () => _canUseChrome, onSaved: (value) { if (mounted) setState(() => _audioSettings = value); }),
                FilledButton(onPressed: _toggleAudio, child: Text(_audioState == PlaybackState.playing ? t('Pause','Pausa','Pausa','Pause') : t('Resume / replay','Reanudar / repetir','Retomar / repetir','Reprendre / rejouer'))),
                OutlinedButton(onPressed: _stopAudio, child: Text(t('Stop audio','Detener audio','Parar áudio','Arrêter le son'))),
              ]),
            if (!_full && widget.audio != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('stillwater-audio-settings'),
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
                          FilledButton(
                            key: const Key('stillwater-play-audio'),
                            onPressed:
                                _audioLoaded &&
                                    _audioSettings.hasAudio &&
                                    !_audioStarting
                                ? _startAudio
                                : null,
                            child: Text(
                              t(
                                'Play optional audio',
                                'Reproducir audio opcional',
                                'Tocar áudio opcional',
                                'Lire le son facultatif',
                              ),
                            ),
                          ),
                        if (_audioActive) ...[
                          VisualAudioVolumeButton(access: widget.audio!, settings: _audioSettings, scene: VisualAudioScene.stillwater, canInteract: () => _canUseChrome, onSaved: (value) { if (mounted) setState(() => _audioSettings = value); }),
                          FilledButton(
                            key: const Key('stillwater-audio-pause-resume'),
                            onPressed: _toggleAudio,
                            child: Text(
                              _audioState == PlaybackState.playing
                                  ? t(
                                      'Pause audio',
                                      'Pausar audio',
                                      'Pausar áudio',
                                      'Mettre le son en pause',
                                    )
                                  : t(
                                      'Resume audio',
                                      'Reanudar audio',
                                      'Retomar áudio',
                                      'Reprendre le son',
                                    ),
                            ),
                          ),
                          OutlinedButton(
                            key: const Key('stillwater-stop-audio'),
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
                    if (_audioActive) ...[
                      VisualAudioPositionSlider(
                        sliderKey: const Key('stillwater-audio-position'),
                        position: _audioPosition,
                        duration: _audioDuration,
                        onSeek: _seekAudio,
                      ),
                      Text(
                        '${_audioPosition.toStringAsFixed(1)} / ${_audioDuration.toStringAsFixed(0)} s',
                      ),
                    ],
                    if (_audioStarting) const LinearProgressIndicator(),
                    if (_audioError)
                      Text(
                        t(
                          'Could not play the selected audio. Check your files and output.',
                          'No se pudo reproducir el audio. Comprueba archivos y salida.',
                          'Não foi possível tocar o áudio. Verifique os arquivos e a saída.',
                          'Impossible de lire le son. Vérifiez les fichiers et la sortie.',
                        ),
                      ),
                  ],
                ),
              ),
      ],
    );
    final visual = _failed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          t(
                            '3D unavailable on this device. The lightweight visual practice remains available.',
                            '3D no disponible. La práctica visual sencilla sigue disponible.',
                            '3D indisponível. A prática visual simples continua disponível.',
                            '3D indisponible. La pratique visuelle simple reste disponible.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _openLightweight,
                          child: Text(
                            t(
                              'Lightweight views',
                              'Vistas sencillas',
                              'Vistas simples',
                              'Vues simples',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Stack(
                  children: [
                    GuidedTvRemoteSurface(
                      controller: _tvRemote,
                      ready: _ready,
                      enabled: Platform.isAndroid,
                      child: GuidedNativeViewport(
                        viewType: _view,
                        creationParams: {'locale': base.language},
                        onCreated: _created,
                        onUnavailable: () { if (mounted) setState(() => _failed = true); },
                      ),
                    ),
                    if (_hidden)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            t(
                              'Imagery is hidden. Audio and practice choices remain independent.',
                              'Imágenes ocultas. El audio y las opciones de práctica son independientes.',
                              'Imagens ocultas. O áudio e as escolhas da prática são independentes.',
                              'Images masquées. Le son et les choix de pratique restent indépendants.',
                            ),
                          ),
                        ),
                      ),
                    if (!_ready)
                      const IgnorePointer(
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                );
    final guideControls = _failed ? const SizedBox.shrink() :
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (_full ? .37 : .48)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_full && _saved)
                      Text(
                        t(
                          'Appearance saved',
                          'Apariencia guardada',
                          'Aparência salva',
                          'Apparence enregistrée',
                        ),
                      ),
                    if (!_full && _saveFailed)
                      Text(
                        t(
                          'Appearance was not saved',
                          'No se guardó la apariencia',
                          'A aparência não foi salva',
                          'Apparence non enregistrée',
                        ),
                      ),
                    if (_guided)
                      AnimatedBuilder(
                        animation: _guideRevision,
                        builder: (context, _) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!_full)
                              Text(
                                '${stillwaterGuideName(context, _guide)} · ${pacingCopy(context, 'Self-paced', 'A tu ritmo', 'No seu ritmo', 'À votre rythme', '自主节奏')}',
                                textAlign: TextAlign.center,
                              ),
                            if (!_full)
                              Text(
                                stillwaterPracticePhase(context, _guide, _playback.positionMs),
                                key: const Key('stillwater-current-phase'),
                                textAlign: TextAlign.center,
                              ),
                            Slider(
                              key: const Key('stillwater-guide-position'),
                              min: 0,
                              max: _pacing.seconds.toDouble(),
                              value: (_playback.positionMs / _playback.track.durationMs * _pacing.seconds).clamp(0, _pacing.seconds).toDouble(),
                              onChanged: _usingAudioClock ? null : _seek,
                              label:
                                  practiceClock(_playback.positionMs / _playback.track.durationMs * _pacing.seconds),
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton(
                                  key: const Key('stillwater-guide-play'),
                                  onPressed: _hidden || !_pacingLoaded ? null : _play,
                                  child: Text(
                                    (_usingAudioClock
                                            ? _audioState ==
                                                  PlaybackState.playing
                                            : _running)
                                        ? (_usingAudioClock
                                            ? pacingCopy(context, 'Pause audio and visuals', 'Pausar audio y visuales', 'Pausar áudio e visuais', 'Mettre en pause son et visuels', '暂停音频和画面')
                                            : pacingCopy(context, 'Pause visuals', 'Pausar visuales', 'Pausar visuais', 'Pause visuelle', '暂停画面'))
                                        : (_usingAudioClock
                                            ? pacingCopy(context, 'Resume audio and visuals', 'Reanudar audio y visuales', 'Retomar áudio e visuais', 'Reprendre son et visuels', '继续音频和画面')
                                            : pacingCopy(context, 'Play visuals', 'Iniciar visuales', 'Iniciar visuais', 'Lancer les visuels', '播放画面')),
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: _reset,
                                  child: Text(
                                    t(
                                      'Reset',
                                      'Restablecer',
                                      'Redefinir',
                                      'Réinitialiser',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!_full && widget.audio != null)
                              SwitchListTile(
                                key: const Key('stillwater-follow-audio-clock'),
                                contentPadding: EdgeInsets.zero,
                                title: Text(pacingCopy(context, 'Follow optional audio playback clock', 'Seguir reloj de audio opcional', 'Seguir relógio do áudio opcional', 'Suivre l’horloge audio facultative', '跟随可选音频播放时钟')),
                                subtitle: Text(pacingCopy(context, 'Shared elapsed time only, not recording cue sync.', 'Solo tiempo transcurrido compartido, no sincronización de señales.', 'Apenas tempo decorrido compartilhado, não sincronização de sinais.', 'Temps écoulé commun uniquement, pas de synchronisation des repères.', '仅共享已播放时间，不同步录音提示。')),
                                value: _followAudioClock,
                                onChanged: _setFollowAudioClock,
                              ),
                            if (!_full) Text(
                              pacingCopy(
                                context,
                                _usingAudioClock
                                    ? 'Original visual example follows the chosen practice cycle on the audio session clock. It is not timestamp-matched to a recording; audio continues independently.'
                                    : 'Self-paced visual cycle. Choose Audio settings and Play optional audio to listen too; no recording sync is available.',
                                _usingAudioClock
                                    ? 'El ejemplo visual sigue el ciclo elegido según el reloj del audio. No está sincronizado con una grabación; el audio continúa de forma independiente.'
                                    : 'Ciclo visual a tu ritmo. Selecciona Ajustes de audio y Reproducir audio opcional para escuchar; no hay sincronización con grabaciones.',
                                _usingAudioClock
                                    ? 'O exemplo visual segue o ciclo escolhido pelo relógio do áudio. Não está sincronizado com uma gravação; o áudio continua independentemente.'
                                    : 'Ciclo visual no seu ritmo. Escolha Ajustes de áudio e Tocar áudio opcional para ouvir; sem sincronização com gravações.',
                                _usingAudioClock
                                    ? 'L’exemple visuel suit le cycle choisi selon l’horloge audio. Il ne correspond pas aux repères d’un enregistrement ; le son continue indépendamment.'
                                    : 'Cycle visuel à votre rythme. Choisissez Réglages audio puis Lire le son facultatif pour écouter ; pas de synchronisation avec un enregistrement.',
                                _usingAudioClock
                                    ? '原始视觉示例跟随音频播放时钟上的自选练习循环。它不匹配录音提示时间；音频独立继续。'
                                    : '自主节奏视觉循环。选择音频设置并播放可选音频即可同时聆听；不支持录音同步。',
                              ),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    if (!_full) OutlinedButton.icon(
                      key: const Key('stillwater-guide-toggle'),
                      onPressed: _ready && !_hidden ? (_guided ? _toggleGuide : _chooseGuide) : null,
                      icon: const Icon(Icons.timeline),
                      label: Text(
                        _guided
                            ? t(
                                'Return to manual viewer',
                                'Volver al visor manual',
                                'Voltar à visualização manual',
                                'Revenir à la vue manuelle',
                              )
                            : pacingCopy(
                                context,
                                'Choose guided visual practice',
                                'Elegir práctica visual guiada',
                                'Escolher prática visual guiada',
                                'Choisir une pratique visuelle guidée',
                                '选择引导视觉练习',
                              ),
                      ),
                    ),
                    if (_guided && !_full)
                      OutlinedButton(
                        key: const Key('stillwater-change-practice'),
                        onPressed: _chooseGuide,
                        child: Text(stillwaterGuideName(context, _guide)),
                      ),
                    if (_guided && !_full)
                      PracticePacingButton(pacing: _pacing, onPressed: _pacingLoaded && !_usingAudioClock && !_audioStarting ? _editPacing : null),
                  ],
                  ),
                ),
              );
    void leaveFullscreen() {
      setState(() => _full = false);
      unawaited(_send('presentationFullscreen', false));
    }
    return PopScope(
      canPop: !_full,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _full && !_tvRemote.active && !_tvRemote.entering) leaveFullscreen();
      },
      child: PracticeFullscreenChrome(
        fullscreen: _full,
        actionGate: _chromeActionGate,
        builder: (context, controlsVisible) => Scaffold(
          body: SafeArea(
            top: !_full, bottom: !_full, left: !_full, right: !_full,
            child: CustomMultiChildLayout(
              delegate: _PracticeLayout(fullscreen: _full),
              children: [
                LayoutId(id: _PracticeSlot.visual, child: visual),
                LayoutId(id: _PracticeSlot.top, child: PracticeChromeVisibility(
                  visible: controlsVisible,
                  child: PracticeOverlayInsets(fullscreen: _full, bottom: false,
                    child: Material(
                    color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: _full ? .88 : 1),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(height: header.preferredSize.height, child: header),
                      Flexible(child: SingleChildScrollView(child: audioControls)),
                    ]),
                  )),
                )),
                LayoutId(id: _PracticeSlot.bottom, child: PracticeChromeVisibility(
                  visible: controlsVisible,
                  child: PracticeOverlayInsets(fullscreen: _full, top: false,
                    child: Material(
                    color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: _full ? .88 : 1),
                    child: guideControls,
                  )),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _PracticeSlot { visual, top, bottom }

/// Fullscreen chrome overlays the canvas; show/hide never changes its bounds.
class _PracticeLayout extends MultiChildLayoutDelegate {
  _PracticeLayout({required this.fullscreen});
  final bool fullscreen;

  @override
  void performLayout(Size size) {
    // Bound both regions so landscape and large text cannot remove the canvas.
    final top = layoutChild(_PracticeSlot.top,
      BoxConstraints(maxWidth: size.width, minWidth: size.width, maxHeight: size.height * .48));
    final bottom = layoutChild(_PracticeSlot.bottom,
      BoxConstraints(maxWidth: size.width, minWidth: size.width, maxHeight: size.height * .45));
    final visualHeight = fullscreen ? size.height :
        (size.height - top.height - bottom.height).clamp(0.0, size.height).toDouble();
    layoutChild(_PracticeSlot.visual, BoxConstraints.tight(Size(size.width, visualHeight)));
    positionChild(_PracticeSlot.visual, Offset(0, fullscreen ? 0 : top.height));
    positionChild(_PracticeSlot.top, Offset.zero);
    positionChild(_PracticeSlot.bottom, Offset(0, size.height - bottom.height));
  }

  @override
  bool shouldRelayout(covariant _PracticeLayout oldDelegate) => fullscreen != oldDelegate.fullscreen;
}
