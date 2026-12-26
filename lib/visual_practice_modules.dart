// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'portable_store_access.dart';
import 'visual_practice_labs.dart';
import 'visual_practice_centers.dart';

// A bounded Dart adapter for Visual Engine #7, fe7bc644. This is a manually
// operated schematic canvas renderer, not an admitted guided/audio renderer.
enum BoxStyle {
  classicChest,
  simpleBox,
  stoneCoffer;

  String get wire => switch (this) {
    classicChest => 'classic-chest',
    simpleBox => 'simple-box',
    stoneCoffer => 'stone-coffer',
  };
}

enum BoxMaterial { wood, stone, metal, neutral }

enum BoxTexture {
  smooth,
  woodGrain,
  stoneGrain,
  brushed,
  matte;

  String get wire => switch (this) {
    woodGrain => 'wood-grain',
    stoneGrain => 'stone-grain',
    _ => name,
  };
}

enum ModuleColor {
  suggested,
  gold,
  white,
  lilac,
  blue,
  green;

  Color? get color => switch (this) {
    suggested => null,
    gold => const Color(0xffdcaa64),
    white => const Color(0xffedf6ff),
    lilac => const Color(0xffc8a6ff),
    blue => const Color(0xff81cfff),
    green => const Color(0xff8ce1b3),
  };
}

enum Representation { illustrated, abstract, none }

enum BoxStage { ready, opened, placed, closed, away }

/// The same stable logical object is retained for every user-triggered action.
class BoxChoices {
  const BoxChoices({
    this.style = BoxStyle.classicChest,
    this.material = BoxMaterial.wood,
    this.texture = BoxTexture.woodGrain,
    this.color = ModuleColor.suggested,
    this.representation = Representation.illustrated,
    this.motion = true,
  });
  final BoxStyle style;
  final BoxMaterial material;
  final BoxTexture texture;
  final ModuleColor color;
  final Representation representation;
  final bool motion;
  BoxChoices copyWith({
    BoxStyle? style,
    BoxMaterial? material,
    BoxTexture? texture,
    ModuleColor? color,
    Representation? representation,
    bool? motion,
  }) => BoxChoices(
    style: style ?? this.style,
    material: material ?? this.material,
    texture: texture ?? this.texture,
    color: color ?? this.color,
    representation: representation ?? this.representation,
    motion: motion ?? this.motion,
  );
  Map<String, Object?> get selection => _appearance(
    'conversion-box-labs',
    'box',
    style.wire,
    material.name,
    texture.wire,
    color.color,
    opacity: 1,
    roughness: .65,
    textureStrength: .5,
  );
  Map<String, Object?> toJson() => {
    'schema': 1,
    'style': style.name,
    'material': material.name,
    'texture': texture.name,
    'color': color.name,
    'representation': representation.name,
    'motion': motion,
    'selection': selection,
  };
  static BoxChoices decode(String text) {
    try {
      final v = jsonDecode(text) as Map<String, dynamic>;
      final candidate = BoxChoices(
        style: BoxStyle.values.byName(v['style'] as String),
        material: BoxMaterial.values.byName(v['material'] as String),
        texture: BoxTexture.values.byName(v['texture'] as String),
        color: ModuleColor.values.byName(v['color'] as String),
        representation: Representation.values.byName(
          v['representation'] as String,
        ),
        motion: v['motion'] as bool,
      );
      return jsonEncode(v) == jsonEncode(candidate.toJson())
          ? candidate
          : const BoxChoices();
    } catch (_) {
      return const BoxChoices();
    }
  }

  Color get surface =>
      color.color ??
      switch (material) {
        BoxMaterial.wood => const Color(0xff996d49),
        BoxMaterial.stone => const Color(0xff89959b),
        BoxMaterial.metal => const Color(0xff829ba9),
        BoxMaterial.neutral => const Color(0xffa09182),
      };
}

Map<String, Object?> _appearance(
  String id,
  String kind,
  String style,
  String material,
  String texture,
  Color? color, {
  required double opacity,
  required double roughness,
  required double textureStrength,
}) => {
  'schema_version': 1,
  'object_id': id,
  'appearance': {
    'kind': kind,
    'style': style,
    'material': material,
    'texture': texture,
    'color_rgb': color == null ? null : [color.r, color.g, color.b],
    'opacity': opacity,
    'roughness': roughness,
    'texture_strength': textureStrength,
  },
};

enum RebalPurpose { neutral, protection, healing }

enum RebalDirection {
  rightToLeft,
  leftToRight;

  String get wire => this == rightToLeft ? 'right-to-left' : 'left-to-right';
}

enum RebalSize {
  close,
  open,
  spacious;

  double get extent => switch (this) {
    close => 1,
    open => 1.4,
    spacious => 2,
  };
}

