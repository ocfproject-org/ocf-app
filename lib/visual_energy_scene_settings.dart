// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

enum HumanoidPose { seated, standing, supine }

enum SceneQuality { auto, high, simple }

enum FieldStyle { ribbons, threads }

enum OverlayColor { teal, white, lilac }

/// Local UI appearance only. No arbitrary asset paths, script, or session data.
class EnergySceneSettings {
  const EnergySceneSettings({
    this.pose = HumanoidPose.seated,
    this.quality = SceneQuality.auto,
    this.style = FieldStyle.ribbons,
    this.speed = 1,
    this.overlay = false,
    this.overlayColor = OverlayColor.teal,
    this.clockwise = false,
    this.extent = 1.0,
  });
  final HumanoidPose pose;
  final SceneQuality quality;
  final FieldStyle style;
  final double speed, extent;
  final bool overlay, clockwise;
  final OverlayColor overlayColor;

  EnergySceneSettings copyWith({
    HumanoidPose? pose,
    SceneQuality? quality,
    FieldStyle? style,
    double? speed,
    double? extent,
    bool? overlay,
    bool? clockwise,
    OverlayColor? overlayColor,
  }) => EnergySceneSettings(
    pose: pose ?? this.pose,
    quality: quality ?? this.quality,
    style: style ?? this.style,
    speed: speed ?? this.speed,
    extent: extent ?? this.extent,
    overlay: overlay ?? this.overlay,
    clockwise: clockwise ?? this.clockwise,
    overlayColor: overlayColor ?? this.overlayColor,
  );

  Color get fieldColor => switch (overlayColor) {
    OverlayColor.teal => const Color(0xff81f0dc),
    OverlayColor.white => const Color(0xfff3f4ff),
    OverlayColor.lilac => const Color(0xffc7a6ff),
  };

  Map<String, Object> toJson() => {
    'pose': pose.name,
    'quality': quality.name,
    'style': style.name,
    'speed': speed,
    'overlay': overlay,
    'overlayColor': overlayColor.name,
    'clockwise': clockwise,
    'extent': extent,
  };

  static EnergySceneSettings decode(Object? value) {
    if (value is! Map<String, dynamic> || value.length != 8) {
      throw const FormatException('Invalid 3D appearance');
    }
    final speed = (value['speed'] as num).toDouble();
    final extent = (value['extent'] as num).toDouble();
    if (!speed.isFinite ||
        speed < .5 ||
        speed > 1.5 ||
        !extent.isFinite ||
        extent < 1 ||
        extent > 2) {
      throw const FormatException('Invalid 3D appearance bounds');
    }
    return EnergySceneSettings(
      pose: HumanoidPose.values.byName(value['pose'] as String),
      quality: SceneQuality.values.byName(value['quality'] as String),
      style: FieldStyle.values.byName(value['style'] as String),
      speed: speed,
      extent: extent,
      overlay: value['overlay'] as bool,
      overlayColor: OverlayColor.values.byName(value['overlayColor'] as String),
      clockwise: value['clockwise'] as bool,
    );
  }
}

/// Bounded, one-way performance fallback: do not repeatedly switch visual
/// quality during a practice. Timings are local only; no capability claim from
/// platform identity, GPU model, or a single slow frame.
class SceneFrameBudget {
  final List<int> _recent = [];
  bool fallback = false;
  bool record(int microseconds) {
    if (fallback) return true;
    _recent.add(microseconds);
    if (_recent.length > 12) _recent.removeAt(0);
    if (_recent.length == 12 && _recent.where((v) => v > 33000).length >= 8) {
      fallback = true;
    }
    return fallback;
  }

  void reset() {
    _recent.clear();
    fallback = false;
  }
}

typedef SceneTranslation = String Function(
  String en,
  String es,
  String pt,
  String fr,
);

/// Flutter owns the final compositing backend. Auto watches actual frame
/// timing while running; Explicit 3D does not force a slow device into Auto.
class AdaptiveEnergyView extends StatefulWidget {
  const AdaptiveEnergyView({
    super.key,
    required this.quality,
    required this.running,
    required this.t,
    required this.builder,
    this.autoFallback,
  });
  final SceneQuality quality;
  final bool running;
  final SceneTranslation t;
  final Widget Function(bool useAdvanced, VoidCallback failed) builder;

