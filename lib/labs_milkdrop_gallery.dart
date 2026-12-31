// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';

import 'listening_help.dart';

const _bridge = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
const labsOriginalMotion = bool.fromEnvironment('OCF_LABS_ORIGINAL_MOTION');
const _motionChoice = MethodChannel('org.ocfproject.ocf.labs/original-motion');

/// An installed cache or previous preset choice does not imply consent.
Future<bool> labsOriginalMotionAccepted() async {
  try {
    return await _motionChoice.invokeMethod<bool>('accepted') == true;
  } on Object {
    return false;
  }
}

Future<void> rememberLabsOriginalMotionChoice() async {
  try {
    await _motionChoice.invokeMethod<void>('accept');
  } on Object {
    // The person explicitly chose to start this viewer. Ask again after
    // recreation if the device could not retain that choice.
  }
}

Future<bool> askLabsOriginalMotion(BuildContext context) async {
  final copy = _Copy.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(copy.motionTitle),
          content: Text(copy.motionDisclosure),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(copy.motionNotNow),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(copy.motionStart),
            ),
          ],
        ),
      ) ==
      true;
}

Future<List<String>> labsOriginalPresetNames() async {
  try {
    final state = _Status.parse(
      await _bridge.invokeMapMethod<Object?, Object?>('status'),
    );
    return state.names;
  } on Object {
    return const [];
  }
}

/// Lists the verified original MilkDrop catalog and returns a name from it.
///
/// This route does not activate a preset. The caller must ask the native
/// renderer to validate and load the selected name before updating playback UI.
Future<String?> showLabsMilkDropGallery(
  BuildContext context, {
  Future<bool> Function()? closeReaderBeforeRemove,
}) => Navigator.of(context).push<String>(
  MaterialPageRoute<String>(
    builder: (_) => _MilkDropGallery(
      closeReaderBeforeRemove: closeReaderBeforeRemove,
    ),
  ),
);

/// True only when the private native pack backend responds.
Future<bool> labsMilkDropGalleryAvailable() async {
  try {
    final state = await _bridge.invokeMapMethod<Object?, Object?>('status');
    _Status.parse(state);
    return state != null;
  } on Object {
    return false;
  }
}

const labsOriginalRotationIntervals = [0, 30, 60, 120];

bool _startingOriginalDownload = false;
Object? _originalDownloadObserver;

/// Capture the app messenger, not a viewer/gallery context that can disappear.
VoidCallback labsOriginalDownloadNotice(BuildContext context) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final message = _Copy.of(context).readyOffline;
  return () {
    if (messenger?.mounted ?? false) {
      messenger!.showSnackBar(SnackBar(content: Text(message)));
    }
  };
}

Future<void> _requestOriginalDownload(VoidCallback onCompleted) async {
  if (_startingOriginalDownload) return;
  _startingOriginalDownload = true;
  try {
    final accepted = await _bridge
        .invokeMethod<Object?>('downloadOriginal')
        .timeout(const Duration(seconds: 4));
    // An older backend can still prepare the pack, but without an explicit
    // start acknowledgement there is no proof this press caused a transfer.
    if (accepted != true) return;
    final observer = Object();
    _originalDownloadObserver = observer;
    unawaited(_observeOriginalDownload(observer, onCompleted));
  } finally {
    _startingOriginalDownload = false;
  }
}

Future<void> _observeOriginalDownload(
  Object observer,
  VoidCallback onCompleted,
) async {
  try {
    // Native install is app-owned. Observe only, even if every requesting
    // page has left. Never reopen a viewer or retry a terminal state here.
    for (var tick = 0; tick < 160; tick++) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!identical(_originalDownloadObserver, observer)) return;
      final status = _Status.parse(
        await _bridge
            .invokeMapMethod<Object?, Object?>('status')
            .timeout(const Duration(seconds: 4)),
      );
      if (!identical(_originalDownloadObserver, observer)) return;
      if (status.phase == _Phase.ready) onCompleted();
      if (status.phase != _Phase.working) return;
    }
  } on Object {
    // A failed or unavailable status must not look like a completed download.
  } finally {
    if (identical(_originalDownloadObserver, observer)) {
      _originalDownloadObserver = null;
    }
  }
}

