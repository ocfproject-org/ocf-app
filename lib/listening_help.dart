// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bed_audition.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/app_localizations.dart';
import 'l10n/native_help_copy.dart';
import 'l10n/strings.dart';
import 'reality_practice.dart';
import 'translation_report.dart';
import 'tv_presentation.dart';
import 'stereo_check_access.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

typedef HelpLink = ({String label, Uri uri});
typedef HelpBlock = ({String text, List<HelpLink> links});
typedef HelpSection = ({String id, String title, List<HelpBlock> blocks});
typedef HelpArticle = ({
  String id,
  String title,
  Uri? uri,
  List<HelpSection> sections,
});

HelpArticle _nativeGuide(String id, String title, List<HelpSection> sections) =>
    (id: id, title: title, uri: null, sections: sections);

HelpSection _nativeSection(String id, String title, List<String> paragraphs) =>
    (
      id: id,
      title: title,
      blocks: [
        for (final text in paragraphs) (text: text, links: <HelpLink>[]),
      ],
    );

/// Eyes Open help, opened only from the installed visualizer gallery.
Future<void> showLabsMilkDropHelp(
  BuildContext context, {
  required String title,
  required List<String> usage,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => _ArticlePage(
      article: _nativeGuide('app-labs-milkdrop-original', title, [
        _nativeSection('presets', title, usage),
      ]),
      openOriginal: _external,
      openLink: (_, _) async {},
      openStereo: null,
      openRelated: null,
      openWebsiteGuide: null,
    ),
  ),
);

enum AppHelpTopic {
  listen('app-start'),
  player('app-player'),
  quickPlay('app-quick-play'),
  previewUpdates('app-preview-updates'),
  smartPlay('app-smart-play'),
  offline('app-offline'),
  stereo('app-stereo'),
  library('app-library'),
  trim('app-trim'),
  create('app-create'),
  voices('app-voices'),
  practice('app-practice'),
  reminders('app-reminders'),
  reality('app-reality'),
  sessionFiles('app-session-files'),
  appBackup('app-backup'),
  websiteBackup('app-website-backup');

  const AppHelpTopic(this.id);
  final String id;
  String label(AppLocalizations strings) => switch (this) {
    listen => strings.helpTopicListen,
    player => strings.helpTopicPlayer,
    quickPlay => strings.quickPlay,
    previewUpdates => strings.directUpdateTitle,
    smartPlay => strings.helpTopicSmartPlay,
    offline => strings.helpTopicOffline,
    stereo => strings.helpTopicStereo,
    library => strings.helpTopicLibrary,
    trim => strings.helpTopicTrim,
    create => strings.helpTopicCreate,
    voices => strings.helpTopicVoices,
    practice => strings.helpTopicPractice,
    reminders => strings.helpTopicReminders,
    reality => strings.helpTopicReality,
    sessionFiles => strings.helpTopicSessionFiles,
    appBackup => strings.helpTopicAppBackup,
    websiteBackup => strings.helpTopicWebsiteBackup,
  };
}

/// An accessible in-app link. It opens the same offline article shown in the
/// help directory, never a browser, a new download, or a preference change.
class AppHelpButton extends StatelessWidget {
  const AppHelpButton(
    this.topic, {
    super.key,
    this.enabled = true,
    this.beforeOpen,
    this.openStereo,
    this.stereoAccess,
  });

  final AppHelpTopic topic;
  final VoidCallback? openStereo;
  final ValueListenable<StereoCheckAccess>? stereoAccess;
  final bool enabled;
  final VoidCallback? beforeOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    final label = l10n.helpTopic(topic.label(l10n));
    return IconButton(
      tooltip: label,
      icon: Icon(Icons.help_outline, semanticLabel: label),
      onPressed: !enabled
          ? null
          : () {
              beforeOpen?.call();
              Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => _ArticlePage(
                    article: _allAppGuides(l10n)
                        .singleWhere((article) => article.id == topic.id),
                    openOriginal: _external,
                    openLink: (_, _) async {},
                    openStereo: topic == AppHelpTopic.listen ? openStereo : null,
                    stereoAccess: stereoAccess,
                    openRelated: null,
                    openWebsiteGuide: null,
                  ),
                ),
              );
            },
    );
  }
}

