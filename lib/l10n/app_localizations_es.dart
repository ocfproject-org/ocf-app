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
  String get spanishRecordingPreview =>
      'Grabar Nutricia en español (versión preliminar)';

  @override
  String get spanishRecordingPreviewDetail =>
      'Guion provisional en español para hacer tus propias grabaciones. Esta versión usa el cierre habitual para despertar y no incluye audio oficial en español.';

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
  String get guidePreparationBody =>
      'Completa Aprendizaje de preparación antes de usar cualquier función de OCF. Solo puedes omitirlo si ya aprendiste con la pista oficial de preparación de Human Plus.';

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
  String get stereoCheckTitle => 'Prueba de estéreo';

  @override
  String get stereoCheckBack => 'Volver de la prueba de estéreo';

  @override
  String get stereoCheckInstructions =>
      'Ponte los auriculares y ajusta el volumen a un nivel cómodo. Reproduce los tonos uno por uno. Debes oír el tono izquierdo solo del lado izquierdo y el derecho solo del lado derecho.';

  @override
  String get stereoCheckPlayLeft => 'Reproducir tono izquierdo';

  @override
  String get stereoCheckPlayRight => 'Reproducir tono derecho';

  @override
  String get stereoCheckStop => 'Detener prueba';

  @override
  String get stereoCheckStopped => 'Se detuvo la prueba de estéreo.';

  @override
  String get stereoCheckBusy =>
      'Detén la sesión actual antes de probar el estéreo.';

  @override
  String get stereoCheckLeftSent =>
      'Se envió el tono izquierdo. Deberías oírlo solo del lado izquierdo.';

  @override
  String get stereoCheckRightSent =>
      'Se envió el tono derecho. Deberías oírlo solo del lado derecho.';

  @override
  String get stereoCheckNotStarted =>
      'El tono no empezó a sonar. Detén cualquier audio en reproducción y vuelve a intentarlo.';

  @override
  String get stereoCheckFailed =>
      'No se pudo reproducir el tono de prueba. Revisa la salida de audio y vuelve a intentarlo.';

  @override
  String get stereoCheckTroubleshooting =>
      'Si oyes ambos tonos por los dos lados, comprueba si está activado el audio mono. Si los oyes por el lado equivocado, revisa cómo llevas puestos los auriculares. Esta prueba es opcional y no necesita conexión a Internet.';

  @override
  String get previewTextTitle => 'Vista previa de traducción';

  @override
  String get previewTextNotice =>
      'Solo texto provisional. La grabación oficial y sus claves siguen en inglés.';

  @override
  String get previewTextNoAudio => 'No se incluye audio oficial traducido.';

  @override
  String get previewTextUnavailable => 'No se pudo abrir la traducción.';

  @override
  String get previewTextSpoken => 'Clave hablada';

  @override
  String get previewTextScript => 'Guion';

  @override
  String get previewFullSpanishTitle =>
      'Guion completo de la sesión en español';

  @override
  String get previewFullSpanishNotice =>
      'Texto provisional de la sesión predeterminada de Nutricia. No incluye etapas opcionales, reproducción ni grabación.';

  @override
  String get aboutHeading => 'Acerca de OCF';

  @override
  String get aboutReadingBuild => 'Leyendo los datos de la versión…';

  @override
  String aboutVersion(String version) {
    return 'Versión: $version';
  }

  @override
  String get aboutChangelog => 'Historial de cambios';

  @override
  String aboutBuildNumber(String buildNumber) {
    return 'Número de compilación: $buildNumber';
  }

  @override
  String aboutBuildDateUtc(String buildDateUtc) {
    return 'Fecha de compilación (UTC): $buildDateUtc';
  }

  @override
  String get aboutDetailsCopied => 'Se copiaron los datos de la versión.';

  @override
  String get aboutCopyDetails => 'Copiar datos de la versión';

  @override
  String get aboutDiagnostics => 'Diagnóstico de la aplicación';

  @override
  String get aboutPrivacyAndroid =>
      'Política de privacidad de la aplicación para Android';

  @override
  String get aboutSourceContribute => 'Código fuente y cómo contribuir';

  @override
  String get aboutCommunityDiscord => 'Comunidad de OCF en Discord';

  @override
  String get changelogOpenFailed =>
      'No se pudo abrir el historial de cambios. Inténtalo de nuevo';

  @override
  String get changelogOpening => 'Abriendo el historial de cambios';

  @override
  String changelogInstalledWithVersion(String installedVersion) {
    return 'Versión instalada: $installedVersion';
  }

  @override
  String get changelogInstalledNotesMissing =>
      'La aplicación no incluye notas de la versión instalada.';

  @override
  String get changelogAllNotesMissing =>
      'La aplicación no incluye notas de versión.';

  @override
  String get changelogLatest => 'Última versión incluida';

  @override
  String get changelogOlder => 'Versiones anteriores';

  @override
  String get changelogInstalled => 'Versión instalada';

  @override
  String get diagnosticsCleared => 'Se borraron los datos de diagnóstico.';

  @override
  String get diagnosticsClearFailed =>
      'No se pudieron borrar los datos de diagnóstico guardados.';

  @override
  String get diagnosticsReading => 'Leyendo datos de diagnóstico';

  @override
  String get diagnosticsPrivacy =>
      'OCF guarda en este dispositivo un registro breve de lo que hace la aplicación y de sus códigos de error. No incluye tus títulos, grabaciones, ajustes, rutas de archivos ni los mensajes de error completos. No se envía nada automáticamente.';

  @override
  String get diagnosticsReview => 'Revisar informe del problema';

  @override
  String get diagnosticsRefresh => 'Actualizar';

  @override
  String get diagnosticsClear => 'Borrar datos de diagnóstico';

  @override
  String get diagnosticsUnavailable =>
      'No se puede acceder a los datos de diagnóstico guardados. Es posible que algunos eventos recientes solo estén disponibles hasta que cierres la aplicación.';

  @override
  String get diagnosticsRecent => 'Eventos recientes de la aplicación';

  @override
  String get diagnosticsEmpty => 'Aún no hay eventos de diagnóstico.';

  @override
  String get diagnosticsScreenshotFailed =>
      'No se pudo previsualizar esa captura. Elige una imagen fija PNG o JPEG de menos de 8 MB.';

  @override
  String get diagnosticsActionFailed =>
      'No se pudo completar esa acción. Puedes seleccionar el texto del informe a continuación.';

  @override
  String get diagnosticsShareUnavailable =>
      'No está disponible la opción de compartir de Android.';

  @override
  String get diagnosticsShareCanceled => 'Se canceló la acción de compartir.';

  @override
  String get diagnosticsScreenshotPrepareFailed =>
      'No se pudo preparar la captura. Quítala y vuelve a intentarlo, o adjúntala manualmente.';

  @override
  String get diagnosticsShareOpened =>
      'Se abrió el menú para compartir de Android.';

  @override
  String get diagnosticsShareOpenFailed =>
      'No se pudo abrir el menú para compartir. Copia el informe o adjunta la imagen manualmente.';

  @override
  String get diagnosticsCopied => 'Se copió el informe revisado.';

  @override
  String get diagnosticsEmailOpened =>
      'Se abrió un borrador de correo. OCF no lo envió.';

  @override
  String diagnosticsEmailFailed(String support) {
    return 'No se pudo abrir un borrador de correo. Copia el informe y envíalo por correo a $support.';
  }

  @override
  String get diagnosticsGithubOpened =>
      'Se abrió GitHub. Pega el informe si decides publicarlo.';

  @override
  String get diagnosticsGithubFailed =>
      'No se pudo abrir GitHub. Copia el informe y ve a la sección de problemas de la aplicación OCF.';

  @override
  String get diagnosticsPreparing => 'Preparando el informe';

  @override
  String get diagnosticsInstructions =>
      'Revisa el informe tal como aparece abajo. Describe en tu borrador lo que ocurrió y omite los datos privados. La opción de correo abre un borrador. Los informes de problemas en GitHub son públicos: copia el informe, abre GitHub y pégalo solo si quieres compartirlo. OCF no envía ni publica nada.';

  @override
  String get diagnosticsNoteLabel =>
      '¿Qué estabas intentando hacer? (opcional)';

  @override
  String get diagnosticsNoteHelp =>
      'No incluyas datos personales, contraseñas ni enlaces privados.';

  @override
  String get diagnosticsIncludeDevice =>
      'Incluir la marca y el modelo del dispositivo';

  @override
  String get diagnosticsReadingDevice => 'Leyendo la marca y el modelo…';

  @override
  String get diagnosticsDeviceUnavailable =>
      'La marca y el modelo no están disponibles en este dispositivo.';

  @override
  String get diagnosticsDeviceOptional =>
      'Opcional. No se incluye a menos que lo elijas.';

  @override
  String get diagnosticsReportText => 'Texto del informe';

  @override
  String get diagnosticsEmailTo => 'Enviar a: ocf-app@ocfproject.org';

  @override
  String diagnosticsSubjectDisplay(String subject) {
    return 'Asunto del correo y título en GitHub: $subject';
  }

  @override
  String get diagnosticsGithubLink =>
      'GitHub: github.com/ocfproject-org/ocf-app/issues';

  @override
  String diagnosticsGithubDraft(String githubBody) {
    return 'Texto del borrador para GitHub: $githubBody';
  }

  @override
  String get diagnosticsScreenshotGuidance =>
      'Captura opcional: comprueba que no muestre datos personales. Los botones de borrador de correo y GitHub no adjuntan imágenes. Si quieres añadir una, adjúntala desde tu dispositivo después de abrir el borrador.';

  @override
  String get diagnosticsChooseScreenshot => 'Previsualizar una captura';

  @override
  String get diagnosticsReplaceScreenshot => 'Elegir otra captura';

  @override
  String get diagnosticsRemoveScreenshot => 'Quitar captura';

  @override
  String get diagnosticsScreenshotUnavailable =>
      'No se pueden previsualizar capturas dentro de la aplicación en esta plataforma.';

  @override
  String get diagnosticsScreenshotAccessibility =>
      'Captura seleccionada, solo para revisión local';

  @override
  String get diagnosticsShareGuidance =>
      'Compartir en este dispositivo abre el menú de Android con el texto que revisaste y, si la seleccionaste, la imagen previsualizada. Tú eliges la aplicación que lo recibe. Esa aplicación puede guardar una copia.';

  @override
  String get diagnosticsShare => 'Compartir en este dispositivo';

  @override
  String get diagnosticsCopy => 'Copiar informe';

  @override
  String get diagnosticsEmail => 'Abrir borrador de correo';

  @override
  String get diagnosticsGithub => 'Abrir borrador en GitHub';

  @override
  String get aboutNotRecorded => 'Sin registrar';

  @override
  String get storageActionFailed =>
      'No se pudo completar la acción de almacenamiento.';

  @override
  String get storageChecking => 'Comprobando…';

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
  String get storageRemoveTitle =>
      '¿Quieres eliminar las grabaciones sin conexión?';

  @override
  String get storageRemoveExplanation =>
      'Se eliminarán las grabaciones que guardaste individualmente. Se conservarán las ediciones completas, las copias exportadas, tu propio audio, tus sesiones y tus ajustes.';

  @override
  String get storageRemoveDownloads => 'Eliminar descargas';

  @override
  String storageFreed(String size) {
    return 'Se liberaron $size.';
  }

  @override
  String storageFreedPartial(String size, String skipped) {
    return 'Se liberaron $size. No se pudieron eliminar $skipped archivos.';
  }

  @override
  String get storageCopyTitle =>
      '¿Quieres copiar los datos de la aplicación a otra carpeta?';

  @override
  String get storageCopyExplanation =>
      'OCF usará la nueva carpeta cuando cierres y vuelvas a abrir la aplicación. Tus datos actuales se quedan donde están como respaldo. La copia necesita espacio para todos los datos de la aplicación, incluidas las grabaciones sin conexión.';

  @override
  String get storageChooseParent => 'Elegir carpeta contenedora';

  @override
  String get storageHeading => 'Almacenamiento local';

  @override
  String get storageBack => 'Volver a Ajustes';

  @override
  String get storageTemporaryHeading => 'Audio oficial temporal';

  @override
  String get storageTemporaryExplanation =>
      'Borra el audio temporal de las reproducciones y el audio reutilizable de Smart Play. Conserva el catálogo, las descargas sin conexión, tus grabaciones, tus sesiones y tus ajustes.';

  @override
  String get storageClearTemporary => 'Borrar audio temporal';

  @override
  String get storageIndividualHeading =>
      'Guardadas individualmente sin conexión';

  @override
  String get storageWholePath =>
      'Para eliminar o copiar una edición completa, ve a Escuchar → Explorar grabaciones oficiales → Descargar una edición sin conexión.';

  @override
  String get storageIndividualExplanation =>
      'Grabaciones oficiales que elegiste guardar en este dispositivo.';

  @override
  String get storageRemoveOffline => 'Eliminar descargas sin conexión';

  @override
  String get storageRefresh => 'Actualizar tamaños de almacenamiento';

  @override
  String get storageExportHeading => 'Carpeta de exportación de sesiones';

  @override
  String get storageExportUnavailable =>
      'Esta carpeta no está disponible. Guardar como usará otra ubicación.';

  @override
  String get storageExportExplanation =>
      'Carpeta sugerida para exportar sesiones en ZIP o JSON. Puedes elegir otra carpeta al guardar. No se mueven los archivos que ya existen ni los datos de la aplicación.';

  @override
  String get storageChooseExport => 'Elegir carpeta de exportación';

  @override
  String get storageResetExport => 'Restablecer carpeta de exportación';

  @override
  String get storageDataHeading => 'Carpeta de datos de la aplicación';

  @override
  String get storagePreviousFolder =>
      'Carpeta anterior, conservada como respaldo:';

  @override
  String get storagePendingFolder =>
      'Cierra y vuelve a abrir OCF para copiar los datos de la aplicación y cambiar a:';

  @override
  String get storageCancelFolder => 'Cancelar cambio de carpeta';

  @override
  String get storageChooseData => 'Elegir carpeta de datos de la aplicación';

  @override
  String get storageAndroidStorage =>
      'Android guarda las grabaciones, los ajustes y las sesiones en el espacio privado de la aplicación. Exporta las sesiones que quieras trasladar a otra ubicación.';

  @override
  String get storageCheckingSemantics => 'Comprobando el almacenamiento local';

  @override
  String get nativeBackupCancelled =>
      'Se canceló la operación de copia de seguridad.';

  @override
  String get nativeBackupDataBusy =>
      'Los datos locales están en uso. Termina el otro cambio y vuelve a intentarlo.';

  @override
  String get nativeBackupPickerFailed =>
      'El selector de documentos no pudo completar la operación.';

  @override
  String get nativeBackupOperationFailed =>
      'No se pudo completar la operación de copia de seguridad. Revisa el espacio disponible y vuelve a intentarlo.';

  @override
  String get nativeBackupPreparing =>
      'Preparando y verificando tu copia de seguridad';

  @override
  String get nativeBackupSaving =>
      'Guardando y verificando tu copia de seguridad';

  @override
  String get nativeBackupSaveCanceled =>
      'Se canceló el guardado. Puedes elegir otra ubicación.';

  @override
  String nativeBackupSaved(String name) {
    return 'Se guardó y verificó $name.';
  }

  @override
  String get nativeBackupOpening => 'Abriendo la copia de seguridad';

  @override
  String get nativeBackupOpenCanceled => 'Se canceló la apertura.';

  @override
  String get nativeBackupRestoring => 'Restaurando los datos revisados';

  @override
  String get nativeBackupRestorePlayback =>
      'Detén la reproducción antes de restaurar una copia de seguridad de la aplicación.';

  @override
  String get nativeBackupRestoreReopen =>
      'Se restauró la copia de seguridad. Vuelve a abrir OCF para ver los datos restaurados.';

  @override
  String nativeBackupRestoreFinished(String files, String takes) {
    return 'Terminó la restauración. Se añadieron $files archivos y $takes tomas de voz reutilizables.';
  }

  @override
  String get nativeBackupOpeningReview =>
      'Abriendo la revisión guardada de la copia de seguridad';

  @override
  String get nativeBackupReviewingChanges => 'Revisando cambios locales';

  @override
  String get nativeBackupCheckingChanges =>
      'Comprobando la copia de seguridad y revisando los cambios';

  @override
  String get nativeBackupGuidance =>
      'Guarda una copia de seguridad fuera de la aplicación antes de desinstalarla o de cambiar entre la versión preliminar y la de la tienda. La copia puede incluir tus grabaciones de voz, sesiones, ajustes y datos de práctica. No incluye el audio oficial descargado.';

  @override
  String get nativeBackupPrepare => 'Preparar una copia de seguridad';

  @override
  String get nativeBackupOpen => 'Abrir una copia de seguridad';

  @override
  String get nativeBackupNotify =>
      'Avisarme cuando pueda revisar la próxima copia de seguridad';

  @override
  String get nativeBackupNotifyHelp =>
      'Opcional. El aviso no incluye datos de la copia. Si Android cierra la aplicación antes de que termine la preparación, vuelve a abrir la copia para intentarlo de nuevo.';

  @override
  String get nativeBackupRecheck => 'Volver a comprobar la copia guardada';

  @override
  String get nativeBackupDiscardSavedProgress =>
      'Descartando la revisión guardada de la copia de seguridad';

  @override
  String get nativeBackupDiscardSaved =>
      'Descartar la revisión guardada de la copia de seguridad';

  @override
  String get nativeBackupCancelPreparation => 'Cancelar la preparación';

  @override
  String nativeBackupReadyToSave(String sessions, String reusableTakes) {
    return 'Listo para guardar: $sessions sesiones y $reusableTakes tomas de voz reutilizables.';
  }

  @override
  String nativeBackupUnresolvedExport(String unresolvedMedia) {
    return 'No se pudieron incluir $unresolvedMedia referencias a archivos multimedia.';
  }

  @override
  String get nativeBackupSaveAs => 'Guardar copia de seguridad como…';

  @override
  String nativeBackupReview(String reviewName) {
    return 'Revisión: $reviewName';
  }

  @override
  String get nativeBackupConflictPreservation =>
      'Se conservarán los archivos y las grabaciones existentes que tengan conflictos. Solo se restaurarán los elementos nuevos que revisaste y los registros compatibles.';

  @override
  String nativeBackupRestoreSummary(String sessions, String reusableTakes) {
    return '$sessions sesiones en la copia · $reusableTakes tomas de voz reutilizables nuevas';
  }

  @override
  String nativeBackupRestoreConflict(
    String conflictingGroups,
    String conflictingTakes,
  ) {
    return 'Se conservaron sin cambios $conflictingGroups grupos de archivos y $conflictingTakes tomas que tenían conflictos.';
  }

  @override
  String nativeBackupUnresolvedRestore(String unresolvedMedia) {
    return 'Aún faltan los archivos originales de $unresolvedMedia referencias multimedia.';
  }

  @override
  String nativeBackupLibraryCounts(
    String added,
    String duplicates,
    String conflicts,
  ) {
    return 'Registros de la biblioteca: $added nuevos, $duplicates que ya existían y $conflicts con conflictos.';
  }

  @override
  String get nativeBackupRestore => 'Restaurar los datos revisados';

  @override
  String get nativeBackupClosingReview =>
      'Cerrando la revisión de la copia de seguridad';

  @override
  String get nativeBackupDiscardReview =>
      'Descartar la revisión de la copia de seguridad';

  @override
  String get nativeBackupRecoveryTitle => 'Restauración interrumpida';

  @override
  String get nativeBackupRecoveryBlocked =>
      'OCF no pudo completar con seguridad la recuperación de una restauración interrumpida, así que no abrió tu biblioteca.';

  @override
  String get nativeBackupRecoverySafety =>
      'No desinstales OCF, no borres los datos de la aplicación ni elimines la copia de seguridad. Si los datos de la aplicación están en una unidad desconectada, vuelve a conectarla y abre OCF de nuevo. Si el problema persiste, deja intactas la carpeta de datos y la copia de seguridad externa.';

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
      'No se pudo importar esta copia de seguridad. Comprueba el archivo o revísalo de nuevo. No se reemplazaron los datos guardados.';

  @override
  String get webBackupPickerFailed =>
      'El selector de documentos no pudo leer la copia de seguridad.';

  @override
  String get webBackupOperationFailed =>
      'No se pudo completar la operación con la copia de seguridad.';

  @override
  String get webBackupReviewedAndSaved =>
      'La copia de seguridad del sitio web se revisó y guardó en este dispositivo.';

  @override
  String get webBackupHumanPlusPrep => 'Preparación oficial de Human Plus';

  @override
  String get webBackupOcfPrep => 'Aprender la preparación de OCF';

  @override
  String get webBackupUnknown => 'Elemento desconocido';

  @override
  String get webBackupPrivateLibrary => 'Biblioteca privada';

  @override
  String get webBackupSitePreferences => 'Preferencias del sitio y de audio';

  @override
  String get webBackupSiteBackup => 'Copia de seguridad del sitio';

  @override
  String webBackupCounts(String added, String duplicates, String conflicts) {
    return '$added nuevos · $duplicates ya guardados · $conflicts conflictos';
  }

  @override
  String get webBackupHeading => 'Copias de seguridad del sitio web';

  @override
  String get webBackupGuidance =>
      'Importa tus datos del sitio web de OCF desde una copia de seguridad. No se sube nada.';

  @override
  String get webBackupChoose => 'Elegir copia de seguridad del sitio web';

  @override
  String get webBackupChecking => 'Comprobando la copia de seguridad';

  @override
  String webBackupSectionCounts(String section, String counts) {
    return '$section: $counts';
  }

  @override
  String get webBackupLibraryPreserve =>
      'Se conservan los elementos que ya existen. Si una afirmación personal tiene un conflicto, se guarda como copia aparte.';

  @override
  String get webBackupSitePreserve =>
      'Las preferencias del sitio y de audio se conservan para que las revises. Puedes aplicar por separado un tema compatible. La edición y el formato no cambian.';

  @override
  String get webBackupSmartPreserve =>
      'Las selecciones de Smart Play del sitio web se conservan para que las revises. No se aplican automáticamente al reproductor.';

  @override
  String get webBackupReplaceConflicting =>
      'Reemplazar las copias en conflicto de los ajustes importados del sitio web';

  @override
  String get webBackupReplaceHelp =>
      'No reemplaza los ajustes de audio de la aplicación ni el historial de funciones aprendidas.';

  @override
  String get webBackupConfirm => 'Confirmar importación';

  @override
  String get webBackupCancel => 'Cancelar importación';

  @override
  String get webBackupSummaryHelp =>
      'Este es un resumen de la copia de seguridad. Edita tus claves en Escuchar → Mi mañana y tus afirmaciones personales en Escuchar → Afirmaciones.';

  @override
  String get webBackupSavedSettings => 'Ajustes guardados del sitio web';

  @override
  String webBackupSiteDetails(String theme, String edition, String format) {
    return 'Tema: $theme · Edición: $edition · Formato: $format';
  }

  @override
  String get webBackupThemeUnavailable =>
      'Este tema se guarda como preferencia del sitio web. No está disponible en la aplicación.';

  @override
  String get webBackupApplyTheme => 'Usar este tema en la aplicación';

  @override
  String get webBackupSavedSmart =>
      'Selecciones guardadas de Smart Play del sitio web (no activas en el reproductor)';

  @override
  String webBackupSmartDefault(String mode) {
    return 'Predeterminado: $mode';
  }

  @override
  String get webBackupSessionSettings => 'ajustes de las sesiones';

  @override
  String get webBackupLearnedHistory => 'historial de funciones aprendidas';

  @override
  String webBackupGuideDetails(String locale, String fingerprint) {
    return 'Guía · $locale · $fingerprint';
  }

  @override
  String get webBackupAffirmations => 'afirmaciones';

  @override
  String get webBackupSavedWebsiteFavorite =>
      'Favorito guardado en el sitio web';

  @override
  String get webBackupFlaggedSessions => 'sesiones favoritas y pendientes';

  @override
  String get webBackupToDo => 'Pendiente';

  @override
  String get webBackupRoutineCues => 'claves de la rutina';

  @override
  String get webBackupHistoricalHumanPlus => 'Human Plus histórico';

  @override
  String get webBackupCustomCue => 'Clave personalizada';

  @override
  String get timelineEditorOpenError =>
      'No se pudo abrir la línea de tiempo guardada. El archivo existente no cambió.';

  @override
  String get timelineEditorNamedSaved =>
      'Se guardó la sesión con su nombre. Puedes añadirla a Mi mañana cuando quieras.';

  @override
  String get timelineEditorNamedSaveError =>
      'No se pudo guardar la sesión con su nombre. Se conservó tu borrador.';

  @override
  String get timelineEditorBlocksSaved =>
      'Se guardaron los bloques. Añádelos al orden de reproducción para escucharlos.';

  @override
  String get timelineEditorTimelineSaved =>
      'Se guardaron en este dispositivo la línea de tiempo y los bloques reutilizables.';

  @override
  String get timelineEditorTimelineSaveError =>
      'No se pudo guardar la línea de tiempo.';

  @override
  String get timelineEditorCoverUpdated =>
      'Se actualizaron la portada y el nombre. Guarda la línea de tiempo para conservarlos en este dispositivo.';

  @override
  String get timelineEditorKeepBlock =>
      'Se guardó el bloque en tu biblioteca. Añádelo al orden de reproducción para escucharlo.';

  @override
  String get timelineEditorBrowseBlocks => 'Explorar bloques guardados';

  @override
  String timelineEditorAddedToOrder(String title) {
    return 'Se añadió $title al orden de reproducción.';
  }

  @override
  String get timelineEditorSetLevels =>
      'Ajustar los niveles de la línea de tiempo';

  @override
  String get timelineEditorSetLevelsHelp =>
      'Aplica el mismo nivel cada vez que se usa ese audio en el orden de reproducción y sustituye los niveles individuales. No cambia las grabaciones ya mezcladas ni los bloques guardados.';

  @override
  String get timelineEditorSetBed => 'Ajustar el nivel de la pista de fondo';

  @override
  String get timelineEditorSetVoice =>
      'Ajustar el nivel de los fragmentos de voz';

  @override
  String get timelineEditorApplyLevels => 'Aplicar niveles';

  @override
  String get timelineEditorLevelsUpdated =>
      'Se actualizaron los niveles del orden de reproducción. Guarda la línea de tiempo para conservarlos.';

  @override
  String timelineEditorStartsAndLasts(String start, String duration) {
    return 'Empieza en $start · Dura $duration';
  }

  @override
  String timelineEditorDuration(String duration) {
    return 'Duración: $duration';
  }

  @override
  String get timelineEditorTitle => 'Línea de tiempo de la sesión';

  @override
  String get timelineEditorNeedQueue =>
      'Añade un bloque guardado al orden de reproducción para poder escuchar la sesión.';

  @override
  String get timelineEditorKeepCurrent =>
      'Conservar como línea de tiempo actual';

  @override
  String get timelineEditorSave => 'Guardar línea de tiempo';

  @override
  String get timelineEditorSaveNamed => 'Guardar como sesión con nombre';

  @override
  String get timelineEditorPlay => 'Reproducir línea de tiempo';

  @override
  String timelineEditorCustomBasedOn(String source) {
    return 'Personalizada a partir de $source';
  }

  @override
  String get timelineEditorExplanation =>
      'Crea bloques reutilizables y añádelos en el orden que quieras. Si añades un bloque dos veces, se reproducirá dos veces.';

  @override
  String get timelineEditorImportedHelp =>
      'Línea de tiempo importada. Puedes reproducirla sin sustituir tu borrador actual.';

  @override
  String get timelineEditorCustomHelp =>
      'Copia personalizada. Empieza solo con los bloques de esta plantilla. Puedes reproducirla sin sustituir tu borrador actual.';

  @override
  String get timelineEditorName => 'Nombre de la línea de tiempo';

  @override
  String get timelineEditorTimeLimit => 'Límite de tiempo total (opcional)';

  @override
  String get timelineEditorLimitExample => 'Por ejemplo, 15:00';

  @override
  String get timelineEditorLimitHelp =>
      'Déjalo vacío para reproducir todos los bloques completos.';

  @override
  String get timelineEditorNoSignal => 'Sin señal adicional';

  @override
  String get timelineEditorLeaveAsleep => 'Seguir durmiendo';

  @override
  String get timelineEditorWakeSignal => 'Señal C1 para despertar';

  @override
  String get timelineEditorWakeLast =>
      'Reproducir la señal de despertar durante los últimos';

  @override
  String get timelineEditorSecondsMinutes => 'Segundos o minutos:segundos';

  @override
  String get timelineEditorWakeLastHelp =>
      'Por ejemplo, 30 o 1:00. La señal entra y sale gradualmente dentro del último bloque que se reproduce, sin añadir tiempo. No añade instrucciones habladas.';

  @override
  String get timelineEditorExactMarkers =>
      'Esta línea de tiempo ya tiene marcas de tiempo exactas. Consérvalas o cambia a una duración calculada desde el final.';

  @override
  String get timelineEditorUseLastDuration =>
      'Usar en su lugar la duración del último bloque';

  @override
  String get timelineEditorReturnComplete => 'Regreso a la vigilia completado';

  @override
  String get timelineEditorCloserStarts =>
      'Inicio de la primera palabra del cierre';

  @override
  String get timelineEditorCloserEnds => 'Fin de la última palabra del cierre';

  @override
  String get timelineEditorMarkerExample => 'Por ejemplo, 1:35';

  @override
  String get timelineEditorExportCover =>
      'Exportar la línea de tiempo o elegir una portada';

  @override
  String get timelineEditorOrder => 'Orden de reproducción';

  @override
  String get timelineEditorEmptyQueue =>
      'No hay bloques en el orden de reproducción. Crea uno o elige uno de tu biblioteca.';

  @override
  String timelineEditorTotal(String total) {
    return 'Total antes del límite de tiempo: $total';
  }

  @override
  String timelineEditorMoveUp(String number) {
    return 'Subir el bloque $number';
  }

  @override
  String timelineEditorMoveDown(String number) {
    return 'Bajar el bloque $number';
  }

  @override
  String timelineEditorEditBlock(String number) {
    return 'Editar el bloque $number';
  }

  @override
  String timelineEditorRemoveBlock(String number) {
    return 'Quitar el bloque $number';
  }

  @override
  String get timelineEditorReusable => 'Bloques de construcción reutilizables';

  @override
  String get timelineEditorReusableEmptyHelp =>
      'Los bloques guardados permanecen en tu biblioteca hasta que elijas uno.';

  @override
  String get timelineEditorReusableEditHelp =>
      'Los cambios aquí no afectan los bloques que ya añadiste a tu línea de tiempo.';

  @override
  String get timelineEditorNewBlock => 'Nuevo bloque de construcción';

  @override
  String get timelineEditorBedHelp =>
      'Elige una pista de fondo oficial de Focus en un bloque nuevo o añade audio local a tu biblioteca.';

  @override
  String timelineEditorEditSaved(String title) {
    return 'Editar el bloque guardado $title';
  }

  @override
  String timelineEditorAddedAs(String title, String number) {
    return 'Se añadió $title como bloque $number.';
  }

  @override
  String timelineEditorAddSaved(String title) {
    return 'Añadir $title al orden de reproducción';
  }

  @override
  String timelineEditorRemoveSaved(String title) {
    return 'Eliminar el bloque guardado $title';
  }

  @override
  String get timelineEditorSoundBed => 'Pista de fondo';

  @override
  String get timelineEditorNone => 'Ninguno';

  @override
  String get timelineEditorMissingAudio => 'Falta el audio';

  @override
  String get timelineEditorBlockTitle => 'Bloque de construcción';

  @override
  String get timelineEditorBlockName => 'Nombre del bloque';

  @override
  String get timelineEditorBedStart =>
      'Inicio dentro de la pista de fondo (segundos o mm:ss)';

  @override
  String get timelineEditorBedStartRelative =>
      'El tiempo se mide desde el inicio del audio recortado incluido.';

  @override
  String get timelineEditorBedStartExample =>
      'Por ejemplo, 5:00 omite los primeros cinco minutos.';

  @override
  String get timelineEditorLoopBed =>
      'Repetir la pista de fondo si termina antes';

  @override
  String get timelineEditorLoopBedHelp =>
      'El punto de inicio solo se aplica la primera vez. Las repeticiones vuelven al principio del archivo de audio.';

  @override
  String get timelineEditorBedVolume => 'Volumen de la pista de fondo';

  @override
  String get timelineEditorFocusOptional => 'Nivel de Focus (opcional)';

  @override
  String get timelineEditorFocus20 => 'Focus 20 (sueño)';

  @override
  String timelineEditorFocus(String level) {
    return 'Focus $level';
  }

  @override
  String get timelineEditorSweep => 'Barrido estéreo hacia el siguiente bloque';

  @override
  String get timelineEditorSweepHelp =>
      'Para pasar de un nivel de Focus en vigilia a otro. Mezcla las pistas de fondo en la unión y desvanece el barrido durante los 4 segundos siguientes.';

  @override
  String get timelineEditorExitSignal => 'Señal de salida';

  @override
  String get timelineEditorExitHelp =>
      'Reproduce el tono C1 de despertar cerca del final de este bloque. Después se reproduce el bloque siguiente.';

  @override
  String get timelineEditorExitDuration =>
      'Duración de la señal de salida (segundos o mm:ss)';

  @override
  String get timelineEditorExitExample => 'Por ejemplo, 30 o 1:00.';

  @override
  String timelineEditorVoiceClip(String number) {
    return 'Fragmento de voz $number';
  }

  @override
  String get timelineEditorVoiceStart => 'Inicio de la voz (segundos o mm:ss)';

  @override
  String timelineEditorVoiceVolume(String number) {
    return 'Volumen del fragmento de voz $number';
  }

  @override
  String timelineEditorRemoveVoice(String number) {
    return 'Quitar el fragmento de voz $number';
  }

  @override
  String get timelineEditorAddVoice => 'Añadir fragmento de voz';

  @override
  String get timelineEditorFitVoice => 'Ajustar la duración a la voz';

  @override
  String get timelineEditorFitVoiceHelp =>
      'Usa el final del último fragmento de voz más el tiempo adicional que elijas.';

  @override
  String get timelineEditorTail =>
      'Tiempo adicional tras la última voz (segundos o mm:ss)';

  @override
  String get timelineEditorBlockLength =>
      'Duración del bloque (segundos o mm:ss)';

  @override
  String get timelineEditorKeepAndAdd =>
      'Guardar el bloque y añadirlo al orden de reproducción';

  @override
  String get timelineEditorKeepOnly =>
      'Guardar solo en los bloques de construcción';

  @override
  String get timelineEditorSaveBlock => 'Guardar bloque';

  @override
  String get trimEditorPreviewSubtitle => 'Vista previa del recorte';

  @override
  String get trimEditorPlayError => 'No se pudo reproducir desde este punto.';

  @override
  String get trimEditorRangeError =>
      'Elige un inicio y un final dentro del audio original. El final debe ir después del inicio.';

  @override
  String get trimEditorNameError =>
      'Escribe un nombre de hasta 120 caracteres.';

  @override
  String get trimEditorSaving => 'Guardando el fragmento…';

  @override
  String get trimEditorExporting => 'Exportando el fragmento…';

  @override
  String get trimEditorExportCancelled => 'Se canceló la exportación.';

  @override
  String get trimEditorWavSaved => 'Se guardó el fragmento en WAV.';

  @override
  String get trimEditorSaveFailed => 'No se pudo guardar el fragmento.';

  @override
  String get trimEditorPrepareFailed =>
      'No se pudo preparar este fragmento. Revisa el espacio disponible.';

  @override
  String trimEditorPlaybackPosition(String seconds) {
    return 'Posición de reproducción: $seconds s';
  }

  @override
  String get trimEditorPlot => 'Gráfico de audio';

  @override
  String get trimEditorPlotHint =>
      'Usa el control de rango o Tiempos exactos para ajustar el recorte.';

  @override
  String trimEditorRange(String start, String end) {
    return 'Inicio: $start s · Final: $end s';
  }

  @override
  String get trimEditorPreviewError =>
      'Elige un inicio y un final válidos para escuchar la vista previa.';

  @override
  String get trimEditorPause => 'Pausar';

  @override
  String get trimEditorPlayFrom => 'Reproducir desde el cursor';

  @override
  String get trimEditorPreviewSelection => 'Escuchar la selección';

  @override
  String get trimEditorZoomIn => 'Acercar alrededor del cursor';

  @override
  String get trimEditorZoomOut => 'Alejar alrededor del cursor';

  @override
  String get trimEditorMoreTools => 'Más herramientas de tiempo';

  @override
  String get trimEditorEarlier => 'Ver la parte anterior';

  @override
  String get trimEditorLater => 'Ver la parte siguiente';

  @override
  String get trimEditorFit => 'Ver toda la pista';

  @override
  String get trimEditorMarkStart => 'Marcar el inicio en el cursor';

  @override
  String get trimEditorMarkEnd => 'Marcar el final en el cursor';

  @override
  String get trimEditorPreciseTimes => 'Tiempos exactos';

  @override
  String get trimEditorPlayhead => 'Posición del cursor';

  @override
  String get trimEditorStartTime => 'Tiempo de inicio';

  @override
  String get trimEditorEndTime => 'Tiempo final';

  @override
  String get trimEditorTimeFormat =>
      'Usa segundos o minutos:segundos, por ejemplo, 1:30.5.';

  @override
  String get trimEditorDetails => 'Detalles del fragmento';

  @override
  String get trimEditorExcerptName => 'Nombre del fragmento';

  @override
  String get trimEditorUseAs => 'Usar fragmento como';

  @override
  String get trimEditorBedRole => 'Pista binaural o de fondo';

  @override
  String get trimEditorVoiceRole => 'Fragmento de voz';

  @override
  String get trimEditorSaveCopy => 'Guardar una copia recortada';

  @override
  String get trimEditorSaveExcerpt => 'Guardar fragmento en la biblioteca';

  @override
  String get trimEditorExportWav => 'Exportar fragmento en WAV';

  @override
  String get trimEditorTrimCopy => 'Recortar una copia';

  @override
  String get trimEditorCreate => 'Crear fragmento de audio';

  @override
  String get trimEditorViewUnavailable => 'Vista de audio no disponible';

  @override
  String get trimEditorReadingView => 'Cargando la vista de audio…';

  @override
  String get trimEditorSpectrogram => 'Espectrograma (0–12 kHz)';

  @override
  String get trimEditorWaveform => 'Forma de onda estéreo';

  @override
  String get trimGraphDragStart => 'Arrastrar la marca de inicio';

  @override
  String get trimGraphDragEnd => 'Arrastrar la marca de final';

  @override
  String get mixerAmbience => 'Ambiente';

  @override
  String get mixerBed => 'Pista de fondo grabada o grabación completa';

  @override
  String get mixerNoise => 'Ruido generado';

  @override
  String mixerLevelLabel(String layer) {
    return 'Nivel de la capa: $layer';
  }

  @override
  String mixerUnmute(String layer) {
    return 'Quitar silencio a $layer';
  }

  @override
  String mixerMute(String layer) {
    return 'Silenciar $layer';
  }

  @override
  String get mixerOff => 'Desactivado';

  @override
  String get mixerMissing => 'Falta el archivo de audio';

  @override
  String get mixerRepeatGap => 'Repetir después de la pausa';

  @override
  String get mixerLoop => 'Repetir el archivo completo';

  @override
  String get mixerAmbienceFade => 'Suavizar la unión al repetir el ambiente';

  @override
  String get mixerAmbienceFadeHelp =>
      'Superpone el final y el inicio del ambiente durante un máximo de 0,2 segundos al repetirlo.';

  @override
  String get mixerVoiceDelay =>
      'Retraso antes del primer fragmento de voz (segundos)';

  @override
  String get mixerVoiceGap =>
      'Pausa después de que termina el fragmento (segundos)';

  @override
  String get mixerSecondsRange => 'De 0 a 86 400 segundos';

  @override
  String get mixerSecondsError => 'Indica una cantidad válida de segundos.';

  @override
  String get mixerFilesHelp =>
      'Añade archivos arriba y elige una fuente para cada capa. Las grabaciones completas no se separan en pistas individuales.';

  @override
  String get mixerLevelsNext =>
      'Los niveles de las capas se aplican a la próxima mezcla personalizada que reproduzcas.';

  @override
  String get mixerLevelsNow =>
      'Los niveles de las capas actualizan la mezcla en reproducción y tu borrador.';

  @override
  String get mixerSave => 'Guardar mezcla en este dispositivo';

  @override
  String mixerLevel(String level) {
    return 'Nivel de la capa: $level';
  }

  @override
  String mixerLevelMuted(String level) {
    return 'Nivel de la capa: $level (silenciada)';
  }

  @override
  String get timelineEditorNeedBlockSave =>
      'Añade un bloque antes de guardar una sesión.';

  @override
  String get timelineEditorNeedBlockPlay =>
      'Añade un bloque antes de reproducir.';

  @override
  String get timelineEditorNeedBlockExport =>
      'Añade un bloque antes de exportar.';

  @override
  String get timelineEditorVoiceRequired =>
      'Elige un archivo de audio para cada fragmento de voz.';

  @override
  String timelineEditorBedPercent(String percent) {
    return 'Pista de fondo: $percent%';
  }

  @override
  String timelineEditorVoicePercent(String percent) {
    return 'Fragmentos de voz: $percent%';
  }

  @override
  String timelineEditorFocusSweep(String level) {
    return 'Focus $level · Barrido estéreo hacia el siguiente bloque';
  }

  @override
  String get trimEditorNameConflict =>
      'Ya hay un archivo con ese nombre. Elige otro.';

  @override
  String get personalFunctionLocalLoadError =>
      'No se pudieron cargar los textos o las grabaciones locales. No se modificó el material que ya habías guardado.';

  @override
  String get personalFunctionFunctionOpener => 'Apertura de la función';

  @override
  String get personalFunctionFunctionBody => 'Cuerpo de la función';

  @override
  String get personalFunctionFunctionCloser => 'Cierre de la función';

  @override
  String get personalFunctionDifferentRole =>
      'Ese archivo ya está en la biblioteca, asignado a otro uso.';

  @override
  String get personalFunctionImportError =>
      'No se pudo importar este audio local.';

  @override
  String personalFunctionImportLabeled(String label) {
    return 'Importar: $label';
  }

  @override
  String get personalFunctionTitle => 'Función personal';

  @override
  String get personalFunctionCustom => 'Función personalizada';

  @override
  String get personalFunctionBackToCreate => 'Volver a Crear';

  @override
  String get personalFunctionBack => 'Volver';

  @override
  String get personalFunctionRetry => 'Volver a intentar';

  @override
  String get personalFunctionTakeReady => 'Toma aceptada y lista';

  @override
  String get personalFunctionTakeNeeded => 'Falta una toma';

  @override
  String get personalFunctionSharedIntro =>
      'Graba la narración compartida una sola vez. Cada función conserva su propia apertura, cuerpo y cierre. Todo se queda en este dispositivo.';

  @override
  String personalFunctionCustomBasedOn(String source) {
    return 'Versión personalizada a partir de $source. Usa tus propias grabaciones y pistas de fondo. Esto no cambia la grabación oficial.';
  }

  @override
  String get personalFunctionTemplate => 'Plantilla de función';

  @override
  String get personalFunctionName => 'Nombre de la sesión';

  @override
  String get personalFunctionFocus10Bed => 'Pista de fondo de Focus 10';

  @override
  String get personalFunctionFocus11Bed => 'Pista de fondo de Focus 11';

  @override
  String get personalFunctionEnding => 'Final';

  @override
  String get personalFunctionSleepThenWake =>
      'Refuerzo durante el sueño y regreso a la vigilia';

  @override
  String get personalFunctionWakingNoSleep =>
      'Regreso a la vigilia sin etapa de sueño';

  @override
  String get personalFunctionVerifyCloser =>
      'Comprobé que el cierre de la función es adecuado para dormir';

  @override
  String get personalFunctionCloserStillPlays =>
      'Se reproduce el cierre, pero no el regreso a la vigilia ni la señal C1.';

  @override
  String get personalFunctionPremixed =>
      'Usar en su lugar una preparación ya mezclada';

  @override
  String get personalFunctionPremixedHelp =>
      'Elige solo un fragmento de preparación que termine en Focus 10. No uses una sesión completa con regreso a la vigilia. Esto sustituye la preparación hasta el conteo de Focus 10, no el resto de la narración compartida.';

  @override
  String get personalFunctionPreparationExcerpt => 'Fragmento de preparación';

  @override
  String get personalFunctionVerifyPremix =>
      'El fragmento termina en Focus 10 sin regresar a la vigilia';

  @override
  String get personalFunctionUsePrompts =>
      'Usar las tomas grabadas de la preparación';

  @override
  String personalFunctionRequiredTakes(String ready, String total) {
    return 'Tomas obligatorias listas: $ready de $total';
  }

  @override
  String personalFunctionGuidedCount(String ready, String total) {
    return 'Práctica guiada de esta función ($ready/$total)';
  }

  @override
  String personalFunctionSharedCount(String ready, String total) {
    return 'Narración compartida reutilizable ($ready/$total)';
  }

  @override
  String get personalFunctionReviewTimeline => 'Revisar en la línea de tiempo';

  @override
  String get personalFunctionChooseFunction => 'Elegir una función';

  @override
  String get personalFunctionSearch => 'Buscar funciones';

  @override
  String get personalFunctionNoMatches => 'No hay funciones que coincidan';

  @override
  String get personalFunctionBackToFunction =>
      'Volver a la configuración de la función';

  @override
  String get personalFunctionWordingHelp =>
      'Edita el texto antes de grabar. Si lo cambias, solo coincidirá con las tomas aceptadas que tengan exactamente esas palabras.';

  @override
  String get personalFunctionWords => 'Texto para leer';

  @override
  String get personalFunctionRestoreWording => 'Restaurar el texto de OCF';

  @override
  String personalFunctionPriorWording(String wording) {
    return 'Cargar el texto aceptado anteriormente: $wording';
  }

  @override
  String get personalFunctionUseWording => 'Usar este texto';

  @override
  String get personalFunctionOpenRecorder => 'Abrir la grabadora';

  @override
  String get sharedVoiceSetupLoadError =>
      'No se pudieron comprobar tus tomas guardadas. Vuelve a intentarlo.';

  @override
  String get sharedVoiceSetupRecordError =>
      'No se pudo abrir la grabadora. Tus tomas guardadas no cambiaron.';

  @override
  String get sharedVoiceSetupDone => 'Terminar por ahora';

  @override
  String sharedVoiceSetupProgress(String ready, String total) {
    return 'Tomas compartidas listas: $ready de $total';
  }

  @override
  String get sharedVoiceSetupRetry => 'Volver a intentar';

  @override
  String sharedVoiceSetupRecordNext(String prompt) {
    return 'Siguiente grabación: $prompt';
  }

  @override
  String get sharedVoiceSetupAllReady =>
      'Ya están listas todas las tomas compartidas estándar.';

  @override
  String get sharedVoiceSetupHelp =>
      'Graba estos textos estándar una vez y reutilízalos en las funciones personales. Graba los que quieras y vuelve cuando puedas. Los guiones propios de cada función siguen en el editor.';

  @override
  String get sharedVoiceSetupShowPrompts =>
      'Ver los textos compartidos por separado';

  @override
  String get recordingAffirmationsTitle => 'Grabar afirmaciones';

  @override
  String get recordingLocalPrivacy =>
      'Las grabaciones se quedan en este dispositivo. Usa auriculares para escucharlas.';

  @override
  String get recordingStopRecording => 'Detener grabación';

  @override
  String get recordingRecord => 'Grabar';

  @override
  String get recordingStopAudition => 'Detener la escucha de prueba';

  @override
  String get recordingAudition => 'Escuchar la grabación';

  @override
  String get recordingSave => 'Guardar grabación';

  @override
  String get recordingAccept => 'Aceptar esta toma';

  @override
  String get recordingRecordingMic => 'Grabando con el micrófono';

  @override
  String get recordingClipName => 'Nombre del fragmento';

  @override
  String get recordingIsAffirmation => 'Este fragmento es una afirmación';

  @override
  String get recordingAffirmationNote =>
      'Texto de la afirmación o nota (opcional)';

  @override
  String get recordingResumeAudition => 'Reanudar la escucha de prueba';

  @override
  String get recordingPauseAudition => 'Pausar la escucha de prueba';

  @override
  String get recordingAuditionProgress =>
      'Progreso de la escucha de la grabación';

  @override
  String get recordingStarting => 'Iniciando';

  @override
  String recordingProgressTime(String elapsed, String duration) {
    return '$elapsed de $duration';
  }

  @override
  String get recordingStartingAudition => 'Iniciando la escucha de prueba…';

  @override
  String get recordingAuditionComplete =>
      'Terminó la escucha de prueba. Ya puedes aceptar esta toma.';

  @override
  String get recordingAuditionRequired =>
      'Escucha el borrador hasta el final para habilitar Aceptar esta toma.';

  @override
  String get recordingVoiceAdjustments => 'Ajustes de voz opcionales';

  @override
  String get recordingAdjustedAudition => 'Escuchar el audio ajustado';

  @override
  String get recordingOriginalAudio => 'Audio original';

  @override
  String get recordingReduceRumble => 'Reducir el ruido grave';

  @override
  String get recordingReduceRumbleHelp =>
      'Reduce el ruido de frecuencias bajas, no las voces de fondo.';

  @override
  String get recordingNormalizeTake => 'Uniformar el volumen de la toma';

  @override
  String get recordingNormalizeTakeHelp =>
      'Ajusta toda la toma sin recortar las pausas.';

  @override
  String get recordingReAudition =>
      'Vuelve a escuchar la toma después de un cambio. Si aceptas el audio ajustado, el original también se conserva en la biblioteca.';

  @override
  String get recordingDiscard => 'Descartar este borrador';

  @override
  String get recordingSmallerScript => 'Reducir el tamaño del texto del guion';

  @override
  String get recordingLargerScript => 'Aumentar el tamaño del texto del guion';

  @override
  String get affirmationTrackFinishFailed =>
      'No se pudo completar la acción. Tus grabaciones y sesiones guardadas no cambiaron.';

  @override
  String get affirmationTrackTitle => 'Pista de afirmaciones grabada';

  @override
  String get affirmationTrackBreadcrumb => 'Grabar una pista';

  @override
  String get affirmationTrackInstructions =>
      'Graba tus propias palabras o elige un fragmento de voz que ya hayas grabado. Puedes añadir una pista de fondo local o binaural, si quieres.';

  @override
  String get affirmationTrackTrackName => 'Nombre de la pista';

  @override
  String get affirmationTrackRecordVoice => 'Grabar tu voz';

  @override
  String get affirmationTrackRecording => 'Grabación de afirmaciones';

  @override
  String get affirmationTrackVoiceLevel => 'Nivel de la voz';

  @override
  String get affirmationTrackBackground => 'Pista de fondo';

  @override
  String get affirmationTrackNoBackground => 'Sin fondo';

  @override
  String get affirmationTrackImportBed => 'Importar una pista de fondo';

  @override
  String get affirmationTrackBackgroundLevel => 'Nivel de la pista de fondo';

  @override
  String get affirmationTrackRepeatExplanation =>
      'La pista de fondo se repite si hace falta y termina junto con la grabación.';

  @override
  String get affirmationTrackPinWhenSaved =>
      'Fijar esta pista en Mi mañana al guardarla';

  @override
  String get affirmationTrackPreview => 'Escuchar vista previa de la pista';

  @override
  String get affirmationTrackSavedPinned =>
      'Se guardó la pista y se fijó en Mi mañana.';

  @override
  String get affirmationTrackSavedLocal =>
      'Se guardó la pista en este dispositivo.';

  @override
  String get affirmationTrackSave => 'Guardar pista de afirmaciones';

  @override
  String get affirmationTrackWorking => 'Procesando la pista de afirmaciones';

  @override
  String get practiceReaderAdded => 'Se añadió la afirmación.';

  @override
  String get practiceReaderUpdated => 'Se actualizó la afirmación.';

  @override
  String get practiceReaderFavoriteError =>
      'No se pudo cambiar el estado de favorito.';

  @override
  String get practiceReaderDeleteConfirm => '¿Eliminar esta afirmación?';

  @override
  String get practiceReaderDeleteExplanation =>
      'Esto elimina la afirmación personal y su marca de favorita en este dispositivo. Las copias de seguridad no cambian.';

  @override
  String get practiceReaderDelete => 'Eliminar afirmación';

  @override
  String get practiceReaderDeleted => 'Se eliminó la afirmación.';

  @override
  String get practiceReaderDeleteError =>
      'No se pudo eliminar la afirmación. Revisa tus elementos guardados antes de volver a intentarlo.';

  @override
  String get practiceReaderSavedOpenError =>
      'No se pudieron abrir los elementos guardados. No se hicieron cambios.';

  @override
  String get practiceReaderCatalogOpenError =>
      'No se pudo abrir la biblioteca pública de afirmaciones sin conexión.';

  @override
  String get practiceReaderLoading => 'Cargando elementos de práctica';

  @override
  String get practiceReaderEditHelp =>
      'Edita tus afirmaciones personales o crea una copia de una afirmación publicada.';

  @override
  String get practiceReaderAdd => 'Añadir afirmación';

  @override
  String get practiceReaderRecordTrack => 'Grabar una pista de afirmaciones';

  @override
  String get practiceReaderSearch => 'Buscar afirmaciones';

  @override
  String get practiceReaderBrowse => 'Explorar';

  @override
  String get practiceReaderPersonal => 'Mis afirmaciones';

  @override
  String get practiceReaderCategory => 'Categoría';

  @override
  String get practiceReaderAllCategories => 'Todas las categorías';

  @override
  String get practiceReaderSort => 'Ordenar por';

  @override
  String practiceReaderUnresolved(String count) {
    return 'Favoritas guardadas que no están en este catálogo sin conexión: $count. Sus referencias siguen guardadas.';
  }

  @override
  String get practiceReaderNoMatching => 'No hay afirmaciones que coincidan.';

  @override
  String get practiceReaderNoFavorites => 'No hay favoritas para mostrar.';

  @override
  String get practiceReaderNoPersonal => 'Aún no hay afirmaciones personales.';

  @override
  String get practiceReaderNone => 'No hay afirmaciones disponibles.';

  @override
  String get practiceReaderPersonalOptions =>
      'Opciones de la afirmación personal';

  @override
  String get practiceReaderOptions => 'Opciones de la afirmación';

  @override
  String get practiceReaderEdit => 'Editar afirmación';

  @override
  String get practiceReaderMakeCopy => 'Crear una copia personal';

  @override
  String get practiceReaderRemoveFavorite => 'Quitar de favoritas';

  @override
  String get practiceReaderAddFavorite => 'Añadir a favoritas';

  @override
  String get practiceReaderRecordThis => 'Grabar esta afirmación';

  @override
  String get practiceReaderUnavailableCue =>
      'El texto de la clave no está disponible';

  @override
  String get practiceReaderOcfFunction => 'Función de OCF';

  @override
  String get practiceReaderMorningIntro =>
      'Tus claves de la mañana en el orden en que las guardaste.';

  @override
  String get practiceReaderEditRoutine => 'Editar rutina de la mañana';

  @override
  String get practiceReaderNoRoutineReadOnly =>
      'Aún no hay una rutina. Importa una copia de seguridad del sitio web que contenga tu rutina de Mi mañana.';

  @override
  String get practiceReaderNoRoutine =>
      'Aún no hay una rutina. Edítala para añadir una clave personal o importa una copia de seguridad del sitio web.';

  @override
  String get practiceReaderMorningAffirmations => 'Afirmaciones de la mañana';

  @override
  String get practiceReaderFavoriteHelp =>
      'Marca una frase como favorita en Afirmaciones para que aparezca aquí.';

  @override
  String get practiceReaderChooseRoutineHelp =>
      'Usa Editar rutina de la mañana para elegir las frases que quieres ver aquí.';

  @override
  String get practiceReaderOpenAffirmations => 'Abrir Afirmaciones';

  @override
  String get practiceReaderDreaming => '¿Estoy soñando?';

  @override
  String get practiceReaderDreamCheckSafety =>
      'Haz una pausa y fíjate en lo que realmente observas. Haz la comprobación solo cuando sea seguro detenerte y prestar atención.';

  @override
  String get practiceReaderChooseCheck => 'Elegir comprobación y recordatorios';

  @override
  String get practiceReaderHabit => 'Crear el hábito';

  @override
  String get practiceReaderOtherChecks =>
      'Otras comprobaciones que puedes probar';

  @override
  String get practiceReaderAffirmationRequired => 'Escribe tu afirmación.';

  @override
  String get practiceReaderAffirmationLength =>
      'Usa un máximo de 500 caracteres.';

  @override
  String get practiceReaderSaveError =>
      'No se pudo guardar. Tu borrador sigue aquí.';

  @override
  String get practiceReaderNewAffirmation => 'Nueva afirmación';

  @override
  String get practiceReaderPrivateWords =>
      'Tus palabras se quedan en este dispositivo, a menos que exportes una copia de seguridad.';

  @override
  String get practiceReaderYourAffirmation => 'Tu afirmación';

  @override
  String get practiceReaderAffirmationCategory => 'Categoría de la afirmación';

  @override
  String get practiceReaderSaving => 'Guardando…';

  @override
  String get practiceReaderSave => 'Guardar afirmación';

  @override
  String get morningEditorAddCue => 'Añadir clave personal';

  @override
  String get morningEditorEditPersonal => 'Editar clave personal';

  @override
  String get morningEditorCueText => 'Texto de la clave';

  @override
  String get morningEditorKeepCue => 'Guardar clave';

  @override
  String get morningEditorSaveError =>
      'No se pudo guardar. Tus cambios siguen aquí.';

  @override
  String get morningEditorChooseGuide => 'Elegir una clave de la guía';

  @override
  String get morningEditorSave => 'Guardar rutina';

  @override
  String get morningEditorReorderHelp =>
      'Reordena o quita cualquier clave. El texto oficial no cambia; puedes editar las claves personales. No se aplica ningún cambio hasta que guardes.';

  @override
  String morningEditorCueOptions(String cue) {
    return 'Opciones para $cue';
  }

  @override
  String get morningEditorEditCue => 'Editar clave';

  @override
  String get morningEditorRemove => 'Quitar de la rutina';

  @override
  String get morningEditorAffirmationHelp =>
      'Elige y ordena las frases que quieras leer aquí. Si quitas una frase de Mi mañana, sigue disponible en Afirmaciones.';

  @override
  String get morningEditorAddAffirmations => 'Añadir afirmaciones';

  @override
  String get morningEditorUnavailable => 'Afirmación no disponible';

  @override
  String morningEditorAffirmationOptions(String wording) {
    return 'Opciones para $wording';
  }

  @override
  String morningEditorMoveUp(String wording) {
    return 'Subir: $wording';
  }

  @override
  String morningEditorMoveDown(String wording) {
    return 'Bajar: $wording';
  }

  @override
  String get morningEditorChooseAffirmations => 'Elegir afirmaciones';

  @override
  String get morningEditorNoMatching =>
      'No hay más afirmaciones que coincidan para añadir.';

  @override
  String morningEditorAddSelected(String count) {
    return 'Añadir selección ($count)';
  }

  @override
  String get morningPlaybackActionFailed =>
      'No se pudo completar la acción. Revisa tus sesiones guardadas.';

  @override
  String get morningPlaybackNoAdditional =>
      'No hay más sesiones guardadas. Primero guarda una mezcla personalizada, una línea de tiempo o una pista de afirmaciones grabada.';

  @override
  String get morningPlaybackAdded => 'Se añadió la sesión a Mi mañana.';

  @override
  String morningPlaybackRemove(String title) {
    return 'Quitar $title de Mi mañana';
  }

  @override
  String get morningPlaybackPlay => 'Reproducir sesión';

  @override
  String get morningPlaybackRemoved =>
      'Se quitó el acceso directo. La sesión guardada sigue en tu biblioteca.';

  @override
  String get morningPlaybackHeading => 'Sesiones fijadas';

  @override
  String get morningPlaybackGuidance =>
      'Inicia cualquiera de las sesiones guardadas que añadiste aquí. Nada se reproduce automáticamente.';

  @override
  String get morningPlaybackEmpty => 'Aún no hay sesiones fijadas.';

  @override
  String get morningPlaybackAdd => 'Añadir una sesión guardada';

  @override
  String get morningPlaybackPinPicker => 'Fijar una sesión guardada';

  @override
  String get morningPlaybackSearch => 'Buscar sesiones guardadas';

  @override
  String get morningPlaybackNoMatches => 'No hay coincidencias.';

  @override
  String get morningPlaybackNarrow => 'Busca para acotar los resultados.';

  @override
  String get sessionPortabilityImportCanceled => 'Se canceló la importación.';

  @override
  String sessionPortabilityIncludedCount(String included) {
    return 'Archivos de audio verificados en esta sesión: $included.';
  }

  @override
  String sessionPortabilityBlockCount(String blockCount) {
    return 'Bloques ordenados en la línea de tiempo: $blockCount';
  }

  @override
  String get sessionPortabilityMissingSources =>
      'Faltan archivos de audio. Añade los archivos correspondientes a la biblioteca para volver a vincularlos:';

  @override
  String get sessionPortabilityOpenWithoutPlay =>
      'Se abrirá la sesión sin iniciar la reproducción.';

  @override
  String get sessionPortabilityImport => 'Importar sesión';

  @override
  String get sessionPortabilityImportFailed =>
      'No se pudo importar esta sesión. No se reemplazó nada en tu biblioteca.';

  @override
  String get sessionPortabilityHeading => 'Importar y exportar sesiones';

  @override
  String get sessionPortabilityMixRecipe =>
      'Una receta guarda los ajustes de tu mezcla. El ZIP de una sesión incluye la portada y solo el audio que elijas abajo.';

  @override
  String get sessionPortabilityTimelineRecipe =>
      'Una receta guarda el orden de reproducción. Incluye todo el audio de abajo para reproducir el ZIP sin conexión y sin necesitar los archivos originales.';

  @override
  String get sessionPortabilityChosenCover =>
      'Portada seleccionada para la sesión';

  @override
  String get sessionPortabilityGeneratedCover =>
      'Portada: generada a partir de esta sesión';

  @override
  String get sessionPortabilityChooseCover => 'Elegir imagen de portada';

  @override
  String get sessionPortabilityWillGenerate =>
      'Esta sesión usará una portada generada.';

  @override
  String get sessionPortabilityUseGenerated => 'Usar portada generada';

  @override
  String get sessionPortabilityApply => 'Aplicar a la sesión actual';

  @override
  String get sessionPortabilityIncludeAudio => 'Incluir este audio en el ZIP';

  @override
  String get sessionPortabilityCompact =>
      'Preferir un ZIP de sesión más pequeño';

  @override
  String get sessionPortabilityCompactHelp =>
      'Copia solo los tramos usados de las pistas de fondo cuando no cambie la reproducción y ahorre espacio. Los fragmentos de voz y las pistas de fondo que necesitan repetirse por completo quedan intactos. Deja esta opción desactivada para incluir los archivos completos.';

  @override
  String get sessionPortabilityCompactUnavailable =>
      'Incluye todo el audio de la sesión para usar esta opción.';

  @override
  String get sessionPortabilityExportJson => 'Exportar receta en JSON';

  @override
  String get sessionPortabilityExportZip => 'Exportar sesión en ZIP';

  @override
  String get sessionPortabilityExportFlac => 'Exportar audio combinado (FLAC)';

  @override
  String get sessionPortabilityFlacVsZip =>
      'Un solo archivo de audio con la portada de la sesión. Usa un ZIP si quieres conservar la sesión editable.';

  @override
  String get sessionPortabilityCancelling =>
      'Cancelando la exportación de audio…';

  @override
  String get sessionPortabilityCancelAudio => 'Cancelar exportación de audio';

  @override
  String get sessionPortabilityOpenRecipe =>
      'Abrir receta en JSON o sesión en ZIP';

  @override
  String get sessionPortabilityWorkingFile =>
      'Procesando el archivo de la sesión';

  @override
  String get sessionPortabilityRenderingAudio => 'Generando el audio combinado';

  @override
  String get playerResume => 'Reanudar';

  @override
  String get playerPause => 'Pausar';

  @override
  String get playerOpen => 'Abrir En reproducción';

  @override
  String playerOpenTitled(String title) {
    return 'Abrir En reproducción: $title';
  }

  @override
  String playerRemaining(String clock) {
    return 'Quedan $clock';
  }

  @override
  String playerCover(String title) {
    return 'Portada de $title';
  }

  @override
  String playerElapsed(String clock) {
    return 'Tiempo transcurrido: $clock';
  }

  @override
  String playerSleepTimer(String time) {
    return 'Temporizador de apagado: $time';
  }

  @override
  String get playerVolume => 'Volumen de OCF';

  @override
  String playerVolumeMuted(String name) {
    return '$name: silenciado (0 %)';
  }

  @override
  String playerVolumeActive(String name, String volume) {
    return '$name: $volume';
  }

  @override
  String get playerVolumeHelp =>
      'Cambia solo el audio de OCF. Usa los controles de tu dispositivo para ajustar el volumen del sistema.';

  @override
  String get playerStartNew => 'Detener y preparar una sesión nueva';

  @override
  String get playerSessionDetails => 'Detalles de la sesión';

  @override
  String get playerSleepHelp =>
      'Solo cuenta mientras se reproduce audio. Al pausar la reproducción, también se pausa el temporizador.';

  @override
  String get playerPosition => 'Posición de reproducción';

  @override
  String playerPositionOf(String position, String duration) {
    return '$position de $duration';
  }

  @override
  String playerElapsedSpoken(String time) {
    return 'Tiempo transcurrido: $time';
  }

  @override
  String playerTotalSpoken(String time) {
    return 'Duración total: $time';
  }

  @override
  String get playerSeeking => 'Cambiando la posición…';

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
    return '$percent por ciento';
  }

  @override
  String get smartSettingsLoading =>
      'Cargando las opciones disponibles de Smart Play…';

  @override
  String get smartSettingsEmpty =>
      'No hay opciones de edición publicadas de Smart Play para esta sesión.';

  @override
  String get smartSettingsUnverified =>
      'No se pudieron verificar las opciones de Smart Play. Si usas una edición sin conexión, comprueba su descarga. La reproducción del original no cambia.';

  @override
  String get smartSettingsCheckingAudio => 'Comprobando el audio seleccionado…';

  @override
  String get smartSettingsCanceled =>
      'Se canceló la operación. El audio original no cambió.';

  @override
  String get smartSettingsFailed =>
      'No se pudo preparar Smart Play. El audio original no cambió.';

  @override
  String get smartSettingsStopCurrent =>
      'Detén la sesión actual para iniciar otra.';

  @override
  String get smartSettingsNavigationRoot => 'Audio oficial de OCF';

  @override
  String get smartSettingsHow =>
      'Elige solo las secciones que quieres cambiar. Smart Play combina la grabación original con los fragmentos compartidos en este dispositivo. La primera reproducción descarga el audio necesario.';

  @override
  String get smartSettingsImportOriginal =>
      'La selección del sitio web usa la grabación original. Vuelve atrás para reproducirla.';

  @override
  String get smartSettingsImportReview =>
      'Se cargaron las opciones del sitio web para que las revises. Pulsa Reproducir para usarlas.';

  @override
  String get smartSettingsImportSession =>
      'Usar las opciones importadas para esta sesión';

  @override
  String get smartSettingsImportDefault =>
      'Usar la opción predeterminada importada del sitio web';

  @override
  String get smartSettingsRemember =>
      'Recordar estas opciones para esta sesión';

  @override
  String get smartSettingsPlay => 'Reproducir con estas opciones';

  @override
  String get smartSettingsNeedChange =>
      'Para usar Smart Play, cambia al menos una sección. Para escuchar la grabación original, vuelve atrás.';

  @override
  String get smartSettingsPreparing => 'Preparando Smart Play';

  @override
  String get smartSettingsRetry => 'Volver a cargar las opciones de Smart Play';

  @override
  String smartSettingsTitle(String title) {
    return 'Smart Play: $title';
  }

  @override
  String smartSettingsOriginal(String option) {
    return 'Original ($option)';
  }

  @override
  String get smartSettingsVerifyOriginal => 'Verificando el audio original…';

  @override
  String smartSettingsVerifyClip(String clip) {
    return 'Verificando $clip…';
  }

  @override
  String get smartSettingsCombine => 'Combinando las secciones seleccionadas…';

  @override
  String get officialFocusBedChoose =>
      'Elegir una pista de fondo oficial de Focus';

  @override
  String get officialFocusBedCancelled =>
      'Se canceló la descarga. Puedes volver a intentarlo.';

  @override
  String get officialFocusBedDownloadFailed =>
      'No se pudo descargar la pista de fondo de Focus. Revisa la conexión y el espacio disponible y vuelve a intentarlo.';

  @override
  String get officialFocusBedHeading => 'Pistas de fondo oficiales de Focus';

  @override
  String get officialFocusBedDescription =>
      'Fondos estéreo sin narración. Puedes repetir una pista de fondo en sesiones más largas. La descarga se guarda en la biblioteca y funciona sin conexión. También puedes importar tu propio audio.';

  @override
  String get officialFocusBedDownloading =>
      'Descargando pista de fondo de Focus';

  @override
  String get officialFocusBedVerifying => 'Verificando y guardando…';

  @override
  String get officialFocusBedCancelDownload => 'Cancelar descarga';

  @override
  String officialFocusBedChooseLevel(String level) {
    return 'Elegir la pista de fondo oficial de Focus $level';
  }

  @override
  String officialFocusBedSizeAndDuration(String minutes, String megabytes) {
    return '$minutes min · $megabytes MB';
  }

  @override
  String get officialFocusBedRoleConflict =>
      'El mismo archivo ya está en la biblioteca, asignado a otro uso.';

  @override
  String get officialFocusBedCopyChanged =>
      'La copia de la biblioteca cambió. Elimínala de la biblioteca antes de volver a descargarla.';

  @override
  String get officialFocusBedDurationUnverified =>
      'Este dispositivo no pudo verificar la duración de la pista de fondo de Focus.';

  @override
  String get officialFocusBedEntryMismatch =>
      'La pista de fondo guardada no coincide con el registro oficial.';

  @override
  String get welcomeTourTitle => 'Recorrido rápido';

  @override
  String welcomeTourHeading(String appName) {
    return 'Te damos la bienvenida a $appName';
  }

  @override
  String get welcomeTourIntro =>
      'Empieza con una grabación oficial o crea tu propia sesión. No necesitas crear una cuenta.';

  @override
  String welcomeTourPlay(String playAction, String keepAction) {
    return 'Explora las grabaciones oficiales y elige $playAction. Usa $keepAction solo si quieres guardar una copia para más adelante.';
  }

  @override
  String get welcomeTourLibrary =>
      'Añade archivos WAV, FLAC o MP3 desde tu dispositivo. El audio que importes y tus grabaciones se quedan en este dispositivo.';

  @override
  String get welcomeTourCreate =>
      'Crea una línea de tiempo con bloques reutilizables o prueba una plantilla de función personal. Graba una sola vez las partes compartidas y reutilízalas.';

  @override
  String welcomeTourSettings(String system, String light, String dark) {
    return 'Elige $system, $light u $dark. Gestiona la caché de audio o elige dónde guardar las sesiones exportadas.';
  }

  @override
  String get welcomeTourDone => 'Listo';

  @override
  String get welcomeTourPlayAction => 'Reproducir última versión';

  @override
  String get practiceSettingsReadFailed =>
      'No se pudo leer la configuración local de práctica.';

  @override
  String get practiceSettingsWriteFailed =>
      'No se pudo cambiar la configuración local de práctica.';

  @override
  String get practiceClearCountTitle =>
      '¿Borrar los recuentos de escuchas completas?';

  @override
  String get practiceClearCountBody =>
      'Esto borra los recuentos de escuchas de este dispositivo. No cambia las marcas de aprendido, los favoritos, el audio ni las copias de seguridad exportadas.';

  @override
  String get practiceClearCounts => 'Borrar recuentos';

  @override
  String get practiceHistoryTitle => 'Historial de práctica';

  @override
  String get practiceHistoryCountToggle => 'Contar las escuchas completas';

  @override
  String get practiceHistoryCountHelp =>
      'Los recuentos son opcionales y se quedan en este dispositivo, salvo que exportes una copia de seguridad. Completa la reproducción de una grabación oficial original para contar una escucha de esa edición. Smart Play, detener la reproducción antes de tiempo y saltar partes sin escuchar no cuentan. Esto no cambia tus marcas de aprendido.';

  @override
  String get practiceHistoryClearAction =>
      'Borrar los recuentos de escuchas completas';

  @override
  String get morningCueOriginalHumanPlus => 'Human Plus original';

  @override
  String get morningCueSearch => 'Buscar claves';

  @override
  String get morningCueLoadFailed =>
      'No se pudo abrir el catálogo de claves. Las claves existentes no cambiaron.';

  @override
  String get morningCueLoading => 'Cargando las claves de las guías';

  @override
  String get morningCueEmpty => 'No se encontraron claves que coincidan.';

  @override
  String get morningCueAlreadyAdded => 'Ya añadido';

  @override
  String morningAffirmationPosition(int position) {
    return '$position. Afirmación';
  }

  @override
  String get morningSavedUnavailable => 'Sesión guardada no disponible';

  @override
  String get morningSavedUnavailableHelp =>
      'Restaura la sesión guardada o quítala de Mi mañana.';

  @override
  String get morningSavedRestoreAudioBeforePlay =>
      'Restaura el audio que falta para reproducir esta sesión.';

  @override
  String get morningSavedCustomTimeline => 'Línea de tiempo personalizada';

  @override
  String createTimelineVoiceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fragmentos de voz',
      one: '$count fragmento de voz',
    );
    return '$_temp0';
  }

  @override
  String get createTimelineUnspecified => 'Sin especificar';

  @override
  String get createClipFileType => 'Audio WAV';

  @override
  String createClipPositionSeconds(String position) {
    return '$position segundos';
  }

  @override
  String get recorderMicrophoneDenied =>
      'No se concedió permiso para usar el micrófono. Aún puedes reproducir audio.';

  @override
  String get recorderStartFailed =>
      'No se pudo iniciar la grabación. Revisa el micrófono y el espacio disponible.';

  @override
  String get recorderFinishFailed =>
      'La grabación no terminó correctamente. Se conservó el borrador.';

  @override
  String get recorderDraftPlaybackFailed =>
      'No se pudo reproducir este borrador correctamente.';

  @override
  String get recorderAdjustedCopyFailed =>
      'No se pudo preparar la copia ajustada. La grabación original no cambió.';

  @override
  String get recorderPlaybackFailed => 'No se pudo reproducir esta grabación.';

  @override
  String get recorderAuditionControlFailed =>
      'No se pudo pausar ni reanudar la escucha de prueba.';

  @override
  String get recorderNameRequired => 'Primero ponle un nombre a la grabación.';

  @override
  String get recorderNoSignal =>
      'No se captó ninguna señal del micrófono. Comprueba el permiso de acceso y vuelve a intentarlo. La toma anterior no cambió.';

  @override
  String get recorderSaveFailed =>
      'No se pudo guardar esta grabación. Revisa el espacio disponible. Se conservó el borrador local.';

  @override
  String get recorderFinishBeforeLeaving =>
      'Detén la grabación y guarda o descarta el borrador antes de salir.';

  @override
  String get recorderSpokenClip => 'Fragmento de voz';

  @override
  String get recorderAdjustedPreview =>
      'Escucha de prueba de la grabación ajustada';

  @override
  String get recorderPreview => 'Escucha de prueba de la grabación';

  @override
  String get backupPrivateStorageUnavailable =>
      'El almacenamiento privado para copias de seguridad no está disponible.';

  @override
  String get backupChooseOcfFile =>
      'Elige una copia de seguridad de la app de OCF (.ocfbackup).';

  @override
  String get backupPriorReviewPending =>
      'Primero revisa o descarta la copia de seguridad anterior.';

  @override
  String get backupPreparationInterrupted =>
      'Se interrumpió la preparación de la copia. Abre la copia original para volver a intentarlo. No se restauró ningún cambio.';

  @override
  String get backupPreparationFailed =>
      'No se pudo comprobar la copia. Revisa el espacio disponible y vuelve a intentarlo.';
}