Future<({List<String> names, String? last, int? rotationSeconds})?>
prepareLabsOriginals({
  required bool Function() active,
  required void Function(double?) progress,
  required bool retry,
  required VoidCallback onDownloadCompleted,
}) async {
  var requested = false;
  try {
    for (var tick = 0; tick < 250 && active(); tick++) {
      final status = _Status.parse(
        await _bridge.invokeMapMethod<Object?, Object?>('status'),
      );
      if (!active()) return null;
      if (status.phase == _Phase.ready) {
        String? last;
        try {
          last = await _bridge.invokeMethod<String>('lastOriginal');
        } on Object {
          // History is optional; opening the local pack still works.
        }
        int? seconds;
        try {
          seconds = await _bridge.invokeMethod<int>('originalRotation');
        } on Object {
          // Retain the default when the saved preference cannot be read.
        }
        return (
          names: status.names,
          last: last,
          rotationSeconds: labsOriginalRotationIntervals.contains(seconds)
              ? seconds
              : null,
        );
      }
      if (status.phase == _Phase.unavailable ||
          (status.phase == _Phase.error && (!retry || requested))) {
        return null;
      }
      if (status.phase == _Phase.missing || status.phase == _Phase.error) {
        if (requested) return null;
        requested = true;
        await _requestOriginalDownload(onDownloadCompleted);
      }
      if (!active()) return null;
      progress(status.total > 0 ? status.bytes / status.total : null);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  } on Object {
    // The inline viewer offers a retry when the request failed or timed out.
  }
  return null;
}

Future<void> rememberLabsOriginal(String name) async {
  try {
    await _bridge.invokeMethod<void>('rememberOriginal', {'name': name});
  } on Object {
    // A preference write is not a rendering prerequisite.
  }
}

Future<void> rememberLabsOriginalRotation(int seconds) async {
  if (!labsOriginalRotationIntervals.contains(seconds)) return;
  try {
    await _bridge.invokeMethod<void>('rememberOriginalRotation', {
      'seconds': seconds,
    });
  } on Object {
    // Keep the explicit choice for this viewer even if saving it failed.
  }
}

String labsOriginalGettingReady(BuildContext context) => _Copy.of(context)
    ._text(
      'Getting MilkDrop presets ready…',
      'Preparando los ajustes de MilkDrop…',
      'Preparando as predefinições do MilkDrop…',
    "Préparation des préréglages MilkDrop…", "正在准备 MilkDrop 预设…",
    );

String labsOriginalRetry(BuildContext context) => _Copy.of(context)._text(
  'Retry MilkDrop setup',
  'Reintentar la preparación de MilkDrop',
  'Tentar configurar o MilkDrop novamente',
    "Réessayer la configuration de MilkDrop", "重试 MilkDrop 设置",
);

String labsMilkDropGalleryLabel(BuildContext context) =>
    _Copy.of(context).title;

String labsMilkDropLoadFailure(BuildContext context) =>
    _Copy.of(context).loadFailure;

String labsMilkDropStillLabel(BuildContext context) =>
    _Copy.of(context).stillPreview;

enum _Phase { missing, working, ready, error, unavailable }

class _Status {
  const _Status(
    this.phase, {
    this.names = const [],
    this.bytes = 0,
    this.total = 0,
    this.canRemove = false,
  });

  factory _Status.parse(Map<Object?, Object?>? value) {
    if (value == null) return const _Status(_Phase.unavailable);
    final phase = switch (value['state']) {
      'missing' => _Phase.missing,
      'working' => _Phase.working,
      'ready' => _Phase.ready,
      'error' => _Phase.error,
      _ => throw const FormatException('Invalid MilkDrop pack state'),
    };
    if (phase == _Phase.ready) {
      final raw = value['names'];
      if (raw is! List || raw.isEmpty || raw.length > 20000) {
        throw const FormatException('Invalid MilkDrop pack catalog');
      }
      final validName = RegExp(r'[\x00-\x1f]');
      final keys = <String>{};
      final names = <String>[];
      for (final name in raw) {
        if (name is! String ||
            name.trim().isEmpty ||
            name.length > 512 ||
            name.contains(validName) ||
            !keys.add(name)) {
          throw const FormatException('Invalid MilkDrop pack entry');
        }
        names.add(name);
      }
      return _Status(
        phase,
        names: List.unmodifiable(names),
        canRemove: value['canRemove'] == true,
      );
    }
    final bytes = value['completedBytes'];
    final total = value['totalBytes'];
    if (phase == _Phase.working &&
        bytes is int &&
        total is int &&
        bytes >= 0 &&
        total > 0 &&
        bytes <= total) {
      return _Status(phase, bytes: bytes, total: total);
    }
    return _Status(phase);
  }

  final _Phase phase;
  final List<String> names;
  final int bytes;
  final int total;
  final bool canRemove;
}

class _MilkDropGallery extends StatefulWidget {
  const _MilkDropGallery({this.closeReaderBeforeRemove});
  final Future<bool> Function()? closeReaderBeforeRemove;

  @override
  State<_MilkDropGallery> createState() => _MilkDropGalleryState();
}

class _MilkDropGalleryState extends State<_MilkDropGallery> {
  _Status? _status;
  Timer? _poll;
  bool _acting = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    _poll?.cancel();
    _Status next;
    try {
      next = _Status.parse(
        await _bridge.invokeMapMethod<Object?, Object?>('status'),
      );
    } on MissingPluginException {
      next = const _Status(_Phase.unavailable);
    } on Object {
      next = const _Status(_Phase.error);
    }
    if (!mounted) return;
    setState(() => _status = next);
    if (next.phase == _Phase.working) {
      _poll = Timer(
        const Duration(milliseconds: 700),
        () => unawaited(_refresh()),
      );
    }
  }

  Future<void> _change({required bool remove}) async {
    if (_acting || _status?.phase == _Phase.working) return;
    final copy = _Copy.of(context);
    setState(() => _acting = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(remove ? copy.remove : copy.download),
          content: Text(
            remove
                ? (_status?.canRemove == false &&
                        widget.closeReaderBeforeRemove != null
                    ? copy.removeWithViewerConfirm
                    : copy.removeConfirm)
                : copy.downloadConfirm,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(remove ? copy.remove : copy.download),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      if (remove) {
        if (_status?.canRemove == false) {
          final close = widget.closeReaderBeforeRemove;
          if (close == null || !await close()) {
            throw StateError('Could not release the active visualizer.');
          }
        }
        final removed = await _bridge.invokeMethod<Object?>('removeOriginal');
        if (removed == false) throw StateError('Could not remove the preset cache.');
      } else {
        await _requestOriginalDownload(labsOriginalDownloadNotice(context));
      }
      if (mounted) await _refresh();
    } on MissingPluginException {
      if (mounted) setState(() => _status = const _Status(_Phase.unavailable));
    } on Object {
      if (mounted) setState(() => _status = const _Status(_Phase.error));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = _Copy.of(context);
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.title),
        actions: [
          IconButton(
            tooltip: copy.help,
            icon: const Icon(Icons.help_outline),
            onPressed: () => unawaited(
              showLabsMilkDropHelp(
                context,
                title: copy.title,
                usage: [
                  labsOriginalMotion ? copy.setupHelp : copy.description,
                  copy.selectHelp,
                  copy.fullscreenHelp,
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: status?.phase == _Phase.ready
            ? _catalog(copy, status!)
            : _notice(copy, status),
      ),
    );
  }

  Widget _catalog(_Copy copy, _Status status) {
    final names = status.names;
    final query = _query.trim().toLowerCase();
    final matched = query.isEmpty
        ? names
        : names.where((name) => name.toLowerCase().contains(query)).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TelevisionSearchField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: copy.search,
            ),
            textInputAction: TextInputAction.search,
            onChanged: (query) => setState(() => _query = query),
          ),
        ),
        if (matched.isEmpty)
          Expanded(child: Center(child: Text(copy.noMatches)))
        else
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: matched.length,
              itemBuilder: (context, index) {
                final name = matched[index];
                return ListTile(
                  title: Text(name),
                  onTap: _acting ? null : () => Navigator.of(context).pop(name),
                );
              },
            ),
          ),
        if (status.canRemove || widget.closeReaderBeforeRemove != null)
          TextButton(
            onPressed: _acting ? null : () => unawaited(_change(remove: true)),
            child: Text(copy.remove),
          ),
      ],
    );
  }

  Widget _notice(_Copy copy, _Status? status) {
    final progress = status != null && status.total > 0
        ? status.bytes / status.total
        : null;
    final phase = status?.phase;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (phase == null || phase == _Phase.working) ...[
          Text(phase == null ? copy.checking : copy.working),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: progress,
            semanticsLabel: copy.working,
          ),
        ] else if (phase == _Phase.unavailable) ...[
          Text(copy.unavailable),
        ] else ...[
          Text(phase == _Phase.error ? copy.error : copy.description),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton(
              onPressed: _acting
                  ? null
                  : () => unawaited(_change(remove: false)),
              child: Text(copy.download),
            ),
          ),
        ],
      ],
    );
  }
}

