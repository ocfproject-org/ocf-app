// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lightweight_art.dart';
import 'portable_store_access.dart';
import 'visual_practice_labs.dart';
import 'visual_guided_pacing.dart';
import 'paths_foreground.dart';
import 'practice_fullscreen_chrome.dart';
import 'visual_energy_scene.dart';
import 'visual_energy_scene_settings.dart';
import 'visual_scene_cues.dart';

/// Conceptual anchors from Visual Engine f8338c2; not anatomical locations.
enum SymbolicCenter {
  root('chakra-root', -.60),
  sacral('chakra-sacral', -.36),
  solarPlexus('chakra-solar-plexus', -.08),
  heart('chakra-heart', .22),
  throat('chakra-throat', .48),
  thirdEye('chakra-third-eye', .78),
  crown('chakra-crown', 1);

  const SymbolicCenter(this.id, this.z);
  final String id;
  final double z;
}

enum CenterColor {
  neutral(null),
  red(Color(0xffee9299)),
  orange(Color(0xffffb48c)),
  yellow(Color(0xffffdc9b)),
  green(Color(0xff97dbb7)),
  blue(Color(0xff92c8f2)),
  indigo(Color(0xffaca5f6)),
  violet(Color(0xffd4a8e9)),
  white(Color(0xfff3f1ff)),
  traditional(null);

  const CenterColor(this.color);
  final Color? color;
}

enum CenterMaterial {
  neutral('neutral'),
  translucent('translucent'),
  softLight('soft-light');

  const CenterMaterial(this.wire);
  final String wire;
}

enum CenterTexture {
  smooth('smooth'),
  softFlow('soft-flow'),
  subtleRays('subtle-rays');

  const CenterTexture(this.wire);
  final String wire;
}

enum CenterRepresentation { illustrated, abstract, none }

enum CenterSequenceMode { individual, progressive }

class CenterAppearance {
  const CenterAppearance({
    this.color = CenterColor.traditional,
    this.material = CenterMaterial.neutral,
    this.texture = CenterTexture.smooth,
  });
  final CenterColor color;
  final CenterMaterial material;
  final CenterTexture texture;

  CenterAppearance copyWith({
    CenterColor? color,
    CenterMaterial? material,
    CenterTexture? texture,
  }) => CenterAppearance(
    color: color ?? this.color,
    material: material ?? this.material,
    texture: texture ?? this.texture,
  );

  /// Only this subset interoperates conceptually with the engine appearance
  /// contract. Practice display and timing are local UI choices.
  Map<String, Object?> selection(SymbolicCenter center) => {
    'schema_version': 1,
    'object_id': center.id,
    'appearance': {
      'kind': 'energy',
      'style': 'abstract-field',
      'material': material.wire,
      'texture': texture.wire,
      'color_rgb': color == CenterColor.neutral
          ? null
          : [
              visualColor(center).r,
              visualColor(center).g,
              visualColor(center).b,
            ],
      'opacity': 1.0,
      'roughness': .5,
      'texture_strength': texture == CenterTexture.smooth ? 0.0 : .5,
    },
  };

  Color visualColor(SymbolicCenter center) => color == CenterColor.traditional
      ? chakraSpectrum[center.index]
      : color.color ?? const Color(0xffbbcee3);

  Map<String, Object?> toJson(SymbolicCenter center) => {
    'color': color.name,
    'material': material.name,
    'texture': texture.name,
    'selection': selection(center),
  };
}

class CenterPreferences {
  CenterPreferences({
    this.mode = CenterSequenceMode.individual,
    this.individual = SymbolicCenter.root,
    this.representation = CenterRepresentation.illustrated,
    this.motion = false,
    this.scene = const EnergySceneSettings(),
    Map<SymbolicCenter, CenterAppearance> appearances = const {},
  }) : appearances = Map.unmodifiable({
         for (final c in SymbolicCenter.values)
           c: appearances[c] ?? const CenterAppearance(),
       });

  final CenterSequenceMode mode;
  final SymbolicCenter individual;
  final CenterRepresentation representation;
  final bool motion;
  final EnergySceneSettings scene;
  final Map<SymbolicCenter, CenterAppearance> appearances;

  List<SymbolicCenter> get sequence => mode == CenterSequenceMode.individual
      ? [individual]
      : SymbolicCenter.values;

  CenterPreferences copyWith({
    CenterSequenceMode? mode,
    SymbolicCenter? individual,
    CenterRepresentation? representation,
    bool? motion,
    EnergySceneSettings? scene,
    SymbolicCenter? center,
    CenterAppearance? appearance,
  }) {
    assert((center == null) == (appearance == null));
    return CenterPreferences(
      mode: mode ?? this.mode,
      individual: individual ?? this.individual,
      representation: representation ?? this.representation,
      motion: motion ?? this.motion,
      scene: scene ?? this.scene,
      appearances: {
        ...appearances,
        if (center != null && appearance != null) center: appearance,
      },
    );
  }

  CenterPreferences traditionalPalette() => CenterPreferences(
    mode: mode,
    individual: individual,
    representation: representation,
    motion: motion,
    scene: scene,
    appearances: {
      for (final c in SymbolicCenter.values)
        c: appearances[c]!.copyWith(color: CenterColor.traditional),
    },
  );

  Map<String, Object?> toJson() => {
    'schema': 2,
    'mode': mode.name,
    'individual': individual.id,
    'representation': representation.name,
    'motion': motion,
    'scene': scene.toJson(),
    'centers': {
      for (final c in SymbolicCenter.values) c.id: appearances[c]!.toJson(c),
    },
  };