class RebalChoices {
  const RebalChoices({
    this.purpose = RebalPurpose.neutral,
    this.direction = RebalDirection.rightToLeft,
    this.color = ModuleColor.suggested,
    this.size = RebalSize.close,
    this.representation = Representation.illustrated,
    this.motion = true,
  });
  final RebalPurpose purpose;
  final RebalDirection direction;
  final ModuleColor color;
  final RebalSize size;
  final Representation representation;
  final bool motion;
  RebalChoices copyWith({
    RebalPurpose? purpose,
    RebalDirection? direction,
    ModuleColor? color,
    RebalSize? size,
    Representation? representation,
    bool? motion,
  }) => RebalChoices(
    purpose: purpose ?? this.purpose,
    direction: direction ?? this.direction,
    color: color ?? this.color,
    size: size ?? this.size,
    representation: representation ?? this.representation,
    motion: motion ?? this.motion,
  );
  Color get visualColor =>
      color.color ??
      switch (purpose) {
        RebalPurpose.neutral => const Color(0xff8ddfd1),
        RebalPurpose.protection => const Color(0xffffffff),
        RebalPurpose.healing => const Color.from(
          alpha: 1,
          red: .55,
          green: .22,
          blue: .85,
        ),
      };
  Map<String, Object?> get selection => _appearance(
    'rebal-labs',
    'energy',
    'abstract-field',
    'translucent',
    'smooth',
    color.color,
    opacity: .65,
    roughness: .5,
    textureStrength: 0,
  );
  Map<String, Object?> toJson() => {
    'schema': 1,
    'purpose': purpose.name,
    'direction': direction.wire,
    'color': color.name,
    'size': size.name,
    'representation': representation.name,
    'motion': motion,
    'selection': selection,
  };
  static RebalChoices decode(String text) {
    try {
      final v = jsonDecode(text) as Map<String, dynamic>;
      final candidate = RebalChoices(
        purpose: RebalPurpose.values.byName(v['purpose'] as String),
        direction: RebalDirection.values.singleWhere(
          (d) => d.wire == v['direction'],
        ),
        color: ModuleColor.values.byName(v['color'] as String),
        size: RebalSize.values.byName(v['size'] as String),
        representation: Representation.values.byName(
          v['representation'] as String,
        ),
        motion: v['motion'] as bool,
      );
      return jsonEncode(v) == jsonEncode(candidate.toJson())
          ? candidate
          : const RebalChoices();
    } catch (_) {
      return const RebalChoices();
    }
  }
}

/// Exact source #7 normalized path, shown from a front external viewpoint.
/// X viewer-right, Y toward viewer, Z up. The source clock is illustrative,
/// not an authored narration anchor. Both directions descend outside then
/// return through feet and up the center; lateral direction never reverses time.
({double x, double y, double z, String segment}) rebalPath(
  double progress,
  RebalChoices choices,
) {
  if (!progress.isFinite || progress < 0 || progress > 1)
    throw ArgumentError.value(progress);
  final extent = choices.size.extent, height = extent * 1.15;
  final sign = choices.direction == RebalDirection.rightToLeft ? -1.0 : 1.0;
  double radial, z, angle;
  String segment;
  if (progress < .15) {
    final t = progress / .15;
    radial = .65 * extent * t;
    z = 1 + (height - 1) * t;
    angle = 0;
    segment = 'crown-out';
  } else if (progress < .75) {
    final t = (progress - .15) / .6;
    radial = extent * (.65 + .35 * math.sin(math.pi * t));
    z = height * (1 - 2 * t);
    angle = sign * 2 * math.pi * t;
    segment = 'outside-down';
  } else if (progress < .9) {
    final t = (progress - .75) / .15;
    radial = .65 * extent * (1 - t);
    z = -height + (height - 1) * t;
    angle = sign * 2 * math.pi;
    segment = 'feet-return';
  } else {
    final t = (progress - .9) / .1;
    radial = 0;
    z = -1 + 2 * t;
    angle = 0;
    segment = 'inner-return';
  }
  if (progress == 0 || progress == 1) z = 1;
  return (
    x: radial * math.sin(angle),
    y: radial * math.cos(angle),
    z: z,
    segment: segment,
  );
}

