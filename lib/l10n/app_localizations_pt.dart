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
      'Explore gravações oficiais, abra Favoritas ou inicie a Reprodução rápida com seu próprio áudio.';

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
  String get addAudio => 'Adicionar WAV, FLAC, MP3 ou M4A';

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
      'Crie uma mixagem, uma linha do tempo, uma jornada Focus editável ou uma função OCF personalizada. Abra sessões salvas ou grave seu próprio áudio.';

  @override
  String get customMix => 'Mixagem personalizada';

  @override
  String get buildMix => 'Criar uma mixagem personalizada';

  @override
  String get buildTimeline => 'Montar uma linha do tempo para a sessão';

  @override
  String get playLocal => 'Reproduzir áudio local ou som de fundo';

  @override
  String get buildPersonalFunction => 'Criar uma função pessoal';

  @override
  String get acceptedTakesTitle => 'Gerenciar gravações aprovadas';

  @override
  String get acceptedTakesHelp =>
      'Desvincule uma gravação para deixar de reutilizá-la nesse trecho. A gravação permanece na Biblioteca, e as sessões que já a usam não mudam.';

  @override
  String get acceptedTakesEmpty => 'Não há gravações aprovadas para gerenciar.';

  @override
  String get acceptedTakeUnavailable => 'Gravação indisponível';

  @override
  String acceptedTakePrompt(String prompt, String locale) {
    return 'Trecho: $prompt · $locale';
  }

  @override
  String get acceptedTakeWording => 'Mostrar o texto gravado';

  @override
  String get acceptedTakeUnassign => 'Desvincular gravação';

  @override
  String get acceptedTakeUnassignTitle => 'Desvincular esta gravação?';

  @override
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  ) {
    return 'Deixar de usar “$title” no trecho $prompt ($locale)? A gravação e as sessões existentes serão mantidas.';
  }

  @override
  String get acceptedTakeUnassigned =>
      'Gravação desvinculada. Sua gravação e suas sessões não mudaram.';

  @override
  String get acceptedTakeUnassignFailed =>
      'Não foi possível desvincular a gravação. Confira o vínculo atual e tente novamente.';

  @override
  String get acceptedTakeCancel => 'Cancelar';

  @override
  String get acceptedTakeRetry =>
      'Tentar carregar as gravações aprovadas novamente';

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
      'Áudio local, ruído estéreo, chuva e ondas do mar. Não é preciso ter conta nem conexão.';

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
  String get regularLanguageHelp =>
      'O espanhol, o português do Brasil, o francês e o chinês simplificado incluem textos e comandos de ativação provisórios traduzidos para a prática pessoal. As gravações oficiais mantêm seu idioma original. Nas versões do Android com notificações localizadas, as mensagens de reprodução e lembretes integrados seguem o idioma do aplicativo, com o inglês como alternativa. Seus próprios textos não mudam. Ao usar espanhol, português do Brasil, francês ou chinês simplificado, você pode relatar um problema de tradução no índice do guia de funções, em um guia ou roteiro traduzido ou na ajuda para ouvir. Nada é enviado automaticamente.';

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
  String get browseEditionDownload => 'Edições offline';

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
  String get detailClearPersonalLearned =>
      'Desmarcar Função Pessoal como aprendida';

  @override
  String get detailClearPersonalLearnedTitle =>
      'Desmarcar esta Função Pessoal como aprendida?';

  @override
  String detailClearPersonalLearnedConfirm(String title) {
    return 'Remover a marca de aprendizado da Função Pessoal “$title”? As outras marcas, o histórico de reprodução, as gravações e as sessões serão mantidos.';
  }

  @override
  String get detailClearPersonalLearnedCancel => 'Cancelar';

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
  String get offlineEditionAndroidIntro =>
      'Você pode usar outros apps enquanto esta edição é baixada. Se o Android interromper o OCF ou a conexão cair, reabra o OCF e retome com a mesma edição e o mesmo formato. As gravações verificadas podem ser reproduzidas sem internet.';

  @override
  String get offlineEditionBackgroundUnavailable =>
      'O Android não conseguiu manter o download ativo. Reabra o OCF e retome o download; os dados baixados são mantidos.';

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
  String get offlineEditionIncludeFocusBeds =>
      'Incluir bases Focus para personalizar offline';

  @override
  String get offlineEditionFocusBedsHelp =>
      'Baixe uma única vez as bases Focus sem narração. Você pode reutilizá-las em sessões personalizadas de diferentes edições. Desative esta opção para um download menor, apenas para reprodução.';

  @override
  String offlineEditionFocusBedsSize(String size) {
    return 'Bases Focus · $size (compartilhadas entre edições)';
  }

  @override
  String offlineEditionFocusBedsRemaining(String size) {
    return 'Ainda faltam $size de bases Focus.';
  }

  @override
  String get offlineEditionFocusBedsReady =>
      'As bases Focus estão prontas para personalizar offline.';

  @override
  String get offlineEditionAddFocusBeds => 'Adicionar bases Focus';

  @override
  String offlineEditionFocusBedProgress(String level) {
    return 'Salvando a base Focus $level para uso offline';
  }

  @override
  String get offlineEditionAddTranscripts =>
      'Adicionar transcrições disponíveis';

  @override
  String get offlineEditionTranscriptsProgress =>
      'Salvando transcrições para uso offline';

  @override
  String get offlineEditionTranscriptsReady =>
      'As transcrições estão disponíveis offline.';

  @override
  String get offlineEditionOriginalsReady =>
      'As gravações originais já foram baixadas.';

  @override
  String get offlineEditionAddSmart => 'Adicionar Smart Play';

  @override
  String get offlineEditionIncludeSmart => 'Incluir Smart Play';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Adiciona opções de reprodução offline apenas no OCF.';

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
      'Isso remove os downloads desta edição no app, incluindo ambos os formatos, os arquivos de reprodução inteligente e as transcrições. As gravações salvas separadamente e as pastas exportadas serão mantidas. Suas sessões personalizadas, modelos, gravações e outras edições serão mantidos. As bases Focus compartilhadas são mantidas.';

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
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'A verificar a gravação $currentString de $totalString';
  }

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
  String officialStatusCopyProgress(int count, int total) {
    return 'Copiando gravações: $count de $total verificadas';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString gravações foram copiadas para $folder.';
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
  String get affirmationRecorderScript => 'Roteiro de leitura (opcional)';

  @override
  String get affirmationRecorderNoScript => 'Sem roteiro';

  @override
  String get affirmationRecorderMorning => 'Afirmações da Minha manhã';

  @override
  String get affirmationRecorderCustom => 'Texto personalizado';

  @override
  String get affirmationRecorderEnterScript =>
      'Texto para ler durante a gravação';

  @override
  String get affirmationRecorderEmptyMorning =>
      'Não há afirmações disponíveis na Minha manhã. Adicione algumas, escreva seu próprio texto ou selecione Sem roteiro.';

  @override
  String get savedSessionsTitle => 'Sessões salvas';

  @override
  String get savedSessionsConfirmation =>
      'Sessão salva em Criar → Sessões salvas.';

  @override
  String get savedSessionsEmpty => 'Nenhuma sessão salva ainda.';

  @override
  String get savedSessionsRetry =>
      'Não foi possível carregar as sessões salvas. Tentar novamente';

  @override
  String get savedSessionsPlayError =>
      'Não foi possível reproduzir esta sessão.';

  @override
  String get savedSessionsTimeline => 'Sequência personalizada';

  @override
  String get savedSessionsMix => 'Mixagem personalizada';

  @override
  String get detailMoreRecordingDetails => 'Mais detalhes da gravação';

  @override
  String get detailQuickUse => 'Como usar a sugestão';

  @override
  String detailRecommendedFirst(String title) {
    return 'Recomendado primeiro: $title';
  }

  @override
  String get savedSessionsManage => 'Gerenciar sessão salva';

  @override
  String get savedSessionsEdit => 'Editar sessão';

  @override
  String get savedSessionsDelete => 'Excluir sessão';

  @override
  String savedSessionsConfirmDelete(String title) {
    return 'Excluir “$title”? Ela também será removida de Minha manhã. O áudio da Biblioteca e a linha do tempo em edição não serão excluídos.';
  }

  @override
  String get savedSessionsProtected =>
      'Esta sessão não tem uma configuração local editável.';

  @override
  String get savedSessionsManageError =>
      'Não foi possível alterar a sessão salva. Abra Sessões salvas novamente e tente de novo.';

  @override
  String get reminderCustomSound => 'Som personalizado';

  @override
  String get reminderCustomChoose => 'Escolher arquivo de áudio';

  @override
  String get reminderCustomReplace => 'Trocar som personalizado';

  @override
  String get reminderCustomRemove => 'Remover som personalizado';

  @override
  String get reminderCustomMissing =>
      'O som personalizado salvo não foi encontrado. Escolha um som e salve para usá-lo.';

  @override
  String get reminderCustomFailed =>
      'Escolha um trecho compatível em WAV, MP3, FLAC, M4A ou OGG de até 8 segundos. O som anterior não foi alterado.';

  @override
  String get reminderCustomRemovePending =>
      'Salve para remover o som personalizado. Até lá, os sinais já salvos não mudam.';

  @override
  String morningPinMoveEarlier(String title) {
    return 'Mover $title para cima';
  }

  @override
  String morningPinMoveLater(String title) {
    return 'Mover $title para baixo';
  }

  @override
  String morningPinMoved(String title, int position) {
    return '$title foi movido para a posição $position.';
  }

  @override
  String get morningPinOrderChanged =>
      'Os atalhos de Minha manhã mudaram. Confira a ordem atual e tente novamente.';

  @override
  String get savedSessionsProtectedMix => 'Mixagem protegida';

  @override
  String get savedMixEditTitle => 'Editar mixagem salva';

  @override
  String get savedMixEditHelp =>
      'As alterações valem apenas para esta mixagem salva. A mixagem em edição e o áudio da Biblioteca não mudam.';

  @override
  String get savedMixLayerHelp =>
      'Escolha uma fonte da Biblioteca para cada camada. As gravações completas não são separadas em faixas.';

  @override
  String get savedMixName => 'Nome da sessão';

  @override
  String get savedMixNameRequired => 'Insira um nome para a sessão.';

  @override
  String get savedMixTimer => 'Temporizador de sono (segundos)';

  @override
  String get savedMixTimerHelp =>
      '0 desativa o temporizador. Digite até 86.400 segundos.';

  @override
  String get savedMixTimerInvalid => 'Digite um número inteiro de 0 a 86.400.';

  @override
  String get savedMixSave => 'Salvar alterações';

  @override
  String get savedMixCheckFields =>
      'Confira os campos destacados antes de salvar.';

  @override
  String get savedMixSaveError =>
      'Não foi possível salvar a mixagem. As alterações continuam aqui para você tentar novamente.';

  @override
  String get savedSessionsImportedCopy => 'Cópia importada';

  @override
  String get savedSessionsRemoveImport => 'Remover cópia importada';

  @override
  String savedSessionsConfirmRemoveImport(String title) {
    return 'Remover a cópia de “$title” do OCF deste dispositivo? O áudio incluído e o atalho em Minha manhã também serão removidos. O arquivo original e outras cópias não serão alterados.';
  }

  @override
  String get savedSessionsStopToRemoveImport =>
      'Interrompa a reprodução e aguarde o fim de qualquer importação em andamento antes de remover esta cópia.';

  @override
  String get savedSessionsImportInUse => 'O áudio importado ainda está em uso';

  @override
  String savedSessionsImportInUseDetails(String title) {
    return '“$title” não foi removido. Remova ou substitua o áudio nos itens abaixo antes de tentar novamente.';
  }

  @override
  String get savedBedSwapAction => 'Substituir o fundo sonoro nesta sessão';

  @override
  String savedBedSwapFrom(String title) {
    return 'Fundo sonoro atual: $title';
  }

  @override
  String savedBedSwapTo(String title) {
    return 'Substituição: $title';
  }

  @override
  String savedBedSwapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocos serão alterados',
      one: '1 bloco será alterado',
      zero: 'Nenhum bloco pode ser alterado em conjunto.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapBlock(int number, String title) {
    return 'Bloco $number: $title';
  }

  @override
  String savedBedSwapLinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count blocos usam trechos vinculados. Edite-os separadamente para substituir os fundos sonoros.',
      one: '1 bloco usa um trecho vinculado. Edite-o separadamente para substituir o fundo sonoro.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapEditBlock(int number, String title) {
    return 'Editar bloco $number: $title';
  }

  @override
  String savedBedSwapVoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count blocos também usam esta gravação como voz. Eles ainda precisarão do arquivo original.',
      one: '1 bloco também usa esta gravação como voz. Ele ainda precisará do arquivo original.',
    );
    return '$_temp0';
  }

  @override
  String get savedBedSwapPicker =>
      'Escolher um fundo sonoro substituto da Biblioteca';

  @override
  String get savedBedSwapNoBeds =>
      'Não há outros fundos sonoros na Biblioteca. Escolha um fundo oficial de Foco ou importe um primeiro.';

  @override
  String get savedBedSwapDoesNotFit =>
      'O áudio substituto é curto demais para a duração salva do fundo sonoro nestes blocos. Escolha um mais longo.';

  @override
  String get savedBedSwapKeep =>
      'As vozes e outras configurações não mudam. Nenhum áudio será excluído da Biblioteca.';

  @override
  String get savedBedSwapApply => 'Substituir e salvar';

  @override
  String get savedBedSwapFailed =>
      'Não foi possível substituir o fundo sonoro. Abra a sessão salva novamente e tente de novo.';

  @override
  String get savedBedSwapSaved =>
      'Sessão salva atualizada. A gravação original permanece na Biblioteca.';

  @override
  String get savedBedSwapStopPlayback =>
      'Interrompa a reprodução antes de substituir o fundo sonoro.';

  @override
  String get backupFileType => 'Backup do aplicativo OCF';

  @override
  String get backupPrivateStorage =>
      'O armazenamento privado para backups não está disponível.';

  @override
  String get backupOperationCancelled => 'A operação de backup foi cancelada.';

  @override
  String get backupLocalBusy =>
      'Os dados locais estão em uso. Conclua a outra alteração e tente novamente.';

  @override
  String get backupPickerFailed =>
      'O seletor de documentos não conseguiu concluir a operação.';

  @override
  String get backupSaveUnverified =>
      'Não foi possível verificar o backup salvo. Não o use para migrar.';

  @override
  String get backupOperationFailed =>
      'Não foi possível concluir a operação de backup. Verifique o espaço disponível e tente novamente.';

  @override
  String get maintenanceBackupInvalid =>
      'Não foi possível verificar este backup. Confira o arquivo e revise-o novamente.';

  @override
  String get backupExportCopying => 'Copiando os dados para o backup';

  @override
  String get backupExportBuilding => 'Criando o arquivo de backup';

  @override
  String get backupExportVerifying => 'Verificando o arquivo de backup';

  @override
  String get backupExportReviewing => 'Verificando gravações e sessões';

  @override
  String get backupPreparing => 'Preparando e verificando o backup';

  @override
  String get backupSaving => 'Salvando e verificando o backup';

  @override
  String get backupSaveCancelled =>
      'O salvamento foi cancelado. Você pode escolher outro local.';

  @override
  String backupSaved(String name) {
    return '$name foi salvo e verificado.';
  }

  @override
  String get backupOpening => 'Abrindo o backup';

  @override
  String get backupOpenCancelled => 'A abertura foi cancelada.';

  @override
  String get backupChooseFileType =>
      'Escolha um backup do aplicativo OCF (.ocfbackup).';

  @override
  String get backupRestoring => 'Restaurando os dados revisados';

  @override
  String get backupStopPlayback =>
      'Interrompa a reprodução antes de restaurar um backup do aplicativo.';

  @override
  String get backupReopenAfterRestore =>
      'Backup restaurado. Abra o OCF novamente para atualizar os dados restaurados.';

  @override
  String backupRestoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'arquivos',
      one: 'arquivo',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tomadas de voz reutilizáveis',
      one: 'tomada de voz reutilizável',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'registros da biblioteca',
      one: 'registro da biblioteca',
    );
    return '$count $_temp0';
  }

  @override
  String get backupRestoredNoAdditions =>
      'Restauração concluída. Nenhum item novo foi adicionado.';

  @override
  String backupRestoredAdditions(String items) {
    return 'Restauração concluída. Itens adicionados: $items.';
  }

  @override
  String get backupOpeningSavedReview => 'Abrindo a revisão salva do backup';

  @override
  String get backupChecking => 'Verificando o backup';

  @override
  String get backupReviewingLocalChanges => 'Revisando as alterações locais';

  @override
  String get backupPreparingSelected => 'Preparando os itens selecionados';

  @override
  String get backupCheckingChanges =>
      'Verificando o backup e revisando as alterações';

  @override
  String get backupCareNote =>
      'Guarde um backup fora do aplicativo antes de desinstalá-lo ou trocar entre a versão de prévia e a da loja. O backup pode incluir gravações de voz pessoais, sessões, configurações e dados de prática. Ele não inclui o áudio oficial baixado.';

  @override
  String get backupExportSection => 'Fazer backup';

  @override
  String get backupRestoreSection => 'Restaurar de um backup';

  @override
  String get backupAllPortable => 'Todos os dados transferíveis';

  @override
  String get backupFullScope =>
      'Selecionar tudo também inclui a mixagem em andamento, a linha do tempo e o áudio importado.';

  @override
  String backupSelectedCategories(String categories) {
    return 'Categorias selecionadas: $categories.';
  }

  @override
  String get backupSettingsScope =>
      'Inclui a aparência salva, o Smart Play e as preferências compatíveis do site. Não inclui o idioma do aplicativo, as preferências do visualizador nem as configurações do sistema Android.';

  @override
  String backupSettingsSavedScope(String settings) {
    return 'Configurações incluídas: $settings.';
  }

  @override
  String get backupPortableAppearance => 'Aparência';

  @override
  String get backupPortableSmartPlay => 'Smart Play';

  @override
  String get backupPortableWebsite => 'Preferências compatíveis do site';

  @override
  String get backupPortableWelcome => 'Tela de boas-vindas';

  @override
  String get backupSettingsEmpty =>
      'Não foram encontradas preferências salvas de aparência ou Smart Play para incluir.';

  @override
  String get backupSettingsNotSelected =>
      'As configurações de aparência e Smart Play não foram selecionadas.';

  @override
  String get backupRestoreFullScope =>
      'Quando disponíveis, restaure as sessões fixadas da Minha manhã, a mixagem em andamento e a linha do tempo junto com o restante do backup.';

  @override
  String get atReuseVoice =>
      'Use uma gravação de voz da sua Biblioteca, importe um arquivo ou grave uma nova.';

  @override
  String get atImportVoice => 'Importar uma gravação de voz';

  @override
  String get backupPrepare => 'Preparar um backup do aplicativo';

  @override
  String get backupSelectExport => 'Escolher o que incluir no backup';

  @override
  String get backupOpen => 'Abrir um backup do aplicativo';

  @override
  String get backupSelectRestore => 'Escolher o que restaurar';

  @override
  String get backupNotifyReview =>
      'Avisar quando o próximo backup estiver pronto para revisão';

  @override
  String get backupNotifyReviewHelp =>
      'Opcional. O aviso não inclui detalhes do backup. Se o Android encerrar o aplicativo antes de terminar a preparação, abra o backup novamente para tentar de novo.';

  @override
  String get backupRecheck => 'Verificar novamente o backup salvo';

  @override
  String get backupDiscardingSavedReview =>
      'Descartando a revisão salva do backup';

  @override
  String get backupDiscardSavedReview => 'Descartar a revisão salva do backup';

  @override
  String get backupCancelPreparation => 'Cancelar a preparação';

  @override
  String backupReadyToSave(int sessions, int takes) {
    return 'Pronto para salvar: $sessions sessões e $takes tomadas de voz reutilizáveis.';
  }

  @override
  String backupIncludedCategories(String categories) {
    return 'Categorias incluídas: $categories.';
  }

  @override
  String get backupSessionsAudio =>
      'O backup pode incluir as gravações usadas nessas sessões.';

  @override
  String backupMediaNotIncluded(int count) {
    return 'Não foi possível incluir $count referências a arquivos de áudio.';
  }

  @override
  String get backupSaveAs => 'Salvar backup como…';

  @override
  String backupReviewName(String name) {
    return 'Revisão: $name';
  }

  @override
  String get backupConflictHelp =>
      'Os arquivos e gravações existentes em conflito serão mantidos. Apenas as adições revisadas e os registros compatíveis serão restaurados.';

  @override
  String backupReviewCounts(int sessions, int takes) {
    return '$sessions sessões no backup · $takes novas tomadas de voz reutilizáveis';
  }

  @override
  String backupReviewConflicts(int groups, int takes) {
    return '$groups grupos de arquivos e $takes tomadas em conflito serão mantidos sem alterações';
  }

  @override
  String backupReviewMediaNeeded(int count) {
    return '$count referências de áudio ainda precisam dos arquivos de origem.';
  }

  @override
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts) {
    return 'Registros da biblioteca: $added novos, $duplicates já existentes e $conflicts em conflito.';
  }

  @override
  String get backupRestoreReviewed => 'Restaurar os dados revisados';

  @override
  String get backupClosingReview => 'Fechando a revisão do backup';

  @override
  String get backupDiscardReview => 'Descartar a revisão do backup';

  @override
  String get backupCategoryVoice => 'Tomadas de voz reutilizáveis';

  @override
  String get backupCategoryAffirmations => 'Afirmações e favoritos';

  @override
  String get backupCategoryLearned => 'Progresso de aprendizado';

  @override
  String get backupCategorySessions => 'Sessões salvas e seus áudios';

  @override
  String get backupCategorySettings =>
      'Configurações de aparência e do Smart Play';

  @override
  String get backupExportSelectionHelp =>
      'Apenas os itens selecionados entram neste backup. As sessões salvas incluem as gravações que usam quando estão disponíveis, mesmo se você desmarcar as tomadas de voz reutilizáveis.';

  @override
  String get backupRestoreSelectionHelp =>
      'Vamos verificar o backup primeiro. Os itens existentes são mantidos. Nada será restaurado até você confirmar.';

  @override
  String get backupPrepareSelected => 'Preparar backup dos itens selecionados';

  @override
  String get backupChooseFile => 'Escolher o arquivo de backup';

  @override
  String get backupInterruptedTitle => 'Restauração de backup interrompida';

  @override
  String get backupInterruptedHelp =>
      'O OCF não conseguiu concluir com segurança a recuperação de uma restauração interrompida, por isso não abriu sua biblioteca.';

  @override
  String get backupInterruptedPreserve =>
      'Não desinstale o OCF, não limpe os dados do aplicativo e não exclua o backup. Se os dados estiverem em uma unidade desconectada, reconecte-a e abra o OCF novamente. Se o problema persistir, mantenha a pasta de dados e o backup externo como estão.';

  @override
  String get storageActionFailed =>
      'Não foi possível concluir a operação de armazenamento.';

  @override
  String get storageChecking => 'Verificando…';

  @override
  String storageBytes(String size) {
    return '$size B';
  }

  @override
  String storageKib(String size) {
    return '$size KiB';
  }

  @override
  String storageMib(String size) {
    return '$size MiB';
  }

  @override
  String get storageRemoveOfflineConfirm => 'Remover as gravações offline?';

  @override
  String get storageRemoveOfflineHelp =>
      'As gravações mantidas individualmente serão removidas. As edições completas, cópias exportadas, seus áudios, sessões e configurações serão mantidos.';

  @override
  String get storageRemoveDownloads => 'Remover downloads';

  @override
  String storageFreed(String size) {
    return 'Espaço liberado: $size.';
  }

  @override
  String storageFreedWithSkipped(String size, int skipped) {
    return 'Espaço liberado: $size. Não foi possível remover $skipped arquivos.';
  }

  @override
  String get storageCopyDataConfirm =>
      'Copiar os dados do aplicativo para outra pasta?';

  @override
  String get storageCopyDataHelp =>
      'O OCF usará a nova pasta depois que você fechar e reabrir o aplicativo. Seus dados atuais serão mantidos onde estão como backup. A cópia precisa de espaço para todos os dados do aplicativo, incluindo as gravações offline.';

  @override
  String get storageChooseParent => 'Escolher a pasta de destino';

  @override
  String get storageTitle => 'Armazenamento local';

  @override
  String get storageTemporaryOfficial => 'Áudio oficial temporário';

  @override
  String get storageTemporaryHelp =>
      'Remove arquivos de reprodução temporários e áudios reutilizáveis do Smart Play. Mantém a lista do catálogo, os downloads offline, suas gravações, sessões e configurações.';

  @override
  String get storagePausedFocus => 'Downloads de áudio pausados';

  @override
  String get storageDiscardPausedFocus =>
      'Descartar downloads de áudio pausados';

  @override
  String get storageDiscardPausedFocusHelp =>
      'Descarta apenas downloads incompletos de gravações individuais, bases Focus e áudio do Smart Play. O próximo download começa do início. Downloads concluídos e gravações pessoais são mantidos.';

  @override
  String get storageClearTemporary => 'Limpar áudio temporário';

  @override
  String get storageIndividuallyOffline =>
      'Gravações mantidas individualmente offline';

  @override
  String storageEditionHelp(String tab, String catalog, String download) {
    return 'Para remover ou copiar uma edição inteira, abra $tab → $catalog → $download.';
  }

  @override
  String get storageOfflineHelp =>
      'Gravações oficiais que você escolheu manter neste dispositivo.';

  @override
  String get storageRemoveOffline => 'Remover downloads offline';

  @override
  String get storageRefreshSizes => 'Atualizar o uso do armazenamento';

  @override
  String get storageExportFolder => 'Pasta de exportação de sessões';

  @override
  String get storageExportUnavailable =>
      'Esta pasta não está disponível. Salvar como usará outro local.';

  @override
  String get storageExportHelp =>
      'Pasta sugerida para exportar sessões como ZIP e JSON. Você ainda pode escolher outra pasta ao salvar. Os arquivos existentes e os dados do aplicativo não serão movidos.';

  @override
  String get storageAppleExportHelp =>
      'Nos dispositivos Apple, escolha o destino de cada exportação na janela Arquivos ou Salvar do sistema. Seus arquivos existentes e os dados privados do aplicativo não serão movidos.';

  @override
  String get storageChooseExport => 'Escolher pasta de exportação';

  @override
  String get storageResetExport => 'Restaurar pasta de exportação padrão';

  @override
  String get storageDataFolder => 'Pasta de dados do aplicativo';

  @override
  String get storagePreviousFolder => 'Pasta anterior, mantida como backup:';

  @override
  String get storagePendingFolder =>
      'Feche e reabra o OCF para copiar os dados do aplicativo e usar:';

  @override
  String get storageCancelFolderChange => 'Cancelar a mudança de pasta';

  @override
  String get storageChooseDataFolder => 'Escolher pasta de dados do aplicativo';

  @override
  String get storageAndroidPrivateHelp =>
      'O Android mantém as gravações, as configurações e as sessões no armazenamento privado do aplicativo. Exporte as sessões que quiser mover para outro lugar.';

  @override
  String get storageCheckingSemantics => 'Verificando o armazenamento local';

  @override
  String get storageAndroidPicker => 'Seletor de arquivos do Android';

  @override
  String get storageSystemPicker => 'Seletor de arquivos do sistema';

  @override
  String get storageStopPlaybackTransfer =>
      'Interrompa a reprodução e aguarde o fim das transferências.';

  @override
  String get storageStopPlaybackBeforeClear =>
      'Interrompa a reprodução antes de limpar o áudio.';

  @override
  String get storagePlaybackStarted =>
      'A reprodução começou. A limpeza foi interrompida.';

  @override
  String get storageTargetUnavailable =>
      'A pasta selecionada não está disponível.';

  @override
  String get storageChooseOutsideCurrent =>
      'Escolha uma pasta fora da pasta de dados atual do aplicativo.';

  @override
  String get storageCancelPendingTarget =>
      'Cancele a mudança pendente antes de escolher outra pasta.';

  @override
  String get personalDraftTitle => 'Prévia do roteiro da função pessoal';

  @override
  String get personalDraftNotBundled =>
      'Este idioma não inclui prévias de roteiros de funções pessoais.';

  @override
  String get personalDraftInvalid =>
      'Não foi possível verificar a prévia local do roteiro.';

  @override
  String get personalDraftFunctionUnavailable =>
      'Esta função não tem prévia do roteiro no idioma selecionado.';

  @override
  String personalDraftGated(String reference) {
    return 'Esta prévia do roteiro não está disponível. O comando falado $reference ainda não passou pelas verificações da fonte do Core para este idioma.';
  }

  @override
  String get personalDraftReadFailed =>
      'Não foi possível ler os roteiros locais ou as tomadas salvas. Nenhum dado foi alterado.';

  @override
  String get personalDraftReadOnly =>
      'Apenas texto provisório. Não é possível gravar nem reproduzir áudio nesta prévia.';

  @override
  String personalDraftSavedTake(String section) {
    return '$section · Tomada salva';
  }

  @override
  String get libraryAudioKind => 'Que tipo de áudio é este?';

  @override
  String get libraryRoleAmbience => 'Ambiente';

  @override
  String get libraryRoleNarration => 'Narração';

  @override
  String get libraryRoleAffirmation => 'Afirmação';

  @override
  String get libraryRoleSignalBed => 'Fundo de sinal';

  @override
  String get libraryRoleComplete => 'Gravação completa';

  @override
  String get libraryImportFailed =>
      'Não foi possível importar o áudio. Verifique o arquivo e o espaço disponível e tente novamente.';

  @override
  String get libraryRenamed => 'Gravação renomeada.';

  @override
  String get libraryRenameFailed => 'Não foi possível renomear esta gravação.';

  @override
  String get libraryDeleteConfirmation => 'Excluir esta gravação?';

  @override
  String libraryDeleteWarning(String title) {
    return '“$title” será removido da biblioteca do OCF neste dispositivo. Os arquivos originais e as cópias exportadas não serão alterados.';
  }

  @override
  String get libraryRemoveTitle => 'Excluir gravação';

  @override
  String get libraryDeleted => 'Gravação excluída.';

  @override
  String get libraryRemoveFailed =>
      'Não foi possível remover a gravação. Abra a biblioteca novamente e tente de novo.';

  @override
  String get libraryReferencedSessionStale =>
      'Esta sessão salva não pode mais ser editada.';

  @override
  String get libraryOpenSessionFailed =>
      'Não foi possível abrir a sessão salva.';

  @override
  String get libraryReadAudioFailed =>
      'Não foi possível ler este arquivo de áudio.';

  @override
  String get libraryOpenAudioFailed =>
      'Não foi possível abrir este arquivo de áudio.';

  @override
  String get libraryOpenAudioRetry =>
      'Não foi possível abrir este arquivo de áudio. Verifique o formato e o espaço disponível.';

  @override
  String get libraryStarterFailed =>
      'Não foi possível carregar o áudio de exemplo.';

  @override
  String get libraryExcerptBadge => 'Trecho';

  @override
  String libraryRecordingOptions(String title) {
    return 'Opções de $title';
  }

  @override
  String get libraryRenameMenu => 'Renomear…';

  @override
  String get libraryTrimMenu => 'Aparar uma cópia…';

  @override
  String get libraryDeleteMenu => 'Excluir gravação…';

  @override
  String get libraryRenameTitle => 'Renomear gravação';

  @override
  String get libraryRecordingName => 'Nome da gravação';

  @override
  String get libraryRenameAction => 'Renomear';

  @override
  String get libraryAudioInUse => 'O áudio ainda está em uso';

  @override
  String libraryAudioInUseHelp(String title) {
    return '“$title” não foi excluído. Remova ou substitua o áudio nos itens abaixo que permitem edição.';
  }

  @override
  String get libraryEditReference => 'Editar';

  @override
  String get libraryProtectedImport => 'Sessão importada protegida';

  @override
  String get libraryNotEditableHere => 'Não pode ser editado aqui';

  @override
  String get libraryEditBlock => 'Editar bloco';

  @override
  String get libraryDone => 'Concluir';

  @override
  String libraryTimelineReference(String title, int number, String block) {
    return 'Linha do tempo em edição “$title” · Bloco $number: “$block”';
  }

  @override
  String libraryPresetReference(int number, String block) {
    return 'Bloco salvo $number: “$block”';
  }

  @override
  String get libraryUseAcceptedTake => 'uma tomada aceita de um modelo';

  @override
  String get libraryUseSavedMix => 'a mixagem salva';

  @override
  String get libraryUseOpenMix => 'a mixagem aberta';

  @override
  String get libraryNameLimit =>
      'Digite um nome de até 120 caracteres para a gravação.';

  @override
  String get libraryImportedRenameGuard =>
      'Não é possível renomear o áudio de uma sessão importada.';

  @override
  String get libraryRecordingUnavailable =>
      'A gravação selecionada não está disponível.';

  @override
  String get libraryRecordingMetadataMismatch =>
      'Os metadados da gravação selecionada não correspondem.';

  @override
  String get libraryChooseAudioFormat =>
      'Escolha um arquivo WAV, FLAC, MP3 ou M4A (OGG em Android e Linux).';

  @override
  String get libraryUnsupportedEncoding =>
      'Este áudio está corrompido ou usa um codec incompatível com este dispositivo. Tente WAV, FLAC ou MP3.';

  @override
  String get libraryLocalCopyChanged =>
      'A cópia local foi alterada e não foi sobrescrita.';

  @override
  String get libraryAndroidPickerRetry =>
      'O seletor do Android não conseguiu abrir o arquivo selecionado. Escolha-o novamente.';

  @override
  String get libraryTelevisionPickerUnavailable =>
      'Esta TV não tem um seletor de arquivos do sistema. Use um item salvo na biblioteca ou áudio OCF baixado.';

  @override
  String get libraryProtectedAudioGuard =>
      'Este áudio pertence a uma sessão importada. Os arquivos dele não foram alterados.';

  @override
  String get libraryReopenBeforeDelete =>
      'Abra a biblioteca novamente antes de tentar de novo.';

  @override
  String get libraryVerifyReferencesFailed =>
      'Não foi possível verificar as sessões salvas ou os modelos. O áudio não foi excluído.';

  @override
  String get diagTitle => 'Diagnóstico do aplicativo';

  @override
  String get diagCleared => 'Diagnóstico apagado.';

  @override
  String get diagClearFailed => 'Não foi possível apagar o diagnóstico salvo.';

  @override
  String get diagReading => 'Lendo o diagnóstico';

  @override
  String get diagIntro =>
      'Os diagnósticos estão desativados por predefinição. Se os ativar, o OCF conserva um pequeno registo local de ações e códigos de falha da aplicação. Não inclui títulos, gravações, definições, caminhos de ficheiros ou erros em bruto. Nada é enviado automaticamente. Desativá-los interrompe a recolha e a revisão de relatórios. Pode limpar os eventos guardados a qualquer momento.';

  @override
  String get diagReview => 'Revisar relato de problema';

  @override
  String get diagRefresh => 'Atualizar';

  @override
  String get diagClear => 'Apagar diagnóstico';

  @override
  String get diagDiskUnavailable =>
      'O diagnóstico salvo não está disponível. Alguns eventos recentes podem ficar disponíveis apenas até o aplicativo ser fechado.';

  @override
  String get diagRecent => 'Eventos recentes do aplicativo';

  @override
  String get diagEmpty => 'Ainda não há eventos de diagnóstico.';

  @override
  String get diagScreenshotFailed =>
      'Não foi possível visualizar a captura. Escolha uma imagem PNG ou JPEG sem animação com menos de 8 MB.';

  @override
  String get diagActionFailed =>
      'Não foi possível concluir a ação. Você pode selecionar o texto do relatório abaixo.';

  @override
  String get diagShareUnavailable =>
      'O compartilhamento do Android não está disponível.';

  @override
  String get diagShareCanceled => 'Compartilhamento cancelado.';

  @override
  String get diagScreenshotEncodingFailed =>
      'Não foi possível preparar a captura. Remova-a e tente novamente ou anexe-a manualmente.';

  @override
  String get diagShareOpened =>
      'O menu de compartilhamento do Android foi aberto.';

  @override
  String get diagShareFailed =>
      'Não foi possível abrir o menu de compartilhamento. Copie o relatório ou anexe a imagem manualmente.';

  @override
  String get diagCopied => 'Relatório revisado copiado.';

  @override
  String get diagEmailOpened =>
      'O rascunho do e-mail foi aberto. O OCF não o enviou.';

  @override
  String diagEmailLaunchFailed(String address) {
    return 'Não foi possível abrir um rascunho de e-mail. Copie o relatório e envie-o para $address.';
  }

  @override
  String get diagGithubOpened =>
      'O GitHub foi aberto. Cole o relatório se decidir publicá-lo.';

  @override
  String get diagGithubFailed =>
      'Não foi possível abrir o GitHub. Copie o relatório e acesse a página de problemas do aplicativo OCF.';

  @override
  String get diagPreparing => 'Preparando o relatório';

  @override
  String get diagReviewInstructions =>
      'Revise o relatório exatamente como aparece abaixo. Acrescente ao rascunho o que aconteceu e omita detalhes privados. O e-mail abre um rascunho. Os problemas no GitHub são públicos: copie este relatório, abra o GitHub e cole-o apenas se quiser compartilhá-lo. O OCF não envia nem publica nada.';

  @override
  String get diagNoteLabel => 'O que você estava tentando fazer? (opcional)';

  @override
  String get diagNoteHelp =>
      'Não inclua informações pessoais, senhas ou links privados.';

  @override
  String get diagIncludeModel => 'Incluir a marca e o modelo do dispositivo';

  @override
  String get diagReadingModel => 'Lendo a marca e o modelo…';

  @override
  String get diagModelUnavailable =>
      'A marca e o modelo não estão disponíveis neste dispositivo.';

  @override
  String get diagModelOptional =>
      'Opcional. Fica desativado a menos que você o inclua.';

  @override
  String get diagReportText => 'Texto do relatório';

  @override
  String diagEmailRecipient(String address) {
    return 'Enviar por e-mail para: $address';
  }

  @override
  String diagDraftSubject(String subject) {
    return 'Assunto do e-mail e título no GitHub: $subject';
  }

  @override
  String diagGithubAddress(String address) {
    return 'GitHub: $address';
  }

  @override
  String diagGithubDraft(String body) {
    return 'Texto do rascunho do GitHub: $body';
  }

  @override
  String get diagScreenshotHelp =>
      'Captura opcional: confira se há dados pessoais. Os botões de rascunho do e-mail e do GitHub não anexam imagens. Se quiser acrescentar uma, anexe-a pelo dispositivo depois de abrir o rascunho.';

  @override
  String get diagChooseScreenshot => 'Visualizar uma captura de tela';

  @override
  String get diagReplaceScreenshot => 'Escolher outra captura de tela';

  @override
  String get diagRemoveScreenshot => 'Remover captura de tela';

  @override
  String get diagNoScreenshot =>
      'A prévia de capturas dentro do aplicativo não está disponível nesta plataforma.';

  @override
  String get diagScreenshotSemantics =>
      'Captura selecionada, apenas para revisão local';

  @override
  String get diagShareInstructions =>
      'Compartilhar neste dispositivo abre o menu do Android com o texto revisado e, se selecionada, a imagem visualizada. Você escolhe o aplicativo que recebe a informação. Esse aplicativo pode guardar uma cópia.';

  @override
  String get diagShare => 'Compartilhar neste dispositivo';

  @override
  String get diagCopy => 'Copiar relatório';

  @override
  String get diagEmail => 'Abrir rascunho de e-mail';

  @override
  String get diagGithub => 'Abrir rascunho no GitHub';

  @override
  String get diagFallback =>
      'Não foi possível terminar de carregar esta tela. Para mais detalhes, abra Configurações → Sobre o OCF → Diagnóstico do aplicativo.';

  @override
  String get maintenanceDiagSubject => 'Problema no app do OCF';

  @override
  String get maintenanceDiagGitHubBody =>
      'Cole aqui o relatório que você revisou no OCF. Adicione os passos e confira se não há dados privados antes de publicar.';

  @override
  String get maintenanceDiagNotRecorded => 'Não registrado';

  @override
  String get maintenanceDiagOther => 'Outro';

  @override
  String get maintenanceDiagWhatHappened => 'O que aconteceu:';

  @override
  String get maintenanceDiagWhatExpected => 'O que eu esperava:';

  @override
  String get maintenanceDiagSteps => 'Passos para reproduzir o problema:';

  @override
  String maintenanceDiagVersion(String version, String build) {
    return 'Versão do OCF: $version (build $build)';
  }

  @override
  String maintenanceDiagOS(String platform, String release) {
    return 'Sistema operacional: $platform $release';
  }

  @override
  String maintenanceDiagArch(String arch) {
    return 'Arquitetura: $arch';
  }

  @override
  String get maintenanceDiagRecent =>
      'Eventos recentes de diagnóstico (mais recentes primeiro):';

  @override
  String get maintenanceDiagNoEvents => 'Nenhum evento registrado.';

  @override
  String maintenanceDiagNote(String note) {
    return 'O que eu estava tentando fazer:\n$note\n';
  }

  @override
  String maintenanceDiagDevice(String device) {
    return 'Marca e modelo do dispositivo: $device';
  }

  @override
  String get recMicDenied =>
      'O acesso ao microfone não foi concedido. Você ainda pode reproduzir áudio.';

  @override
  String get recStartFailed =>
      'Não foi possível iniciar a gravação. Verifique o microfone e o espaço disponível.';

  @override
  String get recFinishFailed =>
      'A gravação não terminou corretamente. O rascunho foi mantido.';

  @override
  String get recSpokenClip => 'Trecho falado';

  @override
  String get recAdjustedPreview => 'Prévia da gravação ajustada';

  @override
  String get recPreview => 'Prévia da gravação';

  @override
  String get recDraftDidNotPlay =>
      'Não foi possível reproduzir este rascunho corretamente.';

  @override
  String get recAdjustFailed =>
      'Não foi possível preparar a cópia ajustada. Sua gravação original não foi alterada.';

  @override
  String get recPlayFailed => 'Não foi possível reproduzir esta gravação.';

  @override
  String get recPauseFailed => 'Não foi possível pausar ou retomar a audição.';

  @override
  String get recNameFirst => 'Primeiro, dê um nome a esta gravação.';

  @override
  String get recNoSignal =>
      'Nenhum sinal do microfone foi capturado. Verifique o acesso ao microfone e tente novamente. Sua tomada anterior não foi alterada.';

  @override
  String get recStoreBusy =>
      'Os dados salvos estão em uso. Tente novamente quando a operação atual terminar.';

  @override
  String get recSaveFailed =>
      'Não foi possível salvar esta gravação. Verifique o espaço disponível. O rascunho local foi mantido.';

  @override
  String get recBeforeLeaving =>
      'Pare e depois salve ou descarte o rascunho antes de sair.';

  @override
  String get recBackToSetup => 'Voltar à configuração da função';

  @override
  String get recAffirmations => 'Gravar afirmações';

  @override
  String get recPrivacyHelp =>
      'As gravações permanecem neste dispositivo. Use fones de ouvido para ouvi-las antes de salvar.';

  @override
  String get recStop => 'Parar gravação';

  @override
  String get recRecord => 'Gravar';

  @override
  String get recStopAudition => 'Parar audição';

  @override
  String get recAudition => 'Ouvir gravação';

  @override
  String get recSave => 'Salvar gravação';

  @override
  String get recAccept => 'Aceitar esta tomada';

  @override
  String get recRecordingLive => 'Gravando pelo microfone';

  @override
  String get recClipName => 'Nome do trecho';

  @override
  String get recIsAffirmation => 'Este trecho é uma afirmação';

  @override
  String get recAffirmationNote => 'Texto da afirmação ou nota (opcional)';

  @override
  String get recResumeAudition => 'Retomar audição';

  @override
  String get recPauseAudition => 'Pausar audição';

  @override
  String get recProgress => 'Progresso da audição';

  @override
  String get recStarting => 'Iniciando';

  @override
  String recProgressOf(String elapsed, String duration) {
    return '$elapsed de $duration';
  }

  @override
  String get recStartingAudition => 'Iniciando a audição…';

  @override
  String get recAuditionComplete =>
      'Audição concluída. Você pode aceitar esta tomada.';

  @override
  String get recAuditionRequired =>
      'Ouça o rascunho até o fim para habilitar Aceitar esta tomada.';

  @override
  String get recOptionalAdjustments => 'Ajustes de voz opcionais';

  @override
  String get recAuditionAdjusted => 'Ouvir o áudio ajustado';

  @override
  String get recOriginalAudio => 'Áudio original';

  @override
  String get recReduceRumble => 'Reduzir ruídos graves';

  @override
  String get recReduceRumbleHelp =>
      'Reduz ruídos de baixa frequência, não vozes ao fundo.';

  @override
  String get recLevelVolume => 'Nivelar o volume da tomada';

  @override
  String get recLevelVolumeHelp => 'Ajusta toda a tomada sem cortar as pausas.';

  @override
  String get recReadjustHelp =>
      'Ouça novamente após uma alteração. Se aceitar o áudio ajustado, o original também será mantido na biblioteca.';

  @override
  String get recDiscard => 'Descartar este rascunho';

  @override
  String get recReadAloud => 'Leia isto em voz alta';

  @override
  String get recSmaller => 'Diminuir o texto do roteiro';

  @override
  String get recLarger => 'Aumentar o texto do roteiro';

  @override
  String get pfBackCreate => 'Voltar para Criar';

  @override
  String get pfBack => 'Voltar';

  @override
  String get pfBackSetup => 'Voltar à configuração da função';

  @override
  String get pfTitle => 'Função pessoal';

  @override
  String get pfCustom => 'Função personalizada';

  @override
  String get pfLoadFailed =>
      'Não foi possível carregar os textos ou as gravações locais. Nada do que você salvou foi alterado.';

  @override
  String get pfRoleConflict =>
      'Esse arquivo já está na biblioteca com outra função.';

  @override
  String get pfImportFailed => 'Não foi possível importar este áudio local.';

  @override
  String get pfChooseOptions =>
      'Termine de escolher as bases sonoras e confirme suas opções de encerramento e preparação.';

  @override
  String get pfChooseBeds =>
      'Escolha bases sonoras locais válidas para Foco 10 e 11.';

  @override
  String get pfChoosePremix => 'Escolha uma gravação de preparação pré-mixada.';

  @override
  String get pfTimingOverlap =>
      'Uma frase gravada ultrapassa o limite de um bloco editável.';

  @override
  String get pfUnknownSection => 'Seção desconhecida da sessão OCF.';

  @override
  String get pfRequiresOwnPrep =>
      'Grave a preparação desta função para manter a ordem dos exercícios guiados.';

  @override
  String get pfNeedsSleep =>
      'Para continuar dormindo, é preciso incluir a etapa de sono.';

  @override
  String get pfPremixDoesNotFit =>
      'A preparação pré-mixada escolhida não cabe na sessão.';

  @override
  String get pfTimingLinks =>
      'O plano da Função pessoal contém referências de tempo incorretas.';

  @override
  String get pfMissingTake => 'Falta uma tomada de voz obrigatória.';

  @override
  String get pfTakesOverlap =>
      'As tomadas gravadas se sobrepõem ou excedem o limite da linha do tempo.';

  @override
  String get pfInvalidName => 'Use um nome de 1 a 120 caracteres.';

  @override
  String get pfInvalidAudio => 'Selecione um arquivo de áudio da biblioteca.';

  @override
  String get pfInvalidTime => 'Defina um tempo entre zero e 24 horas.';

  @override
  String get pfInvalidLevels => 'Ajuste os níveis de áudio entre zero e 100%.';

  @override
  String get pfInvalidBlock =>
      'Escolha uma base e sua duração ou adicione voz que caiba no bloco.';

  @override
  String pfVoicePastEnd(String title) {
    return 'Um trecho de voz ultrapassa o final de “$title”.';
  }

  @override
  String get pfAssembleFailed => 'Não foi possível montar esta sessão.';

  @override
  String get pfRetry => 'Tentar novamente';

  @override
  String get pfAcceptedTake => 'Tomada aceita pronta';

  @override
  String get pfNeedsTake => 'Falta uma tomada';

  @override
  String get pfSetupHelp =>
      'Grave a narração compartilhada uma única vez. Cada função tem sua própria abertura, parte principal e encerramento. Tudo fica neste dispositivo.';

  @override
  String pfSeedHelp(String title) {
    return 'Função personalizada a partir de $title. Use suas próprias gravações e bases sonoras. Isso não altera a gravação oficial.';
  }

  @override
  String get pfTemplate => 'Modelo da função';

  @override
  String get pfSessionName => 'Nome da sessão';

  @override
  String pfFocusBed(int level) {
    return 'Base de Foco $level';
  }

  @override
  String pfImportFocus(int level) {
    return 'Importar base de Foco $level';
  }

  @override
  String get pfEnding => 'Fim da sessão';

  @override
  String get pfSleepWake => 'Reforço durante o sono e retorno à vigília';

  @override
  String get pfWakeOnly => 'Retorno à vigília sem etapa de sono';

  @override
  String get pfLeaveAsleep => 'Continuar dormindo';

  @override
  String get pfSleepConfirm =>
      'Verifiquei que o encerramento da função é adequado para dormir';

  @override
  String get pfSleepHelp =>
      'O encerramento é reproduzido, mas o retorno à vigília e o sinal C1 não.';

  @override
  String get pfPremix => 'Usar uma preparação pré-mixada';

  @override
  String get pfPremixHelp =>
      'Escolha apenas um trecho de preparação que termine em Foco 10. Não use uma sessão completa com retorno à vigília. Isso substitui a acomodação até a contagem do Foco 10, mas não o restante da narração compartilhada.';

  @override
  String get pfPrepExcerpt => 'Trecho de preparação';

  @override
  String get pfImportPrep => 'Importar trecho de preparação';

  @override
  String get pfPremixConfirm =>
      'O trecho termina em Foco 10 sem retorno à vigília';

  @override
  String get pfUsePrompts => 'Usar as tomadas de preparação gravadas';

  @override
  String pfReadyCount(int ready, int total) {
    return 'Tomadas obrigatórias prontas: $ready de $total';
  }

  @override
  String pfPracticeCount(int ready, int total) {
    return 'Prática guiada da função ($ready/$total)';
  }

  @override
  String pfSharedCount(int ready, int total) {
    return 'Narração compartilhada reutilizável ($ready/$total)';
  }

  @override
  String get pfReview => 'Revisar na linha do tempo';

  @override
  String get pfChoose => 'Escolher uma função';

  @override
  String get pfSearch => 'Buscar funções';

  @override
  String get pfNoMatch => 'Nenhuma função encontrada';

  @override
  String get pfWordingHelp =>
      'Edite o texto antes de gravar. As mudanças correspondem apenas a tomadas que você aceitou com essas mesmas palavras.';

  @override
  String get pfWords => 'Texto para ler';

  @override
  String get pfRestore => 'Restaurar o texto do OCF';

  @override
  String pfAcceptedWords(String title) {
    return 'Carregar texto aceito anteriormente: $title';
  }

  @override
  String get pfUseWords => 'Usar este texto';

  @override
  String get pfOpenRecorder => 'Abrir o gravador';

  @override
  String get pfOpener => 'Abertura da função';

  @override
  String get pfBody => 'Parte principal da função';

  @override
  String get pfCloser => 'Encerramento da função';

  @override
  String get pfLabelBodyComfort => 'Conforto corporal';

  @override
  String get pfLabelFocus10Approach => 'Aproximação do Foco 10';

  @override
  String get pfLabelFocus10Ready => 'Foco 10 pronto';

  @override
  String get pfLabelFocus10ReturnReady => 'Retorno ao Foco 10 pronto';

  @override
  String get pfLabelFocus11Close => 'Fechar Foco 11';

  @override
  String get pfLabelFocus11ClosePrepare => 'Preparação para fechar o Foco 11';

  @override
  String get pfLabelFocus11Closed => 'Foco 11 fechado';

  @override
  String get pfLabelFocus11Open => 'Abrir Foco 11';

  @override
  String get pfLabelFocus11OpenPrepare => 'Preparação para abrir o Foco 11';

  @override
  String get pfLabelFocus11Ready => 'Foco 11 pronto';

  @override
  String get pfLabelFocus20CloseReady => 'Encerramento do Foco 20 pronto';

  @override
  String get pfLabelFocus20Enter => 'Entrar no Foco 20';

  @override
  String get pfLabelRelaxationShortOne => 'Relaxamento breve: um';

  @override
  String get pfLabelRelaxationShortTwo => 'Relaxamento breve: dois';

  @override
  String get pfLabelRelaxationShortThree => 'Relaxamento breve: três';

  @override
  String get pfLabelRelaxationShortFour => 'Relaxamento breve: quatro';

  @override
  String get pfLabelRelaxationShortFive => 'Relaxamento breve: cinco';

  @override
  String get pfLabelRelaxationShortSix => 'Relaxamento breve: seis';

  @override
  String get pfLabelRelaxationShortSeven => 'Relaxamento breve: sete';

  @override
  String get pfLabelRelaxationShortEight => 'Relaxamento breve: oito';

  @override
  String get pfLabelRelaxationShortNine => 'Relaxamento breve: nove';

  @override
  String get pfLabelRelaxationShortTen => 'Relaxamento breve: dez';

  @override
  String get pfLabelResonantTuningV3Begin =>
      'Início da sintonia ressonante (v3)';

  @override
  String get pfLabelResonantTuningV3Complete =>
      'Sintonia ressonante concluída (v3)';

  @override
  String get pfLabelSettlingAbdomenLowerBack => 'Relaxar o abdômen e a lombar';

  @override
  String get pfLabelSettlingBegin => 'Começar a relaxar';

  @override
  String get pfLabelSettlingChestBreathing => 'Relaxar o peito e respirar';

  @override
  String get pfLabelSettlingFace => 'Relaxar o rosto';

  @override
  String get pfLabelSettlingHands => 'Relaxar as mãos';

  @override
  String get pfLabelSettlingHipsThighs => 'Relaxar os quadris e as coxas';

  @override
  String get pfLabelSettlingJawNeck => 'Relaxar a mandíbula e o pescoço';

  @override
  String get pfLabelSettlingLowerLegsFeet => 'Relaxar as panturrilhas e os pés';

  @override
  String get pfLabelSettlingShoulders => 'Relaxar os ombros';

  @override
  String get pfLabelSettlingSupport => 'Sentir o apoio do corpo';

  @override
  String get pfLabelSettlingWholeBodyAwareness => 'Perceber o corpo inteiro';

  @override
  String get pfLabelTransmutationBoxBegin => 'Início da Caixa de transmutação';

  @override
  String get pfLabelTransmutationBoxComplete =>
      'Caixa de transmutação concluída';

  @override
  String get pfLabelTransmutationBoxPlace => 'Colocar na Caixa de transmutação';

  @override
  String get pfLabelWakingBegin => 'Início do retorno à vigília';

  @override
  String get pfLabelAccessClosePrepare => 'Preparação para fechar o acesso';

  @override
  String get pfLabelGuidedContinuation => 'Continuação guiada';

  @override
  String get pfLabelGuidedFirst => 'Primeira prática guiada';

  @override
  String get pfLabelGuidedHealingStart => 'Início da cura guiada';

  @override
  String get pfLabelGuidedHealing2 => 'Cura guiada: 2';

  @override
  String get pfLabelGuidedHealing3 => 'Cura guiada: 3';

  @override
  String get pfLabelGuidedHealing4 => 'Cura guiada: 4';

  @override
  String get pfLabelGuidedHealing5 => 'Cura guiada: 5';

  @override
  String get pfLabelGuidedHealing6 => 'Cura guiada: 6';

  @override
  String get pfLabelGuidedProtectionStart => 'Início da proteção guiada';

  @override
  String get pfLabelGuidedProtection2 => 'Proteção guiada: 2';

  @override
  String get pfLabelGuidedProtection3 => 'Proteção guiada: 3';

  @override
  String get pfLabelGuidedProtection4 => 'Proteção guiada: 4';

  @override
  String get pfLabelGuidedSecond => 'Segunda prática guiada';

  @override
  String get pfLabelGuidedWithdrawal => 'Retirada guiada';

  @override
  String get pfLabelWakingAlert => 'Retorno ao estado de alerta';

  @override
  String get pfLabelWakingCountToOne => 'Contagem até um';

  @override
  String get pfLabelWakingDescent => 'Descida para voltar à vigília';

  @override
  String get pfLabelWakingTen => 'Dez: retorno à vigília';

  @override
  String get ofbedChoose => 'Escolher uma base oficial de Foco';

  @override
  String ofbedChooseLevel(int level) {
    return 'Escolher a base oficial de Foco $level';
  }

  @override
  String get ofbedTitle => 'Bases oficiais de Foco';

  @override
  String get ofbedHelp =>
      'Bases estéreo sem narração. Você pode repeti-las em sessões mais longas. O download fica na biblioteca e funciona sem internet. Você também pode importar seu próprio áudio.';

  @override
  String get ofbedGone =>
      'Esta base não está mais na biblioteca. Abra o seletor novamente para baixá-la.';

  @override
  String get ofbedSavedRead =>
      'Não foi possível ler a base de Foco salva na biblioteca.';

  @override
  String get ofbedCanceled => 'Download cancelado. Você pode tentar novamente.';

  @override
  String get ofbedDownloadFailed =>
      'Não foi possível baixar a base de Foco. Verifique a conexão e o espaço livre e tente novamente.';

  @override
  String get ofbedDownloading => 'Baixando a base de Foco';

  @override
  String get ofbedVerifying => 'Verificando e salvando…';

  @override
  String get ofbedCancel => 'Cancelar download';

  @override
  String get ofbedListError =>
      'Não foi possível verificar se há bases de Foco baixadas na biblioteca.';

  @override
  String get ofbedChecking => 'Procurando bases de Foco salvas na biblioteca';

  @override
  String ofbedSaved(int duration) {
    return '$duration min · Salva na biblioteca · funciona sem internet';
  }

  @override
  String ofbedSize(int duration, String size) {
    return '$duration min · $size MB';
  }

  @override
  String get ofbedUnavailable => 'Indisponível como base';

  @override
  String get ofbedUseSaved => 'Usar a base salva';

  @override
  String get ofbedDownload => 'Baixar a base';

  @override
  String get ofbedConflictNarration =>
      'Esta gravação da biblioteca está marcada como narração e não pode ser usada como base de Foco.';

  @override
  String get ofbedConflictAffirmation =>
      'Esta gravação da biblioteca está marcada como afirmação e não pode ser usada como base de Foco.';

  @override
  String get ofbedConflictComplete =>
      'Este áudio da biblioteca está marcado como gravação completa e não pode ser usado como base de Foco.';

  @override
  String get ofbedConflictOther =>
      'Esta gravação da biblioteca não pode ser usada como base de Foco.';

  @override
  String get ofbedChanged =>
      'A cópia da biblioteca foi alterada. Remova-a da biblioteca antes de baixar novamente.';

  @override
  String get ofbedBadDuration =>
      'Este dispositivo não conseguiu verificar a duração da base de Foco.';

  @override
  String get ofbedWrongInstall =>
      'A base instalada não corresponde à versão oficial.';

  @override
  String get ofbedBadPin =>
      'A referência ao arquivo oficial do OCF não é válida.';

  @override
  String get ofbedBadSize =>
      'O tamanho do áudio não correspondeu ao da versão publicada.';

  @override
  String get ofbedExceededSize =>
      'O áudio ultrapassou o tamanho da versão publicada.';

  @override
  String get ofbedBadDigest =>
      'A soma de verificação do download não correspondeu. Nada foi instalado.';

  @override
  String get segName => 'Bloco de montagem';

  @override
  String segDefaultBlockName(int number) {
    return 'Bloco $number';
  }

  @override
  String get segBlockName => 'Nome do bloco';

  @override
  String get segBed => 'Base sonora';

  @override
  String get segNone => 'Nenhuma';

  @override
  String get segMissing => 'Áudio ausente';

  @override
  String get segBedStart => 'Ponto inicial na base (segundos ou mm:ss)';

  @override
  String get segCompactTime =>
      'O tempo é contado a partir do início do áudio compacto incluído.';

  @override
  String get segBedExample =>
      'Por exemplo, 5:00 pula os primeiros cinco minutos.';

  @override
  String get segLoop => 'Repetir a base se terminar antes';

  @override
  String get segLoopHelp =>
      'O ponto inicial só vale ao entrar no bloco. Cada repetição recomeça no início do áudio original.';

  @override
  String get segBedVolume => 'Volume da base';

  @override
  String get segFocusLevel => 'Nível de Foco (opcional)';

  @override
  String get segUnspecified => 'Não especificado';

  @override
  String segFocus(int number) {
    return 'Foco $number';
  }

  @override
  String get segSleepFocus => 'Foco 20 (sono)';

  @override
  String get segSweep => 'Varredura estéreo para o próximo bloco';

  @override
  String get segSweepHelp =>
      'Entre dois níveis de Foco diferentes: 10, 11, 12, 15 ou 21. A varredura começa 30 segundos antes da transição e desaparece ao longo dos primeiros 4 segundos do próximo bloco. Isso é separado da transição entre as faixas de fundo.';

  @override
  String get segExit => 'Sinal de saída';

  @override
  String get segExitHelp =>
      'Reproduz o tom C1 de despertar perto do fim deste bloco. O próximo bloco ainda será reproduzido.';

  @override
  String get segExitDuration => 'Duração do sinal de saída (segundos ou mm:ss)';

  @override
  String get segExitExample => 'Por exemplo, 30 ou 1:00.';

  @override
  String segVoice(int number) {
    return 'Trecho de voz $number';
  }

  @override
  String get segVoiceStart => 'Início da voz (segundos ou mm:ss)';

  @override
  String segVoiceVolume(int number) {
    return 'Volume do trecho de voz $number';
  }

  @override
  String segRemoveVoice(int number) {
    return 'Remover o trecho de voz $number';
  }

  @override
  String get segAddVoice => 'Adicionar trecho de voz';

  @override
  String get segFit => 'Ajustar a duração à voz';

  @override
  String get segFitHelp =>
      'Usa o fim do último trecho de voz mais o tempo extra que você escolher.';

  @override
  String get segTail => 'Tempo após a última voz (segundos ou mm:ss)';

  @override
  String get segLength => 'Duração do bloco (segundos ou mm:ss)';

  @override
  String get segKeepOrder => 'Salvar bloco e adicionar à ordem de reprodução';

  @override
  String get segKeepOnly => 'Salvar apenas nos blocos de montagem';

  @override
  String get segSave => 'Salvar bloco';

  @override
  String segPercent(String label, int number) {
    return '$label: $number%';
  }

  @override
  String get segNeedVoice =>
      'Escolha um arquivo de áudio para cada trecho de voz.';

  @override
  String get segTimeInvalid =>
      'Use segundos ou minutos:segundos, por exemplo, 5:00.';

  @override
  String get segItemsInvalid =>
      'Esta linha do tempo tem itens demais ou é inválida.';

  @override
  String get segSweepInvalid =>
      'Escolha Foco 10, 11, 12, 15 ou 21 para a varredura estéreo deste bloco.';

  @override
  String segSweepNextInvalid(String block) {
    return 'Para a varredura estéreo depois de “$block”, escolha um nível de Foco diferente para o próximo bloco: 10, 11, 12, 15 ou 21.';
  }

  @override
  String get segSweepOrExit =>
      'Escolha um sinal de saída ou uma varredura estéreo no fim deste bloco, não ambos.';

  @override
  String segMissingBed(String title) {
    return 'Restaure a base que falta em “$title”.';
  }

  @override
  String segBadBedRange(String title) {
    return 'O início ou o intervalo da base não está disponível em “$title”.';
  }

  @override
  String segMissingVoice(String title) {
    return 'Restaure o trecho de voz que falta em “$title”.';
  }

  @override
  String segCompactShort(String title) {
    return '“$title” precisa de mais áudio do que esta cópia compacta inclui. Escolha a base completa ou encurte o bloco.';
  }

  @override
  String get segSaveFailed => 'Não foi possível salvar este bloco.';

  @override
  String get clipCouldNotPlay =>
      'Não foi possível reproduzir a partir deste ponto.';

  @override
  String get clipInvalidRange =>
      'Escolha o início e o fim dentro do áudio original. O fim deve vir depois do início.';

  @override
  String get clipNameLimit => 'Digite um nome de até 120 caracteres.';

  @override
  String get clipSaving => 'Salvando trecho…';

  @override
  String get clipExporting => 'Exportando trecho…';

  @override
  String get clipWav => 'Áudio WAV';

  @override
  String get clipCanceled => 'Exportação cancelada.';

  @override
  String get clipFileExists =>
      'Já existe um arquivo com esse nome. Escolha outro.';

  @override
  String get clipSaved => 'Trecho WAV salvo.';

  @override
  String get clipSaveFailed => 'Não foi possível salvar o trecho.';

  @override
  String get clipPrepareFailed =>
      'Não foi possível preparar o trecho. Verifique o espaço disponível.';

  @override
  String clipPosition(String time) {
    return 'Posição de reprodução: $time s';
  }

  @override
  String get clipPlot => 'Gráfico de áudio';

  @override
  String get clipPlotHelp =>
      'Use o seletor de intervalo ou Tempos exatos para ajustar o corte.';

  @override
  String clipViewRange(String start, String end, String view) {
    return '$start–$end s · $view';
  }

  @override
  String get clipUnavailable => 'Visualização do áudio indisponível';

  @override
  String get clipReading => 'Carregando a visualização do áudio…';

  @override
  String get clipSpectrumDetail => 'Espectrograma (0–12 kHz)';

  @override
  String get clipStereoWave => 'Forma de onda estéreo';

  @override
  String clipSeconds(String time) {
    return '$time segundos';
  }

  @override
  String clipMarks(String start, String end) {
    return 'Início $start s · Fim $end s';
  }

  @override
  String get clipInvalidPreview =>
      'Escolha um início e um fim válidos para pré-escutar.';

  @override
  String get clipPause => 'Pausar';

  @override
  String get clipFromPlayhead => 'Reproduzir a partir do cursor';

  @override
  String get clipPreview => 'Pré-escutar a seleção';

  @override
  String get clipZoomIn => 'Ampliar em torno do cursor';

  @override
  String get clipZoomOut => 'Reduzir em torno do cursor';

  @override
  String get clipTools => 'Mais ferramentas da linha do tempo';

  @override
  String get clipEarlier => 'Ver trecho anterior';

  @override
  String get clipLater => 'Ver trecho seguinte';

  @override
  String get clipFit => 'Mostrar a faixa inteira';

  @override
  String get clipWaveform => 'Forma de onda';

  @override
  String get clipSpectrogram => 'Espectrograma';

  @override
  String get clipSetStart => 'Marcar o início no cursor';

  @override
  String get clipSetEnd => 'Marcar o fim no cursor';

  @override
  String get clipPrecise => 'Tempos exatos';

  @override
  String get clipHead => 'Posição do cursor';

  @override
  String get clipStart => 'Tempo de início';

  @override
  String get clipEnd => 'Tempo de fim';

  @override
  String get clipTimeExample =>
      'Use segundos ou minutos:segundos, por exemplo, 1:30.5.';

  @override
  String get clipDetails => 'Detalhes do trecho';

  @override
  String get clipExcerptName => 'Nome do trecho';

  @override
  String get clipRole => 'Usar o trecho como';

  @override
  String get clipBed => 'Base binaural ou sonora';

  @override
  String get clipSaveTrim => 'Salvar uma cópia recortada';

  @override
  String get clipSaveLibrary => 'Salvar trecho na biblioteca';

  @override
  String get clipExport => 'Exportar trecho WAV';

  @override
  String get clipTrim => 'Recortar uma cópia';

  @override
  String get clipCreate => 'Criar um trecho de áudio';

  @override
  String get settingsCopyPrivacyTitle => 'Armazenamento local e privacidade';

  @override
  String get settingsCopyPrivacy =>
      'Sem conta, análise de uso, anúncios ou envios automáticos. Gravações, arquivos importados e mixagens ficam neste dispositivo. Consultar ou baixar uma gravação pública do OCF só usa a rede quando você pede.';

  @override
  String get settingsCopyPortable =>
      'Exportar uma receita JSON compartilha as configurações e as referências de áudio. Exportar uma sessão em ZIP inclui a capa e apenas o áudio que você selecionar. Confira capas e anotações pessoais antes de compartilhar.';

  @override
  String get settingsCopyToneNotice =>
      'Ruído genérico e tons de teste sintéticos não são perfis OCF nem Farfield. As faixas oficiais baixadas são reproduzidas como gravações completas.';

  @override
  String get settingsCopyClosingDesktop =>
      'No computador, fechar a janela interrompe a reprodução e encerra o aplicativo.';

  @override
  String get settingsCopyCopyingAudio => 'Copiando áudio para este dispositivo';

  @override
  String get settingsCopyThemeLoadFailed =>
      'Não foi possível carregar o tema salvo.';

  @override
  String get settingsCopyThemeSaveFailed =>
      'Não foi possível salvar o tema. Tente novamente.';

  @override
  String get settingsCopyFormatTitle => 'Formato das gravações oficiais';

  @override
  String get settingsCopyPreferredFormat =>
      'Formato preferido para gravações oficiais';

  @override
  String get settingsCopyFormatReading =>
      'Carregando a preferência de formato…';

  @override
  String get settingsCopyFormatHelp =>
      'FLAC preserva a qualidade original e ocupa mais espaço. MP3 ocupa menos. Isso vale para Reproduzir e Salvar para uso offline nas gravações oficiais originais. Cópias existentes e pacotes de edições completas não mudam.';

  @override
  String get settingsCopyFormatLoadFailed =>
      'Não foi possível ler a preferência de formato de áudio.';

  @override
  String get settingsCopyFormatSaveFailed =>
      'Não foi possível salvar a preferência de formato de áudio. Tente novamente.';

  @override
  String get settingsCopyFormatRetry =>
      'Tentar carregar a preferência de formato novamente';

  @override
  String get settingsCopyPracticeTitle => 'Histórico de prática';

  @override
  String get settingsCopyPracticeCount => 'Contar reproduções completas';

  @override
  String get settingsCopyPracticeHelp =>
      'A contagem vem ativada em bibliotecas locais novas. As contagens ficam neste dispositivo, a menos que você exporte um backup. Termine uma gravação oficial original para contar uma reprodução daquela edição. Smart Play, parar antes do fim e pular trechos ainda não ouvidos não contam. Isso não altera quais funções você marcou como aprendidas.';

  @override
  String get settingsCopyPracticeClear =>
      'Limpar as contagens de reproduções completas';

  @override
  String get settingsCopyPracticeConfirm =>
      'Limpar as contagens de reproduções completas?';

  @override
  String get settingsCopyPracticeClearAction => 'Limpar contagens';

  @override
  String get settingsCopyPracticeClearHelp =>
      'Isso remove as contagens de reproduções deste dispositivo. As funções marcadas como aprendidas, os favoritos, o áudio e os backups exportados permanecem como estão.';

  @override
  String get settingsCopyPracticeLoadFailed =>
      'Não foi possível ler as configurações locais de prática.';

  @override
  String get settingsCopyPracticeSaveFailed =>
      'Não foi possível alterar as configurações locais de prática.';

  @override
  String get settingsCopyAbout => 'Sobre o OCF';

  @override
  String get settingsCopyBuildReading =>
      'Carregando as informações da compilação…';

  @override
  String settingsCopyBuildVersion(String value) {
    return 'Versão: $value';
  }

  @override
  String settingsCopyBuildNumber(String value) {
    return 'Número da compilação: $value';
  }

  @override
  String settingsCopyBuildDate(String value) {
    return 'Data da compilação (UTC): $value';
  }

  @override
  String get settingsCopyBuildMissing => 'Não registrado';

  @override
  String get settingsCopyChangelog => 'Histórico de alterações do aplicativo';

  @override
  String get settingsCopyBuildCopied => 'Detalhes da compilação copiados.';

  @override
  String get settingsCopyBuildCopy => 'Copiar detalhes da compilação';

  @override
  String get settingsCopyAndroidPrivacy =>
      'Política de privacidade do aplicativo para Android';

  @override
  String get settingsCopySource => 'Código-fonte e como contribuir';

  @override
  String get settingsCopyDiscord => 'Discord da comunidade OCF';

  @override
  String get playerOpen => 'Abrir Em reprodução';

  @override
  String playerOpenNamed(String title) {
    return 'Abrir Em reprodução: $title';
  }

  @override
  String get playerResume => 'Retomar';

  @override
  String playerRemaining(String time) {
    return 'Restam $time';
  }

  @override
  String playerCover(String title) {
    return 'Capa de $title';
  }

  @override
  String playerElapsed(String time) {
    return 'Decorrido: $time';
  }

  @override
  String playerTimer(String time) {
    return 'Temporizador de sono: $time';
  }

  @override
  String playerLimit(String time) {
    return 'Limite total de tempo: $time';
  }

  @override
  String get playerVolume => 'Volume';

  @override
  String get playerMuted => 'Volume: mudo (0%)';

  @override
  String playerLevel(String percent) {
    return 'Volume: $percent';
  }

  @override
  String get playerVolumeHelp =>
      'Altera apenas o áudio do OCF. Use os controles do dispositivo para o volume do sistema.';

  @override
  String get playerTimerHelp =>
      'A contagem só avança enquanto o áudio está tocando. Ao pausar a reprodução, o temporizador também pausa.';

  @override
  String get playerRestart => 'Parar e preparar uma nova sessão';

  @override
  String get playerDetails => 'Detalhes da sessão';

  @override
  String get playerPosition => 'Posição de reprodução';

  @override
  String playerPositionValue(String current, String total) {
    return '$current de $total';
  }

  @override
  String playerElapsedTime(String time) {
    return 'Tempo decorrido: $time';
  }

  @override
  String playerTotalTime(String time) {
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
      one: '$count hora',
    );
    return '$_temp0';
  }

  @override
  String playerMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos',
      one: '$count minuto',
    );
    return '$_temp0';
  }

  @override
  String playerSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count segundos',
      one: '$count segundo',
      zero: '$count segundos',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int count) {
    return '$count por cento';
  }

  @override
  String get playerLocal => 'Áudio local';

  @override
  String get playerTimeline => 'Linha do tempo personalizada';

  @override
  String get playerSavedMix => 'Mixagem personalizada salva';

  @override
  String get playerOriginal => 'Gravação original';

  @override
  String playerBasedOn(String origin) {
    return 'Personalizado · baseado em $origin';
  }

  @override
  String get playerSeekFailed =>
      'Não foi possível mudar a posição. A reprodução continua no mesmo ponto.';

  @override
  String get workingBedSwapAction =>
      'Substituir o fundo em toda a linha do tempo de trabalho';

  @override
  String get workingTimelineSeparate =>
      'A linha do tempo de trabalho é um rascunho separado, mesmo depois que você exclui uma sessão nomeada. Estas alterações não modificam sessões nomeadas.';

  @override
  String get workingBedSwapSaved =>
      'Linha do tempo de trabalho atualizada. A gravação original continua na Biblioteca.';

  @override
  String get workingTimelineChanged =>
      'A linha do tempo de trabalho mudou. Abra-a novamente e revise o rascunho atual.';

  @override
  String get workingTimelineReset => 'Redefinir linha do tempo de trabalho';

  @override
  String get workingTimelineResetHelp =>
      'Limpar o rascunho de trabalho atual, incluindo alterações não salvas e a capa? As sessões nomeadas, os blocos salvos e as gravações da Biblioteca serão mantidos.';

  @override
  String get workingTimelineResetApply => 'Redefinir rascunho';

  @override
  String get workingTimelineResetDone =>
      'Linha do tempo de trabalho redefinida. As sessões e gravações salvas foram mantidas.';

  @override
  String get workingTimelineResetFailed =>
      'Não foi possível redefinir a linha do tempo de trabalho. Seu rascunho foi mantido.';

  @override
  String get backupCategoryReminders => 'Lembretes e som para dormir';

  @override
  String get reminderBackupPending =>
      'O backup incluía lembretes. Confira-os antes que possam enviar notificações.';

  @override
  String get reminderBackupReview => 'Revisar lembretes importados';

  @override
  String get reminderBackupReviewHelp =>
      'Os lembretes do backup mantêm suas configurações e o estado ligado ou desligado. Os outros não mudam. Lembretes recorrentes seguem o relógio local do novo dispositivo; os de uma só vez mantêm o instante original e aparecem no horário local.';

  @override
  String get reminderBackupEnabled => 'Ligado';

  @override
  String get reminderBackupDisabled => 'Desligado';

  @override
  String get reminderBackupExpired => 'Expirado. Não será agendado.';

  @override
  String reminderBackupScheduledAt(String dateTime) {
    return 'Ligado: $dateTime';
  }

  @override
  String get reminderBackupSoundIncluded =>
      'Inclui seu som personalizado para dormir.';

  @override
  String get reminderBackupApply => 'Restaurar estes lembretes';

  @override
  String get reminderBackupDiscard => 'Descartar a configuração importada';

  @override
  String get reminderBackupDiscardHelp =>
      'Descartar esta configuração pendente? Seus lembretes atuais e o backup original não mudarão.';

  @override
  String get reminderBackupApplied => 'Lembretes restaurados.';

  @override
  String get reminderBackupFailed =>
      'Não foi possível restaurar esta configuração de lembretes. Você pode revisá-la e tentar novamente.';

  @override
  String get audioReplaceAll => 'Substituir em todos os usos';

  @override
  String audioReplaceFor(String title) {
    return 'Escolha o áudio para substituir “$title”. Confira onde ele será trocado antes de continuar.';
  }

  @override
  String get audioReplaceChoose => 'Escolher áudio substituto';

  @override
  String get audioReplaceNoCandidates =>
      'Ainda não há uma gravação compatível na Biblioteca. Adicione uma primeiro.';

  @override
  String get audioReplaceReviewAgain =>
      'Não foi possível concluir a substituição. Escolha a gravação novamente para conferir os usos atuais.';

  @override
  String audioReplaceWorkingCount(int count) {
    return 'Blocos da linha do tempo atual: $count';
  }

  @override
  String audioReplacePresetCount(int count) {
    return 'Blocos reutilizáveis: $count';
  }

  @override
  String audioReplaceIncomplete(int count) {
    return 'Usos que não podem ser substituídos com segurança: $count. A gravação original ficará na Biblioteca.';
  }

  @override
  String get audioReplaceAndDelete => 'Substituir e excluir o original';

  @override
  String get audioReplaceEditable => 'Substituir os usos editáveis';

  @override
  String get audioReplaceDeleted =>
      'Áudio substituído. A gravação original foi excluída.';

  @override
  String get audioReplaceKept =>
      'O áudio foi substituído onde foi possível. A gravação original continua na Biblioteca.';

  @override
  String get smartDefaultTitle => 'Padrão do Smart Play';

  @override
  String get smartDefaultHelp =>
      'Abra as configurações de Smart Play de uma gravação e selecione Usar como padrão do app. Outras sessões compatíveis começarão com as mesmas opções quando disponíveis. As escolhas salvas para cada sessão têm prioridade. Isso não altera o botão Reproduzir original nem baixa áudio.';

  @override
  String get smartDefaultNone => 'Nenhuma opção foi salva para todo o app.';

  @override
  String get smartDefaultClear => 'Limpar o padrão do app';

  @override
  String get smartDefaultCleared =>
      'Padrão do app removido. As escolhas de cada sessão não foram alteradas.';

  @override
  String get smartDefaultUse => 'Usar como padrão do app';

  @override
  String get smartDefaultSaved => 'Padrão do app salvo. Nada foi baixado.';

  @override
  String get smartDefaultApplied => 'Usando o padrão do app quando disponível.';

  @override
  String get smartDefaultLoadFailed =>
      'Não foi possível ler o padrão do Smart Play.';

  @override
  String get smartDefaultSaveFailed =>
      'Não foi possível salvar a opção de Smart Play. Tente novamente.';

  @override
  String get smartSessionOverrideHelp =>
      'Esta sessão tem suas próprias opções salvas.';

  @override
  String get smartSessionUseDefault => 'Remover as escolhas desta sessão';

  @override
  String get smartSessionReset =>
      'As escolhas desta sessão foram removidas. O padrão do app se aplica quando disponível.';

  @override
  String get smartSessionRememberOriginal =>
      'Lembrar Original para esta sessão';

  @override
  String get smartSessionOriginalSaved =>
      'Original salvo para esta sessão. O padrão do app não foi alterado.';

  @override
  String get clOpenError =>
      'Não foi possível abrir o histórico de alterações. Tente de novo';

  @override
  String get clOpening => 'Abrindo o histórico de alterações';

  @override
  String get clInstalled => 'Versão instalada';

  @override
  String clInstalledVersion(String version) {
    return 'Versão instalada: $version';
  }

  @override
  String get clNoInstalledNotes =>
      'Não há notas incluídas para esta versão instalada.';

  @override
  String get clNoNotes => 'Não há notas de versão incluídas.';

  @override
  String get clLatest => 'Versão incluída mais recente';

  @override
  String get clOlder => 'Versões anteriores';

  @override
  String get clEnglishNotes => 'As notas de versão estão em inglês.';

  @override
  String get privacyOpenError =>
      'Não foi possível abrir a política. Tente de novo';

  @override
  String get privacyOpening => 'Abrindo a política de privacidade';

  @override
  String privacyWebsite(String url) {
    return 'Site: $url';
  }

  @override
  String get privacyEnglishPolicy => 'A política incluída está em inglês.';

  @override
  String get morningCuePickerTitle => 'Escolha um comando do guia';

  @override
  String get morningCuePickerHistorical => 'Human Plus original';

  @override
  String get morningCuePickerSearch => 'Buscar comandos';

  @override
  String get morningCuePickerLoadError =>
      'Não foi possível abrir o catálogo de comandos. Os comandos existentes não foram alterados.';

  @override
  String get morningCuePickerLoading => 'Carregando comandos do guia';

  @override
  String get morningCuePickerEmpty => 'Nenhum comando encontrado.';

  @override
  String get morningCuePickerAlreadyAdded => 'Já adicionado';

  @override
  String get prFavoriteFailed => 'Não foi possível alterar o favorito.';

  @override
  String get prDeleteConfirm => 'Excluir esta afirmação?';

  @override
  String get prDeleteBody =>
      'A afirmação pessoal e a marca de favorito serão removidas deste dispositivo. As cópias de segurança não serão alteradas.';

  @override
  String get prCancel => 'Cancelar';

  @override
  String get prDelete => 'Excluir afirmação';

  @override
  String get prDeleted => 'Afirmação excluída.';

  @override
  String get prDeleteFailed =>
      'Não foi possível excluir a afirmação. Confira os itens salvos antes de tentar novamente.';

  @override
  String get prSavedItemsError =>
      'Não foi possível abrir os itens salvos. Nenhuma alteração foi feita.';

  @override
  String get prOfflineCatalogError =>
      'Não foi possível abrir a biblioteca pública de afirmações offline.';

  @override
  String get prRetry => 'Tentar novamente';

  @override
  String get prLoading => 'Carregando itens de prática';

  @override
  String get prEditOrCopy =>
      'Edite suas afirmações pessoais ou faça uma cópia de uma afirmação publicada.';

  @override
  String get prAdd => 'Adicionar afirmação';

  @override
  String get prRecord => 'Gravar uma faixa de afirmações';

  @override
  String get prSearch => 'Buscar afirmações';

  @override
  String get prBrowse => 'Explorar';

  @override
  String get prFavorites => 'Favoritas';

  @override
  String get prPersonal => 'Minhas afirmações';

  @override
  String get prCategory => 'Categoria';

  @override
  String get prAllCategories => 'Todas as categorias';

  @override
  String get prSort => 'Ordenar por';

  @override
  String get prRecommended => 'Recomendado';

  @override
  String get prAscending => 'A–Z';

  @override
  String get prDescending => 'Z–A';

  @override
  String get prNoMatch => 'Nenhuma afirmação encontrada.';

  @override
  String get prNoFavorites => 'Não há favoritas para mostrar.';

  @override
  String get prNoPersonal => 'Você ainda não tem afirmações pessoais.';

  @override
  String get prNoAffirmations => 'Não há afirmações disponíveis.';

  @override
  String get prFavoriteSuffix => ' · Favorita';

  @override
  String get prPersonalOptions => 'Opções da afirmação pessoal';

  @override
  String get prOptions => 'Opções da afirmação';

  @override
  String get prEdit => 'Editar afirmação';

  @override
  String get prCopy => 'Criar uma cópia pessoal';

  @override
  String get prUnfavorite => 'Remover dos favoritos';

  @override
  String get prFavorite => 'Adicionar aos favoritos';

  @override
  String get prRecordThis => 'Gravar esta afirmação';

  @override
  String get prCueMissing => 'Texto do comando indisponível';

  @override
  String get prOcfFunction => 'Função OCF';

  @override
  String get prHistorical => 'Human Plus histórico';

  @override
  String get prCustomCue => 'Comando personalizado';

  @override
  String get prRoutineIntro =>
      'Seus comandos matinais, na ordem em que você os salvou.';

  @override
  String get prEditMorning => 'Editar rotina da manhã';

  @override
  String get prEmptyMorningImport =>
      'Ainda não há uma rotina. Importe um backup do site com sua rotina de Minha manhã.';

  @override
  String get prEmptyMorningEdit =>
      'Ainda não há uma rotina. Edite para adicionar um comando pessoal ou importe um backup do site.';

  @override
  String get prMorningAffirmations => 'Afirmações da manhã';

  @override
  String get prFavoriteToAdd =>
      'Marque uma frase como favorita em Afirmações para vê-la aqui.';

  @override
  String get prEditToAdd =>
      'Use Editar rotina da manhã para escolher as frases que você quer ver aqui.';

  @override
  String get prOpenAffirmations => 'Abrir Afirmações';

  @override
  String get prBack => 'Voltar à página anterior';

  @override
  String get prAdded => 'Afirmação adicionada.';

  @override
  String get prUpdated => 'Afirmação atualizada.';

  @override
  String get prEnterAffirmation => 'Digite sua afirmação.';

  @override
  String get prLength => 'Use até 500 caracteres.';

  @override
  String get prSaveFailed =>
      'Não foi possível salvar. Seu rascunho continua aqui.';

  @override
  String get prNew => 'Nova afirmação';

  @override
  String get prPrivateWording =>
      'Suas palavras ficam neste dispositivo, a menos que você exporte um backup.';

  @override
  String get prYourAffirmation => 'Sua afirmação';

  @override
  String get prAffirmationCategory => 'Categoria da afirmação';

  @override
  String get prSaving => 'Salvando…';

  @override
  String get prSave => 'Salvar afirmação';

  @override
  String get mrAddCue => 'Adicionar comando pessoal';

  @override
  String get mrEditCue => 'Editar comando pessoal';

  @override
  String get mrCueText => 'Texto do comando';

  @override
  String get mrKeepCue => 'Manter comando';

  @override
  String get mrSaveError =>
      'Não foi possível salvar. Suas alterações continuam aqui.';

  @override
  String get mrChooseCue => 'Escolher um comando do guia';

  @override
  String get mrSave => 'Salvar rotina';

  @override
  String get mrReorderHelp =>
      'Reordene ou remova qualquer comando. O texto oficial não muda; os comandos pessoais podem ser editados. Nenhuma mudança é aplicada até você salvar.';

  @override
  String get mrEditShort => 'Editar comando';

  @override
  String get mrRemove => 'Remover da rotina';

  @override
  String get mrAffirmationHelp =>
      'Escolha e ordene as frases que você quer ler aqui. Remover uma frase de Minha manhã não a exclui de Afirmações.';

  @override
  String get mrAddAffirmations => 'Adicionar afirmações';

  @override
  String get mrUnavailable => 'Afirmação indisponível';

  @override
  String get mrChooseAffirmations => 'Escolher afirmações';

  @override
  String get mrNoMore =>
      'Não há mais afirmações correspondentes para adicionar.';

  @override
  String prMissingFavorites(int count) {
    return 'Há favoritos salvos que não estão neste catálogo offline ($count). Suas referências continuam salvas.';
  }

  @override
  String mrOptionsFor(String wording) {
    return 'Opções para $wording';
  }

  @override
  String mrAffirmationOrdinal(int position) {
    return '$position. Afirmação';
  }

  @override
  String mrMoveUp(String wording) {
    return 'Mover para cima: $wording';
  }

  @override
  String mrMoveDown(String wording) {
    return 'Mover para baixo: $wording';
  }

  @override
  String mrAddSelected(int count) {
    return 'Adicionar seleção ($count)';
  }

  @override
  String get mpActionFailed =>
      'Não foi possível concluir a ação. Confira suas sessões salvas.';

  @override
  String get mpNoMoreSessions =>
      'Não há mais sessões salvas. Primeiro salve uma mixagem personalizada, uma linha do tempo ou uma faixa de afirmações gravada.';

  @override
  String get mpSessionAdded => 'Sessão adicionada a Minha manhã.';

  @override
  String get mpPlaySession => 'Reproduzir sessão';

  @override
  String get mpRemoved =>
      'Atalho removido. A sessão salva continua na sua biblioteca.';

  @override
  String get mpPinned => 'Sessões fixadas';

  @override
  String get mpHelp =>
      'Inicie qualquer sessão salva que você adicionou aqui. Nada é reproduzido automaticamente.';

  @override
  String get mpEmpty => 'Ainda não há sessões fixadas.';

  @override
  String get mpAddSession => 'Adicionar uma sessão salva';

  @override
  String get mpPinSession => 'Fixar uma sessão salva';

  @override
  String get mpSearchSession => 'Buscar sessões salvas';

  @override
  String get mpNoMatch => 'Nenhum resultado.';

  @override
  String get mpNarrow => 'Use a busca para restringir os resultados.';

  @override
  String get atFailed =>
      'Não foi possível terminar. Suas gravações e sessões salvas não foram alteradas.';

  @override
  String get atChooseVoiceAndBed =>
      'Escolha uma voz e um fundo sonoro disponível ou deixe a faixa sem fundo.';

  @override
  String get atHeading => 'Faixa de afirmações gravada';

  @override
  String get atBreadcrumb => 'Gravar uma faixa';

  @override
  String get atDescription =>
      'Grave suas próprias palavras ou escolha um trecho de voz que você já gravou. O fundo sonoro local ou binaural é opcional.';

  @override
  String get atTrackName => 'Nome da faixa';

  @override
  String get atRecordVoice => 'Gravar sua voz';

  @override
  String get atVoiceClip => 'Gravação de afirmações';

  @override
  String get atVoiceLevel => 'Nível da voz';

  @override
  String get atBackground => 'Fundo sonoro';

  @override
  String get atNoBackground => 'Sem fundo';

  @override
  String get atImport => 'Importar um fundo sonoro';

  @override
  String get atBackgroundLevel => 'Nível do fundo';

  @override
  String get atLoop =>
      'O fundo se repete se necessário e termina junto com a gravação.';

  @override
  String get atPin => 'Fixar esta faixa em Minha manhã ao salvar';

  @override
  String get atPreview => 'Ouvir uma prévia';

  @override
  String get atPinned => 'Faixa salva e fixada em Minha manhã.';

  @override
  String get atSaved => 'Faixa salva neste dispositivo.';

  @override
  String get atSave => 'Salvar faixa de afirmações';

  @override
  String get atWorking => 'Processando a faixa de afirmações';

  @override
  String mpRemoveNamed(String title) {
    return 'Remover $title de Minha manhã';
  }

  @override
  String get sharedVoiceLoadFailed =>
      'Could not check your saved takes. Try again.';

  @override
  String get sharedVoiceRecordFailed =>
      'Could not open the recorder. Your saved takes are unchanged.';

  @override
  String get sharedVoiceDone => 'Done for now';

  @override
  String get sharedVoiceRetry => 'Try again';

  @override
  String sharedVoiceProgress(int ready, int total) {
    return '$ready of $total shared takes ready';
  }

  @override
  String sharedVoiceRecordNext(String label) {
    return 'Record next: $label';
  }

  @override
  String get sharedVoiceComplete => 'All standard shared takes are ready.';

  @override
  String get sharedVoiceHowTo =>
      'Record these standard prompts once, then reuse them in Personal Functions. Do as many as you like and come back any time. Function-specific scripts stay in the builder.';

  @override
  String get sharedVoiceIndividual => 'See individual shared prompts';

  @override
  String get sharedVoiceAccepted => 'Accepted take ready';

  @override
  String get sharedVoiceMissing => 'Needs a take';

  @override
  String sharedVoicePromptNumber(int number) {
    return 'Shared prompt $number';
  }

  @override
  String get helpQuickPlaySourceTitle => 'Escolha o áudio e um som de fundo';

  @override
  String get helpQuickPlaySource =>
      'Abra Reproduzir → Reprodução rápida. Use Predefinições para uma base de Focus ou predefinição Farfield exata, Biblioteca para uma faixa salva ou Escolher arquivo no Android, Linux, Windows, macOS e iOS para reproduzir WAV, FLAC, MP3 ou M4A sem adicioná-lo à Biblioteca. A Reprodução rápida não cria uma sessão salva. Android e Linux também aceitam arquivos OGG compatíveis. M4A e OGG são decodificados localmente em arquivos WAV temporários; podem ocupar mais espaço.';

  @override
  String get helpQuickPlayOffline =>
      'Baixe a predefinição uma vez enquanto estiver conectado. As bases numeradas de Focus e suas variantes MSS ficam agrupadas. A predefinição salva e os áudios que já estão na Biblioteca funcionam offline.';

  @override
  String get helpQuickPlayBackground =>
      'Escolha ruído rosa, marrom ou branco, ruído rosa com varredura estéreo lenta, chuva ou ondas do mar. Apenas o ruído rosa com varredura se move suavemente da esquerda para a direita e volta em 20 segundos; o áudio principal mantém seu equilíbrio estéreo. Ajuste o volume do fundo ou escolha Remover áudio para ouvir apenas o seu áudio. As gravações de campo (chuva e oceano em estéreo, mar em mono) são opções distintas da chuva e das ondas sintetizadas. Veja os créditos CC0 e autores em Configurações → Licenças de código aberto.';

  @override
  String get helpQuickPlayTimerTitle => 'Escolha quando a reprodução termina';

  @override
  String get helpQuickPlayTimer =>
      'Desative Repetir áudio para reproduzir uma vez. Escolha Reproduzir por uma duração ou Parar em um horário. A duração conta o tempo de reprodução e pausa junto com o áudio. O horário de término não muda ao pausar. Os temporizadores podem ser definidos com até 24 horas de antecedência.';

  @override
  String get helpQuickPlayUntimed =>
      'Para repetir sem limite de tempo, ative Repetir áudio e escolha Até você parar. Use Parar em Em reprodução para encerrar.';

  @override
  String get helpQuickPlayScreenshot =>
      'Configuração instalada da Reprodução rápida com o arquivo de áudio selecionado, nível do áudio principal em 100%, ondas do mar e volume do som de fundo em 25%.';

  @override
  String get helpQuickCustomBackgroundScreenshot =>
      'Reprodução rápida com um arquivo de fundo personalizado externo, repetição do fundo ativada e níveis de áudio independentes.';

  @override
  String get quickPlay => 'Reprodução rápida';

  @override
  String get quickSaveFavorite => 'Salvar em Favoritas';

  @override
  String get quickFavoriteName => 'Nome da favorita';

  @override
  String get quickFavoriteTemporaryHelp =>
      'Escolher arquivo é temporário. Salvar uma favorita copia os arquivos selecionados para a Biblioteca somente após a confirmação.';

  @override
  String get quickFavoriteCopyFiles =>
      'Ao salvar esta favorita, os áudios externos selecionados são copiados para sua Biblioteca. Os arquivos originais não são alterados.';

  @override
  String get quickFavoriteSaving => 'Salvando favorita…';

  @override
  String get quickFavoriteSaved => 'Favorita de Reprodução rápida salva.';

  @override
  String get quickFavoriteMissing =>
      'Áudio indisponível. Restaure ou baixe o áudio original para usar esta favorita.';

  @override
  String get helpQuickFavoriteScreenshot =>
      'Caixa de diálogo para nomear a favorita de Reprodução rápida, com confirmação explícita de que os arquivos externos são copiados para a Biblioteca.';

  @override
  String get helpQuickPlayFavorites =>
      'Use Salvar em Favoritas na Reprodução rápida ou o coração em Em reprodução para manter o áudio principal, o fundo, os níveis, as opções de repetição e o temporizador. Os arquivos abertos diretamente são copiados para a Biblioteca somente ao salvá-los explicitamente. Abra Ouvir → Favoritas para revisar e iniciar uma configuração salva. O horário de término usa a próxima ocorrência desse horário. Configurações salvas e seus áudios disponíveis acompanham os backups de sessões salvas; a reprodução rápida comum continua temporária.';

  @override
  String get helpQuickIntervalReminder =>
      'Ative Lembrete periódico em um bloco com base sonora, bloco reutilizável ou ocorrência individual, etapa de Foco ou Reprodução rápida. Vem desativado. Escolha Gongo, Sino ou um som da Biblioteca ou arquivo de até 8 segundos, intervalo de 1–60 minutos e seu nível. A pausa para o relógio; mudar de posição não repete lembretes perdidos. Os lembretes não podem sobrepor a redução final, temporizador ou sons explícitos de transição ou despertar. Escolher arquivo adiciona este som à Biblioteca; as configurações salvas mantêm sua referência.';

  @override
  String get quickPlayHelp => 'Reproduza ou repita áudio sem criar uma sessão.';

  @override
  String get quickFocus => 'Focus ou predefinição';

  @override
  String get quickAudioFile => 'Arquivo de áudio';

  @override
  String get quickLibrary => 'Escolher da biblioteca';

  @override
  String get quickImport => 'Abrir um arquivo de áudio';

  @override
  String get quickImportFailed =>
      'Não foi possível abrir esse arquivo de áudio.';

  @override
  String get quickNoBackground => 'Sem som de fundo';

  @override
  String get quickPinkNoise => 'Ruído rosa';

  @override
  String get quickSweepingPinkNoise => 'Ruído rosa com varredura estéreo lenta';

  @override
  String get quickBrownNoise => 'Ruído marrom';

  @override
  String get quickWhiteNoise => 'Ruído branco';

  @override
  String get quickRainField => 'Chuva (gravação de campo, estéreo)';

  @override
  String get quickOceanField => 'Oceano (gravação de campo, estéreo)';

  @override
  String get quickSeaField => 'Mar (gravação de campo, mono)';

  @override
  String get quickRain => 'Chuva';

  @override
  String get quickOcean => 'Ondas do mar';

  @override
  String get quickLoop => 'Repetir áudio';

  @override
  String get quickBackground => 'Som de fundo';

  @override
  String get quickBackgroundVolume => 'Volume do som de fundo';

  @override
  String get quickCustomBackground => 'Áudio de fundo personalizado';

  @override
  String get quickBackgroundLibrary => 'Escolha um fundo da Biblioteca';

  @override
  String get quickOpenBackground => 'Abrir um arquivo de áudio de fundo';

  @override
  String get quickClearBackground => 'Limpar a seleção de fundo';

  @override
  String get quickLoopBackground => 'Repetir áudio de fundo';

  @override
  String get quickLoopBackgroundHelp =>
      'Quando desativado, o fundo toca uma vez e o áudio principal continua sozinho.';

  @override
  String get quickChooseBackground =>
      'Escolha primeiro um arquivo de áudio de fundo personalizado.';

  @override
  String get quickBackgroundOpenFailed =>
      'Não foi possível abrir esse arquivo de áudio de fundo.';

  @override
  String get quickBackgroundUnavailable =>
      'O áudio de fundo selecionado não está disponível. Escolha-o novamente.';

  @override
  String get helpQuickCustomBackground =>
      'Em Som de fundo, use Predefinições para sons incluídos, Biblioteca para uma faixa salva ou Escolher arquivo para abrir um WAV, FLAC, MP3 ou M4A pelo seletor do sistema. É uma camada de áudio estéreo separada, não uma substituição da base de Focus. Repetir áudio de fundo fica ativado por padrão; desative para que o fundo termine enquanto o áudio principal continua. Limpe a seleção ou escolha outro arquivo antes de começar. Os arquivos abertos diretamente são usados temporariamente, a menos que você salve uma favorita explicitamente. Os níveis do áudio principal e do fundo continuam ajustáveis separadamente. O nome do fundo personalizado aparece apenas no reprodutor do app; os controles e as notificações de reprodução do sistema mostram o rótulo genérico do fundo. Android e Linux também aceitam arquivos OGG compatíveis. M4A e OGG são decodificados localmente em arquivos WAV temporários; podem ocupar mais espaço.';

  @override
  String get quickRealtimeBed => 'Gerar ao vivo';

  @override
  String get helpQuickRealtimeBed =>
      'Gerar ao vivo reproduz uma predefinição neste dispositivo sem baixar arquivos. Os favoritos guardam a predefinição. A reprodução continua até o fim do temporizador ou até você pará-la.';

  @override
  String get quickFocusBedVolume => 'Nível da base de Focus';

  @override
  String get quickSourceVolume => 'Nível do áudio principal';

  @override
  String get helpQuickPlayLevels =>
      'Ajuste o nível da base de Focus (ou do áudio principal) independentemente do som de fundo, de 0% a 100%. Com um som de fundo selecionado, os dois níveis continuam disponíveis em Em reprodução. O áudio principal começa em 100% a cada nova configuração de Reprodução rápida. Volume controla toda a mixagem; reduzir o áudio principal mantém seu equilíbrio estéreo e não aumenta o fundo. A reprodução rápida comum não salva uma sessão nem inclui estes níveis temporários nos backups, a menos que você salve uma favorita explicitamente. Remova o som de fundo para reproduzir seu áudio principal no nível integral habitual.';

  @override
  String get quickDuration => 'Reproduzir por um período';

  @override
  String get quickUntilStopped => 'Até você parar';

  @override
  String get quickEndAt => 'Parar em um horário';

  @override
  String get quickPickTime => 'Escolher o horário de término';

  @override
  String get quickHours => 'Horas';

  @override
  String get quickMinutes => 'Minutos';

  @override
  String get quickChooseSource =>
      'Primeiro escolha uma base de Focus ou um arquivo de áudio.';

  @override
  String get quickInvalidDuration =>
      'Informe uma duração de 1 minuto a 24 horas.';

  @override
  String get quickInvalidEnd =>
      'Escolha um horário de término válido nas próximas 24 horas.';

  @override
  String get quickStart => 'Iniciar reprodução';

  @override
  String get quickStartFailed =>
      'Não foi possível iniciar a reprodução rápida. Confira o áudio e tente novamente.';

  @override
  String quickEndsAt(String time) {
    return 'Termina às $time';
  }

  @override
  String get quickWallTimerHelp => 'O horário de término não muda ao pausar.';

  @override
  String get quickPresetPicker =>
      'Escolher uma base de Focus ou uma predefinição Farfield';

  @override
  String get quickPresetSearch => 'Buscar Focus e Farfield';

  @override
  String quickPresetDownloading(String name, int current, int total) {
    return 'Baixando $name ($current de $total)';
  }

  @override
  String quickPresetVerifying(String name, int current, int total) {
    return 'Verificando $name ($current de $total)…';
  }

  @override
  String get quickPresetDownloadMissing => 'Baixar predefinições que faltam';

  @override
  String quickPresetBatchConfirm(int count, String size) {
    return 'Baixar $count predefinições que faltam? Restam cerca de $size para transferir. As predefinições já salvas serão ignoradas.';
  }

  @override
  String quickPresetBatchSaved(int count) {
    return '$count predefinições salvas para usar offline.';
  }

  @override
  String quickPresetSaved(String name) {
    return 'Salvo para usar offline: $name';
  }

  @override
  String quickPresetQueued(String name) {
    return 'Na fila: $name';
  }

  @override
  String get quickPresetPaused =>
      'Download pausado. Inicie-o novamente para baixar os dados restantes.';

  @override
  String get quickPresetForegroundOnly =>
      'Downloads em segundo plano não estão disponíveis no Android agora. Mantenha o OCF aberto para continuar.';

  @override
  String get helpQuickPlayDownloads =>
      'Use Baixar predefinições que faltam para ver quantos dados ainda serão transferidos. Durante o download, você pode continuar explorando, reproduzir uma predefinição salva ou sair do seletor. Um aviso breve aparece quando o download termina. No Android, confira a notificação de download, se disponível. Se houver uma interrupção, selecione a predefinição ou Baixar predefinições que faltam novamente para reaproveitar arquivos salvos e downloads parciais.';

  @override
  String get quickPresetStorageBusy =>
      'Aguarde o fim da limpeza do armazenamento e tente novamente.';

  @override
  String get officialSaveQueued => 'Na fila para uso offline';

  @override
  String officialSaveWaiting(int count) {
    return 'Na fila: $count';
  }

  @override
  String get officialSaveQueuedCopy =>
      'Este download ficará na fila. Quando terminar, escolha Copiar para uma pasta novamente.';

  @override
  String get officialSavePause => 'Pausar download';

  @override
  String get officialSavePaused =>
      'Download pausado. Selecione Manter offline novamente para retomá-lo.';

  @override
  String get officialSaveBackgroundPaused =>
      'O Android pausou o download em segundo plano. Selecione Manter offline novamente para retomá-lo.';

  @override
  String smartDownloadAudio(String name) {
    return 'Baixando $name…';
  }

  @override
  String get pfBlockOpener => 'Abertura';

  @override
  String get pfBlockSettleIn => 'Acomode-se';

  @override
  String get pfBlockTransmutationBox => 'Caixa de transmutação';

  @override
  String get pfBlockRelaxation => 'Relaxamento';

  @override
  String get pfBlockFocusTen => 'Foco 10';

  @override
  String get pfBlockResonantTuning => 'Sintonia ressonante';

  @override
  String get pfBlockGuidedPractice => 'Prática guiada';

  @override
  String get pfBlockOpenFocusEleven => 'Abrir Foco 11';

  @override
  String get pfBlockFunctionPractice => 'Foco 11: prática da função';

  @override
  String get pfBlockReturnToFocusTen => 'Voltar ao Foco 10';

  @override
  String get pfBlockFocusTenRest => 'Descanso no Foco 10';

  @override
  String get pfBlockEnterFocusTwenty => 'Entrar no Foco 20';

  @override
  String get pfBlockQuietRepetitions => 'Foco 20: repetições suaves';

  @override
  String get pfBlockLeaveFocusTwenty => 'Sair do Foco 20';

  @override
  String get pfBlockWakingReturn => 'Retorno ao despertar';

  @override
  String get pfBlockCloser => 'Encerramento';

  @override
  String get pfBlockFinish => 'Finalizar';

  @override
  String get pfBlockPremixedPreparation => 'Preparação pré-mixada';

  @override
  String get labsOpenEyesOpen => 'Visualizador';

  @override
  String get labsExitFullScreen => 'Sair da tela cheia';

  @override
  String get labsPauseVisuals => 'Pausar os visuais';

  @override
  String get labsResumeVisuals => 'Retomar os visuais';

  @override
  String get labsReduceMotion => 'Reduzir movimento está ativado';

  @override
  String get labsVisualFailed =>
      'Não foi possível iniciar o visualizador. O áudio não foi alterado.';

  @override
  String get labsShowVisualControls => 'Mostrar controles visuais';

  @override
  String get labsEnterFullScreen => 'Abrir em tela cheia';

  @override
  String get labsCloseVisual => 'Fechar visualizador';

  @override
  String get labsSelectPreset => 'Escolher um estilo visual';

  @override
  String get labsPresetSquares => 'Quadrados flutuantes';

  @override
  String get labsPresetOrbit => 'Brilho orbital';

  @override
  String get labsPresetRibbons => 'Fitas ondulantes';

  @override
  String get labsPresetRotation => 'Alternância automática de estilos';

  @override
  String get labsRotationOff => 'Desativada';

  @override
  String labsRotationSeconds(int seconds) {
    return 'A cada $seconds segundos';
  }

  @override
  String get offlineEditionRestoreParkedOptions =>
      'Restaurar as opções do download pausado';

  @override
  String get offlineEditionResumeTranscripts =>
      'Retomar o download das transcrições';

  @override
  String get offlineEditionFileActionsQueued =>
      'Copiar e Remover ficam indisponíveis enquanto houver downloads na fila.';

  @override
  String get offlineEditionQueueSession =>
      'Os downloads aguardam na fila enquanto o app está aberto. Após reiniciar, só a edição ativa pode ser retomada.';

  @override
  String get offlineEditionQueueAdd => 'Adicionar download à fila';

  @override
  String get backupChooseDestination => 'Escolher onde guardar';

  @override
  String get backupChoosingDestination => 'A abrir o seletor para guardar…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return 'O backup contém $sessions sessões e $takes gravações de voz reutilizáveis.';
  }

  @override
  String backupSavedAt(String name, String location) {
    return '$name foi guardado e verificado. Localização: $location.';
  }

  @override
  String get timelineBedTransitionLabel => 'Transição entre fundos';

  @override
  String get timelineBedTransitionAuto => 'Automático';

  @override
  String timelineBedTransitionDuration(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString s';
  }

  @override
  String get timelineBedTransitionHelp =>
      'Mistura os fundos de blocos consecutivos. Blocos curtos ou pouco áudio disponível podem encurtar a transição. A voz, as varreduras de foco e o encerramento não mudam.';

  @override
  String get helpPreviewUpdatesScreenshot =>
      'Janela de atualização do Android Preview com as notas da versão exata e a opção de baixar uma atualização verificada.';

  @override
  String get helpPreviewUpdatesCheck =>
      'Na versão Preview do Android do GitHub, abra Configurações → Sobre o OCF → Atualizações do app e toque em Verificar agora. Se você instalou o OCF pelo Google Play, verifique se há atualizações por lá.';

  @override
  String get helpPreviewUpdatesPreferences =>
      'A verificação automática e os avisos de atualização são opções separadas, ambas desativadas inicialmente. Se ativada, a verificação ocorre aproximadamente uma vez por dia ao abrir ou voltar ao OCF. Os avisos aparecem apenas no OCF. Você pode verificar manualmente com as duas opções desativadas.';

  @override
  String get helpPreviewUpdatesRelease =>
      'A janela mostra as notas da versão exata quando disponíveis. Se o Android não autorizou o OCF Preview como fonte de instalação, a oferta mostra a opção de abrir as configurações de instalação do Android antes de baixar. Conceda ou negue a permissão ali. Volte ao OCF; o app verifica a permissão novamente e você pode verificá-la manualmente, se necessário. Nada começa automaticamente. Com a permissão concedida, escolha baixar a atualização verificada para conferir o APK compatível e solicitar a instalação. No Android 10 ou posterior, você pode salvar o APK verificado em Downloads e abrir Downloads no app Arquivos para tocar nele. O Android ainda exige sua permissão e confirmação. O histórico e o link para a versão no GitHub continuam disponíveis.';

  @override
  String get helpPreviewUpdatesKeepData =>
      'Primeiro, faça e verifique um backup dos dados locais. Atualize o app instalado com o APK assinado e verificado do Preview. Se o Android não permitir a atualização, pare. Não desinstale o app nem apague seus dados. As instalações do Google Play são atualizadas pelo Google Play.';

  @override
  String get directUpdateTitle => 'App updates';

  @override
  String get directUpdateAutomatic => 'Automatically check for updates';

  @override
  String get directUpdateNotifications => 'Show update notifications';

  @override
  String get directUpdateCheck => 'Check now';

  @override
  String get directUpdateChecking => 'Checking for updates…';

  @override
  String get directUpdateCurrent => 'No compatible update was found.';

  @override
  String get directUpdateCheckFailed =>
      'Couldn’t check for updates. Try again.';

  @override
  String get directUpdateLinkFailed => 'Couldn’t open the link.';

  @override
  String get directUpdatePreferencesFailed =>
      'Couldn’t load or save update settings.';

  @override
  String get directUpdateRetry => 'Try again';

  @override
  String directUpdateAvailable(String version) {
    return 'Update $version is available';
  }

  @override
  String directUpdateSize(String size) {
    return 'Download size: $size';
  }

  @override
  String directUpdateMiB(String amount) {
    return '$amount MiB';
  }

  @override
  String directUpdateKiB(String amount) {
    return '$amount KiB';
  }

  @override
  String get directUpdateNotesMissing =>
      'Release notes for this version aren’t available.';

  @override
  String directUpdateWhatsNew(String version) {
    return 'Novidades da versão $version';
  }

  @override
  String get directUpdateReleaseHistory => 'Histórico de versões no GitHub';

  @override
  String get directUpdateRelease => 'Open GitHub release';

  @override
  String get directUpdateClose => 'Close';

  @override
  String get directUpdateOffline =>
      'Couldn’t reach GitHub. Check your connection and try again.';

  @override
  String get directUpdateRateLimited =>
      'GitHub is limiting update checks right now. Try again later.';

  @override
  String get directInstallStart => 'Transferir atualização verificada';

  @override
  String get directInstallCancel => 'Cancelar transferência';

  @override
  String get directInstallCancelling => 'A cancelar…';

  @override
  String get directInstallVerifying => 'A verificar o APK transferido…';

  @override
  String directInstallDownloading(String percent) {
    return 'A transferir atualização… $percent';
  }

  @override
  String get directInstallConfirmAndroid =>
      'O Android vai pedir-lhe que confirme a atualização. Pode cancelá-la nesse ecrã.';

  @override
  String get directInstallFailed =>
      'Não foi possível preparar a atualização. Tente novamente ou abra a versão no GitHub.';

  @override
  String get directInstallNotAllowed =>
      'O Android não aprovou o OCF Preview como fonte de instalação. Não foi instalado nada. Pode abrir a versão no GitHub.';

  @override
  String get directInstallSaveDownloads =>
      'Guardar APK verificado em Transferências';

  @override
  String get directInstallSavedDownloads =>
      'APK verificado guardado em Transferências. Abra Transferências na aplicação Ficheiros e toque no APK para pedir a atualização. O Android continua a exigir a sua confirmação.';

  @override
  String get directInstallOpenDownloads => 'Abrir Transferências';

  @override
  String get directInstallDownloadsFailed =>
      'Não foi possível abrir Transferências. Abra a aplicação Ficheiros e escolha Transferências.';

  @override
  String get directInstallCheckingPermission =>
      'A verificar a permissão de instalação do Android…';

  @override
  String get directInstallCheckPermission => 'Verificar novamente a permissão';

  @override
  String get directInstallPermissionHint =>
      'Nas definições do Android, permita instalações a partir desta fonte e volte aqui. O Android continuará a pedir-lhe que confirme a atualização.';

  @override
  String get directInstallOpenSettings =>
      'Abrir definições de instalação do Android';

  @override
  String get directInstallSourceReady =>
      'O Android permite agora que o OCF Preview solicite a instalação. Toque em Transferir atualização verificada para continuar.';

  @override
  String get directInstallSettingsFailed =>
      'Não foi possível abrir as definições de instalação do Android. Pode abrir a versão no GitHub.';

  @override
  String get directInstallInvalid =>
      'O pacote não passou na verificação. Não foi instalado nada.';

  @override
  String get directInstallCancelled =>
      'Transferência da atualização cancelada.';

  @override
  String get linuxUpdateCheck =>
      'Buscar atualizações da versão de prévia do GitHub';

  @override
  String get linuxUpdateNone =>
      'Nenhuma versão de prévia Debian compatível mais recente foi encontrada no GitHub.';

  @override
  String get linuxUpdateUnavailable =>
      'Não foi possível verificar atualizações no GitHub. Tente mais tarde.';

  @override
  String linuxUpdatePrompt(String tag) {
    return 'Baixar $tag?';
  }

  @override
  String linuxUpdateExplain(String bytes) {
    return 'A OCF baixará $bytes bytes do GitHub, verificará o pacote Debian e pedirá ao instalador do sistema para abri-lo. As somas de verificação do GitHub não são assinaturas independentes. O sistema operacional controla a autorização. A OCF não autoriza nem instala a atualização.';
  }

  @override
  String get linuxUpdateCancel => 'Cancelar';

  @override
  String get linuxUpdateDownload => 'Baixar e abrir o instalador';

  @override
  String get linuxUpdateSent =>
      'O pacote foi enviado ao sistema. Conclua no instalador de pacotes; a OCF não verificou a instalação.';

  @override
  String get linuxUpdateFallback =>
      'O instalador do sistema não abriu. Você pode abrir manualmente o arquivo verificado.';

  @override
  String get linuxUpdateFailed =>
      'Não foi possível preparar e verificar o download. Nada foi enviado ao instalador. Abra a versão exata no GitHub para baixar manualmente.';

  @override
  String linuxUpdateNotesTitle(String tag) {
    return 'Notas de $tag (como publicadas no GitHub)';
  }

  @override
  String get linuxUpdateClose => 'Fechar';

  @override
  String linuxUpdateVersion(String tag, String bytes) {
    return '$tag • $bytes bytes';
  }

  @override
  String get linuxUpdateNotes => 'Ler as notas desta versão';

  @override
  String get linuxUpdateInstall => 'Instalar esta versão de prévia do GitHub';

  @override
  String get linuxUpdateGitHub => 'Abrir esta versão no GitHub';

  @override
  String get linuxUpdateCopy => 'Copiar o caminho do pacote verificado';

  @override
  String get linuxUpdateUseFile =>
      'Se o instalador não abriu, use este arquivo no gerenciador de pacotes ou baixe a versão manualmente no GitHub.';

  @override
  String get linuxUpdateHeld =>
      'Já há um download reservado para esta sessão. Use o arquivo se ainda tiver o caminho ou baixe manualmente pelo GitHub. Encerrar a sessão limpa o download temporário.';

  @override
  String get linuxUpdateCleanup =>
      'Só remova o pacote temporário após fechar o instalador do sistema. Caso contrário, a cópia permanece no armazenamento temporário da sessão até você sair.';

  @override
  String get linuxUpdateRemove => 'Remover pacote temporário';

  @override
  String get linuxUpdateReopen => 'Abrir novamente o pacote verificado';

  @override
  String get linuxUpdateReopenFailed =>
      'Não foi possível verificar novamente este pacote para a versão de prévia instalada. Nada foi enviado ao instalador.';

  @override
  String get linuxUpdateRemoveFailure =>
      'Não foi possível remover o pacote temporário. Ele continua disponível nesta sessão.';

  @override
  String timelineBlockClock(String start, String end, String duration) {
    return 'Início $start · Fim $end · Duração $duration';
  }

  @override
  String timelineBlockDuration(String duration) {
    return 'Duração $duration';
  }

  @override
  String get timelineSilentBlockHint =>
      'Sem áudio selecionado, este bloco fica em silêncio pelo tempo definido.';

  @override
  String get timelineBackgroundLabel => 'Som de fundo contínuo';

  @override
  String get timelineBackgroundOff => 'Nenhum';

  @override
  String get timelineBackgroundWhite => 'Ruído branco';

  @override
  String get timelineBackgroundPink => 'Ruído rosa';

  @override
  String get timelineBackgroundBrown => 'Ruído marrom';

  @override
  String get timelineBackgroundHelp =>
      'Toca ao fundo durante toda a sequência, inclusive nos blocos cronometrados sem áudio.';

  @override
  String get timelineCueLabel => 'Som de transição entre blocos';

  @override
  String get timelineCueOff => 'Nenhum';

  @override
  String get timelineCueChime => 'Sino suave';

  @override
  String get timelineCueGong => 'Gongo suave';

  @override
  String get timelineCueHelp =>
      'Toca quando o áudio do próximo bloco começa a entrar ou no horário de início quando não há transição antecipada. Não toca no início da reprodução. Ao avançar para o meio do som, o restante é ignorado.';

  @override
  String get timelineCueTimingHint =>
      'O som acompanha a transição real, que pode começar antes do início do bloco.';

  @override
  String get timelineMixEngineUnsupported =>
      'Este mecanismo de áudio não oferece suporte a blocos silenciosos, sons de fundo ou sons de transição.';

  @override
  String get timelineOptionalSounds => 'Sons opcionais da sequência';

  @override
  String get helpTimelineSounds =>
      'Em Criar → Sequência → Sons opcionais da sequência, você pode adicionar ruído branco, rosa ou marrom, ruído rosa com varredura estéreo lenta, chuva ou ondas do mar como fundo contínuo e escolher um sino ou gongo para as transições. As duas opções vêm desativadas. Para criar um bloco silencioso, defina uma duração fixa e deixe o fundo e a voz vazios. Se ativar um som de fundo contínuo, ele continua tocando durante esse bloco. A chuva e as ondas do mar usam os mesmos sons incluídos da reprodução rápida e funcionam offline. A transição entre bases mistura fundos adjacentes; Automático mantém a transição anterior e blocos curtos ou áudio limitado podem encurtar transições mais longas. A voz, as varreduras de Focus e o final não mudam. As gravações de campo (chuva e oceano em estéreo, mar em mono) são opções distintas da chuva e das ondas sintetizadas. Veja os créditos CC0 e autores em Configurações → Licenças de código aberto. Escolha Biblioteca, Predefinições ou Escolher arquivo para o fundo contínuo; os arquivos personalizados são copiados para a biblioteca da sequência salva. Os clipes de voz aceitam narrações ou afirmações e as bases dos blocos oferecem predefinições oficiais de Focus.';

  @override
  String get helpTimelineClock =>
      'Início e Fim mostram os tempos de cada bloco na sequência. O som pode começar antes do início se o fundo seguinte entrar com uma transição antecipada. Não toca ao iniciar a sequência, e ao avançar para o meio do som, o restante é ignorado. A reprodução e a exportação FLAC usam a mesma mistura.';

  @override
  String get winUpdateCheck => 'Verificar atualizações para Windows';

  @override
  String get winUpdateNone =>
      'Não há um instalador do Windows mais recente disponível.';

  @override
  String get winUpdateError =>
      'Não foi possível verificar a atualização do Windows. Tente novamente ou visite a página oficial de versões.';

  @override
  String get winUpdateDownload => 'Baixar instalador';

  @override
  String get winUpdateCopyInstaller => 'Copiar caminho do instalador';

  @override
  String get winUpdatePathCopied =>
      'Caminho copiado. Abra o instalador no Explorador de Arquivos e siga as instruções do Windows.';

  @override
  String get winUpdateWaiting =>
      'Aguardando o Windows. Verifique na barra de tarefas se há um aviso de segurança ou do instalador e confira-o lá. Você pode fechar esta janela e continuar usando o OCF enquanto o Windows responde. Não abra uma segunda cópia.';

  @override
  String get winUpdateOpen => 'Abrir o instalador do Windows';

  @override
  String get winUpdateUnsigned =>
      'Este instalador não é assinado. O download foi comparado com o SHA-256 publicado no GitHub; isso não é uma assinatura do fornecedor. O Windows pode mostrar um aviso de segurança. Salve seu trabalho e feche o OCF normalmente quando o instalador pedir. Nada será fechado automaticamente.';

  @override
  String winUpdateNotes(String version) {
    return 'Novidades da versão $version';
  }

  @override
  String winUpdateVersion(String version) {
    return 'Atualização do Windows $version';
  }

  @override
  String get winUpdateHelpTitle => 'Atualizações do instalador do Windows';

  @override
  String get winUpdateHelpCheck =>
      'Na edição instalada para seu usuário do Windows, abra Configurações → Sobre o OCF → Verificar atualizações para Windows. Você decide se quer baixar uma versão mais recente. Não há verificações nem downloads automáticos. As edições portáteis e da loja são atualizadas pelos próprios canais.';

  @override
  String get winUpdateHelpConsent =>
      'Depois de verificar o download, decida se quer abrir o instalador. Ele não é assinado e o Windows pode mostrar um aviso. Salve seu trabalho e feche o OCF normalmente se o instalador pedir. Cancele para continuar usando sua versão atual.';

  @override
  String get winUpdateOpenNotes => 'Abrir notas da versão';

  @override
  String get translationReportReport => 'Relatar um problema de tradução';

  @override
  String get translationReportLabel => 'Tradução da comunidade (provisória)';

  @override
  String get translationReportDraftButton => 'Abrir rascunho de e-mail';

  @override
  String get translationReportDiscordButton => 'Abrir Discord oficial do OCF';

  @override
  String get translationReportCopyButton => 'Copiar modelo';

  @override
  String get translationReportPrivacy =>
      'Revise o modelo e acrescente a correção no seu e-mail ou no Discord. O app não envia nada.';

  @override
  String get translationReportEmailFailure =>
      'Não foi possível abrir o e-mail. Você pode copiar o modelo.';

  @override
  String get translationReportDiscordFailure =>
      'Não foi possível abrir o Discord. Você pode copiar o link exibido aqui.';

  @override
  String get translationReportCopied => 'Modelo copiado.';

  @override
  String get translationReportCopyFailure =>
      'Não foi possível copiar o modelo. Você pode selecionar o texto.';

  @override
  String get translationReportLanguage => 'Idioma';

  @override
  String get translationReportReference => 'Referência';

  @override
  String get translationReportSurface => 'Seção';

  @override
  String get translationReportVersion => 'Versão do app';

  @override
  String get translationReportUnknown => 'Não disponível';

  @override
  String get translationReportCorrection => 'Sugestão de correção';

  @override
  String get labsVisualSource => 'Fonte visual';

  @override
  String get labsVisualSourceAudio => 'Áudio (padrão)';

  @override
  String get labsVisualSourceIndependent =>
      'Sinal independente (silencioso, sem vínculo com Focus)';

  @override
  String get labsVisualSourceFlow => 'Fluxo suave (silencioso)';

  @override
  String get labsVisualSourceReference =>
      'Referência de perfil Focus (lenta, sem sincronização de fase)';

  @override
  String get labsVisualSourceMeasured => 'Estéreo medido (experimental)';

  @override
  String get labsMeasuredUnavailable =>
      'A análise medida não está disponível nesta versão.';

  @override
  String get labsMeasuredWaiting =>
      'Aguardando quatro segundos de áudio estéreo contínuo…';

  @override
  String get labsMeasuredAmbiguous =>
      'Medição estéreo incerta. Nenhuma camada medida é usada.';

  @override
  String get labsMeasuredMultiple =>
      'Foram medidos vários pares estéreo distintos. Escolha uma camada para acompanhar.';

  @override
  String get labsMeasuredLayerLost =>
      'A camada escolhida deixou de ser confiável. Escolha uma camada novamente quando estiver disponível.';

  @override
  String get labsMeasuredChooseLayer => 'Escolher camada medida';

  @override
  String get labsMeasuredFallback =>
      'Movimento visual independente (sem medição nem vínculo com Focus).';

  @override
  String get labsMeasuredNoSignal => 'Não foi medido um par estéreo confiável.';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return 'Candidato: esquerda $left Hz, direita $right Hz, diferença $difference Hz.';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return 'Possível modulação de amplitude: $rate Hz.';
  }

  @override
  String get playbackEffectsTitle => 'Efeito de áudio detectado';

  @override
  String get playbackEffectsSpatial =>
      'O áudio espacial está ativado nesta saída.';

  @override
  String get playbackEffectsMono => 'O áudio mono está ativado.';

  @override
  String get playbackEffectsRecommendation =>
      'Para usar o OCF, desative esses efeitos para preservar os canais esquerdo e direito originais.';

  @override
  String get playbackEffectsContinue => 'Reproduzir mesmo assim';

  @override
  String get shellNativeAudioUnavailable =>
      'O áudio nativo não está disponível nesta compilação.';

  @override
  String get shellWelcomeChoiceNotSaved =>
      'Não foi possível salvar sua escolha. Tente de novo.';

  @override
  String get shellPersonalLearnedWriteFailed =>
      'Não foi possível salvar o progresso de aprendizado desta função.';

  @override
  String get shellOfficialLearnedWriteFailed =>
      'Não foi possível marcar a gravação concluída como aprendida neste dispositivo.';

  @override
  String get shellStorageInUse =>
      'O armazenamento do OCF já está aberto em outra janela. Use essa janela ou feche-a primeiro.';

  @override
  String get shellStorageOpenFailed =>
      'Não foi possível abrir o armazenamento local de áudio.';

  @override
  String get shellDataLocationUnreadable =>
      'Não foi possível ler o registro de localização dos dados do app.';

  @override
  String shellDataFolderUnavailable(String path) {
    return 'A pasta de dados do app não está disponível: $path. Reconecte a unidade e reinicie o OCF.';
  }

  @override
  String shellDataFolderCopied(String path) {
    return 'Os dados do app foram copiados. A pasta anterior foi mantida em $path.';
  }

  @override
  String shellDataFolderSwitchFailed(String path) {
    return 'Não foi possível mudar a pasta de dados do app. O OCF continua usando $path. Confira o destino e reinicie o app ou cancele a alteração.';
  }

  @override
  String get practiceCategoryLettingGo => 'Desapego e crenças';

  @override
  String get practiceCategorySelfKindness =>
      'Gentileza consigo e respeito ao corpo';

  @override
  String get practiceCategoryConfidence => 'Confiança e limites';

  @override
  String get practiceCategoryCalm => 'Calma e equilíbrio';

  @override
  String get practiceCategoryPurpose => 'Propósito e valores';

  @override
  String get practiceCategoryGratitude => 'Gratidão e oportunidades';

  @override
  String get practiceCategoryConnection => 'Amor e amizade';

  @override
  String get practiceCategoryCreativity => 'Criatividade';

  @override
  String get practiceCategoryFollowThrough => 'Motivação e perseverança';

  @override
  String get practiceCategoryLearning => 'Aprendizado e foco';

  @override
  String get practiceCategoryWork => 'Trabalho e colaboração';

  @override
  String get practiceCategoryPerspective =>
      'Perspectiva e escolhas do dia a dia';

  @override
  String get prInvalidDraft =>
      'Digite uma afirmação de 1 a 500 caracteres e escolha uma categoria válida.';

  @override
  String get prLibraryFull => 'A biblioteca de afirmações pessoais está cheia.';

  @override
  String get prNoLongerExists => 'Esta afirmação não existe mais.';

  @override
  String get prSavedDataUnreadable =>
      'Não foi possível ler os dados salvos do site; nada foi alterado.';

  @override
  String get prSavedLibraryLimit =>
      'A biblioteca salva do site atingiu o limite de tamanho.';

  @override
  String get mrRoutineChanged =>
      'Sua rotina foi alterada em outro lugar. Abra o editor novamente antes de salvar.';

  @override
  String get mrAffirmationsChanged =>
      'Suas afirmações da manhã foram alteradas em outro lugar. Abra o editor novamente antes de salvar.';

  @override
  String get atSavedNotPinned =>
      'A faixa foi salva, mas não foi possível fixá-la. Você pode adicioná-la em Minha manhã.';

  @override
  String get atChooseAffirmationRecording =>
      'Escolha uma gravação de afirmação.';

  @override
  String get atChooseSoundBed =>
      'Escolha uma base sonora ou uma gravação de ambiente.';

  @override
  String get atRestoreMissingAudio =>
      'Restaure o áudio ausente antes de salvar esta sessão.';

  @override
  String get atIdenticalSession =>
      'Já existe uma sessão salva idêntica. Nenhuma sessão ou atalho foi alterado.';

  @override
  String get atRecipeTooLarge => 'Esta configuração de sessão é grande demais.';

  @override
  String get atSessionStorageUnavailable =>
      'O armazenamento de sessões salvas não está disponível.';

  @override
  String get atAddBlockBeforeSave =>
      'Adicione um bloco antes de salvar esta sessão.';

  @override
  String get timelineTitle => 'Linha do tempo da sessão';

  @override
  String get timelineDefaultName => 'Minha linha do tempo';

  @override
  String get timelineChangedBlock =>
      'Este bloco mudou. Volte à biblioteca e confira a gravação novamente.';

  @override
  String get timelineOpenFailed =>
      'Não foi possível abrir a linha do tempo salva. O arquivo não foi alterado.';

  @override
  String get timelineNeedBlockNamed =>
      'Adicione um bloco antes de salvar uma sessão.';

  @override
  String get timelineUpdated => 'Sessão salva atualizada.';

  @override
  String get timelineNamedSaved =>
      'Sessão com nome salva. Adicione-a à Minha manhã quando quiser.';

  @override
  String get timelineSaveNamedFailed =>
      'Não foi possível salvar a sessão com nome. Seu rascunho foi mantido.';

  @override
  String get timelineNeedBlockPlay => 'Adicione um bloco antes de reproduzir.';

  @override
  String get timelineBlocksSaved =>
      'Blocos salvos. Adicione-os à ordem de reprodução para ouvi-los.';

  @override
  String get timelineDraftSaved =>
      'Linha do tempo e blocos reutilizáveis salvos neste dispositivo.';

  @override
  String get timelineSaveFailed => 'Não foi possível salvar a linha do tempo.';

  @override
  String get timelineNeedBlockExport => 'Adicione um bloco antes de exportar.';

  @override
  String get timelineCoverNamed =>
      'Capa e nome atualizados. Selecione Salvar alterações para mantê-los.';

  @override
  String get timelineCoverWorking =>
      'Capa e nome atualizados. Salve a linha do tempo para mantê-los neste dispositivo.';

  @override
  String get timelineBlockKept =>
      'O bloco foi mantido na biblioteca. Adicione-o à ordem de reprodução para ouvi-lo.';

  @override
  String get timelineBrowseSaved => 'Explorar blocos salvos';

  @override
  String timelineVoiceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clipes de voz',
      one: '1 clipe de voz',
    );
    return '$_temp0';
  }

  @override
  String timelineBlockAdded(String title) {
    return '$title foi adicionado à ordem de reprodução.';
  }

  @override
  String get timelineSetLevels => 'Ajustar níveis da linha do tempo';

  @override
  String get timelineSetLevelsHelp =>
      'Aplica o mesmo nível em todos os pontos da ordem de reprodução que usam esse áudio. Substitui os ajustes individuais, mas não altera gravações já mixadas nem blocos salvos.';

  @override
  String get timelineSetBedLevel => 'Ajustar nível do fundo sonoro';

  @override
  String timelineBedLevel(int number) {
    return 'Fundo sonoro: $number%';
  }

  @override
  String get timelineSetVoiceLevel => 'Ajustar nível dos clipes de voz';

  @override
  String timelineVoiceLevel(int number) {
    return 'Clipes de voz: $number%';
  }

  @override
  String get timelineApplyLevels => 'Aplicar níveis';

  @override
  String get timelineLevelsNamed =>
      'Níveis da ordem de reprodução atualizados. Selecione Salvar alterações para mantê-los.';

  @override
  String get timelineLevelsWorking =>
      'Níveis da ordem de reprodução atualizados. Salve a linha do tempo para mantê-los.';

  @override
  String get timelineAddSavedHint =>
      'Adicione um bloco salvo à ordem de reprodução para poder reproduzir a sessão.';

  @override
  String get timelineKeepCurrent => 'Manter como linha do tempo atual';

  @override
  String get timelineSave => 'Salvar linha do tempo';

  @override
  String get timelineSaveNamed => 'Salvar como sessão com nome';

  @override
  String get timelinePlay => 'Reproduzir linha do tempo';

  @override
  String timelineTemplate(String title) {
    return 'Personalizada a partir de $title';
  }

  @override
  String get timelineIntro =>
      'Crie blocos reutilizáveis e adicione-os na ordem que quiser. Se adicionar um bloco duas vezes, ele será reproduzido duas vezes.';

  @override
  String get timelineImported =>
      'Linha do tempo importada. Reproduza sem substituir o rascunho atual.';

  @override
  String get timelineCustomCopy =>
      'Cópia personalizada. Começa apenas com os blocos deste modelo. Reproduza sem substituir o rascunho atual.';

  @override
  String get timelineName => 'Nome da linha do tempo';

  @override
  String get timelineLimit => 'Limite de duração total (opcional)';

  @override
  String get timelineLimitExample => 'Por exemplo, 15:00';

  @override
  String get timelineLimitHelp =>
      'Deixe em branco para reproduzir todos os blocos na íntegra.';

  @override
  String get timelineEnding => 'Encerramento';

  @override
  String get timelineNoSignal => 'Sem sinal extra';

  @override
  String get timelineLeaveAsleep => 'Permanecer dormindo';

  @override
  String get timelineWakingSignal => 'Sinal C1 para despertar';

  @override
  String get timelineWakingTail =>
      'Reproduzir o sinal para despertar durante os últimos';

  @override
  String get timelineTimeFormat => 'Segundos ou minutos:segundos';

  @override
  String get timelineWakingHelp =>
      'Por exemplo, 30 ou 1:00. O sinal aumenta e diminui gradualmente dentro do último bloco reproduzido, sem acrescentar tempo nem instruções faladas.';

  @override
  String get timelineLegacyHelp =>
      'Esta linha do tempo já tem marcadores de tempo exatos. Mantenha-os ou indique uma duração a partir do fim.';

  @override
  String get timelineUseLastDuration =>
      'Usar uma duração dentro do último bloco';

  @override
  String get timelineWakingReturnComplete =>
      'Fim do retorno ao estado de vigília';

  @override
  String get timelineCloserStarts =>
      'Início da primeira palavra do encerramento';

  @override
  String get timelineCloserEnds => 'Fim da última palavra do encerramento';

  @override
  String get timelineMarkerExample => 'Por exemplo, 1:35';

  @override
  String get timelinePortability => 'Exportar linha do tempo ou escolher capa';

  @override
  String get timelineOrder => 'Ordem de reprodução';

  @override
  String get timelineNoBlocks =>
      'A fila está vazia. Crie um bloco ou escolha um na biblioteca.';

  @override
  String timelineTotal(String duration) {
    return 'Total antes do limite de tempo: $duration';
  }

  @override
  String timelineNumberedBlock(int number, String title) {
    return '$number. $title';
  }

  @override
  String timelineMoveUp(int number) {
    return 'Mover o bloco $number para cima';
  }

  @override
  String timelineMoveDown(int number) {
    return 'Mover o bloco $number para baixo';
  }

  @override
  String timelineEditBlock(int number) {
    return 'Editar bloco $number';
  }

  @override
  String timelineRemoveBlock(int number) {
    return 'Remover bloco $number';
  }

  @override
  String get timelineReusable => 'Blocos reutilizáveis';

  @override
  String get timelineSavedStay =>
      'Os blocos salvos ficam na biblioteca até você escolher um.';

  @override
  String get timelineEditsLocal =>
      'Alterações aqui não modificam os blocos que você já adicionou à linha do tempo.';

  @override
  String get timelineNewBlock => 'Novo bloco';

  @override
  String get timelineNoMedia =>
      'Escolha um fundo sonoro oficial de Focus em um novo bloco ou adicione áudio local à sua biblioteca.';

  @override
  String timelineEditSaved(String title) {
    return 'Editar bloco salvo $title';
  }

  @override
  String timelineAddedNumber(String title, int number) {
    return '$title foi adicionado como bloco $number.';
  }

  @override
  String timelineAddSaved(String title) {
    return 'Adicionar $title à ordem de reprodução';
  }

  @override
  String timelineRemoveSaved(String title) {
    return 'Remover o bloco salvo $title';
  }

  @override
  String get timelineErrorTimingMethod =>
      'Escolha apenas um método para programar o sinal C1 para despertar.';

  @override
  String get timelineErrorMarkerOrder =>
      'Coloque o encerramento depois do retorno à vigília, e a última palavra depois do início do encerramento.';

  @override
  String get timelineErrorIncomplete =>
      'Faltam marcações de tempo na linha do tempo.';

  @override
  String timelineErrorSweepLength(String title) {
    return 'A varredura de “$title” precisa de 30 segundos antes da transição e 4 segundos no próximo bloco.';
  }

  @override
  String timelineErrorSweepOverlap(String title) {
    return 'A varredura depois de “$title” coincide com outra varredura ou ultrapassa o limite de tempo. Ajuste a linha do tempo ou desative a varredura.';
  }

  @override
  String get timelineErrorFinalExit =>
      'Desative o sinal de saída do último bloco para permanecer dormindo ao fim da sessão.';

  @override
  String timelineErrorExitSweep(String title) {
    return 'O sinal de saída em “$title” coincide com uma varredura estéreo.';
  }

  @override
  String timelineErrorExitWaking(String title) {
    return 'O sinal de saída em “$title” coincide com o retorno à vigília da sessão.';
  }

  @override
  String get timelineErrorSleepBlock =>
      'O último bloco reproduzido é de sono em Focus 20. Escolha Permanecer dormindo ou adicione um encerramento de vigília.';

  @override
  String get timelineErrorWakingSweep =>
      'O sinal para despertar coincidiria com uma varredura estéreo. Reduza a duração do sinal ou desative a varredura.';

  @override
  String get timelineErrorFinalBlock =>
      'Adicione um bloco final para o sinal C1 para despertar.';

  @override
  String timelineErrorNeedTail(String duration) {
    return 'O sinal C1 para despertar precisa de 30 segundos depois da última palavra falada. Adicione ou permita pelo menos mais $duration segundos ou desative o sinal.';
  }

  @override
  String get timelineErrorC1Sleep =>
      'O sinal C1 para despertar não pode tocar durante nem antes de um bloco de sono em Focus 20. Coloque o retorno à vigília depois desse bloco ou escolha Permanecer dormindo.';

  @override
  String get timelineErrorC1Sweep =>
      'O sinal C1 para despertar coincide com uma varredura estéreo. Ajuste o tempo do encerramento ou desative a varredura.';

  @override
  String get timelineErrorTooLarge =>
      'A biblioteca de linhas do tempo é grande demais.';

  @override
  String get timelineErrorInvalid =>
      'Este item da linha do tempo tem um formato inválido.';

  @override
  String get timelineErrorIdentity =>
      'O identificador da função pessoal é inválido.';

  @override
  String timelinePercent(int number) {
    return '$number%';
  }

  @override
  String get timelineErrorNamedAudio =>
      'Restaure o áudio ausente antes de salvar esta sessão.';

  @override
  String get timelineErrorNamedCover =>
      'Restaure a capa salva antes de editar esta sessão.';

  @override
  String get timelineErrorNamedSize =>
      'A receita desta sessão é grande demais.';

  @override
  String get timelineErrorNamedIdentity =>
      'A sessão salva não corresponde ao seu identificador.';

  @override
  String settingsLocationSemantics(String path) {
    return 'Localização: $path';
  }

  @override
  String get reminderCustomEditTitle => 'Editar teste personalizado';

  @override
  String get reminderCustomEditorHelp =>
      'Escolha um teste seguro, que você possa fazer sem força nem risco. O texto personalizado fica neste dispositivo. O Android controla se os detalhes das notificações aparecem na tela de bloqueio.';

  @override
  String get reminderCustomNameLabel => 'Nome do teste';

  @override
  String get reminderCustomPromptLabel => 'O que testar';

  @override
  String get reminderCustomUse => 'Usar este teste';

  @override
  String get reminderCustomInvalid =>
      'Digite um nome curto e uma instrução de uma linha para o teste.';

  @override
  String get backupPrepareSpaceLow =>
      'Não há espaço livre suficiente para preparar este backup. Libere espaço e tente novamente.';

  @override
  String get backupSelectedSpaceLimit =>
      'Os arquivos selecionados do backup excedem o limite de espaço para preparação.';

  @override
  String get backupPrepareSpaceUnavailable =>
      'Não foi possível verificar o espaço para preparar este backup.';

  @override
  String get backupPrepareSelectedSpaceUnavailable =>
      'Não foi possível verificar o espaço para preparar os itens selecionados do backup.';

  @override
  String get backupRestoreSpaceUnavailable =>
      'Não foi possível verificar o espaço para restaurar este backup. Tente restaurar novamente a partir desta revisão.';

  @override
  String backupRestoreSpaceRetry(int extraMiB) {
    return 'Não há espaço livre suficiente para restaurar. Libere pelo menos $extraMiB MiB e tente restaurar novamente a partir desta revisão. Não é necessário abrir o backup novamente.';
  }

  @override
  String get workingMixSaved => 'Mixagem salva neste dispositivo.';

  @override
  String get workingMixTimingInvalid =>
      'Confira os tempos do trecho de voz antes de salvar.';

  @override
  String get workingMixSaveFailed => 'Não foi possível salvar a mixagem.';

  @override
  String get sessionUiNeedName => 'Digite um nome para a sessão.';

  @override
  String get sessionUiPickerFile =>
      'O seletor do sistema retornou um arquivo inesperado.';

  @override
  String get sessionUiCoverImage => 'Imagem de capa';

  @override
  String get sessionUiCoverReady =>
      'Capa pronta. Aplique-a ou inclua-a em um ZIP da sessão.';

  @override
  String get sessionUiCoverOpenFailed =>
      'Não foi possível abrir essa imagem de capa.';

  @override
  String sessionUiCompactExported(String size, String fullSize) {
    return 'Sessão compacta exportada: $size em vez de $fullSize.';
  }

  @override
  String sessionUiFullExported(String size) {
    return 'Sessão exportada com as fontes completas ($size). Não foi possível verificar uma cópia menor.';
  }

  @override
  String get sessionUiExported => 'Sessão exportada.';

  @override
  String get sessionUiRestoreSources =>
      'Restaure todas as fontes antes de exportar a sessão atual.';

  @override
  String get sessionUiZipCoverFailed =>
      'Não foi possível criar a capa deste ZIP.';

  @override
  String get sessionUiFileType => 'Sessão do OCF';

  @override
  String get sessionUiExportCancelled => 'Exportação cancelada.';

  @override
  String get sessionUiExportFailed =>
      'Não foi possível terminar de exportar a sessão. Confira o destino e o espaço disponível.';

  @override
  String get sessionUiAudioNeedBlock =>
      'Adicione um bloco à ordem de reprodução antes de exportar o áudio.';

  @override
  String get sessionUiCoverPrepareFailed =>
      'Não foi possível preparar a capa da sessão.';

  @override
  String get sessionUiFlacType => 'Áudio FLAC';

  @override
  String get sessionUiAudioCancelled => 'Exportação de áudio cancelada.';

  @override
  String get sessionUiNameExists =>
      'Já existe um arquivo com esse nome. Escolha outro nome.';

  @override
  String get sessionUiFlacSaved => 'Áudio FLAC salvo.';

  @override
  String get sessionUiAudioSaveFailed => 'Não foi possível salvar o áudio.';

  @override
  String get sessionUiAudioExportFailed =>
      'Não foi possível exportar o áudio. Confira as fontes e o espaço disponível.';

  @override
  String get sessionUiImportCancelled => 'Importação cancelada.';

  @override
  String get sessionUiChoosePack => 'Escolha um arquivo de sessão JSON ou ZIP.';

  @override
  String sessionUiVerifiedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos de áudio verificados nesta sessão.',
      one: '1 arquivo de áudio verificado nesta sessão.',
    );
    return '$_temp0';
  }

  @override
  String sessionUiOrderedBlocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocos na ordem de reprodução',
      one: '1 bloco na ordem de reprodução',
    );
    return '$_temp0';
  }

  @override
  String get sessionUiImportedCover => 'Capa da sessão importada';

  @override
  String get sessionUiRelinkSources =>
      'Faltam fontes. Adicione os arquivos correspondentes à biblioteca para vinculá-las novamente:';

  @override
  String get sessionUiNoAutoPlay =>
      'A sessão será aberta sem iniciar a reprodução.';

  @override
  String get sessionUiImport => 'Importar sessão';

  @override
  String get sessionUiImportFailed =>
      'Não foi possível importar esta sessão. Nada na sua biblioteca foi substituído.';

  @override
  String get sessionUiMixRecipe =>
      'Uma receita guarda os ajustes da sua mixagem. Um ZIP da sessão inclui a capa e apenas o áudio que você selecionar abaixo.';

  @override
  String get sessionUiTimelineRecipe =>
      'Uma receita guarda a ordem de reprodução. Inclua todo o áudio para reproduzir o ZIP offline sem os arquivos originais.';

  @override
  String get sessionUiSelectedCover => 'Capa selecionada para a sessão';

  @override
  String get sessionUiGeneratedCover => 'Capa: gerada a partir desta sessão';

  @override
  String get sessionUiChooseCover => 'Escolher imagem de capa';

  @override
  String get sessionUiWillGenerateCover => 'Esta sessão usará uma capa gerada.';

  @override
  String get sessionUiUseGeneratedCover => 'Usar capa gerada';

  @override
  String get sessionUiApply => 'Aplicar à sessão atual';

  @override
  String get sessionUiInclude => 'Incluir este áudio no ZIP';

  @override
  String get sessionUiPreferCompact => 'Preferir um ZIP menor para a sessão';

  @override
  String get sessionUiCompactHelp =>
      'Copia apenas os trechos usados dos fundos sonoros quando mantém a reprodução e economiza espaço. Clipes de voz e fundos que precisam de um loop completo ficam intactos. Deixe desativado para incluir os arquivos completos.';

  @override
  String get sessionUiNeedFullAudio =>
      'Inclua todo o áudio da sessão para usar esta opção.';

  @override
  String get sessionUiExportJson => 'Exportar receita JSON';

  @override
  String get sessionUiExportZip => 'Exportar ZIP da sessão';

  @override
  String get sessionUiExportFlac => 'Exportar áudio combinado (FLAC)';

  @override
  String get sessionUiFlacHelp =>
      'Um único arquivo de áudio com a capa da sessão. Use um ZIP para manter a sessão editável.';

  @override
  String get sessionUiAudioCancelling => 'Cancelando a exportação de áudio…';

  @override
  String get sessionUiCancelAudio => 'Cancelar exportação de áudio';

  @override
  String get sessionUiOpenPack => 'Abrir receita JSON ou ZIP da sessão';

  @override
  String get sessionUiWorking => 'Processando o arquivo da sessão';

  @override
  String get sessionUiRendering => 'Renderizando o áudio combinado';

  @override
  String get sessionUiSaveSession => 'Salvar sessão';

  @override
  String get sessionUiNamedMixFailed =>
      'Não foi possível salvar a mixagem com nome. Seu rascunho foi mantido.';

  @override
  String get sessionUiMissingToPlay =>
      'Restaure o áudio ausente para reproduzir esta sessão.';

  @override
  String get sessionUiSavedMissing => 'Esta sessão salva está ausente.';

  @override
  String get sessionUiPlayerNotReady =>
      'O reprodutor não está pronto. Tente novamente em instantes.';

  @override
  String get sessionUiNeedMixSource =>
      'Adicione uma fonte antes de salvar esta mixagem.';

  @override
  String get sessionUiProtectedImport =>
      'Esta sessão contém arquivos importados protegidos.';

  @override
  String get sessionUiUnsafeRemoval =>
      'Esta sessão contém arquivos que não puderam ser removidos com segurança.';

  @override
  String get sessionUiStorageUnavailable =>
      'O armazenamento de sessões salvas está indisponível.';

  @override
  String get sessionUiRecipeUnavailable =>
      'A receita da sessão salva está indisponível.';

  @override
  String get sessionUiUnsupportedRecipe =>
      'Receita de sessão do OCF incompatível.';

  @override
  String get sessionUiInvalidRecipe => 'A receita da sessão do OCF é inválida.';

  @override
  String get sessionUiInvalidZip =>
      'O ZIP da sessão do OCF é inválido ou incompatível.';

  @override
  String get sessionUiArtworkSize => 'Escolha uma imagem com menos de 8 MB.';

  @override
  String get sessionUiArtworkType =>
      'Escolha uma imagem PNG ou JPEG com menos de 8 MB.';

  @override
  String get sessionUiSavedMixDuplicate =>
      'Já existe uma mixagem salva idêntica. Altere o nome ou os ajustes da mixagem.';

  @override
  String get mixUiRecorded => 'Fundo sonoro gravado ou gravação completa';

  @override
  String get mixUiSpoken => 'Clipe de voz';

  @override
  String get mixUiGenerated => 'Som de fundo';

  @override
  String get mixUiSource => 'Fonte de áudio';

  @override
  String mixUiLevel(String amount) {
    return 'Nível da camada: $amount';
  }

  @override
  String mixUiLevelMuted(String amount) {
    return 'Nível da camada: $amount (silenciada)';
  }

  @override
  String mixUiLayerLevel(String layer) {
    return 'Nível: $layer';
  }

  @override
  String mixUiMute(String layer) {
    return 'Silenciar $layer';
  }

  @override
  String mixUiUnmute(String layer) {
    return 'Reativar som de $layer';
  }

  @override
  String get mixUiOff => 'Desativado';

  @override
  String get mixUiMissing => 'Fonte ausente';

  @override
  String get mixUiRepeatGap => 'Repetir após um intervalo';

  @override
  String get mixUiLoopWhole => 'Repetir o arquivo inteiro';

  @override
  String get mixUiCrossfade => 'Fusão gradual no loop de ambiente';

  @override
  String get mixUiCrossfadeHelp =>
      'Mistura até 0,2 segundo ao reiniciar o loop.';

  @override
  String get mixUiFirstClip => 'Primeiro clipe de voz após (segundos)';

  @override
  String get mixUiGap => 'Intervalo após o fim do clipe (segundos)';

  @override
  String get mixUiSecondsRange => 'De 0 a 86.400 segundos';

  @override
  String get mixUiInvalidSeconds => 'Digite uma quantidade válida de segundos.';

  @override
  String get mixUiInstructions =>
      'Adicione arquivos acima e escolha uma fonte para cada camada. A camada de som de fundo pode reproduzir ruído, chuva ou ondas do mar sem substituir as outras camadas. Gravações completas não são separadas em faixas.';

  @override
  String get mixUiNextMix =>
      'Os níveis das camadas serão aplicados à próxima mixagem personalizada que você reproduzir.';

  @override
  String get mixUiLiveMix =>
      'Os níveis das camadas atualizam a mixagem em reprodução e seu rascunho.';

  @override
  String get mixUiSaveDevice => 'Salvar mixagem neste dispositivo';

  @override
  String get mixUiWhite => 'branco';

  @override
  String get mixUiPink => 'rosa';

  @override
  String get mixUiBrown => 'marrom';

  @override
  String mixUiPercent(int number) {
    return '$number%';
  }

  @override
  String mixUiPercentSpoken(int number) {
    return '$number por cento';
  }

  @override
  String get sessionUiTrimPreview => 'Prévia do recorte';

  @override
  String get sessionUiBedChanged =>
      'O fundo sonoro selecionado ou a sessão salva mudou.';

  @override
  String get officialEnglishRecording => 'Gravação oficial em inglês';

  @override
  String get projectLinksSourceLabel => 'Código-fonte do app';

  @override
  String get projectLinksSourceDetails =>
      'Leia o código ou contribua com uma alteração no GitHub.';

  @override
  String get projectLinksIssuesLabel => 'Problemas e sugestões';

  @override
  String get projectLinksIssuesDetails =>
      'Relate um erro ou discuta uma melhoria para o app.';

  @override
  String get projectLinksDiscordDetails =>
      'Conheça outras pessoas, faça perguntas e compartilhe ideias.';

  @override
  String get projectLinksBrowserFailed =>
      'Não foi possível abrir o navegador. Copie o link para abrir por conta própria.';

  @override
  String get projectLinksCopied => 'Link copiado.';

  @override
  String get projectLinksCopyFailed =>
      'Não foi possível copiar o link. O endereço aparece acima.';

  @override
  String get projectLinksReport =>
      'Ao relatar um erro, informe a versão do app, o que você esperava e o que aconteceu. Não inclua gravações privadas nem outras informações pessoais.';

  @override
  String projectLinksOpen(String label) {
    return 'Abrir $label';
  }

  @override
  String projectLinksCopy(String label) {
    return 'Copiar link: $label';
  }

  @override
  String get tourTitle => 'Tour rápido';

  @override
  String tourGreeting(String appName) {
    return 'Boas-vindas ao $appName';
  }

  @override
  String get tourIntroduction =>
      'Comece com uma gravação oficial ou monte sua própria sessão. Não é preciso criar uma conta.';

  @override
  String get tourPlayBody =>
      'Explore gravações oficiais, abra Favoritas para acessar gravações, sequências e configurações de Reprodução rápida salvas ou use Reprodução rápida com bases de Focus e seus próprios áudios, com repetição e sons de fundo opcionais. Quando disponível, abra o Visualizador em Em reprodução. Salve para ouvir offline se quiser manter uma cópia. Ajuste os níveis do áudio principal e do som de fundo separadamente. Escolha um arquivo de fundo personalizado ou um dos sons incluídos.';

  @override
  String get tourLibraryBody =>
      'Adicione arquivos WAV, FLAC, MP3 ou M4A do seu dispositivo. Android e Linux também aceitam arquivos OGG compatíveis. M4A e OGG são decodificados localmente em WAV e podem ocupar mais espaço. Reaproveite gravações em sessões personalizadas ou afirmações. Os áudios importados e as gravações ficam neste dispositivo.';

  @override
  String get tourCreateBody =>
      'Monte uma sequência com blocos reutilizáveis, sons de fundo opcionais, sons de transição, transições entre bases, fade final opcional e blocos silenciosos com duração fixa. As bases dos novos blocos se repetem por padrão. Crie uma jornada Focus editável com preparação guiada, ou crie e compartilhe sua própria função OCF personalizada. Um modelo de função pessoal permite gravar as partes compartilhadas uma vez para reaproveitá-las.';

  @override
  String get tourSettingsBody =>
      'Escolha a aparência ou o idioma do app se estiver disponível. Gerencie downloads, lembretes, backups e exportações. As versões Preview do GitHub podem verificar atualizações em Sobre o OCF; as instalações de uma loja são atualizadas por ela.';

  @override
  String get diagAndroidExitInfo =>
      'No Android 11 ou posterior, a revisão de relatórios pode incluir encerramentos recentes do OCF registados pelo sistema apenas desde a última ativação. Não inclui rastreios em bruto.';

  @override
  String get diagAndroidExitHeading =>
      'Encerramentos recentes da aplicação registados pelo Android desde a ativação:';

  @override
  String get diagAndroidExitNone =>
      'Não foram registados encerramentos recentes da aplicação que correspondam.';

  @override
  String get diagEnable => 'Ativar diagnósticos';

  @override
  String get diagConsentFailed =>
      'Não foi possível guardar a preferência de diagnósticos. A recolha está desativada nesta sessão; verifique o armazenamento e tente novamente.';

  @override
  String get diagConsentRevoked =>
      'Os diagnósticos foram desativados. Este relatório já não está disponível.';

  @override
  String get timelineEndFadeLabel => 'Fade no final da sequência';

  @override
  String get timelineEndFadeOff => 'Desativado (final atual)';

  @override
  String get timelineEndFadeHelp =>
      'Aplica fade à mistura completa no final natural. Limites antecipados mantêm o fade existente. Deixe espaço depois dos sinais de despertar, das varreduras Focus e dos sons de transição.';

  @override
  String get timelineEndFadeRange =>
      'O fade final deve durar entre 1 e 300 segundos.';

  @override
  String get timelineEndFadeLong =>
      'O fade final é maior que a duração da sequência.';

  @override
  String get timelineEndFadeSignalOverlap =>
      'O fade final se sobrepõe a um sinal de despertar ou uma varredura Focus. Reduza o fade ou adicione um bloco posterior.';

  @override
  String get timelineEndFadeTransitionOverlap =>
      'O fade final se sobrepõe a um som de transição. Reduza o fade ou adicione um bloco posterior.';

  @override
  String segBedMeasuredLength(String duration) {
    return 'Duração da base incluída: $duration';
  }

  @override
  String segBedRemainingLength(String duration) {
    return 'Disponível a partir do início selecionado: $duration';
  }

  @override
  String get segBedHoldLoops =>
      'A espera excede a duração da base. Ela será repetida.';

  @override
  String get segBedHoldEnds =>
      'A espera excede a duração da base. A base terminará antes.';

  @override
  String get segBedCompactExceeds =>
      'A espera excede o áudio compacto incluído. Restaure a base completa ou reduza a espera se necessário.';

  @override
  String get helpPlayFavorites =>
      'Em Ouvir, abra Favoritas para ver juntas as gravações oficiais, as sequências personalizadas salvas e as favoritas de Reprodução rápida. Use o coração na gravação oficial ou em Criar → Sessões salvas para adicionar ou remover uma favorita. Ao abrir uma favorita, você confere os detalhes; a reprodução não começa e a sequência em edição não muda. As favoritas ficam no dispositivo e seguem as categorias de backup correspondentes.';

  @override
  String get helpTelevisionTitle => 'Android TV e Google TV';

  @override
  String get helpTelevisionNavigation =>
      'Em um dispositivo Android TV ou Google TV compatível, use as setas do controle remoto para destacar os controles e o botão central ou de seleção para ativá-los. Para cima e para baixo mudam de controle; para a esquerda e para a direita ajustam o controle de volume ou posição em foco. Voltar retorna à tela anterior. Se o Visualizador opcional ocultar os controles em tela cheia, pressione uma seta ou Selecionar para mostrá-los.';

  @override
  String get helpTelevisionStorage =>
      'Use Ouvir para gravações oficiais e Reprodução rápida, e Biblioteca para itens salvos. Baixe as gravações ou bases Focus desejadas enquanto estiver conectado e use o áudio salvo offline. Algumas TVs não têm seletor de arquivos do sistema nem microfone. A importação, a escolha de arquivos de backup e a gravação dependem desses recursos; o áudio salvo ou baixado continua disponível. Use fones de ouvido estéreo se a TV oferecer suporte e faça o Teste estéreo antes da prática. Uma instalação para iPhone ou iPad não é um app para Apple TV.';

  @override
  String get helpTimelineEndFade =>
      'O fade no final da sequência reduz suavemente toda a mistura no final natural. Limites antecipados mantêm o fade existente. Deixe espaço depois dos sinais de despertar, das varreduras Focus e dos sons de transição. As bases dos novos blocos se repetem por padrão; o editor mostra a duração incluída e a disponível a partir do início selecionado, para você decidir se deve repetir ou deixar a base terminar. As opções salvas não mudam.';

  @override
  String get timelineLinkedEditor => 'Editor de blocos vinculados';

  @override
  String get timelineLinkedConvertHelp =>
      'Converter esta sequência em definições e posições vinculadas? Os blocos existentes permanecem independentes; adicione usos vinculados de forma explícita. Nada é salvo até salvar a sequência.';

  @override
  String get timelineLinkedContinue => 'Continuar';

  @override
  String get timelineLinkedActive =>
      'O modo vinculado está ativo. Edite o conteúdo, os tempos de cada posição e as junções no editor de blocos vinculados.';

  @override
  String get timelineLinkedEditContent => 'Editar conteúdo compartilhado';

  @override
  String timelineLinkedSharedEdit(int count) {
    return 'Esta definição tem $count usos vinculados. Editar seu conteúdo altera todos; faça uma cópia independente para editar apenas um.';
  }

  @override
  String get timelineLinkedCopyPreset => 'Copiar definição de bloco salvo';

  @override
  String get timelineLinkedOrderChange => 'Alterar a ordem de reprodução';

  @override
  String timelineLinkedRemoveJoins(int count) {
    return 'Esta alteração remove $count junções cujas posições não são mais adjacentes. Elas não serão transferidas automaticamente para outro par.';
  }

  @override
  String get timelineLinkedKeep => 'Manter arranjo vinculado';

  @override
  String get timelineLinkedHelp =>
      'As definições contêm o conteúdo. Cada posição vinculada tem sua duração e sinal de saída; cada par adjacente tem sua transição, fade e varredura Focus.';

  @override
  String get timelineLinkedDefinitions => 'Definições de blocos';

  @override
  String get timelineLinkedNewDefinition => 'Nova definição reutilizável';

  @override
  String timelineLinkedUses(int count) {
    return 'Usos vinculados: $count';
  }

  @override
  String get timelineLinkedAddOccurrence => 'Adicionar posição vinculada';

  @override
  String get timelineLinkedDeleteDefinition => 'Excluir definição sem uso';

  @override
  String get timelineLinkedEditTiming => 'Editar duração da posição';

  @override
  String get timelineLinkedClone => 'Fazer cópia independente';

  @override
  String timelineLinkedJoinTo(String title) {
    return 'Junção com $title';
  }

  @override
  String get timelineLinkedEditJoin => 'Editar junção';

  @override
  String get timelineLinkedInherit => 'Usar padrão da sequência';

  @override
  String get timelineLinkedExplicitFade => 'Duração específica do fade';

  @override
  String get timelineLinkedFadeRange =>
      'De 0,25 a 10 segundos. Auto usa o comportamento de junção existente.';

  @override
  String get helpLinkedTimeline =>
      'Abra o editor de blocos vinculados em Criar → Sequência. Os blocos existentes permanecem independentes após a conversão. Adicione ocorrências vinculadas para reutilizar o conteúdo com durações diferentes e faça uma cópia independente antes de alterar apenas um uso. A transição se aplica somente ao par adjacente ordenado; ao reordenar, ela pode ser removida após a confirmação. Novos blocos com base sonora repetem por padrão; as escolhas salvas não mudam. Salve a sequência para manter o arranjo ou exporte uma sessão portátil; versões antigas não aceitam arranjos vinculados.';

  @override
  String get timelineLinkedKeepTiming => 'Manter duração';

  @override
  String get timelineLinkedKeepJoin => 'Manter transição';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => 'Corrija primeiro os campos destacados.';

  @override
  String get fjLocalBed => 'Fundo de áudio próprio';

  @override
  String get fjOperationFailed =>
      'Não foi possível concluir esta operação da jornada.';

  @override
  String get fjPreparationFailed =>
      'Não foi possível preparar este componente. Selecione ou grave uma narração local.';

  @override
  String get fjInvalidTime => 'Informe uma duração válida em segundos.';

  @override
  String get fjChoose => 'Selecionar';

  @override
  String get fjPreparationChoice => 'Opção de preparação';

  @override
  String get fjPreparationMode => 'Modo de preparação';

  @override
  String get fjGuided => 'Narração guiada';

  @override
  String get fjSilent => 'Intervalo silencioso';

  @override
  String get fjResolveShared => 'Configurar a narração compartilhada exata';

  @override
  String get fjSharedUnavailable =>
      'Não há uma fonte compartilhada admitida para esta opção e idioma. Selecione ou grave uma narração local.';

  @override
  String get fjRecordLocal => 'Gravar narração local';

  @override
  String get fjNeedsNarration =>
      'Selecione ou grave uma narração para esta etapa.';

  @override
  String get fjMissingNarration => 'A narração selecionada está ausente';

  @override
  String get fjLocalNarration => 'Selecionar ou substituir narração local';

  @override
  String get fjGuidedDuration =>
      'Duração em segundos (em branco: segue a narração)';

  @override
  String get fjDurationSeconds => 'Duração em segundos';

  @override
  String get fjNotSaved => 'não salvo localmente';

  @override
  String get fjUnavailableBed => 'O fundo selecionado não está disponível';

  @override
  String get fjMoveEarlier => 'Mover para antes';

  @override
  String get fjMoveLater => 'Mover para depois';

  @override
  String get fjRemoveHold => 'Remover etapa';

  @override
  String get fjLevel => 'Nível Focus';

  @override
  String get fjSleep20 => 'Bloco explícito de sono Focus 20; sem fundo Focus.';

  @override
  String get fjNoCatalogBed =>
      'Não há um fundo verificado para este nível. Selecione um fundo próprio ou altere o nível.';

  @override
  String get fjBed => 'Fundo ou variante exatos';

  @override
  String get fjExperimentalAccept => 'Escolho este perfil experimental.';

  @override
  String get fjBedGain => 'Volume do fundo';

  @override
  String get fjSweep => 'Movimento estéreo para o próximo bloco';

  @override
  String get fjSweepEligibility =>
      'Movimento estéreo direcional opcional, independente do fundo. Requer tempo suficiente de transição.';

  @override
  String get fjHoldSeconds => 'Duração da etapa em segundos';

  @override
  String get fjLimit =>
      'Limite total em segundos (zero usa a jornada completa)';

  @override
  String get fjFade => 'Transição do fundo em segundos (em branco: automático)';

  @override
  String get fjBackground => 'Ambiente de fundo';

  @override
  String get fjNone => 'Nenhum';

  @override
  String get fjTransitionCue => 'Sinal no início da transição';

  @override
  String get fjEnding => 'Finalização';

  @override
  String get fjEndingUnchanged => 'Sem sinal de despertar adicional';

  @override
  String get fjLeaveAsleep => 'Permanecer dormindo';

  @override
  String get fjWakeC1 => 'Despertar com C1';

  @override
  String get fjWakingSeconds => 'Duração do sinal de despertar em segundos';

  @override
  String get fjTitle => 'Criar uma jornada Focus';

  @override
  String get fjName => 'Nome da jornada';

  @override
  String get fjNameRequired => 'Informe um nome para a jornada.';

  @override
  String get fjPreparation => 'Preparação';

  @override
  String get fjPreparationHelp =>
      'A preparação guiada completa é a opção inicial. Selecione uma narração real ou personalize cada etapa explicitamente.';

  @override
  String get fjProgression => 'Progressão Focus sem guia';

  @override
  String get fjTarget => 'Nível Focus de destino';

  @override
  String get fjUseProgression => 'Usar a progressão sugerida';

  @override
  String get fjAddHold => 'Adicionar etapa';

  @override
  String get fjCustomLevel => 'Nível de etapa definido pelo usuário (1–99)';

  @override
  String get fjAddCustomHold => 'Adicionar etapa personalizada';

  @override
  String get fjSaveDraft => 'Salvar rascunho editável';

  @override
  String get fjReview => 'Revisar jornada';

  @override
  String get fjReviewReady => 'A linha do tempo revisada está pronta.';

  @override
  String get fjSecondsUnit => 's';

  @override
  String get fjTotal => 'Duração de reprodução';

  @override
  String get fjContinue => 'Continuar com a linha do tempo revisada';

  @override
  String get fjPartBodyComfort => 'Acomodar-se';

  @override
  String get fjPartPreparation => 'Caixa de transmutação';

  @override
  String get fjPartRelaxation => 'Relaxamento';

  @override
  String get fjPartResonantTuning => 'Sintonia ressonante';

  @override
  String get fjPartEnergyBall => 'Bola de energia';

  @override
  String get fjPartFocusTen => 'Entrada em Focus 10';

  @override
  String get fjOptionFull => 'Completa';

  @override
  String get fjOptionShort => 'Breve';

  @override
  String get fjOptionReminder => 'Lembrete';

  @override
  String get fjOptionOff => 'Omitir';

  @override
  String get fjBackgroundWhite => 'Ruído branco';

  @override
  String get fjBackgroundPink => 'Ruído rosa';

  @override
  String get fjBackgroundBrown => 'Ruído marrom';

  @override
  String get fjBackgroundRain => 'Chuva';

  @override
  String get fjBackgroundOcean => 'Oceano';

  @override
  String get fjCueChime => 'Sino suave';

  @override
  String get fjCueGong => 'Gongo';

  @override
  String get fjJourneysTitle => 'Jornadas Focus';

  @override
  String get fjNewJourney => 'Nova jornada Focus';

  @override
  String get fjImportJourney => 'Importar jornada editável';

  @override
  String get fjExportJourney => 'Exportar receita editável';

  @override
  String get fjRemoveJourney => 'Excluir jornada salva';

  @override
  String get fjConfirmRemove =>
      'Excluir apenas este rascunho editável? O áudio e as linhas do tempo salvas permanecerão.';

  @override
  String get fjEmptyJourneys => 'Ainda não há jornadas Focus editáveis salvas.';

  @override
  String get fjSaveImported => 'Salvar rascunho importado';

  @override
  String get fjImportReview =>
      'Revise a preparação importada e a ordem Focus. O áudio local deve estar disponível e verificado antes da revisão ou reprodução.';

  @override
  String get fjLocalReferencesOnly =>
      'O JSON editável contém apenas escolhas e referências de áudio. Não inclui áudio nem inicia a reprodução.';

  @override
  String get fjSaved => 'Jornada editável salva.';

  @override
  String get fjExported => 'Receita editável exportada.';

  @override
  String get fjCancelled => 'Operação cancelada.';

  @override
  String get fjInvalidRecipe =>
      'Não foi possível ler ou salvar esta receita de jornada editável.';

  @override
  String get fjSourceVerificationFailed =>
      'Uma fonte de áudio está ausente ou foi alterada. Restaure a fonte local exata antes de continuar.';

  @override
  String get fjSharedChoiceUnavailable =>
      'As gravações compartilhadas exatas não estão prontas. Grave os textos ausentes ou selecione uma narração local.';

  @override
  String get fjReviewInvalid =>
      'Confira o áudio local, as gravações compartilhadas exatas, as durações, transições e a finalização antes da revisão.';

  @override
  String fjMissingBed(int level) {
    return 'Selecione o fundo Focus $level exato antes de reproduzir. Nenhum outro fundo será usado no lugar.';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return 'Selecione ou grave uma narração real para $part, ou escolha explicitamente silêncio ou omissão.';
  }

  @override
  String get fjFileType => 'Receita de jornada Focus OCF';

  @override
  String get fjCueAllJoins =>
      'O sinal escolhido toca nas junções da linha do tempo, incluindo a preparação.';

  @override
  String get cfTitle => 'Criar uma função OCF personalizada';

  @override
  String get cfShelf => 'Funções OCF personalizadas';

  @override
  String get cfNew => 'Nova função personalizada';

  @override
  String get cfImport => 'Importar receita de função';

  @override
  String get cfExport => 'Exportar receita de função';

  @override
  String get cfEmpty => 'Ainda não há funções personalizadas salvas.';

  @override
  String get cfCommunity =>
      'Função personalizada ou comunitária, não oficial do OCF.';

  @override
  String get cfTextOnly =>
      'A receita contém suas palavras e comandos exatos, não gravações, caminhos locais nem o estado de aprendizado oficial. Revise antes de compartilhar.';

  @override
  String get cfSourceUnavailable =>
      'O modelo inicial exato para o idioma ou a revisão deste roteiro não está disponível. Você pode revisar ou exportar a receita de texto; a gravação permanece indisponível.';

  @override
  String get cfSaveRevision => 'Salvar esta nova revisão separadamente';

  @override
  String get cfAlreadySaved => 'Esta revisão exata já está salva.';

  @override
  String get cfRevisionNotice =>
      'Esta função tem outra revisão salva. Salvar esta mantém as revisões existentes.';

  @override
  String get cfRecipeSaved => 'Receita de função salva.';

  @override
  String get cfRecipeExported => 'Receita de função exportada.';

  @override
  String get cfFileType => 'Receita JSON de função OCF personalizada';

  @override
  String get cfEdit => 'Editar o texto da função';

  @override
  String get cfPrepare => 'Preparar gravações da função personalizada';

  @override
  String get cfReview => 'Revisar função';

  @override
  String get cfName => 'Nome da função';

  @override
  String get cfDescription => 'Descrição (opcional)';

  @override
  String get cfCues => 'Comandos da função';

  @override
  String get cfAddCue => 'Adicionar comando';

  @override
  String get cfRemoveCue => 'Remover comando';

  @override
  String get cfCueRole => 'Finalidade ou papel do comando';

  @override
  String get cfDisplayCue => 'Comando exibido';

  @override
  String get cfSpokenCue => 'Comando falado';

  @override
  String get cfPronunciation => 'Pronúncia (opcional)';

  @override
  String get cfUsedIn => 'Usado nestas seções';

  @override
  String get cfOrderedSections => 'Blocos padrão da sessão em ordem';

  @override
  String get cfSave => 'Salvar receita de função';

  @override
  String get cfInvalidDraft =>
      'Verifique o nome, os três roteiros e os campos e referências dos comandos.';

  @override
  String get cfFileFailed =>
      'Não foi possível abrir, verificar ou exportar esta receita de função. As receitas salvas não foram alteradas.';

  @override
  String get cfSaveBeforeRecording =>
      'Salve a receita de função revisada antes de gravar qualquer parte.';

  @override
  String get cfInvalidTake =>
      'A gravação está faltando ou não pôde ser verificada';

  @override
  String get cfRefresh => 'Atualizar gravações';

  @override
  String get cfSaveFailed => 'Não foi possível salvar a revisão da função.';

  @override
  String get cfReadOnly => 'Revisar o texto da receita';

  @override
  String get cfScriptLanguage => 'Idioma do roteiro';

  @override
  String get cfImportReview =>
      'Revise o roteiro exato, a revisão de origem e os comandos antes de salvar. A importação nunca inicia a reprodução.';

  @override
  String get cfPreparationDefault => 'Usar a preparação guiada padrão';

  @override
  String get cfPreparationCustom => 'Personalizar a preparação desta sessão';

  @override
  String get cfPreparationHelp =>
      'As alterações substituem, em vez de repetir, a preparação padrão. A abertura, o corpo e o encerramento permanecem inalterados.';

  @override
  String get cfPrepReview => 'Revisar preparação';

  @override
  String get cfPrepReady => 'A preparação verificada está pronta.';

  @override
  String get cfPrepUse => 'Usar a preparação revisada';

  @override
  String get cfPrepSessionOnly =>
      'Esta escolha afeta apenas a sessão montada; a receita de texto compartilhada mantém o modelo padrão. Mantenha guiada a entrada em Focus 10.';

  @override
  String get cfHelpTemplates =>
      'Em Criar, escolha Criar uma função OCF personalizada para fornecer nome, abertura, corpo, encerramento e comandos. Revise os blocos padrão, salve a receita de texto e grave as palavras necessárias. Os textos compartilhados podem reutilizar gravações exatas aceitas. Prepare a orientação padrão ou personalize-a explicitamente para a sessão montada, escolha sons locais de Focus 10 e 11 e um encerramento, depois revise na linha do tempo. As funções personalizadas são independentes do aprendizado oficial. Exporte ou importe a receita de texto revisada da coleção de funções personalizadas; o áudio e a sessão montada usam opções de exportação separadas.';

  @override
  String get fjHelpTemplates =>
      'Em Criar, escolha Criar uma jornada Focus. Comece com a preparação guiada completa, ajuste cada componente e escolha uma sequência ordenada de etapas Focus sem orientação e suas durações. A narração e os sons locais exatos devem estar disponíveis antes da revisão. Níveis não disponíveis exigem um som próprio escolhido explicitamente; outro nível nunca é substituído. Salve jornadas editáveis e revise, importe ou exporte a receita JSON da coleção. Continue de uma jornada revisada para o editor comum da linha do tempo. O movimento estéreo personalizado funciona com qualquer fundo escolhido; não é uma transição de frequência verificada. Fundos baixados que correspondem ao catálogo podem ser selecionados como predefinições após confirmar sua identidade exata. A preparação guiada acompanha, por padrão, a duração da narração selecionada; escolha deliberadamente uma duração fixa ou ajuste a duração à voz para voltar ao cálculo automático. Uma etapa ascendente pode incluir narração opcional de contagem e tempo de contagem em silêncio antes da transição ou do movimento estéreo. Grave ou selecione a narração; o texto editável não gera áudio. Uma etapa não pode usar ao mesmo tempo essa indicação e um lembrete periódico. Novos blocos de preparação guiada pré-selecionam a base exata de Focus 10: a fonte numerada ou a única variante exata já disponível localmente; remova ou substitua se desejar. Grave narração local com as palavras reais e orientações de ritmo separadas. A Bola de energia é a preparação OCF centrada no coração, distinta de REBAL. As gravações da jornada são narrações, não afirmações.';

  @override
  String get fjPreparationBed => 'Fundo sonoro da preparação';

  @override
  String get fjPreparationBedHelp =>
      'Opcional: um fundo Focus do catálogo define o seu nível verificado. Um fundo próprio não tem um nível Focus verificado. O fundo repete-se sob a narração.';

  @override
  String get fjPickNarrationFile => 'Escolher ficheiro de narração';

  @override
  String get fjPickBedFile => 'Escolher ficheiro de fundo sonoro';

  @override
  String get fjPreparationFileHelp =>
      'Os ficheiros selecionados são copiados para a biblioteca para reabrir e exportar sessões guardadas.';

  @override
  String get fjBedSources => 'Biblioteca / predefinições Focus';

  @override
  String get fjNarrationLibrary => 'Escolher narração da biblioteca';

  @override
  String get fjSweepNoAwakeJoin => 'O movimento precisa de um próximo bloco.';

  @override
  String get fjSweepShortJoin =>
      'Um varrimento exige 30 segundos antes da junção e 4 segundos na etapa seguinte.';

  @override
  String get fjSweepOverlap =>
      'Este varrimento sobrepõe-se ao anterior. Prolongue a etapa ou use uma transição normal.';

  @override
  String get fjSweepReviewBlocked =>
      'Revisão em pausa: corrija os varrimentos estéreo destacados ou use transições normais.';

  @override
  String get fjUseRegularTransition => 'Usar transição normal';

  @override
  String get fjUseRegularTransitions =>
      'Usar transições normais para varrimentos incompatíveis';

  @override
  String get fjUseVerifiedPreset =>
      'Usar a predefinição correspondente do catálogo (verificada na revisão)';

  @override
  String get fjPrepDurationFit =>
      'Aumente a duração desta preparação ou deixe em branco para seguir a narração.';

  @override
  String get fjHoldReviewSource =>
      'Verifique o fundo, nível, duração e varrimento desta etapa.';

  @override
  String get segUserSweep => 'Movimento estéreo personalizado';

  @override
  String get segUserSweepOff => 'Desativado';

  @override
  String get segUserSweepUp => 'Movimento ascendente';

  @override
  String get segUserSweepDown => 'Movimento descendente';

  @override
  String get segUserSweepHelp =>
      'Textura estéreo direcional opcional, independente do áudio selecionado. Não é uma transição de frequência verificada. Começa 30 segundos antes da junção e desaparece nos primeiros 4 segundos do próximo bloco.';

  @override
  String get fjMatchingCatalogAudio => 'Áudio correspondente do catálogo';

  @override
  String get fjLegacySelected => 'Seleção anterior';

  @override
  String get fjLegacySourceHelp =>
      'Esta seleção anterior é mantida, mas não é oferecida para novas escolhas neste campo. Substitua ou remova se não for a desejada.';

  @override
  String get fjClearNarration => 'Remover narração selecionada';

  @override
  String get fjClearBed => 'Remover fundo selecionado';

  @override
  String get audioSourceLibrary => 'Biblioteca';

  @override
  String get audioSourcePresets => 'Predefinições';

  @override
  String get audioSourceFile => 'Arquivo';

  @override
  String get audioSourceChooseFile => 'Escolher arquivo';

  @override
  String get audioSourceNone => 'Nenhum (sem áudio)';

  @override
  String get audioSourceNotSelected => 'Nenhum áudio selecionado';

  @override
  String get audioSourceLoading => 'Abrindo áudio…';

  @override
  String get audioImportValidating => 'Validando o arquivo…';

  @override
  String get audioImportDecoding => 'Decodificando o áudio localmente…';

  @override
  String get audioImportVerifying => 'Verificando o áudio decodificado…';

  @override
  String get audioImportSaving => 'Salvando na Biblioteca…';

  @override
  String get audioImportStorage =>
      'Não há espaço suficiente para o áudio decodificado. Libere espaço e tente novamente. A seleção anterior foi mantida.';

  @override
  String get audioImportRoleMismatch =>
      'Este áudio já está na Biblioteca com outra função. Escolha áudio para a função solicitada; a cópia existente foi mantida.';

  @override
  String get audioImportCancelling => 'Cancelando a importação…';

  @override
  String audioImportBytes(int amount) {
    return '$amount MiB processados';
  }

  @override
  String get audioSourceFailed =>
      'Não foi possível abrir o áudio. A seleção anterior foi mantida.';

  @override
  String get audioSourceUnavailable =>
      'Nenhuma fonte de áudio compatível está disponível.';

  @override
  String get audioSourceReplace => 'Substituir áudio';

  @override
  String get audioSourceRemove => 'Remover áudio';

  @override
  String get managedSourceImportHelp =>
      'Escolher um arquivo ou uma predefinição de gravação aqui mantém uma cópia local na Biblioteca, mesmo se você cancelar a edição depois. Arquivos compactados longos mostram o progresso local e podem ser cancelados. Os mesmos bytes e função reutilizam a cópia verificada, sem decodificar novamente.';

  @override
  String get localSourceTemporaryHelp =>
      'Escolher arquivo reproduz o áudio temporariamente sem adicioná-lo à Biblioteca. A seleção do arquivo é limpa quando a reprodução começa.';

  @override
  String segUserSweepNextInvalid(String block) {
    return 'Para o movimento estéreo após “$block”, adicione um bloco seguinte ou desative o movimento estéreo.';
  }

  @override
  String get reminderAppleInstruction =>
      'Em dispositivos Apple, as notificações mostram apenas um lembrete geral de prática. Toque em um deles para abrir suas verificações escolhidas no OCF.';

  @override
  String get reminderAppleBedtimeHelp =>
      'Tons curtos opcionais no horário escolhido. OCF não detecta o sono. As configurações de Foco, notificações e volume do sistema continuam valendo. O sistema pode atrasar ou pular um aviso.';

  @override
  String get reminderApplePreviewPolicy =>
      'As amostras usam a saída de áudio atual. Os avisos agendados usam as configurações de som e notificações da Apple.';

  @override
  String get reminderAppleDreamHelp =>
      'Uma notificação agendada com um tom curto. As configurações de Foco e notificações continuam valendo; o horário exato e o som não são garantidos.';

  @override
  String get reminderAppleSchedule =>
      'Os horários diários, de hora em hora e de dormir se repetem pelo relógio do dispositivo. As verificações aleatórias usam uma fila limitada (até 60 solicitações no total); abra o OCF regularmente para renová-la. As notificações podem chegar com o OCF fechado, conforme as configurações do sistema.';

  @override
  String get reminderAppleCustomUnsupported =>
      'O áudio personalizado de dormir ainda não pode ser agendado na Apple. Esta configuração importada não foi aplicada; seu backup e lembretes salvos permanecem inalterados.';

  @override
  String get reminderLinuxInstruction =>
      'As notificações do Linux mostram um lembrete geral de prática. Quando o ambiente de trabalho aceita ações, toque para abrir suas verificações escolhidas no OCF.';

  @override
  String get reminderLinuxBedtimeHelp =>
      'Lembretes breves opcionais no horário escolhido. OCF não detecta o sono. O ambiente de trabalho pode ignorar o som escolhido, atrasar ou pular um aviso.';

  @override
  String get reminderLinuxPreviewPolicy =>
      'As amostras de tons usam a saída de áudio atual se o utilitário local de som estiver disponível. O serviço de notificações do ambiente de trabalho decide se os lembretes agendados emitem som.';

  @override
  String get reminderLinuxDreamHelp =>
      'Uma notificação agendada no horário escolhido. O ambiente de trabalho controla o horário e o som; avisos podem ser perdidos ao sair da sessão, suspender ou desligar.';

  @override
  String get reminderLinuxSchedule =>
      'Os horários diários, de hora em hora e de dormir se repetem pelo relógio local. As verificações aleatórias usam uma fila limitada (até 60 solicitações no total); abra o OCF regularmente para renová-la. A entrega exige uma sessão de usuário ativa com um serviço de notificações.';

  @override
  String get reminderLinuxCustomUnsupported =>
      'O áudio personalizado de dormir ainda não pode ser agendado no Linux. Esta configuração importada não foi aplicada; o backup e os lembretes salvos permanecem inalterados.';

  @override
  String get reminderLinuxOptIn =>
      'Salvar lembretes ativados cria temporizadores locais de usuário do systemd. O OCF não precisa ficar aberto. Desative todos os lembretes e salve para remover os temporizadores, inclusive antes de desinstalar. Não é usado acesso de administrador nem rede.';

  @override
  String get reminderChecksOnOpen => 'Verificações ao abrir um lembrete';

  @override
  String get reminderWindowsUnavailable =>
      'Os lembretes de prática exigem a versão instalada do Windows Setup, registrada para notificações, e um serviço de notificações do Windows disponível. Cópias portáteis não registram lembretes.';

  @override
  String get reminderWindowsInstruction =>
      'As notificações do Windows mostram um lembrete geral de prática. Toque para abrir a página de prática correspondente e suas verificações escolhidas.';

  @override
  String get reminderWindowsBedtimeHelp =>
      'Lembretes breves opcionais no horário escolhido. OCF não detecta o sono. O Windows pode atrasar ou pular um aviso conforme as configurações de energia, Foco e notificações.';

  @override
  String get reminderWindowsTone =>
      'O Windows determina o som das notificações. Os tons incluídos e personalizados do OCF não são utilizados no Windows; a escolha de tom salva permanece nos ajustes portáteis.';

  @override
  String get reminderWindowsDreamHelp =>
      'Uma notificação do Windows agendada no horário escolhido. O sistema controla o som e a entrega; o aviso pode ser perdido se o computador estiver desligado.';

  @override
  String get reminderWindowsSchedule =>
      'O Windows agenda uma fila finita de até 18 dias, além de um lembrete único de sonho de até 30 dias. Abra o OCF regularmente para renová-la. As notificações podem chegar com OCF fechado; o Windows pode descartar avisos se o computador ficou desligado além da janela de entrega. Se estiverem bloqueadas, habilite o OCF nas configurações de notificações do Windows e salve novamente.';

  @override
  String get reminderWindowsCustomUnsupported =>
      'O áudio personalizado de dormir ainda não pode ser agendado no Windows. Esta configuração importada não foi aplicada; o backup e os lembretes salvos permanecem inalterados.';

  @override
  String get reminderWindowsSaving =>
      'Salvando lembretes do Windows. Uma programação extensa pode levar um minuto ou mais. Aguarde o resultado antes de salvar novamente.';

  @override
  String get reminderLibraryToneHelp =>
      'Escolha um som ambiente ou uma gravação completa independente da Biblioteca (0,05–8 segundos, até 2 MiB), um tom incluído ou um arquivo WAV, MP3, FLAC, M4A ou OGG compatível. Gravações de narração aceitas, bases Focus e áudio de pacotes não são fontes válidas da Biblioteca. O OCF prepara uma cópia local suave para o sinal; o áudio da Biblioteca permanece intacto. A prévia não ativa os lembretes; salve para aplicar.';

  @override
  String get reminderLibraryToneEmpty =>
      'Não há clipes curtos compatíveis na Biblioteca. Você pode usar uma predefinição ou escolher um arquivo.';

  @override
  String get reminderBedtimePresetOnly =>
      'Esta plataforma oferece apenas os tons noturnos incluídos. Sons personalizados da Biblioteca e arquivos não podem ser agendados aqui.';

  @override
  String get reminderLinuxSessionUnavailable =>
      'O barramento padrão de notificações da sessão de usuário não está disponível. Não é possível salvar novos horários. Se o gerenciador de usuário estiver em execução, desative todos os lembretes e salve para remover os temporizadores existentes do OCF.';

  @override
  String get fjCountTitle =>
      'Narração de contagem crescente antes da transição';

  @override
  String get fjCountHelp =>
      'A narração pessoal opcional e o tempo de contagem em silêncio são acrescentados a esta etapa. A base sonora continua; a transição ocorre após a contagem.';

  @override
  String get fjCountWording =>
      'Texto para leitura (editável; sem áudio gerado)';

  @override
  String get fjCountWait => 'Tempo de contagem em silêncio (segundos)';

  @override
  String get fjCountPairChanged =>
      'Esta instrução de contagem não corresponde mais à transição. Desative-a e configure-a novamente.';

  @override
  String get fjCountIntervalConflict =>
      'Desative o lembrete de intervalo ou a instrução de contagem desta etapa.';

  @override
  String get fjCountMissing =>
      'Selecione ou grave uma narração local própria para esta instrução de contagem.';

  @override
  String get fjCountTooShort =>
      'Prolongue esta etapa para que a instrução de contagem caiba entre as transições.';

  @override
  String get fjCountAdded => 'Tempo adicional';

  @override
  String fjCountPrompt(int from, int to) {
    return 'Por favor, conte lentamente de $from a $to.';
  }

  @override
  String get fjRecordPreparationPacing =>
      'Orientação de gravação (não leia): Leia no seu ritmo e faça pausas entre os parágrafos. O texto serve para sua gravação local, não é uma faixa oficial. O texto traduzido é provisório.';

  @override
  String get fjRecordCountPacing =>
      'Orientação de gravação (não leia): Diga cada número devagar, com uma pausa confortável.';

  @override
  String get fjRecordTuningPacing =>
      'Orientação de gravação (não leia): Deixe tempo para respirar ou cantarolar confortavelmente entre a abertura e o encerramento.';

  @override
  String get fjRecordNoSource =>
      'Não há texto de autoria disponível para este idioma e opção. Grave sua própria narração; nenhum texto de origem é atribuído.';

  @override
  String get fjRecordRoleConflict =>
      'Este áudio exato já tem outra função na sua Biblioteca. Seu rascunho foi mantido. Grave outra tomada sem alterar o trecho existente.';

  @override
  String get directUpdateHistoryIncomplete =>
      'O histórico completo da atualização não está disponível; exibindo apenas as notas disponíveis.';

  @override
  String get directUpdateOtherNotes => 'Notas de manutenção e repetidas';

  @override
  String get clRecentChanges => 'Alterações recentes para usuários';

  @override
  String directUpdateChangesSince(String version) {
    return 'Alterações desde $version';
  }
}