/// Ordinary offline guide shown only by the admitted visual build. The
/// detailed practice screen also has its own localized help button.
HelpArticle guidedVisualHelpArticle(AppLocalizations copy) {
  String choose(String en, String es, String pt, String fr, String zh) =>
      switch (copy.localeName.split(RegExp('[-_]')).first) {
        'es' => es, 'pt' => pt, 'fr' => fr, 'zh' => zh, _ => en,
      };
  final title = choose('Visual practice', 'Práctica visual', 'Prática visual', 'Pratique visuelle', '视觉练习');
  return _nativeGuide('app-guided-visual-practice', title, [
    _nativeSection('guided-playback', choose('Open guidance', 'Abrir guía', 'Abrir orientação', 'Ouvrir le guide', '打开引导'), [
      choose('From Play, open Visual practice for interactive scenes. Start an audio session normally, then use Guided Visualization in Now Playing. Exact reviewed recording cues drive matching visuals; other recordings use optional ambient scenes, not guessed narration timing.',
        'En Reproducir, abre Práctica visual para las escenas interactivas. Inicia una sesión de audio de forma normal y abre Visualización guiada en Reproduciendo. Los tiempos revisados de la grabación exacta controlan las escenas asociadas; otras grabaciones usan fondos opcionales, sin adivinar los tiempos de narración.',
        'Em Reproduzir, abra Prática visual para cenas interativas. Inicie uma sessão de áudio normalmente e abra Visualização guiada em Reproduzindo. As marcações revisadas da gravação exata controlam as cenas correspondentes; outras gravações usam fundos opcionais, sem adivinhar a sincronia da narração.',
        'Dans Écouter, ouvrez Pratique visuelle pour les scènes interactives. Lancez une séance audio normalement, puis ouvrez Visualisation guidée dans Lecture en cours. Les repères revus de l’enregistrement exact pilotent les scènes correspondantes ; les autres enregistrements utilisent des arrière-plans facultatifs sans inventer le minutage de la narration.',
        '在播放页打开视觉练习以使用互动场景。正常启动音频会话，再在正在播放页打开引导可视化。经审核的确切录音提示驱动对应画面；其他录音使用可选背景，不猜测旁白时间。'),
      choose('Choose automatic or manual scenes, foreground, background, pacing and reduced motion; fullscreen controls can be revealed again. Detailed 3D depends on the admitted platform renderer. A lightweight fallback is shown explicitly when that renderer is unavailable.',
        'Elige escenas automáticas o manuales, primer plano, fondo, ritmo y movimiento reducido; los controles de pantalla completa pueden volver a mostrarse. El 3D detallado depende del renderizador admitido en la plataforma. Si falta ese renderizador, se muestra explícitamente la vista ligera.',
        'Escolha cenas automáticas ou manuais, primeiro plano, fundo, ritmo e movimento reduzido; os controles em tela cheia podem reaparecer. O 3D detalhado depende do renderizador admitido na plataforma. A visualização leve é indicada quando ele não está disponível.',
        'Choisissez les scènes automatiques ou manuelles, premier plan, arrière-plan, rythme et mouvement réduit ; les commandes plein écran peuvent réapparaître. La 3D détaillée dépend du moteur de rendu admis sur la plateforme. Une vue légère est explicitement indiquée lorsque ce moteur est indisponible.',
        '可选择自动或手动场景、前景、背景、节奏及减少动态效果；可重新显示全屏控件。精细 3D 取决于该平台已支持的渲染器。渲染器不可用时，会明确显示轻量画面。'),
    ]),
    _nativeSection('visual-audio', choose('Independent audio and preferences', 'Audio y preferencias independientes', 'Áudio e preferências independentes', 'Son et préférences indépendants', '独立音频与偏好设置'), [
      choose('Audio settings can select an available Focus bed, your own narration and background ambience separately, with independent live gains and overall Volume. Visuals never start audio implicitly. Save appearance on this device; separate installed apps do not share private data.',
        'Ajustes de audio permite elegir por separado una base Focus disponible, tu propia narración y ambiente de fondo, con niveles independientes en tiempo real y Volumen general. Las escenas no inician audio de forma implícita. Guarda la apariencia en este dispositivo; las apps instaladas por separado no comparten datos privados.',
        'Ajustes de áudio permite escolher separadamente uma base Focus disponível, sua própria narração e ambiente de fundo, com ganhos independentes ao vivo e Volume geral. As cenas não iniciam áudio implicitamente. Salve a aparência neste dispositivo; aplicativos instalados separadamente não compartilham dados privados.',
        'Réglages audio permet de choisir séparément un fond Focus disponible, votre narration et une ambiance sonore, avec réglages indépendants en direct et Volume général. Les scènes ne lancent jamais le son implicitement. Enregistrez l’apparence sur cet appareil ; les apps installées séparément ne partagent pas les données privées.',
        '在音频设置中可分别选择可用的 Focus 音床、自己的旁白和环境背景声，并独立实时调节增益及总音量。视觉场景不会隐式启动音频。可将外观保存在此设备上；分别安装的应用不会共享私有数据。'),
      choose('Visuals are bundled for offline use. Selected audio must already be available offline. Existing supported portable recipes preserve typed preparation identity; older apps may refuse the new optional capability rather than silently remove it.',
        'Los recursos visuales se incluyen para uso sin conexión. El audio seleccionado debe estar disponible sin conexión. Las recetas portátiles compatibles conservan la identidad de preparación; las apps antiguas pueden rechazar la capacidad opcional en vez de eliminarla sin aviso.',
        'Os recursos visuais são incluídos para uso offline. O áudio escolhido precisa estar disponível offline. Receitas portáteis compatíveis preservam a identidade da preparação; apps antigos podem recusar o recurso opcional em vez de removê-lo silenciosamente.',
        'Les ressources visuelles sont intégrées pour l’usage hors ligne. Le son choisi doit déjà être disponible hors ligne. Les recettes portables compatibles préservent l’identité de préparation ; les anciennes apps peuvent refuser la capacité optionnelle plutôt que la supprimer silencieusement.',
        '视觉资源已内置，可离线使用。所选音频必须已可离线播放。兼容的可移植配置保留准备步骤的明确标识；旧版应用可能拒绝新的可选功能，而不会静默删除它。'),
    ]),
  ]);
}