/// Separate bounded preferences with no arbitrary filename or paths, no
/// concern content or playback phase saved. Existing Energy Ball v1 untouched.
class LocalModulePreferences {
  const LocalModulePreferences(this.root);
  final Directory root;
  File _file(bool box) => File(
    '${root.path}/${box ? 'visual-box-labs-v1.json' : 'visual-rebal-labs-v1.json'}',
  );
  Future<String> _read(bool box) => PortableStoreAccess.read(root, () async {
    final f = _file(box);
    if (await FileSystemEntity.type(f.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await f.length() > 4096)
      return '';
    return f.readAsString();
  });
  Future<BoxChoices> loadBox() async => BoxChoices.decode(await _read(true));
  Future<RebalChoices> loadRebal() async =>
      RebalChoices.decode(await _read(false));
  Future<void> saveBox(BoxChoices v) => _save(true, v.toJson());
  Future<void> saveRebal(RebalChoices v) => _save(false, v.toJson());
  Future<void> _save(bool box, Map<String, Object?> preferences) =>
      PortableStoreAccess.write(root, () async {
        final f = _file(box);
        final type = await FileSystemEntity.type(f.path, followLinks: false);
        if (type != FileSystemEntityType.notFound &&
            type != FileSystemEntityType.file)
          throw const FileSystemException(
            'Visual module preference destination unavailable',
          );
        final stage = await root.createTemp('.visual-module-');
        try {
          final file = await File('${stage.path}/settings')
              .writeAsString(jsonEncode(preferences), flush: true);
          await file.rename(f.path);
        } finally {
          await stage.delete(recursive: true);
        }
      });
}

class _ModuleCopy {
  const _ModuleCopy(this.base);
  final VisualPracticeCopy base;
  String t(String en, String es, String pt, String fr) =>
      base.t(en, es, pt, fr);
  String get box => t(
    'Energy Conversion Box',
    'Caja de conversión de energía',
    'Caixa de conversão de energia',
    'Boîte de conversion d’énergie',
  );
  String get rebal => t(
    'REBAL circulation',
    'Circulación REBAL',
    'Circulação REBAL',
    'Circulation REBAL',
  );
  String get choose => t(
    'Choose an interactive visual study. These examples are silent, symbolic and optional.',
    'Elige un estudio visual interactivo. Estos ejemplos son silenciosos, simbólicos y opcionales.',
    'Escolha um estudo visual interativo. Estes exemplos são silenciosos, simbólicos e opcionais.',
    'Choisissez une étude visuelle interactive. Ces exemples sont silencieux, symboliques et facultatifs.',
  );
  String get boxIntro => t(
    'Choose one box. Open it, place a symbolic concern inside, close the lid securely, then turn away. Nothing is erased or stored.',
    'Elige una caja. Ábrela, coloca una preocupación simbólica dentro, cierra bien la tapa y luego aparta la mirada. No se borra ni se guarda nada.',
    'Escolha uma caixa. Abra-a, coloque uma preocupação simbólica dentro, feche bem a tampa e depois afaste o olhar. Nada é apagado ou armazenado.',
    'Choisissez une boîte. Ouvrez-la, placez-y une préoccupation symbolique, fermez bien le couvercle, puis détournez-vous. Rien n’est effacé ni enregistré.',
  );
  String get style =>
      t('Box style', 'Estilo de caja', 'Estilo da caixa', 'Style de boîte');
  String styleName(BoxStyle v) => switch (v) {
    BoxStyle.classicChest => t(
      'Classic chest',
      'Cofre clásico',
      'Baú clássico',
      'Coffre classique',
    ),
    BoxStyle.simpleBox => t(
      'Simple box',
      'Caja sencilla',
      'Caixa simples',
      'Boîte simple',
    ),
    BoxStyle.stoneCoffer => t(
      'Stone coffer',
      'Cofre de piedra',
      'Cofre de pedra',
      'Coffre de pierre',
    ),
  };
  String get material => t('Material', 'Material', 'Material', 'Matériau');
  String materialName(BoxMaterial v) => switch (v) {
    BoxMaterial.wood => t('Wood', 'Madera', 'Madeira', 'Bois'),
    BoxMaterial.stone => t('Stone', 'Piedra', 'Pedra', 'Pierre'),
    BoxMaterial.metal => t('Metal', 'Metal', 'Metal', 'Métal'),
    BoxMaterial.neutral => t('Neutral', 'Neutro', 'Neutro', 'Neutre'),
  };
  String get texture => t('Texture', 'Textura', 'Textura', 'Texture');
  String textureName(BoxTexture v) => switch (v) {
    BoxTexture.smooth => t('Smooth', 'Lisa', 'Lisa', 'Lisse'),
    BoxTexture.woodGrain => t(
      'Wood grain',
      'Veta de madera',
      'Veios de madeira',
      'Veinage du bois',
    ),
    BoxTexture.stoneGrain => t(
      'Stone grain',
      'Grano de piedra',
      'Granulação da pedra',
      'Grain de pierre',
    ),
    BoxTexture.brushed => t('Brushed', 'Cepillada', 'Escovada', 'Brossée'),
    BoxTexture.matte => t('Matte', 'Mate', 'Fosca', 'Mate'),
  };
  String colorName(ModuleColor v) => switch (v) {
    ModuleColor.suggested => t(
      'Suggested / natural',
      'Sugerido / natural',
      'Sugerida / natural',
      'Suggérée / naturelle',
    ),
    ModuleColor.gold => base.colorName(BallColor.gold),
    ModuleColor.white => base.colorName(BallColor.white),
    ModuleColor.lilac => base.colorName(BallColor.lilac),
    ModuleColor.blue => base.colorName(BallColor.blue),
    ModuleColor.green => base.colorName(BallColor.green),
  };
  String get representation =>
      t('Representation', 'Representación', 'Representação', 'Représentation');
  String representationName(Representation v) => switch (v) {
    Representation.illustrated => t(
      'Illustrated',
      'Ilustrada',
      'Ilustrada',
      'Illustrée',
    ),
    Representation.abstract => t(
      'Abstract',
      'Abstracta',
      'Abstrata',
      'Abstraite',
    ),
    Representation.none => base.colorName(BallColor.none),
  };
  String get saveHint => t(
    'Use Save to keep your appearance.',
    'Usa Guardar para conservar tu apariencia.',
    'Use Salvar para manter sua aparência.',
    'Utilisez Enregistrer pour garder votre apparence.',
  );
  String get motion => t(
    'Allow gentle movement',
    'Permitir movimiento suave',
    'Permitir movimento suave',
    'Autoriser un mouvement doux',
  );
  String get lock => t(
    'Reset the example to change the selected box.',
    'Reinicia el ejemplo para cambiar la caja elegida.',
    'Reinicie o exemplo para mudar a caixa escolhida.',
    'Réinitialisez l’exemple pour changer la boîte sélectionnée.',
  );
  String boxStatus(BoxStage v) => switch (v) {
    BoxStage.ready => t(
      'Your selected box is closed.',
      'Tu caja elegida está cerrada.',
      'Sua caixa escolhida está fechada.',
      'La boîte choisie est fermée.',
    ),
    BoxStage.opened => t(
      'The same box is open.',
      'La misma caja está abierta.',
      'A mesma caixa está aberta.',
      'La même boîte est ouverte.',
    ),
    BoxStage.placed => t(
      'Symbol placed inside the box.',
      'Símbolo colocado dentro de la caja.',
      'Símbolo colocado dentro da caixa.',
      'Symbole placé dans la boîte.',
    ),
    BoxStage.closed => t(
      'The same box is securely closed.',
      'La misma caja está bien cerrada.',
      'A mesma caixa está bem fechada.',
      'La même boîte est bien fermée.',
    ),
    BoxStage.away => t(
      'Box remains closed; turn away and settle.',
      'La caja permanece cerrada; aparta la mirada y cálmate.',
      'A caixa permanece fechada; afaste o olhar e tranquilize-se.',
      'La boîte reste fermée ; détournez-vous et apaisez-vous.',
    ),
  };
  String boxNext(BoxStage v) => switch (v) {
    BoxStage.ready => t(
      'Open selected box',
      'Abrir caja elegida',
      'Abrir caixa escolhida',
      'Ouvrir la boîte choisie',
    ),
    BoxStage.opened => t(
      'Place symbolic concern',
      'Colocar preocupación simbólica',
      'Colocar preocupação simbólica',
      'Placer une préoccupation symbolique',
    ),
    BoxStage.placed => t(
      'Close securely',
      'Cerrar bien',
      'Fechar bem',
      'Fermer solidement',
    ),
    BoxStage.closed => t(
      'Turn away',
      'Apartar la mirada',
      'Afastar o olhar',
      'Se détourner',
    ),
    BoxStage.away => base.restart,
  };
  String get rebalIntro => t(
    'Illustrative flow: out at the crown, down outside the body in a spiral, in through the feet, then inward up. Colors are optional visual suggestions, not claims of effects.',
    'Flujo ilustrativo: sale por la coronilla, baja por fuera en espiral, vuelve por los pies y sube por dentro. Los colores son sugerencias visuales opcionales, no afirmaciones de efectos.',
    'Fluxo ilustrativo: sai pela coroa, desce por fora em espiral, retorna pelos pés e sobe por dentro. As cores são sugestões visuais opcionais, não afirmações de efeitos.',
    'Flux illustratif : sort au sommet de la tête, descend à l’extérieur en spirale, revient par les pieds et remonte à l’intérieur. Les couleurs sont des suggestions visuelles facultatives, sans affirmation d’effets.',
  );
  String get direction => t(
    'Spiral direction (external front view)',
    'Dirección de espiral (vista frontal externa)',
    'Direção da espiral (vista frontal externa)',
    'Sens de la spirale (vue frontale extérieure)',
  );
  String directionName(RebalDirection v) => v == RebalDirection.rightToLeft
      ? t(
          'Right to left',
          'De derecha a izquierda',
          'Da direita para a esquerda',
          'De droite à gauche',
        )
      : t(
          'Left to right',
          'De izquierda a derecha',
          'Da esquerda para a direita',
          'De gauche à droite',
        );
  String get viewpoint => t(
    'From the viewer facing the figure: X goes right, Y toward the viewer, Z up. Direction changes lateral circulation, never the crown-to-feet order.',
    'Desde quien mira la figura: X hacia la derecha, Y hacia quien mira, Z hacia arriba. La dirección cambia la circulación lateral, nunca el orden de coronilla a pies.',
    'De quem observa a figura: X para a direita, Y em direção ao observador, Z para cima. A direção muda a circulação lateral, nunca a ordem coroa-pés.',
    'Vu de face : X vers la droite, Y vers la personne qui regarde, Z vers le haut. Le sens change la circulation latérale, jamais l’ordre sommet-pieds.',
  );
  String get purpose => t(
    'Optional visual purpose',
    'Propósito visual opcional',
    'Propósito visual opcional',
    'Intention visuelle facultative',
  );
  String purposeName(RebalPurpose v) => switch (v) {
    RebalPurpose.neutral => t('Neutral', 'Neutro', 'Neutro', 'Neutre'),
    RebalPurpose.protection => t(
      'Protection (suggested white)',
      'Protección (blanco sugerido)',
      'Proteção (branco sugerido)',
      'Protection (blanc suggéré)',
    ),
    RebalPurpose.healing => t(
      'Healing (suggested purple)',
      'Sanación (morado sugerido)',
      'Cura (roxo sugerido)',
      'Guérison (violet suggéré)',
    ),
  };
  String get start => t(
    'Start circulation',
    'Iniciar circulación',
    'Iniciar circulação',
    'Démarrer la circulation',
  );
  String get stop => t(
    'Stop circulation',
    'Detener circulación',
    'Parar circulação',
    'Arrêter la circulation',
  );
  String get rebalStaticHint => t(
    'Circulation motion is off. The static guide remains available; enable motion to run it.',
    'El movimiento de circulación está desactivado. La guía fija sigue disponible; activa el movimiento para iniciarla.',
    'O movimento da circulação está desligado. O guia estático continua disponível; ative o movimento para iniciar.',
    'Le mouvement de circulation est désactivé. Le repère fixe reste disponible ; activez le mouvement pour démarrer.',
  );
  String get staticFlow => t(
    'Static map: crown → outside → feet → inner return',
    'Mapa estático: coronilla → exterior → pies → retorno interior',
    'Mapa estático: coroa → exterior → pés → retorno interior',
    'Carte fixe : sommet → extérieur → pieds → retour intérieur',
  );
  String get flowing => t(
    'Illustrative circulation running',
    'Circulación ilustrativa activa',
    'Circulação ilustrativa ativa',
    'Circulation illustrative en cours',
  );
}

class VisualPracticeModulesHome extends StatelessWidget {
  const VisualPracticeModulesHome({super.key, required this.root});
  final Directory root;
  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = _ModuleCopy(base);
    final store = LocalModulePreferences(root);
    void open(String route, Widget page) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: route),
          builder: (_) => page,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(base.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(c.choose),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => open(
              'play/visual-practice-labs/energy-ball',
              VisualPracticeLabsPage(
                store: LocalVisualPracticePreferences(root),
              ),
            ),
            child: Text(base.ball),
          ),
          OutlinedButton(
            onPressed: () => open(
              'play/visual-practice-labs/box',
              VisualBoxPage(store: store),
            ),
            child: Text(c.box),
          ),
          OutlinedButton(
            onPressed: () => open(
              'play/visual-practice-labs/rebal',
              VisualRebalPage(store: store),
            ),
            child: Text(c.rebal),
          ),
          OutlinedButton(
            onPressed: () => open(
              'play/visual-practice-labs/centers',
              VisualCentersPage(store: LocalCenterPreferences(root)),
            ),
            child: Text(CenterCopy(base).title),
          ),
        ],
      ),
    );
  }
}