  static CenterPreferences decode(String text) {
    try {
      final data = jsonDecode(text) as Map<String, dynamic>;
      final legacy = data['schema'] == 1;
      if (!legacy && data['schema'] != 2) return CenterPreferences();
      final rows = data['centers'] as Map<String, dynamic>;
      final candidate = CenterPreferences(
        mode: CenterSequenceMode.values.byName(data['mode'] as String),
        individual: SymbolicCenter.values.singleWhere(
          (c) => c.id == data['individual'],
        ),
        representation: CenterRepresentation.values.byName(
          data['representation'] as String,
        ),
        motion: data['motion'] as bool,
        scene: legacy
            ? const EnergySceneSettings()
            : EnergySceneSettings.decode(data['scene']),
        appearances: {
          for (final c in SymbolicCenter.values)
            c: CenterAppearance(
              color: CenterColor.values.byName(rows[c.id]['color'] as String),
              material: CenterMaterial.values.byName(
                rows[c.id]['material'] as String,
              ),
              texture: CenterTexture.values.byName(
                rows[c.id]['texture'] as String,
              ),
            ),
        },
      );
      // The bounded local format is not a general importer. Unknown IDs,
      // arbitrary fields, altered anchors or mismatched selection all fail.
      final canonical = candidate.toJson();
      if (legacy &&
          candidate.appearances.values.any(
            (v) => v.color == CenterColor.traditional,
          ))
        return CenterPreferences();
      if (legacy) {
        canonical['schema'] = 1;
        canonical.remove('scene');
      }
      return jsonEncode(data) == jsonEncode(canonical)
          ? candidate
          : CenterPreferences();
    } catch (_) {
      return CenterPreferences();
    }
  }
}

/// Separate app-private appearance preferences; never stores practice phase,
/// personal experiences, recordings, assets or paths.
class LocalCenterPreferences {
  const LocalCenterPreferences(this.root);
  final Directory root;
  File get _file => File('${root.path}/visual-centers-labs-v2.json');
  File get _legacy => File('${root.path}/visual-centers-labs-v1.json');