  /// Test/embedding override for a renderer known to be unavailable.
  final bool? autoFallback;
  @override
  State<AdaptiveEnergyView> createState() => _AdaptiveEnergyViewState();
}

class _AdaptiveEnergyViewState extends State<AdaptiveEnergyView> {
  final _budget = SceneFrameBudget();
  bool _failed = false;
  bool _registered = false;
  bool get _advanced =>
      !_failed &&
      widget.autoFallback != true &&
      widget.quality != SceneQuality.simple &&
      (widget.quality != SceneQuality.auto || !_budget.fallback);
  void _sync() {
    final want =
        widget.running && widget.quality == SceneQuality.auto && _advanced;
    if (want == _registered) return;
    _registered = want;
    if (want) {
      SchedulerBinding.instance.addTimingsCallback(_timings);
    } else {
      SchedulerBinding.instance.removeTimingsCallback(_timings);
    }
  }

  void _timings(List<FrameTiming> frames) {
    if (!mounted ||
        !widget.running ||
        ModalRoute.of(context)?.isCurrent == false ||
        !TickerMode.valuesOf(context).enabled)
      return;
    for (final f in frames) {
      if (_budget.record(f.totalSpan.inMicroseconds)) {
        if (mounted) setState(() {});
        _sync();
        return;
      }
    }
  }

