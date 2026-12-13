// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get tabPlay => 'Escuchar';

  @override
  String get tabLibrary => 'Biblioteca';

  @override
  String get tabCreate => 'Crear';

  @override
  String get tabSettings => 'Ajustes';

  @override
  String get listenHeading => 'Escuchar';

  @override
  String get listenDescription =>
      'Elige una grabación oficial de OCF y empieza a escuchar.';

  @override
  String get checkStereo => 'Comprobar el audio izquierdo y derecho';

  @override
  String get hideStereoTip => 'Ocultar el consejo de estéreo';

  @override
  String get browseOfficial => 'Explorar grabaciones oficiales';

  @override
  String get playTabPaths =>
      'Usa la Biblioteca para escuchar tus audios o Crear para preparar una sesión personalizada.';

  @override
  String get personalPractice => 'Práctica personal';

  @override
  String get affirmations => 'Afirmaciones';

  @override
  String get myMorning => 'Mi mañana';

  @override
  String get newToOcf => '¿Es la primera vez que usas OCF?';

  @override
  String get quickTourDescription =>
      'Descubre dónde escuchar, crear y cambiar los ajustes.';

  @override
  String get takeQuickTour => 'Hacer un recorrido breve';

  @override
  String get dismiss => 'Cerrar';

  @override
  String get realityChecks => 'Comprobaciones de realidad';

  @override
  String get addAudio => 'Añadir WAV, FLAC o MP3';

  @override
  String get trimAudio => 'Abrir audio para recortar';

  @override
  String get addSyntheticReference => 'Añadir referencia estéreo sintética';

  @override
  String get officialAudio => 'Audio oficial de OCF';

  @override
  String get templateRecordings => 'Grabaciones de plantillas';

  @override
  String get libraryEmpty => 'Aquí aparece el audio que importes o grabes.';

  @override
  String get createDescription =>
      'Mezcla un fondo sonoro con tu audio, crea una línea de tiempo o abre una sesión guardada.';

  @override
  String get customMix => 'Mezcla personalizada';

  @override
  String get buildMix => 'Crear una mezcla personalizada';

  @override
  String get buildTimeline => 'Crear una línea de tiempo para la sesión';

  @override
  String get playLocal => 'Reproducir audio local o ruido';

  @override
  String get buildPersonalFunction => 'Crear una función personal';

  @override
  String get acceptedTakesTitle => 'Manage accepted takes';

  @override
  String get acceptedTakesHelp =>
      'Unassign a take to stop reusing it for that prompt. The recording stays in your Library, and sessions that already use it are unchanged.';

  @override
  String get acceptedTakesEmpty => 'No accepted takes to manage.';

  @override
  String get acceptedTakeUnavailable => 'Recording unavailable';

  @override
  String acceptedTakePrompt(String prompt, String locale) {
    return 'Prompt: $prompt · $locale';
  }

  @override
  String get acceptedTakeWording => 'Show recorded wording';

  @override
  String get acceptedTakeUnassign => 'Unassign take';

  @override
  String get acceptedTakeUnassignTitle => 'Unassign this take?';

  @override
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  ) {
    return 'Stop using “$title” for the $prompt prompt ($locale)? The recording and existing sessions will stay.';
  }

  @override
  String get acceptedTakeUnassigned =>
      'Take unassigned. Your recording and sessions are unchanged.';

  @override
  String get acceptedTakeUnassignFailed =>
      'Could not unassign this take. Review the current assignment and try again.';

  @override
  String get acceptedTakeCancel => 'Cancel';

  @override
  String get acceptedTakeRetry => 'Retry loading accepted takes';

  @override
  String get sharedVoice => 'Configurar la voz compartida';

  @override
  String get recordClip => 'Grabar un fragmento de voz';

  @override
  String get importExportSession => 'Importar o exportar una sesión';

  @override
  String get openQuickTour => 'Abrir el recorrido breve';

  @override
  String get listeningHelp => 'Ayuda para escuchar';

  @override
  String get appearance => 'Apariencia';

  @override
  String get appTheme => 'Tema de la aplicación';

  @override
  String get systemTheme => 'Sistema';

  @override
  String get lightTheme => 'Claro';

  @override
  String get darkTheme => 'Oscuro';

  @override
  String get themeDescription =>
      'La opción Sistema sigue el tema claro u oscuro de tu dispositivo.';

  @override
  String get stereoCheck => 'Prueba de estéreo';

  @override
  String get practiceReminders => 'Recordatorios de práctica';

  @override
  String get importWebsiteBackup => 'Importar copia de seguridad del sitio web';

  @override
  String get backupRestore =>
      'Copia de seguridad y restauración de la aplicación';

  @override
  String get manageStorage => 'Administrar almacenamiento local';

  @override
  String get openSessionPortability =>
      'Abrir opciones para importar y exportar sesiones';

  @override
  String get licenses => 'Licencias de código abierto';

  @override
  String get nowPlaying => 'En reproducción';

  @override
  String get backToBrowsing => 'Volver a explorar';

  @override
  String get preparingPlayback => 'Preparando la reproducción';

  @override
  String get playing => 'Reproduciendo';

  @override
  String get paused => 'En pausa';

  @override
  String get stopped => 'Detenido';

  @override
  String get timerEnded => 'Temporizador finalizado';

  @override
  String get decodeFailed =>
      'La reproducción se detuvo porque no se pudo decodificar una fuente.';

  @override
  String get localPlayback => 'Reproducción local';

  @override
  String get localPlaybackIntro =>
      'Audio local y ruido estéreo. No necesitas una cuenta ni conexión.';

  @override
  String get importingAudio => 'Importando audio…';

  @override
  String get sessionsPortability => 'Sesiones y portabilidad';

  @override
  String get mixLayers => 'Mezclar varias capas';

  @override
  String get saveMix => 'Guardar la mezcla como sesión con nombre';

  @override
  String get repeatRecording => 'Repetir toda la grabación';

  @override
  String get fadeSleep =>
      'Bajar el volumen antes de que termine el temporizador';

  @override
  String get stop => 'Detener';

  @override
  String get cancel => 'Cancelar';

  @override
  String get languageLabel => 'Idioma de la aplicación';

  @override
  String get systemLanguage => 'Usar idioma del dispositivo';

  @override
  String get languageHelp =>
      'Cambia los menús y controles traducidos de la aplicación. No cambia el idioma de las grabaciones ni el texto de las frases de activación.';

  @override
  String get languageLoadError =>
      'No se pudo leer el idioma guardado de la aplicación.';

  @override
  String get languageSaveError =>
      'No se pudo guardar el idioma de la aplicación. Inténtalo de nuevo.';

  @override
  String get couldNotSavePreference =>
      'No se pudo guardar esa preferencia. Inténtalo de nuevo.';

  @override
  String backToDestination(String destination) {
    return 'Volver a $destination';
  }

  @override
  String savedTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tomas guardadas',
      one: '1 toma guardada',
    );
    return '$_temp0';
  }

  @override
  String get guideIndexTitle => 'Guías de funciones';

  @override
  String get guideIndexButton => 'Guías y secuencias de funciones';

  @override
  String get guideHowTo => 'Cómo usar esta función';

  @override
  String get guideStackCue => 'Comando seleccionado para la secuencia';

  @override
  String get guidePrimaryCue => 'Activación principal';

  @override
  String get guideSecondaryCue => 'Comando secundario';

  @override
  String get guideStepsPending =>
      'No se han publicado pasos de activación para este comando.';

  @override
  String get guideStepsAbsent =>
      'No se indican pasos de activación. No deduzcas el procedimiento a partir del comando.';

  @override
  String get guideDuration => 'Uso y duración';

  @override
  String get guideAphantasia => 'Consejo para personas con afantasía';

  @override
  String get guidePreparationTitle => 'Aprendizaje de preparación';

  @override
  String get guidePreparationFirst => 'Primero, la preparación';

  @override
  String get guideOpenPreparation => 'Abrir Aprendizaje de preparación';

  @override
  String get guidePrior => 'Práctica previa opcional';

  @override
  String get guideEnergyPrior =>
      'Si ya la conoces, puedes usarla durante la Esfera de energía. También puedes aprender la Esfera de energía por separado.';

  @override
  String get guideRelated => 'Explorar prácticas relacionadas';

  @override
  String get guideNoRelated =>
      'No se indica ninguna práctica relacionada. Puedes elegir esta por separado.';

  @override
  String get guideRelatedOptional =>
      'Estos enlaces son sugerencias opcionales en un solo sentido, no requisitos previos.';

  @override
  String get guideChains => 'Secuencias de funciones';

  @override
  String get guideChainDescription =>
      'Secuencias opcionales. Puedes usar toda la secuencia o elegir prácticas individuales. Nada se reproduce automáticamente.';

  @override
  String get guideHistory => 'Historial de cambios de la función';

  @override
  String guideHistoryNotes(String revision) {
    return 'Hasta cinco revisiones del archivo fuente canónico, hasta $revision. No se incluyen los cambios antiguos o de archivos compartidos, y esto no confirma que se haya publicado una nueva grabación.';
  }

  @override
  String get guideNoHistory =>
      'No hay registros de cambios del código fuente para esta revisión.';

  @override
  String get guideOpenRecordings => 'Abrir las grabaciones disponibles';

  @override
  String get guideNoRecordings =>
      'El catálogo de esta aplicación no incluye ninguna grabación publicada.';

  @override
  String get guideAll => 'Todas las guías de funciones';

  @override
  String get guideEnglishProse =>
      'Algunos detalles de la guía están en inglés por ahora.';

  @override
  String get guideEnglishOnly =>
      'Esta guía todavía no está traducida. Se muestra en inglés.';

  @override
  String guideNumberedEntry(int index, String title) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return '$indexString. $title';
  }

  @override
  String get browseHelp =>
      'Reproduce la grabación más reciente de la lista o abre una sesión para ver ediciones anteriores y Smart Play. Guardar sin conexión conserva una copia.';

  @override
  String get browseRetryFormat =>
      'Volver a leer la preferencia de formato de audio';

  @override
  String get browseCatalogOpening => 'Abriendo el catálogo oficial';

  @override
  String get browseCatalogLoad => 'Cargar el catálogo oficial';

  @override
  String get browseCatalogRefresh => 'Actualizar el catálogo';

  @override
  String get browseEditionDownload => 'Descargar una edición completa';

  @override
  String get browseExternalPreparationLearned =>
      'La preparación oficial de Human Plus está marcada como aprendida';

  @override
  String get browseSearch => 'Buscar sesiones';

  @override
  String get browseFilter => 'Filtrar sesiones';

  @override
  String get browseSurprise => 'Sorpréndeme';

  @override
  String get browseLearnedDescription =>
      'Muestra la edición marcada más reciente de cada sesión.';

  @override
  String get browseUnlearnedDescription =>
      'Muestra las sesiones cuya última edición no está marcada como aprendida.';

  @override
  String get browseNoMatches =>
      'Ninguna sesión coincide con la búsqueda y el filtro.';

  @override
  String browseCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sesiones',
      one: '1 sesión',
    );
    return '$_temp0';
  }

  @override
  String get browseBack => 'Volver a las sesiones';

  @override
  String browsePlayLatest(String title) {
    return 'Reproducir la última edición de $title';
  }

  @override
  String browsePlayEdition(String title, String edition) {
    return 'Reproducir $title, edición $edition';
  }

  @override
  String get browseAll => 'Todas las sesiones';

  @override
  String get browseUnlearned => 'No aprendidas';

  @override
  String get browseLearned => 'Aprendidas';

  @override
  String get browseTodo => 'Pendientes';

  @override
  String get browseFavorites => 'Favoritas';

  @override
  String get browseNoListens => 'Sin escuchas completas';

  @override
  String get browseListenedOnce => 'Una escucha completa';

  @override
  String get browseListenedAgain => 'Dos o más escuchas completas';

  @override
  String get detailCuesAndPractice => 'Comandos y formas de practicar';

  @override
  String get detailCues => 'Comandos';

  @override
  String get detailEditionLabel => 'Edición de la grabación';

  @override
  String detailEditionIdentity(String edition, String locale, String voice) {
    return 'Edición $edition · $locale · $voice';
  }

  @override
  String get detailReadingFormat => 'Leyendo el formato de audio preferido…';

  @override
  String detailOriginal(String format, double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Grabación original · $format · $sizeString MB';
  }

  @override
  String detailFormatUnavailable(String format) {
    return 'Esta grabación no está disponible en $format. Puedes elegir otro formato publicado abajo.';
  }

  @override
  String detailSource(String revision) {
    return 'Revisión de origen $revision';
  }

  @override
  String get detailPlayOffline => 'Reproducir grabación sin conexión';

  @override
  String detailWillFetch(String format) {
    return 'Al reproducir se descargará $format, a menos que primero lo guardes para escuchar sin conexión.';
  }

  @override
  String detailPlaySavedFormat(String format) {
    return 'Reproducir el $format guardado';
  }

  @override
  String detailPlayPublishedFormat(String format) {
    return 'Reproducir el $format publicado';
  }

  @override
  String detailReadTranscript(String edition) {
    return 'Leer transcripción · edición $edition';
  }

  @override
  String get detailNoTranscript =>
      'La aplicación no tiene una transcripción verificada para esta grabación.';

  @override
  String get detailReleaseNotes => 'Notas de la versión de audio';

  @override
  String detailReleaseScope(String release) {
    return 'Versión de audio: $release. Estas notas corresponden a la versión, no necesariamente a esta función.';
  }

  @override
  String get detailNoReleaseNotes =>
      'La aplicación no tiene notas de la versión de audio para esta edición.';

  @override
  String detailSavedFormats(String formats) {
    return 'Guardado en este dispositivo: $formats.';
  }

  @override
  String get detailFavorite => 'Favorita';

  @override
  String get detailImportedLearned =>
      'Esta edición está marcada como aprendida en una biblioteca importada.';

  @override
  String get detailClearPersonalLearned =>
      'Clear Personal Function learned mark';

  @override
  String get detailClearPersonalLearnedTitle =>
      'Clear this Personal Function learned mark?';

  @override
  String detailClearPersonalLearnedConfirm(String title) {
    return 'Remove the Personal Function learned mark for “$title”? Other learned marks, listening history, recordings, and sessions will stay.';
  }

  @override
  String get detailClearPersonalLearnedCancel => 'Cancel';

  @override
  String get detailUnmarkLearned =>
      'Quitar la marca de aprendida de esta edición';

  @override
  String get detailMarkLearned => 'Marcar esta edición como aprendida';

  @override
  String get detailPlaybackActive =>
      'Detén la sesión actual para iniciar otra.';

  @override
  String get detailEditableCopy => 'Crear una copia editable';

  @override
  String get detailSmartSettings => 'Ajustes de Smart Play';

  @override
  String get detailCopyToFolder => 'Copiar grabación a una carpeta';

  @override
  String get detailKeepOffline => 'Guardar sin conexión';

  @override
  String detailVerifyFormat(String format) {
    return 'Verificar o volver a descargar $format';
  }

  @override
  String detailKeepFormat(String format) {
    return 'Guardar $format para escuchar sin conexión';
  }

  @override
  String detailKeepAlternate(String format) {
    return 'Guardar $format sin conexión en su lugar';
  }

  @override
  String get detailProgress => 'Progreso de la descarga oficial';

  @override
  String get transcriptTitle => 'Transcripción de la grabación';

  @override
  String get transcriptFailed =>
      'No se pudo cargar la transcripción verificada de esta edición. Comprueba la conexión y vuelve a intentarlo. No se usará otra edición en su lugar.';

  @override
  String get transcriptRetry => 'Volver a cargar la transcripción';

  @override
  String get transcriptProgress => 'Cargando la transcripción de esta edición';

  @override
  String get detailCopyTitle => 'Copiar grabación';

  @override
  String get detailCopyIntro =>
      'Elige el formato para esta copia. No cambiará tu preferencia de audio.';

  @override
  String get detailCopyFormat => 'Formato de la copia';

  @override
  String detailCopyNotPublished(String format) {
    return 'No se ha publicado esta grabación en $format.';
  }

  @override
  String detailCopyDownloadFirst(String format) {
    return 'Descarga y guarda el $format original para escuchar sin conexión. Luego elige dónde copiarlo.';
  }

  @override
  String detailCopyWithoutConversion(String format) {
    return 'Copia el $format original sin convertirlo.';
  }

  @override
  String get detailCopyChooseFolder => 'Elegir carpeta';

  @override
  String get detailCopyDownloadAndCopy => 'Descargar y copiar';

  @override
  String get offlineEditionTitle => 'Descargar una edición sin conexión';

  @override
  String get offlineEditionMissing =>
      'Carga el catálogo oficial para elegir una edición de las grabaciones.';

  @override
  String get offlineEditionAndroidIntro =>
      'Puedes usar otras aplicaciones mientras se descarga esta edición. Si Android detiene OCF o pierdes la conexión, vuelve a abrir OCF y reanuda con la misma edición y el mismo formato. Las grabaciones verificadas se reproducen sin internet.';

  @override
  String get offlineEditionBackgroundUnavailable =>
      'Android no pudo mantener la descarga activa. Vuelve a abrir OCF y reanuda la descarga; se conservan los datos descargados.';

  @override
  String get offlineEditionIntro =>
      'Elige una edición para guardar en OCF. Deja la aplicación abierta durante la descarga o ponla en pausa y reanúdala más tarde. Una vez verificadas, podrás reproducir sus grabaciones sin internet.';

  @override
  String get offlineEditionSelector => 'Edición de las grabaciones';

  @override
  String get offlineEditionFormat => 'Formato de las grabaciones originales';

  @override
  String offlineEditionInventory(String format, int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString grabaciones originales',
      one: '$countString grabación original',
    );
    return '$_temp0 ($format) · $size';
  }

  @override
  String offlineEditionFormatUnavailable(String format) {
    return 'No todas las grabaciones de esta edición están disponibles en $format. Elige otro formato para descargarla.';
  }

  @override
  String offlineEditionExtrasSize(String size) {
    return 'Reproducción inteligente y transcripciones · $size';
  }

  @override
  String offlineEditionTotalSize(String size) {
    return 'Tamaño total del paquete · $size';
  }

  @override
  String get offlineEditionTranscripts =>
      'Incluye las transcripciones publicadas correspondientes cuando están disponibles.';

  @override
  String get offlineEditionAddSmart => 'Añadir Smart Play';

  @override
  String get offlineEditionIncludeSmart => 'Incluir Smart Play';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Añade opciones de reproducción sin conexión solo en OCF. Deja la casilla sin marcar para descargar solo los originales y las transcripciones disponibles.';

  @override
  String get offlineEditionNoMp3Smart =>
      'Esta edición no ofrece reproducción inteligente en MP3. No se descargarán archivos FLAC de reproducción inteligente.';

  @override
  String get offlineEditionNoSmart =>
      'Esta edición no ofrece una descarga compatible con Smart Play.';

  @override
  String get offlineEditionSmartUnavailable =>
      'El inventario verificado de Smart Play de esta edición no está disponible en esta versión de la aplicación.';

  @override
  String get offlineEditionMetered =>
      'Permitir la descarga en una red de uso medido';

  @override
  String get offlineEditionMeteredHelp =>
      'Desactivado de forma predeterminada. Los datos móviles pueden descontarse de tu plan.';

  @override
  String get offlineEditionVerified => 'Descarga completa y verificada.';

  @override
  String get offlineEditionResume => 'Reanudar o reparar la edición';

  @override
  String get offlineEditionDownload => 'Descargar esta edición';

  @override
  String get offlineEditionPause => 'Pausar la descarga';

  @override
  String offlineEditionCopy(String format) {
    return 'Copiar las grabaciones $format a una carpeta';
  }

  @override
  String offlineEditionTranscriptSize(String size) {
    return 'Transcripciones · $size';
  }

  @override
  String get offlineEditionRemoveDownload =>
      'Eliminar la descarga de la edición';

  @override
  String get offlineEditionPausing =>
      'Pausando. Se conservarán los archivos completos.';

  @override
  String get offlineEditionPaused =>
      'Descarga en pausa. Puedes reanudarla sin volver a descargar los archivos completos.';

  @override
  String get offlineEditionInternet =>
      'Conéctate a una red con acceso a internet para continuar.';

  @override
  String get offlineEditionUnmetered =>
      'Usa una red sin medición de datos o permite la descarga en una red de uso medido.';

  @override
  String offlineEditionSpace(String size) {
    return 'No hay espacio libre suficiente. La descarga aún necesita unos $size, más espacio de trabajo.';
  }

  @override
  String get offlineEditionCheck =>
      'Verificando la edición y el espacio disponible…';

  @override
  String get offlineEditionConnectionChanged =>
      'La conexión cambió. Los archivos completos se conservaron. Reanuda la descarga en una red permitida.';

  @override
  String offlineEditionReady(String version) {
    return 'La edición $version está lista para usar sin conexión.';
  }

  @override
  String get offlineEditionFailed =>
      'La descarga se detuvo. Comprueba la conexión y el espacio libre y luego reanúdala. Los archivos completos se conservaron.';

  @override
  String offlineEditionRemoveTitle(String version) {
    return '¿Eliminar la edición $version?';
  }

  @override
  String get offlineEditionDownloadedHeading => 'Ediciones descargadas';

  @override
  String get offlineEditionRemoveHelp =>
      'Se eliminan las descargas de esta edición en la aplicación, incluidos ambos formatos, la reproducción inteligente y las transcripciones. Se conservan las grabaciones que guardaste por separado y las carpetas exportadas. Se conservan tus sesiones personalizadas, plantillas, grabaciones y otras ediciones.';

  @override
  String get offlineEditionKeep => 'Conservar';

  @override
  String get offlineEditionRemove => 'Eliminar edición';

  @override
  String get offlineEditionRemoved => 'Edición eliminada.';

  @override
  String get offlineEditionRemoveFailed =>
      'No se pudo eliminar esta edición. Detén la reproducción o las transferencias e inténtalo de nuevo.';

  @override
  String get offlineEditionCopyFailed =>
      'No se pudo copiar la edición. Comprueba la carpeta de destino y el espacio libre.';

  @override
  String offlineEditionTrack(int current, int total, String title) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Grabación $currentString de $totalString: $title';
  }

  @override
  String get offlineEditionSmartProgress =>
      'Guardando Smart Play para usar sin conexión';

  @override
  String get offlineEditionVerifiedProgress => 'Edición verificada';

  @override
  String get officialStatusCheckOffline =>
      'No se pudo comprobar la copia sin conexión.';

  @override
  String get officialStatusListFailed =>
      'No se pudo guardar el cambio en la lista. Inténtalo de nuevo.';

  @override
  String get officialStatusMissingCatalog =>
      'No hay un catálogo local disponible. Intenta cargar el catálogo oficial.';

  @override
  String officialStatusCheckRelease(String format) {
    return 'Comprobando la edición e iniciando la descarga en $format…';
  }

  @override
  String get officialStatusCheckCatalog => 'Comprobando el catálogo oficial…';

  @override
  String officialStatusDownloading(String format) {
    return 'Descargando el archivo $format verificado…';
  }

  @override
  String officialStatusSaved(String format) {
    return 'Archivo $format guardado para escuchar sin conexión.';
  }

  @override
  String get officialStatusCatalogCheckingGuides =>
      'Catálogo actualizado. Comprobando las guías de las sesiones…';

  @override
  String get officialStatusCatalogUpdated =>
      'Catálogo y guías actualizados. No se descargó audio.';

  @override
  String get officialStatusGuidesCancelled =>
      'Actualización de guías cancelada. Se conservaron las guías existentes.';

  @override
  String get officialStatusGuidesFailed =>
      'Catálogo actualizado. No se pudieron actualizar las guías de las sesiones.';

  @override
  String get officialStatusCancelled =>
      'Operación cancelada. Se conservó el audio sin conexión.';

  @override
  String get officialStatusReleaseFailed =>
      'No se pudo acceder a la edición oficial. Se conservó el audio sin conexión.';

  @override
  String get officialStatusReleaseInvalid =>
      'No se pudo verificar la edición oficial. Se conservó el audio sin conexión.';

  @override
  String get officialStatusEditionInvalid =>
      'No se pudieron abrir las ediciones sin conexión. Actualiza el catálogo oficial e inténtalo de nuevo.';

  @override
  String officialStatusVerifyingCopy(String format) {
    return 'Verificando el archivo $format guardado…';
  }

  @override
  String officialStatusCopyFailed(String format) {
    return 'No se pudo copiar el archivo $format. Comprueba la carpeta de destino y el espacio libre.';
  }

  @override
  String officialStatusCopyInvalid(String format) {
    return 'No se pudo verificar el archivo $format guardado. Vuelve a descargarlo antes de copiarlo.';
  }

  @override
  String officialStatusCopyOne(String name, String folder) {
    return 'Se copió $name en $folder.';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Se copiaron $countString archivos MP3 en $folder.';
  }

  @override
  String officialStatusCopyPartial(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Se copiaron $countString antes de que se detuviera la copia. Comprueba los archivos sin conexión, el acceso a la carpeta y el espacio libre. Puede haber un archivo incompleto en la carpeta elegida.';
  }

  @override
  String officialStatusPreparing(String format) {
    return 'Preparando el archivo $format…';
  }

  @override
  String officialStatusSavedInvalid(String format) {
    return 'No se pudo verificar el archivo $format guardado. No se inició ninguna descarga.';
  }

  @override
  String officialStatusDownloadingTemporary(String format) {
    return 'Descargando el archivo $format solo para esta reproducción…';
  }

  @override
  String get officialStatusPlaybackCancelled =>
      'Se canceló la descarga para reproducir.';

  @override
  String officialStatusPlaybackFailed(String format) {
    return 'No se pudo reproducir la grabación en $format. Comprueba la conexión o elige un formato guardado.';
  }

  @override
  String officialStatusPlaybackInvalid(String format) {
    return 'No se pudo verificar la grabación en $format. Intenta actualizar el catálogo o elige un formato guardado.';
  }

  @override
  String get officialStatusTemplateInvalid =>
      'No se pudo abrir una copia editable de esta grabación.';

  @override
  String helpTopic(String topic) {
    return 'Ayuda: $topic';
  }

  @override
  String get helpTitle => 'Ayuda para escuchar';

  @override
  String get helpBackSettings => 'Volver a Configuración';

  @override
  String get helpBackArticle => 'Volver a la página de ayuda anterior';

  @override
  String get helpLoadFailed => 'No se pudieron leer las guías incluidas.';

  @override
  String get helpIntro =>
      'Aprende a escuchar, usar Smart Play y crear sesiones en esta aplicación. Estas guías están disponibles sin conexión.';

  @override
  String get helpSearch => 'Buscar en la ayuda';

  @override
  String get helpReference => 'Referencia de OCF';

  @override
  String get helpNoMatch => 'No se encontraron secciones coincidentes.';

  @override
  String get helpOpenCreate => 'Abrir Crear';

  @override
  String get helpOpenOfficial =>
      'Explorar grabaciones oficiales en la aplicación';

  @override
  String get helpOpenStereo => 'Abrir la prueba de estéreo';

  @override
  String get helpOpenFailed => 'No se pudo abrir el sitio web.';

  @override
  String get helpWebsitePlayerNote =>
      'Esta referencia describe el reproductor del sitio web. En la aplicación, abre los ajustes de Smart Play en los detalles de una grabación compatible.';

  @override
  String get helpWebsiteSmartPlay => 'Referencia de Smart Play del sitio web';

  @override
  String get helpWebsiteOriginal => 'Abrir el original en el sitio web de OCF';

  @override
  String get helpEnglishGuideNotice =>
      'Por ahora, el texto de las guías y la búsqueda están en inglés.';

  @override
  String get helpTopicListen => 'primeros pasos';

  @override
  String get helpTopicPlayer => 'reproducción y temporizadores';

  @override
  String get helpTopicSmartPlay => 'Smart Play';

  @override
  String get helpTopicOffline => 'grabaciones oficiales y escucha sin conexión';

  @override
  String get helpTopicStereo => 'prueba de estéreo';

  @override
  String get helpTopicLibrary => 'tu biblioteca';

  @override
  String get helpTopicTrim => 'recorte de audio';

  @override
  String get helpTopicCreate => 'mezclas y líneas de tiempo';

  @override
  String get helpTopicVoices => 'grabación y voces reutilizables';

  @override
  String get helpTopicPractice => 'Afirmaciones y Mi mañana';

  @override
  String get helpTopicReminders => 'recordatorios de práctica';

  @override
  String get helpTopicReality => 'pruebas de realidad';

  @override
  String get helpTopicSessionFiles => 'archivos de sesión y exportaciones';

  @override
  String get helpTopicAppBackup =>
      'copia de seguridad y restauración de la aplicación';

  @override
  String get helpTopicWebsiteBackup =>
      'importación de la copia de seguridad del sitio';

  @override
  String get reminderBack => 'Volver a la página anterior';

  @override
  String get reminderRealityPage => 'Recordatorios de pruebas de realidad';

  @override
  String get reminderTitle => 'Recordatorios de práctica';

  @override
  String get reminderRealityPath => 'Prueba de realidad';

  @override
  String get reminderPath => 'Recordatorios';

  @override
  String get reminderPrivacy =>
      'Todos los recordatorios son opcionales. Se quedan en este dispositivo y no muestran tu texto personal en la pantalla de bloqueo.';

  @override
  String get reminderChecking => 'Comprobando recordatorios';

  @override
  String get reminderAndroidOnly =>
      'Por ahora, los recordatorios solo se pueden recibir en Android.';

  @override
  String get reminderAffirmation => 'Recordatorio diario de afirmaciones';

  @override
  String get reminderAffirmationTime => 'Hora de las afirmaciones';

  @override
  String get reminderMorning => 'Recordatorio diario de Mi mañana';

  @override
  String get reminderMorningTime => 'Hora de Mi mañana';

  @override
  String get reminderReality => 'Pruebas de realidad';

  @override
  String get reminderSafeCheck =>
      'Elige una prueba que puedas hacer con seguridad donde estés. Los recordatorios mostrarán sus instrucciones.';

  @override
  String get reminderChooseChecks => 'Elegir pruebas de realidad';

  @override
  String get reminderChecksPer => 'Pruebas por notificación';

  @override
  String get reminderAllChecks => 'Todas las pruebas seleccionadas';

  @override
  String reminderShuffle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Elegir $countString pruebas al azar';
  }

  @override
  String get reminderNotificationPreview => 'Vista previa de la notificación';

  @override
  String get reminderNotificationExample =>
      'Vista previa de la notificación (ejemplo)';

  @override
  String get reminderCadence => 'Frecuencia';

  @override
  String get reminderHourly => 'Cada hora';

  @override
  String get reminderRandom => 'A horas aleatorias';

  @override
  String get reminderDayStart => 'Inicio del período de pruebas';

  @override
  String get reminderDayEnd => 'Fin del período de pruebas';

  @override
  String get reminderRandomCount => 'Pruebas aleatorias al día';

  @override
  String get reminderQuietDay =>
      'No habrá pruebas de realidad fuera del horario diurno elegido.';

  @override
  String get reminderBedtime => 'Señales nocturnas';

  @override
  String get reminderEnableBedtime => 'Activar señales nocturnas';

  @override
  String get reminderBedtimeHelp =>
      'Tonos breves opcionales en el horario que elijas. OCF no detecta el sueño. Android puede retrasar u omitir una señal. Se aplican el volumen de notificaciones y el modo No molestar.';

  @override
  String get reminderBedtimeTone => 'Tono nocturno';

  @override
  String get reminderPreviewTone => 'Escuchar el tono';

  @override
  String get reminderPreviewPolicy =>
      'Las muestras usan el volumen multimedia y la salida de audio actual. Las señales programadas usan los ajustes de notificaciones de Android.';

  @override
  String get reminderBedtimeStart => 'Inicio del horario nocturno';

  @override
  String get reminderBedtimeEnd => 'Fin del horario nocturno';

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
  String get reminderCap => 'Máximo de señales por noche';

  @override
  String get reminderPair => 'Combinar con una prueba (opcional)';

  @override
  String get reminderNoPreference => 'Sin preferencia';

  @override
  String get reminderBedtimeQuiet =>
      'La primera señal se programa un intervalo después del inicio. No se reproduce ninguna señal al finalizar.';

  @override
  String get reminderDream => 'Recordatorio de sueños';

  @override
  String get reminderDreamOnce => 'Tono único para sueños';

  @override
  String get reminderDreamHelp =>
      'Reproduce un tono breve, sin repeticiones y sin necesidad de descartarlo. Se aplican los ajustes de volumen, notificaciones y No molestar del teléfono.';

  @override
  String get reminderChooseDate => 'Elegir fecha y hora';

  @override
  String get reminderDreamTone => 'Tono para sueños';

  @override
  String get reminderPrecise => 'Ajustes de alarmas exactas de Android';

  @override
  String get reminderDeliveryLate =>
      'Android puede entregar los recordatorios normales con retraso.';

  @override
  String get reminderRefill =>
      'Los recordatorios diarios y las pruebas de realidad se programan hasta con 18 días de antelación. Abre OCF para actualizarlos. Android puede retrasar los recordatorios normales.';

  @override
  String get reminderSave => 'Guardar recordatorios';

  @override
  String get reminderDeviceTone => 'Tono de notificación del dispositivo';

  @override
  String get reminderChime => 'Campanilla suave';

  @override
  String get reminderBell => 'Campana suave';

  @override
  String reminderPreviewing(String tone) {
    return 'Reproduciendo muestra: $tone…';
  }

  @override
  String get reminderMuted =>
      'El volumen multimedia está silenciado. Súbelo y vuelve a probar el tono.';

  @override
  String get reminderPreviewFailed =>
      'No se pudo reproducir la muestra. Comprueba la salida de audio e inténtalo de nuevo.';

  @override
  String reminderClockLabel(String label, String time) {
    return '$label: $time';
  }

  @override
  String get reminderOpenFailed =>
      'No se pudieron abrir los ajustes de recordatorios. No se cambió nada.';

  @override
  String get reminderBedtimeOff =>
      'Las señales nocturnas están desactivadas. Para guardar otros cambios, permite las notificaciones.';

  @override
  String get reminderRealityOff =>
      'Se guardó la prueba de realidad. Los recordatorios están desactivados.';

  @override
  String get reminderOff => 'Los recordatorios están desactivados.';

  @override
  String get reminderInexact =>
      'Se guardaron los cambios. El tono para sueños puede retrasarse si no permites alarmas exactas en Android.';

  @override
  String get reminderSaved => 'Recordatorios guardados.';

  @override
  String get reminderSaveFailed =>
      'No se pudieron programar los recordatorios. Comprueba los ajustes de notificaciones e inténtalo de nuevo.';

  @override
  String get reminderAlarmSettingsFailed =>
      'No se pudieron abrir los ajustes de alarmas de Android.';

  @override
  String get reminderClockSkipped =>
      'Ese horario no existe por un cambio de hora. Elige otro.';

  @override
  String get reminderInvalidDraft =>
      'No se pudieron guardar estos ajustes. Revisa tus opciones e inténtalo de nuevo.';

  @override
  String get reminderUnsupported => 'Esta versión no admite notificaciones.';

  @override
  String get reminderDenied =>
      'No se activaron las notificaciones. Tus ajustes anteriores no cambiaron.';

  @override
  String get reminderDreamFuture =>
      'Elige un recordatorio de sueños dentro de los próximos 30 días.';

  @override
  String get reminderShortWindow =>
      'Elige un horario de al menos 15 minutos dentro del mismo día.';

  @override
  String get reminderRandomFit =>
      'Elige entre 1 y 12 pruebas aleatorias que quepan en el horario seleccionado.';

  @override
  String get reminderWindowAndCap =>
      'Elige un horario nocturno que dure más que el intervalo, con un máximo de cuatro señales.';

  @override
  String get reminderCheckDialog => 'Pruebas de realidad en los recordatorios';

  @override
  String get reminderCheckDialogHelp =>
      'Elige al menos una. La notificación puede mostrar todas las pruebas seleccionadas o una selección al azar.';

  @override
  String reminderManageCheck(String name) {
    return 'Gestionar $name';
  }

  @override
  String get reminderEditCheck => 'Editar';

  @override
  String get reminderRemoveCheck => 'Eliminar';

  @override
  String get reminderAddCheck => 'Añadir una prueba personalizada';

  @override
  String get reminderCancel => 'Cancelar';

  @override
  String get reminderUseChecks => 'Usar las pruebas seleccionadas';

  @override
  String reminderDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String get realityCheckStandardLabel => 'Preguntar y observar';

  @override
  String get realityCheckStandardPrompt =>
      '¿Estoy soñando? Haz una pausa y fíjate en lo que ocurre a tu alrededor.';

  @override
  String get realityCheckFingerThroughPalmLabel => 'Dedo contra la palma';

  @override
  String get realityCheckFingerThroughPalmPrompt =>
      'Presiona suavemente un dedo contra la palma de la otra mano. ¿La atraviesa de forma inesperada? Nunca lo fuerces.';

  @override
  String get realityCheckStretchFingerLabel => 'Estirar un dedo';

  @override
  String get realityCheckStretchFingerPrompt =>
      'Tira suavemente de un dedo sin doblarlo ni forzarlo. ¿Parece estirarse de una manera imposible?';

  @override
  String get realityCheckPinchNoseLabel => 'Tapar la nariz y respirar';

  @override
  String get realityCheckPinchNosePrompt =>
      'Tápate la nariz con suavidad e intenta tomar una sola respiración leve por la nariz. Suéltala de inmediato. ¿Sigue pasando aire?';

  @override
  String get realityCheckReadTwiceLabel => 'Leer dos veces';

  @override
  String get realityCheckReadTwicePrompt =>
      'Lee una línea corta. Aparta la mirada y vuelve a leerla. ¿Cambió algo?';

  @override
  String get realityCheckCountFingersLabel => 'Contar los dedos';

  @override
  String get realityCheckCountFingersPrompt =>
      'Mira una mano y cuenta los dedos despacio. Vuelve a mirar. ¿Hay algo extraño?';

  @override
  String get realityCheckCheckTimeLabel => 'Mirar la hora dos veces';

  @override
  String get realityCheckCheckTimePrompt =>
      'Mira un reloj, aparta la vista y vuelve a mirarlo. ¿Cambió la hora o la pantalla de forma inesperada?';

  @override
  String get realityCheckSimpleMathLabel => 'Hacer un cálculo sencillo';

  @override
  String get realityCheckSimpleMathPrompt =>
      'Haz una suma sencilla de cabeza y compruébala otra vez. ¿El resultado sigue siendo el mismo?';

  @override
  String get realityCheckMentalFlightLabel => 'Imaginar que flotas';

  @override
  String get realityCheckMentalFlightPrompt =>
      'Con los pies en el suelo, imagina que flotas o vuelas. Observa qué pasa. Nunca saltes de verdad.';

  @override
  String get realityCheckCheckReflectionLabel => 'Comprobar un reflejo';

  @override
  String get realityCheckCheckReflectionPrompt =>
      'Si hay un espejo cerca, aparta la vista y vuelve a mirar. ¿Te parece raro algo en el reflejo?';

  @override
  String get realityCheckPersonalTotemLabel => 'Tótem personal';

  @override
  String get realityCheckPersonalTotemPrompt =>
      'Piensa en el objeto que sueles usar para comprobar si estás soñando. ¿Se ve o se comporta como esperas?';

  @override
  String get realityCheckTraceStepsLabel => 'Reconstruir tus pasos';

  @override
  String get realityCheckTraceStepsPrompt =>
      'Piensa en lo que pasó hace unos minutos. ¿Qué estabas haciendo y cómo llegaste aquí?';

  @override
  String get stereoCheckTitle => 'Stereo check';

  @override
  String get stereoCheckBack => 'Back from stereo check';

  @override
  String get stereoCheckInstructions =>
      'Put on your headphones or earbuds and set a comfortable volume. Play each tone in turn. You should hear Left only on your left, and Right only on your right.';

  @override
  String get stereoCheckPlayLeft => 'Play left tone';

  @override
  String get stereoCheckPlayRight => 'Play right tone';

  @override
  String get stereoCheckStop => 'Stop test';

  @override
  String get stereoCheckStopped => 'Stereo test stopped.';

  @override
  String get stereoCheckBusy =>
      'Stop the current session before testing stereo.';

  @override
  String get stereoCheckLeftSent =>
      'Left tone sent. You should hear it only on the left.';

  @override
  String get stereoCheckRightSent =>
      'Right tone sent. You should hear it only on the right.';

  @override
  String get stereoCheckNotStarted =>
      'The tone did not start. Stop any active audio and try again.';

  @override
  String get stereoCheckFailed =>
      'Could not play the test tone. Check your audio output and try again.';

  @override
  String get stereoCheckTroubleshooting =>
      'If both tones come from both sides, check whether mono audio is enabled. If they are reversed, check how you are wearing your headphones. This is an optional offline test.';

  @override
  String get affirmationRecorderScript => 'Guion de lectura (opcional)';

  @override
  String get affirmationRecorderNoScript => 'Sin guion';

  @override
  String get affirmationRecorderMorning => 'Afirmaciones de Mi mañana';

  @override
  String get affirmationRecorderCustom => 'Texto personalizado';

  @override
  String get affirmationRecorderEnterScript => 'Texto para leer al grabar';

  @override
  String get affirmationRecorderEmptyMorning =>
      'No hay afirmaciones disponibles en Mi mañana. Añade alguna, escribe tu propio texto o selecciona Sin guion.';

  @override
  String get savedSessionsTitle => 'Sesiones guardadas';

  @override
  String get savedSessionsConfirmation =>
      'Sesión guardada en Crear → Sesiones guardadas.';

  @override
  String get savedSessionsEmpty => 'Aún no hay sesiones guardadas.';

  @override
  String get savedSessionsRetry =>
      'No se pudieron cargar las sesiones guardadas. Volver a intentar';

  @override
  String get savedSessionsPlayError => 'No se pudo reproducir esta sesión.';

  @override
  String get savedSessionsTimeline => 'Secuencia personalizada';

  @override
  String get savedSessionsMix => 'Mezcla personalizada';

  @override
  String get detailMoreRecordingDetails => 'Más detalles de la grabación';

  @override
  String get detailQuickUse => 'Cómo usar la señal';

  @override
  String detailRecommendedFirst(String title) {
    return 'Primero se recomienda: $title';
  }

  @override
  String get savedSessionsManage => 'Manage saved session';

  @override
  String get savedSessionsEdit => 'Edit session';

  @override
  String get savedSessionsDelete => 'Delete saved session';

  @override
  String savedSessionsConfirmDelete(String title) {
    return 'Delete “$title”? It will also be removed from My Morning. Your Library audio and working timeline will not be deleted.';
  }

  @override
  String get savedSessionsProtected =>
      'This session has no editable local recipe.';

  @override
  String get savedSessionsManageError =>
      'Could not change this saved session. Reopen Saved Sessions and try again.';

  @override
  String get reminderCustomSound => 'Custom sound';

  @override
  String get reminderCustomChoose => 'Choose a sound file';

  @override
  String get reminderCustomReplace => 'Replace custom sound';

  @override
  String get reminderCustomRemove => 'Remove custom sound';

  @override
  String get reminderCustomMissing =>
      'The saved custom sound is missing. Choose a sound, then save to use it.';

  @override
  String get reminderCustomFailed =>
      'Choose a compatible WAV, MP3, or FLAC clip up to 8 seconds. Your previous tone was not changed.';

  @override
  String get reminderCustomRemovePending =>
      'Save to remove the custom sound. Until then, your saved cues are unchanged.';

  @override
  String morningPinMoveEarlier(String title) {
    return 'Move $title earlier';
  }

  @override
  String morningPinMoveLater(String title) {
    return 'Move $title later';
  }

  @override
  String morningPinMoved(String title, int position) {
    return '$title moved to position $position.';
  }

  @override
  String get morningPinOrderChanged =>
      'My Morning shortcuts changed. Check the current order and try again.';

  @override
  String get savedSessionsProtectedMix => 'Protected mix';

  @override
  String get savedMixEditTitle => 'Edit saved mix';

  @override
  String get savedMixEditHelp =>
      'Changes apply only to this saved mix. The mix you were working on and the audio in your Library stay as they are.';

  @override
  String get savedMixLayerHelp =>
      'Choose a source for each layer from your Library. Complete recordings are not split into stems.';

  @override
  String get savedMixName => 'Session name';

  @override
  String get savedMixNameRequired => 'Enter a session name.';

  @override
  String get savedMixTimer => 'Sleep timer (seconds)';

  @override
  String get savedMixTimerHelp =>
      '0 means no timer. Enter up to 86,400 seconds.';

  @override
  String get savedMixTimerInvalid => 'Enter a whole number from 0 to 86,400.';

  @override
  String get savedMixSave => 'Save changes';

  @override
  String get savedMixCheckFields =>
      'Check the highlighted fields before saving.';

  @override
  String get savedMixSaveError =>
      'Could not save this mix. Your changes are still here so you can try again.';

  @override
  String get savedSessionsImportedCopy => 'Imported copy';

  @override
  String get savedSessionsRemoveImport => 'Remove imported copy';

  @override
  String savedSessionsConfirmRemoveImport(String title) {
    return 'Remove the OCF copy of “$title” from this device? Its included audio and My Morning shortcut will also be removed. The original file and other copies are not changed.';
  }

  @override
  String get savedSessionsStopToRemoveImport =>
      'Stop playback and wait for any current import to finish before removing this copy.';

  @override
  String get savedSessionsImportInUse => 'Imported audio is still in use';

  @override
  String savedSessionsImportInUseDetails(String title) {
    return '“$title” was not removed. Remove or replace its audio in the items below before trying again.';
  }

  @override
  String get savedBedSwapAction => 'Replace bed across this session';

  @override
  String savedBedSwapFrom(String title) {
    return 'Current bed: $title';
  }

  @override
  String savedBedSwapTo(String title) {
    return 'Replacement: $title';
  }

  @override
  String savedBedSwapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocks will change',
      one: '1 block will change',
      zero: 'No blocks can be replaced together.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapBlock(int number, String title) {
    return 'Block $number: $title';
  }

  @override
  String savedBedSwapLinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count blocks use linked excerpts. Edit them separately to replace those beds.',
      one: '1 block uses a linked excerpt. Edit it separately to replace that bed.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapEditBlock(int number, String title) {
    return 'Edit block $number: $title';
  }

  @override
  String savedBedSwapVoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count blocks also use this recording as a voice. They will still need the original file.',
      one: '1 block also uses this recording as a voice. It will still need the original file.',
    );
    return '$_temp0';
  }

  @override
  String get savedBedSwapPicker => 'Choose a replacement bed from Library';

  @override
  String get savedBedSwapNoBeds =>
      'No other background beds are in Library. Choose an official Focus bed or import one first.';

  @override
  String get savedBedSwapDoesNotFit =>
      'This replacement is too short for the saved bed timing in these blocks. Choose a longer bed.';

  @override
  String get savedBedSwapKeep =>
      'Voices and other settings stay as they are. This does not delete audio from Library.';

  @override
  String get savedBedSwapApply => 'Replace and save';

  @override
  String get savedBedSwapFailed =>
      'Could not replace the bed. Reopen the saved session and try again.';

  @override
  String get savedBedSwapSaved =>
      'Saved session updated. The original recording remains in Library.';

  @override
  String get savedBedSwapStopPlayback =>
      'Stop playback before replacing the bed.';
}