Widget _choices<T>(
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
        for (final value in values)
          ChoiceChip(
            label: Text(label(value)),
            selected: selected == value,
            onSelected: onSelect == null ? null : (_) => onSelect(value),
          ),
      ],
    ),
    const SizedBox(height: 12),
  ],
);

class VisualBoxPage extends StatefulWidget {
  const VisualBoxPage({super.key, required this.store});
  final LocalModulePreferences store;
  @override
  State<VisualBoxPage> createState() => _VisualBoxPageState();
}

class _VisualBoxPageState extends State<VisualBoxPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _action = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  BoxChoices _prefs = const BoxChoices();
  BoxStage _stage = BoxStage.ready;
  bool _loading = true,
      _saving = false,
      _saved = false,
      _error = false,
      _systemStill = false,
      _foreground = true;
  bool get _configurable => _stage == BoxStage.ready && !_saving;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await widget.store.loadBox();
      if (mounted)
        setState(() {
          _prefs = p;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = true;
          _loading = false;
        });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemStill = MediaQuery.of(context).disableAnimations;
    if (_systemStill) {
      _action.stop();
      _action.value = 1;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _action.stop();
      _action.value = 1;
    }
  }

  void _select(BoxChoices p) {
    setState(() {
      _prefs = p;
      _saved = false;
      _error = false;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saved = false;
      _error = false;
    });
    try {
      await widget.store.saveBox(_prefs);
      if (mounted) setState(() => _saved = true);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _step() {
    if (_action.isAnimating) return;
    setState(
      () => _stage = _stage == BoxStage.away
          ? BoxStage.ready
          : BoxStage.values[_stage.index + 1],
    );
    if (_stage == BoxStage.ready ||
        _systemStill ||
        !_prefs.motion ||
        !_foreground ||
        _prefs.representation == Representation.none) {
      _action.value = 1;
    } else {
      _action.forward(from: 0);
    }
  }

  void _reset() {
    _action.stop();
    _action.value = 1;
    setState(() => _stage = BoxStage.ready);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = _ModuleCopy(base);
    final saveStatus = _saving
        ? base.saving
        : _error
        ? base.failed
        : _saved
        ? base.saved
        : c.saveHint;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.box),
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
              minimum: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Material(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _action,
                      builder: (_, __) => Semantics(
                        liveRegion: true,
                        child: Text(
                          _action.isAnimating
                              ? base.playing
                              : c.boxStatus(_stage),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    Text(
                      saveStatus,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        AnimatedBuilder(
                          animation: _action,
                          builder: (_, __) => FilledButton(
                            onPressed: _action.isAnimating ? null : _step,
                            child: Text(c.boxNext(_stage)),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: _reset,
                          child: Text(base.reset),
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
                    Semantics(
                      label: c.boxStatus(_stage),
                      image: true,
                      child: SizedBox(
                        height: (constraints.maxHeight * .35)
                            .clamp(100.0, 220.0)
                            .toDouble(),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            key: const Key('visual-box-canvas'),
                            painter: _BoxPainter(_prefs, _stage, _action),
                          ),
                        ),
                      ),
                    ),
                    ExpansionTile(
                      title: Text(base.about),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(c.boxIntro),
                        ),
                      ],
                    ),
                    if (!_configurable && _stage != BoxStage.ready)
                      Text(c.lock),
                    const SizedBox(height: 8),
                    _choices<BoxStyle>(
                      c.style,
                      BoxStyle.values,
                      _prefs.style,
                      c.styleName,
                      _configurable
                          ? (v) => _select(_prefs.copyWith(style: v))
                          : null,
                    ),
                    _choices<BoxMaterial>(
                      c.material,
                      BoxMaterial.values,
                      _prefs.material,
                      c.materialName,
                      _configurable
                          ? (v) => _select(_prefs.copyWith(material: v))
                          : null,
                    ),
                    _choices<BoxTexture>(
                      c.texture,
                      BoxTexture.values,
                      _prefs.texture,
                      c.textureName,
                      _configurable
                          ? (v) => _select(_prefs.copyWith(texture: v))
                          : null,
                    ),
                    _choices<ModuleColor>(
                      base.color,
                      ModuleColor.values,
                      _prefs.color,
                      c.colorName,
                      _configurable
                          ? (v) => _select(_prefs.copyWith(color: v))
                          : null,
                    ),
                    _choices<Representation>(
                      c.representation,
                      Representation.values,
                      _prefs.representation,
                      c.representationName,
                      _configurable
                          ? (v) => _select(_prefs.copyWith(representation: v))
                          : null,
                    ),
                    SwitchListTile(
                      title: Text(c.motion),
                      value: _prefs.motion,
                      onChanged: _configurable
                          ? (v) => _select(_prefs.copyWith(motion: v))
                          : null,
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

class VisualRebalPage extends StatefulWidget {
  const VisualRebalPage({super.key, required this.store});
  final LocalModulePreferences store;
  @override
  State<VisualRebalPage> createState() => _VisualRebalPageState();
}

class _VisualRebalPageState extends State<VisualRebalPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  RebalChoices _prefs = const RebalChoices();
  bool _loading = true,
      _saving = false,
      _saved = false,
      _error = false,
      _systemStill = false,
      _foreground = true,
      _running = false;
  bool get _canRun =>
      _prefs.motion &&
      !_systemStill &&
      _foreground &&
      _prefs.representation != Representation.none;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await widget.store.loadRebal();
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemStill = MediaQuery.of(context).disableAnimations;
    if (_systemStill) {
      _flow.stop();
      _flow.value = 0;
      _running = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _flow.stop();
      if (mounted) setState(() => _running = false);
    }
  }

  void _select(RebalChoices p) {
    if (!p.motion || p.representation == Representation.none) {
      _flow.stop();
      _flow.value = 0;
      _running = false;
    }
    setState(() {
      _prefs = p;
      _saved = false;
      _error = false;
    });
  }

  void _toggle() {
    if (_running) {
      _flow.stop();
      setState(() => _running = false);
    } else if (_canRun) {
      _flow.repeat();
      setState(() => _running = true);
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saved = false;
      _error = false;
    });
    try {
      await widget.store.saveRebal(_prefs);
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
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = _ModuleCopy(base);
    final status = _running ? c.flowing : c.staticFlow;
    final saveStatus = _saving
        ? base.saving
        : _error
        ? base.failed
        : _saved
        ? base.saved
        : c.saveHint;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.rebal),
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
              minimum: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Material(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      saveStatus,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    FilledButton(
                      onPressed: _canRun ? _toggle : null,
                      child: Text(_running ? c.stop : c.start),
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
                    Semantics(
                      label: status,
                      image: true,
                      child: SizedBox(
                        height: (constraints.maxHeight * .35)
                            .clamp(100.0, 220.0)
                            .toDouble(),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            key: const Key('visual-rebal-canvas'),
                            painter: _RebalPainter(_prefs, _flow, _running),
                          ),
                        ),
                      ),
                    ),
                    if (!_canRun) Text(c.rebalStaticHint),
                    ExpansionTile(
                      title: Text(base.about),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(c.rebalIntro),
                        ),
                      ],
                    ),
                    _choices<RebalPurpose>(
                      c.purpose,
                      RebalPurpose.values,
                      _prefs.purpose,
                      c.purposeName,
                      _saving
                          ? null
                          : (v) => _select(_prefs.copyWith(purpose: v)),
                    ),
                    _choices<ModuleColor>(
                      base.color,
                      ModuleColor.values,
                      _prefs.color,
                      c.colorName,
                      _saving
                          ? null
                          : (v) => _select(_prefs.copyWith(color: v)),
                    ),
                    Text(c.viewpoint),
                    const SizedBox(height: 8),
                    _choices<RebalDirection>(
                      c.direction,
                      RebalDirection.values,
                      _prefs.direction,
                      c.directionName,
                      _saving
                          ? null
                          : (v) => _select(_prefs.copyWith(direction: v)),
                    ),
                    _choices<RebalSize>(
                      base.size,
                      RebalSize.values,
                      _prefs.size,
                      (v) => base.sizeName(BallSize.values[v.index]),
                      _saving ? null : (v) => _select(_prefs.copyWith(size: v)),
                    ),
                    _choices<Representation>(
                      c.representation,
                      Representation.values,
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

void _backdrop(Canvas canvas, Size size) {
  canvas.drawRRect(
    RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
    Paint()..color = const Color(0xff121d2e),
  );
}

Path _polygon(List<Offset> points) {
  final p = Path()..moveTo(points.first.dx, points.first.dy);
  for (final o in points.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

Color _shade(Color c, double t) =>
    Color.lerp(c, t >= 0 ? Colors.white : Colors.black, t.abs())!;

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.prefs, this.stage, this.action) : super(repaint: action);
  final BoxChoices prefs;
  final BoxStage stage;
  final Animation<double> action;
  @override
  void paint(Canvas canvas, Size size) {
    _backdrop(canvas, size);
    if (prefs.representation == Representation.none) return;
    final u = math.min(size.width, size.height),
        p = Curves.easeInOut.transform(action.value),
        center = size.center(Offset.zero);
    final lid = switch (stage) {
      BoxStage.ready => 0.0,
      BoxStage.opened => p,
      BoxStage.placed => 1.0,
      BoxStage.closed => 1 - p,
      BoxStage.away => 0.0,
    };
    final away = stage == BoxStage.away ? p : 0.0;
    final origin = center + Offset(-size.width * .70 * away, u * .12);
    final width =
            u *
            (prefs.style == BoxStyle.simpleBox
                ? .50
                : prefs.style == BoxStyle.stoneCoffer
                ? .69
                : .60),
        h = u * (prefs.style == BoxStyle.stoneCoffer ? .31 : .26),
        depth = u * .16;
    final base = prefs.surface;
    final abstract = prefs.representation == Representation.abstract;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
    );
    canvas.translate(origin.dx, origin.dy);
    final fl = Offset(-width / 2, 0),
        fr = Offset(width / 2, 0),
        bl = fl + Offset(depth * .45, -depth * .55),
        br = fr + Offset(depth * .45, -depth * .55);
    final front = _polygon([fl, fr, fr + Offset(0, h), fl + Offset(0, h)]),
        side = _polygon([fr, br, br + Offset(0, h), fr + Offset(0, h)]),
        top = _polygon([fl, fr, br, bl]);
    void fill(Path path, Color color) {
      canvas.drawPath(
        path,
        Paint()..color = abstract ? color.withValues(alpha: .12) : color,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = _shade(base, .45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    fill(side, _shade(base, -.35));
    fill(front, base);
    if (!abstract) {
      final rect = Rect.fromLTWH(-width / 2, 0, width, h);
      final highlights = switch (prefs.material) {
        BoxMaterial.metal => [
          base.withValues(alpha: 0),
          _shade(base, .6).withValues(alpha: .6),
          base.withValues(alpha: 0),
        ],
        BoxMaterial.stone => [
          _shade(base, -.18).withValues(alpha: .36),
          base.withValues(alpha: 0),
          _shade(base, -.22).withValues(alpha: .38),
        ],
        BoxMaterial.wood => [
          _shade(base, .22).withValues(alpha: .3),
          base.withValues(alpha: 0),
          _shade(base, -.18).withValues(alpha: .23),
        ],
        BoxMaterial.neutral => [
          base.withValues(alpha: 0),
          _shade(base, .1).withValues(alpha: .14),
          base.withValues(alpha: 0),
        ],
      };
      canvas.drawPath(
        front,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: highlights,
            stops: const [0, .42, 1],
          ).createShader(rect),
      );
    }
    fill(top, _shade(base, -.7));
    if (!abstract) {
      _texture(canvas, front, Rect.fromLTWH(-width / 2, 0, width, h), base, u);
    }
    if (prefs.style == BoxStyle.classicChest) {
      for (final fraction in [-.32, .27]) {
        final rect = Rect.fromLTWH(width * fraction, 0, width * .055, h);
        canvas.drawRect(rect, Paint()..color = _shade(base, .28));
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-u * .038, h * .13, u * .076, u * .075),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xffddbc72),
      );
    }
    if (prefs.style == BoxStyle.stoneCoffer) {
      canvas.drawRect(
        Rect.fromLTWH(-width / 2 - u * .02, h * .80, width + u * .04, h * .20),
        Paint()..color = _shade(base, -.16),
      );
    }
    // A selected symbolic token moves into the same box; no actual concern
    // or representation is stored. By closure it is obscured behind the lid.
    if (stage == BoxStage.placed || stage == BoxStage.closed) {
      final token = Offset.lerp(
        Offset(0, -u * .47),
        Offset(depth * .19, -depth * .24),
        stage == BoxStage.closed ? 1 : p,
      )!;
      canvas.drawCircle(
        token,
        u * .047,
        Paint()
          ..color = const Color(0xffbee7c8)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * .014),
      );
      canvas.drawCircle(
        token,
        u * .028,
        Paint()..color = const Color(0xffbde6c8),
      );
    }
    final lf = Offset.lerp(fl, bl + Offset(-depth * .08, -u * .39), lid)!,
        rf = Offset.lerp(fr, br + Offset(-depth * .08, -u * .39), lid)!;
    final lidPath = _polygon([lf, rf, br, bl]);
    fill(lidPath, _shade(base, .18));
    if (!abstract && prefs.style == BoxStyle.classicChest) {
      canvas.drawLine(
        lf + (rf - lf) * .20,
        bl + (br - bl) * .20,
        Paint()
          ..color = _shade(base, .38)
          ..strokeWidth = u * .018,
      );
      canvas.drawLine(
        lf + (rf - lf) * .75,
        bl + (br - bl) * .75,
        Paint()
          ..color = _shade(base, .38)
          ..strokeWidth = u * .018,
      );
    }
    canvas.restore();
  }

  void _texture(Canvas c, Path clip, Rect r, Color base, double u) {
    c.save();
    c.clipPath(clip);
    final paint = Paint()
      ..color = _shade(base, -.23).withValues(alpha: .6)
      ..strokeWidth = math.max(.6, u * .0025)
      ..style = PaintingStyle.stroke;
    switch (prefs.texture) {
      case BoxTexture.smooth:
        break;
      case BoxTexture.woodGrain:
        for (var i = 0; i < 9; i++) {
          final y = r.top + r.height * i / 8;
          final path = Path()
            ..moveTo(r.left, y)
            ..quadraticBezierTo(
              r.center.dx,
              y + math.sin(i * 2.1) * u * .025,
              r.right,
              y + u * .012,
            );
          c.drawPath(path, paint);
        }
        break;
      case BoxTexture.stoneGrain:
        for (var i = 0; i < 48; i++) {
          final x = r.left + r.width * ((i * 31) % 101) / 101,
              y = r.top + r.height * ((i * 47) % 97) / 97;
          c.drawCircle(Offset(x, y), u * (.003 + (i % 4) * .002), paint);
        }
        break;
      case BoxTexture.brushed:
        for (var i = 0; i < 17; i++) {
          final y = r.top + r.height * i / 16;
          c.drawLine(Offset(r.left, y), Offset(r.right, y), paint);
        }
        break;
      case BoxTexture.matte:
        for (var i = 0; i < 24; i++) {
          c.drawCircle(
            Offset(
              r.left + r.width * ((i * 29) % 97) / 97,
              r.top + r.height * ((i * 17) % 89) / 89,
            ),
            u * .002,
            paint,
          );
        }
        break;
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _BoxPainter old) =>
      old.prefs != prefs || old.stage != stage;
}

class _RebalPainter extends CustomPainter {
  _RebalPainter(this.prefs, this.flow, this.running) : super(repaint: flow);
  final RebalChoices prefs;
  final Animation<double> flow;
  final bool running;
  @override
  void paint(Canvas canvas, Size size) {
    _backdrop(canvas, size);
    if (prefs.representation == Representation.none) return;
    final unit = math.min(size.width, size.height),
        center = size.center(Offset.zero),
        scale = unit * .33 / prefs.size.extent;
    Offset project(({double x, double y, double z, String segment}) p) =>
        center + Offset((p.x + .24 * p.y) * scale, -p.z * scale);
    final color = prefs.visualColor;
    // Draw depth-coded source path, followed by a still human reference, then
    // brighter front portions. Path points remain anatomically symbolic.
    for (var i = 0; i < 180; i++) {
      final a = rebalPath(i / 180, prefs), b = rebalPath((i + 1) / 180, prefs);
      if (a.y < 0)
        canvas.drawLine(
          project(a),
          project(b),
          Paint()
            ..color = color.withValues(alpha: .20)
            ..strokeWidth = unit * .018
            ..strokeCap = StrokeCap.round,
        );
    }
    if (prefs.representation != Representation.abstract) {
      final person = Paint()
        ..color = const Color(0xffa8bdcb)
        ..style = PaintingStyle.stroke
        ..strokeWidth = scale * .11
        ..strokeCap = StrokeCap.round;
      final body = Path()
        ..moveTo(center.dx, center.dy - scale * .69)
        ..lineTo(center.dx, center.dy + scale * .25)
        ..moveTo(center.dx - scale * .24, center.dy - scale * .1)
        ..lineTo(center.dx, center.dy - scale * .53)
        ..lineTo(center.dx + scale * .24, center.dy - scale * .1)
        ..moveTo(center.dx, center.dy + scale * .25)
        ..lineTo(center.dx - scale * .15, center.dy + scale * .93)
        ..moveTo(center.dx, center.dy + scale * .25)
        ..lineTo(center.dx + scale * .15, center.dy + scale * .93);
      canvas.drawCircle(center - Offset(0, scale * .82), scale * .15, person);
      canvas.drawPath(body, person);
    }
    for (var i = 0; i < 180; i++) {
      final a = rebalPath(i / 180, prefs), b = rebalPath((i + 1) / 180, prefs);
      if (a.y >= 0) {
        canvas.drawLine(
          project(a),
          project(b),
          Paint()
            ..color = color.withValues(alpha: .33)
            ..strokeWidth = unit * .035
            ..strokeCap = StrokeCap.round
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, unit * .013),
        );
        canvas.drawLine(
          project(a),
          project(b),
          Paint()
            ..color = color.withValues(
              alpha: a.segment == 'inner-return' ? .32 : .68,
            )
            ..strokeWidth = unit * .008
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    if (running) {
      for (var i = 0; i < 3; i++) {
        final p = (flow.value + i / 3) % 1;
        final point = project(rebalPath(p, prefs));
        canvas.drawCircle(
          point,
          unit * .033,
          Paint()
            ..color = color.withValues(alpha: .65)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, unit * .02),
        );
        canvas.drawCircle(point, unit * .012, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RebalPainter old) =>
      old.prefs != prefs || old.running != running;
}