  void _rendererFailed() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _failed) return;
      setState(() => _failed = true);
      _sync();
    });
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant AdaptiveEnergyView old) {
    super.didUpdateWidget(old);
    if (widget.quality != old.quality) {
      _budget.reset();
      _failed = false;
    }
    _sync();
  }

  @override
  void dispose() {
    if (_registered) SchedulerBinding.instance.removeTimingsCallback(_timings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      widget.builder(_advanced, _rendererFailed),
      if (!_advanced && widget.quality != SceneQuality.simple)
        Text(
          widget.t(
            'Simple view active',
            'Vista sencilla activa',
            'Vista simples ativa',
            'Vue simple active',
          ),
          key: const Key('energy-render-fallback'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
    ],
  );
}

class EnergySceneControls extends StatelessWidget {
  const EnergySceneControls({
    super.key,
    required this.settings,
    required this.onChange,
    required this.t,
    this.chakra = false,
    this.showSpeed = true,
  });
  final EnergySceneSettings settings;
  final ValueChanged<EnergySceneSettings>? onChange;
  final SceneTranslation t;
  final bool chakra;
  final bool showSpeed;
  Widget _choices<T>(
    String heading,
    List<T> values,
    T selection,
    String Function(T) label,
    void Function(T) apply,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(heading),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final value in values)
            ChoiceChip(
              label: Text(label(value)),
              selected: selection == value,
              onSelected: onChange == null ? null : (_) => apply(value),
            ),
        ],
      ),
      const SizedBox(height: 12),
    ],
  );
  void emit(EnergySceneSettings s) => onChange?.call(s);
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _choices(
        t(
          'Body posture',
          'Postura corporal',
          'Postura corporal',
          'Posture du corps',
        ),
        HumanoidPose.values,
        settings.pose,
        (v) => switch (v) {
          HumanoidPose.seated => t('Seated', 'Sentada', 'Sentada', 'Assise'),
          HumanoidPose.standing => t('Standing', 'De pie', 'Em pé', 'Debout'),
          HumanoidPose.supine => t(
            'Lying down',
            'Acostada',
            'Deitada',
            'Allongée',
          ),
        },
        (v) => emit(settings.copyWith(pose: v)),
      ),
      _choices(
        t(
          'Rendering quality',
          'Calidad de imagen',
          'Qualidade da imagem',
          'Qualité de rendu',
        ),
        SceneQuality.values,
        settings.quality,
        (v) => switch (v) {
          SceneQuality.auto => t('Auto', 'Auto', 'Auto', 'Auto'),
          SceneQuality.high => t(
            'Detailed 3D',
            '3D detallado',
            '3D detalhado',
            '3D détaillée',
          ),
          SceneQuality.simple => t('Simple', 'Sencilla', 'Simples', 'Simple'),
        },
        (v) => emit(settings.copyWith(quality: v)),
      ),
      ExpansionTile(
        title: Text(
          t(
            '3D model attribution',
            'Créditos del modelo 3D',
            'Créditos do modelo 3D',
            'Crédits du modèle 3D',
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              t(
                'Opal by OCF uses the Stillwater poses. The legacy model uses geometry adapted from MakeHuman Community MPFB core assets, CC0 1.0. Base mesh credits: Data Collection AB, Joel Palmius and Jonas Hauquier. Pinned source: github.com/makehumancommunity/mpfb2 (30c159e).',
                'Opal de OCF usa las posturas de Stillwater. El modelo anterior incluye geometría adaptada de recursos básicos MPFB de MakeHuman Community, CC0 1.0. Créditos de la malla: Data Collection AB, Joel Palmius y Jonas Hauquier. Fuente: github.com/makehumancommunity/mpfb2 (30c159e).',
                'Opal da OCF usa as posturas do Stillwater. O modelo anterior utiliza geometria adaptada dos recursos básicos MPFB da MakeHuman Community, CC0 1.0. Créditos da malha: Data Collection AB, Joel Palmius e Jonas Hauquier. Fonte: github.com/makehumancommunity/mpfb2 (30c159e).',
                'Opal d’OCF utilise les postures de Stillwater. Le modèle précédent utilise une géométrie adaptée des ressources de base MPFB de MakeHuman Community, CC0 1.0. Crédits du maillage : Data Collection AB, Joel Palmius et Jonas Hauquier. Source : github.com/makehumancommunity/mpfb2 (30c159e).',
              ),
            ),
          ),
        ],
      ),
      _choices(
        t(
          'Field style',
          'Estilo del campo',
          'Estilo do campo',
          'Style du champ',
        ),
        FieldStyle.values,
        settings.style,
        (v) => switch (v) {
          FieldStyle.ribbons => t(
            'Silky ribbons',
            'Cintas sedosas',
            'Fitas sedosas',
            'Rubans soyeux',
          ),
          FieldStyle.threads => t(
            'Fine strands',
            'Hilos finos',
            'Fios finos',
            'Fils fins',
          ),
        },
        (v) => emit(settings.copyWith(style: v)),
      ),
      if (showSpeed) ...[
      Text(
        t(
          'Flow speed',
          'Velocidad de flujo',
          'Velocidade do fluxo',
          'Vitesse du flux',
        ),
      ),
      Slider(
        value: settings.speed,
        min: .5,
        max: 1.5,
        divisions: 4,
        label: '${settings.speed.toStringAsFixed(2)}×',
        onChanged: onChange == null
            ? null
            : (v) => emit(settings.copyWith(speed: v)),
      ),
      ],
      if (chakra) ...[
        SwitchListTile(
          title: Text(
            t(
              'Show REBAL around all seven',
              'Mostrar REBAL alrededor de los siete',
              'Mostrar REBAL ao redor dos sete',
              'Afficher le REBAL autour des sept',
            ),
          ),
          value: settings.overlay,
          onChanged: onChange == null
              ? null
              : (v) => emit(settings.copyWith(overlay: v)),
        ),
        if (settings.overlay) ...[
          _choices(
            t(
              'REBAL color',
              'Color de REBAL',
              'Cor do REBAL',
              'Couleur du REBAL',
            ),
            OverlayColor.values,
            settings.overlayColor,
            (v) => switch (v) {
              OverlayColor.teal => t(
                'Turquoise',
                'Turquesa',
                'Turquesa',
                'Turquoise',
              ),
              OverlayColor.white => t('White', 'Blanco', 'Branco', 'Blanc'),
              OverlayColor.lilac => t('Lilac', 'Lila', 'Lilás', 'Lilas'),
            },
            (v) => emit(settings.copyWith(overlayColor: v)),
          ),
          SwitchListTile(
            title: Text(
              t(
                'Reverse lateral circulation',
                'Invertir circulación lateral',
                'Inverter circulação lateral',
                'Inverser la circulation latérale',
              ),
            ),
            value: settings.clockwise,
            onChanged: onChange == null
                ? null
                : (v) => emit(settings.copyWith(clockwise: v)),
          ),
          Text(
            t(
              'Field extent',
              'Extensión del campo',
              'Extensão do campo',
              'Étendue du champ',
            ),
          ),
          Slider(
            value: settings.extent,
            min: 1,
            max: 2,
            divisions: 4,
            onChanged: onChange == null
                ? null
                : (v) => emit(settings.copyWith(extent: v)),
          ),
        ],
      ],
    ],
  );
}