List<HelpArticle> _allAppGuides(
  AppLocalizations copy, {
  bool regularLocaleAvailable = false,
}) => [
  _startGuide(copy),
  if (const bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS')) guidedVisualHelpArticle(copy),
  if (regularLocaleAvailable)
    _nativeGuide('app-language', copy.languageLabel, [
      _nativeSection('personal-practice', copy.helpTopicPractice, [
        copy.regularLanguageHelp,
      ]),
    ]),
  _nativeGuide(AppHelpTopic.quickPlay.id, copy.quickPlay, [
    _nativeSection('audio-and-background', copy.helpQuickPlaySourceTitle, [
      copy.helpQuickPlaySource,
      copy.helpQuickPlayOffline,
      copy.helpQuickPlayDownloads,
      BedAuditionCopy(copy).help,
      copy.helpQuickPlayBackground,
      copy.helpQuickPlayLevels,
      copy.helpQuickCustomBackground,
      copy.helpQuickPlayFavorites,
      copy.helpQuickIntervalReminder,
    ]),
    _nativeSection('stop-options', copy.helpQuickPlayTimerTitle, [
      copy.helpQuickPlayTimer,
      copy.helpQuickPlayUntimed,
    ]),
  ]),
  _nativeGuide(AppHelpTopic.previewUpdates.id, copy.directUpdateTitle, [
    _nativeSection('check-for-updates', copy.directUpdateCheck, [
      copy.helpPreviewUpdatesCheck,
      copy.helpPreviewUpdatesPreferences,
    ]),
    _nativeSection('read-and-update', copy.directUpdateRelease, [
      copy.helpPreviewUpdatesRelease,
      copy.helpPreviewUpdatesKeepData,
    ]),
  ]),
  if (Platform.isWindows)
    _nativeGuide('app-windows-setup-updates', copy.winUpdateHelpTitle, [
      _nativeSection('windows-setup-check', copy.winUpdateHelpTitle, [
        copy.winUpdateHelpCheck,
        copy.winUpdateHelpConsent,
      ]),
    ]),
  for (final article
      in _appGuides.skip(1).map((guide) => _localNativeGuide(copy, guide)))
    if (article.id == AppHelpTopic.create.id)
      (
        id: article.id,
        title: article.title,
        uri: article.uri,
        sections: [
          ...article.sections,
          _nativeSection('audio-source-choices', copy.mixUiSource, [
            copy.managedSourceImportHelp,
            copy.localSourceTemporaryHelp,
            copy.timelineBackgroundHelp,
          ]),
          _nativeSection('timeline-sounds', copy.timelineOptionalSounds, [
            copy.helpTimelineSounds,
            copy.helpTimelineClock,
            copy.helpTimelineEndFade,
          ]),
          _nativeSection('linked-timeline', copy.timelineLinkedEditor, [
            copy.helpLinkedTimeline,
            copy.timelineLinkedHelp,
            copy.timelineEndFadeHelp,
          ]),
          _nativeSection('custom-function-templates', copy.cfShelf, [
            copy.cfHelpTemplates,
          ]),
          _nativeSection('focus-journey-templates', copy.fjJourneysTitle, [
            copy.fjHelpTemplates,
            copy.fjPreparationBedHelp,
            copy.fjPreparationFileHelp,
            copy.timelineBackgroundHelp,
            copy.helpTimelineSounds,
            '${copy.fjBackground}: ${copy.quickSweepingPinkNoise}, ${copy.quickRainField}, ${copy.quickOceanField}, ${copy.quickSeaField}.',
            copy.timelineEndFadeHelp,
          ]),
        ],
      )
    else if (article.id == AppHelpTopic.library.id && Platform.isAndroid &&
        (const bool.fromEnvironment('OCF_PUBLIC_AUDIO_SOURCES') || const bool.fromEnvironment('OCF_PRIVATE_AUDIO_SOURCES')))
      (
        id: article.id,
        title: article.title,
        uri: article.uri,
        sections: [
          ...article.sections,
          _sourceLibraryHelp(copy),
        ],
      )
    else if (article.id == AppHelpTopic.player.id)
      (
        id: article.id,
        title: article.title,
        uri: article.uri,
        sections: [
          ...article.sections,
          _nativeSection('quick-play-levels', copy.quickPlay, [
            copy.helpQuickPlayLevels,
          ]),
        ],
      )
    else
      article,
];

// Visible only on Android builds which actually admit the Sources provider.
HelpSection _sourceLibraryHelp(AppLocalizations copy) {
  String choose(String en,String es,String pt,String fr,String zh) =>
      switch(copy.localeName.split(RegExp('[-_]')).first) {
        'es'=>es,'pt'=>pt,'fr'=>fr,'zh'=>zh,_=>en,
      };
  return _nativeSection('personal-audio-sources',
    choose('Personal audio Sources','Fuentes de audio personales','Fontes de áudio pessoais','Sources audio personnelles','个人音频来源'), [
    choose(
      'In a compatible audio picker, open Sources and add your own folder links. Review the links before saving. Browse by folder and select a file to preview, use or save. Browsing does not download audio.',
      'En un selector de audio compatible, abre Fuentes y añade tus propios enlaces de carpetas. Revísalos antes de guardar. Navega por las carpetas y elige un archivo para escucharlo, usarlo o guardarlo. Navegar no descarga audio.',
      'Em um seletor de áudio compatível, abra Fontes e adicione seus próprios links de pastas. Revise-os antes de salvar. Navegue pelas pastas e escolha um arquivo para ouvir, usar ou salvar. Navegar não baixa áudio.',
      'Dans un sélecteur audio compatible, ouvrez Sources et ajoutez vos propres liens de dossiers. Vérifiez les liens avant de les enregistrer. Parcourez les dossiers et sélectionnez un fichier pour le préécouter, l’utiliser ou l’enregistrer. La navigation ne télécharge pas l’audio.',
      '在兼容的音频选择器中打开来源，添加自己的文件夹链接。保存前检查链接。浏览文件夹，选择文件进行试听、使用或保存。浏览不会下载音频。'),
    choose(
      'Edit the title and Focus level of a signal bed, or choose an optional excerpt when saving. Folder details stay on this device; the original source is not changed.',
      'Edita el título y nivel Focus de una base de señal, o elige un fragmento opcional al guardar. Los datos de la carpeta permanecen en este dispositivo; el original no cambia.',
      'Edite o título e o nível Focus de uma base de sinal ou escolha um trecho opcional ao salvar. Os dados da pasta permanecem neste dispositivo; o original não é alterado.',
      'Modifiez le titre et le niveau Focus d’un fond de signal, ou choisissez un extrait facultatif lors de l’enregistrement. Les détails du dossier restent sur cet appareil ; le fichier source reste inchangé.',
      '编辑信号底音的标题和 Focus 级别，或在保存时选择片段。文件夹详情保留在此设备上；原始文件不会改变。'),
  ]);
}

HelpArticle _startGuide(AppLocalizations copy) {
  final article = _localNativeGuide(copy, _appGuides.first);
  return (
    id: article.id,
    title: article.title,
    uri: article.uri,
    sections: [
      ...article.sections,
      _nativeSection('play-favorites', copy.browseFavorites, [
        copy.helpPlayFavorites,
        copy.helpQuickPlayFavorites,
      ]),
      _nativeSection('tv-navigation', copy.helpTelevisionTitle, [
        copy.helpTelevisionNavigation,
        copy.helpTelevisionStorage,
      ]),
    ],
  );
}

/// Complete native article registry for regression checks and contextual help.
List<HelpArticle> appHelpGuides(AppLocalizations copy) => _allAppGuides(copy);

String? _helpLocale(AppLocalizations copy) =>
    switch (copy.localeName.replaceAll('_', '-')) {
      'es' => 'es',
      'pt-BR' => 'pt-BR',
      'fr' => 'fr',
      'zh-Hans' => 'zh-Hans',
      _ => null,
    };

NativeHelpArticleCopy? _completeNativeCopy(
  AppLocalizations copy,
  HelpArticle english,
) {
  final localized = nativeHelpCopy[_helpLocale(copy)]?[english.id];
  if (localized == null ||
      localized.sections.length != english.sections.length) {
    return null;
  }
  for (final section in english.sections) {
    final translated = localized.sections[section.id];
    if (translated == null ||
        translated.title.trim().isEmpty ||
        translated.paragraphs.length != section.blocks.length ||
        translated.paragraphs.any((p) => p.trim().isEmpty)) {
      return null;
    }
  }
  return localized;
}

HelpArticle _localNativeGuide(AppLocalizations copy, HelpArticle english) {
  final localized = _completeNativeCopy(copy, english);
  if (localized == null) return english;
  final terms = {
    'preparationTitle': copy.guidePreparationTitle,
    'playTab': copy.tabPlay,
    'browseOfficial': copy.browseOfficial,
    'settingsTab': copy.tabSettings,
    'realityChecks': copy.realityChecks,
    'sharedVoice': copy.sharedVoice,
    'buildPersonalFunction': copy.buildPersonalFunction,
    'backupPrepare': copy.backupPrepare,
    'backupChooseDestination': copy.backupChooseDestination,
    'backupAllPortable': copy.backupAllPortable,
    'myMorning': copy.myMorning,
    'recAffirmations': copy.recAffirmations,
  };
  String resolve(String text) => text.replaceAllMapped(
    RegExp(r'\{\{([a-zA-Z]+)\}\}'),
    (match) => terms[match[1]]!,
  );
  return _nativeGuide(english.id, localized.title, [
    for (final section in english.sections)
      _nativeSection(section.id, localized.sections[section.id]!.title, [
        for (final paragraph in localized.sections[section.id]!.paragraphs)
          resolve(paragraph),
      ]),
  ]);
}

const _quickPlayScreenshot =
    'docs/screenshots/alpha294-quick-play-levels.png';
const _quickCustomBackgroundScreenshot =
    'docs/screenshots/quick-play-custom-background-source-setup.png';
const _quickFavoriteScreenshot =
    'docs/screenshots/alpha294-quick-play-favorite.png';
const _previewUpdateScreenshot =
    'docs/screenshots/android-preview-app-update-available.png';

final _appGuides = [
  _nativeGuide('app-start', 'Start here in the app', [
    _nativeSection('first-listen', 'Choose your first recording', [
      'Open Play → Browse official recordings. Search for Preparation Learning, then open its recording details and tap Play. Start there before learning a function unless its guide says otherwise.',
      'Open a function’s details for its description, cues and ways to practice. To do and Favorite help you find it again. A full listen to an official recording marks that exact edition learned, including Smart Play. Starting, stopping early, or skipping unheard sections does not mark it. You can still mark or unmark it yourself.',
      'Before playing, use Stereo check in Settings, or the stereo tip on Play if it is still shown. Use stereo headphones or earbuds, keep the volume comfortable, and listen somewhere you can give the recording your attention.',
    ]),
  ]),
  _nativeGuide('app-smart-play', 'Use Smart Play in the app', [
    _nativeSection('choose-guidance', 'Change the guidance for a session', [
      'Open Play → Browse official recordings, choose a session, then open Smart Play settings in its recording details. If you don’t see it, check Recording edition. Only eligible recordings offer Smart Play; Preparation Learning and older editions use the original.',
      'Change one or more available sections and tap Play with these choices. Leave any section on Original to keep it unchanged. Turn on Remember these choices for this session before playing if you want the app to keep them.',
      'Use as app default starts future Smart Play sessions with the same choices whenever they are available. Choices saved for an individual recording take priority. Review or clear the default under Settings → Smart Play default. It does not change the original Play button or download anything on its own.',
      'The app prepares the edit on your device and downloads the required audio on the first play. To hear the unedited recording, go back to the details and tap Play. Keep offline saves the original recording, not a complete Smart Play edit.',
    ]),
    _nativeSection('website-choices', 'Use choices you saved on the website', [
      'In the app, go to Settings → Import website backup and review the file before importing. On the matching recording’s Smart Play screen, choose Use imported choices for this session or Use imported website default if shown. Review the choices, then tap Play with these choices.',
    ]),
  ]),
  _nativeGuide('app-offline', 'Keep a recording for offline listening', [
    _nativeSection('keep-offline', 'Save an original recording', [
      'With a connection, open the recording’s details and tap Keep offline. After the app confirms it is saved, use Play. Play latest from the browse list is a quick start, not a request to keep a permanent copy.',
      'You can leave the screen while Keep offline is saving. On Android, expand the download notification to see active files and their progress if notifications are enabled. If Android stops the app or the connection drops, reopen the same recording and try again. The app reuses verified files and resumes partial audio when the server supports it.',
      'Library holds audio you add or record. Keep offline does not create an editable copy or download an entire edition.',
    ]),
    _nativeSection('offline-edition', 'Download an edition', [
      'Open Play → Browse official recordings → Offline editions. Choose a recording format. Keep shared Focus beds if you want to build custom sessions offline, or turn them off for a smaller playback-only download. Smart Play is optional.',
      'You can leave the screen and return to the same running download. To stop for now, tap Pause download. Reopen the same edition and format and choose Resume or repair edition; OCF keeps files it has already verified.',
      'Choose another edition or format and tap Queue download to wait behind the current request. Resolve any error and retry the current request before the queue continues. Restarting OCF clears waiting requests, but keeps verified files and its current edition checkpoint.',
    ]),
  ]),
  _nativeGuide('app-create', 'Make a custom session', [
    _nativeSection('timeline', 'Build a mix or timeline', [
      'Open Create → Build a custom mix to layer audio, or Create → Build a session timeline to put blocks in order. Add your own audio from Library or choose an official Focus bed in an editable block. In a custom mix, choose noise, rain or ocean surf in Background sound and adjust its own level without replacing the other three layers.',
      'Some official recording details offer Build an editable copy. This opens a separate custom template; the original recording is unchanged. For one-off changes to an eligible recording’s guidance, use Smart Play settings instead.',
      'When you edit a timeline block, you can keep typing the duration or the tail after the last voice ending while the measured bed-length guidance updates; the field keeps keyboard focus and the cursor.',
      'Leave a new timeline block unnamed to give it the next available Block number, or enter your own name. From Library, replace a background bed across the working timeline in one step. Reset only the working timeline to start again without deleting saved sessions, reusable blocks, or recordings.',
      'Enable Interval reminder in a block with a sound bed, a reusable block or individual occurrence, a Focus journey hold, or Quick Play. It is off by default. Select Gong, Chime, or a Library/file sound up to 8 seconds, an interval of 1–60 minutes, and its own level. The playback clock stops on pause; seeking does not replay missed reminders. A reminder cannot overlap the ending fade, timer, or explicit transition or waking sound. Choose file explicitly adds this short sound to your Library; saved configurations retain its reference.',
    ]),
  ]),
  _nativeGuide('app-player', 'Playback and timers', [
    _nativeSection('transport', 'Control the current audio', [
      'Now playing shows the current audio. Pause keeps your position; Resume continues. Stop ends the session. Where a recording has a single seekable timeline, drag the position slider to move within it.',
      'In Create → Play local audio or background sound, choose a recording or a stereo noise, rain or ocean sound and set a Sleep timer before you start. A paused timer does not count down; it continues after Resume. The mini-player keeps basic controls available while browsing.',
    ]),
    _nativeSection('visualizer', 'Use the optional Visualizer', [
      'If your build shows Visualizer in Now Playing, you can open it while any audio is playing. Visuals are optional. Before the first use, read the flashing-motion notice and choose whether to start. Closing the Visualizer leaves the current audio playing.',
      'After you choose to start, Original MilkDrop downloads once and can be used offline when the pack is ready. Choose a preset or set a rotation interval in the gallery. Tap the full-screen visual to reveal controls again, or go back to return to Now Playing.',
      'Where Visual source is available, Audio follows the playback signal. Independent signal animates MilkDrop without following the audio, while Smooth flow uses its own animation. Focus profile reference is a manually selected slow reference, not phase-synced to the bed. Measured stereo is experimental: it follows a single reliable pair automatically or lets you choose one measured layer when several distinct pairs are available. When no reliable selected layer is present, it uses labeled independent visual motion. These options affect visuals only, not audio.',
    ]),
  ]),
  _nativeGuide('app-stereo', 'Check your headphones', [
    _nativeSection('left-right', 'Test both channels before listening', [
      'Use comfortable volume and wear stereo headphones or earbuds. Tap Play left tone, then Play right tone. You should hear each on only the named side.',
      'If both sides play each tone, check your device’s mono audio setting. If the sides are reversed, check how you are wearing your headphones. The test is optional and does not start a listening session.',
    ]),
  ]),
  _nativeGuide('app-library', 'Manage your Library', [
    _nativeSection('audio-files', 'Add audio you already have', [
      'Use Add WAV, FLAC, MP3 or M4A to copy a file into your app Library. Android and Linux also accept compatible OGG files. M4A and OGG are decoded locally into WAV, which may use more storage. Open audio to trim is for making an excerpt without keeping the entire source in your Library.',
      'Use your audio in a mix or timeline under Create. For a full copy of your local practice data, use Settings → App backup and restore.',
    ]),
  ]),
  _nativeGuide('app-trim', 'Trim audio without editing the original', [
    _nativeSection('select-a-range', 'Choose and preview a range', [
      'Drag the start and end markers, or use Precise times. Tap the plot to move the playhead. Zoom in, then drag horizontally to pan without moving the cut markers.',
      'Use Preview selection before saving. Save an excerpt to Library or export a WAV to keep only your selected range. The original file is unchanged.',
    ]),
  ]),
  _nativeGuide('app-voices', 'Record and reuse spoken audio', [
    _nativeSection('voice-takes', 'Record once and reuse what fits', [
      'Open Create → Record a spoken clip to make audio for a mix. Stop and audition your draft before saving it; discard it if you want another take.',
      'Open Create → Set up shared voice to record standard prompts in advance or pick up where you left off. You can stop at any time and accepted takes stay available. Build a Personal Function also guides you through prompts. Accepted shared takes can be reused where the same prompt is offered. Function-specific wording stays separate.',
      'After recording a guided take, open Optional voice adjustments. Reduce low rumble and Even out take volume work separately. Listen through the selected version before accepting. The app keeps the original in Library if you accept an adjusted copy.',
      'Completing an eligible Personal Function built from a recording template can mark the underlying function learned. This also works for a complete saved Personal Function; it does not count an official recording as played.',
    ]),
  ]),
  _nativeGuide('app-practice', 'Use Affirmations and My Morning', [
    _nativeSection('morning-routine', 'Choose what to keep close', [
      'Open Play → Affirmations to find a line, favorite it, or create your own. My Morning can show chosen affirmations and cues in your preferred order.',
      'Pin only the saved tracks you want in My Morning. Each plays when you tap it; the app does not automatically play the whole list. Unpinning does not delete the saved session.',
    ]),
  ]),
  _nativeGuide('app-reminders', 'Set up practice reminders', [
    _nativeSection('reminder-controls', 'Choose when reminders are useful', [
      'On Android, open Settings → Practice reminders. Turn on only the reminders you want and allow notifications if Android asks. Use the schedule controls to choose when they can arrive.',
      'A reminder does not start audio. Turn off a reminder you no longer want. Settings and schedules stay local.',
      'On iPhone, iPad and Mac, eligible builds also offer Practice reminders in Settings. Allow notifications only when you save an enabled schedule. Daily, hourly and bedtime times repeat on the local clock. Random checks use a limited queue of up to 60 requests; open OCF regularly to refresh it. The operating system may delay or skip alerts. Custom bedtime clips and exact alarm settings are not available on Apple.',
      'On the installed Linux package, Save explicitly creates local systemd user timers; no resident audio app, administrator privileges, or network is needed. Disable all reminders and save before uninstalling. A local user session and a desktop notification service are required. Overdue cues are skipped rather than replayed after sleep. Linux desktop settings determine whether sounds and notification actions work.',
      'Linux reminder delivery requires the standard notification bus for your current local systemd user session. OCF binds only its own timer helper to that user’s runtime bus; it does not change the user manager environment or enable lingering. If the standard bus is unavailable, new schedules cannot be saved. With the user manager running, disable all reminders and save to remove existing OCF timers.',
      'In Windows Setup builds with native notification support, the system schedules a finite queue of up to 18 days, plus a one-time dream reminder within 30 days. Open OCF regularly to refresh it. System notification and Focus settings determine delivery and sound; reminders may be missed while the computer is off. Portable ZIP copies do not register notifications.',
    ]),
    _nativeSection('bedtime-cues', 'Use a gentle cue in a bedtime window', [
      'On Android, open Settings → Practice reminders → Bedtime cues. Turn them on only if you want notifications during the window you choose. Pick an interval, a maximum per night, and a bedtime tone. Use Preview tone first.',
      'In the bedtime tone chooser on Android, use Library for a short standalone ambience or complete recording (0.05–8 seconds, up to 2 MiB), Presets for the bundled tones, or Choose file for a compatible WAV, MP3, FLAC, M4A or OGG. Accepted narration takes, Focus beds and packed media are not eligible Library sources. OCF leaves the Library source unchanged and stores a gentle normalized local cue copy. Preview, cancel and replace do not schedule a reminder; save to apply. Apple and Linux offer the bundled tones only; Windows uses the system notification sound.',
      'You can pair the tone with a check such as Personal totem. The first cue comes no earlier than one interval after the window opens. Android may delay or skip it; notification volume and Do Not Disturb still apply. This is a clock window, not sleep or REM detection.',
      'To stop future cues, turn off Bedtime cues and save. This is separate from daytime Reality checks and the one-time dream tone.',
    ]),
  ]),
  _nativeGuide('app-reality', 'Practice a reality check', [
    _nativeSection('reminder-practice', 'Choose a check and actually do it', [
      'A reality check is a short pause to consider whether you could be dreaming. Stop, look around, and do a check rather than just dismissing the reminder.',
      'For example, read a short line, look away and read it again; or think through how you got to where you are. Do this only when it is safe to pause.',
      'On Android, open Play → Reality checks → Choose check and reminders. Pick a Check type, read the Notification preview, then set the timing and save. The reminder will show the instruction you chose. Notifications are optional; the practice cards work without them.',
      'On Apple devices, choose your checks and timing in the same practice settings. Notifications contain only general practice copy; tap one to open the corresponding practice page. Personal check text remains in OCF, not on the lock screen.',
      'Linux also uses general practice copy. When the desktop supports notification actions, tapping opens the relevant practice page; otherwise open OCF manually.',
      'On supported Windows installations, notification taps open the corresponding practice page with your chosen checks. Windows controls the sound. OCF’s bundled and custom tones are not used for Windows notifications.',
    ]),
    _nativeSection('check-combinations', 'Combine checks in one reminder', [
      'On Android, go to Play → Reality checks → Choose check and reminders. Pick several checks to show together, or shuffle two or three per reminder from your selection. Expand the notification to see the list.',
      'Use Add custom check to write your own name and instruction, then save your reminders. The wording stays on this device. If Android hides notification details on your lock screen, only Reality check is shown.',
    ]),
    _nativeSection('odd-moments', realityHabitHeading, [realityHabitTip]),
    _nativeSection('mental-flight', realityFlightHeading, [realityFlightTip]),
    _nativeSection('nightmares', realityNightmareHeading, [
      realityNightmareTip,
    ]),
  ]),
  _nativeGuide('app-session-files', 'Choose the right session export', [
    _nativeSection('export-types', 'Recipe, ZIP, or finished audio', [
      'Export recipe JSON for the timeline or mix instructions. Export session ZIP to carry the recipe and selected audio to another copy of the app. Review what you include.',
      'Export combined audio renders a single FLAC for listening, not an editable session. For app settings and other local practice data, use App backup and restore instead.',
    ]),
  ]),
  _nativeGuide('app-backup', 'Back up or restore app data', [
    _nativeSection('safe-restore', 'Review before restoring', [
      'Tap Prepare an app backup and review what to include. Choose save location before preparation. OCF prepares, saves, and verifies the file there without a second picker, then shows you where it went. Keep the file private because it can contain your own settings and recordings.',
      'On Android, if notifications are allowed, a silent completion notice opens the verified backup details, even after OCF restarts. The filename and provider stay hidden on a private lock screen. A blocked or disabled notification does not prevent saving.',
      'Choose All portable data when you want to restore My Morning pins from a full backup. Review what will enter your Library before you confirm. If an older backup only brought back the audio, choose that voice recording in Record affirmations and save it with the My Morning pin enabled.',
    ]),
  ]),
  _nativeGuide(
    'app-website-backup',
    'Bring your website settings into the app',
    [
      _nativeSection(
        'website-import',
        'Import without replacing your app data',
        [
          'Export from Preferences → Site backup on the website. In the app, open Settings → Import website backup, choose the file, and review the contents before confirming.',
          'This is for website settings and saved items, not native recordings or custom session audio. Use App backup and restore when moving your app data.',
        ],
      ),
    ],
  ),
];

final class ListeningHelp {
  ListeningHelp._(this.source, this.articles, {this.locale});
  final String source;
  final String? locale;
  final List<HelpArticle> articles;
  static const _asset = 'assets/help/listening-help.json';

  static Future<ListeningHelp> load() async =>
      parse(await rootBundle.loadString(_asset));

  static ListeningHelp parse(String value) {
    const bad = FormatException('Invalid bundled listening guide.');
    if (value.length > 128 * 1024) throw bad;
    final raw = jsonDecode(value);
    if (raw is! Map<String, dynamic> ||
        raw['schema'] != 1 ||
        raw['source'] is! String ||
        !RegExp(r'^[a-f0-9]{40}$').hasMatch(raw['source'] as String)) {
      throw bad;
    }
    String text(Object? value, {bool empty = false}) {
      if (value is! String ||
          value.length > 10000 ||
          (!empty && value.trim().isEmpty)) {
        throw bad;
      }
      return value;
    }

    Uri url(Object? value) {
      final uri = Uri.tryParse(text(value));
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty)
        throw bad;
      return uri;
    }

    List<T> rows<T>(Object? value, T Function(Map<String, dynamic>) parse) {
      if (value is! List || value.length > 100) throw bad;
      return List.unmodifiable(
        value.map((row) {
          if (row is! Map<String, dynamic>) throw bad;
          return parse(row);
        }),
      );
    }

    final seen = <String>{};
    final articles = rows<HelpArticle>(raw['pages'], (page) {
      final id = text(page['id']);
      final uri = url(page['href']);
      final expected = switch (id) {
        'start' ||
        'how-it-works' ||
        'glossary' => Uri.https('ocfproject.org', '/$id/'),
        'smart-play' => Uri.https(
          'ocfproject.org',
          '/listening/',
        ).replace(fragment: 'smart-play'),
        _ => null,
      };
      if (expected == null || !seen.add(id) || uri != expected) {
        throw bad;
      }
      final sections = <String>{};
      return (
        id: id,
        title: text(page['title']),
        uri: uri,
        sections: rows<HelpSection>(page['sections'], (section) {
          final anchor = text(section['id'], empty: true);
          if (!RegExp(r'^[a-z0-9-]*$').hasMatch(anchor) ||
              !sections.add(anchor))
            throw bad;
          return (
            id: anchor,
            title: text(section['title'], empty: true),
            blocks: rows<HelpBlock>(
              section['blocks'],
              (block) => (
                text: text(block['text']),
                links: rows<HelpLink>(
                  block['links'],
                  (link) =>
                      (label: text(link['label']), uri: url(link['href'])),
                ),
              ),
            ),
          );
        }),
      );
    });
    if (articles.length != 4 || articles.any((page) => page.sections.isEmpty)) {
      throw bad;
    }
    return ListeningHelp._(raw['source'] as String, articles);
  }

  /// Overlays only rendered text. Canonical section identities/import origins
  /// and all vetted URLs come from the English snapshot, never translated data.
  ListeningHelp localized(
    String value, {
    required String tag,
    required String preparationTitle,
  }) {
    const bad = FormatException('Invalid bundled guide translation.');
    if (value.length > 128 * 1024) throw bad;
    final data = jsonDecode(value);
    if (data is! Map<String, dynamic> ||
        data['schema'] != 1 ||
        data['source'] != source ||
        data['locale'] != tag) {
      throw bad;
    }

    Map<String, dynamic> exactMap(Object? input, Iterable<String> keys) {
      if (input is! Map<String, dynamic> ||
          input.length != keys.length ||
          !keys.every(input.containsKey)) {
        throw bad;
      }
      return input;
    }

    String copy(Object? input, {bool empty = false}) {
      if (input is! String ||
          input.length > 10000 ||
          (!empty && input.trim().isEmpty)) {
        throw bad;
      }
      final result = input.replaceAll('{{preparationTitle}}', preparationTitle);
      if (result.contains('{{')) throw bad;
      return result;
    }

    final translations = exactMap(data['articles'], articles.map((a) => a.id));
    return ListeningHelp._(source, [
      for (final article in articles)
        () {
          final localized = exactMap(translations[article.id], [
            'title',
            'sections',
          ]);
          final sections = exactMap(
            localized['sections'],
            article.sections.map((section) => section.id),
          );
          return (
            id: article.id,
            title: copy(localized['title']),
            uri: article.uri,
            sections: List<HelpSection>.unmodifiable([
              for (final section in article.sections)
                () {
                  final entry = exactMap(sections[section.id], [
                    'title',
                    'blocks',
                  ]);
                  final blocks = entry['blocks'];
                  if (blocks is! List ||
                      blocks.length != section.blocks.length) {
                    throw bad;
                  }
                  return (
                    id: section.id,
                    title: copy(entry['title'], empty: section.title.isEmpty),
                    blocks: List<HelpBlock>.unmodifiable([
                      for (final (index, english) in section.blocks.indexed)
                        () {
                          final block = blocks[index];
                          if (block is! List ||
                              block.length != english.links.length + 1) {
                            throw bad;
                          }
                          return (
                            text: copy(block.first),
                            links: List<HelpLink>.unmodifiable([
                              for (final (i, link) in english.links.indexed)
                                (label: copy(block[i + 1]), uri: link.uri),
                            ]),
                          );
                        }(),
                    ]),
                  );
                }(),
            ]),
          );
        }(),
    ], locale: tag);
  }

  List<({HelpArticle article, HelpSection section})> search(
    String query, {
    Iterable<HelpArticle>? within,
  }) {
    String normalize(String input) {
      final inputLower = input.toLowerCase();
      final lower = locale == "fr"
          ? inputLower.replaceAll("œ", "oe").replaceAll("æ", "ae")
          : inputLower;
      if (locale == null) return lower;
      return lower
          .replaceAllMapped(
            RegExp('[áàâãäéèêëíìîïóòôõöúùûü]'),
            (match) => const {
              'á': 'a',
              'à': 'a',
              'â': 'a',
              'ã': 'a',
              'ä': 'a',
              'é': 'e',
              'è': 'e',
              'ê': 'e',
              'ë': 'e',
              'í': 'i',
              'ì': 'i',
              'î': 'i',
              'ï': 'i',
              'ó': 'o',
              'ò': 'o',
              'ô': 'o',
              'õ': 'o',
              'ö': 'o',
              'ú': 'u',
              'ù': 'u',
              'û': 'u',
              'ü': 'u',
            }[match[0]]!,
          )
          .replaceAll('ç', 'c');
    }

    final terms = normalize(query).trim().split(RegExp(r'\s+'));
    return [
      for (final article in within ?? articles)
        for (final section in article.sections)
          if (terms.every(
            (term) => normalize(
              [
                article.title,
                section.title,
                ...section.blocks.map((block) => block.text),
              ].join(' '),
            ).contains(term),
          ))
            (article: article, section: section),
    ];
  }

  HelpArticle? localDestination(Uri uri) {
    if (uri.hasQuery) return null;
    for (final article in articles) {
      if (article.uri == uri) return article;
      if (article.uri?.hasFragment == false &&
          article.uri == uri.removeFragment() &&
          (!uri.hasFragment ||
              article.sections.any((section) => section.id == uri.fragment))) {
        return article;
      }
    }
    return null;
  }
}