/// The translations for Portuguese, as used in Brazil (`pt_BR`).
class AppLocalizationsPtBr extends AppLocalizationsPt {
  AppLocalizationsPtBr() : super('pt_BR');

  @override
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Verificando a gravação $currentString de $totalString';
  }

  @override
  String get libraryTelevisionPickerUnavailable =>
      'Esta TV não tem um seletor de arquivos do sistema. Use um item salvo na biblioteca ou áudio OCF baixado.';

  @override
  String get diagIntro =>
      'Os diagnósticos ficam desativados por padrão. Se você os ativar, o OCF mantém um pequeno registro local de ações e códigos de falha do aplicativo. Não inclui títulos, gravações, configurações, caminhos de arquivos ou erros brutos. Nada é enviado automaticamente. Desativá-los interrompe a coleta e a revisão de relatórios. Você pode limpar os eventos salvos a qualquer momento.';

  @override
  String get sharedVoiceLoadFailed =>
      'Não foi possível verificar suas gravações salvas. Tente novamente.';

  @override
  String get sharedVoiceRecordFailed =>
      'Não foi possível abrir o gravador. Suas gravações salvas não foram alteradas.';

  @override
  String get sharedVoiceDone => 'Concluir por agora';

  @override
  String get sharedVoiceRetry => 'Tentar novamente';

  @override
  String sharedVoiceProgress(int ready, int total) {
    return '$ready de $total gravações compartilhadas prontas';
  }

  @override
  String sharedVoiceRecordNext(String label) {
    return 'Gravar a seguir: $label';
  }

  @override
  String get sharedVoiceComplete =>
      'Todas as gravações compartilhadas padrão estão prontas.';

  @override
  String get sharedVoiceHowTo =>
      'Grave estas instruções padrão uma vez e reutilize-as em Funções pessoais. Grave quantas quiser e volte quando quiser. Os roteiros específicos de cada função ficam no editor.';

  @override
  String get sharedVoiceIndividual =>
      'Ver instruções compartilhadas individuais';

  @override
  String get sharedVoiceAccepted => 'Gravação aceita pronta';

  @override
  String get sharedVoiceMissing => 'Falta uma gravação';

  @override
  String sharedVoicePromptNumber(int number) {
    return 'Instrução compartilhada $number';
  }

  @override
  String get backupChooseDestination => 'Escolher onde salvar';

  @override
  String get backupChoosingDestination => 'Abrindo o seletor para salvar…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return 'O backup contém $sessions sessões e $takes gravações de voz reutilizáveis.';
  }

  @override
  String backupSavedAt(String name, String location) {
    return '$name foi salvo e verificado. Local: $location.';
  }

  @override
  String get directUpdateTitle => 'Atualizações do app';

  @override
  String get directUpdateAutomatic => 'Verificar atualizações automaticamente';

  @override
  String get directUpdateNotifications => 'Mostrar notificações de atualização';

  @override
  String get directUpdateCheck => 'Verificar agora';

  @override
  String get directUpdateChecking => 'Verificando atualizações…';

  @override
  String get directUpdateCurrent =>
      'Nenhuma atualização compatível foi encontrada.';

  @override
  String get directUpdateCheckFailed =>
      'Não foi possível verificar atualizações. Tente novamente.';

  @override
  String get directUpdateLinkFailed => 'Não foi possível abrir o link.';

  @override
  String get directUpdatePreferencesFailed =>
      'Não foi possível carregar ou salvar as configurações de atualização.';

  @override
  String get directUpdateRetry => 'Tentar novamente';

  @override
  String directUpdateAvailable(String version) {
    return 'A versão $version está disponível';
  }

  @override
  String directUpdateSize(String size) {
    return 'Tamanho do download: $size';
  }

  @override
  String directUpdateMiB(String amount) {
    return '$amount MiB';
  }

  @override
  String directUpdateKiB(String amount) {
    return '$amount KiB';
  }

  @override
  String get directUpdateNotesMissing =>
      'As notas desta versão não estão disponíveis.';

  @override
  String directUpdateWhatsNew(String version) {
    return 'Novidades da versão $version';
  }

  @override
  String get directUpdateReleaseHistory => 'Histórico de versões no GitHub';

  @override
  String get directUpdateRelease => 'Abrir a versão no GitHub';

  @override
  String get directUpdateClose => 'Fechar';

  @override
  String get directUpdateOffline =>
      'Não foi possível acessar o GitHub. Verifique sua conexão e tente novamente.';

  @override
  String get directUpdateRateLimited =>
      'O GitHub está limitando as verificações de atualização. Tente de novo mais tarde.';

  @override
  String get directInstallStart => 'Baixar atualização verificada';

  @override
  String get directInstallCancel => 'Cancelar download';

  @override
  String get directInstallCancelling => 'Cancelando…';

  @override
  String get directInstallVerifying => 'Verificando o APK baixado…';

  @override
  String directInstallDownloading(String percent) {
    return 'Baixando atualização… $percent';
  }

  @override
  String get directInstallConfirmAndroid =>
      'O Android vai pedir que você confirme a atualização. Você pode cancelar nessa tela.';

  @override
  String get directInstallFailed =>
      'Não foi possível preparar a atualização. Tente novamente ou abra a versão no GitHub.';

  @override
  String get directInstallNotAllowed =>
      'O Android não autorizou o OCF Preview como fonte de instalação. Nada foi instalado. Você pode abrir a versão no GitHub.';

  @override
  String get directInstallSaveDownloads => 'Salvar APK verificado em Downloads';

  @override
  String get directInstallSavedDownloads =>
      'APK verificado salvo em Downloads. Abra Downloads no app Arquivos e toque no APK para solicitar a atualização. O Android ainda exige sua confirmação.';

  @override
  String get directInstallOpenDownloads => 'Abrir Downloads';

  @override
  String get directInstallDownloadsFailed =>
      'Não foi possível abrir Downloads. Abra o app Arquivos e selecione Downloads.';

  @override
  String get directInstallCheckingPermission =>
      'Verificando a permissão de instalação do Android…';

  @override
  String get directInstallCheckPermission => 'Verificar a permissão novamente';

  @override
  String get directInstallPermissionHint =>
      'Nas configurações do Android, permita instalações desta fonte e volte aqui. O Android ainda solicitará sua confirmação da atualização.';

  @override
  String get directInstallOpenSettings =>
      'Abrir configurações de instalação do Android';

  @override
  String get directInstallSourceReady =>
      'O Android agora permite que o OCF Preview solicite a instalação. Toque em Baixar atualização verificada para continuar.';

  @override
  String get directInstallSettingsFailed =>
      'Não foi possível abrir as configurações de instalação do Android. Você pode abrir a versão no GitHub.';

  @override
  String get directInstallInvalid =>
      'O pacote não passou na verificação. Nada foi instalado.';

  @override
  String get directInstallCancelled => 'Download da atualização cancelado.';

  @override
  String get labsVisualSource => 'Fonte visual';

  @override
  String get labsVisualSourceAudio => 'Áudio (padrão)';

  @override
  String get labsVisualSourceIndependent =>
      'Sinal independente (silencioso, sem vínculo com Focus)';

  @override
  String get labsVisualSourceFlow => 'Fluxo suave (silencioso)';

  @override
  String get labsVisualSourceReference =>
      'Referência de perfil Focus (lenta, sem sincronização de fase)';

  @override
  String get labsVisualSourceMeasured => 'Estéreo medido (experimental)';

  @override
  String get labsMeasuredUnavailable =>
      'A análise medida não está disponível nesta versão.';

  @override
  String get labsMeasuredWaiting =>
      'Aguardando quatro segundos de áudio estéreo contínuo…';

  @override
  String get labsMeasuredAmbiguous =>
      'Medição estéreo incerta. Nenhuma camada medida é usada.';

  @override
  String get labsMeasuredMultiple =>
      'Foram medidos vários pares estéreo distintos. Escolha uma camada para acompanhar.';

  @override
  String get labsMeasuredLayerLost =>
      'A camada escolhida deixou de ser confiável. Escolha uma camada novamente quando estiver disponível.';

  @override
  String get labsMeasuredChooseLayer => 'Escolher camada medida';

  @override
  String get labsMeasuredFallback =>
      'Movimento visual independente (sem medição nem vínculo com Focus).';

  @override
  String get labsMeasuredNoSignal => 'Não foi medido um par estéreo confiável.';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return 'Candidato: esquerda $left Hz, direita $right Hz, diferença $difference Hz.';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return 'Possível modulação de amplitude: $rate Hz.';
  }

  @override
  String get playbackEffectsTitle => 'Efeito de áudio detectado';

  @override
  String get playbackEffectsSpatial =>
      'O áudio espacial está ativado nesta saída.';

  @override
  String get playbackEffectsMono => 'O áudio mono está ativado.';

  @override
  String get playbackEffectsRecommendation =>
      'Para usar o OCF, desative esses efeitos para preservar os canais esquerdo e direito originais.';

  @override
  String get playbackEffectsContinue => 'Reproduzir mesmo assim';

  @override
  String settingsLocationSemantics(String path) {
    return 'Localização: $path';
  }

  @override
  String get reminderCustomEditTitle => 'Editar teste personalizado';

  @override
  String get reminderCustomEditorHelp =>
      'Escolha um teste seguro, que você possa fazer sem força nem risco. O texto personalizado fica neste dispositivo. O Android controla se os detalhes das notificações aparecem na tela de bloqueio.';

  @override
  String get reminderCustomNameLabel => 'Nome do teste';

  @override
  String get reminderCustomPromptLabel => 'O que testar';

  @override
  String get reminderCustomUse => 'Usar este teste';

  @override
  String get reminderCustomInvalid =>
      'Digite um nome curto e uma instrução de uma linha para o teste.';

  @override
  String get diagAndroidExitInfo =>
      'No Android 11 ou posterior, a revisão do relatório pode incluir encerramentos recentes do OCF registrados pelo sistema somente desde a última ativação. Não inclui rastros brutos.';

  @override
  String get diagAndroidExitHeading =>
      'Encerramentos recentes do aplicativo registrados pelo Android desde a ativação:';

  @override
  String get diagAndroidExitNone =>
      'Não foram registrados encerramentos recentes do aplicativo correspondentes.';

  @override
  String get diagEnable => 'Ativar diagnósticos';

  @override
  String get diagConsentFailed =>
      'Não foi possível salvar a preferência de diagnósticos. A coleta está desativada nesta sessão; verifique o armazenamento e tente novamente.';

  @override
  String get diagConsentRevoked =>
      'Os diagnósticos foram desativados. Este relatório não está mais disponível.';

  @override
  String get helpTelevisionTitle => 'Android TV e Google TV';

  @override
  String get helpTelevisionNavigation =>
      'Em um dispositivo Android TV ou Google TV compatível, use as setas do controle remoto para destacar os controles e o botão central ou de seleção para ativá-los. Para cima e para baixo mudam de controle; para a esquerda e para a direita ajustam o controle de volume ou posição em foco. Voltar retorna à tela anterior. Se o Visualizador opcional ocultar os controles em tela cheia, pressione uma seta ou Selecionar para mostrá-los.';

  @override
  String get helpTelevisionStorage =>
      'Use Ouvir para gravações oficiais e Reprodução rápida, e Biblioteca para itens salvos. Baixe as gravações ou bases Focus desejadas enquanto estiver conectado e use o áudio salvo offline. Algumas TVs não têm seletor de arquivos do sistema nem microfone. A importação, a escolha de arquivos de backup e a gravação dependem desses recursos; o áudio salvo ou baixado continua disponível. Use fones de ouvido estéreo se a TV oferecer suporte e faça o Teste estéreo antes da prática. Uma instalação para iPhone ou iPad não é um app para Apple TV.';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => 'Corrija primeiro os campos destacados.';

  @override
  String get fjLocalBed => 'Fundo de áudio próprio';

  @override
  String get fjOperationFailed =>
      'Não foi possível concluir esta operação da jornada.';

  @override
  String get fjPreparationFailed =>
      'Não foi possível preparar este componente. Selecione ou grave uma narração local.';

  @override
  String get fjInvalidTime => 'Informe uma duração válida em segundos.';

  @override
  String get fjChoose => 'Selecionar';

  @override
  String get fjPreparationChoice => 'Opção de preparação';

  @override
  String get fjPreparationMode => 'Modo de preparação';

  @override
  String get fjGuided => 'Narração guiada';

  @override
  String get fjSilent => 'Intervalo silencioso';

  @override
  String get fjResolveShared => 'Configurar a narração compartilhada exata';

  @override
  String get fjSharedUnavailable =>
      'Não há uma fonte compartilhada admitida para esta opção e idioma. Selecione ou grave uma narração local.';

  @override
  String get fjRecordLocal => 'Gravar narração local';

  @override
  String get fjNeedsNarration =>
      'Selecione ou grave uma narração para esta etapa.';

  @override
  String get fjMissingNarration => 'A narração selecionada está ausente';

  @override
  String get fjLocalNarration => 'Selecionar ou substituir narração local';

  @override
  String get fjGuidedDuration =>
      'Duração em segundos (em branco: segue a narração)';

  @override
  String get fjDurationSeconds => 'Duração em segundos';

  @override
  String get fjNotSaved => 'não salvo localmente';

  @override
  String get fjUnavailableBed => 'O fundo selecionado não está disponível';

  @override
  String get fjMoveEarlier => 'Mover para antes';

  @override
  String get fjMoveLater => 'Mover para depois';

  @override
  String get fjRemoveHold => 'Remover etapa';

  @override
  String get fjLevel => 'Nível Focus';

  @override
  String get fjSleep20 => 'Bloco explícito de sono Focus 20; sem fundo Focus.';

  @override
  String get fjNoCatalogBed =>
      'Não há um fundo verificado para este nível. Selecione um fundo próprio ou altere o nível.';

  @override
  String get fjBed => 'Fundo ou variante exatos';

  @override
  String get fjExperimentalAccept => 'Escolho este perfil experimental.';

  @override
  String get fjBedGain => 'Volume do fundo';

  @override
  String get fjSweep => 'Movimento estéreo para o próximo bloco';

  @override
  String get fjSweepEligibility =>
      'Movimento estéreo direcional opcional, independente do fundo. Requer tempo suficiente de transição.';

  @override
  String get fjHoldSeconds => 'Duração da etapa em segundos';

  @override
  String get fjLimit =>
      'Limite total em segundos (zero usa a jornada completa)';

  @override
  String get fjFade => 'Transição do fundo em segundos (em branco: automático)';

  @override
  String get fjBackground => 'Ambiente de fundo';

  @override
  String get fjNone => 'Nenhum';

  @override
  String get fjTransitionCue => 'Sinal no início da transição';

  @override
  String get fjEnding => 'Finalização';

  @override
  String get fjEndingUnchanged => 'Sem sinal de despertar adicional';

  @override
  String get fjLeaveAsleep => 'Permanecer dormindo';

  @override
  String get fjWakeC1 => 'Despertar com C1';

  @override
  String get fjWakingSeconds => 'Duração do sinal de despertar em segundos';

  @override
  String get fjTitle => 'Criar uma jornada Focus';

  @override
  String get fjName => 'Nome da jornada';

  @override
  String get fjNameRequired => 'Informe um nome para a jornada.';

  @override
  String get fjPreparation => 'Preparação';

  @override
  String get fjPreparationHelp =>
      'A preparação guiada completa é a opção inicial. Selecione uma narração real ou personalize cada etapa explicitamente.';

  @override
  String get fjProgression => 'Progressão Focus sem guia';

  @override
  String get fjTarget => 'Nível Focus de destino';

  @override
  String get fjUseProgression => 'Usar a progressão sugerida';

  @override
  String get fjAddHold => 'Adicionar etapa';

  @override
  String get fjCustomLevel => 'Nível de etapa definido pelo usuário (1–99)';

  @override
  String get fjAddCustomHold => 'Adicionar etapa personalizada';

  @override
  String get fjSaveDraft => 'Salvar rascunho editável';

  @override
  String get fjReview => 'Revisar jornada';

  @override
  String get fjReviewReady => 'A linha do tempo revisada está pronta.';

  @override
  String get fjSecondsUnit => 's';

  @override
  String get fjTotal => 'Duração de reprodução';

  @override
  String get fjContinue => 'Continuar com a linha do tempo revisada';

  @override
  String get fjPartBodyComfort => 'Acomodar-se';

  @override
  String get fjPartPreparation => 'Caixa de transmutação';

  @override
  String get fjPartRelaxation => 'Relaxamento';

  @override
  String get fjPartResonantTuning => 'Sintonia ressonante';

  @override
  String get fjPartEnergyBall => 'Bola de energia';

  @override
  String get fjPartFocusTen => 'Entrada em Focus 10';

  @override
  String get fjOptionFull => 'Completa';

  @override
  String get fjOptionShort => 'Breve';

  @override
  String get fjOptionReminder => 'Lembrete';

  @override
  String get fjOptionOff => 'Omitir';

  @override
  String get fjBackgroundWhite => 'Ruído branco';

  @override
  String get fjBackgroundPink => 'Ruído rosa';

  @override
  String get fjBackgroundBrown => 'Ruído marrom';

  @override
  String get fjBackgroundRain => 'Chuva';

  @override
  String get fjBackgroundOcean => 'Oceano';

  @override
  String get fjCueChime => 'Sino suave';

  @override
  String get fjCueGong => 'Gongo';

  @override
  String get fjJourneysTitle => 'Jornadas Focus';

  @override
  String get fjNewJourney => 'Nova jornada Focus';

  @override
  String get fjImportJourney => 'Importar jornada editável';

  @override
  String get fjExportJourney => 'Exportar receita editável';

  @override
  String get fjRemoveJourney => 'Excluir jornada salva';

  @override
  String get fjConfirmRemove =>
      'Excluir apenas este rascunho editável? O áudio e as linhas do tempo salvas permanecerão.';

  @override
  String get fjEmptyJourneys => 'Ainda não há jornadas Focus editáveis salvas.';

  @override
  String get fjSaveImported => 'Salvar rascunho importado';

  @override
  String get fjImportReview =>
      'Revise a preparação importada e a ordem Focus. O áudio local deve estar disponível e verificado antes da revisão ou reprodução.';

  @override
  String get fjLocalReferencesOnly =>
      'O JSON editável contém apenas escolhas e referências de áudio. Não inclui áudio nem inicia a reprodução.';

  @override
  String get fjSaved => 'Jornada editável salva.';

  @override
  String get fjExported => 'Receita editável exportada.';

  @override
  String get fjCancelled => 'Operação cancelada.';

  @override
  String get fjInvalidRecipe =>
      'Não foi possível ler ou salvar esta receita de jornada editável.';

  @override
  String get fjSourceVerificationFailed =>
      'Uma fonte de áudio está ausente ou foi alterada. Restaure a fonte local exata antes de continuar.';

  @override
  String get fjSharedChoiceUnavailable =>
      'As gravações compartilhadas exatas não estão prontas. Grave os textos ausentes ou selecione uma narração local.';

  @override
  String get fjReviewInvalid =>
      'Confira o áudio local, as gravações compartilhadas exatas, as durações, transições e a finalização antes da revisão.';

  @override
  String fjMissingBed(int level) {
    return 'Selecione o fundo Focus $level exato antes de reproduzir. Nenhum outro fundo será usado no lugar.';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return 'Selecione ou grave uma narração real para $part, ou escolha explicitamente silêncio ou omissão.';
  }

  @override
  String get fjFileType => 'Receita de jornada Focus OCF';

  @override
  String get fjCueAllJoins =>
      'O sinal escolhido toca nas junções da linha do tempo, incluindo a preparação.';

  @override
  String get cfTitle => 'Criar uma função OCF personalizada';

  @override
  String get cfShelf => 'Funções OCF personalizadas';

  @override
  String get cfNew => 'Nova função personalizada';

  @override
  String get cfImport => 'Importar receita de função';

  @override
  String get cfExport => 'Exportar receita de função';

  @override
  String get cfEmpty => 'Ainda não há funções personalizadas salvas.';

  @override
  String get cfCommunity =>
      'Função personalizada ou comunitária, não oficial do OCF.';

  @override
  String get cfTextOnly =>
      'A receita contém suas palavras e comandos exatos, não gravações, caminhos locais nem o estado de aprendizado oficial. Revise antes de compartilhar.';

  @override
  String get cfSourceUnavailable =>
      'O modelo inicial exato para o idioma ou a revisão deste roteiro não está disponível. Você pode revisar ou exportar a receita de texto; a gravação permanece indisponível.';

  @override
  String get cfSaveRevision => 'Salvar esta nova revisão separadamente';

  @override
  String get cfAlreadySaved => 'Esta revisão exata já está salva.';

  @override
  String get cfRevisionNotice =>
      'Esta função tem outra revisão salva. Salvar esta mantém as revisões existentes.';

  @override
  String get cfRecipeSaved => 'Receita de função salva.';

  @override
  String get cfRecipeExported => 'Receita de função exportada.';

  @override
  String get cfFileType => 'Receita JSON de função OCF personalizada';

  @override
  String get cfEdit => 'Editar o texto da função';

  @override
  String get cfPrepare => 'Preparar gravações da função personalizada';

  @override
  String get cfReview => 'Revisar função';

  @override
  String get cfName => 'Nome da função';

  @override
  String get cfDescription => 'Descrição (opcional)';

  @override
  String get cfCues => 'Comandos da função';

  @override
  String get cfAddCue => 'Adicionar comando';

  @override
  String get cfRemoveCue => 'Remover comando';

  @override
  String get cfCueRole => 'Finalidade ou papel do comando';

  @override
  String get cfDisplayCue => 'Comando exibido';

  @override
  String get cfSpokenCue => 'Comando falado';

  @override
  String get cfPronunciation => 'Pronúncia (opcional)';

  @override
  String get cfUsedIn => 'Usado nestas seções';

  @override
  String get cfOrderedSections => 'Blocos padrão da sessão em ordem';

  @override
  String get cfSave => 'Salvar receita de função';

  @override
  String get cfInvalidDraft =>
      'Verifique o nome, os três roteiros e os campos e referências dos comandos.';

  @override
  String get cfFileFailed =>
      'Não foi possível abrir, verificar ou exportar esta receita de função. As receitas salvas não foram alteradas.';

  @override
  String get cfSaveBeforeRecording =>
      'Salve a receita de função revisada antes de gravar qualquer parte.';

  @override
  String get cfInvalidTake =>
      'A gravação está faltando ou não pôde ser verificada';

  @override
  String get cfRefresh => 'Atualizar gravações';

  @override
  String get cfSaveFailed => 'Não foi possível salvar a revisão da função.';

  @override
  String get cfReadOnly => 'Revisar o texto da receita';

  @override
  String get cfScriptLanguage => 'Idioma do roteiro';

  @override
  String get cfImportReview =>
      'Revise o roteiro exato, a revisão de origem e os comandos antes de salvar. A importação nunca inicia a reprodução.';

  @override
  String get cfPreparationDefault => 'Usar a preparação guiada padrão';

  @override
  String get cfPreparationCustom => 'Personalizar a preparação desta sessão';

  @override
  String get cfPreparationHelp =>
      'As alterações substituem, em vez de repetir, a preparação padrão. A abertura, o corpo e o encerramento permanecem inalterados.';

  @override
  String get cfPrepReview => 'Revisar preparação';

  @override
  String get cfPrepReady => 'A preparação verificada está pronta.';

  @override
  String get cfPrepUse => 'Usar a preparação revisada';

  @override
  String get cfPrepSessionOnly =>
      'Esta escolha afeta apenas a sessão montada; a receita de texto compartilhada mantém o modelo padrão. Mantenha guiada a entrada em Focus 10.';

  @override
  String get cfHelpTemplates =>
      'Em Criar, escolha Criar uma função OCF personalizada para fornecer nome, abertura, corpo, encerramento e comandos. Revise os blocos padrão, salve a receita de texto e grave as palavras necessárias. Os textos compartilhados podem reutilizar gravações exatas aceitas. Prepare a orientação padrão ou personalize-a explicitamente para a sessão montada, escolha sons locais de Focus 10 e 11 e um encerramento, depois revise na linha do tempo. As funções personalizadas são independentes do aprendizado oficial. Exporte ou importe a receita de texto revisada da coleção de funções personalizadas; o áudio e a sessão montada usam opções de exportação separadas.';

  @override
  String get fjHelpTemplates =>
      'Em Criar, escolha Criar uma jornada Focus. Comece com a preparação guiada completa, ajuste cada componente e escolha uma sequência ordenada de etapas Focus sem orientação e suas durações. A narração e os sons locais exatos devem estar disponíveis antes da revisão. Níveis não disponíveis exigem um som próprio escolhido explicitamente; outro nível nunca é substituído. Salve jornadas editáveis e revise, importe ou exporte a receita JSON da coleção. Continue de uma jornada revisada para o editor comum da linha do tempo. O movimento estéreo personalizado funciona com qualquer fundo escolhido; não é uma transição de frequência verificada. Fundos baixados que correspondem ao catálogo podem ser selecionados como predefinições após confirmar sua identidade exata. A preparação guiada acompanha, por padrão, a duração da narração selecionada; escolha deliberadamente uma duração fixa ou ajuste a duração à voz para voltar ao cálculo automático. Uma etapa ascendente pode incluir narração opcional de contagem e tempo de contagem em silêncio antes da transição ou do movimento estéreo. Grave ou selecione a narração; o texto editável não gera áudio. Uma etapa não pode usar ao mesmo tempo essa indicação e um lembrete periódico. Novos blocos de preparação guiada pré-selecionam a base exata de Focus 10: a fonte numerada ou a única variante exata já disponível localmente; remova ou substitua se desejar. Grave narração local com as palavras reais e orientações de ritmo separadas. A Bola de energia é a preparação OCF centrada no coração, distinta de REBAL. As gravações da jornada são narrações, não afirmações.';

  @override
  String get fjPreparationBed => 'Fundo sonoro da preparação';

  @override
  String get fjPreparationBedHelp =>
      'Opcional: um fundo Focus do catálogo define seu nível verificado. Um fundo próprio não tem um nível Focus verificado. O fundo se repete sob a narração.';

  @override
  String get fjPickNarrationFile => 'Escolher arquivo de narração';

  @override
  String get fjPickBedFile => 'Escolher arquivo de fundo sonoro';

  @override
  String get fjPreparationFileHelp =>
      'Os arquivos selecionados são copiados para a biblioteca para reabrir e exportar sessões salvas.';

  @override
  String get fjBedSources => 'Biblioteca / predefinições Focus';

  @override
  String get fjNarrationLibrary => 'Escolher narração da biblioteca';

  @override
  String get fjSweepNoAwakeJoin => 'O movimento precisa de um próximo bloco.';

  @override
  String get fjSweepShortJoin =>
      'Uma varredura exige 30 segundos antes da junção e 4 segundos na próxima etapa.';

  @override
  String get fjSweepOverlap =>
      'Esta varredura se sobrepõe à anterior. Aumente a etapa ou use uma transição normal.';

  @override
  String get fjSweepReviewBlocked =>
      'Revisão em pausa: corrija as varreduras estéreo destacadas ou use transições normais.';

  @override
  String get fjUseRegularTransition => 'Usar transição normal';

  @override
  String get fjUseRegularTransitions =>
      'Usar transições normais para varreduras incompatíveis';

  @override
  String get fjUseVerifiedPreset =>
      'Usar a predefinição correspondente do catálogo (verificada na revisão)';

  @override
  String get fjPrepDurationFit =>
      'Aumente a duração desta preparação ou deixe em branco para seguir a narração.';

  @override
  String get fjHoldReviewSource =>
      'Confira o fundo, nível, duração e varredura desta etapa.';

  @override
  String get segUserSweep => 'Movimento estéreo personalizado';

  @override
  String get segUserSweepOff => 'Desativado';

  @override
  String get segUserSweepUp => 'Movimento ascendente';

  @override
  String get segUserSweepDown => 'Movimento descendente';

  @override
  String get segUserSweepHelp =>
      'Textura estéreo direcional opcional, independente do áudio selecionado. Não é uma transição de frequência verificada. Começa 30 segundos antes da junção e desaparece nos primeiros 4 segundos do próximo bloco.';

  @override
  String get fjMatchingCatalogAudio => 'Áudio correspondente do catálogo';

  @override
  String get fjLegacySelected => 'Seleção anterior';

  @override
  String get fjLegacySourceHelp =>
      'Esta seleção anterior é mantida, mas não é oferecida para novas escolhas neste campo. Substitua ou remova se não for a desejada.';

  @override
  String get fjClearNarration => 'Remover narração selecionada';

  @override
  String get fjClearBed => 'Remover fundo selecionado';

  @override
  String segUserSweepNextInvalid(String block) {
    return 'Para o movimento estéreo após “$block”, adicione um bloco seguinte ou desative o movimento estéreo.';
  }

  @override
  String get directUpdateHistoryIncomplete =>
      'O histórico completo da atualização não está disponível; exibindo apenas as notas disponíveis.';

  @override
  String get directUpdateOtherNotes => 'Notas de manutenção e repetidas';

  @override
  String get clRecentChanges => 'Alterações recentes para usuários';

  @override
  String directUpdateChangesSince(String version) {
    return 'Alterações desde $version';
  }
}
