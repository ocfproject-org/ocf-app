// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'guided_native_viewport.dart';
import 'desktop_guided_viewport.dart' show desktopGuidedHostProof, desktopGuidedHostProduction;

import 'lightweight_art.dart';
import 'portable_store_access.dart';
import 'visual_practice_labs.dart';
import 'visual_guided_pacing.dart';
import 'practice_fullscreen_chrome.dart';
import 'visual_practice_help.dart';
import 'guided_preference_transfer_page.dart';
import 'guided_preference_files.dart';
import 'media.dart';
import 'stillwater_labs.dart';
import 'energy_bar_labs.dart';
import 'energy_bar_audio.dart';
import 'light_box_labs.dart';
import 'paths_labs.dart';
import 'paths_copy.dart';
import 'paths_foreground.dart';
import 'visual_energy_scene.dart';
import 'visual_energy_scene_settings.dart';
import 'visual_practice_centers.dart';

// Local illustration preferences. Self-paced and guided surfaces share
// the box, pose and field painters without opening another audio source.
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
    this.scene = const EnergySceneSettings(),
  });
  final RebalPurpose purpose;
  final RebalDirection direction;
  final ModuleColor color;
  final RebalSize size;
  final Representation representation;
  final bool motion;
  final EnergySceneSettings scene;
  RebalChoices copyWith({
    RebalPurpose? purpose,
    RebalDirection? direction,
    ModuleColor? color,
    RebalSize? size,
    Representation? representation,
    bool? motion,
    EnergySceneSettings? scene,
  }) => RebalChoices(
    purpose: purpose ?? this.purpose,
    direction: direction ?? this.direction,
    color: color ?? this.color,
    size: size ?? this.size,
    representation: representation ?? this.representation,
    motion: motion ?? this.motion,
    scene: scene ?? this.scene,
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
    'schema': 2,
    'purpose': purpose.name,
    'direction': direction.wire,
    'color': color.name,
    'size': size.name,
    'representation': representation.name,
    'motion': motion,
    'scene': scene.toJson(),
    'selection': selection,
  };
  static RebalChoices decode(String text) {
    try {
      final v = jsonDecode(text) as Map<String, dynamic>;
      final legacy = v['schema'] == 1;
      if (!legacy && v['schema'] != 2) return const RebalChoices();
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
        scene: legacy
            ? const EnergySceneSettings()
            : EnergySceneSettings.decode(v['scene']),
      );
      final canonical = candidate.toJson();
      if (legacy) {
        canonical['schema'] = 1;
        canonical.remove('scene');
      }
      return jsonEncode(v) == jsonEncode(canonical)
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
    '${root.path}/${box ? 'visual-box-labs-v1.json' : 'visual-rebal-labs-v2.json'}',
  );
  Future<String> _read(bool box) => PortableStoreAccess.read(root, () async {
    var f = _file(box);
    if (!box &&
        await FileSystemEntity.type(f.path, followLinks: false) ==
            FileSystemEntityType.notFound) {
      f = File('${root.path}/visual-rebal-labs-v1.json');
    }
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
    'Choose an interactive visual study. These examples are symbolic, optional and silent by default.',
    'Elige un estudio visual interactivo. Estos ejemplos son simbólicos, opcionales y silenciosos de forma predeterminada.',
    'Escolha um estudo visual interativo. Estes exemplos são simbólicos, opcionais e silenciosos por padrão.',
    'Choisissez une étude visuelle interactive. Ces exemples sont symboliques, facultatifs et silencieux par défaut.',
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
    'From the crown, down around the body and back up through the feet.',
    'De la coronilla, baja alrededor del cuerpo y vuelve a subir por los pies.',
    'Do topo da cabeça, desça ao redor do corpo e volte a subir pelos pés.',
    'Du sommet de la tête, descendez autour du corps et remontez par les pieds.',
  );
  String get flowing => t(
    'Illustrative circulation running',
    'Circulación ilustrativa activa',
    'Circulação ilustrativa ativa',
    'Circulation illustrative en cours',
  );
}

// Windows Flutter AXTree rejected orphaned semantics updates immediately
// during the real transition from the visual-practice menu to Energy Bar.
// Keep Material routing/focus/back semantics, but switch these routes as a
// single frame on Windows instead of overlapping animated page snapshots.
// Other platforms retain the existing Material transitions.
class _VisualPracticeRoute extends MaterialPageRoute<void> {
  _VisualPracticeRoute({required super.builder, required super.settings})
      : _immediate = defaultTargetPlatform == TargetPlatform.windows,
        super(allowSnapshotting: defaultTargetPlatform != TargetPlatform.windows);
  final bool _immediate;
  @override
  Duration get transitionDuration => _immediate ? Duration.zero : super.transitionDuration;
  @override
  Duration get reverseTransitionDuration => _immediate ? Duration.zero : super.reverseTransitionDuration;
}