// Eyes Open copy, shown only from the optional gallery.
class _Copy {
  const _Copy(this.locale);

  factory _Copy.of(BuildContext context) =>
      _Copy(Localizations.localeOf(context).toLanguageTag() == 'zh-Hans'
          ? 'zh-Hans' : Localizations.localeOf(context).languageCode);

  final String locale;
  String _text(String en, String es, String pt, String fr, String zh) => switch (locale) {
    'es' => es,
    'pt' => pt,
    'fr' => fr,
    'zh-Hans' => zh,
    _ => en,
  };

  String get motionTitle => _text(
    'Original visuals can flash rapidly',
    'Las imágenes originales pueden parpadear rápidamente',
    'Os visuais originais podem piscar rapidamente',
    "Les visuels originaux peuvent produire des flashs rapides", "原始视觉效果可能快速闪烁",
  );
  String get motionDisclosure => _text(
    'The Visualizer is optional. If the presets are missing, starting downloads about 5 MB from projectM on GitHub for offline use.',
    'El Visualizador es opcional. Si faltan los ajustes, al iniciar se descargan unos 5 MB de projectM en GitHub para usarlos sin conexión.',
    'O Visualizador é opcional. Se as predefinições estiverem faltando, iniciar baixa cerca de 5 MB do projectM no GitHub para uso offline.',
    "Le Visualiseur est facultatif. Si les préréglages manquent, le démarrage télécharge environ 5 Mo depuis projectM sur GitHub pour une utilisation hors ligne.", "可视化器为可选功能。如果缺少预设，启动时会从 GitHub 上的 projectM 下载约 5 MB，以供离线使用。",
  );
  String get motionNotNow => _text('Not now', 'Ahora no', 'Agora não', "Pas maintenant", "暂不使用");
  String get motionStart =>
      _text('Start visuals', 'Iniciar imágenes', 'Iniciar visuais', "Démarrer les visuels", "启动视觉效果");
  String get title => _text(
    'Original MilkDrop presets',
    'Ajustes originales de MilkDrop',
    'Predefinições originais do MilkDrop',
    "Préréglages Original MilkDrop", "Original MilkDrop 预设",
  );
  String get loadFailure => _text(
    'This preset could not be opened. The previous preset is still active.',
    'No se pudo abrir este ajuste. El ajuste anterior sigue activo.',
    'Não foi possível abrir esta predefinição. A anterior continua ativa.',
    "Impossible d’ouvrir ce préréglage. Le précédent reste actif.", "无法打开此预设。此前的预设仍处于活动状态。",
  );
  String get help =>
      _text('Preset help', 'Ayuda de ajustes', 'Ajuda de predefinições', "Aide sur les préréglages", "预设帮助");
  String get stillPreview =>
      _text('Still preview', 'Vista fija', 'Prévia estática', "Aperçu fixe", "静态预览");
  String get selectHelp => labsOriginalMotion
      ? _text(
          'Choose a preset to start the original animation and rotate through the pack. Some presets flash rapidly. You can pause animation or turn rotation off. If your build offers Visual source, Audio, Independent signal and Focus profile reference may react differently to a preset. Measured stereo follows a single reliable pair or a chosen measured layer; when uncertain it uses labeled independent motion. Smooth flow uses its own animation instead of a MilkDrop preset.',
          'Elige un ajuste para iniciar la animación original y recorrer la colección. Algunos ajustes parpadean rápidamente. Puedes pausar la animación o desactivar la rotación. Si tu versión ofrece Fuente visual, Audio, Señal independiente y Referencia de perfil Focus pueden reaccionar de forma distinta a un ajuste. Estéreo medido sigue un único par fiable o una capa medida elegida; si hay incertidumbre, usa movimiento independiente identificado como tal. Flujo suave usa su propia animación en vez de un ajuste de MilkDrop.',
          'Escolha uma predefinição para iniciar a animação original e percorrer a coleção. Algumas piscam rapidamente. Você pode pausar a animação ou desativar a rotação. Se sua versão oferece Fonte visual, Áudio, Sinal independente e Referência de perfil Focus podem reagir de forma diferente a uma predefinição. Estéreo medido acompanha um único par confiável ou uma camada medida escolhida; quando há incerteza, usa movimento independente identificado como tal. Fluxo suave usa sua própria animação em vez de uma predefinição do MilkDrop.',
    "Choisissez un préréglage pour démarrer l’animation originale et parcourir le pack. Certains préréglages produisent des flashs rapides. Vous pouvez mettre l’animation en pause ou désactiver la rotation. Si votre version propose Source visuelle, Audio, Signal indépendant et Référence de profil Focus peuvent réagir différemment à un préréglage. Stéréo mesurée suit une paire fiable ou une couche mesurée choisie ; en cas d’incertitude, elle utilise un mouvement indépendant identifié comme tel. Flux fluide utilise sa propre animation au lieu d’un préréglage MilkDrop.", "选择一个预设来启动原始动画，并在资源包中轮换。部分预设会快速闪烁。可以暂停动画或关闭轮换。如果您的构建提供视觉源，音频、独立信号和 Focus 配置参考可能对预设产生不同反应。实测立体声跟随单个可靠的频率对或选定实测层；不确定时采用带标记的独立运动。平滑流动使用自身动画，而非 MilkDrop 预设。",
        )
      : _text(
          'Search by preset name and tap one for a still preview. Original MilkDrop motion and rotation are not enabled while visual output is being reviewed. The timer still rotates the built-in visuals when you choose them.',
          'Busca por nombre y toca un ajuste para ver una imagen fija. El movimiento y la rotación de los ajustes originales están desactivados durante la revisión visual. El temporizador sigue alternando los ajustes integrados cuando los eliges.',
          'Busque pelo nome e toque em uma predefinição para ver uma imagem estática. O movimento e a rotação das predefinições originais estão desativados durante a revisão visual. O temporizador ainda alterna as opções integradas quando você as escolhe.',
    "Recherchez un préréglage par son nom et touchez-le pour un aperçu fixe. Le mouvement et la rotation Original MilkDrop ne sont pas activés pendant la révision du rendu visuel. La minuterie continue de faire tourner les visuels intégrés lorsque vous les choisissez.", "按预设名称搜索并点击预设，以静态预览。审核视觉输出期间，不启用 Original MilkDrop 的运动和轮换。如果选择内置视觉效果，计时器仍会轮换这些效果。",
        );
  String get setupHelp => _text(
    'Start any audio in OCF, then open Visualizer from Now Playing. The first time you open it, OCF downloads the verified Original preset and texture pack from projectM on GitHub (about 5 MB). It works offline after the download. You can close the Visualizer while it downloads. Your audio keeps playing, and OCF shows a brief message when the presets are verified and ready.',
    'Reproduce cualquier audio en OCF y abre Visualizador desde En reproducción. La primera vez, OCF descarga desde projectM en GitHub el paquete verificado de ajustes originales y texturas (unos 5 MB). Después de descargarlo, funciona sin conexión. Puedes cerrar el Visualizador durante la descarga. El audio sigue sonando y OCF muestra un aviso breve cuando los ajustes están verificados y listos.',
    'Reproduza qualquer áudio no OCF e abra o Visualizador em Em reprodução. Na primeira vez, o OCF baixa do projectM no GitHub o pacote verificado de predefinições originais e texturas (cerca de 5 MB). Depois do download, ele funciona offline. Você pode fechar o Visualizador durante o download. O áudio continua tocando e o OCF mostra um aviso breve quando as predefinições estão verificadas e prontas.',
    "Démarrez n’importe quel audio dans OCF, puis ouvrez Visualiseur depuis Lecture en cours. À la première ouverture, OCF télécharge le pack vérifié de préréglages Original et de textures depuis projectM sur GitHub (environ 5 Mo). Il fonctionne hors ligne après le téléchargement. Vous pouvez fermer le Visualiseur pendant le téléchargement. Votre audio continue et OCF affiche un bref message lorsque les préréglages sont vérifiés et prêts.", "在 OCF 中开始播放任意音频，然后从正在播放打开可视化器。首次打开时，OCF 会从 GitHub 上的 projectM 下载经验证的 Original 预设和纹理包（约 5 MB）。下载后可离线使用。下载期间可关闭可视化器。音频继续播放，在预设验证完成并就绪时，OCF 会显示简短消息。",
  );
  String get fullscreenHelp => _text(
    'The controls hide after a few seconds in full screen. Tap the scene to show them, or swipe from an edge to reveal Android’s system bars temporarily. Use Back or the exit button to return to the inline view.',
    'Los controles se ocultan tras unos segundos en pantalla completa. Toca la imagen para verlos o desliza desde un borde para mostrar temporalmente las barras de Android. Usa Atrás o el botón de salida para volver a la vista integrada.',
    'Os controles somem após alguns segundos em tela cheia. Toque na imagem para exibi-los ou deslize a partir de uma borda para revelar temporariamente as barras do Android. Use Voltar ou o botão de saída para retornar à visualização integrada.',
    "Les commandes se masquent après quelques secondes en plein écran. Touchez la scène pour les afficher, ou balayez depuis un bord pour afficher temporairement les barres système Android. Utilisez Retour ou le bouton de sortie pour revenir à la vue intégrée.", "全屏时控件会在数秒后隐藏。点击场景可显示控件，或从屏幕边缘滑动以短暂显示 Android 系统栏。使用返回或退出按钮回到内嵌视图。",
  );
  String get search =>
      _text('Search presets', 'Buscar ajustes', 'Buscar predefinições', "Rechercher un préréglage", "搜索预设");
  String get noMatches => _text(
    'No matching presets',
    'No hay ajustes que coincidan',
    'Nenhuma predefinição encontrada',
    "Aucun préréglage correspondant", "没有匹配的预设",
  );
  String get checking => _text(
    'Checking for the preset pack…',
    'Comprobando el paquete…',
    'Verificando o pacote…',
    "Recherche du pack de préréglages…", "正在检查预设包…",
  );
  String get working => _text(
    'Downloading and verifying the preset pack…',
    'Descargando y verificando el paquete…',
    'Baixando e verificando o pacote…',
    "Téléchargement et vérification du pack de préréglages…", "正在下载并验证预设包…",
  );
  String get readyOffline => _text(
    'Original MilkDrop presets are ready to use offline.',
    'Los ajustes originales de MilkDrop están listos para usar sin conexión.',
    'As predefinições originais do MilkDrop estão prontas para uso offline.',
    "Les préréglages Original MilkDrop sont prêts à être utilisés hors ligne.", "Original MilkDrop 预设已就绪，可离线使用。",
  );
  String get unavailable => _text(
    'Preset packs are not available in this build.',
    'Los paquetes de ajustes no están disponibles en esta versión.',
    'Os pacotes de predefinições não estão disponíveis nesta versão.',
    "Les packs de préréglages ne sont pas disponibles dans cette version.", "此构建不提供预设包。",
  );
  String get error => _text(
    'Could not prepare the preset pack. Try again.',
    'No se pudo preparar el paquete. Inténtalo de nuevo.',
    'Não foi possível preparar o pacote. Tente novamente.',
    "Impossible de préparer le pack de préréglages. Réessayez.", "无法准备预设包。请重试。",
  );
  String get description => _text(
    'Add the complete original MilkDrop preset pack and its textures. The verified pack works offline.',
    'Añade el paquete original completo de MilkDrop y sus texturas. Tras verificarlo, funciona sin conexión.',
    'Adicione o pacote original completo do MilkDrop e suas texturas. Depois de verificado, ele funciona offline.',
    "Ajoutez le pack complet de préréglages Original MilkDrop et ses textures. Le pack vérifié fonctionne hors ligne.", "添加完整的 Original MilkDrop 预设包及纹理。经验证的资源包可离线使用。",
  );
  String get download => _text(
    'Download original pack',
    'Descargar paquete original',
    'Baixar pacote original',
    "Télécharger le pack original", "下载原始预设包",
  );
  String get downloadConfirm => _text(
    'Download the preset and texture archives from projectM on GitHub (about 5 MB)?',
    '¿Descargar de projectM en GitHub los archivos de ajustes y texturas (unos 5 MB)?',
    'Baixar os arquivos de predefinições e texturas do projectM no GitHub (cerca de 5 MB)?',
    "Télécharger les archives de préréglages et de textures depuis projectM sur GitHub (environ 5 Mo) ?", "从 GitHub 上的 projectM 下载预设和纹理归档（约 5 MB）？",
  );
  String get remove => _text(
    'Remove downloaded pack',
    'Quitar paquete descargado',
    'Remover pacote baixado',
    "Retirer le pack téléchargé", "移除已下载的资源包",
  );
  String get removeWithViewerConfirm => _text(
    'Close the Visualizer and remove these downloaded presets and textures? Your audio keeps playing. You can download the pack again later.',
    '¿Cerrar el visualizador y quitar los ajustes y texturas descargados? El audio seguirá reproduciéndose. Puedes volver a descargar el paquete.',
    'Fechar o visualizador e remover estas predefinições e texturas baixadas? O áudio continuará tocando. Você pode baixar o pacote novamente depois.',
    "Fermer le visualiseur et retirer les préréglages et textures téléchargés ? Le son continue. Vous pourrez télécharger de nouveau le pack plus tard.",
    "关闭可视化器并移除已下载的预设和纹理？音频将继续播放。以后可以再次下载资源包。",
  );

  String get removeConfirm => _text(
    'Remove these downloaded presets and textures? You can download the pack again later.',
    '¿Quitar estos ajustes y texturas descargados? Puedes volver a descargar el paquete.',
    'Remover estas predefinições e texturas baixadas? Você pode baixar o pacote novamente depois.',
    "Retirer ces préréglages et textures téléchargés ? Vous pourrez télécharger de nouveau le pack plus tard.", "移除这些已下载的预设和纹理？以后可以再次下载资源包。",
  );
}