  Future<CenterPreferences> load() => PortableStoreAccess.read(root, () async {
    final type = await FileSystemEntity.type(_file.path, followLinks: false);
    final selected = type == FileSystemEntityType.notFound ? _legacy : _file;
    if (await FileSystemEntity.type(selected.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await selected.length() > 8192) {
      return CenterPreferences();
    }
    return CenterPreferences.decode(await selected.readAsString());
  });

  Future<void> save(CenterPreferences value) => PortableStoreAccess.write(
    root,
    () async {
      final type = await FileSystemEntity.type(_file.path, followLinks: false);
      if (type != FileSystemEntityType.file &&
          type != FileSystemEntityType.notFound) {
        throw const FileSystemException(
          'Visual center preference destination unavailable',
        );
      }
      final stage = await root.createTemp('.visual-centers-');
      try {
        final f = await File('${stage.path}/settings')
            .writeAsString(jsonEncode(value.toJson()), flush: true);
        await f.rename(_file.path);
      } finally {
        await stage.delete(recursive: true);
      }
    },
  );
}

class CenterCopy {
  const CenterCopy(this.base);
  final VisualPracticeCopy base;
  String t(String en, String es, String pt, String fr) =>
      base.t(en, es, pt, fr);
  String get title => t(
    'Seven chakra centers',
    'Siete centros de chakras',
    'Sete centros de chakras',
    'Sept centres de chakras',
  );
  String get intro => t(
    'Explore one symbolic center or all seven, from root to crown. These are optional visual references, not anatomical locations or claims of effects. No image, felt sensation, or fixed color is required.',
    'Explora un centro simbólico o los siete, desde la raíz hasta la corona. Son referencias visuales opcionales, no lugares anatómicos ni afirmaciones de efectos. No se requiere imagen, sensación ni color fijo.',
    'Explore um centro simbólico ou os sete, da raiz à coroa. São referências visuais opcionais, não locais anatômicos nem afirmações de efeitos. Nenhuma imagem, sensação ou cor fixa é necessária.',
    'Explorez un centre symbolique ou les sept, de la racine à la couronne. Ce sont des repères visuels facultatifs, non des emplacements anatomiques ni des affirmations d’effets. Aucune image, sensation ou couleur fixe n’est requise.',
  );
  String get mode => t(
    'Practice selection',
    'Selección de práctica',
    'Seleção de prática',
    'Sélection de pratique',
  );
  String get individual =>
      t('One center', 'Un centro', 'Um centro', 'Un centre');
  String get all => t(
    'All seven (timed or manual)',
    'Los siete (temporizados o manuales)',
    'Os sete (ritmo ou etapas manuais)',
    'Les sept (minutées ou manuelles)',
  );
  String get chooseCenter => t(
    'Choose a center',
    'Elige un centro',
    'Escolha um centro',
    'Choisissez un centre',
  );
  String get centerAppearance => t(
    'Appearance of this center',
    'Apariencia de este centro',
    'Aparência deste centro',
    'Apparence de ce centre',
  );
  String get material =>
      t('Glow style', 'Estilo de brillo', 'Estilo de brilho', 'Style de lueur');
  String get texture => t('Texture', 'Textura', 'Textura', 'Texture');
  String get representation =>
      t('Representation', 'Representación', 'Representação', 'Représentation');
  String get motion => t(
    'Allow gentle movement',
    'Permitir movimiento suave',
    'Permitir movimento suave',
    'Autoriser un mouvement doux',
  );
  String get previous => t(
    'Previous center',
    'Centro anterior',
    'Centro anterior',
    'Centre précédent',
  );
  String get next =>
      t('Next center', 'Centro siguiente', 'Próximo centro', 'Centre suivant');
  String get start => t('Start', 'Iniciar', 'Iniciar', 'Démarrer');
  String get resume => t('Resume', 'Continuar', 'Continuar', 'Reprendre');
  String get staticActive => t(
    'Static practice — advance when ready',
    'Práctica estática — avanza cuando quieras',
    'Prática estática — avance quando quiser',
    'Pratique statique — avancez à votre rythme',
  );
  String get motionActive => t(
    'Gentle movement — advance when ready',
    'Movimiento suave — avanza cuando quieras',
    'Movimento suave — avance quando quiser',
    'Mouvement doux — avancez à votre rythme',
  );
  String get stepHelp => t(
    'Start or pause the chosen timed cycle. Previous and Next can advance manually; Reset returns to the first center without changing appearances.',
    'Inicia o pausa el ciclo elegido. Anterior y Siguiente permiten avanzar manualmente; Reiniciar vuelve al primer centro sin cambiar las apariencias.',
    'Inicie ou pause o ciclo escolhido. Anterior e Próximo permitem avançar manualmente; Reiniciar volta ao primeiro centro sem mudar as aparências.',
    'Démarrez ou mettez en pause le cycle choisi. Précédent et Suivant permettent d’avancer manuellement ; Réinitialiser revient au premier centre sans changer les apparences.',
  );
  String get noImage => t(
    'No image — use the text or your own sense of the center.',
    'Sin imagen — usa el texto o tu propia percepción del centro.',
    'Sem imagem — use o texto ou sua própria percepção do centro.',
    'Sans image — utilisez le texte ou votre propre perception du centre.',
  );
  String get saveHint => t(
    'Use Save to keep all center appearances.',
    'Usa Guardar para conservar todas las apariencias.',
    'Use Salvar para manter todas as aparências dos centros.',
    'Utilisez Enregistrer pour garder toutes les apparences.',
  );
  String centerName(SymbolicCenter c) => switch (c) {
    SymbolicCenter.root => t('Root', 'Raíz', 'Raiz', 'Racine'),
    SymbolicCenter.sacral => t('Sacral', 'Sacro', 'Sacral', 'Sacré'),
    SymbolicCenter.solarPlexus => t(
      'Solar plexus',
      'Plexo solar',
      'Plexo solar',
      'Plexus solaire',
    ),
    SymbolicCenter.heart => t('Heart', 'Corazón', 'Coração', 'Cœur'),
    SymbolicCenter.throat => t('Throat', 'Garganta', 'Garganta', 'Gorge'),
    SymbolicCenter.thirdEye => t(
      'Third eye',
      'Tercer ojo',
      'Terceiro olho',
      'Troisième œil',
    ),
    SymbolicCenter.crown => t('Crown', 'Corona', 'Coroa', 'Couronne'),
  };
  String centerReference(SymbolicCenter c) => switch (c) {
    SymbolicCenter.root => t(
      'Base of body',
      'Base del cuerpo',
      'Base do corpo',
      'Base du corps',
    ),
    SymbolicCenter.sacral => t(
      'Lower torso',
      'Parte baja del torso',
      'Parte inferior do tronco',
      'Bas du torse',
    ),
    SymbolicCenter.solarPlexus => t(
      'Upper abdomen',
      'Abdomen superior',
      'Parte superior do abdômen',
      'Haut de l’abdomen',
    ),
    SymbolicCenter.heart => t(
      'Center of chest',
      'Centro del pecho',
      'Centro do peito',
      'Centre de la poitrine',
    ),
    SymbolicCenter.throat => t('Throat', 'Garganta', 'Garganta', 'Gorge'),
    SymbolicCenter.thirdEye => t(
      'Brow',
      'Entrecejo',
      'Entre as sobrancelhas',
      'Entre les sourcils',
    ),
    SymbolicCenter.crown => t(
      'Top of head',
      'Parte superior de la cabeza',
      'Topo da cabeça',
      'Sommet de la tête',
    ),
  };
  String colorName(CenterColor c) => switch (c) {
    CenterColor.neutral => t('Neutral', 'Neutro', 'Neutra', 'Neutre'),
    CenterColor.traditional => t(
      'Traditional center color',
      'Color tradicional del centro',
      'Cor tradicional do centro',
      'Couleur traditionnelle du centre',
    ),
    CenterColor.red => t('Red', 'Rojo', 'Vermelha', 'Rouge'),
    CenterColor.orange => t('Orange', 'Naranja', 'Laranja', 'Orange'),
    CenterColor.yellow => t('Yellow', 'Amarillo', 'Amarela', 'Jaune'),
    CenterColor.green => base.colorName(BallColor.green),
    CenterColor.blue => base.colorName(BallColor.blue),
    CenterColor.indigo => t('Indigo', 'Índigo', 'Índigo', 'Indigo'),
    CenterColor.violet => t('Violet', 'Violeta', 'Violeta', 'Violet'),
    CenterColor.white => base.colorName(BallColor.white),
  };
  String materialName(CenterMaterial v) => switch (v) {
    CenterMaterial.neutral => t('Neutral', 'Neutro', 'Neutro', 'Neutre'),
    CenterMaterial.translucent => t(
      'Translucent',
      'Translúcido',
      'Translúcido',
      'Translucide',
    ),
    CenterMaterial.softLight => t(
      'Soft light',
      'Luz suave',
      'Luz suave',
      'Lumière douce',
    ),
  };
  String textureName(CenterTexture v) => switch (v) {
    CenterTexture.smooth => t('Smooth', 'Lisa', 'Lisa', 'Lisse'),
    CenterTexture.softFlow => t(
      'Soft flow',
      'Flujo suave',
      'Fluxo suave',
      'Flux doux',
    ),
    CenterTexture.subtleRays => t(
      'Subtle rays',
      'Rayos sutiles',
      'Raios sutis',
      'Rayons subtils',
    ),
  };
  String representationName(CenterRepresentation v) => switch (v) {
    CenterRepresentation.illustrated => t(
      'Illustrated',
      'Ilustrada',
      'Ilustrada',
      'Illustrée',
    ),
    CenterRepresentation.abstract => t(
      'Abstract',
      'Abstracta',
      'Abstrata',
      'Abstraite',
    ),
    CenterRepresentation.none => base.colorName(BallColor.none),
  };
}

class VisualCentersPage extends StatefulWidget {
  const VisualCentersPage({super.key, required this.store});
  final LocalCenterPreferences store;
  @override
  State<VisualCentersPage> createState() => _VisualCentersPageState();
}

class _VisualCentersPageState extends State<VisualCentersPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  GuidedPracticePacing _pacing = const GuidedPracticePacing();
  late final _pacingStore = GuidedPracticePacingStore(widget.store.root, GuidedPracticeScene.centers);
  late final _cycle = AnimationController(vsync: this, duration: const Duration(minutes: 10), animationBehavior: AnimationBehavior.preserve);
  bool _pacingLoaded = false, _full = false;
  CenterPreferences _prefs = CenterPreferences();
  final _renderer = EnergySceneRenderer();
  int _index = 0;
  bool _loading = true, _saving = false, _saved = false, _error = false;
  bool _started = false,
      _running = false,
      _systemStill = false,
      _foreground = true;
  SymbolicCenter get _center => _prefs.sequence[_index];
  bool get _canAnimate =>
      _prefs.motion &&
      !_systemStill &&
      _foreground &&
      _prefs.representation != CenterRepresentation.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _loadPacing();
    _cycle.addListener(() {
      final next = (_cycle.value * _prefs.sequence.length).floor().clamp(0, _prefs.sequence.length - 1).toInt();
      if (mounted && next != _index) setState(() => _index = next);
    });
    _cycle.addStatusListener((status) {
      if (status != AnimationStatus.completed || !_running || !mounted) return;
      if (_pacing.loop) _cycle.forward(from: 0);
      else { setState(() => _running = false); _syncClock(); }
    });
  }

  Future<void> _load() async {
    try {
      final p = await widget.store.load();
      if (mounted)
        setState(() {
          _prefs = p;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = true;
        });
    }
  }

  Future<void> _loadPacing() async {
    try {
      final p = await _pacingStore.load();
      if (!mounted) return;
      _cycle.duration = Duration(seconds: p.seconds);
      setState(() => _pacing = p);
    } catch (_) {} finally {
      if (mounted) setState(() => _pacingLoaded = true);
    }
  }
  Future<void> _editPacing() async {
    _cycle.stop();
    setState(() => _running = false);
    _syncClock();
    final p = await showPracticePacing(context, _pacing);
    if (p == null || !mounted) return;
    try {
      await _pacingStore.save(p);
      if (!mounted) return;
      setState(() { _pacing = p; _cycle.duration = Duration(seconds: p.seconds); });
    } catch (_) { if (mounted) setState(() => _error = true); }
  }
  void _syncClock() {
    if (_running && _canAnimate) {
      if (!_clock.isAnimating)
        _clock.repeat(
          period: Duration(milliseconds: (12000 / _prefs.scene.speed).round()),
        );
    } else {
      _clock.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    if (still != _systemStill) {
      _systemStill = still;
      // Do not resume movement without another explicit Start after a system
      // reduced-motion change; retain the exact current frame.
      _running = false;
      _cycle.stop();
      _syncClock();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      if (mounted) setState(() => _running = false);
      _cycle.stop();
      _syncClock();
    }
  }

  void _toggle() {
    setState(() {
      _started = true;
      _running = !_running;
    });
    if (_running) _cycle.forward(from: _cycle.isCompleted ? 0 : _cycle.value);
    else _cycle.stop();
    _syncClock();
  }

  void _reset() {
    setState(() {
      _index = 0;
      _started = false;
      _running = false;
    });
    _clock.stop();
    _clock.value = 0;
    _cycle..stop()..value = 0;
  }

  void _step(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _prefs.sequence.length) return;
    setState(() => _index = next);
    final running = _running;
    _cycle.value = next / _prefs.sequence.length;
    if (running) _cycle.forward();
  }

  void _select(CenterPreferences p, {bool reset = false}) {
    if (p.scene.speed != _prefs.scene.speed && _clock.isAnimating)
      _clock.stop();
    setState(() {
      _prefs = p;
      _saved = false;
      _error = false;
      if (reset) {
        _index = 0;
        _started = false;
        _running = false;
      }
      if (!_canAnimate) _running = false;
    });
    _syncClock();
    if (reset) { _clock.value = 0; _cycle..stop()..value = 0; }
    if (!_running) _cycle.stop();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saved = false;
      _error = false;
    });
    try {
      await widget.store.save(_prefs);
      if (mounted) setState(() => _saved = true);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cycle.dispose();
    _clock.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = CenterCopy(base);
    final status = !_started
        ? base.ready
        : !_running
        ? base.paused
        : _canAnimate
        ? c.motionActive
        : c.staticActive;
    final name = c.centerName(_center);
    final appearance = _prefs.appearances[_center]!;
    return PracticeFullscreenScaffold(fullscreen: _full,
      onExitFullscreen: () => setState(() => _full = false),
      appBar: AppBar(
        title: Text(c.title),
        actions: [
          if (!_full) PracticePacingIcon(pacing: _pacing, onPressed: _pacingLoaded ? _editPacing : null),
          IconButton(tooltip: pacingCopy(context, 'Fullscreen / controls', 'Pantalla completa / controles', 'Tela cheia / controles', 'Plein écran / commandes', '全屏 / 控件'), onPressed: () => setState(() => _full = !_full), icon: Icon(_full ? Icons.fullscreen_exit : Icons.fullscreen)),
          IconButton(
            tooltip: base.save,
            onPressed: _loading || _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
          ),
        ],
      ),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Material(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '$name • ${_index + 1}/${_prefs.sequence.length} • $status',
                        key: const Key('center-status'),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_full) AnimatedBuilder(animation: _cycle, builder: (_, _) => Text(practiceClock(_cycle.value * _pacing.seconds) + ' / ' + practiceClock(_pacing.seconds.toDouble()))),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        IconButton(
                          key: const Key('center-previous'),
                          tooltip: c.previous,
                          onPressed: _index == 0 ? null : () => _step(-1),
                          icon: const Icon(Icons.skip_previous),
                        ),
                        FilledButton.icon(
                          key: const Key('center-toggle'),
                          onPressed: _foreground && _pacingLoaded ? _toggle : null,
                          icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                          label: Text(
                            _running
                                ? base.pause
                                : _started
                                ? c.resume
                                : c.start,
                          ),
                        ),
                        IconButton(
                          key: const Key('center-reset'),
                          tooltip: base.reset,
                          onPressed: _reset,
                          icon: const Icon(Icons.restart_alt),
                        ),
                        IconButton(
                          key: const Key('center-next'),
                          tooltip: c.next,
                          onPressed: _index + 1 == _prefs.sequence.length
                              ? null
                              : () => _step(1),
                          icon: const Icon(Icons.skip_next),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) => ListView(
                  padding: _full ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    if (_prefs.representation == CenterRepresentation.none)
                      Text(c.noImage, key: const Key('center-no-image'))
                    else
                      Semantics(
                        image: true,
                        label: '$name — ${c.centerReference(_center)}',
                        child: AdaptiveEnergyView(
                          quality: _prefs.scene.quality,
                          running: _running && _canAnimate,
                          t: base.t,
                          builder: (advanced, failed) => SizedBox(
                            height: _full ? constraints.maxHeight :
                              (constraints.maxHeight * .56).clamp(100.0, 420.0),
                            child: PathsForegroundFrame(
                              root: widget.store.root, slot: 'focus.10', running: _running,
                              fullscreen: _full, position: () => _cycle.value * _pacing.seconds,
                              duration: _pacing.seconds.toDouble(), loop: _pacing.loop,
                            builder: (transparent) => RepaintBoundary(
                              key: const Key('center-render-boundary'),
                              child: CustomPaint(
                                key: const Key('center-canvas'),
                                painter: CenterPainter(
                                  center: _center,
                                  appearance: appearance,
                                  representation: _prefs.representation,
                                  clock: _clock,
                                  renderer: _renderer,
                                  scene: _prefs.scene,
                                  advanced: advanced,
                                  onFailure: failed,
                                  transparentBackground: transparent,
                                  vortices: [
                                    for (final id in SymbolicCenter.values)
                                      EnergyVortex(
                                        index: id.index,
                                        color: _prefs.appearances[id]!
                                            .visualColor(id),
                                        label: c.centerName(id),
                                        active: id == _center,
                                        softness:
                                            _prefs
                                                .appearances[id]!
                                                .material
                                                .index /
                                            2,
                                        twist:
                                            1 +
                                            _prefs
                                                    .appearances[id]!
                                                    .texture
                                                    .index *
                                                .35,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            ),
                          ),
                        ),
                      ),
                    if (!_full) ...[
                    if (_prefs.representation != CenterRepresentation.none)
                      Wrap(
                        key: const Key('center-legend'),
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final id in SymbolicCenter.values)
                            Chip(
                              avatar: CircleAvatar(
                                backgroundColor: _prefs.appearances[id]!
                                    .visualColor(id),
                                radius: 7,
                              ),
                              label: RichText(
                                text: TextSpan(
                                  text: c.centerName(id),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              side: BorderSide(
                                color: id == _center
                                    ? _prefs.appearances[id]!.visualColor(id)
                                    : Colors.transparent,
                              ),
                            ),
                        ],
                      ),
                    if (_prefs.representation != CenterRepresentation.none)
                      TextButton(
                        key: const Key('center-traditional-palette'),
                        onPressed: _saving
                            ? null
                            : () => _select(_prefs.traditionalPalette()),
                        child: Text(
                          base.t(
                            'Use traditional colors for all seven',
                            'Usar los colores tradicionales en los siete',
                            'Usar cores tradicionais nos sete',
                            'Utiliser les couleurs traditionnelles pour les sept',
                          ),
                        ),
                      ),
                    Text(
                      '$name — ${c.centerReference(_center)}',
                      key: const Key('center-reference'),
                    ),
                    AnimatedBuilder(animation: _cycle, builder: (_, _) => Text('${practiceClock(_cycle.value * _pacing.seconds)} / ${practiceClock(_pacing.seconds.toDouble())}')),
                    const SizedBox(height: 8),
                    Text(c.stepHelp),
                    OutlinedButton.icon(
                      key: const Key('open-guided-visual-example'),
                      icon: const Icon(Icons.play_circle_outline),
                      label: Text(
                        base.t(
                          'Try timed visual cues',
                          'Probar señales visuales temporizadas',
                          'Experimentar sinais visuais temporizados',
                          'Essayer les repères visuels minutés',
                        ),
                      ),
                      onPressed: () {
                        if (_running) {
                          setState(() => _running = false);
                          _cycle.stop();
                          _syncClock();
                        }
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => VisualGuidedCueExample(
                              preferences: _prefs.scene,
                              root: widget.store.root,
                            ),
                          ),
                        );
                      },
                    ),
                    ExpansionTile(
                      title: Text(base.about),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(c.intro),
                        ),
                      ],
                    ),
                    _centerChoices<CenterSequenceMode>(
                      c.mode,
                      CenterSequenceMode.values,
                      _prefs.mode,
                      (v) => v == CenterSequenceMode.individual
                          ? c.individual
                          : c.all,
                      _saving
                          ? null
                          : (v) =>
                                _select(_prefs.copyWith(mode: v), reset: true),
                    ),
                    if (_prefs.mode == CenterSequenceMode.individual)
                      _centerChoices<SymbolicCenter>(
                        c.chooseCenter,
                        SymbolicCenter.values,
                        _prefs.individual,
                        c.centerName,
                        _saving
                            ? null
                            : (v) => _select(
                                _prefs.copyWith(individual: v),
                                reset: true,
                              ),
                      ),
                    Text(
                      '${c.centerAppearance}: $name',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    _centerChoices<CenterColor>(
                      base.color,
                      CenterColor.values,
                      appearance.color,
                      c.colorName,
                      _saving
                          ? null
                          : (v) => _select(
                              _prefs.copyWith(
                                center: _center,
                                appearance: appearance.copyWith(color: v),
                              ),
                            ),
                    ),
                    _centerChoices<CenterMaterial>(
                      c.material,
                      CenterMaterial.values,
                      appearance.material,
                      c.materialName,
                      _saving
                          ? null
                          : (v) => _select(
                              _prefs.copyWith(
                                center: _center,
                                appearance: appearance.copyWith(material: v),
                              ),
                            ),
                    ),
                    _centerChoices<CenterTexture>(
                      c.texture,
                      CenterTexture.values,
                      appearance.texture,
                      c.textureName,
                      _saving
                          ? null
                          : (v) => _select(
                              _prefs.copyWith(
                                center: _center,
                                appearance: appearance.copyWith(texture: v),
                              ),
                            ),
                    ),
                    _centerChoices<CenterRepresentation>(
                      c.representation,
                      CenterRepresentation.values,
                      _prefs.representation,
                      c.representationName,
                      _saving
                          ? null
                          : (v) => _select(_prefs.copyWith(representation: v)),
                    ),
                    if (_prefs.representation ==
                        CenterRepresentation.illustrated)
                      EnergySceneControls(
                        settings: _prefs.scene,
                        t: base.t,
                        chakra: true,
                        onChange: _saving
                            ? null
                            : (v) => _select(_prefs.copyWith(scene: v)),
                      ),
                    SwitchListTile(
                      title: Text(c.motion),
                      value: _prefs.motion,
                      onChanged: _saving
                          ? null
                          : (v) => _select(_prefs.copyWith(motion: v)),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _saving
                            ? base.saving
                            : _error
                            ? base.failed
                            : _saved
                            ? base.saved
                            : c.saveHint,
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _saving ? null : _save,
                      child: Text(base.save),
                    ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

/// A real silent preview of the same data-only scene track consumed by the
/// offline frame test. It does not start a guided recording or audio service.
class VisualGuidedCueExample extends StatefulWidget {
  const VisualGuidedCueExample({super.key, required this.preferences, this.root});
  final Directory? root;
  final EnergySceneSettings preferences;
  @override
  State<VisualGuidedCueExample> createState() => _VisualGuidedCueExampleState();
}

class _VisualGuidedCueExampleState extends State<VisualGuidedCueExample>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _playback = VisualCuePlayback(
    VisualCueTrack.decode(sampleVisualCueScript),
  );
  late final _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _playback.track.durationMs),
    animationBehavior: AnimationBehavior.preserve,
  );
  GuidedPracticePacing _pacing = const GuidedPracticePacing();
  GuidedPracticePacingStore? get _pacingStore => widget.root == null ? null : GuidedPracticePacingStore(widget.root!, GuidedPracticeScene.cueExample);
  bool _pacingLoaded = false, _full = false;
  final _renderer = EnergySceneRenderer();
  bool _running = false, _systemStill = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPacing();
    _clock.addListener(_tick);
    _clock.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (_running && _pacing.loop) { _playback.reset(); _clock.forward(from: 0); return; }
        setState(() => _running = false);
        _playback.transport(
          positionMs: _playback.track.durationMs,
          playing: false,
        );
      }
    });
  }

  Future<void> _loadPacing() async {
    try {
      final p = await _pacingStore?.load() ?? const GuidedPracticePacing();
      if (!mounted) return;
      _clock.duration = Duration(seconds: p.seconds);
      setState(() => _pacing = p);
    } catch (_) {} finally { if (mounted) setState(() => _pacingLoaded = true); }
  }
  Future<void> _editPacing() async {
    _pause();
    final p = await showPracticePacing(context, _pacing);
    if (p == null || !mounted) return;
    try {
      await _pacingStore?.save(p);
      if (!mounted) return;
      setState(() { _pacing = p; _clock.duration = Duration(seconds: p.seconds); });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pacingCopy(context, 'Practice pacing was not saved', 'No se guardó el ritmo', 'O ritmo não foi salvo', 'Le rythme n’a pas été enregistré', '未保存练习节奏'))));
    }
  }
  void _tick() => _playback.transport(
    positionMs: (_clock.value * _playback.track.durationMs).round(),
    playing: _running,
  );
  void _pause() {
    _clock.stop();
    _playback.transport(
      positionMs: (_clock.value * _playback.track.durationMs).round(),
      playing: false,
    );
    if (mounted) setState(() => _running = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    if (still != _systemStill) {
      _systemStill = still;
      _playback.reducedMotion = still;
      if (_running) _pause();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _running) _pause();
  }

  void _toggle() {
    if (_running) {
      _pause();
      return;
    }
    if (_clock.isCompleted) {
      _playback.reset();
      _clock.value = 0;
    }
    setState(() => _running = true);
    _clock.forward();
  }

  void _seek(double seconds) {
    final ms = (seconds / _pacing.seconds * _playback.track.durationMs).round();
    _playback.seek(ms);
    _clock.value = ms / _playback.track.durationMs;
    if (_running && !_clock.isCompleted) _clock.forward();
    setState(() {});
  }

  void _reset() {
    _clock.stop();
    _running = false;
    _playback.reset();
    _clock.value = 0;
    setState(() {});
  }

  void _manual(CueCenter center) {
    final prior =
        _playback.frame ?? _playback.track.frameAt(_playback.positionMs);
    _playback.manual(
      VisualCueFrame(
        positionMs: prior.positionMs,
        pose: prior.pose,
        overlay: prior.overlay,
        selected: center,
        strengths: {...prior.strengths, center: 1},
        colors: prior.colors,
        elapsed: {for (final c in CueCenter.values) c: 0},
      ),
    );
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = CenterCopy(base);
    String label(CueCenter center) =>
        c.centerName(SymbolicCenter.values[center.index]);
    final intro = base.t(
      'Silent example of explicit script cues. Play or seek the timeline. Cue positions are independent of the selected sound bed.',
      'Ejemplo silencioso de señales explícitas de guion. Reproduce o desplaza la línea de tiempo. Las posiciones no dependen del sonido de fondo.',
      'Exemplo silencioso de sinais explícitos de roteiro. Reproduza ou avance a linha do tempo. As posições não dependem do som de fundo.',
      'Exemple silencieux de repères explicites de scénario. Lancez ou parcourez la chronologie. Les positions sont indépendantes du fond sonore.',
    );
    final transport = <Widget>[
              AnimatedBuilder(
                animation: _clock,
                builder: (context, _) => Column(
                  children: [
                    Slider(
                      key: const Key('guided-position'),
                      min: 0,
                      max: _pacing.seconds.toDouble(),
                      value: (_playback.positionMs / _playback.track.durationMs * _pacing.seconds).clamp(0, _pacing.seconds).toDouble(),
                      label:
                          practiceClock(_clock.value * _pacing.seconds),
                      onChanged: _seek,
                    ),
                    Text(
                      '${practiceClock(_clock.value * _pacing.seconds)} / ${practiceClock(_pacing.seconds.toDouble())}',
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton(
                    key: const Key('guided-play-pause'),
                    onPressed: _pacingLoaded ? _toggle : null,
                    child: Text(
                      _running
                          ? base.t('Pause', 'Pausa', 'Pausa', 'Pause')
                          : c.start,
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('guided-reset'),
                    onPressed: _reset,
                    child: Text(
                      base.t(
                        'Reset',
                        'Restablecer',
                        'Redefinir',
                        'Réinitialiser',
                      ),
                    ),
                  ),
                ],
              ),
    ];
    return PracticeFullscreenScaffold(fullscreen: _full,
      onExitFullscreen: () => setState(() => _full = false),
      appBar: AppBar(
        actions: [IconButton(tooltip: pacingCopy(context, "Fullscreen / controls", "Pantalla completa / controles", "Tela cheia / controles", "Plein écran / commandes", "全屏 / 控件"), onPressed: () => setState(() => _full = !_full), icon: Icon(_full ? Icons.fullscreen_exit : Icons.fullscreen))],
        title: Text(
          base.t(
            'Timed visual cues',
            'Señales visuales temporizadas',
            'Sinais visuais temporizados',
            'Repères visuels minutés',
          ),
        ),
      ),
      bottomNavigationBar: _full ? SafeArea(top: false,
        child: Material(child: Column(mainAxisSize: MainAxisSize.min, children: transport))) : null,
      body: SafeArea(
        top: !_full, bottom: !_full, left: !_full, right: !_full,
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            padding: _full ? EdgeInsets.zero : const EdgeInsets.all(16),
            children: [
              if (!_full) Text(intro),
              if (!_full) PracticePacingButton(pacing: _pacing, onPressed: _pacingLoaded ? _editPacing : null),
              if (!_full) const SizedBox(height: 8),
              AnimatedBuilder(
                animation: _clock,
                builder: (context, _) {
                  final frame = _playback.frame;
                  if (frame == null)
                    return Text(c.noImage, key: const Key('guided-no-image'));
                  final scene = frame.settings(widget.preferences);
                  return Column(
                    children: [
                      Semantics(
                        image: true,
                        label: label(frame.selected),
                        child: AdaptiveEnergyView(
                          quality: scene.quality,
                          running: _running && !_systemStill,
                          t: base.t,
                          builder: (advanced, failed) => SizedBox(
                            height: _full ? constraints.maxHeight :
                              (constraints.maxHeight * .52).clamp(120.0, 390.0),
                            width: double.infinity,
                            child: widget.root == null ? RepaintBoundary(
                              child: CustomPaint(
                                key: const Key('guided-energy-scene'),
                                painter: _GuidedFramePainter(
                                  _renderer,
                                  scene,
                                  frame.vortices(
                                    label,
                                    reducedMotion: _systemStill,
                                  ),
                                  _playback.fieldPhase,
                                  advanced,
                                  failed,
                                ),
                              ),
                            ) : PathsForegroundFrame(
                              root: widget.root!, slot: 'focus.10', running: _running,
                              fullscreen: _full, position: () => _clock.value * _pacing.seconds,
                              duration: _pacing.seconds.toDouble(), loop: _pacing.loop,
                              builder: (transparent) => RepaintBoundary(
                              child: CustomPaint(
                                key: const Key('guided-energy-scene'),
                                painter: _GuidedFramePainter(
                                  _renderer,
                                  scene,
                                  frame.vortices(
                                    label,
                                    reducedMotion: _systemStill,
                                  ),
                                  _playback.fieldPhase,
                                  advanced,
                                  failed,
                                  transparentBackground: transparent,
                                ),
                              ),
                            ),
                            ),
                          ),
                        ),
                      ),
                      if (!_full) Text(
                        label(frame.selected),
                        key: const Key('guided-active-label'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  );
                },
              ),
              if (!_full) ...transport,
              if (!_full) ...[
              SwitchListTile(
                key: const Key('guided-follow'),
                title: Text(
                  base.t(
                    'Follow script cues',
                    'Seguir señales del guion',
                    'Seguir sinais do roteiro',
                    'Suivre les repères du scénario',
                  ),
                ),
                value: _playback.follow,
                onChanged: (v) {
                  if (v) {
                    setState(() => _playback.follow = true);
                  } else {
                    _manual(
                      (_playback.frame ??
                              _playback.track.frameAt(_playback.positionMs))
                          .selected,
                    );
                  }
                },
              ),
              if (!_playback.follow)
                _centerChoices<CueCenter>(
                  c.chooseCenter,
                  CueCenter.values,
                  (_playback.frame ??
                          _playback.track.frameAt(_playback.positionMs))
                      .selected,
                  label,
                  _manual,
                ),
              SwitchListTile(
                key: const Key('guided-hide'),
                title: Text(
                  base.t(
                    'Hide imagery',
                    'Ocultar imágenes',
                    'Ocultar imagens',
                    'Masquer les images',
                  ),
                ),
                value: _playback.noImage,
                onChanged: (v) => setState(() => _playback.noImage = v),
              ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidedFramePainter extends CustomPainter {
  _GuidedFramePainter(
    this.renderer,
    this.settings,
    this.vortices,
    this.phase,
    this.advanced,
    this.failed, {
    this.transparentBackground = false,
  }) : super(repaint: PracticePlate.watch(settings.pose));
  final EnergySceneRenderer renderer;
  final EnergySceneSettings settings;
  final List<EnergyVortex> vortices;
  final double phase;
  final bool advanced;
  final VoidCallback failed;
  final bool transparentBackground;
  @override
  void paint(Canvas canvas, Size size) {
    if (advanced) {
      try {
        renderer.paint(
          canvas,
          size,
          settings: settings,
          phase: phase,
          field: settings.overlay,
          fieldColor: settings.fieldColor,
          clockwise: settings.clockwise,
          extent: settings.extent,
          vortices: vortices,
          transparentBackground: transparentBackground,
        );
        return;
      } catch (_) {
        failed();
      }
    }
    renderer.paintSimple(
      canvas,
      size,
      settings: settings,
      phase: phase,
      field: settings.overlay,
      fieldColor: settings.fieldColor,
      clockwise: settings.clockwise,
      extent: settings.extent,
      vortices: vortices,
      transparentBackground: transparentBackground,
    );
  }

  @override
  bool shouldRepaint(covariant _GuidedFramePainter old) => true;
}

Widget _centerChoices<T>(
  String heading,
  List<T> values,
  T selected,
  String Function(T) label,
  ValueChanged<T>? onSelect,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(heading),
    Wrap(
      spacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: v == selected,
            onSelected: onSelect == null ? null : (_) => onSelect(v),
          ),
      ],
    ),
    const SizedBox(height: 12),
  ],
);

/// The selected center has a rotating rosette and a gentle ±3% change
/// in size. The clock never changes the selection or its saved appearance.
class CenterPainter extends CustomPainter {
  CenterPainter({
    required this.center,
    required this.appearance,
    required this.representation,
    required this.clock,
    this.renderer,
    this.scene = const EnergySceneSettings(),
    this.advanced = false,
    this.vortices = const [],
    this.onFailure,
    this.transparentBackground = false,
  }) : super(
         repaint: Listenable.merge([
           clock,
           if (representation == CenterRepresentation.illustrated)
             PracticePlate.watch(scene.pose),
         ]),
       );
  final SymbolicCenter center;
  final CenterAppearance appearance;
  final CenterRepresentation representation;
  final Animation<double> clock;
  final EnergySceneRenderer? renderer;
  final EnergySceneSettings scene;
  final bool advanced;
  final List<EnergyVortex> vortices;
  final VoidCallback? onFailure;
  final bool transparentBackground;
  double get scale => 1 + .03 * math.sin(clock.value * math.pi * 2);

  @override
  void paint(Canvas canvas, Size size) {
    if (renderer != null &&
        representation == CenterRepresentation.illustrated) {
      if (advanced) {
        try {
          renderer!.paint(
            canvas,
            size,
            settings: scene,
            phase: clock.value,
            field: scene.overlay,
            fieldColor: scene.fieldColor,
            clockwise: scene.clockwise,
            extent: scene.extent,
            vortices: vortices,
            transparentBackground: transparentBackground,
          );
          return;
        } catch (_) {
          onFailure?.call();
        }
      }
      renderer!.paintSimple(
        canvas,
        size,
        settings: scene,
        phase: clock.value,
        field: scene.overlay,
        fieldColor: scene.fieldColor,
        clockwise: scene.clockwise,
        extent: scene.extent,
        vortices: vortices,
        transparentBackground: transparentBackground,
      );
      return;
    }
    if (representation == CenterRepresentation.illustrated) {
      paintPracticeScene(
        canvas,
        size,
        settings: scene,
        phase: clock.value,
        field: scene.overlay,
        fieldColor: scene.fieldColor,
        clockwise: scene.clockwise,
        extent: scene.extent,
        transparentBackground: transparentBackground,
        vortices: vortices.isNotEmpty
            ? vortices
            : [
                for (final id in SymbolicCenter.values)
                  EnergyVortex(
                    index: id.index,
                    color: id == center
                        ? appearance.visualColor(id)
                        : const Color(0xffbbcee3),
                    label: '',
                    active: id == center,
                    softness: appearance.material.index / 2,
                    twist: 1 + appearance.texture.index * .35,
                  ),
              ],
      );
      return;
    }
    if (size.isEmpty || representation == CenterRepresentation.none) return;
    final color = appearance.visualColor(center);
    canvas.save();
    try {
      canvas.clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      );
      if (!transparentBackground) practiceSky(canvas, size, color);
      practiceJewel(
        canvas,
        size.center(Offset.zero),
        size.shortestSide * .166,
        color,
        1,
        true,
        clock.value,
        appearance.material.index / 2,
        1 + appearance.texture.index * .35,
      );
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(CenterPainter old) =>
      old.transparentBackground != transparentBackground ||
      old.center != center ||
      old.appearance != appearance ||
      old.representation != representation ||
      old.clock != clock ||
      old.advanced != advanced ||
      old.scene != scene ||
      old.vortices != vortices;
}
