// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'portable_store_access.dart';

const visualPracticeLabsBuild = bool.fromEnvironment(
  'OCF_VISUAL_PRACTICE_LABS',
);

/// The renderer is not an ordinary Preview/Play feature. Both the compile-time
/// switch and the native installed package identity must agree before entry.
Future<bool> installedVisualPracticeLabs() async {
  if (!visualPracticeLabsBuild || !Platform.isAndroid) return false;
  try {
    return await const MethodChannel('org.ocfproject.ocf.preview/files')
            .invokeMethod<bool>('visualPracticeLabsAvailable') ==
        true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

enum BallColor {
  gold,
  white,
  lilac,
  blue,
  green,
  none;

  Color get canvasColor => switch (this) {
    gold => const Color(0xffffce75),
    white => const Color(0xffe4f2ff),
    lilac => const Color(0xffc8a6ff),
    blue => const Color(0xff81cfff),
    green => const Color(0xff8ce1b3),
    none => const Color(0x00000000),
  };
}

enum BallSize { close, open, spacious }

class VisualPracticePreferences {
  const VisualPracticePreferences({
    this.color = BallColor.gold,
    this.size = BallSize.open,
    this.density = 0.5,
    this.motion = true,
  });
  final BallColor color;
  final BallSize size;
  final double density;
  final bool motion;

  VisualPracticePreferences copyWith({
    BallColor? color,
    BallSize? size,
    double? density,
    bool? motion,
  }) => VisualPracticePreferences(
    color: color ?? this.color,
    size: size ?? this.size,
    density: density ?? this.density,
    motion: motion ?? this.motion,
  );

  Map<String, Object> toJson() => {
    'schema': 1,
    'color': color.name,
    'size': size.name,
    'density': density,
    'motion': motion,
    'selection': appearanceSelection(),
  };

  /// Exact versioned appearance subset from OCF visual engine source
  /// 4d1d450: the logical object remains the same across user choices.
  Map<String, Object?> appearanceSelection() => {
    'schema_version': 1,
    'object_id': 'energy-ball-labs',
    'appearance': {
      'kind': 'energy',
      'style': 'surrounding-sphere',
      'material': 'translucent',
      'texture': 'soft-flow',
      'color_rgb': color == BallColor.none
          ? null
          : [color.canvasColor.r, color.canvasColor.g, color.canvasColor.b],
      'opacity': density,
      'roughness': .5,
      'texture_strength': .5,
    },
  };

  static VisualPracticePreferences decode(String text) {
    try {
      final value = jsonDecode(text);
      if (value is! Map<String, dynamic> ||
          value.length != 6 ||
          value['schema'] != 1 ||
          value['density'] is! num ||
          value['motion'] is! bool)
        return const VisualPracticePreferences();
      final density = (value['density'] as num).toDouble();
      if (!density.isFinite || density < 0 || density > 1) {
        return const VisualPracticePreferences();
      }
      final prefs = VisualPracticePreferences(
        color: BallColor.values.byName(value['color'] as String),
        size: BallSize.values.byName(value['size'] as String),
        density: density,
        motion: value['motion'] as bool,
      );
      // This file is not a general importer. Reject mismatched appearance
      // metadata, including unknown or external asset fields.
      if (jsonEncode(value['selection']) !=
          jsonEncode(prefs.appearanceSelection())) {
        return const VisualPracticePreferences();
      }
      return prefs;
    } catch (_) {
      return const VisualPracticePreferences();
    }
  }
}

/// A dedicated, bounded app-private preference file. No asset paths, content
/// URLs, audio, diagnostic records or user-owned recordings are persisted here.
class LocalVisualPracticePreferences {
  const LocalVisualPracticePreferences(this.root);
  final Directory root;
  File get _file => File('${root.path}/visual-practice-labs-v1.json');

  Future<VisualPracticePreferences> load() =>
      PortableStoreAccess.read(root, () async {
        if (await FileSystemEntity.type(_file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await _file.length() > 2048) {
          return const VisualPracticePreferences();
        }
        return VisualPracticePreferences.decode(await _file.readAsString());
      });

  Future<void> save(VisualPracticePreferences value) =>
      PortableStoreAccess.write(root, () async {
        // Refuse a non-regular destination, including symbolic links.
        final type = await FileSystemEntity.type(
          _file.path,
          followLinks: false,
        );
        if (type != FileSystemEntityType.notFound &&
            type != FileSystemEntityType.file) {
          throw const FileSystemException(
            'Visual preferences destination unavailable',
          );
        }
        final stage = await root.createTemp('.visual-practice-');
        try {
          final file = await File('${stage.path}/settings')
              .writeAsString(jsonEncode(value.toJson()), flush: true);
          await file.rename(_file.path);
        } finally {
          await stage.delete(recursive: true);
        }
      });
}

// All currently authored App locales are represented. French is also ready
// here for the independent locale-admission work; this does not activate it.
class VisualPracticeCopy {
  const VisualPracticeCopy(this.language);
  final String language;
  factory VisualPracticeCopy.of(BuildContext context) =>
      VisualPracticeCopy(Localizations.localeOf(context).languageCode);
  String t(String en, String es, String pt, String fr) => switch (language) {
    'es' => es,
    'pt' => pt,
    'fr' => fr,
    _ => en,
  };
  String get title => t(
    'Visual practice (Labs)',
    'Práctica visual (Labs)',
    'Prática visual (Labs)',
    'Pratique visuelle (Labs)',
  );
  String get ball => t(
    'Energy Ball',
    'Esfera de energía',
    'Esfera de energia',
    'Boule d’énergie',
  );
  String get intro => t(
    'Silent, interactive visual study. Begin with a small sun at the heart center, expand it around the whole body, then optionally let it turn. Keep it established or choose to draw it back through the heart. No audio timing or effects are implied. Visualizing an image is optional.',
    'Estudio visual interactivo y silencioso. Comienza con un pequeño sol en el centro del corazón, expándelo alrededor de todo el cuerpo y, si quieres, déjalo girar. Mantenlo establecido o elige recogerlo por el corazón. No se implica sincronización ni efectos de audio. Imaginar una imagen es opcional.',
    'Estudo visual interativo e silencioso. Comece com um pequeno sol no centro do coração, expanda-o ao redor de todo o corpo e, se quiser, deixe-o girar. Mantenha-o estabelecido ou escolha recolhê-lo pelo coração. Não há sincronização nem efeitos de áudio implícitos. Visualizar uma imagem é opcional.',
    'Étude visuelle interactive et silencieuse. Commencez par un petit soleil au centre du cœur, étendez-le autour de tout le corps, puis laissez-le tourner si vous le souhaitez. Gardez-le en place ou choisissez de le ramener par le cœur. Aucun effet ni synchronisation audio n’est suggéré. Imaginer une image reste facultatif.',
  );
  String get color => t('Color', 'Color', 'Cor', 'Couleur');
  String colorName(BallColor c) => switch (c) {
    BallColor.gold => t('Gold', 'Dorado', 'Dourado', 'Or'),
    BallColor.white => t('White', 'Blanco', 'Branco', 'Blanc'),
    BallColor.lilac => t('Lilac', 'Lila', 'Lilás', 'Lilas'),
    BallColor.blue => t('Blue', 'Azul', 'Azul', 'Bleu'),
    BallColor.green => t('Green', 'Verde', 'Verde', 'Vert'),
    BallColor.none => t('No image', 'Sin imagen', 'Sem imagem', 'Sans image'),
  };
  String get size => t(
    'Sphere extent',
    'Tamaño de la esfera',
    'Tamanho da esfera',
    'Taille de la sphère',
  );
  String sizeName(BallSize s) => switch (s) {
    BallSize.close => t('Close', 'Cercana', 'Próxima', 'Proche'),
    BallSize.open => t('Open', 'Amplia', 'Aberta', 'Ouverte'),
    BallSize.spacious => t('Spacious', 'Espaciosa', 'Espaçosa', 'Spacieuse'),
  };
  String get density => t(
    'Visual density',
    'Densidad visual',
    'Densidade visual',
    'Densité visuelle',
  );
  String get motion => t(
    'Allow gentle turning',
    'Permitir giro suave',
    'Permitir rotação suave',
    'Autoriser une rotation douce',
  );
  String get expand => t(
    'Expand around body',
    'Expandir alrededor del cuerpo',
    'Expandir ao redor do corpo',
    'Étendre autour du corps',
  );
  String get turn => t(
    'Turn sphere',
    'Girar esfera',
    'Girar esfera',
    'Faire tourner la sphère',
  );
  String get still =>
      t('Stop turning', 'Detener giro', 'Parar rotação', 'Arrêter la rotation');
  String get retain => t(
    'Keep established',
    'Mantener establecida',
    'Manter estabelecida',
    'Garder en place',
  );
  String get withdraw => t(
    'Draw back through heart',
    'Recoger por el corazón',
    'Recolher pelo coração',
    'Ramener par le cœur',
  );
  String get restart => t(
    'Start a new visual example',
    'Iniciar un nuevo ejemplo visual',
    'Iniciar um novo exemplo visual',
    'Commencer un nouvel exemple visuel',
  );
  String get heart => t(
    'Small sun at heart center',
    'Pequeño sol en el corazón',
    'Pequeno sol no coração',
    'Petit soleil au cœur',
  );
  String get surrounding => t(
    'Whole body surrounded',
    'Todo el cuerpo rodeado',
    'Corpo inteiro envolvido',
    'Corps entier entouré',
  );
  String get withdrawn => t(
    'Visualization withdrawn',
    'Visualización recogida',
    'Visualização recolhida',
    'Visualisation ramenée',
  );
  String get kept => t(
    'Same sphere kept established',
    'Se conserva la misma esfera',
    'A mesma esfera permanece estabelecida',
    'Même sphère gardée en place',
  );
  String get save => t(
    'Save appearance',
    'Guardar apariencia',
    'Salvar aparência',
    'Enregistrer l’apparence',
  );
  String get saved => t(
    'Appearance saved on this device.',
    'Apariencia guardada en este dispositivo.',
    'Aparência salva neste dispositivo.',
    'Apparence enregistrée sur cet appareil.',
  );
  String get failed => t(
    'Could not read or save appearance. Try again.',
    'No se pudo leer o guardar la apariencia. Inténtalo de nuevo.',
    'Não foi possível ler ou salvar a aparência. Tente novamente.',
    'Impossible de lire ou d’enregistrer l’apparence. Réessayez.',
  );
  String get autoMode => t(
    'Automatic example',
    'Ejemplo automático',
    'Exemplo automático',
    'Exemple automatique',
  );
  String get manualMode =>
      t('Manual steps', 'Pasos manuales', 'Etapas manuais', 'Étapes manuelles');
  String get autoHelp => t(
    'Play expands the sphere, then keeps it established and turning if motion is allowed. Pause holds the current view; withdrawal is always your choice.',
    'Reproducir expande la esfera, la mantiene y la gira si se permite el movimiento. Pausar mantiene la vista actual; recogerla es tu decisión.',
    'Reproduzir expande a esfera, mantém e gira se o movimento for permitido. Pausar mantém a vista atual; recolher é sua escolha.',
    'Lire étend la sphère, la garde en place et la fait tourner si le mouvement est autorisé. Pause garde la vue actuelle ; le retrait reste votre choix.',
  );
  String get manualHelp => t(
    'Choose a step, or use Play to start or resume the current visual movement. The sphere stays in place when held.',
    'Elige un paso o usa Reproducir para iniciar o reanudar el movimiento visual actual. La esfera se mantiene al pausarla.',
    'Escolha uma etapa ou use Reproduzir para iniciar ou retomar o movimento visual atual. A esfera permanece ao pausar.',
    'Choisissez une étape ou utilisez Lire pour démarrer ou reprendre le mouvement visuel actuel. La sphère reste en place à l’arrêt.',
  );
  String get play => t('Play', 'Reproducir', 'Reproduzir', 'Lire');
  String get pause => t('Pause', 'Pausar', 'Pausar', 'Pause');
  String get reset => t('Reset', 'Reiniciar', 'Reiniciar', 'Réinitialiser');
  String get expanding => t(
    'Expanding around whole body',
    'Expandiendo alrededor de todo el cuerpo',
    'Expandindo ao redor de todo o corpo',
    'Extension autour de tout le corps',
  );
  String get withdrawing => t(
    'Drawing back through heart',
    'Recogiendo por el corazón',
    'Recolhendo pelo coração',
    'Retour par le cœur',
  );
  String get playing =>
      t('Playing', 'Reproduciendo', 'Reproduzindo', 'Lecture');
  String get paused => t(
    'Paused — visual held',
    'Pausado — vista mantenida',
    'Pausado — imagem mantida',
    'Pause — vue maintenue',
  );
  String get rotating => t(
    'Turning — sphere established',
    'Girando — esfera establecida',
    'Girando — esfera estabelecida',
    'Rotation — sphère en place',
  );
  String get ready => t('Ready', 'Listo', 'Pronto', 'Prêt');
  String get ended => t(
    'Finished — withdrawn',
    'Finalizado — recogida',
    'Concluído — recolhida',
    'Terminé — ramenée',
  );
  String get nextExpand => t(
    'Next: Play to expand the sphere',
    'Siguiente: Reproducir para expandir la esfera',
    'A seguir: Reproduzir para expandir a esfera',
    'Puis : Lire pour étendre la sphère',
  );
  String get nextExpandManual => t(
    'Next: Expand or Play',
    'Siguiente: Expandir o Reproducir',
    'A seguir: Expandir ou Reproduzir',
    'Puis : Étendre ou Lire',
  );
  String get nextExpansionRunning => t(
    'Expansion in progress. Pause to hold it.',
    'Expansión en curso. Pausa para mantenerla.',
    'Expansão em andamento. Pause para manter.',
    'Extension en cours. Pause pour la maintenir.',
  );
  String get nextExpansionPaused => t(
    'Play to resume expansion',
    'Reproducir para continuar la expansión',
    'Reproduzir para retomar a expansão',
    'Lire pour reprendre l’extension',
  );
  String get nextTurning => t(
    'Pause or Keep to hold the sphere; withdrawal is optional.',
    'Pausa o Mantener para conservar la esfera; recogerla es opcional.',
    'Pause ou Manter para conservar a esfera; recolhê-la é opcional.',
    'Pause ou Garder pour maintenir la sphère ; le retrait est facultatif.',
  );
  String get nextHold => t(
    'Play to turn, Keep to hold, or Withdraw.',
    'Reproducir para girar, Mantener o Recoger.',
    'Reproduzir para girar, Manter ou Recolher.',
    'Lire pour tourner, Garder ou Ramener.',
  );
  String get nextHoldStatic => t(
    'Motion is off. Keep established or choose withdrawal.',
    'Movimiento desactivado. Mantén la esfera o elige recogerla.',
    'Movimento desligado. Mantenha a esfera ou escolha recolhê-la.',
    'Mouvement désactivé. Gardez la sphère ou choisissez de la ramener.',
  );
  String get nextWithdrawalRunning => t(
    'Withdrawal in progress. Pause to hold it.',
    'Recogida en curso. Pausa para mantenerla.',
    'Recolhimento em andamento. Pause para manter.',
    'Retour en cours. Pause pour le maintenir.',
  );
  String get nextWithdrawalPaused => t(
    'Play to resume withdrawal',
    'Reproducir para continuar la recogida',
    'Reproduzir para retomar o recolhimento',
    'Lire pour reprendre le retour',
  );
  String get nextReset => t(
    'Reset to start again',
    'Reinicia para volver a empezar',
    'Reinicie para começar novamente',
    'Réinitialisez pour recommencer',
  );
  String get staticMode => t(
    'Motion is off. Play advances to the next still pose; turning stays off.',
    'Movimiento desactivado. Reproducir avanza a la siguiente pose fija; el giro sigue desactivado.',
    'Movimento desligado. Reproduzir avança para a próxima pose fixa; a rotação permanece desligada.',
    'Mouvement désactivé. Lire avance à la prochaine pose fixe ; la rotation reste arrêtée.',
  );
  String get about => t(
    'About this example',
    'Sobre este ejemplo',
    'Sobre este exemplo',
    'À propos de cet exemple',
  );
  String get saving => t(
    'Saving appearance…',
    'Guardando apariencia…',
    'Salvando aparência…',
    'Enregistrement de l’apparence…',
  );
  String get autoSaved => t(
    'Appearance saves automatically.',
    'La apariencia se guarda automáticamente.',
    'A aparência é salva automaticamente.',
    'L’apparence s’enregistre automatiquement.',
  );
  String get explicitSave => t('Save', 'Guardar', 'Salvar', 'Enregistrer');
}

enum BallVisualStage {
  heart,
  expanding,
  surrounding,
  retained,
  withdrawing,
  withdrawn,
}

enum BallExampleMode { automatic, manual }

/// A silent illustration clock, not narrated lesson timing. Play starts or
/// resumes visual movement; Pause freezes both controllers at their positions.
/// Retention is the default. Withdrawal is a separate intentional action.
class VisualPracticeLabsPage extends StatefulWidget {
  const VisualPracticeLabsPage({super.key, required this.store});
  final LocalVisualPracticePreferences store;
  @override
  State<VisualPracticeLabsPage> createState() => _VisualPracticeLabsPageState();
}

class _VisualPracticeLabsPageState extends State<VisualPracticeLabsPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _extent = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 20),
  );
  VisualPracticePreferences _preferences = const VisualPracticePreferences();
  BallVisualStage _stage = BallVisualStage.heart;
  BallExampleMode _mode = BallExampleMode.automatic;
  bool _loading = true, _saving = false, _saved = false, _failed = false;
  bool _playing = false,
      _turning = false,
      _systemStill = false,
      _foreground = true;
  Future<void> _saveTail = Future<void>.value();
  int _saveGeneration = 0;
  bool get _canAnimate =>
      _preferences.motion &&
      !_systemStill &&
      _foreground &&
      _preferences.color != BallColor.none;
  bool get _hasSphere =>
      _stage == BallVisualStage.surrounding ||
      _stage == BallVisualStage.retained;
  bool get _transition =>
      _stage == BallVisualStage.expanding ||
      _stage == BallVisualStage.withdrawing;
  bool get _canPlay =>
      _playing ||
      _stage == BallVisualStage.heart ||
      _transition ||
      (_hasSphere && _canAnimate);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _extent.addStatusListener(_extentStatus);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemStill = MediaQuery.of(context).disableAnimations;
    if (_systemStill) {
      _extent.stop();
      _turn.stop();
      _playing = false;
      _turning = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _pause();
  }

  Future<void> _load() async {
    try {
      final prefs = await widget.store.load();
      if (mounted)
        setState(() {
          _preferences = prefs;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _failed = true;
          _loading = false;
        });
    }
  }

  void _select(VisualPracticePreferences prefs) {
    setState(() {
      _preferences = prefs;
      _failed = false;
      _saved = false;
    });
    if (!_canAnimate) _pause();
    // Serialize immutable snapshots. A queued write survives route disposal;
    // the newest selection wins, and stale completion never reports success.
    unawaited(_save());
  }

  Future<void> _save() {
    final prefs = _preferences, generation = ++_saveGeneration;
    setState(() {
      _saving = true;
      _failed = false;
      _saved = false;
    });
    _saveTail = _saveTail.then((_) async {
      try {
        await widget.store.save(prefs);
        if (mounted && generation == _saveGeneration)
          setState(() {
            _saving = false;
            _saved = true;
          });
      } catch (_) {
        if (mounted && generation == _saveGeneration)
          setState(() {
            _saving = false;
            _failed = true;
          });
      }
    });
    return _saveTail;
  }

  void _pause() {
    _extent.stop();
    _turn.stop();
    if (mounted)
      setState(() {
        _playing = false;
        _turning = false;
      });
  }

  void _startTurn() {
    if (!_canAnimate || !_hasSphere) {
      _pause();
      return;
    }
    _turn.repeat();
    setState(() {
      _playing = true;
      _turning = true;
    });
  }

  void _extentStatus(AnimationStatus status) {
    if (!mounted) return;
    if (_stage == BallVisualStage.expanding &&
        status == AnimationStatus.completed) {
      final automatic = _mode == BallExampleMode.automatic && _playing;
      setState(() {
        _stage = automatic
            ? BallVisualStage.retained
            : BallVisualStage.surrounding;
        _playing = false;
      });
      if (automatic && _canAnimate) _startTurn();
    } else if (_stage == BallVisualStage.withdrawing &&
        status == AnimationStatus.dismissed) {
      setState(() {
        _stage = BallVisualStage.withdrawn;
        _playing = false;
        _turning = false;
      });
    }
  }

  void _resumeTransition() {
    setState(() => _playing = true);
    if (_stage == BallVisualStage.expanding) {
      if (_canAnimate) {
        _extent.animateTo(1, curve: Curves.easeInOut);
      } else {
        _extent.value = 1;
        _extentStatus(AnimationStatus.completed);
      }
    } else if (_stage == BallVisualStage.withdrawing) {
      if (_canAnimate) {
        _extent.animateBack(0, curve: Curves.easeInOut);
      } else {
        _extent.value = 0;
        _extentStatus(AnimationStatus.dismissed);
      }
    }
  }

  void _expand() {
    if (_stage != BallVisualStage.heart) return;
    setState(() => _stage = BallVisualStage.expanding);
    _resumeTransition();
  }

  void _withdraw() {
    if (!_hasSphere) return;
    _pause();
    setState(() => _stage = BallVisualStage.withdrawing);
    _resumeTransition();
  }

  void _retain() {
    if (!_hasSphere) return;
    _pause();
    setState(() => _stage = BallVisualStage.retained);
  }

  void _playPause() {
    if (_playing) {
      _pause();
      return;
    }
    if (_stage == BallVisualStage.heart) {
      _expand();
      return;
    }
    if (_transition) {
      _resumeTransition();
      return;
    }
    if (_hasSphere) _startTurn();
  }

  void _restart() {
    _pause();
    setState(() => _stage = BallVisualStage.heart);
    _extent.value = 0;
    _turn.value = 0;
  }

  void _chooseMode(BallExampleMode mode) {
    if (_mode == mode) return;
    _pause();
    setState(() => _mode = mode);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _extent.removeStatusListener(_extentStatus);
    _extent.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VisualPracticeCopy.of(context);
    final stage = switch (_stage) {
      BallVisualStage.heart => c.heart,
      BallVisualStage.expanding => c.expanding,
      BallVisualStage.surrounding => c.surrounding,
      BallVisualStage.retained => c.kept,
      BallVisualStage.withdrawing => c.withdrawing,
      BallVisualStage.withdrawn => c.withdrawn,
    };
    final status = _stage == BallVisualStage.heart
        ? c.ready
        : _stage == BallVisualStage.withdrawn
        ? c.ended
        : _turning
        ? c.rotating
        : _playing
        ? c.playing
        : c.paused;
    final next = switch (_stage) {
      BallVisualStage.heart =>
        _mode == BallExampleMode.manual ? c.nextExpandManual : c.nextExpand,
      BallVisualStage.expanding =>
        _playing ? c.nextExpansionRunning : c.nextExpansionPaused,
      BallVisualStage.surrounding || BallVisualStage.retained =>
        !_canAnimate
            ? c.nextHoldStatic
            : _turning
            ? c.nextTurning
            : c.nextHold,
      BallVisualStage.withdrawing =>
        _playing ? c.nextWithdrawalRunning : c.nextWithdrawalPaused,
      BallVisualStage.withdrawn => c.nextReset,
    };
    final saveStatus = _saving
        ? c.saving
        : _failed
        ? c.failed
        : _saved
        ? c.saved
        : c.autoSaved;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.ball),
        actions: [
          IconButton(
            key: const Key('visual-save-appearance'),
            tooltip: c.save,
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        stage,
                        key: const Key('visual-current-stage'),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        saveStatus,
                        key: const Key('visual-save-status'),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton.icon(
                          key: const Key('visual-play-pause'),
                          onPressed: _canPlay ? _playPause : null,
                          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                          label: Text(_playing ? c.pause : c.play),
                        ),
                        OutlinedButton.icon(
                          key: const Key('visual-reset'),
                          onPressed: _restart,
                          icon: const Icon(Icons.restart_alt),
                          label: Text(c.reset),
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
              bottom: false,
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final canvasHeight = (constraints.maxHeight * .32)
                      .clamp(94.0, 205.0)
                      .toDouble();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          ChoiceChip(
                            label: Text(c.autoMode),
                            selected: _mode == BallExampleMode.automatic,
                            onSelected: (_) =>
                                _chooseMode(BallExampleMode.automatic),
                          ),
                          ChoiceChip(
                            label: Text(c.manualMode),
                            selected: _mode == BallExampleMode.manual,
                            onSelected: (_) =>
                                _chooseMode(BallExampleMode.manual),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        label: stage,
                        image: true,
                        child: SizedBox(
                          height: canvasHeight,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              key: const Key('visual-practice-canvas'),
                              painter: _BallPainter(
                                _preferences,
                                _extent,
                                _turn,
                                _stage,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(next, key: const Key('visual-next-stage')),
                      if (!_canAnimate &&
                          (_stage == BallVisualStage.heart || _transition))
                        Text(c.staticMode),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (_mode == BallExampleMode.manual)
                            OutlinedButton(
                              onPressed: _stage == BallVisualStage.heart
                                  ? _expand
                                  : null,
                              child: Text(c.expand),
                            ),
                          if (_hasSphere)
                            OutlinedButton(
                              onPressed: _retain,
                              child: Text(c.retain),
                            ),
                          if (_hasSphere)
                            OutlinedButton(
                              onPressed: _withdraw,
                              child: Text(c.withdraw),
                            ),
                        ],
                      ),
                      ExpansionTile(
                        title: Text(c.about),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              _mode == BallExampleMode.automatic
                                  ? c.autoHelp
                                  : c.manualHelp,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(c.intro),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(c.color),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final color in BallColor.values)
                            ChoiceChip(
                              label: Text(c.colorName(color)),
                              selected: _preferences.color == color,
                              onSelected: (_) =>
                                  _select(_preferences.copyWith(color: color)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(c.size),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final size in BallSize.values)
                            ChoiceChip(
                              label: Text(c.sizeName(size)),
                              selected: _preferences.size == size,
                              onSelected: (_) =>
                                  _select(_preferences.copyWith(size: size)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(c.density),
                      Slider(
                        value: _preferences.density,
                        divisions: 10,
                        label: '${(_preferences.density * 100).round()}%',
                        semanticFormatterCallback: (v) =>
                            '${(v * 100).round()}%',
                        onChanged: (v) =>
                            _select(_preferences.copyWith(density: v)),
                      ),
                      SwitchListTile(
                        title: Text(c.motion),
                        value: _preferences.motion,
                        onChanged: (v) =>
                            _select(_preferences.copyWith(motion: v)),
                      ),
                      OutlinedButton(
                        onPressed: _saving ? null : _save,
                        child: Text(c.save),
                      ),
                    ],
                  );
                },
              ),
            ),
    );
  }
}

