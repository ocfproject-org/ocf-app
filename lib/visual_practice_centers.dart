// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'portable_store_access.dart';
import 'visual_practice_labs.dart';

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
  white(Color(0xfff3f1ff));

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
    this.color = CenterColor.neutral,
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
      'color_rgb': color.color == null
          ? null
          : [color.color!.r, color.color!.g, color.color!.b],
      'opacity': 1.0,
      'roughness': .5,
      'texture_strength': texture == CenterTexture.smooth ? 0.0 : .5,
    },
  };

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
    Map<SymbolicCenter, CenterAppearance> appearances = const {},
  }) : appearances = Map.unmodifiable({
         for (final c in SymbolicCenter.values)
           c: appearances[c] ?? const CenterAppearance(),
       });

  final CenterSequenceMode mode;
  final SymbolicCenter individual;
  final CenterRepresentation representation;
  final bool motion;
  final Map<SymbolicCenter, CenterAppearance> appearances;

  List<SymbolicCenter> get sequence => mode == CenterSequenceMode.individual
      ? [individual]
      : SymbolicCenter.values;

  CenterPreferences copyWith({
    CenterSequenceMode? mode,
    SymbolicCenter? individual,
    CenterRepresentation? representation,
    bool? motion,
    SymbolicCenter? center,
    CenterAppearance? appearance,
  }) {
    assert((center == null) == (appearance == null));
    return CenterPreferences(
      mode: mode ?? this.mode,
      individual: individual ?? this.individual,
      representation: representation ?? this.representation,
      motion: motion ?? this.motion,
      appearances: {
        ...appearances,
        if (center != null && appearance != null) center: appearance,
      },
    );
  }

  Map<String, Object?> toJson() => {
    'schema': 1,
    'mode': mode.name,
    'individual': individual.id,
    'representation': representation.name,
    'motion': motion,
    'centers': {
      for (final c in SymbolicCenter.values) c.id: appearances[c]!.toJson(c),
    },
  };

  static CenterPreferences decode(String text) {
    try {
      final data = jsonDecode(text) as Map<String, dynamic>;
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
      return jsonEncode(data) == jsonEncode(candidate.toJson())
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
  File get _file => File('${root.path}/visual-centers-labs-v1.json');

  Future<CenterPreferences> load() => PortableStoreAccess.read(root, () async {
    if (await FileSystemEntity.type(_file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await _file.length() > 8192) {
      return CenterPreferences();
    }
    return CenterPreferences.decode(await _file.readAsString());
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
    'All seven (manual steps)',
    'Los siete (pasos manuales)',
    'Os sete (etapas manuais)',
    'Les sept (étapes manuelles)',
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
    'Start or pause the current view. Use Previous and Next to change centers at your own pace; no automatic timing. Reset returns to the first center without changing appearances.',
    'Inicia o pausa la vista actual. Usa Anterior y Siguiente para cambiar de centro a tu ritmo, sin tiempo automático. Reiniciar vuelve al primer centro sin cambiar las apariencias.',
    'Inicie ou pause a vista atual. Use Anterior e Próximo para mudar de centro no seu ritmo, sem tempo automático. Reiniciar volta ao primeiro centro sem mudar as aparências.',
    'Démarrez ou mettez en pause la vue actuelle. Utilisez Précédent et Suivant à votre rythme, sans minutage automatique. Réinitialiser revient au premier centre sans changer les apparences.',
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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  CenterPreferences _prefs = CenterPreferences();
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

  void _syncClock() {
    if (_running && _canAnimate) {
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.of(context).disableAnimations;
    if (still != _systemStill) {
      _systemStill = still;
      // Do not resume movement without another explicit Start after a system
      // reduced-motion change; retain the exact current frame.
      _running = false;
      _syncClock();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      if (mounted) setState(() => _running = false);
      _syncClock();
    }
  }

  void _toggle() {
    setState(() {
      _started = true;
      _running = !_running;
    });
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
  }

  void _step(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _prefs.sequence.length) return;
    setState(() => _index = next);
    // The new center uses its own saved appearance; the optional visual
    // clock is independent of its logical identity. No timer advances it.
  }

  void _select(CenterPreferences p, {bool reset = false}) {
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
    if (reset) _clock.value = 0;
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
    _clock.dispose();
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
    return Scaffold(
      appBar: AppBar(
        title: Text(c.title),
        actions: [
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
                          onPressed: _foreground ? _toggle : null,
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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    if (_prefs.representation == CenterRepresentation.none)
                      Text(c.noImage, key: const Key('center-no-image'))
                    else
                      Semantics(
                        image: true,
                        label: '$name — ${c.centerReference(_center)}',
                        child: SizedBox(
                          height: (constraints.maxHeight * .42).clamp(
                            100.0,
                            260.0,
                          ),
                          child: RepaintBoundary(
                            key: const Key('center-render-boundary'),
                            child: CustomPaint(
                              key: const Key('center-canvas'),
                              painter: CenterPainter(
                                center: _center,
                                appearance: appearance,
                                representation: _prefs.representation,
                                clock: _clock,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Text(
                      '$name — ${c.centerReference(_center)}',
                      key: const Key('center-reference'),
                    ),
                    const SizedBox(height: 8),
                    Text(c.stepHelp),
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
                ),
              ),
            ),
    );
  }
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

/// Silent, deterministic illustration. Only the selected center gently drifts
/// in size (±3%, 12 s cycle), never pulses opacity or advances automatically.
class CenterPainter extends CustomPainter {
  CenterPainter({
    required this.center,
    required this.appearance,
    required this.representation,
    required this.clock,
  }) : super(repaint: clock);
  final SymbolicCenter center;
  final CenterAppearance appearance;
  final CenterRepresentation representation;
  final Animation<double> clock;
  double get scale => 1 + .03 * math.sin(clock.value * math.pi * 2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      Paint()..color = const Color(0xff131e30),
    );
    final h = size.height;
    final w = size.width;
    final span = h * .75;
    final x = w / 2;
    final top = h * .12;
    Offset anchor(SymbolicCenter c) => Offset(x, top + (1 - c.z) * span / 2);
    if (representation == CenterRepresentation.illustrated) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = math.max(2, span * .018)
        ..color = const Color(0xff9fb3c8).withValues(alpha: .62);
      final shoulder = anchor(SymbolicCenter.throat).dy + span * .09;
      final waist = anchor(SymbolicCenter.sacral).dy;
      final sides = span * .20;
      final head = span * .105;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, top + head),
          width: head * 1.55,
          height: head * 2,
        ),
        p,
      );
      final path = Path()
        ..moveTo(x, anchor(SymbolicCenter.throat).dy)
        ..lineTo(x - sides, shoulder)
        ..quadraticBezierTo(
          x - sides * 1.1,
          waist,
          x - sides * .6,
          waist + span * .12,
        )
        ..quadraticBezierTo(x - sides * 1.8, top + span, x, top + span)
        ..quadraticBezierTo(
          x + sides * 1.8,
          top + span,
          x + sides * .6,
          waist + span * .12,
        )
        ..quadraticBezierTo(x + sides * 1.1, waist, x + sides, shoulder)
        ..lineTo(x, anchor(SymbolicCenter.throat).dy);
      canvas.drawPath(path, p);
      for (final c in SymbolicCenter.values) {
        if (c == center) continue;
        canvas.drawCircle(
          anchor(c),
          math.max(2, span * .013),
          Paint()..color = const Color(0xff8fa2b7).withValues(alpha: .45),
        );
      }
    }
    final pos = representation == CenterRepresentation.abstract
        ? Offset(x, h * .5)
        : anchor(center);
    final unit = math.min(h, w);
    final r =
        unit *
        (representation == CenterRepresentation.abstract ? .21 : .049) *
        scale;
    final color = appearance.color.color ?? const Color(0xffbbcee3);
    final halo = switch (appearance.material) {
      CenterMaterial.neutral => 1.6,
      CenterMaterial.translucent => 1.9,
      CenterMaterial.softLight => 2.4,
    };
    final outer = r * halo;
    canvas.drawCircle(
      pos,
      outer,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .31), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: pos, radius: outer)),
    );
    canvas.drawCircle(
      pos,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .96), color.withValues(alpha: .50)],
        ).createShader(Rect.fromCircle(center: pos, radius: r)),
    );
    final line = Paint()
      ..color = color.withValues(alpha: .38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, r * .065);
    if (appearance.texture == CenterTexture.softFlow) {
      for (var i = 1; i <= 3; i++) {
        canvas.drawOval(
          Rect.fromCenter(center: pos, width: r * 2 * i / 3, height: r * i / 3),
          line,
        );
      }
    } else if (appearance.texture == CenterTexture.subtleRays) {
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(pos + d * r * .65, pos + d * r * 1.45, line);
      }
    }
  }

  @override
  bool shouldRepaint(CenterPainter old) =>
      old.center != center ||
      old.appearance != appearance ||
      old.representation != representation ||
      old.clock != clock;
}