Future<String> _loadReference(String tag) =>
    rootBundle.loadString('assets/help/listening-help-$tag.json');

Future<bool> _external(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class ListeningHelpPage extends StatefulWidget {
  const ListeningHelpPage({
    super.key,
    this.load = ListeningHelp.load,
    this.loadReference = _loadReference,
    this.open = _external,
    this.openOfficial,
    this.openCreate,
    this.openStereo,
    this.stereoAccess,
    this.regularLocaleAvailable = false,
  });
  final Future<ListeningHelp> Function() load;
  final Future<String> Function(String) loadReference;
  final Future<bool> Function(Uri) open;
  final VoidCallback? openOfficial;
  final VoidCallback? openCreate;
  final VoidCallback? openStereo;
  final ValueListenable<StereoCheckAccess>? stereoAccess;
  final bool regularLocaleAvailable;

  @override
  State<ListeningHelpPage> createState() => _ListeningHelpPageState();
}

class _ListeningHelpPageState extends State<ListeningHelpPage> {
  late final _english = widget.load();
  Future<ListeningHelp>? _snapshot;
  String? _activeLocale;
  String query = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final copy = ocfStrings(context);
    final next = _helpLocale(copy);
    if (_snapshot == null || next != _activeLocale) {
      _activeLocale = next;
      _snapshot = next == null ? _english : _translated(next, copy);
    }
  }

  Future<ListeningHelp> _translated(String tag, AppLocalizations copy) async {
    final english = await _english;
    try {
      return english.localized(
        await widget.loadReference(tag),
        tag: tag,
        preparationTitle: copy.guidePreparationTitle,
      );
    } on FormatException {
      return english;
    } on FlutterError {
      return english;
    }
  }

  void _read(ListeningHelp help, HelpArticle article, [String? fragment]) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ArticlePage(
          article: article,
          fragment: fragment,
          localizedReference: help.locale != null,
          regularLocaleAvailable: widget.regularLocaleAvailable,
          openOriginal: widget.open,
          openStereo: article.id == 'app-start' ? widget.openStereo : null,
          stereoAccess: widget.stereoAccess,
          openRelated: switch (article.id) {
            'app-start' ||
            'app-smart-play' ||
            'app-offline' => widget.openOfficial,
            'app-create' => widget.openCreate,
            _ => null,
          },
          openWebsiteGuide: article.id == 'app-smart-play'
              ? () => _read(
                  help,
                  help.articles.singleWhere((item) => item.id == 'smart-play'),
                )
              : null,
          openLink: (context, uri) async {
            if (widget.openOfficial case final openOfficial?) {
              if (uri == Uri.https('ocfproject.org', '/functions/')) {
                openOfficial();
                return;
              }
            }
            final local = help.localDestination(uri);
            if (local != null) {
              _read(
                help,
                local,
                uri.hasFragment && uri != local.uri ? uri.fragment : null,
              );
              return;
            }
            try {
              if (await widget.open(uri)) return;
            } catch (_) {
              // Some offline or restricted devices cannot open browser links.
            }
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(ocfStrings(context).helpOpenFailed)),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.helpTitle),
        leading: _helpBack(context, l10n.helpBackSettings),
      ),
      body: SafeArea(
        child: FutureBuilder(
          future: _snapshot,
          builder: (context, result) {
            final help = result.data;
            if (result.connectionState == ConnectionState.done &&
                result.hasError) {
              return Center(child: Text(l10n.helpLoadFailed));
            }
            if (help == null ||
                result.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final references = help.articles.where(
              (article) =>
                  article.id == 'how-it-works' || article.id == 'glossary',
            );
            final appGuides = _allAppGuides(
              l10n,
              regularLocaleAvailable: widget.regularLocaleAvailable,
            );
            final searching = query.trim().isNotEmpty;
            final results = searching
                ? help.search(query, within: [...appGuides, ...references])
                : const <({HelpArticle article, HelpSection section})>[];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.helpIntro),
                if (_helpLocale(l10n) == null &&
                    !l10n.localeName.startsWith('en'))
                  Text(l10n.helpEnglishGuideNotice),
                const SizedBox(height: 12),
                TelevisionSearchField(
                  decoration: InputDecoration(labelText: l10n.helpSearch),
                  onChanged: (value) => setState(() => query = value),
                ),
                if (!searching) ...[
                  if (widget.regularLocaleAvailable && help.locale != null)
                    TranslationReportEntry(
                      scope: TranslationReviewScope.forView(
                        locale: Localizations.localeOf(context).toLanguageTag(),
                        resolvedLocale: help.locale,
                        provisional: true,
                        contextId: 'listening-help',
                        surface: TranslationSurface.helpDirectory,
                      ),
                    ),
                  for (final article in appGuides)
                    ListTile(
                      title: Text(article.title),
                      onTap: () => _read(help, article),
                    ),
                  const Divider(),
                  Semantics(header: true, child: Text(l10n.helpReference)),
                  for (final article in references)
                    ListTile(
                      title: Text(article.title),
                      onTap: () => _read(help, article),
                    ),
                ],
                if (searching && results.isEmpty) Text(l10n.helpNoMatch),
                for (final match in results)
                  ListTile(
                    title: Text(
                      match.section.title.isEmpty
                          ? match.article.title
                          : match.section.title,
                    ),
                    subtitle: Text(match.article.title),
                    onTap: () => _read(help, match.article, match.section.id),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget? _helpBack(BuildContext context, String label) =>
    Navigator.canPop(context)
    ? IconButton(
        tooltip: label,
        icon: Icon(Icons.adaptive.arrow_back, semanticLabel: label),
        onPressed: () => Navigator.maybePop(context),
      )
    : null;

class _ArticlePage extends StatelessWidget {
  const _ArticlePage({
    required this.article,
    this.fragment,
    this.regularLocaleAvailable = false,
    this.localizedReference = false,
    required this.openLink,
    required this.openOriginal,
    required this.openStereo,
    this.stereoAccess,
    required this.openRelated,
    required this.openWebsiteGuide,
  });
  final HelpArticle article;
  final String? fragment;
  final bool regularLocaleAvailable;
  final bool localizedReference;
  final Future<bool> Function(Uri) openOriginal;
  final VoidCallback? openStereo;
  final ValueListenable<StereoCheckAccess>? stereoAccess;
  final VoidCallback? openRelated;
  final VoidCallback? openWebsiteGuide;
  final Future<void> Function(BuildContext, Uri) openLink;

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    final source = _appGuides
        .where((guide) => guide.id == article.id)
        .firstOrNull;
    final missingNativeTranslation =
        source != null && _completeNativeCopy(l10n, source) == null;
    final sectionOnly = fragment != null;
    final sections = sectionOnly
        ? article.sections.where((section) => section.id == fragment)
        : article.sections;
    return Scaffold(
      appBar: AppBar(
        title: Text(article.title),
        leading: _helpBack(context, l10n.helpBackArticle),
      ),
      body: SafeArea(
        child: TelevisionReaderScroll(
          label: article.title,
          child: ListView(
          primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional
              ? true
              : null,
          padding: const EdgeInsets.all(16),
          children: [
            if (openStereo case final stereo?)
              if (stereoAccess case final access?)
                ValueListenableBuilder<StereoCheckAccess>(
                  valueListenable: access,
                  builder: (_, value, _) => StereoCheckEntry(
                    label: l10n.helpOpenStereo, access: value, onOpen: stereo,
                  ),
                )
              else
                StereoCheckEntry(label: l10n.helpOpenStereo,
                  access: StereoCheckAccess.ready, onOpen: stereo),
            if (openRelated case final action?)
              OutlinedButton(
                onPressed: action,
                child: Text(
                  article.id == 'app-create'
                      ? l10n.helpOpenCreate
                      : l10n.helpOpenOfficial,
                ),
              ),
            if (article.id == 'smart-play')
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(l10n.helpWebsitePlayerNote),
              ),
            if (((_helpLocale(l10n) == null &&
                        article.id != AppHelpTopic.quickPlay.id) ||
                    (article.uri != null && !localizedReference) ||
                    missingNativeTranslation) &&
                !l10n.localeName.startsWith('en'))
              Text(l10n.helpEnglishGuideNotice),
            if (article.id == 'app-language' && regularLocaleAvailable)
              TranslationReportEntry(
                scope: TranslationReviewScope.forView(
                  locale: Localizations.localeOf(context).toLanguageTag(),
                  resolvedLocale: Localizations.localeOf(context)
                      .toLanguageTag(),
                  provisional: true,
                  contextId: 'app-language',
                  surface: TranslationSurface.help,
                ),
              ),
            for (final section in sections) ...[
              if (section.title.isNotEmpty)
                Semantics(
                  header: true,
                  child: Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              for (final block in section.blocks) ...[
                const SizedBox(height: 8),
                Text(block.text),
                if (block.links.isNotEmpty)
                  Wrap(
                    children: [
                      for (final link in block.links)
                        TextButton(
                          onPressed: () => openLink(context, link.uri),
                          child: Text(link.label),
                        ),
                    ],
                  ),
              ],
              const SizedBox(height: 16),
            ],
            if (!sectionOnly &&
                article.id == AppHelpTopic.quickPlay.id &&
                l10n.localeName.startsWith('en'))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Image.asset(
                  _quickPlayScreenshot,
                  width: 300,
                  semanticLabel: l10n.helpQuickPlayScreenshot,
                ),
              ),
            if (!sectionOnly &&
                article.id == AppHelpTopic.quickPlay.id &&
                l10n.localeName.startsWith('en'))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Image.asset(
                  _quickCustomBackgroundScreenshot,
                  width: 300,
                  semanticLabel: l10n.helpQuickCustomBackgroundScreenshot,
                ),
              ),
            if (!sectionOnly &&
                article.id == AppHelpTopic.quickPlay.id &&
                l10n.localeName.startsWith('en'))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Image.asset(
                  _quickFavoriteScreenshot,
                  width: 300,
                  semanticLabel: l10n.helpQuickFavoriteScreenshot,
                ),
              ),
            if (!sectionOnly &&
                article.id == AppHelpTopic.previewUpdates.id &&
                l10n.localeName.startsWith('en'))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Image.asset(
                  _previewUpdateScreenshot,
                  width: 300,
                  semanticLabel: l10n.helpPreviewUpdatesScreenshot,
                ),
              ),
            if (openWebsiteGuide case final openWebsite?)
              TextButton(
                onPressed: openWebsite,
                child: Text(l10n.helpWebsiteSmartPlay),
              ),
            if (article.uri case final original?)
              TextButton.icon(
                onPressed: () async {
                  // This is explicitly the original website, not an in-app link.
                  try {
                    if (await openOriginal(original)) return;
                  } catch (_) {}
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ocfStrings(context).helpOpenFailed),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.open_in_new),
                label: Text(l10n.helpWebsiteOriginal),
              ),
          ],
          ),
        ),
      ),
    );
  }
}
