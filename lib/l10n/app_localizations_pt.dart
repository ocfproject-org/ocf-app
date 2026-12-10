// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get tabPlay => 'Ouvir';

  @override
  String get tabLibrary => 'Biblioteca';

  @override
  String get tabCreate => 'Criar';

  @override
  String get tabSettings => 'Configurações';

  @override
  String get listenHeading => 'Ouvir';

  @override
  String get listenDescription =>
      'Escolha uma gravação oficial do OCF e comece a ouvir.';

  @override
  String get checkStereo => 'Testar os canais esquerdo e direito';

  @override
  String get hideStereoTip => 'Ocultar dica de estéreo';

  @override
  String get browseOfficial => 'Explorar gravações oficiais';

  @override
  String get playTabPaths =>
      'Use a Biblioteca para ouvir seus áudios ou Criar para montar uma sessão personalizada.';

  @override
  String get personalPractice => 'Prática pessoal';

  @override
  String get affirmations => 'Afirmações';

  @override
  String get myMorning => 'Minha manhã';

  @override
  String get newToOcf => 'É a sua primeira vez no OCF?';

  @override
  String get quickTourDescription =>
      'Veja onde ouvir, criar e mudar as configurações.';

  @override
  String get takeQuickTour => 'Fazer um tour rápido';

  @override
  String get dismiss => 'Fechar';

  @override
  String get realityChecks => 'Testes de realidade';

  @override
  String get addAudio => 'Adicionar WAV, FLAC ou MP3';

  @override
  String get trimAudio => 'Abrir áudio para recortar';

  @override
  String get addSyntheticReference => 'Adicionar referência estéreo sintética';

  @override
  String get officialAudio => 'Áudio oficial do OCF';

  @override
  String get templateRecordings => 'Gravações de modelos';

  @override
  String get libraryEmpty => 'Os áudios importados ou gravados aparecem aqui.';

  @override
  String get createDescription =>
      'Misture um fundo sonoro com seu áudio, monte uma linha do tempo ou abra uma sessão salva.';

  @override
  String get customMix => 'Mixagem personalizada';

  @override
  String get buildMix => 'Criar uma mixagem personalizada';

  @override
  String get buildTimeline => 'Montar uma linha do tempo para a sessão';

  @override
  String get playLocal => 'Reproduzir áudio local ou ruído';

  @override
  String get buildPersonalFunction => 'Criar uma função pessoal';

  @override
  String get spanishRecordingPreview => 'Gravar Nutricia em espanhol (prévia)';

  @override
  String get spanishRecordingPreviewDetail =>
      'Roteiro provisório em espanhol para você fazer suas próprias gravações. Esta prévia usa o encerramento padrão para despertar e não inclui áudio oficial em espanhol.';

  @override
  String get sharedVoice => 'Configurar a voz compartilhada';

  @override
  String get recordClip => 'Gravar um trecho de voz';

  @override
  String get importExportSession => 'Importar ou exportar uma sessão';

  @override
  String get openQuickTour => 'Abrir o tour rápido';

  @override
  String get listeningHelp => 'Ajuda para ouvir';

  @override
  String get appearance => 'Aparência';

  @override
  String get appTheme => 'Tema do aplicativo';

  @override
  String get systemTheme => 'Sistema';

  @override
  String get lightTheme => 'Claro';

  @override
  String get darkTheme => 'Escuro';

  @override
  String get themeDescription =>
      'A opção Sistema segue o tema claro ou escuro do dispositivo.';

  @override
  String get stereoCheck => 'Teste estéreo';

  @override
  String get practiceReminders => 'Lembretes de prática';

  @override
  String get importWebsiteBackup => 'Importar backup do site';

  @override
  String get backupRestore => 'Backup e restauração do aplicativo';

  @override
  String get manageStorage => 'Gerenciar armazenamento local';

  @override
  String get openSessionPortability =>
      'Abrir importação e exportação de sessões';

  @override
  String get licenses => 'Licenças de código aberto';

  @override
  String get nowPlaying => 'Em reprodução';

  @override
  String get backToBrowsing => 'Voltar à navegação';

  @override
  String get preparingPlayback => 'Preparando a reprodução';

  @override
  String get playing => 'Reproduzindo';

  @override
  String get paused => 'Em pausa';

  @override
  String get stopped => 'Parado';

  @override
  String get timerEnded => 'Temporizador encerrado';

  @override
  String get decodeFailed =>
      'A reprodução parou porque não foi possível decodificar uma fonte.';

  @override
  String get localPlayback => 'Reprodução local';

  @override
  String get localPlaybackIntro =>
      'Áudio local e ruído estéreo. Não é preciso ter conta nem conexão.';

  @override
  String get importingAudio => 'Importando áudio…';

  @override
  String get sessionsPortability => 'Sessões e portabilidade';

  @override
  String get mixLayers => 'Misturar várias camadas';

  @override
  String get saveMix => 'Salvar a mixagem como sessão com nome';

  @override
  String get repeatRecording => 'Repetir toda a gravação';

  @override
  String get fadeSleep => 'Reduzir o volume antes do fim do temporizador';

  @override
  String get stop => 'Parar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get languageLabel => 'Idioma do aplicativo';

  @override
  String get systemLanguage => 'Usar idioma do dispositivo';

  @override
  String get languageHelp =>
      'Muda os menus e controles traduzidos do aplicativo. Não muda o idioma das gravações nem o texto dos comandos de ativação.';

  @override
  String get languageLoadError =>
      'Não foi possível ler o idioma salvo do aplicativo.';

  @override
  String get languageSaveError =>
      'Não foi possível salvar o idioma do aplicativo. Tente novamente.';

  @override
  String get couldNotSavePreference =>
      'Não foi possível salvar essa preferência. Tente novamente.';

  @override
  String backToDestination(String destination) {
    return 'Voltar para $destination';
  }

  @override
  String savedTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tomadas salvas',
      one: '1 tomada salva',
    );
    return '$_temp0';
  }

  @override
  String get guideIndexTitle => 'Guias de funções';

  @override
  String get guideIndexButton => 'Guias e sequências de funções';

  @override
  String get guideHowTo => 'Como usar esta função';

  @override
  String get guideStackCue => 'Comando selecionado para a sequência';

  @override
  String get guidePrimaryCue => 'Ativação principal';

  @override
  String get guideSecondaryCue => 'Comando secundário';

  @override
  String get guideStepsPending =>
      'Não foram publicados passos de ativação para este comando.';

  @override
  String get guideStepsAbsent =>
      'Não há passos de ativação especificados. Não deduza o procedimento pelo comando.';

  @override
  String get guideDuration => 'Uso e duração';

  @override
  String get guideAphantasia => 'Dica para pessoas com afantasia';

  @override
  String get guidePreparationTitle => 'Aprendizado de preparação';

  @override
  String get guidePreparationFirst => 'Primeiro, a preparação';

  @override
  String get guidePreparationBody =>
      'Conclua o Aprendizado de preparação antes de usar qualquer função do OCF. Só pule essa etapa se você já aprendeu com a faixa oficial de preparação do Human Plus.';

  @override
  String get guideOpenPreparation => 'Abrir Aprendizado de preparação';

  @override
  String get guidePrior => 'Prática prévia opcional';

  @override
  String get guideEnergyPrior =>
      'Se você já conhece essa prática, pode usá-la durante a Esfera de energia. Também é possível aprender a Esfera de energia separadamente.';

  @override
  String get guideRelated => 'Explorar práticas relacionadas';

  @override
  String get guideNoRelated =>
      'Não há práticas relacionadas na lista. Você pode escolher esta separadamente.';

  @override
  String get guideRelatedOptional =>
      'Esses links são sugestões opcionais em um único sentido, não pré-requisitos.';

  @override
  String get guideChains => 'Sequências de funções';

  @override
  String get guideChainDescription =>
      'Sequências opcionais. Você pode usar a sequência completa ou escolher práticas individuais. Nada é reproduzido automaticamente.';

  @override
  String get guideHistory => 'Histórico de alterações da função';

  @override
  String guideHistoryNotes(String revision) {
    return 'Até cinco revisões do arquivo-fonte canônico, até $revision. Isso não inclui alterações antigas ou de arquivos compartilhados e não confirma a publicação de uma nova gravação.';
  }

  @override
  String get guideNoHistory =>
      'Não há registros de alterações do código-fonte para esta revisão.';

  @override
  String get guideOpenRecordings => 'Abrir gravações disponíveis';

  @override
  String get guideNoRecordings =>
      'Nenhuma gravação publicada consta no catálogo deste aplicativo.';

  @override
  String get guideAll => 'Todos os guias de funções';

  @override
  String get guideEnglishProse =>
      'Alguns detalhes do guia estão em inglês por enquanto.';

  @override
  String get guideEnglishOnly =>
      'Este guia ainda não foi traduzido. Ele é exibido em inglês.';

  @override
  String guideNumberedEntry(int index, String title) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return '$indexString. $title';
  }

  @override
  String get browseHelp =>
      'Reproduza a gravação mais recente da lista ou abra uma sessão para ver edições anteriores e o Smart Play. Salvar para ouvir offline mantém uma cópia.';

  @override
  String get browseRetryFormat =>
      'Tentar ler novamente a preferência de formato de áudio';

  @override
  String get browseCatalogOpening => 'Abrindo o catálogo oficial';

  @override
  String get browseCatalogLoad => 'Carregar catálogo oficial';

  @override
  String get browseCatalogRefresh => 'Atualizar catálogo';

  @override
  String get browseEditionDownload => 'Baixar uma edição completa';

  @override
  String get browseExternalPreparationLearned =>
      'A preparação oficial do Human Plus está marcada como aprendida';

  @override
  String get browseSearch => 'Buscar sessões';

  @override
  String get browseFilter => 'Filtrar sessões';

  @override
  String get browseSurprise => 'Surpreenda-me';

  @override
  String get browseLearnedDescription =>
      'Mostra a edição marcada mais recente de cada sessão.';

  @override
  String get browseUnlearnedDescription =>
      'Mostra as sessões cuja edição mais recente não está marcada como aprendida.';

  @override
  String get browseNoMatches =>
      'Nenhuma sessão corresponde à busca e ao filtro.';

  @override
  String browseCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessões',
      one: '1 sessão',
    );
    return '$_temp0';
  }

  @override
  String get browseBack => 'Voltar às sessões';

  @override
  String browsePlayLatest(String title) {
    return 'Reproduzir a edição mais recente de $title';
  }

  @override
  String browsePlayEdition(String title, String edition) {
    return 'Reproduzir $title, edição $edition';
  }

  @override
  String get browseAll => 'Todas as sessões';

  @override
  String get browseUnlearned => 'Não aprendidas';

  @override
  String get browseLearned => 'Aprendidas';

  @override
  String get browseTodo => 'A fazer';

  @override
  String get browseFavorites => 'Favoritas';

  @override
  String get browseNoListens => 'Sem escutas completas';

  @override
  String get browseListenedOnce => 'Uma escuta completa';

  @override
  String get browseListenedAgain => 'Duas ou mais escutas completas';

  @override
  String get detailCuesAndPractice => 'Comandos e formas de praticar';

  @override
  String get detailCues => 'Comandos';

  @override
  String get detailEditionLabel => 'Edição da gravação';

  @override
  String detailEditionIdentity(String edition, String locale, String voice) {
    return 'Edição $edition · $locale · $voice';
  }

  @override
  String get detailReadingFormat => 'Lendo o formato de áudio preferido…';

  @override
  String detailOriginal(String format, double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Gravação original · $format · $sizeString MB';
  }

  @override
  String detailFormatUnavailable(String format) {
    return 'Esta gravação não está disponível em $format. Você pode escolher outro formato publicado abaixo.';
  }

  @override
  String detailSource(String revision) {
    return 'Revisão da fonte $revision';
  }

  @override
  String get detailPlayOffline => 'Reproduzir gravação offline';

  @override
  String detailWillFetch(String format) {
    return 'Ao reproduzir, $format será baixado, a menos que você o salve antes para ouvir offline.';
  }

  @override
  String detailPlaySavedFormat(String format) {
    return 'Reproduzir o $format salvo';
  }

  @override
  String detailPlayPublishedFormat(String format) {
    return 'Reproduzir o $format publicado';
  }

  @override
  String detailReadTranscript(String edition) {
    return 'Ler transcrição · edição $edition';
  }

  @override
  String get detailNoTranscript =>
      'O aplicativo não tem uma transcrição verificada para esta gravação.';

  @override
  String get detailReleaseNotes => 'Notas da versão de áudio';

  @override
  String detailReleaseScope(String release) {
    return 'Versão de áudio: $release. Estas notas se referem à versão, não necessariamente a esta função.';
  }

  @override
  String get detailNoReleaseNotes =>
      'O aplicativo não tem notas da versão de áudio para esta edição.';

  @override
  String detailSavedFormats(String formats) {
    return 'Salvo neste dispositivo: $formats.';
  }

  @override
  String get detailFavorite => 'Favorita';

  @override
  String get detailImportedLearned =>
      'Esta edição foi marcada como aprendida em uma biblioteca importada.';

  @override
  String get detailUnmarkLearned => 'Desmarcar esta edição como aprendida';

  @override
  String get detailMarkLearned => 'Marcar esta edição como aprendida';

  @override
  String get detailPlaybackActive => 'Pare a sessão atual para iniciar outra.';

  @override
  String get detailEditableCopy => 'Criar uma cópia editável';

  @override
  String get detailSmartSettings => 'Configurações do Smart Play';

  @override
  String get detailCopyToFolder => 'Copiar gravação para uma pasta';

  @override
  String get detailKeepOffline => 'Salvar para ouvir offline';

  @override
  String detailVerifyFormat(String format) {
    return 'Verificar ou baixar $format novamente';
  }

  @override
  String detailKeepFormat(String format) {
    return 'Salvar $format para ouvir offline';
  }

  @override
  String detailKeepAlternate(String format) {
    return 'Salvar $format para ouvir offline em vez disso';
  }

  @override
  String get detailProgress => 'Progresso do download oficial';

  @override
  String get transcriptTitle => 'Transcrição da gravação';

  @override
  String get transcriptFailed =>
      'Não foi possível carregar a transcrição verificada desta edição. Verifique a conexão e tente novamente. Nenhuma outra edição será usada no lugar.';

  @override
  String get transcriptRetry => 'Tentar carregar a transcrição novamente';

  @override
  String get transcriptProgress => 'Carregando a transcrição desta edição';

  @override
  String get detailCopyTitle => 'Copiar gravação';

  @override
  String get detailCopyIntro =>
      'Escolha o formato desta cópia. Sua preferência de áudio não será alterada.';

  @override
  String get detailCopyFormat => 'Formato da cópia';

  @override
  String detailCopyNotPublished(String format) {
    return 'Esta gravação não foi publicada em $format.';
  }

  @override
  String detailCopyDownloadFirst(String format) {
    return 'Baixe e salve o $format original para ouvir offline. Depois, escolha onde copiá-lo.';
  }

  @override
  String detailCopyWithoutConversion(String format) {
    return 'Copie o $format original sem convertê-lo.';
  }

  @override
  String get detailCopyChooseFolder => 'Escolher pasta';

  @override
  String get detailCopyDownloadAndCopy => 'Baixar e copiar';

  @override
  String get offlineEditionTitle => 'Baixar uma edição offline';

  @override
  String get offlineEditionMissing =>
      'Carregue o catálogo oficial para escolher uma edição das gravações.';

  @override
  String get offlineEditionIntro =>
      'Escolha uma edição para guardar no OCF. Mantenha o app aberto durante o download ou pause e retome depois. Após a verificação, você poderá ouvir as gravações sem internet.';

  @override
  String get offlineEditionSelector => 'Edição das gravações';

  @override
  String get offlineEditionFormat => 'Formato das gravações originais';

  @override
  String offlineEditionInventory(String format, int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString gravações originais',
      one: '$countString gravação original',
    );
    return '$_temp0 ($format) · $size';
  }

  @override
  String offlineEditionFormatUnavailable(String format) {
    return 'Nem todas as gravações desta edição estão disponíveis em $format. Escolha outro formato para baixá-la.';
  }

  @override
  String offlineEditionExtrasSize(String size) {
    return 'Reprodução inteligente e transcrições · $size';
  }

  @override
  String offlineEditionTotalSize(String size) {
    return 'Tamanho total do pacote · $size';
  }

  @override
  String get offlineEditionTranscripts =>
      'Inclui as transcrições publicadas correspondentes quando disponíveis.';

  @override
  String get offlineEditionAddSmart => 'Adicionar Smart Play';

  @override
  String get offlineEditionIncludeSmart => 'Incluir Smart Play';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Adiciona opções de reprodução offline só no OCF. Deixe desmarcado para baixar apenas os originais e as transcrições disponíveis.';

  @override
  String get offlineEditionNoMp3Smart =>
      'Esta edição não oferece reprodução inteligente em MP3. Nenhum arquivo FLAC de reprodução inteligente será baixado.';

  @override
  String get offlineEditionNoSmart =>
      'Esta edição não oferece um download compatível com o Smart Play.';

  @override
  String get offlineEditionSmartUnavailable =>
      'O inventário verificado do Smart Play desta edição não está disponível nesta versão do app.';

  @override
  String get offlineEditionMetered => 'Permitir download em rede limitada';

  @override
  String get offlineEditionMeteredHelp =>
      'Desativado por padrão. Os dados móveis podem consumir a franquia do seu plano.';

  @override
  String get offlineEditionVerified => 'Download concluído e verificado.';

  @override
  String get offlineEditionResume => 'Retomar ou reparar a edição';

  @override
  String get offlineEditionDownload => 'Baixar esta edição';

  @override
  String get offlineEditionPause => 'Pausar download';

  @override
  String offlineEditionCopy(String format) {
    return 'Copiar gravações $format para uma pasta';
  }

  @override
  String offlineEditionTranscriptSize(String size) {
    return 'Transcrições · $size';
  }

  @override
  String get offlineEditionRemoveDownload => 'Remover o download da edição';

  @override
  String get offlineEditionPausing =>
      'Pausando. Os arquivos concluídos serão mantidos.';

  @override
  String get offlineEditionPaused =>
      'Download pausado. Você pode retomar sem baixar novamente os arquivos concluídos.';

  @override
  String get offlineEditionInternet =>
      'Conecte-se a uma rede com acesso à internet para continuar.';

  @override
  String get offlineEditionUnmetered =>
      'Use uma rede sem limite de dados ou permita o download em rede limitada.';

  @override
  String offlineEditionSpace(String size) {
    return 'Não há espaço livre suficiente. O download ainda precisa de cerca de $size, além de espaço de trabalho.';
  }

  @override
  String get offlineEditionCheck =>
      'Verificando a edição e o espaço disponível…';

  @override
  String get offlineEditionConnectionChanged =>
      'A conexão mudou. Os arquivos concluídos foram mantidos. Retome em uma rede permitida.';

  @override
  String offlineEditionReady(String version) {
    return 'A edição $version está pronta para uso offline.';
  }

  @override
  String get offlineEditionFailed =>
      'O download parou. Verifique a conexão e o espaço livre e depois retome. Os arquivos concluídos foram mantidos.';

  @override
  String offlineEditionRemoveTitle(String version) {
    return 'Remover a edição $version?';
  }

  @override
  String get offlineEditionDownloadedHeading => 'Edições baixadas';

  @override
  String get offlineEditionRemoveHelp =>
      'Isso remove os downloads desta edição no app, incluindo ambos os formatos, os arquivos de reprodução inteligente e as transcrições. As gravações salvas separadamente e as pastas exportadas serão mantidas. Suas sessões personalizadas, modelos, gravações e outras edições serão mantidos.';

  @override
  String get offlineEditionKeep => 'Manter';

  @override
  String get offlineEditionRemove => 'Remover edição';

  @override
  String get offlineEditionRemoved => 'Edição removida.';

  @override
  String get offlineEditionRemoveFailed =>
      'Não foi possível remover esta edição. Pare a reprodução ou as transferências e tente novamente.';

  @override
  String get offlineEditionCopyFailed =>
      'Não foi possível copiar a edição. Verifique a pasta de destino e o espaço livre.';

  @override
  String offlineEditionTrack(int current, int total, String title) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Gravação $currentString de $totalString: $title';
  }

  @override
  String get offlineEditionSmartProgress =>
      'Salvando o Smart Play para uso offline';

  @override
  String get offlineEditionVerifiedProgress => 'Edição verificada';

  @override
  String get officialStatusCheckOffline =>
      'Não foi possível verificar a cópia offline.';

  @override
  String get officialStatusListFailed =>
      'Não foi possível salvar a alteração na lista. Tente novamente.';

  @override
  String get officialStatusMissingCatalog =>
      'Não há catálogo local disponível. Tente carregar o catálogo oficial.';

  @override
  String officialStatusCheckRelease(String format) {
    return 'Verificando a edição e iniciando o download em $format…';
  }

  @override
  String get officialStatusCheckCatalog => 'Verificando o catálogo oficial…';

  @override
  String officialStatusDownloading(String format) {
    return 'Baixando o arquivo $format verificado…';
  }

  @override
  String officialStatusSaved(String format) {
    return 'Arquivo $format salvo para ouvir offline.';
  }

  @override
  String get officialStatusCatalogCheckingGuides =>
      'Catálogo atualizado. Verificando os guias das sessões…';

  @override
  String get officialStatusCatalogUpdated =>
      'Catálogo e guias atualizados. Nenhum áudio foi baixado.';

  @override
  String get officialStatusGuidesCancelled =>
      'Atualização dos guias cancelada. Os guias existentes foram mantidos.';

  @override
  String get officialStatusGuidesFailed =>
      'Catálogo atualizado. Não foi possível atualizar os guias das sessões.';

  @override
  String get officialStatusCancelled =>
      'Operação cancelada. O áudio offline foi mantido.';

  @override
  String get officialStatusReleaseFailed =>
      'Não foi possível acessar a edição oficial. O áudio offline foi mantido.';

  @override
  String get officialStatusReleaseInvalid =>
      'Não foi possível verificar a edição oficial. O áudio offline foi mantido.';

  @override
  String get officialStatusEditionInvalid =>
      'Não foi possível abrir as edições offline. Atualize o catálogo oficial e tente novamente.';

  @override
  String officialStatusVerifyingCopy(String format) {
    return 'Verificando o arquivo $format salvo…';
  }

  @override
  String officialStatusCopyFailed(String format) {
    return 'Não foi possível copiar o arquivo $format. Verifique o destino e o espaço livre.';
  }

  @override
  String officialStatusCopyInvalid(String format) {
    return 'Não foi possível verificar o arquivo $format salvo. Baixe-o novamente antes de copiar.';
  }

  @override
  String officialStatusCopyOne(String name, String folder) {
    return '$name foi copiado para $folder.';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString arquivos MP3 foram copiados para $folder.';
  }

  @override
  String officialStatusCopyPartial(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Foram copiados $countString antes de a cópia parar. Verifique os arquivos offline, o acesso à pasta e o espaço livre. Pode haver um arquivo incompleto na pasta selecionada.';
  }

  @override
  String officialStatusPreparing(String format) {
    return 'Preparando o arquivo $format…';
  }

  @override
  String officialStatusSavedInvalid(String format) {
    return 'Não foi possível verificar o arquivo $format salvo. Nenhum download foi iniciado.';
  }

  @override
  String officialStatusDownloadingTemporary(String format) {
    return 'Baixando o arquivo $format apenas para esta reprodução…';
  }

  @override
  String get officialStatusPlaybackCancelled =>
      'Download para reprodução cancelado.';

  @override
  String officialStatusPlaybackFailed(String format) {
    return 'Não foi possível reproduzir a gravação em $format. Verifique a conexão ou escolha um formato salvo.';
  }

  @override
  String officialStatusPlaybackInvalid(String format) {
    return 'Não foi possível verificar a gravação em $format. Tente atualizar o catálogo ou escolha um formato salvo.';
  }

  @override
  String get officialStatusTemplateInvalid =>
      'Não foi possível abrir uma cópia editável desta gravação.';

  @override
  String helpTopic(String topic) {
    return 'Ajuda: $topic';
  }

  @override
  String get helpTitle => 'Ajuda para ouvir';

  @override
  String get helpBackSettings => 'Voltar para Configurações';

  @override
  String get helpBackArticle => 'Voltar para a página de ajuda anterior';

  @override
  String get helpLoadFailed =>
      'Não foi possível ler os guias incluídos no app.';

  @override
  String get helpIntro =>
      'Aprenda a ouvir, usar o Smart Play e criar sessões no app. Os guias estão disponíveis offline.';

  @override
  String get helpSearch => 'Pesquisar na ajuda';

  @override
  String get helpReference => 'Referência do OCF';

  @override
  String get helpNoMatch => 'Nenhuma seção correspondente foi encontrada.';

  @override
  String get helpOpenCreate => 'Abrir Criar';

  @override
  String get helpOpenOfficial => 'Explorar gravações oficiais no app';

  @override
  String get helpOpenStereo => 'Abrir o teste de som estéreo';

  @override
  String get helpOpenFailed => 'Não foi possível abrir o site.';

  @override
  String get helpWebsitePlayerNote =>
      'Esta referência descreve o player do site. No app, abra as configurações do Smart Play nos detalhes de uma gravação compatível.';

  @override
  String get helpWebsiteSmartPlay => 'Referência do Smart Play no site';

  @override
  String get helpWebsiteOriginal => 'Abrir o original no site do OCF';

  @override
  String get helpEnglishGuideNotice =>
      'Por enquanto, o texto dos guias e a pesquisa estão em inglês.';

  @override
  String get helpTopicListen => 'primeiros passos';

  @override
  String get helpTopicPlayer => 'reprodução e temporizadores';

  @override
  String get helpTopicSmartPlay => 'Smart Play';

  @override
  String get helpTopicOffline => 'gravações oficiais e reprodução offline';

  @override
  String get helpTopicStereo => 'teste de som estéreo';

  @override
  String get helpTopicLibrary => 'sua biblioteca';

  @override
  String get helpTopicTrim => 'recorte de áudio';

  @override
  String get helpTopicCreate => 'mixagens e linhas do tempo';

  @override
  String get helpTopicVoices => 'gravação e vozes reutilizáveis';

  @override
  String get helpTopicPractice => 'Afirmações e Minha manhã';

  @override
  String get helpTopicReminders => 'lembretes de prática';

  @override
  String get helpTopicReality => 'testes de realidade';

  @override
  String get helpTopicSessionFiles => 'arquivos de sessão e exportações';

  @override
  String get helpTopicAppBackup => 'backup e restauração do app';

  @override
  String get helpTopicWebsiteBackup => 'importação do backup do site';

  @override
  String get reminderBack => 'Voltar para a página anterior';

  @override
  String get reminderRealityPage => 'Lembretes de testes de realidade';

  @override
  String get reminderTitle => 'Lembretes de prática';

  @override
  String get reminderRealityPath => 'Teste de realidade';

  @override
  String get reminderPath => 'Lembretes';

  @override
  String get reminderPrivacy =>
      'Todos os lembretes são opcionais. Eles ficam neste dispositivo e não exibem seu texto pessoal na tela de bloqueio.';

  @override
  String get reminderChecking => 'Verificando lembretes';

  @override
  String get reminderAndroidOnly =>
      'O envio de lembretes está disponível no Android.';

  @override
  String get reminderAffirmation => 'Lembrete diário de afirmações';

  @override
  String get reminderAffirmationTime => 'Horário das afirmações';

  @override
  String get reminderMorning => 'Lembrete diário de Minha manhã';

  @override
  String get reminderMorningTime => 'Horário de Minha manhã';

  @override
  String get reminderReality => 'Testes de realidade';

  @override
  String get reminderSafeCheck =>
      'Escolha um teste que você possa fazer com segurança onde estiver. Os lembretes mostrarão as instruções dele.';

  @override
  String get reminderChooseChecks => 'Escolher testes de realidade';

  @override
  String get reminderChecksPer => 'Testes por notificação';

  @override
  String get reminderAllChecks => 'Todos os testes selecionados';

  @override
  String reminderShuffle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Sortear $countString testes';
  }

  @override
  String get reminderNotificationPreview => 'Prévia da notificação';

  @override
  String get reminderNotificationExample => 'Prévia da notificação (exemplo)';

  @override
  String get reminderCadence => 'Frequência';

  @override
  String get reminderHourly => 'A cada hora';

  @override
  String get reminderRandom => 'Em horários aleatórios';

  @override
  String get reminderDayStart => 'Início do período de testes';

  @override
  String get reminderDayEnd => 'Fim do período de testes';

  @override
  String get reminderRandomCount => 'Testes aleatórios por dia';

  @override
  String get reminderQuietDay =>
      'Não haverá testes de realidade fora do período diurno escolhido.';

  @override
  String get reminderBedtime => 'Sinais noturnos';

  @override
  String get reminderEnableBedtime => 'Ativar sinais noturnos';

  @override
  String get reminderBedtimeHelp =>
      'Tons curtos opcionais no horário que você escolher. OCF não detecta o sono. O Android pode atrasar ou pular um sinal. O volume das notificações e o modo Não perturbe continuam valendo.';

  @override
  String get reminderBedtimeTone => 'Tom noturno';

  @override
  String get reminderPreviewTone => 'Ouvir o tom';

  @override
  String get reminderPreviewPolicy =>
      'As amostras usam o volume de mídia e a saída de áudio atual. Os sinais programados usam as configurações de notificação do Android.';

  @override
  String get reminderBedtimeStart => 'Início do período noturno';

  @override
  String get reminderBedtimeEnd => 'Fim do período noturno';

  @override
  String get reminderInterval => 'Intervalo';

  @override
  String reminderMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutos',
      one: '$countString minuto',
    );
    return '$_temp0';
  }

  @override
  String get reminderCap => 'Máximo de sinais por noite';

  @override
  String get reminderPair => 'Combinar com um teste (opcional)';

  @override
  String get reminderNoPreference => 'Sem preferência';

  @override
  String get reminderBedtimeQuiet =>
      'O primeiro sinal é programado um intervalo após o início. Nenhum sinal toca no horário final.';

  @override
  String get reminderDream => 'Lembrete de sonhos';

  @override
  String get reminderDreamOnce => 'Tom único para sonhos';

  @override
  String get reminderDreamHelp =>
      'Toca um tom curto uma vez, sem repetir nem exigir que você o dispense. As configurações de volume, notificações e Não perturbe do celular continuam valendo.';

  @override
  String get reminderChooseDate => 'Escolher data e horário';

  @override
  String get reminderDreamTone => 'Tom para sonhos';

  @override
  String get reminderPrecise => 'Configurações de alarmes exatos do Android';

  @override
  String get reminderDeliveryLate => 'O Android pode atrasar lembretes comuns.';

  @override
  String get reminderRefill =>
      'Lembretes diários e testes de realidade são programados com até 18 dias de antecedência. Abra o OCF para atualizá-los. O Android pode atrasar lembretes comuns.';

  @override
  String get reminderSave => 'Salvar lembretes';

  @override
  String get reminderDeviceTone => 'Tom de notificação do dispositivo';

  @override
  String get reminderChime => 'Sino suave';

  @override
  String get reminderBell => 'Campainha suave';

  @override
  String reminderPreviewing(String tone) {
    return 'Reproduzindo amostra: $tone…';
  }

  @override
  String get reminderMuted =>
      'O volume de mídia está silenciado. Aumente o volume e tente ouvir o tom novamente.';

  @override
  String get reminderPreviewFailed =>
      'Não foi possível reproduzir a amostra. Verifique a saída de áudio e tente novamente.';

  @override
  String reminderClockLabel(String label, String time) {
    return '$label: $time';
  }

  @override
  String get reminderOpenFailed =>
      'Não foi possível abrir as configurações de lembretes. Nada foi alterado.';

  @override
  String get reminderBedtimeOff =>
      'Os sinais noturnos estão desativados. Para salvar outras alterações, permita as notificações.';

  @override
  String get reminderRealityOff =>
      'Teste de realidade salvo. Os lembretes estão desativados.';

  @override
  String get reminderOff => 'Os lembretes estão desativados.';

  @override
  String get reminderInexact =>
      'Alterações salvas. O tom para sonhos pode atrasar se você não permitir alarmes exatos no Android.';

  @override
  String get reminderSaved => 'Lembretes salvos.';

  @override
  String get reminderSaveFailed =>
      'Não foi possível programar os lembretes. Verifique as configurações de notificação e tente novamente.';

  @override
  String get reminderAlarmSettingsFailed =>
      'Não foi possível abrir as configurações de alarmes do Android.';

  @override
  String get reminderClockSkipped =>
      'Esse horário não existe por causa de uma mudança no relógio. Escolha outro.';

  @override
  String get reminderInvalidDraft =>
      'Não foi possível salvar essas configurações. Revise suas escolhas e tente novamente.';

  @override
  String get reminderUnsupported =>
      'Esta versão não oferece suporte a notificações.';

  @override
  String get reminderDenied =>
      'As notificações não foram ativadas. Suas configurações anteriores não mudaram.';

  @override
  String get reminderDreamFuture =>
      'Escolha um lembrete de sonhos para os próximos 30 dias.';

  @override
  String get reminderShortWindow =>
      'Escolha um período de pelo menos 15 minutos no mesmo dia.';

  @override
  String get reminderRandomFit =>
      'Escolha de 1 a 12 testes aleatórios que caibam no período selecionado.';

  @override
  String get reminderWindowAndCap =>
      'Escolha um período noturno maior que o intervalo, com até quatro sinais.';

  @override
  String get reminderCheckDialog => 'Testes de realidade nos lembretes';

  @override
  String get reminderCheckDialogHelp =>
      'Escolha pelo menos um. A notificação pode mostrar todos os testes selecionados ou sortear alguns deles.';

  @override
  String reminderManageCheck(String name) {
    return 'Gerenciar $name';
  }

  @override
  String get reminderEditCheck => 'Editar';

  @override
  String get reminderRemoveCheck => 'Remover';

  @override
  String get reminderAddCheck => 'Adicionar teste personalizado';

  @override
  String get reminderCancel => 'Cancelar';

  @override
  String get reminderUseChecks => 'Usar testes selecionados';

  @override
  String reminderDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String get realityCheckStandardLabel => 'Perguntar e observar';

  @override
  String get realityCheckStandardPrompt =>
      'Estou sonhando? Faça uma pausa e perceba o que acontece ao redor.';

  @override
  String get realityCheckFingerThroughPalmLabel => 'Dedo contra a palma';

  @override
  String get realityCheckFingerThroughPalmPrompt =>
      'Pressione levemente um dedo contra a palma da outra mão. Ele atravessa de forma inesperada? Nunca force.';

  @override
  String get realityCheckStretchFingerLabel => 'Esticar um dedo';

  @override
  String get realityCheckStretchFingerPrompt =>
      'Puxe levemente um dedo, sem dobrá-lo nem forçá-lo. Ele parece se esticar de um jeito impossível?';

  @override
  String get realityCheckPinchNoseLabel => 'Tapar o nariz e respirar';

  @override
  String get realityCheckPinchNosePrompt =>
      'Aperte suavemente as narinas e tente respirar de leve uma única vez pelo nariz. Solte na hora. O ar ainda passa?';

  @override
  String get realityCheckReadTwiceLabel => 'Ler duas vezes';

  @override
  String get realityCheckReadTwicePrompt =>
      'Leia uma linha curta. Desvie o olhar e leia de novo. Algo mudou?';

  @override
  String get realityCheckCountFingersLabel => 'Contar os dedos';

  @override
  String get realityCheckCountFingersPrompt =>
      'Olhe para uma mão e conte os dedos devagar. Olhe de novo. Algo está estranho?';

  @override
  String get realityCheckCheckTimeLabel => 'Conferir a hora duas vezes';

  @override
  String get realityCheckCheckTimePrompt =>
      'Olhe para um relógio, desvie o olhar e confira de novo. A hora ou o visor mudou de forma inesperada?';

  @override
  String get realityCheckSimpleMathLabel => 'Fazer uma conta simples';

  @override
  String get realityCheckSimpleMathPrompt =>
      'Faça uma soma simples de cabeça e confira de novo. O resultado continua igual?';

  @override
  String get realityCheckMentalFlightLabel => 'Imaginar que está flutuando';

  @override
  String get realityCheckMentalFlightPrompt =>
      'Com os pés no chão, imagine que está flutuando ou voando. Perceba o que acontece. Nunca pule de verdade.';

  @override
  String get realityCheckCheckReflectionLabel => 'Conferir um reflexo';

  @override
  String get realityCheckCheckReflectionPrompt =>
      'Se houver um espelho por perto, desvie o olhar e volte a olhar. Algo no reflexo parece estranho?';

  @override
  String get realityCheckPersonalTotemLabel => 'Totem pessoal';

  @override
  String get realityCheckPersonalTotemPrompt =>
      'Pense no objeto que costuma usar para testar se está sonhando. Ele parece ou se comporta como você espera?';

  @override
  String get realityCheckTraceStepsLabel => 'Relembrar seus passos';

  @override
  String get realityCheckTraceStepsPrompt =>
      'Pense no que aconteceu há alguns minutos. O que você estava fazendo e como chegou aqui?';

  @override
  String get stereoCheckTitle => 'Teste estéreo';

  @override
  String get stereoCheckBack => 'Voltar do teste estéreo';

  @override
  String get stereoCheckInstructions =>
      'Coloque os fones de ouvido e ajuste o volume a um nível confortável. Reproduza um tom de cada vez. Você deve ouvir o esquerdo apenas do lado esquerdo, e o direito apenas do lado direito.';

  @override
  String get stereoCheckPlayLeft => 'Reproduzir tom esquerdo';

  @override
  String get stereoCheckPlayRight => 'Reproduzir tom direito';

  @override
  String get stereoCheckStop => 'Parar teste';

  @override
  String get stereoCheckStopped => 'Teste estéreo interrompido.';

  @override
  String get stereoCheckBusy =>
      'Encerre a sessão atual antes de testar o estéreo.';

  @override
  String get stereoCheckLeftSent =>
      'Tom esquerdo enviado. Você deve ouvi-lo apenas do lado esquerdo.';

  @override
  String get stereoCheckRightSent =>
      'Tom direito enviado. Você deve ouvi-lo apenas do lado direito.';

  @override
  String get stereoCheckNotStarted =>
      'O tom não começou. Pare qualquer áudio em reprodução e tente novamente.';

  @override
  String get stereoCheckFailed =>
      'Não foi possível reproduzir o tom de teste. Verifique a saída de áudio e tente novamente.';

  @override
  String get stereoCheckTroubleshooting =>
      'Se os dois tons saírem dos dois lados, verifique se o áudio mono está ativado. Se os lados estiverem invertidos, confira como colocou os fones. Este teste é opcional e funciona offline.';

  @override
  String get previewTextTitle => 'Prévia da tradução';

  @override
  String get previewTextNotice =>
      'Apenas texto provisório. A gravação oficial e seus comandos continuam em inglês.';

  @override
  String get previewTextNoAudio => 'Não há áudio oficial traduzido.';

  @override
  String get previewTextUnavailable => 'Não foi possível abrir a tradução.';

  @override
  String get previewTextSpoken => 'Comando falado';

  @override
  String get previewTextScript => 'Roteiro';

  @override
  String get previewFullSpanishTitle =>
      'Roteiro completo da sessão em espanhol';

  @override
  String get previewFullSpanishNotice =>
      'Texto provisório da sessão padrão de Nutricia. Não inclui etapas opcionais, reprodução nem gravação.';

  @override
  String get aboutHeading => 'Sobre o OCF';

  @override
  String get aboutReadingBuild => 'Lendo os dados da versão…';

  @override
  String aboutVersion(String version) {
    return 'Versão: $version';
  }

  @override
  String get aboutChangelog => 'Histórico de alterações do app';

  @override
  String aboutBuildNumber(String buildNumber) {
    return 'Número da compilação: $buildNumber';
  }

  @override
  String aboutBuildDateUtc(String buildDateUtc) {
    return 'Data da compilação (UTC): $buildDateUtc';
  }

  @override
  String get aboutDetailsCopied => 'Dados da compilação copiados.';

  @override
  String get aboutCopyDetails => 'Copiar dados da compilação';

  @override
  String get aboutDiagnostics => 'Diagnóstico do aplicativo';

  @override
  String get aboutPrivacyAndroid => 'Política de privacidade do app Android';

  @override
  String get aboutSourceContribute => 'Código-fonte e contribuições';

  @override
  String get aboutCommunityDiscord => 'Discord da comunidade OCF';

  @override
  String get changelogOpenFailed =>
      'Não foi possível abrir o histórico de alterações. Tente novamente';

  @override
  String get changelogOpening => 'Abrindo o histórico de alterações';

  @override
  String changelogInstalledWithVersion(String installedVersion) {
    return 'Versão instalada: $installedVersion';
  }

  @override
  String get changelogInstalledNotesMissing =>
      'Não há notas desta versão instalada no app.';

  @override
  String get changelogAllNotesMissing => 'O app não inclui notas de versão.';

  @override
  String get changelogLatest => 'Versão mais recente incluída';

  @override
  String get changelogOlder => 'Versões anteriores';

  @override
  String get changelogInstalled => 'Versão instalada';

  @override
  String get diagnosticsCleared => 'Dados de diagnóstico apagados.';

  @override
  String get diagnosticsClearFailed =>
      'Não foi possível apagar os dados de diagnóstico salvos.';

  @override
  String get diagnosticsReading => 'Lendo o diagnóstico';

  @override
  String get diagnosticsPrivacy =>
      'O OCF mantém neste dispositivo um pequeno registro de ações do app e códigos de falha. O registro não inclui títulos, gravações, configurações, caminhos de arquivos nem erros brutos. Nada é enviado automaticamente.';

  @override
  String get diagnosticsReview => 'Revisar relatório de problema';

  @override
  String get diagnosticsRefresh => 'Atualizar';

  @override
  String get diagnosticsClear => 'Apagar dados de diagnóstico';

  @override
  String get diagnosticsUnavailable =>
      'Os dados de diagnóstico salvos não estão disponíveis. Alguns eventos recentes só poderão ser consultados até o app fechar.';

  @override
  String get diagnosticsRecent => 'Eventos recentes do app';

  @override
  String get diagnosticsEmpty => 'Ainda não há eventos de diagnóstico.';

  @override
  String get diagnosticsScreenshotFailed =>
      'Não foi possível abrir a prévia da captura de tela. Escolha uma imagem estática PNG ou JPEG com menos de 8 MB.';

  @override
  String get diagnosticsActionFailed =>
      'Não foi possível concluir essa ação. Você pode selecionar o texto do relatório abaixo.';

  @override
  String get diagnosticsShareUnavailable =>
      'O compartilhamento do Android não está disponível.';

  @override
  String get diagnosticsShareCanceled => 'Compartilhamento cancelado.';

  @override
  String get diagnosticsScreenshotPrepareFailed =>
      'Não foi possível preparar a captura de tela. Remova-a e tente novamente ou anexe a imagem por conta própria.';

  @override
  String get diagnosticsShareOpened =>
      'Menu de compartilhamento do Android aberto.';

  @override
  String get diagnosticsShareOpenFailed =>
      'Não foi possível abrir o menu de compartilhamento. Copie o relatório ou anexe a imagem por conta própria.';

  @override
  String get diagnosticsCopied => 'Relatório revisado copiado.';

  @override
  String get diagnosticsEmailOpened =>
      'Rascunho de e-mail aberto. O OCF não o enviou.';

  @override
  String diagnosticsEmailFailed(String support) {
    return 'Não foi possível abrir um rascunho de e-mail. Copie o relatório e envie-o para $support.';
  }

  @override
  String get diagnosticsGithubOpened =>
      'GitHub aberto. Cole o relatório se quiser publicá-lo.';

  @override
  String get diagnosticsGithubFailed =>
      'Não foi possível abrir o GitHub. Copie o relatório e acesse a seção Issues do app OCF.';

  @override
  String get diagnosticsPreparing => 'Preparando o relatório';

  @override
  String get diagnosticsInstructions =>
      'Revise abaixo o relatório exato. No seu rascunho, descreva o que aconteceu e deixe de fora detalhes privados. O botão de e-mail abre um rascunho. As issues do GitHub são públicas: copie o relatório, abra o GitHub e cole-o apenas se quiser compartilhá-lo. O OCF não envia nem publica nada.';

  @override
  String get diagnosticsNoteLabel =>
      'O que você estava tentando fazer? (opcional)';

  @override
  String get diagnosticsNoteHelp =>
      'Não inclua informações pessoais, senhas nem links privados.';

  @override
  String get diagnosticsIncludeDevice =>
      'Incluir marca e modelo do dispositivo';

  @override
  String get diagnosticsReadingDevice => 'Lendo a marca e o modelo…';

  @override
  String get diagnosticsDeviceUnavailable =>
      'A marca e o modelo não estão disponíveis neste dispositivo.';

  @override
  String get diagnosticsDeviceOptional =>
      'Opcional. Desativado até você escolher incluir.';

  @override
  String get diagnosticsReportText => 'Texto do relatório';

  @override
  String get diagnosticsEmailTo => 'Enviar e-mail para: ocf-app@ocfproject.org';

  @override
  String diagnosticsSubjectDisplay(String subject) {
    return 'Assunto do e-mail e título no GitHub: $subject';
  }

  @override
  String get diagnosticsGithubLink =>
      'GitHub: github.com/ocfproject-org/ocf-app/issues';

  @override
  String diagnosticsGithubDraft(String githubBody) {
    return 'Texto do rascunho no GitHub: $githubBody';
  }

  @override
  String get diagnosticsScreenshotGuidance =>
      'Captura de tela opcional: verifique se há dados pessoais. Os botões de rascunho do e-mail e do GitHub não anexam imagens. Se quiser incluir uma captura, anexe-a no seu dispositivo depois de abrir o rascunho.';

  @override
  String get diagnosticsChooseScreenshot => 'Ver prévia de uma captura de tela';

  @override
  String get diagnosticsReplaceScreenshot => 'Escolher outra captura de tela';

  @override
  String get diagnosticsRemoveScreenshot => 'Remover captura de tela';

  @override
  String get diagnosticsScreenshotUnavailable =>
      'Esta plataforma não oferece prévia de captura de tela no app.';

  @override
  String get diagnosticsScreenshotAccessibility =>
      'Captura de tela selecionada, apenas para revisão local';

  @override
  String get diagnosticsShareGuidance =>
      'Compartilhar neste dispositivo abre o menu do Android com o texto revisado e, se selecionada, a imagem exibida na prévia. Você escolhe o app que vai receber o conteúdo. Esse app poderá guardar uma cópia.';

  @override
  String get diagnosticsShare => 'Compartilhar neste dispositivo';

  @override
  String get diagnosticsCopy => 'Copiar relatório';

  @override
  String get diagnosticsEmail => 'Abrir rascunho de e-mail';

  @override
  String get diagnosticsGithub => 'Abrir rascunho no GitHub';

  @override
  String get aboutNotRecorded => 'Não registrado';

  @override
  String get storageActionFailed =>
      'Não foi possível concluir a operação de armazenamento.';

  @override
  String get storageChecking => 'Verificando…';

  @override
  String storageSizeBytes(String bytes) {
    return '$bytes B';
  }

  @override
  String storageSizeKiB(String size) {
    return '$size KiB';
  }

  @override
  String storageSizeMiB(String size) {
    return '$size MiB';
  }

  @override
  String get storageRemoveTitle => 'Remover gravações offline?';

  @override
  String get storageRemoveExplanation =>
      'As gravações salvas individualmente para ouvir offline serão removidas. Edições completas, cópias exportadas, seus próprios áudios, sessões e configurações serão mantidos.';

  @override
  String get storageRemoveDownloads => 'Remover downloads';

  @override
  String storageFreed(String size) {
    return 'Espaço liberado: $size.';
  }

  @override
  String storageFreedPartial(String size, String skipped) {
    return 'Espaço liberado: $size. Arquivos que não puderam ser removidos: $skipped.';
  }

  @override
  String get storageCopyTitle => 'Copiar os dados do app para outra pasta?';

  @override
  String get storageCopyExplanation =>
      'O OCF usará a nova pasta depois que você fechar e reabrir o app. Os dados atuais ficam onde estão como backup. É preciso ter espaço para uma cópia de todos os dados, inclusive as gravações offline.';

  @override
  String get storageChooseParent => 'Escolher pasta superior';

  @override
  String get storageHeading => 'Armazenamento local';

  @override
  String get storageBack => 'Voltar às Configurações';

  @override
  String get storageTemporaryHeading => 'Áudio oficial temporário';

  @override
  String get storageTemporaryExplanation =>
      'Remove áudios temporários de reprodução e áudios reutilizáveis do Smart Play. Mantém a lista do catálogo, os downloads offline, suas gravações, sessões e configurações.';

  @override
  String get storageClearTemporary => 'Limpar áudio temporário';

  @override
  String get storageIndividualHeading =>
      'Salvos individualmente para ouvir offline';

  @override
  String get storageWholePath =>
      'Para remover ou copiar uma edição completa, acesse Ouvir → Explorar gravações oficiais → Baixar uma edição completa.';

  @override
  String get storageIndividualExplanation =>
      'Gravações oficiais que você escolheu manter neste dispositivo.';

  @override
  String get storageRemoveOffline => 'Remover downloads offline';

  @override
  String get storageRefresh => 'Atualizar tamanhos de armazenamento';

  @override
  String get storageExportHeading => 'Pasta de exportação de sessões';

  @override
  String get storageExportUnavailable =>
      'Esta pasta não está disponível. A opção Salvar como usará outro local.';

  @override
  String get storageExportExplanation =>
      'Pasta sugerida para exportar sessões em ZIP e JSON. Você ainda pode escolher outra pasta ao salvar. Os arquivos existentes e os dados do app não são movidos.';

  @override
  String get storageChooseExport => 'Escolher pasta de exportação';

  @override
  String get storageResetExport => 'Restaurar pasta de exportação padrão';

  @override
  String get storageDataHeading => 'Pasta de dados do app';

  @override
  String get storagePreviousFolder => 'Pasta anterior, mantida como backup:';

  @override
  String get storagePendingFolder =>
      'Feche e reabra o OCF para copiar os dados do app e passar a usar:';

  @override
  String get storageCancelFolder => 'Cancelar mudança de pasta';

  @override
  String get storageChooseData => 'Escolher pasta de dados do app';

  @override
  String get storageAndroidStorage =>
      'O Android guarda as gravações, configurações e sessões no armazenamento privativo do aplicativo. Exporte as sessões que quiser levar para outro local.';

  @override
  String get storageCheckingSemantics => 'Verificando o armazenamento local';

  @override
  String get nativeBackupCancelled => 'Operação de backup cancelada.';

  @override
  String get nativeBackupDataBusy =>
      'Os dados locais estão em uso. Conclua a outra alteração e tente novamente.';

  @override
  String get nativeBackupPickerFailed =>
      'O seletor de documentos não conseguiu concluir a operação.';

  @override
  String get nativeBackupOperationFailed =>
      'Não foi possível concluir a operação de backup. Verifique o espaço disponível e tente novamente.';

  @override
  String get nativeBackupPreparing => 'Preparando e verificando seu backup';

  @override
  String get nativeBackupSaving => 'Salvando e verificando seu backup';

  @override
  String get nativeBackupSaveCanceled =>
      'O salvamento foi cancelado. Você pode escolher outro local.';

  @override
  String nativeBackupSaved(String name) {
    return 'Backup $name salvo e verificado.';
  }

  @override
  String get nativeBackupOpening => 'Abrindo o backup';

  @override
  String get nativeBackupOpenCanceled => 'A abertura foi cancelada.';

  @override
  String get nativeBackupRestoring => 'Restaurando os dados revisados';

  @override
  String get nativeBackupRestorePlayback =>
      'Pare a reprodução antes de restaurar um backup do app.';

  @override
  String get nativeBackupRestoreReopen =>
      'Backup restaurado. Reabra o OCF para atualizar os dados restaurados.';

  @override
  String nativeBackupRestoreFinished(String files, String takes) {
    return 'Restauração concluída. Arquivos adicionados: $files. Tomadas de voz reutilizáveis adicionadas: $takes.';
  }

  @override
  String get nativeBackupOpeningReview => 'Abrindo a revisão de backup salva';

  @override
  String get nativeBackupReviewingChanges => 'Revisando alterações locais';

  @override
  String get nativeBackupCheckingChanges =>
      'Verificando o backup e revisando as alterações';

  @override
  String get nativeBackupGuidance =>
      'Guarde um backup fora do app antes de desinstalar ou trocar entre a versão de prévia e a versão da loja. O backup pode conter trechos de voz pessoais, sessões, configurações e dados de prática. Ele não inclui áudios oficiais baixados.';

  @override
  String get nativeBackupPrepare => 'Preparar um backup do app';

  @override
  String get nativeBackupOpen => 'Abrir um backup do app';

  @override
  String get nativeBackupNotify =>
      'Avisar quando o próximo backup estiver pronto para revisão';

  @override
  String get nativeBackupNotifyHelp =>
      'Opcional. A notificação não contém detalhes do backup. Se o Android encerrar o app antes de concluir a preparação, abra o backup novamente para tentar de novo.';

  @override
  String get nativeBackupRecheck => 'Verificar novamente o backup salvo';

  @override
  String get nativeBackupDiscardSavedProgress =>
      'Descartando a revisão de backup salva';

  @override
  String get nativeBackupDiscardSaved => 'Descartar revisão de backup salva';

  @override
  String get nativeBackupCancelPreparation => 'Cancelar preparação';

  @override
  String nativeBackupReadyToSave(String sessions, String reusableTakes) {
    return 'Pronto para salvar. Sessões: $sessions. Tomadas de voz reutilizáveis: $reusableTakes.';
  }

  @override
  String nativeBackupUnresolvedExport(String unresolvedMedia) {
    return 'Referências a áudios que não puderam ser incluídas: $unresolvedMedia.';
  }

  @override
  String get nativeBackupSaveAs => 'Salvar backup como…';

  @override
  String nativeBackupReview(String reviewName) {
    return 'Revisar: $reviewName';
  }

  @override
  String get nativeBackupConflictPreservation =>
      'Os arquivos e as gravações existentes que estiverem em conflito serão mantidos. Só serão restaurados acréscimos revisados e registros compatíveis.';

  @override
  String nativeBackupRestoreSummary(String sessions, String reusableTakes) {
    return 'Sessões no backup: $sessions · Novas tomadas de voz reutilizáveis: $reusableTakes';
  }

  @override
  String nativeBackupRestoreConflict(
    String conflictingGroups,
    String conflictingTakes,
  ) {
    return 'Mantidos sem alterações: $conflictingGroups grupos de arquivos e $conflictingTakes tomadas em conflito';
  }

  @override
  String nativeBackupUnresolvedRestore(String unresolvedMedia) {
    return 'Referências a áudios que ainda precisam dos arquivos de origem: $unresolvedMedia.';
  }

  @override
  String nativeBackupLibraryCounts(
    String added,
    String duplicates,
    String conflicts,
  ) {
    return 'Registros da biblioteca: $added novos, $duplicates já existentes, $conflicts em conflito.';
  }

  @override
  String get nativeBackupRestore => 'Restaurar dados revisados';

  @override
  String get nativeBackupClosingReview => 'Fechando a revisão do backup';

  @override
  String get nativeBackupDiscardReview => 'Descartar revisão do backup';

  @override
  String get nativeBackupRecoveryTitle => 'Restauração de backup interrompida';

  @override
  String get nativeBackupRecoveryBlocked =>
      'O OCF não conseguiu recuperar com segurança a restauração interrompida e não abriu sua biblioteca.';

  @override
  String get nativeBackupRecoverySafety =>
      'Não desinstale o OCF, não limpe os dados do app e não apague o backup. Se os dados do app estiverem em uma unidade desconectada, reconecte-a e reabra o OCF. Se o problema persistir, preserve a pasta de dados e o backup externo como estão.';

  @override
  String webBackupShowSection(String name, String count) {
    return 'Mostrar $name ($count)';
  }

  @override
  String webBackupHideSection(String name, String count) {
    return 'Ocultar $name ($count)';
  }

  @override
  String get webBackupImportFailed =>
      'Não foi possível importar este backup. Verifique o arquivo ou revise-o novamente. Os dados salvos não foram substituídos.';

  @override
  String get webBackupPickerFailed =>
      'O seletor de documentos não conseguiu ler o backup.';

  @override
  String get webBackupOperationFailed =>
      'Não foi possível concluir a operação de backup.';

  @override
  String get webBackupReviewedAndSaved =>
      'Backup do site revisado e salvo neste dispositivo.';

  @override
  String get webBackupHumanPlusPrep => 'Preparação oficial do Human Plus';

  @override
  String get webBackupOcfPrep => 'Aprendizado da Preparação do OCF';

  @override
  String get webBackupUnknown => 'Item desconhecido';

  @override
  String get webBackupPrivateLibrary => 'Biblioteca privada';

  @override
  String get webBackupSitePreferences => 'Preferências do site e de áudio';

  @override
  String get webBackupSiteBackup => 'Backup do site';

  @override
  String webBackupCounts(String added, String duplicates, String conflicts) {
    return '$added novos · $duplicates já salvos · $conflicts em conflito';
  }

  @override
  String get webBackupHeading => 'Backups do site';

  @override
  String get webBackupGuidance =>
      'Traga seus dados do site do OCF para o app por meio de um arquivo de backup. Nada é enviado pela internet.';

  @override
  String get webBackupChoose => 'Escolher backup do site';

  @override
  String get webBackupChecking => 'Verificando o backup';

  @override
  String webBackupSectionCounts(String section, String counts) {
    return '$section: $counts';
  }

  @override
  String get webBackupLibraryPreserve =>
      'Os itens existentes permanecem. Uma frase pessoal em conflito é mantida como uma cópia separada.';

  @override
  String get webBackupSitePreserve =>
      'As preferências do site e de áudio ficam disponíveis para revisão. Você pode aplicar separadamente um tema compatível. A edição e o formato não mudam.';

  @override
  String get webBackupSmartPreserve =>
      'As escolhas do Smart Play do site ficam disponíveis para revisão e não são aplicadas automaticamente ao player.';

  @override
  String get webBackupReplaceConflicting =>
      'Substituir cópias em conflito das configurações importadas do site';

  @override
  String get webBackupReplaceHelp =>
      'Não substitui as configurações nativas de áudio nem o histórico de práticas aprendidas.';

  @override
  String get webBackupConfirm => 'Confirmar importação';

  @override
  String get webBackupCancel => 'Cancelar importação';

  @override
  String get webBackupSummaryHelp =>
      'Este é um resumo do backup. Edite seus comandos em Ouvir → Minha manhã e suas frases pessoais em Ouvir → Afirmações.';

  @override
  String get webBackupSavedSettings => 'Configurações salvas do site';

  @override
  String webBackupSiteDetails(String theme, String edition, String format) {
    return 'Tema: $theme · Edição: $edition · Formato: $format';
  }

  @override
  String get webBackupThemeUnavailable =>
      'O tema foi salvo como preferência do site. Ele não está disponível no app.';

  @override
  String get webBackupApplyTheme => 'Usar este tema no app';

  @override
  String get webBackupSavedSmart =>
      'Escolhas do Smart Play salvas do site (inativas no player)';

  @override
  String webBackupSmartDefault(String mode) {
    return 'Padrão: $mode';
  }

  @override
  String get webBackupSessionSettings => 'configurações das sessões';

  @override
  String get webBackupLearnedHistory => 'histórico de práticas aprendidas';

  @override
  String webBackupGuideDetails(String locale, String fingerprint) {
    return 'Guia · $locale · $fingerprint';
  }

  @override
  String get webBackupAffirmations => 'afirmações';

  @override
  String get webBackupSavedWebsiteFavorite => 'Favorito salvo do site';

  @override
  String get webBackupFlaggedSessions => 'sessões favoritas e para fazer';

  @override
  String get webBackupToDo => 'Para fazer';

  @override
  String get webBackupRoutineCues => 'comandos da rotina';

  @override
  String get webBackupHistoricalHumanPlus => 'Human Plus histórico';

  @override
  String get webBackupCustomCue => 'Comando personalizado';

  @override
  String get timelineEditorOpenError =>
      'Não foi possível abrir a linha do tempo salva. O arquivo existente não foi alterado.';

  @override
  String get timelineEditorNamedSaved =>
      'Sessão salva com nome. Adicione-a a Minha manhã quando quiser.';

  @override
  String get timelineEditorNamedSaveError =>
      'Não foi possível salvar a sessão com nome. Seu rascunho foi mantido.';

  @override
  String get timelineEditorBlocksSaved =>
      'Blocos salvos. Adicione-os à ordem de reprodução para ouvir.';

  @override
  String get timelineEditorTimelineSaved =>
      'Linha do tempo e blocos reutilizáveis salvos neste dispositivo.';

  @override
  String get timelineEditorTimelineSaveError =>
      'Não foi possível salvar a linha do tempo.';

  @override
  String get timelineEditorCoverUpdated =>
      'Capa e nome atualizados. Salve a linha do tempo para mantê-los neste dispositivo.';

  @override
  String get timelineEditorKeepBlock =>
      'Bloco guardado na Biblioteca. Adicione-o à ordem de reprodução para ouvir.';

  @override
  String get timelineEditorBrowseBlocks => 'Explorar blocos salvos';

  @override
  String timelineEditorAddedToOrder(String title) {
    return '$title foi adicionado à ordem de reprodução.';
  }

  @override
  String get timelineEditorSetLevels => 'Ajustar volumes da linha do tempo';

  @override
  String get timelineEditorSetLevelsHelp =>
      'Aplica o mesmo volume sempre que o áudio é usado na ordem de reprodução, substituindo os ajustes individuais. Gravações já mixadas e blocos salvos não são alterados.';

  @override
  String get timelineEditorSetBed => 'Ajustar volume dos fundos sonoros';

  @override
  String get timelineEditorSetVoice => 'Ajustar volume dos trechos de voz';

  @override
  String get timelineEditorApplyLevels => 'Aplicar volumes';

  @override
  String get timelineEditorLevelsUpdated =>
      'Volumes da ordem de reprodução atualizados. Salve a linha do tempo para mantê-los.';

  @override
  String timelineEditorStartsAndLasts(String start, String duration) {
    return 'Início: $start · Duração: $duration';
  }

  @override
  String timelineEditorDuration(String duration) {
    return 'Duração: $duration';
  }

  @override
  String get timelineEditorTitle => 'Linha do tempo da sessão';

  @override
  String get timelineEditorNeedQueue =>
      'Adicione um bloco salvo à ordem de reprodução para poder ouvir.';

  @override
  String get timelineEditorKeepCurrent => 'Manter como linha do tempo atual';

  @override
  String get timelineEditorSave => 'Salvar linha do tempo';

  @override
  String get timelineEditorSaveNamed => 'Salvar como sessão com nome';

  @override
  String get timelineEditorPlay => 'Reproduzir linha do tempo';

  @override
  String timelineEditorCustomBasedOn(String source) {
    return 'Sessão personalizada com base em $source';
  }

  @override
  String get timelineEditorExplanation =>
      'Crie blocos reutilizáveis e adicione-os na ordem que quiser. Se adicionar o mesmo bloco duas vezes, ele toca duas vezes.';

  @override
  String get timelineEditorImportedHelp =>
      'Linha do tempo importada. Reproduza sem substituir o rascunho atual.';

  @override
  String get timelineEditorCustomHelp =>
      'Cópia personalizada. Começa apenas com os blocos deste modelo. Reproduza sem substituir o rascunho atual.';

  @override
  String get timelineEditorName => 'Nome da linha do tempo';

  @override
  String get timelineEditorTimeLimit => 'Limite de tempo total (opcional)';

  @override
  String get timelineEditorLimitExample => 'Por exemplo, 15:00';

  @override
  String get timelineEditorLimitHelp =>
      'Deixe em branco para reproduzir todos os blocos por inteiro.';

  @override
  String get timelineEditorNoSignal => 'Sem sinal extra';

  @override
  String get timelineEditorLeaveAsleep => 'Continuar dormindo';

  @override
  String get timelineEditorWakeSignal => 'Sinal C1 de despertar';

  @override
  String get timelineEditorWakeLast =>
      'Reproduzir sinal de despertar no trecho final de';

  @override
  String get timelineEditorSecondsMinutes => 'Segundos ou minutos:segundos';

  @override
  String get timelineEditorWakeLastHelp =>
      'Por exemplo, 30 ou 1:00. O sinal entra e sai aos poucos no último bloco reproduzível, sem aumentar a duração nem incluir instruções faladas.';

  @override
  String get timelineEditorExactMarkers =>
      'Esta linha do tempo já tem marcadores de tempo exatos. Mantenha-os ou escolha uma duração contada a partir do fim.';

  @override
  String get timelineEditorUseLastDuration => 'Usar duração no último bloco';

  @override
  String get timelineEditorReturnComplete => 'Retorno à vigília concluído';

  @override
  String get timelineEditorCloserStarts =>
      'Início da primeira palavra do encerramento';

  @override
  String get timelineEditorCloserEnds =>
      'Fim da última palavra do encerramento';

  @override
  String get timelineEditorMarkerExample => 'Por exemplo, 1:35';

  @override
  String get timelineEditorExportCover =>
      'Exportar linha do tempo ou escolher capa';

  @override
  String get timelineEditorOrder => 'Ordem de reprodução';

  @override
  String get timelineEditorEmptyQueue =>
      'A ordem de reprodução está vazia. Crie um bloco ou escolha um da Biblioteca.';

  @override
  String timelineEditorTotal(String total) {
    return 'Duração antes do limite: $total';
  }

  @override
  String timelineEditorMoveUp(String number) {
    return 'Mover bloco $number para cima';
  }

  @override
  String timelineEditorMoveDown(String number) {
    return 'Mover bloco $number para baixo';
  }

  @override
  String timelineEditorEditBlock(String number) {
    return 'Editar bloco $number';
  }

  @override
  String timelineEditorRemoveBlock(String number) {
    return 'Remover bloco $number';
  }

  @override
  String get timelineEditorReusable => 'Blocos reutilizáveis';

  @override
  String get timelineEditorReusableEmptyHelp =>
      'Os blocos salvos ficam na Biblioteca até você escolher algum.';

  @override
  String get timelineEditorReusableEditHelp =>
      'As edições aqui não alteram blocos já adicionados à sua linha do tempo.';

  @override
  String get timelineEditorNewBlock => 'Novo bloco';

  @override
  String get timelineEditorBedHelp =>
      'Escolha um fundo sonoro oficial de Focus em um novo bloco ou adicione um áudio local à Biblioteca.';

  @override
  String timelineEditorEditSaved(String title) {
    return 'Editar bloco salvo $title';
  }

  @override
  String timelineEditorAddedAs(String title, String number) {
    return '$title foi adicionado como bloco $number.';
  }

  @override
  String timelineEditorAddSaved(String title) {
    return 'Adicionar $title à ordem de reprodução';
  }

  @override
  String timelineEditorRemoveSaved(String title) {
    return 'Remover $title dos blocos salvos';
  }

  @override
  String get timelineEditorSoundBed => 'Fundo sonoro';

  @override
  String get timelineEditorNone => 'Nenhum';

  @override
  String get timelineEditorMissingAudio => 'Áudio ausente';

  @override
  String get timelineEditorBlockTitle => 'Bloco';

  @override
  String get timelineEditorBlockName => 'Nome do bloco';

  @override
  String get timelineEditorBedStart =>
      'Posição inicial no fundo sonoro (segundos ou mm:ss)';

  @override
  String get timelineEditorBedStartRelative =>
      'O tempo é relativo ao áudio compactado incluído.';

  @override
  String get timelineEditorBedStartExample =>
      'Por exemplo, 5:00 pula os primeiros cinco minutos.';

  @override
  String get timelineEditorLoopBed =>
      'Repetir o fundo sonoro se ele terminar antes';

  @override
  String get timelineEditorLoopBedHelp =>
      'A posição inicial só vale na primeira vez. Cada repetição recomeça do início do arquivo.';

  @override
  String get timelineEditorBedVolume => 'Volume do fundo sonoro';

  @override
  String get timelineEditorFocusOptional => 'Nível de Focus (opcional)';

  @override
  String get timelineEditorFocus20 => 'Focus 20 (sono)';

  @override
  String timelineEditorFocus(String level) {
    return 'Focus $level';
  }

  @override
  String get timelineEditorSweep => 'Transição estéreo para o próximo bloco';

  @override
  String get timelineEditorSweepHelp =>
      'Para passar de um nível de Focus em vigília a outro. Mistura os fundos sonoros na passagem, e a transição estéreo diminui gradualmente nos quatro segundos seguintes.';

  @override
  String get timelineEditorExitSignal => 'Sinal de saída';

  @override
  String get timelineEditorExitHelp =>
      'Reproduz o tom C1 de despertar perto do fim deste bloco. O bloco seguinte ainda toca.';

  @override
  String get timelineEditorExitDuration =>
      'Duração do sinal de saída (segundos ou mm:ss)';

  @override
  String get timelineEditorExitExample => 'Por exemplo, 30 ou 1:00.';

  @override
  String timelineEditorVoiceClip(String number) {
    return 'Trecho de voz $number';
  }

  @override
  String get timelineEditorVoiceStart => 'Início da voz (segundos ou mm:ss)';

  @override
  String timelineEditorVoiceVolume(String number) {
    return 'Volume do trecho de voz $number';
  }

  @override
  String timelineEditorRemoveVoice(String number) {
    return 'Remover trecho de voz $number';
  }

  @override
  String get timelineEditorAddVoice => 'Adicionar trecho de voz';

  @override
  String get timelineEditorFitVoice => 'Ajustar a duração à voz';

  @override
  String get timelineEditorFitVoiceHelp =>
      'Usa o fim do último trecho de voz mais o tempo adicional que você escolher.';

  @override
  String get timelineEditorTail =>
      'Tempo após o último trecho de voz (segundos ou mm:ss)';

  @override
  String get timelineEditorBlockLength =>
      'Duração do bloco (segundos ou mm:ss)';

  @override
  String get timelineEditorKeepAndAdd =>
      'Salvar bloco e adicionar à ordem de reprodução';

  @override
  String get timelineEditorKeepOnly => 'Manter apenas nos blocos salvos';

  @override
  String get timelineEditorSaveBlock => 'Salvar bloco';

  @override
  String get trimEditorPreviewSubtitle => 'Prévia do recorte';

  @override
  String get trimEditorPlayError =>
      'Não foi possível reproduzir a partir deste ponto.';

  @override
  String get trimEditorRangeError =>
      'Escolha o início e o fim dentro do áudio original. O fim deve vir depois do início.';

  @override
  String get trimEditorNameError => 'Digite um nome de até 120 caracteres.';

  @override
  String get trimEditorSaving => 'Salvando trecho…';

  @override
  String get trimEditorExporting => 'Exportando trecho…';

  @override
  String get trimEditorExportCancelled => 'Exportação cancelada.';

  @override
  String get trimEditorWavSaved => 'Trecho WAV salvo.';

  @override
  String get trimEditorSaveFailed => 'Não foi possível salvar o trecho.';

  @override
  String get trimEditorPrepareFailed =>
      'Não foi possível preparar este trecho. Confira o espaço disponível.';

  @override
  String trimEditorPlaybackPosition(String seconds) {
    return 'Posição de reprodução: $seconds s';
  }

  @override
  String get trimEditorPlot => 'Gráfico do áudio';

  @override
  String get trimEditorPlotHint =>
      'Use o controle de intervalo ou Tempos exatos para ajustar o recorte.';

  @override
  String trimEditorRange(String start, String end) {
    return 'Início $start s · Fim $end s';
  }

  @override
  String get trimEditorPreviewError =>
      'Escolha posições válidas de início e fim para ouvir a prévia.';

  @override
  String get trimEditorPause => 'Pausar';

  @override
  String get trimEditorPlayFrom => 'Reproduzir a partir do cursor';

  @override
  String get trimEditorPreviewSelection => 'Ouvir prévia da seleção';

  @override
  String get trimEditorZoomIn => 'Ampliar ao redor do cursor';

  @override
  String get trimEditorZoomOut => 'Reduzir ao redor do cursor';

  @override
  String get trimEditorMoreTools => 'Mais ferramentas da linha do tempo';

  @override
  String get trimEditorEarlier => 'Ver parte anterior';

  @override
  String get trimEditorLater => 'Ver parte seguinte';

  @override
  String get trimEditorFit => 'Enquadrar toda a faixa';

  @override
  String get trimEditorMarkStart => 'Marcar início no cursor';

  @override
  String get trimEditorMarkEnd => 'Marcar fim no cursor';

  @override
  String get trimEditorPreciseTimes => 'Tempos exatos';

  @override
  String get trimEditorPlayhead => 'Posição do cursor';

  @override
  String get trimEditorStartTime => 'Tempo inicial';

  @override
  String get trimEditorEndTime => 'Tempo final';

  @override
  String get trimEditorTimeFormat =>
      'Use segundos ou minutos:segundos, como 1:30.5.';

  @override
  String get trimEditorDetails => 'Detalhes do trecho';

  @override
  String get trimEditorExcerptName => 'Nome do trecho';

  @override
  String get trimEditorUseAs => 'Usar trecho como';

  @override
  String get trimEditorBedRole => 'Áudio binaural ou fundo sonoro';

  @override
  String get trimEditorVoiceRole => 'Trecho falado';

  @override
  String get trimEditorSaveCopy => 'Salvar uma cópia recortada';

  @override
  String get trimEditorSaveExcerpt => 'Salvar trecho na Biblioteca';

  @override
  String get trimEditorExportWav => 'Exportar trecho em WAV';

  @override
  String get trimEditorTrimCopy => 'Recortar uma cópia';

  @override
  String get trimEditorCreate => 'Criar trecho de áudio';

  @override
  String get trimEditorViewUnavailable => 'Visualização do áudio indisponível';

  @override
  String get trimEditorReadingView => 'Carregando visualização do áudio…';

  @override
  String get trimEditorSpectrogram => 'Espectrograma (0–12 kHz)';

  @override
  String get trimEditorWaveform => 'Forma de onda estéreo';

  @override
  String get trimGraphDragStart => 'Arrastar marcador inicial';

  @override
  String get trimGraphDragEnd => 'Arrastar marcador final';

  @override
  String get mixerAmbience => 'Som ambiente';

  @override
  String get mixerBed => 'Fundo sonoro gravado ou gravação completa';

  @override
  String get mixerNoise => 'Ruído gerado';

  @override
  String mixerLevelLabel(String layer) {
    return 'Volume de $layer';
  }

  @override
  String mixerUnmute(String layer) {
    return 'Reativar som de $layer';
  }

  @override
  String mixerMute(String layer) {
    return 'Silenciar $layer';
  }

  @override
  String get mixerOff => 'Desativado';

  @override
  String get mixerMissing => 'Arquivo de origem ausente';

  @override
  String get mixerRepeatGap => 'Repetir após um intervalo';

  @override
  String get mixerLoop => 'Repetir o arquivo inteiro';

  @override
  String get mixerAmbienceFade => 'Transição suave ao repetir o som ambiente';

  @override
  String get mixerAmbienceFadeHelp =>
      'Mistura até 0,2 segundo na passagem entre repetições.';

  @override
  String get mixerVoiceDelay =>
      'Iniciar o primeiro trecho falado após (segundos)';

  @override
  String get mixerVoiceGap => 'Intervalo após o fim do trecho (segundos)';

  @override
  String get mixerSecondsRange => 'De 0 a 86.400 segundos';

  @override
  String get mixerSecondsError => 'Digite um valor válido em segundos.';

  @override
  String get mixerFilesHelp =>
      'Adicione arquivos acima e escolha uma fonte para cada camada. Gravações completas não são separadas em faixas individuais.';

  @override
  String get mixerLevelsNext =>
      'Os volumes se aplicam à próxima mixagem personalizada que você reproduzir.';

  @override
  String get mixerLevelsNow =>
      'Os volumes atualizam a mixagem em reprodução e o rascunho.';

  @override
  String get mixerSave => 'Salvar mixagem neste dispositivo';

  @override
  String mixerLevel(String level) {
    return 'Volume da camada: $level';
  }

  @override
  String mixerLevelMuted(String level) {
    return 'Volume da camada: $level (sem som)';
  }

  @override
  String get timelineEditorNeedBlockSave =>
      'Adicione um bloco antes de salvar uma sessão.';

  @override
  String get timelineEditorNeedBlockPlay =>
      'Adicione um bloco antes de reproduzir.';

  @override
  String get timelineEditorNeedBlockExport =>
      'Adicione um bloco antes de exportar.';

  @override
  String get timelineEditorVoiceRequired =>
      'Escolha um arquivo de áudio para cada trecho de voz.';

  @override
  String timelineEditorBedPercent(String percent) {
    return 'Fundo sonoro: $percent%';
  }

  @override
  String timelineEditorVoicePercent(String percent) {
    return 'Trechos de voz: $percent%';
  }

  @override
  String timelineEditorFocusSweep(String level) {
    return 'Focus $level · Transição estéreo para o próximo bloco';
  }

  @override
  String get trimEditorNameConflict =>
      'Já existe um arquivo com esse nome. Escolha outro nome.';

  @override
  String get personalFunctionLocalLoadError =>
      'Não foi possível carregar os roteiros ou as gravações locais. Seu material salvo não foi alterado.';

  @override
  String get personalFunctionFunctionOpener => 'Abertura da função';

  @override
  String get personalFunctionFunctionBody => 'Parte principal da função';

  @override
  String get personalFunctionFunctionCloser => 'Encerramento da função';

  @override
  String get personalFunctionDifferentRole =>
      'Esse arquivo já está na Biblioteca com outra função.';

  @override
  String get personalFunctionImportError =>
      'Não foi possível importar este áudio local.';

  @override
  String personalFunctionImportLabeled(String label) {
    return 'Importar $label';
  }

  @override
  String get personalFunctionTitle => 'Função pessoal';

  @override
  String get personalFunctionCustom => 'Função personalizada';

  @override
  String get personalFunctionBackToCreate => 'Voltar para Criar';

  @override
  String get personalFunctionBack => 'Voltar';

  @override
  String get personalFunctionRetry => 'Tentar novamente';

  @override
  String get personalFunctionTakeReady => 'Tomada aprovada pronta';

  @override
  String get personalFunctionTakeNeeded => 'Falta gravar uma tomada';

  @override
  String get personalFunctionSharedIntro =>
      'Grave os trechos de voz compartilhados uma vez. Cada função mantém sua própria abertura, parte principal e encerramento. Tudo fica neste dispositivo.';

  @override
  String personalFunctionCustomBasedOn(String source) {
    return 'Sessão personalizada com base em $source. Use suas próprias gravações e fundos sonoros. Isso não altera a gravação oficial.';
  }

  @override
  String get personalFunctionTemplate => 'Modelo de função';

  @override
  String get personalFunctionName => 'Nome da sessão';

  @override
  String get personalFunctionFocus10Bed => 'Fundo sonoro de Focus 10';

  @override
  String get personalFunctionFocus11Bed => 'Fundo sonoro de Focus 11';

  @override
  String get personalFunctionEnding => 'Encerramento';

  @override
  String get personalFunctionSleepThenWake =>
      'Reforço durante o sono, seguido de retorno à vigília';

  @override
  String get personalFunctionWakingNoSleep =>
      'Retorno à vigília sem etapa de sono';

  @override
  String get personalFunctionVerifyCloser =>
      'Conferi se o encerramento da função é adequado para dormir';

  @override
  String get personalFunctionCloserStillPlays =>
      'O encerramento ainda é reproduzido, mas não o retorno à vigília nem o sinal C1.';

  @override
  String get personalFunctionPremixed => 'Usar uma preparação já mixada';

  @override
  String get personalFunctionPremixedHelp =>
      'Escolha apenas um trecho de preparação que termine em Focus 10. Não use uma sessão completa com retorno à vigília. Isso substitui o trecho entre o início da preparação e a contagem de Focus 10, mas não as outras partes da narração compartilhada.';

  @override
  String get personalFunctionPreparationExcerpt => 'Trecho de preparação';

  @override
  String get personalFunctionVerifyPremix =>
      'O trecho termina em Focus 10, sem retorno à vigília';

  @override
  String get personalFunctionUsePrompts =>
      'Usar trechos gravados de preparação';

  @override
  String personalFunctionRequiredTakes(String ready, String total) {
    return 'Tomadas obrigatórias prontas: $ready de $total';
  }

  @override
  String personalFunctionGuidedCount(String ready, String total) {
    return 'Prática guiada específica da função ($ready/$total)';
  }

  @override
  String personalFunctionSharedCount(String ready, String total) {
    return 'Trechos de voz compartilhados reutilizáveis ($ready/$total)';
  }

  @override
  String get personalFunctionReviewTimeline => 'Revisar na linha do tempo';

  @override
  String get personalFunctionChooseFunction => 'Escolher uma função';

  @override
  String get personalFunctionSearch => 'Pesquisar funções';

  @override
  String get personalFunctionNoMatches => 'Nenhuma função encontrada';

  @override
  String get personalFunctionBackToFunction =>
      'Voltar à configuração da função';

  @override
  String get personalFunctionWordingHelp =>
      'Edite o texto antes de gravar. Se mudar as palavras, só poderá usar gravações aprovadas para esse texto exato.';

  @override
  String get personalFunctionWords => 'Texto para ler';

  @override
  String get personalFunctionRestoreWording => 'Restaurar o texto do OCF';

  @override
  String personalFunctionPriorWording(String wording) {
    return 'Carregar texto aprovado anteriormente: $wording';
  }

  @override
  String get personalFunctionUseWording => 'Usar este texto';

  @override
  String get personalFunctionOpenRecorder => 'Abrir gravador';

  @override
  String get sharedVoiceSetupLoadError =>
      'Não foi possível verificar suas tomadas salvas. Tente novamente.';

  @override
  String get sharedVoiceSetupRecordError =>
      'Não foi possível abrir o gravador. Suas tomadas salvas não foram alteradas.';

  @override
  String get sharedVoiceSetupDone => 'Concluir por enquanto';

  @override
  String sharedVoiceSetupProgress(String ready, String total) {
    return 'Tomadas compartilhadas prontas: $ready de $total';
  }

  @override
  String get sharedVoiceSetupRetry => 'Tentar novamente';

  @override
  String sharedVoiceSetupRecordNext(String prompt) {
    return 'Gravar a seguir: $prompt';
  }

  @override
  String get sharedVoiceSetupAllReady =>
      'Todas as tomadas compartilhadas padrão estão prontas.';

  @override
  String get sharedVoiceSetupHelp =>
      'Grave estes trechos padrão uma vez e reutilize-os nas Funções pessoais. Grave quantos quiser e volte quando quiser. Os roteiros específicos de cada função ficam no editor.';

  @override
  String get sharedVoiceSetupShowPrompts =>
      'Ver trechos compartilhados individuais';

  @override
  String get recordingAffirmationsTitle => 'Gravar afirmações';

  @override
  String get recordingLocalPrivacy =>
      'As gravações ficam neste dispositivo. Use fones de ouvido para conferir o áudio.';

  @override
  String get recordingStopRecording => 'Parar gravação';

  @override
  String get recordingRecord => 'Gravar';

  @override
  String get recordingStopAudition => 'Parar reprodução de teste';

  @override
  String get recordingAudition => 'Ouvir gravação';

  @override
  String get recordingSave => 'Salvar gravação';

  @override
  String get recordingAccept => 'Aprovar esta tomada';

  @override
  String get recordingRecordingMic => 'Gravando pelo microfone';

  @override
  String get recordingClipName => 'Nome do trecho';

  @override
  String get recordingIsAffirmation => 'Este trecho é uma afirmação';

  @override
  String get recordingAffirmationNote =>
      'Texto da afirmação ou observação (opcional)';

  @override
  String get recordingResumeAudition => 'Retomar reprodução de teste';

  @override
  String get recordingPauseAudition => 'Pausar reprodução de teste';

  @override
  String get recordingAuditionProgress => 'Progresso da reprodução de teste';

  @override
  String get recordingStarting => 'Iniciando';

  @override
  String recordingProgressTime(String elapsed, String duration) {
    return '$elapsed de $duration';
  }

  @override
  String get recordingStartingAudition => 'Iniciando a reprodução de teste…';

  @override
  String get recordingAuditionComplete =>
      'Reprodução de teste concluída. Você já pode aprovar esta tomada.';

  @override
  String get recordingAuditionRequired =>
      'Ouça a gravação provisória até o fim para ativar Aprovar esta tomada.';

  @override
  String get recordingVoiceAdjustments => 'Ajustes opcionais de voz';

  @override
  String get recordingAdjustedAudition => 'Ouvir áudio ajustado';

  @override
  String get recordingOriginalAudio => 'Áudio original';

  @override
  String get recordingReduceRumble => 'Reduzir ruído grave';

  @override
  String get recordingReduceRumbleHelp =>
      'Reduz ruídos de baixa frequência, mas não vozes ao fundo.';

  @override
  String get recordingNormalizeTake => 'Uniformizar o volume da tomada';

  @override
  String get recordingNormalizeTakeHelp =>
      'Ajusta toda a tomada sem cortar as pausas.';

  @override
  String get recordingReAudition =>
      'Ouça novamente após uma mudança. Se aprovar o áudio ajustado, o original também será mantido na Biblioteca.';

  @override
  String get recordingDiscard => 'Descartar esta gravação provisória';

  @override
  String get recordingSmallerScript => 'Diminuir fonte do roteiro';

  @override
  String get recordingLargerScript => 'Aumentar fonte do roteiro';

  @override
  String get affirmationTrackFinishFailed =>
      'Não foi possível concluir. Suas gravações e sessões salvas não foram alteradas.';

  @override
  String get affirmationTrackTitle => 'Faixa de afirmações gravada';

  @override
  String get affirmationTrackBreadcrumb => 'Gravar uma faixa';

  @override
  String get affirmationTrackInstructions =>
      'Grave suas próprias palavras ou escolha um trecho de voz já gravado. Se quiser, use um fundo sonoro local ou binaural.';

  @override
  String get affirmationTrackTrackName => 'Nome da faixa';

  @override
  String get affirmationTrackRecordVoice => 'Gravar sua voz';

  @override
  String get affirmationTrackRecording => 'Gravação de afirmações';

  @override
  String get affirmationTrackVoiceLevel => 'Volume da voz';

  @override
  String get affirmationTrackBackground => 'Fundo sonoro';

  @override
  String get affirmationTrackNoBackground => 'Sem fundo sonoro';

  @override
  String get affirmationTrackImportBed => 'Importar fundo sonoro';

  @override
  String get affirmationTrackBackgroundLevel => 'Volume do fundo';

  @override
  String get affirmationTrackRepeatExplanation =>
      'O fundo sonoro se repete se necessário e termina junto com a gravação.';

  @override
  String get affirmationTrackPinWhenSaved =>
      'Fixar esta faixa em Minha manhã ao salvar';

  @override
  String get affirmationTrackPreview => 'Ouvir prévia da faixa';

  @override
  String get affirmationTrackSavedPinned =>
      'Faixa salva e fixada em Minha manhã.';

  @override
  String get affirmationTrackSavedLocal => 'Faixa salva neste dispositivo.';

  @override
  String get affirmationTrackSave => 'Salvar faixa de afirmações';

  @override
  String get affirmationTrackWorking => 'Preparando a faixa de afirmações';

  @override
  String get practiceReaderAdded => 'Afirmação adicionada.';

  @override
  String get practiceReaderUpdated => 'Afirmação atualizada.';

  @override
  String get practiceReaderFavoriteError =>
      'Não foi possível alterar o favorito.';

  @override
  String get practiceReaderDeleteConfirm => 'Excluir esta afirmação?';

  @override
  String get practiceReaderDeleteExplanation =>
      'Isso remove a frase pessoal e sua marca de favorito neste dispositivo. As cópias nos backups permanecem intactas.';

  @override
  String get practiceReaderDelete => 'Excluir afirmação';

  @override
  String get practiceReaderDeleted => 'Afirmação excluída.';

  @override
  String get practiceReaderDeleteError =>
      'Não foi possível excluir a afirmação. Confira seus itens salvos antes de tentar novamente.';

  @override
  String get practiceReaderSavedOpenError =>
      'Não foi possível abrir os itens salvos. Nada foi alterado.';

  @override
  String get practiceReaderCatalogOpenError =>
      'Não foi possível abrir o catálogo público de afirmações offline.';

  @override
  String get practiceReaderLoading => 'Carregando itens de prática';

  @override
  String get practiceReaderEditHelp =>
      'Edite frases pessoais ou faça uma cópia de uma frase publicada.';

  @override
  String get practiceReaderAdd => 'Adicionar afirmação';

  @override
  String get practiceReaderRecordTrack => 'Gravar uma faixa de afirmações';

  @override
  String get practiceReaderSearch => 'Pesquisar afirmações';

  @override
  String get practiceReaderBrowse => 'Explorar';

  @override
  String get practiceReaderPersonal => 'Minhas afirmações';

  @override
  String get practiceReaderCategory => 'Categoria';

  @override
  String get practiceReaderAllCategories => 'Todas as categorias';

  @override
  String get practiceReaderSort => 'Ordenar por';

  @override
  String practiceReaderUnresolved(String count) {
    return 'Favoritos salvos que não estão neste catálogo offline: $count. As referências continuam salvas.';
  }

  @override
  String get practiceReaderNoMatching => 'Nenhuma afirmação encontrada.';

  @override
  String get practiceReaderNoFavorites => 'Nenhum favorito para mostrar.';

  @override
  String get practiceReaderNoPersonal => 'Ainda não há afirmações pessoais.';

  @override
  String get practiceReaderNone => 'Nenhuma afirmação disponível.';

  @override
  String get practiceReaderPersonalOptions => 'Opções da afirmação pessoal';

  @override
  String get practiceReaderOptions => 'Opções da afirmação';

  @override
  String get practiceReaderEdit => 'Editar afirmação';

  @override
  String get practiceReaderMakeCopy => 'Fazer uma cópia pessoal';

  @override
  String get practiceReaderRemoveFavorite => 'Remover dos favoritos';

  @override
  String get practiceReaderAddFavorite => 'Adicionar aos favoritos';

  @override
  String get practiceReaderRecordThis => 'Gravar esta afirmação';

  @override
  String get practiceReaderUnavailableCue => 'Texto do comando indisponível';

  @override
  String get practiceReaderOcfFunction => 'Função do OCF';

  @override
  String get practiceReaderMorningIntro =>
      'Seus comandos matinais na ordem em que você os salvou.';

  @override
  String get practiceReaderEditRoutine => 'Editar rotina da manhã';

  @override
  String get practiceReaderNoRoutineReadOnly =>
      'Ainda não há uma rotina. Importe um backup do site com sua rotina de Minha manhã.';

  @override
  String get practiceReaderNoRoutine =>
      'Ainda não há uma rotina. Edite para adicionar um comando pessoal ou importe um backup do site.';

  @override
  String get practiceReaderMorningAffirmations => 'Afirmações da manhã';

  @override
  String get practiceReaderFavoriteHelp =>
      'Marque uma frase como favorita em Afirmações para mostrá-la aqui.';

  @override
  String get practiceReaderChooseRoutineHelp =>
      'Use Editar rotina da manhã para escolher as frases que quer mostrar aqui.';

  @override
  String get practiceReaderOpenAffirmations => 'Abrir Afirmações';

  @override
  String get practiceReaderDreaming => 'Estou sonhando?';

  @override
  String get practiceReaderDreamCheckSafety =>
      'Faça uma pausa e repare no que você realmente observa. Só tente um teste quando puder parar e prestar atenção com segurança.';

  @override
  String get practiceReaderChooseCheck => 'Escolher teste e lembretes';

  @override
  String get practiceReaderHabit => 'Criar o hábito';

  @override
  String get practiceReaderOtherChecks => 'Outros testes para experimentar';

  @override
  String get practiceReaderAffirmationRequired => 'Digite sua afirmação.';

  @override
  String get practiceReaderAffirmationLength => 'Use 500 caracteres ou menos.';

  @override
  String get practiceReaderSaveError =>
      'Não foi possível salvar. Seu rascunho continua aqui.';

  @override
  String get practiceReaderNewAffirmation => 'Nova afirmação';

  @override
  String get practiceReaderPrivateWords =>
      'Suas palavras ficam neste dispositivo, a menos que você exporte um backup.';

  @override
  String get practiceReaderYourAffirmation => 'Sua afirmação';

  @override
  String get practiceReaderAffirmationCategory => 'Categoria da afirmação';

  @override
  String get practiceReaderSaving => 'Salvando…';

  @override
  String get practiceReaderSave => 'Salvar afirmação';

  @override
  String get morningEditorAddCue => 'Adicionar comando pessoal';

  @override
  String get morningEditorEditPersonal => 'Editar comando pessoal';

  @override
  String get morningEditorCueText => 'Texto do comando';

  @override
  String get morningEditorKeepCue => 'Manter comando';

  @override
  String get morningEditorSaveError =>
      'Não foi possível salvar. Suas alterações continuam aqui.';

  @override
  String get morningEditorChooseGuide => 'Escolher um comando do guia';

  @override
  String get morningEditorSave => 'Salvar rotina';

  @override
  String get morningEditorReorderHelp =>
      'Reordene ou remova qualquer comando. O texto oficial permanece igual, mas você pode editar comandos pessoais. Nada muda até você salvar.';

  @override
  String morningEditorCueOptions(String cue) {
    return 'Opções de $cue';
  }

  @override
  String get morningEditorEditCue => 'Editar comando';

  @override
  String get morningEditorRemove => 'Remover da rotina';

  @override
  String get morningEditorAffirmationHelp =>
      'Escolha e ordene as frases que deseja ler aqui. Remover uma frase de Minha manhã não a remove de Afirmações.';

  @override
  String get morningEditorAddAffirmations => 'Adicionar afirmações';

  @override
  String get morningEditorUnavailable => 'Afirmação indisponível';

  @override
  String morningEditorAffirmationOptions(String wording) {
    return 'Opções de $wording';
  }

  @override
  String morningEditorMoveUp(String wording) {
    return 'Mover para cima: $wording';
  }

  @override
  String morningEditorMoveDown(String wording) {
    return 'Mover para baixo: $wording';
  }

  @override
  String get morningEditorChooseAffirmations => 'Escolher afirmações';

  @override
  String get morningEditorNoMatching =>
      'Nenhuma outra afirmação correspondente para adicionar.';

  @override
  String morningEditorAddSelected(String count) {
    return 'Adicionar selecionadas ($count)';
  }

  @override
  String get morningPlaybackActionFailed =>
      'Não foi possível concluir essa ação. Confira suas sessões salvas.';

  @override
  String get morningPlaybackNoAdditional =>
      'Não há outras sessões salvas. Salve primeiro uma mixagem personalizada, uma linha do tempo ou uma faixa de afirmações gravada.';

  @override
  String get morningPlaybackAdded => 'Sessão adicionada a Minha manhã.';

  @override
  String morningPlaybackRemove(String title) {
    return 'Remover $title de Minha manhã';
  }

  @override
  String get morningPlaybackPlay => 'Reproduzir sessão';

  @override
  String get morningPlaybackRemoved =>
      'Atalho removido. A sessão continua salva na Biblioteca.';

  @override
  String get morningPlaybackHeading => 'Sessões fixadas';

  @override
  String get morningPlaybackGuidance =>
      'Inicie qualquer sessão salva que adicionou aqui. Nada é reproduzido automaticamente.';

  @override
  String get morningPlaybackEmpty => 'Nenhuma sessão fixada ainda.';

  @override
  String get morningPlaybackAdd => 'Adicionar sessão salva';

  @override
  String get morningPlaybackPinPicker => 'Fixar uma sessão salva';

  @override
  String get morningPlaybackSearch => 'Pesquisar sessões salvas';

  @override
  String get morningPlaybackNoMatches => 'Nenhum resultado.';

  @override
  String get morningPlaybackNarrow => 'Pesquise para filtrar os resultados.';

  @override
  String get sessionPortabilityImportCanceled => 'Importação cancelada.';

  @override
  String sessionPortabilityIncludedCount(String included) {
    return 'Total de arquivos de áudio verificados nesta sessão: $included.';
  }

  @override
  String sessionPortabilityBlockCount(String blockCount) {
    return 'Blocos ordenados na linha do tempo: $blockCount';
  }

  @override
  String get sessionPortabilityMissingSources =>
      'Há arquivos de origem ausentes. Adicione os arquivos correspondentes à Biblioteca para vinculá-los novamente:';

  @override
  String get sessionPortabilityOpenWithoutPlay =>
      'A sessão será aberta sem iniciar a reprodução.';

  @override
  String get sessionPortabilityImport => 'Importar sessão';

  @override
  String get sessionPortabilityImportFailed =>
      'Não foi possível importar esta sessão. Nada na Biblioteca foi substituído.';

  @override
  String get sessionPortabilityHeading => 'Sessões e portabilidade';

  @override
  String get sessionPortabilityMixRecipe =>
      'A receita salva as configurações da mixagem. O ZIP da sessão leva a capa e apenas os áudios escolhidos abaixo.';

  @override
  String get sessionPortabilityTimelineRecipe =>
      'A receita salva a ordem de reprodução. Inclua todos os áudios abaixo para reproduzir o ZIP offline sem os arquivos originais.';

  @override
  String get sessionPortabilityChosenCover => 'Capa da sessão selecionada';

  @override
  String get sessionPortabilityGeneratedCover => 'Capa gerada para esta sessão';

  @override
  String get sessionPortabilityChooseCover => 'Escolher imagem de capa';

  @override
  String get sessionPortabilityWillGenerate =>
      'A sessão usará uma capa gerada automaticamente.';

  @override
  String get sessionPortabilityUseGenerated =>
      'Usar capa gerada automaticamente';

  @override
  String get sessionPortabilityApply => 'Aplicar à sessão atual';

  @override
  String get sessionPortabilityIncludeAudio => 'Incluir este áudio no ZIP';

  @override
  String get sessionPortabilityCompact => 'Preferir um ZIP de sessão menor';

  @override
  String get sessionPortabilityCompactHelp =>
      'Copia só os trechos usados do fundo sonoro quando isso preserva a reprodução e economiza espaço. Trechos de voz e fundos que precisam ser repetidos por inteiro ficam intactos. Deixe a opção desativada para incluir os arquivos completos.';

  @override
  String get sessionPortabilityCompactUnavailable =>
      'Inclua todos os áudios da sessão para usar esta opção.';

  @override
  String get sessionPortabilityExportJson => 'Exportar receita em JSON';

  @override
  String get sessionPortabilityExportZip => 'Exportar sessão em ZIP';

  @override
  String get sessionPortabilityExportFlac => 'Exportar áudio combinado em FLAC';

  @override
  String get sessionPortabilityFlacVsZip =>
      'Um arquivo de áudio com a capa da sessão. Use o ZIP para manter a sessão editável.';

  @override
  String get sessionPortabilityCancelling =>
      'Cancelando a exportação de áudio…';

  @override
  String get sessionPortabilityCancelAudio => 'Cancelar exportação de áudio';

  @override
  String get sessionPortabilityOpenRecipe =>
      'Abrir receita em JSON ou sessão em ZIP';

  @override
  String get sessionPortabilityWorkingFile => 'Processando o arquivo da sessão';

  @override
  String get sessionPortabilityRenderingAudio => 'Gerando o áudio combinado';

  @override
  String get playerResume => 'Retomar';

  @override
  String get playerPause => 'Pausar';

  @override
  String get playerOpen => 'Abrir Em reprodução';

  @override
  String playerOpenTitled(String title) {
    return 'Abrir Em reprodução: $title';
  }

  @override
  String playerRemaining(String clock) {
    return 'Restam $clock';
  }

  @override
  String playerCover(String title) {
    return 'Imagem de capa de $title';
  }

  @override
  String playerElapsed(String clock) {
    return 'Tempo decorrido: $clock';
  }

  @override
  String playerSleepTimer(String time) {
    return 'Temporizador de desligamento: $time';
  }

  @override
  String get playerVolume => 'Volume do OCF';

  @override
  String playerVolumeMuted(String name) {
    return '$name: sem som (0%)';
  }

  @override
  String playerVolumeActive(String name, String volume) {
    return '$name: $volume';
  }

  @override
  String get playerVolumeHelp =>
      'Altera somente o áudio do OCF. Use os controles do dispositivo para ajustar o volume do sistema.';

  @override
  String get playerStartNew => 'Parar e preparar uma nova sessão';

  @override
  String get playerSessionDetails => 'Detalhes da sessão';

  @override
  String get playerSleepHelp =>
      'A contagem só avança durante a reprodução. Pausar o áudio também pausa o temporizador.';

  @override
  String get playerPosition => 'Posição de reprodução';

  @override
  String playerPositionOf(String position, String duration) {
    return '$position de $duration';
  }

  @override
  String playerElapsedSpoken(String time) {
    return 'Tempo decorrido: $time';
  }

  @override
  String playerTotalSpoken(String time) {
    return 'Duração total: $time';
  }

  @override
  String get playerSeeking => 'Mudando a posição…';

  @override
  String playerHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count horas',
      one: '1 hora',
    );
    return '$_temp0';
  }

  @override
  String playerMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos',
      one: '1 minuto',
    );
    return '$_temp0';
  }

  @override
  String playerSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count segundos',
      one: '1 segundo',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int percent) {
    return '$percent por cento';
  }

  @override
  String get smartSettingsLoading =>
      'Carregando as opções disponíveis do Smart Play…';

  @override
  String get smartSettingsEmpty =>
      'Não há versões do Smart Play publicadas para esta sessão.';

  @override
  String get smartSettingsUnverified =>
      'Não foi possível verificar as opções do Smart Play. Se estiver usando uma edição offline, verifique o download. A reprodução do áudio original não foi alterada.';

  @override
  String get smartSettingsCheckingAudio => 'Verificando o áudio selecionado…';

  @override
  String get smartSettingsCanceled =>
      'Operação cancelada. O áudio original não foi alterado.';

  @override
  String get smartSettingsFailed =>
      'Não foi possível preparar o Smart Play. O áudio original não foi alterado.';

  @override
  String get smartSettingsStopCurrent =>
      'Pare a sessão atual antes de iniciar outra.';

  @override
  String get smartSettingsNavigationRoot => 'Áudio oficial do OCF';

  @override
  String get smartSettingsHow =>
      'Escolha apenas as partes que quer mudar. O Smart Play combina os trechos originais e compartilhados neste dispositivo. Na primeira reprodução, os áudios necessários serão baixados.';

  @override
  String get smartSettingsImportOriginal =>
      'A seleção do site usa a gravação original. Volte para reproduzi-la.';

  @override
  String get smartSettingsImportReview =>
      'Escolhas do site carregadas para revisão. Inicie a reprodução para usá-las.';

  @override
  String get smartSettingsImportSession =>
      'Usar as escolhas importadas nesta sessão';

  @override
  String get smartSettingsImportDefault => 'Usar o padrão importado do site';

  @override
  String get smartSettingsRemember => 'Lembrar essas escolhas para esta sessão';

  @override
  String get smartSettingsPlay => 'Reproduzir com estas escolhas';

  @override
  String get smartSettingsNeedChange =>
      'Para usar o Smart Play, altere pelo menos uma parte. Para reproduzir a gravação original, volte.';

  @override
  String get smartSettingsPreparing => 'Preparando o Smart Play';

  @override
  String get smartSettingsRetry =>
      'Tentar carregar as opções do Smart Play novamente';

  @override
  String smartSettingsTitle(String title) {
    return 'Smart Play: $title';
  }

  @override
  String smartSettingsOriginal(String option) {
    return 'Original ($option)';
  }

  @override
  String get smartSettingsVerifyOriginal => 'Verificando o áudio original…';

  @override
  String smartSettingsVerifyClip(String clip) {
    return 'Verificando $clip…';
  }

  @override
  String get smartSettingsCombine => 'Combinando as partes selecionadas…';

  @override
  String get officialFocusBedChoose =>
      'Escolher um fundo sonoro oficial de Focus';

  @override
  String get officialFocusBedCancelled =>
      'Download cancelado. Você pode tentar novamente.';

  @override
  String get officialFocusBedDownloadFailed =>
      'Não foi possível baixar o fundo sonoro de Focus. Verifique sua conexão e o espaço livre e tente novamente.';

  @override
  String get officialFocusBedHeading => 'Fundos sonoros oficiais de Focus';

  @override
  String get officialFocusBedDescription =>
      'Fundos sonoros estéreo sem narração. Você pode repeti-los em sessões mais longas. O download fica salvo na Biblioteca e funciona offline. Você também pode importar seu próprio áudio.';

  @override
  String get officialFocusBedDownloading => 'Baixando fundo sonoro de Focus';

  @override
  String get officialFocusBedVerifying => 'Verificando e salvando…';

  @override
  String get officialFocusBedCancelDownload => 'Cancelar download';

  @override
  String officialFocusBedChooseLevel(String level) {
    return 'Escolher o fundo sonoro oficial de Focus $level';
  }

  @override
  String officialFocusBedSizeAndDuration(String minutes, String megabytes) {
    return '$minutes min · $megabytes MB';
  }

  @override
  String get officialFocusBedRoleConflict =>
      'O mesmo arquivo já está na Biblioteca com outra função.';

  @override
  String get officialFocusBedCopyChanged =>
      'A cópia na Biblioteca foi alterada. Remova-a da Biblioteca antes de baixar novamente.';

  @override
  String get officialFocusBedDurationUnverified =>
      'Este dispositivo não conseguiu verificar a duração do fundo sonoro de Focus.';

  @override
  String get officialFocusBedEntryMismatch =>
      'O fundo sonoro instalado não corresponde ao item oficial.';

  @override
  String get welcomeTourTitle => 'Tour rápido';

  @override
  String welcomeTourHeading(String appName) {
    return 'Boas-vindas ao $appName';
  }

  @override
  String get welcomeTourIntro =>
      'Comece com uma gravação oficial ou crie sua própria sessão. Não é preciso criar uma conta.';

  @override
  String welcomeTourPlay(String playAction, String keepAction) {
    return 'Explore as gravações oficiais e escolha $playAction. Use $keepAction só se quiser guardar uma cópia para depois.';
  }

  @override
  String get welcomeTourLibrary =>
      'Adicione arquivos WAV, FLAC ou MP3 do seu dispositivo. Os áudios importados e suas gravações ficam neste dispositivo.';

  @override
  String get welcomeTourCreate =>
      'Monte uma linha do tempo com blocos reutilizáveis ou experimente um modelo de função pessoal. Grave as partes compartilhadas uma vez e reutilize-as.';

  @override
  String welcomeTourSettings(String system, String light, String dark) {
    return 'Escolha $system, $light ou $dark. Gerencie o cache de áudio ou defina onde salvar as sessões exportadas.';
  }

  @override
  String get welcomeTourDone => 'Concluir';

  @override
  String get welcomeTourPlayAction => 'Reproduzir a versão mais recente';

  @override
  String get practiceSettingsReadFailed =>
      'Não foi possível ler as configurações locais de prática.';

  @override
  String get practiceSettingsWriteFailed =>
      'Não foi possível alterar as configurações locais de prática.';

  @override
  String get practiceClearCountTitle =>
      'Apagar as contagens de reproduções completas?';

  @override
  String get practiceClearCountBody =>
      'Isso apaga as contagens de reproduções deste dispositivo. As marcações de aprendizado, os favoritos, os áudios e os backups exportados ficam como estão.';

  @override
  String get practiceClearCounts => 'Apagar contagens';

  @override
  String get practiceHistoryTitle => 'Histórico de prática';

  @override
  String get practiceHistoryCountToggle => 'Contar reproduções completas';

  @override
  String get practiceHistoryCountHelp =>
      'As contagens são opcionais e ficam neste dispositivo, a menos que você exporte um backup. Ouça uma gravação oficial original até o fim para contar uma reprodução daquela edição. Smart Play, parar antes do fim e pular trechos ainda não ouvidos não contam. Isso não altera suas marcações de aprendizado.';

  @override
  String get practiceHistoryClearAction =>
      'Apagar contagens de reproduções completas';

  @override
  String get morningCueOriginalHumanPlus => 'Human Plus original';

  @override
  String get morningCueSearch => 'Buscar comandos';

  @override
  String get morningCueLoadFailed =>
      'Não foi possível abrir o catálogo de comandos. Os comandos existentes não foram alterados.';

  @override
  String get morningCueLoading => 'Carregando os comandos dos guias';

  @override
  String get morningCueEmpty => 'Nenhum comando correspondente.';

  @override
  String get morningCueAlreadyAdded => 'Já adicionado';

  @override
  String morningAffirmationPosition(int position) {
    return '$position. Afirmação';
  }

  @override
  String get morningSavedUnavailable => 'Sessão salva indisponível';

  @override
  String get morningSavedUnavailableHelp =>
      'Restaure a sessão salva ou remova-a de Minha manhã.';

  @override
  String get morningSavedRestoreAudioBeforePlay =>
      'Restaure o áudio que falta para reproduzir esta sessão.';

  @override
  String get morningSavedCustomTimeline => 'Linha do tempo personalizada';

  @override
  String createTimelineVoiceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trechos de voz',
      one: '$count trecho de voz',
    );
    return '$_temp0';
  }

  @override
  String get createTimelineUnspecified => 'Não especificado';

  @override
  String get createClipFileType => 'Áudio WAV';

  @override
  String createClipPositionSeconds(String position) {
    return '$position segundos';
  }

  @override
  String get recorderMicrophoneDenied =>
      'A permissão para usar o microfone não foi concedida. Você ainda pode reproduzir áudio.';

  @override
  String get recorderStartFailed =>
      'Não foi possível começar a gravação. Confira o microfone e o espaço livre.';

  @override
  String get recorderFinishFailed =>
      'A gravação não terminou corretamente. O rascunho foi mantido.';

  @override
  String get recorderDraftPlaybackFailed =>
      'Não foi possível reproduzir este rascunho corretamente.';

  @override
  String get recorderAdjustedCopyFailed =>
      'Não foi possível preparar a cópia ajustada. A gravação original não mudou.';

  @override
  String get recorderPlaybackFailed =>
      'Não foi possível reproduzir esta gravação.';

  @override
  String get recorderAuditionControlFailed =>
      'Não foi possível pausar nem retomar a escuta de teste.';

  @override
  String get recorderNameRequired => 'Dê um nome à gravação primeiro.';

  @override
  String get recorderNoSignal =>
      'Não foi captado nenhum sinal do microfone. Confira a permissão de acesso e tente novamente. A tomada anterior não mudou.';

  @override
  String get recorderSaveFailed =>
      'Não foi possível salvar esta gravação. Confira o espaço livre. O rascunho local foi mantido.';

  @override
  String get recorderFinishBeforeLeaving =>
      'Pare a gravação e salve ou descarte o rascunho antes de sair.';

  @override
  String get recorderSpokenClip => 'Trecho de voz';

  @override
  String get recorderAdjustedPreview => 'Prévia da gravação ajustada';

  @override
  String get recorderPreview => 'Prévia da gravação';

  @override
  String get backupPrivateStorageUnavailable =>
      'O armazenamento privado de backups não está disponível.';

  @override
  String get backupChooseOcfFile =>
      'Escolha um backup do app OCF (.ocfbackup).';

  @override
  String get backupPriorReviewPending =>
      'Revise ou descarte primeiro o backup anterior.';

  @override
  String get backupPreparationInterrupted =>
      'A preparação do backup foi interrompida. Abra o backup original para tentar novamente. Nenhuma alteração foi restaurada.';

  @override
  String get backupPreparationFailed =>
      'Não foi possível verificar o backup. Confira o espaço disponível e tente novamente.';
}

/// The translations for Portuguese, as used in Brazil (`pt_BR`).
class AppLocalizationsPtBr extends AppLocalizationsPt {
  AppLocalizationsPtBr() : super('pt_BR');

  @override
  String get previewTextTitle => 'Prévia da tradução';

  @override
  String get previewTextNotice =>
      'Apenas texto provisório. A gravação oficial e seus comandos continuam em inglês.';

  @override
  String get previewTextNoAudio => 'Não há áudio oficial traduzido.';

  @override
  String get previewTextUnavailable => 'Não foi possível abrir a tradução.';

  @override
  String get previewTextSpoken => 'Comando falado';

  @override
  String get previewTextScript => 'Roteiro';

  @override
  String get previewFullSpanishTitle =>
      'Roteiro completo da sessão em espanhol';

  @override
  String get previewFullSpanishNotice =>
      'Texto provisório da sessão padrão de Nutricia. Não inclui etapas opcionais, reprodução nem gravação.';
}