class VisualPracticeModulesHome extends StatelessWidget {
  const VisualPracticeModulesHome({
    super.key,
    required this.root,
    this.energyBarAudio,
  });
  final EnergyBarAudioAccess? energyBarAudio;
  final Directory root;
  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = _ModuleCopy(base);
    final store = LocalModulePreferences(root);
    void open(String route, Widget page) {
      // Fixed diagnostic for the isolated Windows native proof only. It
      // distinguishes an actual Flutter callback from a native input that
      // reached the window but did not select this route. It records no data.
      final observeEnergyBar = desktopGuidedHostProof && !desktopGuidedHostProduction &&
          Platform.isWindows && route == 'play/visual-practice-labs/energy-bar-tool';
      if (observeEnergyBar) debugPrint('OCF_GUIDED_ROUTE energy-bar requested');
      Navigator.of(context).push<void>(
        _VisualPracticeRoute(
          settings: RouteSettings(name: route),
          builder: (_) {
            if (observeEnergyBar) debugPrint('OCF_GUIDED_ROUTE energy-bar built');
            return page;
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(leading: practiceDesktopLeading(context), title: Text(base.title)),
      body: SafeArea(
        top: false,
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(c.choose),
          const SizedBox(height: 16),
          if (stillwaterLabsBuild)
            FutureBuilder<bool>(
              future: installedStillwaterLabs(),
              builder: (context, snapshot) => snapshot.data == true
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.icon(
                          key: const Key('stillwater-entry'),
                          onPressed: () => open(
                            'play/visual-practice-labs/stillwater',
                            StillwaterLabsPage(
                              root: root,
                              audio: energyBarAudio,
                              lightweightBuilder: (_) =>
                                  LightweightVisualPracticeHome(root: root),
                            ),
                          ),
                          icon: const Icon(Icons.auto_awesome),
                          label: Text(pacingCopy(context, 'Detailed 3D', '3D detallado', '3D detalhado', '3D détaillée', '精细 3D')),
                        ),
                        Text(
                          base.t(
                            'REBAL, Energy Ball, seven chakras and Living Body Map. Offline, separate from audio.',
                            'REBAL, esfera de energía, siete chakras y mapa del cuerpo vivo. Sin conexión, independiente del audio.',
                            'REBAL, esfera de energia, sete chakras e mapa do corpo vivo. Offline, independente do áudio.',
                            'REBAL, boule d’énergie, sept chakras et carte du corps vivant. Hors ligne, indépendant du son.',
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const Key('stillwater-guided-entry'),
                          onPressed: () => open(
                            'play/visual-practice-labs/stillwater-guided',
                            StillwaterLabsPage(
                              root: root,
                              audio: energyBarAudio,
                              initialGuide: StillwaterGuide.energyBall,
                              lightweightBuilder: (_) => LightweightVisualPracticeHome(root: root),
                            ),
                          ),
                          icon: const Icon(Icons.play_circle_outline),
                          label: Text(pacingCopy(context, 'Energy Ball / REBAL guided practice', 'Práctica guiada de esfera de energía / REBAL', 'Prática guiada de esfera de energia / REBAL', 'Pratique guidée boule d’énergie / REBAL', '能量球 / REBAL 引导练习')),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('energy-bar-entry'),
                          onPressed: () => open(
                            'play/visual-practice-labs/energy-bar-tool',
                            EnergyBarLabsPage(audio: energyBarAudio, root: root),
                          ),
                          icon: const Icon(Icons.light_mode_outlined),
                          label: Text(
                            base.t(
                              'Learn Energy Bar Tool · Focus 10',
                              'Aprende la barra de energía · Focus 10',
                              'Aprenda a barra de energia · Focus 10',
                              'Apprendre la barre d’énergie · Focus 10',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const Key('focus-flight-entry'),
                          onPressed: () => open(
                            'play/visual-practice-labs/focus-flight',
                            LightBoxLabsPage(root: root, scene: LightBoxScene.trip, audio: energyBarAudio),
                          ),
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text('Focus 15 → 21'),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const Key('paths-entry'),
                          onPressed: () => open('play/visual-practice-labs/paths', PathsLabsPage(root: root, audio: energyBarAudio)),
                          icon: const Icon(Icons.landscape),
                          label: Text(pathsCopy(context,'title')),
                        ),
                        const SizedBox(height: 8),
                        const VisualPracticeGuideButton(),
                        const SizedBox(height: 16),
                        Text(
                          base.t(
                            'Lightweight and other visual practices',
                            'Prácticas visuales sencillas y otras',
                            'Práticas visuais simples e outras',
                            'Pratiques visuelles simples et autres',
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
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
              VisualBoxPage(store: store,
                advancedBuilder: stillwaterLabsBuild && guidedDetailedPlatformAvailable
                  ? (_) => LightBoxLabsPage(root: root, scene: LightBoxScene.box,
                    audio: energyBarAudio, lightweightBuilder: (_) => VisualBoxPage(store: store))
                  : null),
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
          if (NativeGuidedPreferenceFiles.available)
            OutlinedButton.icon(
              onPressed: () => open('play/visual-preferences-transfer',
                GuidedPreferenceTransferPage(library: energyBarAudio?.library ?? ManagedLibrary(root))),
              icon: const Icon(Icons.import_export),
              label: Text(pacingCopy(context, 'Transfer visual preferences', 'Transferir preferencias visuales', 'Transferir preferências visuais', 'Transférer les préférences visuelles', '转移视觉偏好')),
            ),
        ],
        ),
      ),
    );
  }
}

/// Lightweight practice routes remain available even when the
/// parent Stillwater scene's optional audio is playing.
class LightweightVisualPracticeHome extends StatelessWidget {
  const LightweightVisualPracticeHome({super.key, required this.root});
  final Directory root;
  @override
  Widget build(BuildContext context) {
    final base = VisualPracticeCopy.of(context), c = _ModuleCopy(base);
    final store = LocalModulePreferences(root);
    void open(String route, Widget page) => Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: RouteSettings(name: route),
        builder: (_) => page,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        leading: practiceDesktopLeading(context),
        title: Text(
          base.t(
            'Lightweight views',
            'Vistas sencillas',
            'Vistas simples',
            'Vues simples',
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            base.t(
              'Audio remains independent. Return to the 3D practice to adjust its audio controls.',
              'El audio es independiente. Vuelve a la práctica 3D para ajustarlo.',
              'O áudio é independente. Volte à prática 3D para ajustá-lo.',
              'Le son reste indépendant. Revenez à la pratique 3D pour le régler.',
            ),
          ),
          const SizedBox(height: 12),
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
  const VisualBoxPage({super.key, required this.store, this.advancedBuilder});
  final LocalModulePreferences store;
  final WidgetBuilder? advancedBuilder;
  @override
  State<VisualBoxPage> createState() => _VisualBoxPageState();
}

class _VisualBoxPageState extends State<VisualBoxPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _action = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  GuidedPracticePacing _pacing = const GuidedPracticePacing();
  late final _pacingStore = GuidedPracticePacingStore(widget.store.root, GuidedPracticeScene.conversionBox);
  late final _cycle = AnimationController(vsync: this, duration: const Duration(minutes: 10), animationBehavior: AnimationBehavior.preserve);
  bool _pacingLoaded = false, _guided = false, _running = false, _full = false;
  BoxChoices _prefs = const BoxChoices();
  BoxStage _stage = BoxStage.ready;
  bool _loading = true,
      _saving = false,
      _saved = false,
      _error = false,
      _systemStill = false,
      _foreground = true;
  bool get _configurable => _stage == BoxStage.ready && !_saving && !_guided;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _loadPacing();
    _cycle.addListener(_guidedFrame);
    _cycle.addStatusListener((status) {
      if (status != AnimationStatus.completed || !_running || !mounted) return;
      if (_pacing.loop && _foreground) _cycle.forward(from: 0);
      else setState(() => _running = false);
    });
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

  Future<void> _loadPacing() async {
    try {
      final p = await _pacingStore.load();
      if (!mounted) return;
      setState(() { _pacing = p; _cycle.duration = Duration(seconds: p.seconds); });
    } catch (_) {} finally { if (mounted) setState(() => _pacingLoaded = true); }
  }
  Future<void> _editPacing() async {
    _cycle.stop();
    setState(() => _running = false);
    final p = await showPracticePacing(context, _pacing);
    if (p == null || !mounted) return;
    try {
      await _pacingStore.save(p);
      if (!mounted) return;
      setState(() { _pacing = p; _cycle.duration = Duration(seconds: p.seconds); });
    } catch (_) { if (mounted) setState(() => _error = true); }
  }

  void _guidedFrame() {
    if (!_guided || !mounted) return;
    final t = _cycle.value;
    final stage = t < .1 ? BoxStage.ready : t < .32 ? BoxStage.opened :
        t < .70 ? BoxStage.placed : t < .85 ? BoxStage.closed : BoxStage.away;
    final (start, end) = switch (stage) {
      BoxStage.ready => (0.0, .1), BoxStage.opened => (.1, .32),
      BoxStage.placed => (.32, .70), BoxStage.closed => (.70, .85), BoxStage.away => (.85, 1.0),
    };
    // Hold the offered place phase for practice; the same box remains visible.
    final movement = ((t - start) / (end - start)).clamp(0.0, 1.0).toDouble();
    _action.value = _systemStill || !_prefs.motion || _prefs.representation == Representation.none ? 1 : movement;
    if (_stage != stage) setState(() => _stage = stage);
  }

  void _toggleGuided() {
    if (_running) { _cycle.stop(); setState(() => _running = false); return; }
    _action.stop();
    if (!_guided) { _cycle.value = 0; _guided = true; }
    setState(() => _running = true);
    _cycle.forward(from: _cycle.isCompleted ? 0 : _cycle.value);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemStill = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    if (_systemStill) {
      _action.stop();
      if (!_guided) _action.value = 1;
      else _guidedFrame();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _action.stop();
      _cycle.stop();
      if (mounted) setState(() => _running = false);
      if (!_guided) _action.value = 1;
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
    if (_action.isAnimating || _running) return;
    if (_guided) { _guided = false; _cycle.stop(); }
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
    _cycle.stop();
    _guided = false;
    _running = false;
    _cycle.value = 0;
    _action.value = 1;
    setState(() => _stage = BoxStage.ready);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cycle.dispose();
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
    return PracticeFullscreenScaffold(
      fullscreen: _full,
      onExitFullscreen: () => setState(() => _full = false),
      appBar: AppBar(
        leading: practiceDesktopLeading(context),
        title: Text(c.box),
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
                            onPressed: _action.isAnimating || _running ? null : _step,
                            child: Text(c.boxNext(_stage)),
                          ),
                        ),
                        FilledButton(key: const Key('box-guided-play'), onPressed: !_foreground || !_pacingLoaded ? null : _toggleGuided,
                          child: Text(_running ? base.pause : pacingCopy(context, 'Play guided cycle', 'Iniciar ciclo guiado', 'Iniciar ciclo guiado', 'Lancer le cycle guidé', '播放引导循环'))),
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
                  padding: _full ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    Semantics(
                      label: c.boxStatus(_stage),
                      image: true,
                      child: SizedBox(
                        height: _full ? constraints.maxHeight :
                            (constraints.maxHeight * .35).clamp(100.0, 220.0).toDouble(),
                        child: PathsForegroundFrame(
                          root: widget.store.root, slot: 'part.preparation', running: _running,
                          fullscreen: _full, position: _guided ? () => _cycle.value * _pacing.seconds : null,
                          duration: _pacing.seconds.toDouble(), loop: _pacing.loop, manualMotion: !_guided,
                          builder: (transparent) => RepaintBoundary(
                            child: CustomPaint(key: const Key('visual-box-canvas'),
                              painter: LightweightBoxPainter(
                                _prefs, _stage, _action,
                                transparentBackground: transparent,
                              )),
                          ),
                        ),
                      ),
                    ),
                    if (_guided && !_full) AnimatedBuilder(animation: _cycle, builder: (_, _) => Text('${practiceClock(_cycle.value * _pacing.seconds)} / ${practiceClock(_pacing.seconds.toDouble())}')),
                    if (!_full) ...[
                    if (widget.advancedBuilder != null)
                      OutlinedButton.icon(
                        key: const Key('box-stillwater-style'),
                        onPressed: _configurable ? () {
                          _cycle.stop();
                          setState(() => _running = false);
                          final observeBox = desktopGuidedHostProof && !desktopGuidedHostProduction && Platform.isWindows;
                          if (observeBox) debugPrint('OCF_GUIDED_ROUTE box-3d requested');
                          Navigator.of(context).push<void>(_VisualPracticeRoute(
                            settings: const RouteSettings(name:'play/visual-practice-labs/box-3d'),
                            builder: (context) {
                              if (observeBox) debugPrint('OCF_GUIDED_ROUTE box-3d built');
                              return widget.advancedBuilder!(context);
                            },
                          ));
                        } : null,
                        icon: const Icon(Icons.view_in_ar),
                        label: Text(pacingCopy(context, 'Detailed 3D style', 'Estilo 3D detallado',
                          'Estilo 3D detalhado', 'Style 3D détaillé', '精细 3D 样式')),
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
    duration: Duration(seconds: _pacing.seconds),
  );
  RebalChoices _prefs = const RebalChoices();
  // Keep the current arc position through speed changes and timed loops.
  double _phaseOffset = 0;
  double _cyclesFor(int seconds) => seconds * _prefs.scene.speed / 12;
  GuidedPracticePacing _pacing = const GuidedPracticePacing();
  late final _pacingStore = GuidedPracticePacingStore(widget.store.root, GuidedPracticeScene.rebal);
  bool _pacingLoaded = false, _full = false;
  final _renderer = EnergySceneRenderer();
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
    _loadPacing();
    _flow.addStatusListener((status) {
      if (status != AnimationStatus.completed || !_running || !mounted) return;
      if (_pacing.loop && _canRun) {
        setState(() {
          _phaseOffset = (_phaseOffset + _cyclesFor(_pacing.seconds)) % 1;
        });
        _flow.forward(from: 0);
      } else {
        setState(() => _running = false);
      }
    });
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

  Future<void> _loadPacing() async {
    try {
      final p = await _pacingStore.load();
      if (!mounted) return;
      _flow.duration = Duration(seconds: p.seconds);
      setState(() => _pacing = p);
    } catch (_) {} finally {
      if (mounted) setState(() => _pacingLoaded = true);
    }
  }

  Future<void> _editPacing() async {
    _flow.stop();
    setState(() => _running = false);
    final p = await showPracticePacing(context, _pacing);
    if (p == null || !mounted) return;
    try {
      await _pacingStore.save(p);
      if (!mounted) return;
      setState(() {
        _phaseOffset = (_phaseOffset +
                _flow.value * _cyclesFor(_pacing.seconds - p.seconds)) %
            1;
        _pacing = p;
        _flow.duration = Duration(seconds: p.seconds);
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemStill = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    if (_systemStill) {
      _flow.stop();
      _flow.value = 0;
      _phaseOffset = 0;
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
    _phaseOffset = (_phaseOffset +
        _flow.value * _pacing.seconds * (_prefs.scene.speed - p.scene.speed) / 12) % 1;
    if (!p.motion || p.representation == Representation.none) {
      _flow.stop();
      _flow.value = 0;
      _phaseOffset = 0;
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
      setState(() => _running = true);
      if (_flow.isCompleted) _phaseOffset = 0;
      _flow.forward(from: _flow.isCompleted ? 0 : _flow.value);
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
    _renderer.dispose();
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
    return PracticeFullscreenScaffold(
      fullscreen: _full,
      onExitFullscreen: () => setState(() => _full = false),
      appBar: AppBar(
        leading: practiceDesktopLeading(context),
        title: Text(c.rebal),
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
                    AnimatedBuilder(animation: _flow, builder: (_, _) => Text('${practiceClock(_flow.value * _pacing.seconds)} / ${practiceClock(_pacing.seconds.toDouble())}')),
                    Wrap(spacing: 4, children: [
                    FilledButton(
                      onPressed: _canRun && _pacingLoaded ? _toggle : null,
                      child: Text(_running ? base.pause : c.start),
                    ),
                    IconButton(
                      tooltip: base.reset,
                      icon: const Icon(Icons.restart_alt),
                      onPressed: () {
                        _flow.stop();
                        _flow.value = 0;
                        _phaseOffset = 0;
                        setState(() => _running = false);
                      },
                    ),
                    ]),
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
                    Semantics(
                      label: status,
                      image: true,
                      child: AdaptiveEnergyView(
                        quality: _prefs.scene.quality,
                        running: _running,
                        t: base.t,
                        builder: (advanced, failed) => SizedBox(
                          height: _full ? constraints.maxHeight :
                            (constraints.maxHeight * .56).clamp(100.0, 420.0),
                          child: PathsForegroundFrame(
                            root: widget.store.root, slot: 'focus.10', running: _running,
                            fullscreen: _full, position: () => _flow.value * _pacing.seconds,
                            duration: _pacing.seconds.toDouble(), loop: _pacing.loop,
                            builder: (transparent) => RepaintBoundary(
                              child: CustomPaint(key: const Key('visual-rebal-canvas'),
                                painter: _RebalPainter(
                                  _prefs, _flow, _running,
                                  renderer: _renderer,
                                  sessionSeconds: _pacing.seconds.toDouble(),
                                  phaseOffset: _phaseOffset,
                                  advanced: advanced,
                                  onFailure: failed,
                                  transparentBackground: transparent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!_full && !_canRun) Text(c.rebalStaticHint),
                    if (!_full) ...[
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
                    if (_prefs.representation == Representation.illustrated)
                      EnergySceneControls(
                        settings: _prefs.scene,
                        t: base.t,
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

Path _polygon(List<Offset> points) {
  final p = Path()..moveTo(points.first.dx, points.first.dy);
  for (final o in points.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

Color _shade(Color c, double t) =>
    Color.lerp(c, t >= 0 ? Colors.white : Colors.black, t.abs())!;

/// Block-bound closed chest illustration; no narration-phase lid timing is
/// inferred. Existing private appearance preferences remain in use.
class GuidedBlockBox extends StatelessWidget {
  const GuidedBlockBox({
    super.key,
    required this.preferences,
    required this.transparentBackground,
    this.stage = BoxStage.ready, this.progress = 0,
  });
  final BoxStage stage;
  final double progress;
  final BoxChoices preferences;
  final bool transparentBackground;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: LightweightBoxPainter(
      preferences,
      stage,
      AlwaysStoppedAnimation(progress),
      transparentBackground: transparentBackground,
    ),
    child: const SizedBox.expand(),
  );
}

class LightweightBoxPainter extends CustomPainter {
  LightweightBoxPainter(
    this.prefs,
    this.stage,
    this.action, {
    this.transparentBackground = false,
  }) : super(repaint: action);

  final BoxChoices prefs;
  final BoxStage stage;
  final Animation<double> action;
  final bool transparentBackground;

  // Orthographic basis for a three-quarter view. All faces share the same
  // corners and hinge. Use one scale for the entire sequence, including open.
  static const _across = Offset(.94, .115);
  static const _back = Offset(.34, -.355);
  static const _up = Offset(0, -.93);
  static const _night = Color(0xff0b1832);
  static const _ivory = Color(0xffffe7b5);
  static const _lining = Color(0xff103952);
  static const _trim = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xffa67136),
      Color(0xffffedbd),
      Color(0xffcf9650),
      Color(0xffffdf95),
      Color(0xff986230),
    ],
    stops: [0, .23, .51, .76, 1],
  );

  bool get _abstract => prefs.representation == Representation.abstract;
  bool get _classic => prefs.style == BoxStyle.classicChest;
  bool get _stone => prefs.style == BoxStyle.stoneCoffer;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final p = Curves.easeInOut.transform(action.value);
    final openness = switch (stage) {
      BoxStage.ready || BoxStage.away => 0.0,
      BoxStage.opened => p,
      BoxStage.placed => 1.0,
      BoxStage.closed => 1.0 - p,
    };
    final angle = openness * math.pi * .58;
    final away = stage == BoxStage.away ? p : 0.0;
    final scale = math.min(size.width / 940, size.height / 850);
    final width = _classic ? 656.0 : (_stone ? 714.0 : 550.0);
    final height = _stone ? 256.0 : 216.0;
    final depth = _classic ? 305.0 : 273.0;
    final thickness = _stone ? 58.0 : (_classic ? 44.0 : 29.0);
    final front = (_across * width + _back * depth) * -.5;
    final right = front + _across * width;
    final hinge = front + _back * depth;
    final leaf = _up * math.sin(angle) - _back * math.cos(angle);
    final normal = _up * math.cos(angle) + _back * math.sin(angle);
    final outside = leaf.dy - leaf.dx * _across.dy / _across.dx > 0;
    final rect = Offset.zero & size;
    canvas.save();
    try {
      canvas.clipRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      );
      if (!transparentBackground) {
        canvas.drawRect(
          rect,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(0, -.14),
              radius: .88,
              colors: [Color(0xff1c3d58), _night, Color(0xff060d1f)],
            ).createShader(rect),
        );
      }
      if (prefs.representation == Representation.none || away >= 1) return;
      canvas.translate(
        size.width * .5 - (size.width * .5 + scale * 465) * away,
        size.height * .5 + scale * 8,
      );
      canvas.scale(scale);
      if (!_abstract) {
        final shadow = Rect.fromCenter(
          center: Offset(0, height * 1.08),
          width: width * 1.27,
          height: 250,
        );
        canvas.save();
        canvas.translate(shadow.center.dx, shadow.center.dy);
        canvas.scale(1, shadow.height / shadow.width);
        _halo(canvas, Offset.zero, shadow.width / 2, const Color(0xb0000514));
        canvas.restore();
      }
      _plane(canvas, right, _back, -_up, () {
        _panel(canvas, depth, height, side: true);
      });
      _plane(canvas, front, _across, -_up, () {
        _panel(canvas, width, height);
      });
      _plane(canvas, hinge, _across, -_back, () {
        _interior(canvas, width, depth);
      });

      // An open lid is behind the offering. A closing lid hides it only as
      // the projected outer face actually moves across the mouth of the box.
      final carrying = stage == BoxStage.placed || stage == BoxStage.closed;
      void offering() {
        final drop = stage == BoxStage.placed ? p : 1.0;
        final pos = Offset(0, -300.0 * (1.0 - drop));
        // An abstract lid is transparent. Shrink the token as it closes.
        final gap = _abstract && stage == BoxStage.closed
            ? (openness * 3).clamp(0.0, 1.0).toDouble()
            : 1.0;
        if (gap == 0) return;
        _halo(canvas, pos, (100 - 52 * drop) * gap, const Color(0x905cfff0));
        _opal(canvas, pos, (43 - 13 * drop) * gap);
      }

      if (carrying && outside) offering();
      final end = hinge + leaf * depth;
      final thick = normal * thickness;
      final far = hinge + _across * width;
      final near = end + _across * width;
      _lip(canvas, [far, near, near + thick, far + thick], side: true);
      if (outside) {
        _plane(canvas, hinge + thick, _across, leaf, () {
          _panel(canvas, width, depth, lid: true);
        });
      } else {
        _plane(canvas, hinge, _across, leaf, () {
          _panel(canvas, width, depth, lid: true, inside: true);
        });
      }
      _lip(canvas, [end, near, near + thick, end + thick]);
      if (carrying && !outside) offering();
    } finally {
      canvas.restore();
    }
  }

  // Map a local rectangle onto two basis vectors without importing a matrix
  // library. Skip the lid face at the instant it is viewed exactly edge-on.
  void _plane(Canvas c, Offset origin, Offset u, Offset v, VoidCallback draw) {
    final slope = u.dy / u.dx;
    final vertical = v.dy - slope * v.dx;
    if (vertical.abs() < .003) return;
    c.save();
    try {
      c.translate(origin.dx, origin.dy);
      c.skew(0, slope);
      c.scale(u.dx, vertical);
      c.skew(v.dx / u.dx, 0);
      draw();
    } finally {
      c.restore();
    }
  }

  Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = color;

  void _lip(Canvas c, List<Offset> corners, {bool side = false}) {
    final path = _polygon(corners);
    final bounds = path.getBounds();
    if (bounds.isEmpty) return;
    if (!_abstract) {
      c.drawPath(
        path,
        side
            ? (Paint()..color = _shade(prefs.surface, -.55))
            : (Paint()..shader = _trim.createShader(bounds)),
      );
    }
    c.drawPath(path, _stroke(_abstract ? prefs.surface : _ivory, 2));
  }

  void _panel(
    Canvas c,
    double w,
    double h, {
    bool lid = false,
    bool inside = false,
    bool side = false,
  }) {
    final rect = Rect.fromLTWH(0, 0, w, h);
    final color = prefs.surface;
    if (_abstract) {
      c.drawRect(rect, Paint()..color = color.withValues(alpha: .10));
      c.drawRect(rect, _stroke(color, 3));
      return;
    }
    final base = inside ? _lining : _shade(color, side ? -.45 : -.10);
    final reflection = switch (prefs.material) {
      BoxMaterial.wood => .13,
      BoxMaterial.metal => .61,
      BoxMaterial.stone => .24,
      BoxMaterial.neutral => .07,
    };
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _shade(base, -.36),
            _shade(base, reflection),
            base,
            Color.lerp(base, _night, .74)!,
          ],
          stops: const [0, .23, .47, 1],
        ).createShader(rect),
    );
    if (!inside) _texture(c, rect);
    final trim = Paint()..shader = _trim.createShader(rect);
    final border = _stone ? 16.0 : (_classic ? 10.0 : 5.0);
    c.drawRect(
      rect.deflate(border / 2),
      trim
        ..style = PaintingStyle.stroke
        ..strokeWidth = border,
    );
    final inset = RRect.fromRectAndRadius(
      rect.deflate(border + 15),
      Radius.circular(_classic ? 24 : 6),
    );
    if (_classic || inside) {
      c.drawRRect(inset, Paint()..color = _night.withValues(alpha: .28));
    }
    c.drawRRect(inset, _stroke(const Color(0x68030815), 6));
    c.drawRRect(inset, trim..strokeWidth = 2.5);
    if (_stone && !lid) {
      final baseRail = Rect.fromLTWH(0, h - 39, w, 32);
      c.drawRect(baseRail, Paint()..color = _shade(base, -.37));
      c.drawLine(baseRail.topLeft, baseRail.topRight, trim..strokeWidth = 4);
    }
    if (_classic && !lid) {
      for (final x in [w * .16, w * .84]) {
        final strap = Rect.fromLTWH(x - 12, 0, 24, h);
        c.drawRect(strap, Paint()..shader = _trim.createShader(strap));
        for (final y in [24.0, h - 24]) {
          c.drawCircle(Offset(x, y), 5, Paint()..color = _night);
          c.drawCircle(Offset(x, y - 1.5), 3, Paint()..color = _ivory);
        }
      }
    }
    if (!side) {
      final radius = h * (_classic ? .33 : .24);
      _compass(c, rect.center, radius, trim);
    }
  }

  void _compass(Canvas c, Offset center, double radius, Paint trim) {
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(radius / 100);
    c.drawCircle(Offset.zero, 87, Paint()..color = _night);
    c.drawCircle(Offset.zero, 88, trim..strokeWidth = 6);
    c.drawCircle(Offset.zero, 73, _stroke(const Color(0xff8fbccd), 2));
    final light = Paint()..color = _ivory;
    final dark = Paint()..color = const Color(0xffb67937);
    for (var i = 0; i < 8; i++) {
      final tip = Offset(0, i.isEven ? -104.0 : -63.0);
      c.drawPath(_polygon([Offset.zero, tip, const Offset(15, -23)]), light);
      c.drawPath(_polygon([Offset.zero, const Offset(-15, -23), tip]), dark);
      c.rotate(math.pi / 4);
    }
    _opal(c, Offset.zero, 25);
    c.restore();
  }

  void _interior(Canvas c, double w, double depth) {
    final rect = Rect.fromLTWH(0, 0, w, depth);
    if (_abstract) {
      c.drawRect(rect, _stroke(prefs.surface, 3));
      return;
    }
    c.drawRect(rect, Paint()..shader = _trim.createShader(rect));
    final wall = rect.deflate(16);
    c.drawRect(
      wall,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_night, _lining, Color(0xff286078)],
        ).createShader(wall),
    );
    final floor = Rect.fromLTRB(40, depth * .4, w - 40, depth - 16);
    c.drawRect(floor, Paint()..color = _lining);
    c.drawRect(floor, _stroke(const Color(0xff3c7380), 3));
  }

  void _halo(Canvas c, Offset pos, double radius, Color color) {
    final rect = Rect.fromCircle(center: pos, radius: radius);
    c.drawCircle(
      pos,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
            .createShader(rect),
    );
  }

  void _opal(Canvas c, Offset pos, double radius) {
    final rect = Rect.fromCircle(center: pos, radius: radius);
    c.drawCircle(
      pos,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.32, -.38),
          radius: .72,
          colors: [
            Color(0xffffffff),
            Color(0xffa1fff6),
            Color(0xff1d9bb3),
            Color(0xff12375f),
          ],
          stops: [0, .19, .58, 1],
        ).createShader(rect),
    );
    c.drawCircle(pos, radius, _stroke(_ivory, 2.5));
  }

  // Accumulate grain into one draw. All patterns remain fixed during motion.
  void _texture(Canvas c, Rect r) {
    final style = prefs.texture;
    if (style == BoxTexture.smooth) return;
    final marks = Path();
    final lines = style == BoxTexture.woodGrain || style == BoxTexture.brushed;
    if (lines) {
      final grain = style == BoxTexture.woodGrain;
      final count = grain ? 14 : 25;
      for (var i = 1; i < count; i++) {
        final y = r.height * i / count;
        final d = grain ? math.sin(i * 2.1) * 17 : 0.0;
        marks
          ..moveTo(0, y)
          ..cubicTo(r.width * .25, y - d, r.width * .65, y + d, r.right, y);
      }
    } else {
      for (var i = 0; i < 62; i++) {
        final pos = Offset(
          r.width * ((i * 71 + 3) % 89) / 89,
          r.height * ((i * 47 + 2) % 97) / 97,
        );
        final radius = style == BoxTexture.stoneGrain ? 1.5 + i % 4 : 1.0;
        marks.addOval(Rect.fromCircle(center: pos, radius: radius));
      }
    }
    final brushed = style == BoxTexture.brushed;
    c.drawPath(
      marks,
      _stroke(
        brushed ? const Color(0x39ffffff) : const Color(0x39060d19),
        brushed ? 1.3 : 2.8,
      )..style = lines ? PaintingStyle.stroke : PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant LightweightBoxPainter old) =>
      transparentBackground != old.transparentBackground ||
      old.prefs != prefs ||
      old.stage != stage ||
      old.action != action;
}

/// Lightweight block-bound REBAL illustration with the existing local style.
class GuidedBlockRebal extends StatefulWidget {
  const GuidedBlockRebal({
    super.key,
    required this.preferences,
    required this.elapsedSeconds,
    required this.playing,
    required this.reducedMotion,
    required this.transparentBackground,
    this.overlayOnly = false,
  });
  final RebalChoices preferences;
  final double elapsedSeconds;
  final bool playing, reducedMotion, transparentBackground, overlayOnly;
  @override
  State<GuidedBlockRebal> createState() => _GuidedBlockRebalState();
}

class _GuidedBlockRebalState extends State<GuidedBlockRebal> {
  bool _smooth = false;
  @override
  void didUpdateWidget(covariant GuidedBlockRebal old) {
    super.didUpdateWidget(old);
    final delta = widget.elapsedSeconds - old.elapsedSeconds;
    _smooth = widget.playing && old.playing && !widget.reducedMotion &&
        widget.preferences.motion && delta >= 0 && delta <= .35;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: widget.elapsedSeconds),
    duration: _smooth && !widget.reducedMotion && widget.preferences.motion
        ? const Duration(milliseconds: 150)
        : Duration.zero,
    builder: (_, seconds, _) => CustomPaint(
      painter: _RebalPainter(
        widget.preferences,
        AlwaysStoppedAnimation(
          widget.reducedMotion || !widget.preferences.motion ? 0 : seconds / 12,
        ),
        !widget.reducedMotion && widget.preferences.motion,
        overlayOnly: widget.overlayOnly,
        transparentBackground: widget.transparentBackground,
      ),
      child: const SizedBox.expand(),
    ),
  );
}

class _RebalPainter extends CustomPainter {
  _RebalPainter(
    this.prefs,
    this.flow,
    this.running, {
    this.renderer,
    this.advanced = false,
    this.onFailure,
    this.sessionSeconds = 12,
    this.phaseOffset = 0,
    this.transparentBackground = false,
    this.overlayOnly = false,
  }) : super(
         repaint: Listenable.merge([
           flow,
           if (!overlayOnly &&
               prefs.representation == Representation.illustrated)
             PracticePlate.watch(prefs.scene.pose),
         ]),
       );
  final RebalChoices prefs;
  final Animation<double> flow;
  final bool running;
  final EnergySceneRenderer? renderer;
  final bool advanced;
  final VoidCallback? onFailure;
  final bool transparentBackground, overlayOnly;
  final double sessionSeconds, phaseOffset;

  @override
  void paint(Canvas canvas, Size size) {
    if (prefs.representation == Representation.none) return;
    final illustrated =
        prefs.representation == Representation.illustrated && !overlayOnly;
    final clockwise = prefs.direction == RebalDirection.leftToRight;
    // Live view passes session progress. Guided playback passes a 12 s phase.
    // The real transport stays untouched when the user changes field speed.
    final phase =
        (phaseOffset + flow.value * sessionSeconds * prefs.scene.speed / 12) %
        1;
    if (advanced && renderer != null && illustrated) {
      try {
        renderer!.paint(
          canvas,
          size,
          settings: prefs.scene,
          phase: phase,
          field: true,
          fieldColor: prefs.visualColor,
          clockwise: clockwise,
          extent: prefs.size.extent,
          vortices: const [],
          transparentBackground: transparentBackground,
        );
        return;
      } catch (_) {
        onFailure?.call();
      }
    }
    paintPracticeScene(
      canvas,
      size,
      settings: prefs.scene,
      phase: phase,
      field: true,
      fieldColor: prefs.visualColor,
      clockwise: clockwise,
      extent: prefs.size.extent,
      vortices: const [],
      showBody: illustrated,
      overlayOnly: overlayOnly,
      transparentBackground: transparentBackground,
    );
  }

  @override
  bool shouldRepaint(covariant _RebalPainter old) =>
      transparentBackground != old.transparentBackground ||
      overlayOnly != old.overlayOnly ||
      old.flow.value != flow.value ||
      old.prefs != prefs ||
      old.running != running ||
      old.advanced != advanced ||
      old.sessionSeconds != sessionSeconds ||
      old.phaseOffset != phaseOffset;
}