/// Stylized, low-cost 2D projection of one surrounding sphere, not a handheld
/// object. Uses only bounded procedural canvas primitives and no GPU compute.
class _BallPainter extends CustomPainter {
  _BallPainter(this.prefs, this.extent, this.turn, this.stage)
    : super(repaint: Listenable.merge([extent, turn]));
  final VisualPracticePreferences prefs;
  final Animation<double> extent, turn;
  final BallVisualStage stage;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height);
    final center = size.center(Offset.zero);
    final heart = center - Offset(0, unit * .026);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      Paint()..color = const Color(0xff121d2e),
    );
    if (prefs.color == BallColor.none) return;
    final hue = prefs.color.canvasColor;
    final p = extent.value;
    final sphereCenter = Offset.lerp(heart, center, p)!;
    final fullRadius =
        unit *
        switch (prefs.size) {
          BallSize.close => .31,
          BallSize.open => .37,
          BallSize.spacious => .45,
        };
    final radius = unit * .022 + (fullRadius - unit * .022) * p;
    final sphere = Rect.fromCircle(center: sphereCenter, radius: radius);
    final alpha = (.12 + .22 * prefs.density);
    if (p > 0 || stage != BallVisualStage.withdrawn) {
      canvas.drawCircle(
        sphereCenter,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              hue.withValues(alpha: p == 0 ? .9 : alpha * .2),
              hue.withValues(alpha: alpha * .25),
              hue.withValues(alpha: alpha),
            ],
            stops: const [0, .72, 1],
          ).createShader(sphere),
      );
      canvas.drawCircle(
        sphereCenter,
        radius,
        Paint()
          ..color = hue.withValues(alpha: .35 + prefs.density * .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    // Still seated person remains at the center; no rotation of the body.
    final person = Paint()
      ..color = const Color(0xff9fb9c9)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = unit * .034;
    canvas.drawCircle(center - Offset(0, unit * .176), unit * .044, person);
    final body = Path()
      ..moveTo(center.dx, center.dy - unit * .108)
      ..lineTo(center.dx, center.dy + unit * .07)
      ..moveTo(center.dx - unit * .103, center.dy + unit * .015)
      ..lineTo(center.dx, center.dy - unit * .065)
      ..lineTo(center.dx + unit * .103, center.dy + unit * .015)
      ..moveTo(center.dx, center.dy + unit * .07)
      ..quadraticBezierTo(
        center.dx - unit * .16,
        center.dy + unit * .055,
        center.dx - unit * .103,
        center.dy + unit * .141,
      )
      ..quadraticBezierTo(
        center.dx,
        center.dy + unit * .18,
        center.dx + unit * .103,
        center.dy + unit * .141,
      )
      ..quadraticBezierTo(
        center.dx + unit * .16,
        center.dy + unit * .055,
        center.dx,
        center.dy + unit * .07,
      );
    canvas.drawPath(body, person);
    if (p == 0 && stage != BallVisualStage.withdrawn) {
      canvas.drawCircle(heart, unit * .023, Paint()..color = hue);
    }
    if (p > .3) {
      // A softly curved texture on the sphere, not a wire cage or flashing.
      canvas.save();
      canvas.clipPath(Path()..addOval(sphere));
      final phase = turn.value * 2 * math.pi;
      for (var i = 0; i < 5; i++) {
        final angle = phase + i * 2 * math.pi / 5;
        final offset = math.sin(angle) * radius * .57;
        final curve = Path()
          ..moveTo(sphereCenter.dx + offset, sphere.top)
          ..quadraticBezierTo(
            sphereCenter.dx + math.cos(angle) * radius * 1.2,
            sphereCenter.dy,
            sphereCenter.dx - offset,
            sphere.bottom,
          );
        canvas.drawPath(
          curve,
          Paint()
            ..color = hue.withValues(alpha: alpha * .65 * p)
            ..style = PaintingStyle.stroke
            ..strokeWidth = radius * .13
            ..strokeCap = StrokeCap.round
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * .065),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BallPainter old) =>
      old.prefs != prefs || old.stage != stage;
}
