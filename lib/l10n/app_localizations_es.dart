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
      'Explora grabaciones oficiales, abre Favoritas o inicia Reproducción rápida con tu propio audio.';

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
  String get addAudio => 'Añadir WAV, FLAC, MP3 o M4A';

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
      'Crea una mezcla, una línea de tiempo, un recorrido Focus editable o una función OCF personalizada. Abre sesiones guardadas o graba tu propio audio.';

  @override
  String get customMix => 'Mezcla personalizada';

  @override
  String get buildMix => 'Crear una mezcla personalizada';

  @override
  String get buildTimeline => 'Crear una línea de tiempo para la sesión';

  @override
  String get playLocal => 'Reproducir audio local o sonido de fondo';

  @override
  String get buildPersonalFunction => 'Crear una función personal';

  @override
  String get acceptedTakesTitle => 'Gestionar tomas aceptadas';

  @override
  String get acceptedTakesHelp =>
      'Desvincula una toma para dejar de reutilizarla en esa indicación. La grabación seguirá en tu Biblioteca y las sesiones que ya la usan no cambiarán.';

  @override
  String get acceptedTakesEmpty => 'No hay tomas aceptadas que gestionar.';

  @override
  String get acceptedTakeUnavailable => 'Grabación no disponible';

  @override
  String acceptedTakePrompt(String prompt, String locale) {
    return 'Indicación: $prompt · $locale';
  }

  @override
  String get acceptedTakeWording => 'Ver el texto grabado';

  @override
  String get acceptedTakeUnassign => 'Desvincular toma';

  @override
  String get acceptedTakeUnassignTitle => '¿Desvincular esta toma?';

  @override
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  ) {
    return '¿Dejar de usar «$title» para la indicación $prompt ($locale)? Se conservarán la grabación y las sesiones existentes.';
  }

  @override
  String get acceptedTakeUnassigned =>
      'Se desvinculó la toma. Tu grabación y tus sesiones no cambiaron.';

  @override
  String get acceptedTakeUnassignFailed =>
      'No se pudo desvincular la toma. Revisa la asignación actual y vuelve a intentarlo.';

  @override
  String get acceptedTakeCancel => 'Cancelar';

  @override
  String get acceptedTakeRetry => 'Volver a cargar las tomas aceptadas';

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
      'Audio local, ruido estéreo, lluvia y oleaje. No necesitas una cuenta ni conexión.';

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
  String get regularLanguageHelp =>
      'El español, el portugués de Brasil, el francés y el chino simplificado incluyen textos y frases de activación provisionales traducidos para la práctica personal. Las grabaciones oficiales conservan su idioma original. En las versiones de Android con notificaciones localizadas, los mensajes de reproducción y recordatorios integrados siguen el idioma de la aplicación, con el inglés como alternativa. Tus propios textos no cambian. Al usar español, portugués de Brasil, francés o chino simplificado, puedes informar de un problema de traducción desde el índice de la guía de funciones, una guía o un guion traducidos, o la ayuda para escuchar. No se envía nada automáticamente.';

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
  String get browseEditionDownload => 'Ediciones sin conexión';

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
      'Quitar la marca de aprendizaje de la función personal';

  @override
  String get detailClearPersonalLearnedTitle =>
      '¿Quitar la marca de aprendizaje de esta función personal?';

  @override
  String detailClearPersonalLearnedConfirm(String title) {
    return '¿Quitar la marca de aprendizaje de la función personal «$title»? Se conservarán las demás marcas, el historial de escucha, las grabaciones y las sesiones.';
  }

  @override
  String get detailClearPersonalLearnedCancel => 'Cancelar';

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
  String get offlineEditionIncludeFocusBeds =>
      'Incluir fondos Focus para personalizar sin conexión';

  @override
  String get offlineEditionFocusBedsHelp =>
      'Descarga una sola vez los fondos Focus sin narración. Podrás reutilizarlos en sesiones personalizadas de distintas ediciones. Desactiva esta opción para descargar menos y solo reproducir.';

  @override
  String offlineEditionFocusBedsSize(String size) {
    return 'Fondos Focus · $size (compartidos entre ediciones)';
  }

  @override
  String offlineEditionFocusBedsRemaining(String size) {
    return 'Faltan $size de fondos Focus.';
  }

  @override
  String get offlineEditionFocusBedsReady =>
      'Los fondos Focus están listos para personalizar sin conexión.';

  @override
  String get offlineEditionAddFocusBeds => 'Añadir fondos Focus';

  @override
  String offlineEditionFocusBedProgress(String level) {
    return 'Guardando el fondo Focus $level para usarlo sin conexión';
  }

  @override
  String get offlineEditionAddTranscripts =>
      'Añadir transcripciones disponibles';

  @override
  String get offlineEditionTranscriptsProgress =>
      'Guardando transcripciones para usarlas sin conexión';

  @override
  String get offlineEditionTranscriptsReady =>
      'Las transcripciones están disponibles sin conexión.';

  @override
  String get offlineEditionOriginalsReady =>
      'Las grabaciones originales ya están descargadas.';

  @override
  String get offlineEditionAddSmart => 'Añadir Smart Play';

  @override
  String get offlineEditionIncludeSmart => 'Incluir Smart Play';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Añade opciones de reproducción sin conexión solo en OCF.';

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
      'Se eliminan las descargas de esta edición en la aplicación, incluidos ambos formatos, la reproducción inteligente y las transcripciones. Se conservan las grabaciones que guardaste por separado y las carpetas exportadas. Se conservan tus sesiones personalizadas, plantillas, grabaciones y otras ediciones. Los fondos Focus compartidos se conservan.';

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
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Comprobando la grabación $currentString de $totalString';
  }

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
  String officialStatusCopyProgress(int count, int total) {
    return 'Copiando grabaciones: $count de $total verificadas';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Se copiaron $countString grabaciones en $folder.';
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
  String get savedSessionsManage => 'Gestionar sesión guardada';

  @override
  String get savedSessionsEdit => 'Editar sesión';

  @override
  String get savedSessionsDelete => 'Eliminar sesión guardada';

  @override
  String savedSessionsConfirmDelete(String title) {
    return '¿Eliminar «$title»? También se retirará de Mi mañana. No se borrarán el audio de tu Biblioteca ni la secuencia en la que estás trabajando.';
  }

  @override
  String get savedSessionsProtected =>
      'Esta sesión no tiene una configuración local que se pueda editar.';

  @override
  String get savedSessionsManageError =>
      'No se pudo cambiar la sesión guardada. Vuelve a abrir Sesiones guardadas e inténtalo de nuevo.';

  @override
  String get reminderCustomSound => 'Sonido personalizado';

  @override
  String get reminderCustomChoose => 'Elegir un archivo de sonido';

  @override
  String get reminderCustomReplace => 'Cambiar el sonido personalizado';

  @override
  String get reminderCustomRemove => 'Quitar el sonido personalizado';

  @override
  String get reminderCustomMissing =>
      'El sonido personalizado guardado no está disponible. Elige un sonido y guarda los cambios para usarlo.';

  @override
  String get reminderCustomFailed =>
      'Elige un archivo WAV, MP3, FLAC, M4A u OGG compatible de hasta 8 segundos. Tu tono anterior no cambió.';

  @override
  String get reminderCustomRemovePending =>
      'Guarda los cambios para quitar el sonido personalizado. Hasta entonces, tus señales guardadas no cambiarán.';

  @override
  String morningPinMoveEarlier(String title) {
    return 'Subir $title';
  }

  @override
  String morningPinMoveLater(String title) {
    return 'Bajar $title';
  }

  @override
  String morningPinMoved(String title, int position) {
    return '$title se movió a la posición $position.';
  }

  @override
  String get morningPinOrderChanged =>
      'Los accesos directos de Mi mañana cambiaron. Revisa el orden actual y vuelve a intentarlo.';

  @override
  String get savedSessionsProtectedMix => 'Mezcla protegida';

  @override
  String get savedMixEditTitle => 'Editar mezcla guardada';

  @override
  String get savedMixEditHelp =>
      'Los cambios solo se aplican a esta mezcla guardada. La mezcla en la que estabas trabajando y el audio de tu Biblioteca no cambian.';

  @override
  String get savedMixLayerHelp =>
      'Elige un audio de tu Biblioteca para cada capa. Las grabaciones completas no se separan en pistas.';

  @override
  String get savedMixName => 'Nombre de la sesión';

  @override
  String get savedMixNameRequired => 'Escribe un nombre para la sesión.';

  @override
  String get savedMixTimer => 'Temporizador de apagado (segundos)';

  @override
  String get savedMixTimerHelp =>
      'Usa 0 para desactivar el temporizador. Puedes indicar hasta 86 400 segundos.';

  @override
  String get savedMixTimerInvalid =>
      'Introduce un número entero de 0 a 86 400.';

  @override
  String get savedMixSave => 'Guardar cambios';

  @override
  String get savedMixCheckFields =>
      'Revisa los campos resaltados antes de guardar.';

  @override
  String get savedMixSaveError =>
      'No se pudo guardar esta mezcla. Tus cambios siguen aquí para que puedas volver a intentarlo.';

  @override
  String get savedSessionsImportedCopy => 'Copia importada';

  @override
  String get savedSessionsRemoveImport => 'Quitar copia importada';

  @override
  String savedSessionsConfirmRemoveImport(String title) {
    return '¿Quitar de este dispositivo la copia de OCF de «$title»? También se quitarán el audio incluido en la copia y su acceso directo en Mi mañana. El archivo original y las demás copias no cambiarán.';
  }

  @override
  String get savedSessionsStopToRemoveImport =>
      'Detén la reproducción y espera a que termine cualquier importación en curso antes de quitar esta copia.';

  @override
  String get savedSessionsImportInUse => 'El audio importado sigue en uso';

  @override
  String savedSessionsImportInUseDetails(String title) {
    return 'No se quitó «$title». Quita o sustituye su audio en los elementos de abajo y vuelve a intentarlo.';
  }

  @override
  String get savedBedSwapAction =>
      'Sustituir la pista de fondo en toda esta sesión';

  @override
  String savedBedSwapFrom(String title) {
    return 'Pista de fondo actual: $title';
  }

  @override
  String savedBedSwapTo(String title) {
    return 'Reemplazo: $title';
  }

  @override
  String savedBedSwapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cambiarán $count bloques',
      one: 'Cambiará 1 bloque',
      zero: 'No hay bloques que se puedan cambiar juntos.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapBlock(int number, String title) {
    return 'Bloque $number: $title';
  }

  @override
  String savedBedSwapLinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count bloques usan fragmentos vinculados. Edítalos por separado para sustituir sus pistas de fondo.',
      one: '1 bloque usa un fragmento vinculado. Edita el bloque por separado para sustituir su pista de fondo.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapEditBlock(int number, String title) {
    return 'Editar bloque $number: $title';
  }

  @override
  String savedBedSwapVoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count bloques también usan esta grabación como voz. Seguirán necesitando el archivo original.',
      one: '1 bloque también usa esta grabación como voz. Seguirá necesitando el archivo original.',
    );
    return '$_temp0';
  }

  @override
  String get savedBedSwapPicker =>
      'Elegir otra pista de fondo de la Biblioteca';

  @override
  String get savedBedSwapNoBeds =>
      'No hay más pistas de fondo en la Biblioteca. Elige una pista de Enfoque oficial o importa una primero.';

  @override
  String get savedBedSwapDoesNotFit =>
      'La pista es demasiado corta para la duración de fondo guardada en estos bloques. Elige una que dure más.';

  @override
  String get savedBedSwapKeep =>
      'Las voces y los demás ajustes no cambian. No se eliminará ningún audio de la Biblioteca.';

  @override
  String get savedBedSwapApply => 'Sustituir y guardar';

  @override
  String get savedBedSwapFailed =>
      'No se pudo sustituir la pista de fondo. Vuelve a abrir la sesión guardada e inténtalo de nuevo.';

  @override
  String get savedBedSwapSaved =>
      'Se actualizó la sesión guardada. La grabación original sigue en la Biblioteca.';

  @override
  String get savedBedSwapStopPlayback =>
      'Detén la reproducción antes de sustituir la pista de fondo.';

  @override
  String get backupFileType => 'Copia de seguridad de la aplicación OCF';

  @override
  String get backupPrivateStorage =>
      'El almacenamiento privado para las copias de seguridad no está disponible.';

  @override
  String get backupOperationCancelled =>
      'Se canceló la operación de copia de seguridad.';

  @override
  String get backupLocalBusy =>
      'Los datos locales están en uso. Termina el otro cambio e inténtalo de nuevo.';

  @override
  String get backupPickerFailed =>
      'El selector de documentos no pudo completar la operación.';

  @override
  String get backupSaveUnverified =>
      'No se pudo verificar la copia de seguridad guardada. No la uses para migrar.';

  @override
  String get backupOperationFailed =>
      'No se pudo completar la operación de copia de seguridad. Comprueba el espacio disponible e inténtalo de nuevo.';

  @override
  String get maintenanceBackupInvalid =>
      'No se pudo verificar esta copia de seguridad. Comprueba el archivo y vuelve a revisarlo.';

  @override
  String get backupExportCopying =>
      'Copiando los datos para la copia de seguridad';

  @override
  String get backupExportBuilding => 'Creando el archivo de copia de seguridad';

  @override
  String get backupExportVerifying =>
      'Verificando el archivo de copia de seguridad';

  @override
  String get backupExportReviewing => 'Comprobando las grabaciones y sesiones';

  @override
  String get backupPreparing =>
      'Preparando y verificando la copia de seguridad';

  @override
  String get backupSaving => 'Guardando y verificando la copia de seguridad';

  @override
  String get backupSaveCancelled =>
      'Se canceló el guardado. Puedes elegir otra ubicación.';

  @override
  String backupSaved(String name) {
    return 'Se guardó y verificó $name.';
  }

  @override
  String get backupOpening => 'Abriendo la copia de seguridad';

  @override
  String get backupOpenCancelled => 'Se canceló la apertura.';

  @override
  String get backupChooseFileType =>
      'Elige una copia de seguridad de la aplicación OCF (.ocfbackup).';

  @override
  String get backupRestoring => 'Restaurando los datos revisados';

  @override
  String get backupStopPlayback =>
      'Detén la reproducción antes de restaurar una copia de seguridad de la aplicación.';

  @override
  String get backupReopenAfterRestore =>
      'Copia de seguridad restaurada. Vuelve a abrir OCF para actualizar los datos restaurados.';

  @override
  String backupRestoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'archivos',
      one: 'archivo',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tomas de voz reutilizables',
      one: 'toma de voz reutilizable',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'registros de la biblioteca',
      one: 'registro de la biblioteca',
    );
    return '$count $_temp0';
  }

  @override
  String get backupRestoredNoAdditions =>
      'Restauración completada. No se añadió ningún elemento nuevo.';

  @override
  String backupRestoredAdditions(String items) {
    return 'Restauración completada. Se añadió: $items.';
  }

  @override
  String get backupOpeningSavedReview =>
      'Abriendo la revisión guardada de la copia de seguridad';

  @override
  String get backupChecking => 'Comprobando la copia de seguridad';

  @override
  String get backupReviewingLocalChanges => 'Revisando los cambios locales';

  @override
  String get backupPreparingSelected =>
      'Preparando los elementos seleccionados';

  @override
  String get backupCheckingChanges =>
      'Comprobando la copia de seguridad y revisando los cambios';

  @override
  String get backupCareNote =>
      'Guarda una copia de seguridad fuera de la aplicación antes de desinstalarla o cambiar entre la versión preliminar y la de la tienda. La copia puede contener grabaciones de voz personales, sesiones, ajustes y datos de práctica. No incluye el audio oficial descargado.';

  @override
  String get backupExportSection => 'Hacer una copia';

  @override
  String get backupRestoreSection => 'Restaurar desde una copia';

  @override
  String get backupAllPortable => 'Todos los datos transferibles';

  @override
  String get backupFullScope =>
      'Si seleccionas todo, también se incluyen la mezcla en curso, la línea de tiempo y el audio importado.';

  @override
  String backupSelectedCategories(String categories) {
    return 'Categorías seleccionadas: $categories.';
  }

  @override
  String get backupSettingsScope =>
      'Incluye la apariencia guardada, Smart Play y las preferencias web compatibles. No incluye el idioma de la aplicación, las preferencias del visualizador ni los ajustes del sistema Android.';

  @override
  String backupSettingsSavedScope(String settings) {
    return 'Ajustes incluidos: $settings.';
  }

  @override
  String get backupPortableAppearance => 'Apariencia';

  @override
  String get backupPortableSmartPlay => 'Smart Play';

  @override
  String get backupPortableWebsite => 'Preferencias web compatibles';

  @override
  String get backupPortableWelcome => 'Pantalla de bienvenida';

  @override
  String get backupSettingsEmpty =>
      'No se encontraron preferencias guardadas de apariencia o Smart Play para incluir.';

  @override
  String get backupSettingsNotSelected =>
      'No seleccionaste los ajustes de apariencia y Smart Play.';

  @override
  String get backupRestoreFullScope =>
      'Si están disponibles, restaura las sesiones fijadas de Mi mañana, la mezcla en curso y la línea de tiempo junto con el resto de la copia.';

  @override
  String get atReuseVoice =>
      'Usa una grabación de voz de tu biblioteca, importa un archivo o graba uno nuevo.';

  @override
  String get atImportVoice => 'Importar una grabación de voz';

  @override
  String get backupPrepare =>
      'Preparar una copia de seguridad de la aplicación';

  @override
  String get backupSelectExport => 'Elegir qué incluir en la copia';

  @override
  String get backupOpen => 'Abrir una copia de seguridad de la aplicación';

  @override
  String get backupSelectRestore => 'Elegir qué restaurar';

  @override
  String get backupNotifyReview =>
      'Avisar cuando se pueda revisar la próxima copia de seguridad';

  @override
  String get backupNotifyReviewHelp =>
      'Opcional. El aviso no incluye detalles de la copia de seguridad. Si Android detiene la aplicación antes de que termine la preparación, vuelve a abrir la copia para intentarlo de nuevo.';

  @override
  String get backupRecheck =>
      'Volver a comprobar la copia de seguridad guardada';

  @override
  String get backupDiscardingSavedReview =>
      'Descartando la revisión guardada de la copia de seguridad';

  @override
  String get backupDiscardSavedReview =>
      'Descartar la revisión guardada de la copia de seguridad';

  @override
  String get backupCancelPreparation => 'Cancelar la preparación';

  @override
  String backupReadyToSave(int sessions, int takes) {
    return 'La copia está lista para guardar: $sessions sesiones y $takes tomas de voz reutilizables.';
  }

  @override
  String backupIncludedCategories(String categories) {
    return 'Categorías incluidas: $categories.';
  }

  @override
  String get backupSessionsAudio =>
      'La copia puede incluir las grabaciones que usan estas sesiones.';

  @override
  String backupMediaNotIncluded(int count) {
    return 'No se pudieron incluir $count referencias a archivos de audio.';
  }

  @override
  String get backupSaveAs => 'Guardar copia de seguridad como…';

  @override
  String backupReviewName(String name) {
    return 'Revisar: $name';
  }

  @override
  String get backupConflictHelp =>
      'Se conservarán los archivos y las grabaciones que presenten conflictos. Solo se restaurarán las adiciones revisadas y los registros compatibles.';

  @override
  String backupReviewCounts(int sessions, int takes) {
    return '$sessions sesiones en la copia · $takes tomas de voz reutilizables nuevas';
  }

  @override
  String backupReviewConflicts(int groups, int takes) {
    return 'Se conservan sin cambios $groups grupos de archivos y $takes tomas en conflicto';
  }

  @override
  String backupReviewMediaNeeded(int count) {
    return 'Todavía se necesitan los archivos de origen de $count referencias de audio.';
  }

  @override
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts) {
    return 'Registros de la biblioteca: $added nuevos, $duplicates ya presentes y $conflicts en conflicto.';
  }

  @override
  String get backupRestoreReviewed => 'Restaurar los datos revisados';

  @override
  String get backupClosingReview =>
      'Cerrando la revisión de la copia de seguridad';

  @override
  String get backupDiscardReview =>
      'Descartar la revisión de la copia de seguridad';

  @override
  String get backupCategoryVoice => 'Tomas de voz reutilizables';

  @override
  String get backupCategoryAffirmations => 'Afirmaciones y favoritos';

  @override
  String get backupCategoryLearned => 'Progreso de aprendizaje';

  @override
  String get backupCategorySessions => 'Sesiones guardadas y su audio';

  @override
  String get backupCategorySettings => 'Ajustes de apariencia y Smart Play';

  @override
  String get backupExportSelectionHelp =>
      'La copia solo incluye los elementos seleccionados. Las sesiones guardadas incluyen las grabaciones que usan si están disponibles, aunque no selecciones las tomas de voz reutilizables.';

  @override
  String get backupRestoreSelectionHelp =>
      'Primero comprobaremos la copia de seguridad. Se conservarán los elementos existentes. No se restaurará nada hasta que lo confirmes.';

  @override
  String get backupPrepareSelected => 'Preparar la copia con la selección';

  @override
  String get backupChooseFile => 'Elegir el archivo de copia de seguridad';

  @override
  String get backupInterruptedTitle =>
      'Restauración de copia de seguridad interrumpida';

  @override
  String get backupInterruptedHelp =>
      'OCF no pudo terminar de recuperar de forma segura una restauración interrumpida, así que no abrió tu biblioteca.';

  @override
  String get backupInterruptedPreserve =>
      'No desinstales OCF, no borres los datos de la aplicación ni elimines la copia de seguridad. Si los datos están en una unidad desconectada, vuelve a conectarla y abre OCF de nuevo. Si el problema persiste, conserva la carpeta de datos y la copia de seguridad externa tal como están.';

  @override
  String get storageActionFailed =>
      'No se pudo completar la operación de almacenamiento.';

  @override
  String get storageChecking => 'Comprobando…';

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
  String get storageRemoveOfflineConfirm =>
      '¿Eliminar las grabaciones sin conexión?';

  @override
  String get storageRemoveOfflineHelp =>
      'Se eliminarán las grabaciones guardadas individualmente. Se conservarán las ediciones completas, las copias exportadas, tu audio, tus sesiones y tus ajustes.';

  @override
  String get storageRemoveDownloads => 'Eliminar descargas';

  @override
  String storageFreed(String size) {
    return 'Se liberaron $size.';
  }

  @override
  String storageFreedWithSkipped(String size, int skipped) {
    return 'Se liberaron $size. No se pudieron eliminar $skipped archivos.';
  }

  @override
  String get storageCopyDataConfirm =>
      '¿Copiar los datos de la aplicación a otra carpeta?';

  @override
  String get storageCopyDataHelp =>
      'OCF usará la nueva carpeta cuando cierres y vuelvas a abrir la aplicación. Tus datos actuales se conservarán en su ubicación como copia de seguridad. La copia requiere espacio para todos los datos de la aplicación, incluidas las grabaciones sin conexión.';

  @override
  String get storageChooseParent => 'Elegir carpeta contenedora';

  @override
  String get storageTitle => 'Almacenamiento local';

  @override
  String get storageTemporaryOfficial => 'Audio oficial temporal';

  @override
  String get storageTemporaryHelp =>
      'Elimina el audio temporal de reproducción y el audio reutilizable de Smart Play. Conserva el catálogo, las descargas sin conexión, tus grabaciones, tus sesiones y tus ajustes.';

  @override
  String get storagePausedFocus => 'Descargas de audio en pausa';

  @override
  String get storageDiscardPausedFocus =>
      'Descartar descargas de audio en pausa';

  @override
  String get storageDiscardPausedFocusHelp =>
      'Solo se descartan las descargas sin terminar de grabaciones individuales, fondos Focus y audio de Smart Play. La próxima descarga empezará de cero. Las descargas completas y las grabaciones personales se conservan.';

  @override
  String get storageClearTemporary => 'Eliminar audio temporal';

  @override
  String get storageIndividuallyOffline =>
      'Grabaciones guardadas individualmente sin conexión';

  @override
  String storageEditionHelp(String tab, String catalog, String download) {
    return 'Para eliminar o copiar una edición completa, ve a $tab → $catalog → $download.';
  }

  @override
  String get storageOfflineHelp =>
      'Grabaciones oficiales que decidiste guardar en este dispositivo.';

  @override
  String get storageRemoveOffline => 'Eliminar descargas sin conexión';

  @override
  String get storageRefreshSizes => 'Actualizar tamaños de almacenamiento';

  @override
  String get storageExportFolder => 'Carpeta de exportación de sesiones';

  @override
  String get storageExportUnavailable =>
      'Esta carpeta no está disponible. Guardar como usará otra ubicación.';

  @override
  String get storageExportHelp =>
      'Carpeta sugerida para exportar sesiones como ZIP y JSON. Puedes elegir otra carpeta al guardar. Los archivos existentes y los datos de la aplicación no se moverán.';

  @override
  String get storageAppleExportHelp =>
      'En los dispositivos Apple, elige el destino de cada exportación en el selector del sistema Archivos o Guardar. Los archivos existentes y los datos privados de la aplicación no se moverán.';

  @override
  String get storageChooseExport => 'Elegir carpeta de exportación';

  @override
  String get storageResetExport => 'Restablecer carpeta de exportación';

  @override
  String get storageDataFolder => 'Carpeta de datos de la aplicación';

  @override
  String get storagePreviousFolder =>
      'Carpeta anterior, conservada como copia de seguridad:';

  @override
  String get storagePendingFolder =>
      'Cierra y vuelve a abrir OCF para copiar los datos de la aplicación y cambiar a:';

  @override
  String get storageCancelFolderChange => 'Cancelar el cambio de carpeta';

  @override
  String get storageChooseDataFolder =>
      'Elegir carpeta de datos de la aplicación';

  @override
  String get storageAndroidPrivateHelp =>
      'Android mantiene las grabaciones, los ajustes y las sesiones en el almacenamiento privado de la aplicación. Exporta las sesiones que quieras trasladar.';

  @override
  String get storageCheckingSemantics => 'Comprobando el almacenamiento local';

  @override
  String get storageAndroidPicker => 'Selector de archivos de Android';

  @override
  String get storageSystemPicker => 'Selector de archivos del sistema';

  @override
  String get storageStopPlaybackTransfer =>
      'Detén la reproducción y espera a que terminen las transferencias.';

  @override
  String get storageStopPlaybackBeforeClear =>
      'Detén la reproducción antes de eliminar el audio.';

  @override
  String get storagePlaybackStarted =>
      'Comenzó la reproducción. Se detuvo la limpieza.';

  @override
  String get storageTargetUnavailable =>
      'La carpeta seleccionada no está disponible.';

  @override
  String get storageChooseOutsideCurrent =>
      'Elige una carpeta fuera de la carpeta actual de datos de la aplicación.';

  @override
  String get storageCancelPendingTarget =>
      'Cancela el cambio pendiente antes de elegir otra carpeta.';

  @override
  String get personalDraftTitle =>
      'Vista previa del guion de la función personal';

  @override
  String get personalDraftNotBundled =>
      'Este idioma no incluye vistas previas de guiones de funciones personales.';

  @override
  String get personalDraftInvalid =>
      'No se pudo verificar la vista previa local del guion.';

  @override
  String get personalDraftFunctionUnavailable =>
      'Esta función no tiene vista previa del guion en el idioma seleccionado.';

  @override
  String personalDraftGated(String reference) {
    return 'Esta vista previa del guion no está disponible. La señal hablada $reference aún no ha pasado las comprobaciones de la fuente de Core para este idioma.';
  }

  @override
  String get personalDraftReadFailed =>
      'No se pudieron leer los guiones locales o las tomas guardadas. No se modificaron los datos.';

  @override
  String get personalDraftReadOnly =>
      'Solo texto provisional. No se puede grabar ni reproducir audio en esta vista previa.';

  @override
  String personalDraftSavedTake(String section) {
    return '$section · Toma guardada';
  }

  @override
  String get libraryAudioKind => '¿Qué tipo de audio es?';

  @override
  String get libraryRoleAmbience => 'Ambiente';

  @override
  String get libraryRoleNarration => 'Narración';

  @override
  String get libraryRoleAffirmation => 'Afirmación';

  @override
  String get libraryRoleSignalBed => 'Fondo de señal';

  @override
  String get libraryRoleComplete => 'Grabación completa';

  @override
  String get libraryImportFailed =>
      'No se pudo importar el audio. Comprueba el archivo y el espacio disponible, e inténtalo de nuevo.';

  @override
  String get libraryRenamed => 'Se cambió el nombre de la grabación.';

  @override
  String get libraryRenameFailed =>
      'No se pudo cambiar el nombre de esta grabación.';

  @override
  String get libraryDeleteConfirmation => '¿Eliminar esta grabación?';

  @override
  String libraryDeleteWarning(String title) {
    return '«$title» se eliminará de la biblioteca de OCF de este dispositivo. No se modificarán los archivos originales ni las copias exportadas.';
  }

  @override
  String get libraryRemoveTitle => 'Eliminar grabación';

  @override
  String get libraryDeleted => 'Se eliminó la grabación.';

  @override
  String get libraryRemoveFailed =>
      'No se pudo eliminar la grabación. Vuelve a abrir la biblioteca e inténtalo de nuevo.';

  @override
  String get libraryReferencedSessionStale =>
      'Esta sesión guardada ya no se puede editar.';

  @override
  String get libraryOpenSessionFailed => 'No se pudo abrir la sesión guardada.';

  @override
  String get libraryReadAudioFailed => 'No se pudo leer este archivo de audio.';

  @override
  String get libraryOpenAudioFailed =>
      'No se pudo abrir este archivo de audio.';

  @override
  String get libraryOpenAudioRetry =>
      'No se pudo abrir este archivo de audio. Comprueba el formato y el espacio disponible.';

  @override
  String get libraryStarterFailed => 'No se pudo cargar el audio de ejemplo.';

  @override
  String get libraryExcerptBadge => 'Fragmento';

  @override
  String libraryRecordingOptions(String title) {
    return 'Opciones de $title';
  }

  @override
  String get libraryRenameMenu => 'Cambiar nombre…';

  @override
  String get libraryTrimMenu => 'Recortar una copia…';

  @override
  String get libraryDeleteMenu => 'Eliminar grabación…';

  @override
  String get libraryRenameTitle => 'Cambiar nombre de la grabación';

  @override
  String get libraryRecordingName => 'Nombre de la grabación';

  @override
  String get libraryRenameAction => 'Cambiar nombre';

  @override
  String get libraryAudioInUse => 'El audio sigue en uso';

  @override
  String libraryAudioInUseHelp(String title) {
    return 'No se eliminó «$title». Quítalo o sustitúyelo en los elementos que permitan la edición.';
  }

  @override
  String get libraryEditReference => 'Editar';

  @override
  String get libraryProtectedImport => 'Sesión importada protegida';

  @override
  String get libraryNotEditableHere => 'No se puede editar aquí';

  @override
  String get libraryEditBlock => 'Editar bloque';

  @override
  String get libraryDone => 'Listo';

  @override
  String libraryTimelineReference(String title, int number, String block) {
    return 'Línea de tiempo en edición «$title» · Bloque $number: «$block»';
  }

  @override
  String libraryPresetReference(int number, String block) {
    return 'Bloque guardado $number: «$block»';
  }

  @override
  String get libraryUseAcceptedTake => 'una toma aceptada de una plantilla';

  @override
  String get libraryUseSavedMix => 'la mezcla guardada';

  @override
  String get libraryUseOpenMix => 'la mezcla abierta';

  @override
  String get libraryNameLimit =>
      'Escribe un nombre de hasta 120 caracteres para la grabación.';

  @override
  String get libraryImportedRenameGuard =>
      'No se puede cambiar el nombre del audio de una sesión importada.';

  @override
  String get libraryRecordingUnavailable =>
      'La grabación seleccionada no está disponible.';

  @override
  String get libraryRecordingMetadataMismatch =>
      'Los metadatos de la grabación seleccionada no coinciden.';

  @override
  String get libraryChooseAudioFormat =>
      'Elige un archivo WAV, FLAC, MP3 o M4A (OGG en Android y Linux).';

  @override
  String get libraryUnsupportedEncoding =>
      'Este audio está dañado o utiliza un códec no compatible con este dispositivo. Prueba con WAV, FLAC o MP3.';

  @override
  String get libraryLocalCopyChanged =>
      'La copia local cambió y no se sobrescribió.';

  @override
  String get libraryAndroidPickerRetry =>
      'El selector de Android no pudo abrir el archivo seleccionado. Vuelve a elegirlo.';

  @override
  String get libraryTelevisionPickerUnavailable =>
      'Este televisor no tiene un selector de archivos del sistema. Usa un elemento guardado en la biblioteca o audio de OCF descargado.';

  @override
  String get libraryProtectedAudioGuard =>
      'Este audio pertenece a una sesión importada. No se modificaron sus archivos.';

  @override
  String get libraryReopenBeforeDelete =>
      'Vuelve a abrir la biblioteca antes de intentarlo de nuevo.';

  @override
  String get libraryVerifyReferencesFailed =>
      'No se pudieron verificar las sesiones guardadas o las plantillas. No se eliminó el audio.';

  @override
  String get diagTitle => 'Diagnósticos de la aplicación';

  @override
  String get diagCleared => 'Se borraron los diagnósticos.';

  @override
  String get diagClearFailed =>
      'No se pudieron borrar los diagnósticos guardados.';

  @override
  String get diagReading => 'Leyendo los diagnósticos';

  @override
  String get diagIntro =>
      'Los diagnósticos están desactivados de forma predeterminada. Si los activas, OCF guarda un pequeño registro local de acciones y códigos de error de la aplicación. No incluye títulos, grabaciones, ajustes, rutas de archivos ni errores sin procesar. No se envía nada automáticamente. Desactivarlos detiene la recopilación y la revisión de informes. Puedes borrar los eventos guardados en cualquier momento.';

  @override
  String get diagReview => 'Revisar el informe del problema';

  @override
  String get diagRefresh => 'Actualizar';

  @override
  String get diagClear => 'Borrar diagnósticos';

  @override
  String get diagDiskUnavailable =>
      'Los diagnósticos guardados no están disponibles. Es posible que algunos eventos recientes solo estén disponibles hasta que cierres la aplicación.';

  @override
  String get diagRecent => 'Eventos recientes de la aplicación';

  @override
  String get diagEmpty => 'Todavía no hay eventos de diagnóstico.';

  @override
  String get diagScreenshotFailed =>
      'No se pudo previsualizar la captura. Elige una imagen PNG o JPEG sin animación de menos de 8 MB.';

  @override
  String get diagActionFailed =>
      'No se pudo completar la acción. Puedes seleccionar el texto del informe más abajo.';

  @override
  String get diagShareUnavailable =>
      'La función de compartir de Android no está disponible.';

  @override
  String get diagShareCanceled => 'Se canceló el uso compartido.';

  @override
  String get diagScreenshotEncodingFailed =>
      'No se pudo preparar la captura. Quítala y vuelve a intentarlo, o adjúntala manualmente.';

  @override
  String get diagShareOpened => 'Se abrió el menú para compartir de Android.';

  @override
  String get diagShareFailed =>
      'No se pudo abrir el menú para compartir. Copia el informe o adjunta la imagen manualmente.';

  @override
  String get diagCopied => 'Se copió el informe revisado.';

  @override
  String get diagEmailOpened =>
      'Se abrió un borrador de correo. OCF no lo envió.';

  @override
  String diagEmailLaunchFailed(String address) {
    return 'No se pudo abrir un borrador de correo. Copia el informe y envíalo a $address.';
  }

  @override
  String get diagGithubOpened =>
      'Se abrió GitHub. Pega el informe si decides publicarlo.';

  @override
  String get diagGithubFailed =>
      'No se pudo abrir GitHub. Copia el informe y visita la página de problemas de la aplicación OCF.';

  @override
  String get diagPreparing => 'Preparando el informe';

  @override
  String get diagReviewInstructions =>
      'Revisa el informe tal como aparece abajo. Añade lo que ocurrió a tu borrador y omite los datos privados. La opción de correo abre un borrador. Los informes en GitHub son públicos: copia este informe, abre GitHub y pégalo solo si quieres compartirlo. OCF no envía ni publica nada.';

  @override
  String get diagNoteLabel => '¿Qué estabas intentando hacer? (opcional)';

  @override
  String get diagNoteHelp =>
      'Omite los datos personales, las contraseñas y los enlaces privados.';

  @override
  String get diagIncludeModel => 'Incluir la marca y el modelo del dispositivo';

  @override
  String get diagReadingModel => 'Leyendo la marca y el modelo…';

  @override
  String get diagModelUnavailable =>
      'La marca y el modelo no están disponibles en este dispositivo.';

  @override
  String get diagModelOptional =>
      'Opcional. Está desactivado a menos que marques esta opción.';

  @override
  String get diagReportText => 'Texto del informe';

  @override
  String diagEmailRecipient(String address) {
    return 'Enviar por correo a: $address';
  }

  @override
  String diagDraftSubject(String subject) {
    return 'Asunto del correo y título en GitHub: $subject';
  }

  @override
  String diagGithubAddress(String address) {
    return 'GitHub: $address';
  }

  @override
  String diagGithubDraft(String body) {
    return 'Texto del borrador de GitHub: $body';
  }

  @override
  String get diagScreenshotHelp =>
      'Captura opcional: comprueba que no incluya datos personales. Los botones para abrir borradores de correo y GitHub no adjuntan imágenes. Si quieres añadir una, adjúntala desde tu dispositivo después de abrir el borrador.';

  @override
  String get diagChooseScreenshot => 'Previsualizar una captura';

  @override
  String get diagReplaceScreenshot => 'Elegir otra captura';

  @override
  String get diagRemoveScreenshot => 'Quitar captura';

  @override
  String get diagNoScreenshot =>
      'La vista previa de capturas no está disponible dentro de la aplicación en esta plataforma.';

  @override
  String get diagScreenshotSemantics =>
      'Captura seleccionada, solo para revisión local';

  @override
  String get diagShareInstructions =>
      'Compartir en este dispositivo abre el menú de Android con el texto revisado y, si seleccionaste una, la imagen previsualizada. Tú eliges la aplicación receptora. Esa aplicación puede guardar una copia.';

  @override
  String get diagShare => 'Compartir en este dispositivo';

  @override
  String get diagCopy => 'Copiar informe';

  @override
  String get diagEmail => 'Abrir borrador de correo';

  @override
  String get diagGithub => 'Abrir borrador en GitHub';

  @override
  String get diagFallback =>
      'No se pudo terminar de cargar esta pantalla. Para obtener detalles, abre Ajustes → Acerca de OCF → Diagnósticos de la aplicación.';

  @override
  String get maintenanceDiagSubject => 'Problema en la app de OCF';

  @override
  String get maintenanceDiagGitHubBody =>
      'Pega aquí el informe que revisaste en OCF. Añade los pasos y comprueba que no haya datos privados antes de publicarlo.';

  @override
  String get maintenanceDiagNotRecorded => 'No se registró';

  @override
  String get maintenanceDiagOther => 'Otro';

  @override
  String get maintenanceDiagWhatHappened => 'Qué pasó:';

  @override
  String get maintenanceDiagWhatExpected => 'Qué esperaba:';

  @override
  String get maintenanceDiagSteps => 'Pasos para reproducir el problema:';

  @override
  String maintenanceDiagVersion(String version, String build) {
    return 'Versión de OCF: $version (compilación $build)';
  }

  @override
  String maintenanceDiagOS(String platform, String release) {
    return 'Sistema operativo: $platform $release';
  }

  @override
  String maintenanceDiagArch(String arch) {
    return 'Arquitectura: $arch';
  }

  @override
  String get maintenanceDiagRecent =>
      'Eventos recientes de diagnóstico (primero los más recientes):';

  @override
  String get maintenanceDiagNoEvents => 'No hay eventos registrados.';

  @override
  String maintenanceDiagNote(String note) {
    return 'Qué intentaba hacer:\n$note\n';
  }

  @override
  String maintenanceDiagDevice(String device) {
    return 'Marca y modelo del dispositivo: $device';
  }

  @override
  String get recMicDenied =>
      'No se concedió permiso para usar el micrófono. Aún puedes reproducir audio.';

  @override
  String get recStartFailed =>
      'No se pudo iniciar la grabación. Comprueba el micrófono y el espacio disponible.';

  @override
  String get recFinishFailed =>
      'La grabación no terminó correctamente. Se conservó tu borrador.';

  @override
  String get recSpokenClip => 'Fragmento hablado';

  @override
  String get recAdjustedPreview => 'Vista previa de la grabación ajustada';

  @override
  String get recPreview => 'Vista previa de la grabación';

  @override
  String get recDraftDidNotPlay =>
      'No se pudo reproducir este borrador correctamente.';

  @override
  String get recAdjustFailed =>
      'No se pudo preparar la copia ajustada. Tu grabación original no cambió.';

  @override
  String get recPlayFailed => 'No se pudo reproducir esta grabación.';

  @override
  String get recPauseFailed =>
      'No se pudo pausar o reanudar la escucha de prueba.';

  @override
  String get recNameFirst => 'Primero ponle un nombre a esta grabación.';

  @override
  String get recNoSignal =>
      'No se captó señal del micrófono. Comprueba el acceso al micrófono e inténtalo de nuevo. Tu toma anterior no cambió.';

  @override
  String get recStoreBusy =>
      'Los datos guardados están en uso. Inténtalo de nuevo cuando termine la operación actual.';

  @override
  String get recSaveFailed =>
      'No se pudo guardar esta grabación. Comprueba el espacio disponible. Se conservó el borrador local.';

  @override
  String get recBeforeLeaving =>
      'Detén la grabación y guarda o descarta el borrador antes de salir.';

  @override
  String get recBackToSetup => 'Volver a la configuración de la función';

  @override
  String get recAffirmations => 'Grabar afirmaciones';

  @override
  String get recPrivacyHelp =>
      'Las grabaciones se quedan en este dispositivo. Usa auriculares para escucharlas antes de guardarlas.';

  @override
  String get recStop => 'Detener grabación';

  @override
  String get recRecord => 'Grabar';

  @override
  String get recStopAudition => 'Detener la escucha de prueba';

  @override
  String get recAudition => 'Escuchar la grabación de prueba';

  @override
  String get recSave => 'Guardar grabación';

  @override
  String get recAccept => 'Aceptar esta toma';

  @override
  String get recRecordingLive => 'Grabando desde el micrófono';

  @override
  String get recClipName => 'Nombre del fragmento';

  @override
  String get recIsAffirmation => 'Este fragmento es una afirmación';

  @override
  String get recAffirmationNote => 'Texto de la afirmación o nota (opcional)';

  @override
  String get recResumeAudition => 'Reanudar la escucha de prueba';

  @override
  String get recPauseAudition => 'Pausar la escucha de prueba';

  @override
  String get recProgress => 'Progreso de la escucha de prueba';

  @override
  String get recStarting => 'Iniciando';

  @override
  String recProgressOf(String elapsed, String duration) {
    return '$elapsed de $duration';
  }

  @override
  String get recStartingAudition => 'Iniciando la escucha de prueba…';

  @override
  String get recAuditionComplete =>
      'Terminó la escucha de prueba. Ya puedes aceptar esta toma.';

  @override
  String get recAuditionRequired =>
      'Escucha el borrador hasta el final para habilitar la opción Aceptar esta toma.';

  @override
  String get recOptionalAdjustments => 'Ajustes de voz opcionales';

  @override
  String get recAuditionAdjusted => 'Escuchar el audio ajustado';

  @override
  String get recOriginalAudio => 'Audio original';

  @override
  String get recReduceRumble => 'Reducir el ruido grave';

  @override
  String get recReduceRumbleHelp =>
      'Reduce el ruido de baja frecuencia, no las voces de fondo.';

  @override
  String get recLevelVolume => 'Nivelar el volumen de la toma';

  @override
  String get recLevelVolumeHelp =>
      'Ajusta toda la toma sin recortar las pausas.';

  @override
  String get recReadjustHelp =>
      'Vuelve a escuchar la toma después de hacer un cambio. Si aceptas el audio ajustado, el original también se conserva en la biblioteca.';

  @override
  String get recDiscard => 'Descartar este borrador';

  @override
  String get recReadAloud => 'Lee esto en voz alta';

  @override
  String get recSmaller => 'Reducir el tamaño del texto del guion';

  @override
  String get recLarger => 'Aumentar el tamaño del texto del guion';

  @override
  String get pfBackCreate => 'Volver a Crear';

  @override
  String get pfBack => 'Volver';

  @override
  String get pfBackSetup => 'Volver a la configuración de la función';

  @override
  String get pfTitle => 'Función personal';

  @override
  String get pfCustom => 'Función personalizada';

  @override
  String get pfLoadFailed =>
      'No se pudieron cargar los textos ni las grabaciones locales. No se modificó lo que guardaste.';

  @override
  String get pfRoleConflict =>
      'Ese archivo ya está en la biblioteca con otro uso.';

  @override
  String get pfImportFailed => 'No se pudo importar este audio local.';

  @override
  String get pfChooseOptions =>
      'Termina de elegir los fondos sonoros y confirma tus opciones de cierre y preparación.';

  @override
  String get pfChooseBeds =>
      'Elige fondos sonoros locales válidos para Foco 10 y 11.';

  @override
  String get pfChoosePremix =>
      'Elige una grabación de preparación premezclada.';

  @override
  String get pfTimingOverlap =>
      'Una frase grabada sobrepasa el límite de un bloque editable.';

  @override
  String get pfUnknownSection => 'Sección de la sesión OCF desconocida.';

  @override
  String get pfRequiresOwnPrep =>
      'Graba la preparación de esta función para mantener el orden de sus ejercicios guiados.';

  @override
  String get pfNeedsSleep =>
      'Para seguir durmiendo, hace falta la etapa de sueño.';

  @override
  String get pfPremixDoesNotFit =>
      'La preparación premezclada elegida no cabe en la sesión.';

  @override
  String get pfTimingLinks =>
      'El plan de la Función personal contiene referencias de tiempo incorrectas.';

  @override
  String get pfMissingTake => 'Falta una toma de voz obligatoria.';

  @override
  String get pfTakesOverlap =>
      'Las tomas grabadas se superponen o exceden el límite de la línea de tiempo.';

  @override
  String get pfInvalidName => 'Usa un nombre de entre 1 y 120 caracteres.';

  @override
  String get pfInvalidAudio =>
      'Selecciona un archivo de audio de la biblioteca.';

  @override
  String get pfInvalidTime => 'Elige un tiempo entre cero y 24 horas.';

  @override
  String get pfInvalidLevels =>
      'Ajusta los niveles de audio entre cero y el 100 %.';

  @override
  String get pfInvalidBlock =>
      'Elige un fondo y su duración, o agrega voz que quepa en el bloque.';

  @override
  String pfVoicePastEnd(String title) {
    return 'Un clip de voz sobrepasa el final de «$title».';
  }

  @override
  String get pfAssembleFailed => 'No se pudo preparar esta sesión.';

  @override
  String get pfRetry => 'Reintentar';

  @override
  String get pfAcceptedTake => 'Toma aceptada lista';

  @override
  String get pfNeedsTake => 'Falta una toma';

  @override
  String get pfSetupHelp =>
      'Graba la narración compartida una sola vez. Cada función tiene su propia apertura, parte principal y cierre. Todo se queda en este dispositivo.';

  @override
  String pfSeedHelp(String title) {
    return 'Función personalizada a partir de $title. Usa tus propias grabaciones y fondos sonoros. Esto no cambia la grabación oficial.';
  }

  @override
  String get pfTemplate => 'Plantilla de la función';

  @override
  String get pfSessionName => 'Nombre de la sesión';

  @override
  String pfFocusBed(int level) {
    return 'Fondo de Foco $level';
  }

  @override
  String pfImportFocus(int level) {
    return 'Importar fondo de Foco $level';
  }

  @override
  String get pfEnding => 'Final de la sesión';

  @override
  String get pfSleepWake => 'Refuerzo durante el sueño y regreso a la vigilia';

  @override
  String get pfWakeOnly => 'Regreso a la vigilia sin etapa de sueño';

  @override
  String get pfLeaveAsleep => 'Seguir durmiendo';

  @override
  String get pfSleepConfirm =>
      'Comprobé que el cierre de la función es adecuado para dormir';

  @override
  String get pfSleepHelp =>
      'Se reproduce el cierre, pero no el regreso a la vigilia ni la señal C1.';

  @override
  String get pfPremix => 'Usar una preparación premezclada';

  @override
  String get pfPremixHelp =>
      'Elige solo un fragmento de preparación que termine en Foco 10. No uses una sesión completa con regreso a la vigilia. Esto reemplaza la preparación hasta el conteo de Foco 10, no el resto de la narración compartida.';

  @override
  String get pfPrepExcerpt => 'Fragmento de preparación';

  @override
  String get pfImportPrep => 'Importar fragmento de preparación';

  @override
  String get pfPremixConfirm =>
      'El fragmento termina en Foco 10 sin regreso a la vigilia';

  @override
  String get pfUsePrompts => 'Usar las tomas de preparación grabadas';

  @override
  String pfReadyCount(int ready, int total) {
    return 'Tomas obligatorias listas: $ready de $total';
  }

  @override
  String pfPracticeCount(int ready, int total) {
    return 'Práctica guiada de la función ($ready/$total)';
  }

  @override
  String pfSharedCount(int ready, int total) {
    return 'Narración compartida reutilizable ($ready/$total)';
  }

  @override
  String get pfReview => 'Revisar en la línea de tiempo';

  @override
  String get pfChoose => 'Elegir una función';

  @override
  String get pfSearch => 'Buscar funciones';

  @override
  String get pfNoMatch => 'No hay funciones que coincidan';

  @override
  String get pfWordingHelp =>
      'Edita el texto antes de grabar. Los cambios solo coinciden con tomas que hayas aceptado con esas mismas palabras.';

  @override
  String get pfWords => 'Texto para leer';

  @override
  String get pfRestore => 'Restaurar el texto de OCF';

  @override
  String pfAcceptedWords(String title) {
    return 'Cargar texto previamente aceptado: $title';
  }

  @override
  String get pfUseWords => 'Usar este texto';

  @override
  String get pfOpenRecorder => 'Abrir la grabadora';

  @override
  String get pfOpener => 'Apertura de la función';

  @override
  String get pfBody => 'Parte principal de la función';

  @override
  String get pfCloser => 'Cierre de la función';

  @override
  String get pfLabelBodyComfort => 'Comodidad corporal';

  @override
  String get pfLabelFocus10Approach => 'Acercamiento a Foco 10';

  @override
  String get pfLabelFocus10Ready => 'Foco 10 listo';

  @override
  String get pfLabelFocus10ReturnReady => 'Regreso a Foco 10 listo';

  @override
  String get pfLabelFocus11Close => 'Cerrar Foco 11';

  @override
  String get pfLabelFocus11ClosePrepare => 'Preparación para cerrar Foco 11';

  @override
  String get pfLabelFocus11Closed => 'Foco 11 cerrado';

  @override
  String get pfLabelFocus11Open => 'Abrir Foco 11';

  @override
  String get pfLabelFocus11OpenPrepare => 'Preparación para abrir Foco 11';

  @override
  String get pfLabelFocus11Ready => 'Foco 11 listo';

  @override
  String get pfLabelFocus20CloseReady => 'Cierre de Foco 20 listo';

  @override
  String get pfLabelFocus20Enter => 'Entrar en Foco 20';

  @override
  String get pfLabelRelaxationShortOne => 'Relajación breve: uno';

  @override
  String get pfLabelRelaxationShortTwo => 'Relajación breve: dos';

  @override
  String get pfLabelRelaxationShortThree => 'Relajación breve: tres';

  @override
  String get pfLabelRelaxationShortFour => 'Relajación breve: cuatro';

  @override
  String get pfLabelRelaxationShortFive => 'Relajación breve: cinco';

  @override
  String get pfLabelRelaxationShortSix => 'Relajación breve: seis';

  @override
  String get pfLabelRelaxationShortSeven => 'Relajación breve: siete';

  @override
  String get pfLabelRelaxationShortEight => 'Relajación breve: ocho';

  @override
  String get pfLabelRelaxationShortNine => 'Relajación breve: nueve';

  @override
  String get pfLabelRelaxationShortTen => 'Relajación breve: diez';

  @override
  String get pfLabelResonantTuningV3Begin =>
      'Inicio de la sintonización resonante (v3)';

  @override
  String get pfLabelResonantTuningV3Complete =>
      'Sintonización resonante completada (v3)';

  @override
  String get pfLabelSettlingAbdomenLowerBack =>
      'Relajar el abdomen y la zona lumbar';

  @override
  String get pfLabelSettlingBegin => 'Empezar a relajarse';

  @override
  String get pfLabelSettlingChestBreathing => 'Relajar el pecho y respirar';

  @override
  String get pfLabelSettlingFace => 'Relajar el rostro';

  @override
  String get pfLabelSettlingHands => 'Relajar las manos';

  @override
  String get pfLabelSettlingHipsThighs => 'Relajar las caderas y los muslos';

  @override
  String get pfLabelSettlingJawNeck => 'Relajar la mandíbula y el cuello';

  @override
  String get pfLabelSettlingLowerLegsFeet =>
      'Relajar las pantorrillas y los pies';

  @override
  String get pfLabelSettlingShoulders => 'Relajar los hombros';

  @override
  String get pfLabelSettlingSupport => 'Sentir el apoyo del cuerpo';

  @override
  String get pfLabelSettlingWholeBodyAwareness => 'Percibir todo el cuerpo';

  @override
  String get pfLabelTransmutationBoxBegin =>
      'Inicio de la Caja de transmutación';

  @override
  String get pfLabelTransmutationBoxComplete =>
      'Caja de transmutación completada';

  @override
  String get pfLabelTransmutationBoxPlace =>
      'Colocar en la Caja de transmutación';

  @override
  String get pfLabelWakingBegin => 'Inicio del regreso a la vigilia';

  @override
  String get pfLabelAccessClosePrepare => 'Preparación para cerrar el acceso';

  @override
  String get pfLabelGuidedContinuation => 'Continuación guiada';

  @override
  String get pfLabelGuidedFirst => 'Primera práctica guiada';

  @override
  String get pfLabelGuidedHealingStart => 'Inicio de la sanación guiada';

  @override
  String get pfLabelGuidedHealing2 => 'Sanación guiada: 2';

  @override
  String get pfLabelGuidedHealing3 => 'Sanación guiada: 3';

  @override
  String get pfLabelGuidedHealing4 => 'Sanación guiada: 4';

  @override
  String get pfLabelGuidedHealing5 => 'Sanación guiada: 5';

  @override
  String get pfLabelGuidedHealing6 => 'Sanación guiada: 6';

  @override
  String get pfLabelGuidedProtectionStart => 'Inicio de la protección guiada';

  @override
  String get pfLabelGuidedProtection2 => 'Protección guiada: 2';

  @override
  String get pfLabelGuidedProtection3 => 'Protección guiada: 3';

  @override
  String get pfLabelGuidedProtection4 => 'Protección guiada: 4';

  @override
  String get pfLabelGuidedSecond => 'Segunda práctica guiada';

  @override
  String get pfLabelGuidedWithdrawal => 'Retirada guiada';

  @override
  String get pfLabelWakingAlert => 'Regreso al estado de alerta';

  @override
  String get pfLabelWakingCountToOne => 'Conteo hasta uno';

  @override
  String get pfLabelWakingDescent => 'Descenso para volver a la vigilia';

  @override
  String get pfLabelWakingTen => 'Diez: regreso a la vigilia';

  @override
  String get ofbedChoose => 'Elegir un fondo oficial de Foco';

  @override
  String ofbedChooseLevel(int level) {
    return 'Elegir el fondo oficial de Foco $level';
  }

  @override
  String get ofbedTitle => 'Fondos oficiales de Foco';

  @override
  String get ofbedHelp =>
      'Fondos estéreo sin narración. Puedes repetirlos en sesiones más largas. La descarga se guarda en la biblioteca y funciona sin conexión. También puedes importar tu propio audio.';

  @override
  String get ofbedGone =>
      'Este fondo ya no está en la biblioteca. Vuelve a abrir el selector para descargarlo de nuevo.';

  @override
  String get ofbedSavedRead =>
      'No se pudo leer el fondo de Foco guardado en la biblioteca.';

  @override
  String get ofbedCanceled => 'Descarga cancelada. Puedes volver a intentarlo.';

  @override
  String get ofbedDownloadFailed =>
      'No se pudo descargar el fondo de Foco. Comprueba la conexión y el espacio libre, y vuelve a intentarlo.';

  @override
  String get ofbedDownloading => 'Descargando el fondo de Foco';

  @override
  String get ofbedVerifying => 'Verificando y guardando…';

  @override
  String get ofbedCancel => 'Cancelar descarga';

  @override
  String get ofbedListError =>
      'No se pudo comprobar si hay fondos de Foco descargados en la biblioteca.';

  @override
  String get ofbedChecking =>
      'Buscando fondos de Foco guardados en la biblioteca';

  @override
  String ofbedSaved(int duration) {
    return '$duration min · Guardado en la biblioteca · sin conexión';
  }

  @override
  String ofbedSize(int duration, String size) {
    return '$duration min · $size MB';
  }

  @override
  String get ofbedUnavailable => 'No disponible como fondo';

  @override
  String get ofbedUseSaved => 'Usar el fondo guardado';

  @override
  String get ofbedDownload => 'Descargar el fondo';

  @override
  String get ofbedConflictNarration =>
      'Esta grabación de la biblioteca está marcada como narración y no se puede usar como fondo de Foco.';

  @override
  String get ofbedConflictAffirmation =>
      'Esta grabación de la biblioteca está marcada como afirmación y no se puede usar como fondo de Foco.';

  @override
  String get ofbedConflictComplete =>
      'Este audio de la biblioteca está marcado como grabación completa y no se puede usar como fondo de Foco.';

  @override
  String get ofbedConflictOther =>
      'Esta grabación de la biblioteca no se puede usar como fondo de Foco.';

  @override
  String get ofbedChanged =>
      'La copia de la biblioteca cambió. Elimínala de la biblioteca antes de descargarla de nuevo.';

  @override
  String get ofbedBadDuration =>
      'Este dispositivo no pudo verificar la duración del fondo de Foco.';

  @override
  String get ofbedWrongInstall =>
      'El fondo instalado no coincide con la versión oficial.';

  @override
  String get ofbedBadPin =>
      'La referencia al archivo oficial de OCF no es válida.';

  @override
  String get ofbedBadSize =>
      'El tamaño del audio no coincidió con el de la versión publicada.';

  @override
  String get ofbedExceededSize =>
      'El audio superó el tamaño de la versión publicada.';

  @override
  String get ofbedBadDigest =>
      'La suma de comprobación de la descarga no coincidió. No se instaló nada.';

  @override
  String get segName => 'Bloque de construcción';

  @override
  String segDefaultBlockName(int number) {
    return 'Bloque $number';
  }

  @override
  String get segBlockName => 'Nombre del bloque';

  @override
  String get segBed => 'Fondo sonoro';

  @override
  String get segNone => 'Ninguno';

  @override
  String get segMissing => 'Falta el audio';

  @override
  String get segBedStart => 'Punto de inicio del fondo (segundos o mm:ss)';

  @override
  String get segCompactTime =>
      'El tiempo se cuenta desde el inicio del audio compacto incluido.';

  @override
  String get segBedExample =>
      'Por ejemplo, 5:00 omite los primeros cinco minutos.';

  @override
  String get segLoop => 'Repetir el fondo si termina antes';

  @override
  String get segLoopHelp =>
      'El punto de inicio solo se aplica al entrar en el bloque. Cada repetición empieza desde el inicio del audio original.';

  @override
  String get segBedVolume => 'Volumen del fondo';

  @override
  String get segFocusLevel => 'Nivel de Foco (opcional)';

  @override
  String get segUnspecified => 'Sin especificar';

  @override
  String segFocus(int number) {
    return 'Foco $number';
  }

  @override
  String get segSleepFocus => 'Foco 20 (sueño)';

  @override
  String get segSweep => 'Barrido estéreo hacia el siguiente bloque';

  @override
  String get segSweepHelp =>
      'Entre dos niveles de Foco distintos: 10, 11, 12, 15 o 21. El barrido empieza 30 segundos antes de la transición y se desvanece durante los primeros 4 segundos del siguiente bloque. Esto es independiente del fundido entre pistas de fondo.';

  @override
  String get segExit => 'Señal de salida';

  @override
  String get segExitHelp =>
      'Reproduce el tono C1 de despertar cerca del final de este bloque. El siguiente bloque se reproduce igualmente.';

  @override
  String get segExitDuration =>
      'Duración de la señal de salida (segundos o mm:ss)';

  @override
  String get segExitExample => 'Por ejemplo, 30 o 1:00.';

  @override
  String segVoice(int number) {
    return 'Clip de voz $number';
  }

  @override
  String get segVoiceStart => 'Inicio de la voz (segundos o mm:ss)';

  @override
  String segVoiceVolume(int number) {
    return 'Volumen del clip de voz $number';
  }

  @override
  String segRemoveVoice(int number) {
    return 'Quitar el clip de voz $number';
  }

  @override
  String get segAddVoice => 'Añadir un clip de voz';

  @override
  String get segFit => 'Ajustar la duración a la voz';

  @override
  String get segFitHelp =>
      'Usa el final de la última voz más el tiempo adicional que elijas.';

  @override
  String get segTail => 'Tiempo después de la última voz (segundos o mm:ss)';

  @override
  String get segLength => 'Duración del bloque (segundos o mm:ss)';

  @override
  String get segKeepOrder => 'Guardar bloque y añadir al orden de reproducción';

  @override
  String get segKeepOnly => 'Guardar solo en los bloques de construcción';

  @override
  String get segSave => 'Guardar bloque';

  @override
  String segPercent(String label, int number) {
    return '$label: $number %';
  }

  @override
  String get segNeedVoice => 'Elige un archivo de audio para cada clip de voz.';

  @override
  String get segTimeInvalid =>
      'Usa segundos o minutos:segundos; por ejemplo, 5:00.';

  @override
  String get segItemsInvalid =>
      'Esta línea de tiempo tiene demasiados elementos o no es válida.';

  @override
  String get segSweepInvalid =>
      'Elige Foco 10, 11, 12, 15 o 21 para el barrido estéreo de este bloque.';

  @override
  String segSweepNextInvalid(String block) {
    return 'Para el barrido estéreo después de «$block», elige un nivel de Foco distinto para el siguiente bloque: 10, 11, 12, 15 o 21.';
  }

  @override
  String get segSweepOrExit =>
      'Elige una señal de salida o un barrido estéreo al final de este bloque, no ambos.';

  @override
  String segMissingBed(String title) {
    return 'Restaura el fondo que falta en «$title».';
  }

  @override
  String segBadBedRange(String title) {
    return 'El inicio o tramo del fondo no está disponible en «$title».';
  }

  @override
  String segMissingVoice(String title) {
    return 'Restaura el clip de voz que falta en «$title».';
  }

  @override
  String segCompactShort(String title) {
    return '«$title» necesita más audio del que incluye esta copia compacta. Elige el fondo completo o acorta el bloque.';
  }

  @override
  String get segSaveFailed => 'No se pudo guardar este bloque.';

  @override
  String get clipCouldNotPlay => 'No se pudo reproducir desde este punto.';

  @override
  String get clipInvalidRange =>
      'Elige un inicio y un final dentro del audio original. El final debe ir después del inicio.';

  @override
  String get clipNameLimit => 'Escribe un nombre de hasta 120 caracteres.';

  @override
  String get clipSaving => 'Guardando fragmento…';

  @override
  String get clipExporting => 'Exportando fragmento…';

  @override
  String get clipWav => 'Audio WAV';

  @override
  String get clipCanceled => 'Exportación cancelada.';

  @override
  String get clipFileExists => 'Ya hay un archivo con ese nombre. Elige otro.';

  @override
  String get clipSaved => 'Fragmento WAV guardado.';

  @override
  String get clipSaveFailed => 'No se pudo guardar el fragmento.';

  @override
  String get clipPrepareFailed =>
      'No se pudo preparar el fragmento. Comprueba el espacio disponible.';

  @override
  String clipPosition(String time) {
    return 'Posición de reproducción: $time s';
  }

  @override
  String get clipPlot => 'Gráfico de audio';

  @override
  String get clipPlotHelp =>
      'Usa el selector de intervalo o Tiempos exactos para ajustar el corte.';

  @override
  String clipViewRange(String start, String end, String view) {
    return '$start–$end s · $view';
  }

  @override
  String get clipUnavailable => 'Vista de audio no disponible';

  @override
  String get clipReading => 'Cargando la vista de audio…';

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
    return 'Inicio $start s · Final $end s';
  }

  @override
  String get clipInvalidPreview =>
      'Elige un inicio y un final válidos para la vista previa.';

  @override
  String get clipPause => 'Pausar';

  @override
  String get clipFromPlayhead => 'Reproducir desde el cursor';

  @override
  String get clipPreview => 'Escuchar la selección';

  @override
  String get clipZoomIn => 'Acercar alrededor del cursor';

  @override
  String get clipZoomOut => 'Alejar alrededor del cursor';

  @override
  String get clipTools => 'Más herramientas de línea de tiempo';

  @override
  String get clipEarlier => 'Ver la parte anterior';

  @override
  String get clipLater => 'Ver la parte siguiente';

  @override
  String get clipFit => 'Mostrar la pista completa';

  @override
  String get clipWaveform => 'Forma de onda';

  @override
  String get clipSpectrogram => 'Espectrograma';

  @override
  String get clipSetStart => 'Marcar el inicio en el cursor';

  @override
  String get clipSetEnd => 'Marcar el final en el cursor';

  @override
  String get clipPrecise => 'Tiempos exactos';

  @override
  String get clipHead => 'Posición del cursor';

  @override
  String get clipStart => 'Tiempo de inicio';

  @override
  String get clipEnd => 'Tiempo final';

  @override
  String get clipTimeExample =>
      'Usa segundos o minutos:segundos; por ejemplo, 1:30.5.';

  @override
  String get clipDetails => 'Detalles del fragmento';

  @override
  String get clipExcerptName => 'Nombre del fragmento';

  @override
  String get clipRole => 'Usar el fragmento como';

  @override
  String get clipBed => 'Fondo binaural o sonoro';

  @override
  String get clipSaveTrim => 'Guardar una copia recortada';

  @override
  String get clipSaveLibrary => 'Guardar el fragmento en la biblioteca';

  @override
  String get clipExport => 'Exportar el fragmento WAV';

  @override
  String get clipTrim => 'Recortar una copia';

  @override
  String get clipCreate => 'Crear un fragmento de audio';

  @override
  String get settingsCopyPrivacyTitle => 'Almacenamiento local y privacidad';

  @override
  String get settingsCopyPrivacy =>
      'Sin cuenta, análisis de uso, anuncios ni subidas automáticas. Las grabaciones, los archivos importados y las mezclas se quedan en este dispositivo. Consultar o descargar una grabación pública de OCF solo usa la red cuando lo pides.';

  @override
  String get settingsCopyPortable =>
      'Exportar una receta JSON comparte los ajustes y las referencias de audio. Exportar una sesión ZIP incluye su portada y solo el audio que elijas. Revisa las portadas y notas personales antes de compartir.';

  @override
  String get settingsCopyToneNotice =>
      'El ruido genérico y los tonos de prueba sintéticos no son perfiles OCF ni Farfield. Las pistas oficiales descargadas se reproducen como grabaciones completas.';

  @override
  String get settingsCopyClosingDesktop =>
      'En el escritorio, cerrar la ventana detiene la reproducción y cierra la aplicación.';

  @override
  String get settingsCopyCopyingAudio => 'Copiando audio a este dispositivo';

  @override
  String get settingsCopyThemeLoadFailed =>
      'No se pudo cargar el tema guardado.';

  @override
  String get settingsCopyThemeSaveFailed =>
      'No se pudo guardar el tema. Vuelve a intentarlo.';

  @override
  String get settingsCopyFormatTitle => 'Formato de las grabaciones oficiales';

  @override
  String get settingsCopyPreferredFormat =>
      'Formato preferido para las grabaciones oficiales';

  @override
  String get settingsCopyFormatReading => 'Cargando la preferencia de formato…';

  @override
  String get settingsCopyFormatHelp =>
      'FLAC no pierde calidad y ocupa más espacio. MP3 ocupa menos. Esto se aplica a Reproducir y Guardar sin conexión en las grabaciones oficiales originales. Las copias existentes y los paquetes de ediciones completas no cambian.';

  @override
  String get settingsCopyFormatLoadFailed =>
      'No se pudo leer la preferencia de formato de audio.';

  @override
  String get settingsCopyFormatSaveFailed =>
      'No se pudo guardar la preferencia de formato de audio. Vuelve a intentarlo.';

  @override
  String get settingsCopyFormatRetry =>
      'Volver a cargar la preferencia de formato';

  @override
  String get settingsCopyPracticeTitle => 'Historial de práctica';

  @override
  String get settingsCopyPracticeCount => 'Contar reproducciones completas';

  @override
  String get settingsCopyPracticeHelp =>
      'El conteo está activado en las bibliotecas locales nuevas. Los recuentos se quedan en este dispositivo a menos que exportes una copia de seguridad. Termina una grabación oficial original para contar una reproducción de esa edición. Smart Play, detenerse antes del final y saltarse partes aún no escuchadas no cuentan. Esto no cambia qué funciones has marcado como aprendidas.';

  @override
  String get settingsCopyPracticeClear =>
      'Borrar los recuentos de reproducciones completas';

  @override
  String get settingsCopyPracticeConfirm =>
      '¿Borrar los recuentos de reproducciones completas?';

  @override
  String get settingsCopyPracticeClearAction => 'Borrar recuentos';

  @override
  String get settingsCopyPracticeClearHelp =>
      'Esto elimina los recuentos de reproducciones de este dispositivo. Se mantienen las funciones marcadas como aprendidas, los favoritos, el audio y las copias de seguridad exportadas.';

  @override
  String get settingsCopyPracticeLoadFailed =>
      'No se pudieron leer los ajustes de práctica locales.';

  @override
  String get settingsCopyPracticeSaveFailed =>
      'No se pudieron cambiar los ajustes de práctica locales.';

  @override
  String get settingsCopyAbout => 'Acerca de OCF';

  @override
  String get settingsCopyBuildReading =>
      'Cargando la información de compilación…';

  @override
  String settingsCopyBuildVersion(String value) {
    return 'Versión: $value';
  }

  @override
  String settingsCopyBuildNumber(String value) {
    return 'Número de compilación: $value';
  }

  @override
  String settingsCopyBuildDate(String value) {
    return 'Fecha de compilación (UTC): $value';
  }

  @override
  String get settingsCopyBuildMissing => 'No consta';

  @override
  String get settingsCopyChangelog => 'Historial de cambios de la aplicación';

  @override
  String get settingsCopyBuildCopied => 'Detalles de compilación copiados.';

  @override
  String get settingsCopyBuildCopy => 'Copiar detalles de compilación';

  @override
  String get settingsCopyAndroidPrivacy =>
      'Política de privacidad de la aplicación para Android';

  @override
  String get settingsCopySource => 'Código fuente y cómo contribuir';

  @override
  String get settingsCopyDiscord => 'Discord de la comunidad OCF';

  @override
  String get playerOpen => 'Abrir En reproducción';

  @override
  String playerOpenNamed(String title) {
    return 'Abrir En reproducción: $title';
  }

  @override
  String get playerResume => 'Reanudar';

  @override
  String playerRemaining(String time) {
    return 'Quedan $time';
  }

  @override
  String playerCover(String title) {
    return 'Portada de $title';
  }

  @override
  String playerElapsed(String time) {
    return 'Transcurrido: $time';
  }

  @override
  String playerTimer(String time) {
    return 'Temporizador de sueño: $time';
  }

  @override
  String playerLimit(String time) {
    return 'Límite total de tiempo: $time';
  }

  @override
  String get playerVolume => 'Volumen';

  @override
  String get playerMuted => 'Volumen: silenciado (0 %)';

  @override
  String playerLevel(String percent) {
    return 'Volumen: $percent';
  }

  @override
  String get playerVolumeHelp =>
      'Solo cambia el audio de OCF. Usa los controles del dispositivo para el volumen del sistema.';

  @override
  String get playerTimerHelp =>
      'La cuenta atrás solo avanza mientras se reproduce el audio. Al pausar la reproducción, también se pausa el temporizador.';

  @override
  String get playerRestart => 'Detener y preparar una nueva sesión';

  @override
  String get playerDetails => 'Detalles de la sesión';

  @override
  String get playerPosition => 'Posición de reproducción';

  @override
  String playerPositionValue(String current, String total) {
    return '$current de $total';
  }

  @override
  String playerElapsedTime(String time) {
    return 'Tiempo transcurrido: $time';
  }

  @override
  String playerTotalTime(String time) {
    return 'Duración total: $time';
  }

  @override
  String get playerSeeking => 'Moviendo la posición…';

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
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int count) {
    return '$count por ciento';
  }

  @override
  String get playerLocal => 'Audio local';

  @override
  String get playerTimeline => 'Línea de tiempo personalizada';

  @override
  String get playerSavedMix => 'Mezcla personalizada guardada';

  @override
  String get playerOriginal => 'Grabación original';

  @override
  String playerBasedOn(String origin) {
    return 'Personalizado · basado en $origin';
  }

  @override
  String get playerSeekFailed =>
      'No se pudo cambiar la posición. La reproducción sigue en el mismo punto.';

  @override
  String get workingBedSwapAction =>
      'Reemplazar el fondo en toda la línea de tiempo de trabajo';

  @override
  String get workingTimelineSeparate =>
      'La línea de tiempo de trabajo es un borrador independiente, incluso después de eliminar una sesión con nombre. Estos cambios no editarán ninguna sesión con nombre.';

  @override
  String get workingBedSwapSaved =>
      'Línea de tiempo de trabajo actualizada. La grabación original sigue en la biblioteca.';

  @override
  String get workingTimelineChanged =>
      'La línea de tiempo de trabajo cambió. Vuelve a abrirla y revisa el borrador actual.';

  @override
  String get workingTimelineReset => 'Restablecer línea de tiempo de trabajo';

  @override
  String get workingTimelineResetHelp =>
      '¿Borrar el borrador de trabajo actual, incluidos los cambios sin guardar y su portada? Las sesiones con nombre, los bloques guardados y las grabaciones de la biblioteca se conservarán.';

  @override
  String get workingTimelineResetApply => 'Restablecer borrador';

  @override
  String get workingTimelineResetDone =>
      'Línea de tiempo restablecida. Se conservaron las sesiones y las grabaciones guardadas.';

  @override
  String get workingTimelineResetFailed =>
      'No se pudo restablecer la línea de tiempo de trabajo. Se conservó el borrador.';

  @override
  String get backupCategoryReminders => 'Recordatorios y sonido para dormir';

  @override
  String get reminderBackupPending =>
      'La copia incluía recordatorios. Revísalos antes de que puedan enviar notificaciones.';

  @override
  String get reminderBackupReview => 'Revisar recordatorios importados';

  @override
  String get reminderBackupReviewHelp =>
      'Los recordatorios de la copia conservan su configuración y su estado activado o desactivado. Los demás no cambian. Los recordatorios que se repiten siguen el reloj local del nuevo dispositivo; los de una sola vez mantienen el instante original y se muestran en la hora local.';

  @override
  String get reminderBackupEnabled => 'Activado';

  @override
  String get reminderBackupDisabled => 'Desactivado';

  @override
  String get reminderBackupExpired => 'Vencido. No se programará.';

  @override
  String reminderBackupScheduledAt(String dateTime) {
    return 'Activado: $dateTime';
  }

  @override
  String get reminderBackupSoundIncluded =>
      'Incluye tu sonido personalizado para dormir.';

  @override
  String get reminderBackupApply => 'Restaurar estos recordatorios';

  @override
  String get reminderBackupDiscard => 'Descartar la configuración importada';

  @override
  String get reminderBackupDiscardHelp =>
      '¿Descartar esta configuración pendiente? Tus recordatorios actuales y la copia original no cambiarán.';

  @override
  String get reminderBackupApplied => 'Recordatorios restaurados.';

  @override
  String get reminderBackupFailed =>
      'No se pudo restaurar esta configuración de recordatorios. Puedes revisarla e intentarlo de nuevo.';

  @override
  String get audioReplaceAll => 'Reemplazar en todos los usos';

  @override
  String audioReplaceFor(String title) {
    return 'Elige el audio que reemplazará «$title». Revisa dónde cambiará antes de continuar.';
  }

  @override
  String get audioReplaceChoose => 'Elegir audio de reemplazo';

  @override
  String get audioReplaceNoCandidates =>
      'Aún no hay una grabación compatible en la biblioteca. Añade una primero.';

  @override
  String get audioReplaceReviewAgain =>
      'No se pudo completar el reemplazo. Elige la grabación de nuevo para revisar sus usos actuales.';

  @override
  String audioReplaceWorkingCount(int count) {
    return 'Bloques de la línea de tiempo actual: $count';
  }

  @override
  String audioReplacePresetCount(int count) {
    return 'Bloques reutilizables: $count';
  }

  @override
  String audioReplaceIncomplete(int count) {
    return 'Usos que no se pueden reemplazar de forma segura: $count. La grabación original se quedará en la biblioteca.';
  }

  @override
  String get audioReplaceAndDelete => 'Reemplazar y borrar el original';

  @override
  String get audioReplaceEditable => 'Reemplazar los usos editables';

  @override
  String get audioReplaceDeleted =>
      'Audio reemplazado. Se borró la grabación original.';

  @override
  String get audioReplaceKept =>
      'Se reemplazó el audio donde fue posible. La grabación original sigue en la biblioteca.';

  @override
  String get smartDefaultTitle => 'Preferencia de Smart Play';

  @override
  String get smartDefaultHelp =>
      'Abre los ajustes de Smart Play de una grabación y elige Usar como preferencia de la app. Las demás sesiones compatibles mostrarán las mismas opciones donde estén disponibles. Las opciones guardadas para una sesión tienen prioridad. Esto no modifica el botón Reproducir original ni descarga audio.';

  @override
  String get smartDefaultNone => 'No hay opciones guardadas para toda la app.';

  @override
  String get smartDefaultClear => 'Borrar la preferencia de la app';

  @override
  String get smartDefaultCleared =>
      'Se borró la preferencia de la app. Las opciones de cada sesión no cambiaron.';

  @override
  String get smartDefaultUse => 'Usar como preferencia de la app';

  @override
  String get smartDefaultSaved =>
      'Se guardó la preferencia de la app. No se descargó nada.';

  @override
  String get smartDefaultApplied =>
      'Se usan las opciones de la app cuando están disponibles.';

  @override
  String get smartDefaultLoadFailed =>
      'No se pudo leer la preferencia de Smart Play.';

  @override
  String get smartDefaultSaveFailed =>
      'No se pudo guardar la opción de Smart Play. Inténtalo de nuevo.';

  @override
  String get smartSessionOverrideHelp =>
      'Esta sesión tiene sus propias opciones guardadas.';

  @override
  String get smartSessionUseDefault => 'Borrar las opciones de esta sesión';

  @override
  String get smartSessionReset =>
      'Se borraron las opciones de esta sesión. Se usará la preferencia de la app cuando esté disponible.';

  @override
  String get smartSessionRememberOriginal =>
      'Recordar Original para esta sesión';

  @override
  String get smartSessionOriginalSaved =>
      'Se guardó Original para esta sesión. La preferencia de la app no cambió.';

  @override
  String get clOpenError =>
      'No se pudo abrir el registro de cambios. Inténtalo de nuevo';

  @override
  String get clOpening => 'Abriendo el registro de cambios';

  @override
  String get clInstalled => 'Versión instalada';

  @override
  String clInstalledVersion(String version) {
    return 'Versión instalada: $version';
  }

  @override
  String get clNoInstalledNotes =>
      'No se incluyen notas para esta versión instalada.';

  @override
  String get clNoNotes => 'No se incluyen notas de la versión.';

  @override
  String get clLatest => 'Versión incluida más reciente';

  @override
  String get clOlder => 'Versiones anteriores';

  @override
  String get clEnglishNotes => 'Las notas de la versión están en inglés.';

  @override
  String get privacyOpenError =>
      'No se pudo abrir la política. Inténtalo de nuevo';

  @override
  String get privacyOpening => 'Abriendo la política de privacidad';

  @override
  String privacyWebsite(String url) {
    return 'Sitio web: $url';
  }

  @override
  String get privacyEnglishPolicy => 'La política incluida está en inglés.';

  @override
  String get morningCuePickerTitle => 'Elige una señal de la guía';

  @override
  String get morningCuePickerHistorical => 'Human Plus original';

  @override
  String get morningCuePickerSearch => 'Buscar señales';

  @override
  String get morningCuePickerLoadError =>
      'No se pudo abrir el catálogo de señales. Las señales existentes no se modificaron.';

  @override
  String get morningCuePickerLoading => 'Cargando señales de la guía';

  @override
  String get morningCuePickerEmpty => 'No hay señales que coincidan.';

  @override
  String get morningCuePickerAlreadyAdded => 'Ya añadida';

  @override
  String get prFavoriteFailed => 'No se pudo cambiar el favorito.';

  @override
  String get prDeleteConfirm => '¿Eliminar esta afirmación?';

  @override
  String get prDeleteBody =>
      'Se eliminarán la afirmación personal y su marca de favorita en este dispositivo. Las copias de seguridad no se modifican.';

  @override
  String get prCancel => 'Cancelar';

  @override
  String get prDelete => 'Eliminar afirmación';

  @override
  String get prDeleted => 'Afirmación eliminada.';

  @override
  String get prDeleteFailed =>
      'No se pudo eliminar la afirmación. Revisa los elementos guardados antes de volver a intentarlo.';

  @override
  String get prSavedItemsError =>
      'No se pudieron abrir los elementos guardados. No se hizo ningún cambio.';

  @override
  String get prOfflineCatalogError =>
      'No se pudo abrir la biblioteca pública de afirmaciones sin conexión.';

  @override
  String get prRetry => 'Volver a intentar';

  @override
  String get prLoading => 'Cargando elementos de práctica';

  @override
  String get prEditOrCopy =>
      'Edita tus afirmaciones personales o copia una afirmación publicada.';

  @override
  String get prAdd => 'Añadir afirmación';

  @override
  String get prRecord => 'Grabar una pista de afirmaciones';

  @override
  String get prSearch => 'Buscar afirmaciones';

  @override
  String get prBrowse => 'Explorar';

  @override
  String get prFavorites => 'Favoritas';

  @override
  String get prPersonal => 'Mis afirmaciones';

  @override
  String get prCategory => 'Categoría';

  @override
  String get prAllCategories => 'Todas las categorías';

  @override
  String get prSort => 'Ordenar por';

  @override
  String get prRecommended => 'Recomendado';

  @override
  String get prAscending => 'A–Z';

  @override
  String get prDescending => 'Z–A';

  @override
  String get prNoMatch => 'No hay afirmaciones que coincidan.';

  @override
  String get prNoFavorites => 'No hay favoritas para mostrar.';

  @override
  String get prNoPersonal => 'Aún no tienes afirmaciones personales.';

  @override
  String get prNoAffirmations => 'No hay afirmaciones disponibles.';

  @override
  String get prFavoriteSuffix => ' · Favorita';

  @override
  String get prPersonalOptions => 'Opciones de la afirmación personal';

  @override
  String get prOptions => 'Opciones de la afirmación';

  @override
  String get prEdit => 'Editar afirmación';

  @override
  String get prCopy => 'Crear una copia personal';

  @override
  String get prUnfavorite => 'Quitar de favoritas';

  @override
  String get prFavorite => 'Añadir a favoritas';

  @override
  String get prRecordThis => 'Grabar esta afirmación';

  @override
  String get prCueMissing => 'Texto de la señal no disponible';

  @override
  String get prOcfFunction => 'Función de OCF';

  @override
  String get prHistorical => 'Human Plus histórico';

  @override
  String get prCustomCue => 'Señal personalizada';

  @override
  String get prRoutineIntro =>
      'Tus señales de la mañana, en el orden en que las guardaste.';

  @override
  String get prEditMorning => 'Editar rutina de la mañana';

  @override
  String get prEmptyMorningImport =>
      'Aún no hay una rutina. Importa una copia del sitio web que incluya tu rutina de Mi mañana.';

  @override
  String get prEmptyMorningEdit =>
      'Aún no hay una rutina. Añade una señal personal al editarla o importa una copia del sitio web.';

  @override
  String get prMorningAffirmations => 'Afirmaciones de la mañana';

  @override
  String get prFavoriteToAdd =>
      'Marca una frase como favorita en Afirmaciones para verla aquí.';

  @override
  String get prEditToAdd =>
      'Usa Editar rutina de la mañana para elegir las frases que quieres ver aquí.';

  @override
  String get prOpenAffirmations => 'Abrir Afirmaciones';

  @override
  String get prBack => 'Volver a la página anterior';

  @override
  String get prAdded => 'Afirmación añadida.';

  @override
  String get prUpdated => 'Afirmación actualizada.';

  @override
  String get prEnterAffirmation => 'Escribe tu afirmación.';

  @override
  String get prLength => 'Usa un máximo de 500 caracteres.';

  @override
  String get prSaveFailed => 'No se pudo guardar. Tu borrador sigue aquí.';

  @override
  String get prNew => 'Nueva afirmación';

  @override
  String get prPrivateWording =>
      'Tus palabras se quedan en este dispositivo, a menos que exportes una copia de seguridad.';

  @override
  String get prYourAffirmation => 'Tu afirmación';

  @override
  String get prAffirmationCategory => 'Categoría de la afirmación';

  @override
  String get prSaving => 'Guardando…';

  @override
  String get prSave => 'Guardar afirmación';

  @override
  String get mrAddCue => 'Añadir señal personal';

  @override
  String get mrEditCue => 'Editar señal personal';

  @override
  String get mrCueText => 'Texto de la señal';

  @override
  String get mrKeepCue => 'Conservar señal';

  @override
  String get mrSaveError => 'No se pudo guardar. Tus cambios siguen aquí.';

  @override
  String get mrChooseCue => 'Elegir una señal de la guía';

  @override
  String get mrSave => 'Guardar rutina';

  @override
  String get mrReorderHelp =>
      'Puedes reordenar o quitar cualquier señal. El texto oficial no cambia; las señales personales se pueden editar. No se aplica ningún cambio hasta que guardes.';

  @override
  String get mrEditShort => 'Editar señal';

  @override
  String get mrRemove => 'Quitar de la rutina';

  @override
  String get mrAffirmationHelp =>
      'Elige y ordena las frases que quieres leer aquí. Si quitas una frase de Mi mañana, seguirá en Afirmaciones.';

  @override
  String get mrAddAffirmations => 'Añadir afirmaciones';

  @override
  String get mrUnavailable => 'Afirmación no disponible';

  @override
  String get mrChooseAffirmations => 'Elegir afirmaciones';

  @override
  String get mrNoMore => 'No hay más afirmaciones que coincidan para añadir.';

  @override
  String prMissingFavorites(int count) {
    return 'Hay favoritos guardados que no están en este catálogo sin conexión ($count). Sus referencias siguen guardadas.';
  }

  @override
  String mrOptionsFor(String wording) {
    return 'Opciones de $wording';
  }

  @override
  String mrAffirmationOrdinal(int position) {
    return '$position. Afirmación';
  }

  @override
  String mrMoveUp(String wording) {
    return 'Subir: $wording';
  }

  @override
  String mrMoveDown(String wording) {
    return 'Bajar: $wording';
  }

  @override
  String mrAddSelected(int count) {
    return 'Añadir selección ($count)';
  }

  @override
  String get mpActionFailed =>
      'No se pudo completar la acción. Revisa tus sesiones guardadas.';

  @override
  String get mpNoMoreSessions =>
      'No hay más sesiones guardadas. Primero guarda una mezcla personalizada, una línea de tiempo o una pista de afirmaciones grabada.';

  @override
  String get mpSessionAdded => 'Sesión añadida a Mi mañana.';

  @override
  String get mpPlaySession => 'Reproducir sesión';

  @override
  String get mpRemoved =>
      'Se quitó el acceso directo. La sesión guardada sigue en tu biblioteca.';

  @override
  String get mpPinned => 'Sesiones fijadas';

  @override
  String get mpHelp =>
      'Inicia cualquier sesión guardada que hayas añadido aquí. Nada se reproduce automáticamente.';

  @override
  String get mpEmpty => 'Aún no hay sesiones fijadas.';

  @override
  String get mpAddSession => 'Añadir una sesión guardada';

  @override
  String get mpPinSession => 'Fijar una sesión guardada';

  @override
  String get mpSearchSession => 'Buscar sesiones guardadas';

  @override
  String get mpNoMatch => 'No hay coincidencias.';

  @override
  String get mpNarrow => 'Usa la búsqueda para acotar los resultados.';

  @override
  String get atFailed =>
      'No se pudo terminar. Tus grabaciones y sesiones guardadas no cambiaron.';

  @override
  String get atChooseVoiceAndBed =>
      'Elige una voz y un fondo sonoro disponible, o deja la pista sin fondo.';

  @override
  String get atHeading => 'Pista de afirmaciones grabada';

  @override
  String get atBreadcrumb => 'Grabar una pista';

  @override
  String get atDescription =>
      'Graba tus propias palabras o elige un fragmento de voz que ya hayas grabado. El fondo sonoro local o binaural es opcional.';

  @override
  String get atTrackName => 'Nombre de la pista';

  @override
  String get atRecordVoice => 'Grabar tu voz';

  @override
  String get atVoiceClip => 'Grabación de afirmaciones';

  @override
  String get atVoiceLevel => 'Nivel de la voz';

  @override
  String get atBackground => 'Fondo sonoro';

  @override
  String get atNoBackground => 'Sin fondo';

  @override
  String get atImport => 'Importar un fondo sonoro';

  @override
  String get atBackgroundLevel => 'Nivel del fondo';

  @override
  String get atLoop =>
      'El fondo se repite si hace falta y termina junto con la grabación.';

  @override
  String get atPin => 'Fijar esta pista en Mi mañana al guardarla';

  @override
  String get atPreview => 'Escuchar una vista previa';

  @override
  String get atPinned => 'Pista guardada y fijada en Mi mañana.';

  @override
  String get atSaved => 'Pista guardada en este dispositivo.';

  @override
  String get atSave => 'Guardar pista de afirmaciones';

  @override
  String get atWorking => 'Procesando la pista de afirmaciones';

  @override
  String mpRemoveNamed(String title) {
    return 'Quitar $title de Mi mañana';
  }

  @override
  String get sharedVoiceLoadFailed =>
      'No se pudieron comprobar tus tomas guardadas. Inténtalo de nuevo.';

  @override
  String get sharedVoiceRecordFailed =>
      'No se pudo abrir la grabadora. Tus tomas guardadas no han cambiado.';

  @override
  String get sharedVoiceDone => 'Terminar por ahora';

  @override
  String get sharedVoiceRetry => 'Intentar de nuevo';

  @override
  String sharedVoiceProgress(int ready, int total) {
    return '$ready de $total tomas compartidas listas';
  }

  @override
  String sharedVoiceRecordNext(String label) {
    return 'Grabar a continuación: $label';
  }

  @override
  String get sharedVoiceComplete =>
      'Todas las tomas compartidas estándar están listas.';

  @override
  String get sharedVoiceHowTo =>
      'Graba estas indicaciones estándar una vez y reutilízalas en Funciones personales. Graba tantas como quieras y vuelve cuando quieras. Los guiones específicos de cada función permanecen en el editor.';

  @override
  String get sharedVoiceIndividual =>
      'Ver indicaciones compartidas individuales';

  @override
  String get sharedVoiceAccepted => 'Toma aceptada lista';

  @override
  String get sharedVoiceMissing => 'Falta una toma';

  @override
  String sharedVoicePromptNumber(int number) {
    return 'Indicación compartida $number';
  }

  @override
  String get helpQuickPlaySourceTitle => 'Elige el audio y un fondo';

  @override
  String get helpQuickPlaySource =>
      'Abre Reproducir → Reproducción rápida. Usa Preajustes para una base de Focus o preajuste Farfield exacto, Biblioteca para una pista guardada, o Elegir archivo en Android, Linux, Windows, macOS e iOS para reproducir WAV, FLAC, MP3 o M4A sin añadirlo a la Biblioteca. La reproducción rápida no crea una sesión guardada. Android y Linux también aceptan archivos OGG compatibles. M4A y OGG se decodifican localmente a archivos WAV temporales; pueden ocupar más espacio.';

  @override
  String get helpQuickPlayOffline =>
      'Descarga el ajuste una vez con conexión. Las bases de Focus numeradas y sus variantes MSS se agrupan juntas. El ajuste guardado y el audio que ya está en la Biblioteca funcionan sin conexión.';

  @override
  String get helpQuickPlayBackground =>
      'Elige ruido rosa, marrón o blanco, ruido rosa con barrido estéreo lento, lluvia u oleaje. Solo el ruido rosa con barrido se desplaza suavemente de izquierda a derecha y vuelve en 20 segundos; el audio principal conserva su balance estéreo. Ajusta el volumen del fondo o elige Quitar audio para oír solo tu audio. Las grabaciones de campo (lluvia y océano en estéreo, mar en mono) son opciones distintas de la lluvia y el oleaje sintéticos. Consulta los créditos CC0 y sus autores en Ajustes → Licencias de código abierto.';

  @override
  String get helpQuickPlayTimerTitle =>
      'Elige cuándo se detiene la reproducción';

  @override
  String get helpQuickPlayTimer =>
      'Desactiva Repetir audio para reproducir una sola vez. Elige Reproducir durante un tiempo o Terminar a una hora. La duración cuenta el tiempo de reproducción y se pausa con el audio. La hora de finalización no cambia al pausar. Puedes programar los temporizadores con hasta 24 horas de antelación.';

  @override
  String get helpQuickPlayUntimed =>
      'Para repetir sin límite de tiempo, activa Repetir audio y elige Hasta que lo detengas. Usa Detener en En reproducción para terminar.';

  @override
  String get helpQuickPlayScreenshot =>
      'Configuración de Reproducción rápida instalada con el archivo de audio seleccionado, nivel de audio principal del 100 %, oleaje y volumen de fondo del 25 %.';

  @override
  String get helpQuickCustomBackgroundScreenshot =>
      'Reproducción rápida con un archivo de fondo personalizado externo, repetición del fondo activada y niveles de audio independientes.';

  @override
  String get quickPlay => 'Reproducción rápida';

  @override
  String get quickSaveFavorite => 'Guardar en Favoritas';

  @override
  String get quickFavoriteName => 'Nombre de la favorita';

  @override
  String get quickFavoriteTemporaryHelp =>
      'Elegir archivo es temporal. Guardar una favorita copia los archivos seleccionados a la Biblioteca solo después de confirmar.';

  @override
  String get quickFavoriteCopyFiles =>
      'Al guardar esta favorita se copia el audio externo seleccionado a tu Biblioteca. Los archivos originales no se modifican.';

  @override
  String get quickFavoriteSaving => 'Guardando favorita…';

  @override
  String get quickFavoriteSaved => 'Favorita de Reproducción rápida guardada.';

  @override
  String get quickFavoriteMissing =>
      'Audio no disponible. Restaura o descarga el audio original para usar esta favorita.';

  @override
  String get helpQuickFavoriteScreenshot =>
      'Diálogo para nombrar la favorita de Reproducción rápida, con confirmación explícita de que los archivos externos se copian a la Biblioteca.';

  @override
  String get helpQuickPlayFavorites =>
      'Usa Guardar en Favoritas en Reproducción rápida o el corazón en En reproducción para conservar el audio principal, el fondo, los niveles, las opciones de repetición y el temporizador. Los archivos abiertos directamente se copian a la Biblioteca solo al guardarlos explícitamente. Abre Escuchar → Favoritas para revisar e iniciar una configuración guardada. La hora de fin corresponde a la próxima vez que llegue esa hora. Las configuraciones guardadas y sus audios disponibles se incluyen en las copias de sesiones guardadas; la reproducción rápida normal sigue siendo temporal.';

  @override
  String get helpQuickIntervalReminder =>
      'Activa Recordatorio periódico en un bloque con base sonora, un bloque reutilizable o una aparición concreta, una etapa de Enfoque o Reproducción rápida. Está desactivado inicialmente. Elige Gong, Campanilla o un sonido de la Biblioteca o un archivo de hasta 8 segundos, un intervalo de 1–60 minutos y su nivel. La pausa detiene el reloj; cambiar de posición no repite recordatorios omitidos. Los recordatorios no pueden interferir con el fundido final, temporizador ni sonidos de transición o despertar. Elegir archivo añade este sonido a tu Biblioteca; las configuraciones guardadas conservan su referencia.';

  @override
  String get quickPlayHelp => 'Reproduce o repite audio sin crear una sesión.';

  @override
  String get quickFocus => 'Focus o ajuste predefinido';

  @override
  String get quickAudioFile => 'Archivo de audio';

  @override
  String get quickLibrary => 'Elegir de la biblioteca';

  @override
  String get quickImport => 'Abrir un archivo de audio';

  @override
  String get quickImportFailed => 'No se pudo abrir ese archivo de audio.';

  @override
  String get quickNoBackground => 'Sin fondo';

  @override
  String get quickPinkNoise => 'Ruido rosa';

  @override
  String get quickSweepingPinkNoise => 'Ruido rosa con barrido estéreo lento';

  @override
  String get quickBrownNoise => 'Ruido marrón';

  @override
  String get quickWhiteNoise => 'Ruido blanco';

  @override
  String get quickRainField => 'Lluvia (grabación de campo, estéreo)';

  @override
  String get quickOceanField => 'Océano (grabación de campo, estéreo)';

  @override
  String get quickSeaField => 'Mar (grabación de campo, mono)';

  @override
  String get quickRain => 'Lluvia';

  @override
  String get quickOcean => 'Oleaje';

  @override
  String get quickLoop => 'Repetir audio';

  @override
  String get quickBackground => 'Sonido de fondo';

  @override
  String get quickBackgroundVolume => 'Volumen del fondo';

  @override
  String get quickCustomBackground => 'Audio de fondo personalizado';

  @override
  String get quickBackgroundLibrary => 'Elige un fondo de la Biblioteca';

  @override
  String get quickOpenBackground => 'Abrir un archivo de audio de fondo';

  @override
  String get quickClearBackground => 'Borrar la selección del fondo';

  @override
  String get quickLoopBackground => 'Repetir audio de fondo';

  @override
  String get quickLoopBackgroundHelp =>
      'Si está desactivado, el fondo se reproduce una vez y el audio principal continúa solo.';

  @override
  String get quickChooseBackground =>
      'Elige primero un archivo de audio de fondo personalizado.';

  @override
  String get quickBackgroundOpenFailed =>
      'No se pudo abrir ese archivo de audio de fondo.';

  @override
  String get quickBackgroundUnavailable =>
      'El audio de fondo seleccionado no está disponible. Elígelo de nuevo.';

  @override
  String get helpQuickCustomBackground =>
      'En Sonido de fondo, usa Preajustes para sonidos incluidos, Biblioteca para una pista guardada, o Elegir archivo para abrir un WAV, FLAC, MP3 o M4A con el selector del sistema. Es una capa de audio estéreo independiente, no un reemplazo de la base de Focus. Repetir audio de fondo está activado de forma predeterminada; desactívalo para que el fondo termine mientras continúa el audio principal. Borra la selección o elige otro archivo antes de empezar. Los archivos abiertos directamente se usan de forma temporal salvo que guardes una favorita explícitamente. Los niveles del audio principal y del fondo se ajustan por separado. El nombre del fondo personalizado solo se muestra en el reproductor de la aplicación; los controles y las notificaciones de reproducción del sistema muestran la etiqueta genérica del fondo. Android y Linux también aceptan archivos OGG compatibles. M4A y OGG se decodifican localmente a archivos WAV temporales; pueden ocupar más espacio.';

  @override
  String get quickRealtimeBed => 'Generar en vivo';

  @override
  String get helpQuickRealtimeBed =>
      'Si aparece Generar en vivo, la reproducción rápida puede sintetizar esta base en el dispositivo sin descargarla. La selección es temporal. Para guardar un favorito, usa la versión descargada.';

  @override
  String get quickFocusBedVolume => 'Nivel de la base de Focus';

  @override
  String get quickSourceVolume => 'Nivel del audio principal';

  @override
  String get helpQuickPlayLevels =>
      'Ajusta el nivel de la base de Focus (o del audio principal) independientemente del fondo, de 0 % a 100 %. Con un fondo seleccionado, ambos niveles siguen disponibles en En reproducción. El audio principal empieza al 100 % en cada configuración nueva de Reproducción rápida. Volumen controla toda la mezcla; bajar el audio principal conserva su balance estéreo y no aumenta el fondo. La reproducción rápida normal no guarda una sesión ni incluye estos niveles temporales en las copias de seguridad salvo que guardes una favorita explícitamente. Quita el fondo para reproducir el audio principal a su nivel habitual completo.';

  @override
  String get quickDuration => 'Reproducir durante un tiempo';

  @override
  String get quickUntilStopped => 'Hasta que lo detengas';

  @override
  String get quickEndAt => 'Terminar a una hora';

  @override
  String get quickPickTime => 'Elegir hora de finalización';

  @override
  String get quickHours => 'Horas';

  @override
  String get quickMinutes => 'Minutos';

  @override
  String get quickChooseSource =>
      'Primero elige un fondo de Focus o un archivo de audio.';

  @override
  String get quickInvalidDuration =>
      'Indica una duración de 1 minuto a 24 horas.';

  @override
  String get quickInvalidEnd =>
      'Elige una hora de finalización válida dentro de las próximas 24 horas.';

  @override
  String get quickStart => 'Iniciar reproducción';

  @override
  String get quickStartFailed =>
      'No se pudo iniciar la reproducción rápida. Revisa el audio e inténtalo de nuevo.';

  @override
  String quickEndsAt(String time) {
    return 'Termina a las $time';
  }

  @override
  String get quickWallTimerHelp =>
      'La hora de finalización no cambia al pausar.';

  @override
  String get quickPresetPicker =>
      'Elegir un fondo de Focus o un ajuste Farfield';

  @override
  String get quickPresetSearch => 'Buscar Focus y Farfield';

  @override
  String quickPresetDownloading(String name, int current, int total) {
    return 'Descargando $name ($current de $total)';
  }

  @override
  String quickPresetVerifying(String name, int current, int total) {
    return 'Verificando $name ($current de $total)…';
  }

  @override
  String get quickPresetDownloadMissing =>
      'Descargar ajustes predefinidos faltantes';

  @override
  String quickPresetBatchConfirm(int count, String size) {
    return '¿Descargar $count ajustes predefinidos faltantes? Quedan unos $size por transferir. Se omitirán los ajustes ya guardados.';
  }

  @override
  String quickPresetBatchSaved(int count) {
    return 'Se guardaron $count ajustes predefinidos para usarlos sin conexión.';
  }

  @override
  String quickPresetSaved(String name) {
    return 'Guardado para usar sin conexión: $name';
  }

  @override
  String quickPresetQueued(String name) {
    return 'En cola: $name';
  }

  @override
  String get quickPresetPaused =>
      'Descarga en pausa. Iníciala de nuevo para descargar los datos restantes.';

  @override
  String get quickPresetForegroundOnly =>
      'Las descargas en segundo plano no están disponibles en Android. Mantén OCF abierto para continuar.';

  @override
  String get helpQuickPlayDownloads =>
      'Usa Descargar ajustes predefinidos faltantes para ver cuántos datos faltan antes de empezar. Durante la descarga puedes seguir explorando, reproducir un ajuste guardado o salir de la lista. Aparece un aviso breve cuando termina la descarga. En Android, consulta la notificación de descarga si está disponible. Si se interrumpe, elige el ajuste o Descargar ajustes predefinidos faltantes de nuevo para reutilizar los archivos guardados y las descargas parciales.';

  @override
  String get quickPresetStorageBusy =>
      'Espera a que termine la limpieza del almacenamiento y vuelve a intentarlo.';

  @override
  String get officialSaveQueued => 'En cola para uso sin conexión';

  @override
  String officialSaveWaiting(int count) {
    return 'En espera: $count';
  }

  @override
  String get officialSaveQueuedCopy =>
      'Esta descarga quedará en cola. Cuando se guarde, vuelve a elegir Copiar a una carpeta.';

  @override
  String get officialSavePause => 'Pausar descarga';

  @override
  String get officialSavePaused =>
      'Descarga en pausa. Elige Conservar sin conexión de nuevo para reanudarla.';

  @override
  String get officialSaveBackgroundPaused =>
      'Android pausó la descarga en segundo plano. Elige Conservar sin conexión de nuevo para reanudarla.';

  @override
  String smartDownloadAudio(String name) {
    return 'Descargando $name…';
  }

  @override
  String get pfBlockOpener => 'Apertura';

  @override
  String get pfBlockSettleIn => 'Ponte a gusto';

  @override
  String get pfBlockTransmutationBox => 'Caja de transmutación';

  @override
  String get pfBlockRelaxation => 'Relajación';

  @override
  String get pfBlockFocusTen => 'Foco 10';

  @override
  String get pfBlockResonantTuning => 'Sintonización resonante';

  @override
  String get pfBlockGuidedPractice => 'Práctica guiada';

  @override
  String get pfBlockOpenFocusEleven => 'Abrir Foco 11';

  @override
  String get pfBlockFunctionPractice => 'Foco 11: práctica de la función';

  @override
  String get pfBlockReturnToFocusTen => 'Volver a Foco 10';

  @override
  String get pfBlockFocusTenRest => 'Descanso en Foco 10';

  @override
  String get pfBlockEnterFocusTwenty => 'Entrar en Foco 20';

  @override
  String get pfBlockQuietRepetitions => 'Foco 20: repeticiones suaves';

  @override
  String get pfBlockLeaveFocusTwenty => 'Salir de Foco 20';

  @override
  String get pfBlockWakingReturn => 'Regreso al despertar';

  @override
  String get pfBlockCloser => 'Cierre';

  @override
  String get pfBlockFinish => 'Finalizar';

  @override
  String get pfBlockPremixedPreparation => 'Preparación premezclada';

  @override
  String get labsOpenEyesOpen => 'Visualizador';

  @override
  String get labsExitFullScreen => 'Salir de pantalla completa';

  @override
  String get labsPauseVisuals => 'Pausar las imágenes';

  @override
  String get labsResumeVisuals => 'Reanudar las imágenes';

  @override
  String get labsReduceMotion => 'Reducir movimiento está activado';

  @override
  String get labsVisualFailed =>
      'No se pudo iniciar el visualizador. El audio no cambió.';

  @override
  String get labsShowVisualControls => 'Mostrar controles de imagen';

  @override
  String get labsEnterFullScreen => 'Abrir pantalla completa';

  @override
  String get labsCloseVisual => 'Cerrar visualizador';

  @override
  String get labsSelectPreset => 'Elegir un estilo visual';

  @override
  String get labsPresetSquares => 'Cuadrados flotantes';

  @override
  String get labsPresetOrbit => 'Brillo orbital';

  @override
  String get labsPresetRibbons => 'Cintas ondulantes';

  @override
  String get labsPresetRotation => 'Rotación automática de estilos';

  @override
  String get labsRotationOff => 'Desactivada';

  @override
  String labsRotationSeconds(int seconds) {
    return 'Cada $seconds segundos';
  }

  @override
  String get offlineEditionRestoreParkedOptions =>
      'Restaurar las opciones de la descarga en pausa';

  @override
  String get offlineEditionResumeTranscripts =>
      'Reanudar la descarga de transcripciones';

  @override
  String get offlineEditionFileActionsQueued =>
      'Copiar y Eliminar no están disponibles mientras haya descargas en cola.';

  @override
  String get offlineEditionQueueSession =>
      'Las descargas en espera siguen en cola mientras la aplicación está abierta. Al reiniciar, solo se puede reanudar la edición activa.';

  @override
  String get offlineEditionQueueAdd => 'Poner descarga en cola';

  @override
  String get backupChooseDestination => 'Elegir dónde guardar';

  @override
  String get backupChoosingDestination => 'Abriendo el selector para guardar…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return 'La copia contiene $sessions sesiones y $takes tomas de voz reutilizables.';
  }

  @override
  String backupSavedAt(String name, String location) {
    return 'Se guardó y verificó $name. Ubicación: $location.';
  }

  @override
  String get timelineBedTransitionLabel => 'Fundido entre fondos';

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
      'Mezcla los fondos de bloques consecutivos. Los bloques cortos o la falta de audio pueden acortar el fundido. La voz, los barridos de enfoque y el final no cambian.';

  @override
  String get helpPreviewUpdatesScreenshot =>
      'Cuadro de actualización de Android Preview con las notas de la versión exacta y la opción de descargar una actualización verificada.';

  @override
  String get helpPreviewUpdatesCheck =>
      'En la versión Preview de Android de GitHub, abre Ajustes → Acerca de OCF → Actualizaciones de la app y toca Buscar ahora. Si instalaste OCF desde Google Play, busca las actualizaciones allí.';

  @override
  String get helpPreviewUpdatesPreferences =>
      'La búsqueda automática y los avisos de actualización son opciones separadas y ambas están desactivadas al inicio. Si activas la búsqueda automática, se realiza aproximadamente una vez al día al abrir OCF o volver a la app. Los avisos solo aparecen dentro de OCF. Puedes buscar manualmente aunque ambas opciones estén desactivadas.';

  @override
  String get helpPreviewUpdatesRelease =>
      'El cuadro de diálogo muestra las notas de la versión exacta cuando están disponibles. Si Android no ha autorizado OCF Preview como fuente de instalación, la oferta muestra la opción de abrir los ajustes de instalación de Android antes de descargar. Concede o deniega el permiso allí. Vuelve a OCF; la app comprueba de nuevo el permiso y puedes volver a comprobarlo manualmente si hace falta. Nada se inicia automáticamente. Cuando tengas permiso, elige descargar la actualización verificada para comprobar el APK compatible y solicitar la instalación. En Android 10 o posterior, puedes guardar el APK verificado en Descargas y abrir Descargas en Archivos para tocarlo tú mismo. Android sigue solicitando tu permiso y confirmación. El historial y el enlace a la versión en GitHub siguen disponibles.';

  @override
  String get helpPreviewUpdatesKeepData =>
      'Primero, crea y verifica una copia de seguridad de tus datos locales. Actualiza la app instalada con el APK firmado y verificado de Preview. Si Android no permite actualizarla, detente. No la desinstales ni borres sus datos. Las instalaciones de Google Play se actualizan desde Google Play.';

  @override
  String get directUpdateTitle => 'Actualizaciones de la app';

  @override
  String get directUpdateAutomatic => 'Buscar actualizaciones automáticamente';

  @override
  String get directUpdateNotifications =>
      'Mostrar notificaciones de actualizaciones';

  @override
  String get directUpdateCheck => 'Buscar ahora';

  @override
  String get directUpdateChecking => 'Buscando actualizaciones…';

  @override
  String get directUpdateCurrent =>
      'No se encontró ninguna actualización compatible.';

  @override
  String get directUpdateCheckFailed =>
      'No se pudo buscar actualizaciones. Inténtalo de nuevo.';

  @override
  String get directUpdateLinkFailed => 'No se pudo abrir el enlace.';

  @override
  String get directUpdatePreferencesFailed =>
      'No se pudieron cargar o guardar los ajustes de actualización.';

  @override
  String get directUpdateRetry => 'Reintentar';

  @override
  String directUpdateAvailable(String version) {
    return 'Ya está disponible la versión $version';
  }

  @override
  String directUpdateSize(String size) {
    return 'Tamaño de descarga: $size';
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
      'No hay notas de la versión disponibles para esta actualización.';

  @override
  String directUpdateWhatsNew(String version) {
    return 'Novedades de la versión $version';
  }

  @override
  String get directUpdateReleaseHistory => 'Historial de versiones en GitHub';

  @override
  String get directUpdateRelease => 'Abrir la versión en GitHub';

  @override
  String get directUpdateClose => 'Cerrar';

  @override
  String get directUpdateOffline =>
      'No se pudo conectar con GitHub. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get directUpdateRateLimited =>
      'GitHub está limitando las búsquedas de actualizaciones. Inténtalo más tarde.';

  @override
  String get directInstallStart => 'Descargar actualización verificada';

  @override
  String get directInstallCancel => 'Cancelar descarga';

  @override
  String get directInstallCancelling => 'Cancelando…';

  @override
  String get directInstallVerifying => 'Verificando el APK descargado…';

  @override
  String directInstallDownloading(String percent) {
    return 'Descargando actualización… $percent';
  }

  @override
  String get directInstallConfirmAndroid =>
      'Android te pedirá que confirmes la actualización. Puedes cancelarla allí.';

  @override
  String get directInstallFailed =>
      'No se pudo preparar esta actualización. Inténtalo de nuevo o abre su versión en GitHub.';

  @override
  String get directInstallNotAllowed =>
      'Android no ha autorizado a OCF Preview como fuente de instalación. No se instaló nada. Puedes abrir la versión en GitHub.';

  @override
  String get directInstallSaveDownloads =>
      'Guardar APK verificado en Descargas';

  @override
  String get directInstallSavedDownloads =>
      'APK verificado guardado en Descargas. Abre Descargas en Archivos y pulsa el APK para solicitar la actualización. Android aún requiere tu confirmación.';

  @override
  String get directInstallOpenDownloads => 'Abrir Descargas';

  @override
  String get directInstallDownloadsFailed =>
      'No se pudo abrir Descargas. Abre la aplicación Archivos y elige Descargas.';

  @override
  String get directInstallCheckingPermission =>
      'Comprobando el permiso de instalación de Android…';

  @override
  String get directInstallCheckPermission => 'Volver a comprobar el permiso';

  @override
  String get directInstallPermissionHint =>
      'En los ajustes de Android, permite las instalaciones desde esta fuente y vuelve aquí. Android te seguirá pidiendo que confirmes la actualización.';

  @override
  String get directInstallOpenSettings =>
      'Abrir ajustes de instalación de Android';

  @override
  String get directInstallSourceReady =>
      'Android ya permite que OCF Preview solicite la instalación. Pulsa Descargar actualización verificada para continuar.';

  @override
  String get directInstallSettingsFailed =>
      'No se pudieron abrir los ajustes de instalación de Android. Puedes abrir la versión en GitHub.';

  @override
  String get directInstallInvalid =>
      'El paquete no superó la verificación. No se instaló nada.';

  @override
  String get directInstallCancelled =>
      'Se canceló la descarga de la actualización.';

  @override
  String get linuxUpdateCheck =>
      'Buscar actualizaciones de la versión preliminar de GitHub';

  @override
  String get linuxUpdateNone =>
      'No se encontró una versión preliminar de Debian compatible más reciente en GitHub.';

  @override
  String get linuxUpdateUnavailable =>
      'No se pudo buscar actualizaciones en GitHub. Inténtalo más tarde.';

  @override
  String linuxUpdatePrompt(String tag) {
    return '¿Descargar $tag?';
  }

  @override
  String linuxUpdateExplain(String bytes) {
    return 'OCF descargará $bytes bytes de GitHub, verificará el paquete de Debian y pedirá al instalador del sistema que lo abra. Las sumas de verificación de GitHub no son firmas independientes. El sistema operativo controla la autorización. OCF no autoriza ni instala la actualización.';
  }

  @override
  String get linuxUpdateCancel => 'Cancelar';

  @override
  String get linuxUpdateDownload => 'Descargar y abrir el instalador';

  @override
  String get linuxUpdateSent =>
      'El paquete se envió al sistema. Termina en el instalador de paquetes; OCF no verificó la instalación.';

  @override
  String get linuxUpdateFallback =>
      'El instalador del sistema no se abrió. Puedes abrir el archivo verificado manualmente.';

  @override
  String get linuxUpdateFailed =>
      'No se pudo preparar y verificar la descarga. No se envió nada al instalador. Abre la versión exacta en GitHub para descargarla manualmente.';

  @override
  String linuxUpdateNotesTitle(String tag) {
    return 'Notas de $tag (tal como se publicaron en GitHub)';
  }

  @override
  String get linuxUpdateClose => 'Cerrar';

  @override
  String linuxUpdateVersion(String tag, String bytes) {
    return '$tag • $bytes bytes';
  }

  @override
  String get linuxUpdateNotes => 'Leer las notas de esta versión';

  @override
  String get linuxUpdateInstall => 'Instalar esta versión preliminar de GitHub';

  @override
  String get linuxUpdateGitHub => 'Abrir esta versión en GitHub';

  @override
  String get linuxUpdateCopy => 'Copiar la ruta del paquete verificado';

  @override
  String get linuxUpdateUseFile =>
      'Si el instalador no se abrió, usa este archivo con el gestor de paquetes o descarga la versión manualmente desde GitHub.';

  @override
  String get linuxUpdateHeld =>
      'Ya hay una descarga reservada para esta sesión. Usa el archivo si aún tienes su ruta o descarga la versión manualmente desde GitHub. Al cerrar sesión, se borra la descarga temporal.';

  @override
  String get linuxUpdateCleanup =>
      'Elimina el paquete temporal solo después de cerrar el instalador del sistema. Si no lo eliminas, la copia permanece en el almacenamiento temporal de sesión hasta que cierres la sesión.';

  @override
  String get linuxUpdateRemove => 'Eliminar el paquete temporal';

  @override
  String get linuxUpdateReopen => 'Volver a abrir el paquete verificado';

  @override
  String get linuxUpdateReopenFailed =>
      'No se pudo volver a verificar este paquete para la versión preliminar instalada. No se envió nada al instalador.';

  @override
  String get linuxUpdateRemoveFailure =>
      'No se pudo eliminar el paquete temporal. Sigue disponible durante esta sesión.';

  @override
  String timelineBlockClock(String start, String end, String duration) {
    return 'Inicio $start · Fin $end · Duración $duration';
  }

  @override
  String timelineBlockDuration(String duration) {
    return 'Duración $duration';
  }

  @override
  String get timelineSilentBlockHint =>
      'Sin audio seleccionado, este bloque queda en silencio durante el tiempo indicado.';

  @override
  String get timelineBackgroundLabel => 'Sonido de fondo continuo';

  @override
  String get timelineBackgroundOff => 'Ninguno';

  @override
  String get timelineBackgroundWhite => 'Ruido blanco';

  @override
  String get timelineBackgroundPink => 'Ruido rosa';

  @override
  String get timelineBackgroundBrown => 'Ruido marrón';

  @override
  String get timelineBackgroundHelp =>
      'Suena de fondo durante toda la secuencia, incluso en los bloques cronometrados sin audio.';

  @override
  String get timelineCueLabel => 'Sonido de transición entre bloques';

  @override
  String get timelineCueOff => 'Ninguno';

  @override
  String get timelineCueChime => 'Campanilla suave';

  @override
  String get timelineCueGong => 'Gong suave';

  @override
  String get timelineCueHelp =>
      'Suena cuando el audio del bloque siguiente empieza a entrar, o a la hora de inicio si no hay fundido anticipado. No suena al iniciar la reproducción. Al saltar a mitad del sonido, se omite el resto.';

  @override
  String get timelineCueTimingHint =>
      'El sonido sigue el fundido real, que puede empezar antes del inicio del bloque.';

  @override
  String get timelineMixEngineUnsupported =>
      'Este motor de audio no admite bloques silenciosos, sonidos de fondo ni sonidos de transición.';

  @override
  String get timelineOptionalSounds => 'Sonidos opcionales de la secuencia';

  @override
  String get helpTimelineSounds =>
      'En Crear → Secuencia → Sonidos opcionales de la secuencia, puedes añadir ruido blanco, rosa o marrón, ruido rosa con barrido estéreo lento, lluvia u oleaje de fondo continuo y elegir una campanilla o un gong para las transiciones. Ambas opciones están desactivadas al principio. Para crear un bloque en silencio, fija su duración y deja vacíos el fondo y la voz. Si activas un sonido de fondo continuo, seguirá sonando durante ese bloque. La lluvia y el oleaje usan los mismos sonidos incluidos que la reproducción rápida y funcionan sin conexión. El fundido entre bases mezcla fondos contiguos; Automático conserva el fundido anterior y los bloques cortos o el audio limitado pueden acortar los fundidos más largos. La voz, los barridos de Focus y el final no cambian. Las grabaciones de campo (lluvia y océano en estéreo, mar en mono) son opciones distintas de la lluvia y el oleaje sintéticos. Consulta los créditos CC0 y sus autores en Ajustes → Licencias de código abierto. Elige Biblioteca, Preajustes o Elegir archivo para el fondo continuo; los archivos personalizados se copian a la biblioteca para la secuencia guardada. Los clips de voz admiten narración o afirmaciones y las bases de los bloques ofrecen preajustes oficiales de Focus.';

  @override
  String get helpTimelineClock =>
      'Inicio y Fin muestran los tiempos de cada bloque en la secuencia. El sonido puede empezar antes del inicio si el fondo siguiente entra con un fundido anticipado. No suena al comenzar la secuencia, y al saltar a mitad del sonido se omite el resto. La reproducción y la exportación FLAC usan la misma mezcla.';

  @override
  String get winUpdateCheck => 'Buscar actualizaciones para Windows';

  @override
  String get winUpdateNone => 'No hay un instalador de Windows más reciente.';

  @override
  String get winUpdateError =>
      'No se pudo verificar la actualización de Windows. Inténtalo de nuevo o visita la página oficial de versiones.';

  @override
  String get winUpdateDownload => 'Descargar instalador';

  @override
  String get winUpdateCopyInstaller => 'Copiar la ruta del instalador';

  @override
  String get winUpdatePathCopied =>
      'Ruta copiada. Abre el instalador en el Explorador de archivos y sigue las indicaciones de Windows.';

  @override
  String get winUpdateWaiting =>
      'Esperando a Windows. Busca en la barra de tareas un aviso de seguridad o del instalador y revísalo allí. Puedes cerrar este diálogo y seguir usando OCF mientras Windows responde. No abras una segunda copia.';

  @override
  String get winUpdateOpen => 'Abrir el instalador de Windows';

  @override
  String get winUpdateUnsigned =>
      'Este instalador no está firmado. La descarga se comparó con el SHA-256 publicado en GitHub; esto no es una firma del editor. Windows puede mostrar una advertencia de seguridad. Guarda tu trabajo y cierra OCF con normalidad cuando te lo pida el instalador. Nada se cierra automáticamente.';

  @override
  String winUpdateNotes(String version) {
    return 'Novedades de $version';
  }

  @override
  String winUpdateVersion(String version) {
    return 'Actualización de Windows $version';
  }

  @override
  String get winUpdateHelpTitle => 'Actualizaciones del instalador de Windows';

  @override
  String get winUpdateHelpCheck =>
      'En la edición instalada para tu usuario de Windows, abre Ajustes → Acerca de OCF → Buscar actualizaciones para Windows. Tú decides si quieres descargar una versión más reciente. No hay comprobaciones ni descargas automáticas. Las ediciones portátiles y de la tienda se actualizan por sus propios canales.';

  @override
  String get winUpdateHelpConsent =>
      'Después de verificar la descarga, decide si quieres abrir el instalador. No está firmado y Windows puede mostrar una advertencia. Guarda tu trabajo y cierra OCF con normalidad si te lo pide el instalador. Cancela si quieres seguir usando tu versión actual.';

  @override
  String get winUpdateOpenNotes => 'Abrir notas de la versión';

  @override
  String get translationReportReport => 'Informar de un problema de traducción';

  @override
  String get translationReportLabel => 'Traducción comunitaria (provisional)';

  @override
  String get translationReportDraftButton => 'Abrir borrador de correo';

  @override
  String get translationReportDiscordButton => 'Abrir Discord oficial de OCF';

  @override
  String get translationReportCopyButton => 'Copiar plantilla';

  @override
  String get translationReportPrivacy =>
      'Revisa la plantilla y añade la corrección en tu correo o en Discord. La app no envía nada.';

  @override
  String get translationReportEmailFailure =>
      'No se pudo abrir el correo. Puedes copiar la plantilla.';

  @override
  String get translationReportDiscordFailure =>
      'No se pudo abrir Discord. Puedes copiar el enlace que aparece aquí.';

  @override
  String get translationReportCopied => 'Plantilla copiada.';

  @override
  String get translationReportCopyFailure =>
      'No se pudo copiar la plantilla. Puedes seleccionar el texto.';

  @override
  String get translationReportLanguage => 'Idioma';

  @override
  String get translationReportReference => 'Referencia';

  @override
  String get translationReportSurface => 'Sección';

  @override
  String get translationReportVersion => 'Versión de la app';

  @override
  String get translationReportUnknown => 'No disponible';

  @override
  String get translationReportCorrection => 'Corrección sugerida';

  @override
  String get labsVisualSource => 'Fuente visual';

  @override
  String get labsVisualSourceAudio => 'Audio (predeterminado)';

  @override
  String get labsVisualSourceIndependent =>
      'Señal independiente (silenciosa, sin vínculo con Focus)';

  @override
  String get labsVisualSourceFlow => 'Flujo suave (silencioso)';

  @override
  String get labsVisualSourceReference =>
      'Referencia de perfil Focus (lenta, sin sincronización de fase)';

  @override
  String get labsVisualSourceMeasured => 'Estéreo medido (experimental)';

  @override
  String get labsMeasuredUnavailable =>
      'El análisis medido no está disponible en esta compilación.';

  @override
  String get labsMeasuredWaiting =>
      'Esperando cuatro segundos de audio estéreo continuo…';

  @override
  String get labsMeasuredAmbiguous =>
      'Medición estéreo incierta. No se usa ninguna capa medida.';

  @override
  String get labsMeasuredMultiple =>
      'Se midieron varios pares estéreo distintos. Elige una capa que seguir.';

  @override
  String get labsMeasuredLayerLost =>
      'La capa elegida ya no es fiable. Vuelve a elegir una capa cuando esté disponible.';

  @override
  String get labsMeasuredChooseLayer => 'Elegir capa medida';

  @override
  String get labsMeasuredFallback =>
      'Movimiento visual independiente (sin medición ni vínculo con Focus).';

  @override
  String get labsMeasuredNoSignal => 'No se detectó un par estéreo fiable.';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return 'Candidato: izquierda $left Hz, derecha $right Hz, diferencia $difference Hz.';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return 'Posible modulación de amplitud: $rate Hz.';
  }

  @override
  String get playbackEffectsTitle => 'Efecto de audio detectado';

  @override
  String get playbackEffectsSpatial =>
      'El audio espacial está activado para esta salida.';

  @override
  String get playbackEffectsMono => 'El audio mono está activado.';

  @override
  String get playbackEffectsRecommendation =>
      'Para usar OCF, desactiva estos efectos para conservar los canales izquierdo y derecho originales.';

  @override
  String get playbackEffectsContinue => 'Reproducir de todos modos';

  @override
  String get shellNativeAudioUnavailable =>
      'El audio nativo no está disponible en esta compilación.';

  @override
  String get shellWelcomeChoiceNotSaved =>
      'No se pudo guardar tu elección. Inténtalo de nuevo.';

  @override
  String get shellPersonalLearnedWriteFailed =>
      'No se pudo guardar el progreso de aprendizaje de esta función.';

  @override
  String get shellOfficialLearnedWriteFailed =>
      'No se pudo marcar como aprendida en este dispositivo la grabación completada.';

  @override
  String get shellStorageInUse =>
      'El almacenamiento de OCF ya está abierto en otra ventana. Usa esa ventana o ciérrala primero.';

  @override
  String get shellStorageOpenFailed =>
      'No se pudo abrir el almacenamiento local de audio.';

  @override
  String get shellDataLocationUnreadable =>
      'No se puede leer el registro de ubicación de datos de la app.';

  @override
  String shellDataFolderUnavailable(String path) {
    return 'La carpeta de datos de la app no está disponible: $path. Vuelve a conectar su unidad y reinicia OCF.';
  }

  @override
  String shellDataFolderCopied(String path) {
    return 'Se copiaron los datos de la app. La carpeta anterior se conservó en $path.';
  }

  @override
  String shellDataFolderSwitchFailed(String path) {
    return 'No se pudo cambiar la carpeta de datos de la app. OCF sigue usando $path. Comprueba el destino y reinicia la app o cancela el cambio.';
  }

  @override
  String get practiceCategoryLettingGo => 'Soltar y creencias';

  @override
  String get practiceCategorySelfKindness =>
      'Amabilidad contigo y respeto al cuerpo';

  @override
  String get practiceCategoryConfidence => 'Confianza y límites';

  @override
  String get practiceCategoryCalm => 'Calma y estabilidad';

  @override
  String get practiceCategoryPurpose => 'Propósito y valores';

  @override
  String get practiceCategoryGratitude => 'Gratitud y oportunidades';

  @override
  String get practiceCategoryConnection => 'Amor y amistad';

  @override
  String get practiceCategoryCreativity => 'Creatividad';

  @override
  String get practiceCategoryFollowThrough => 'Motivación y constancia';

  @override
  String get practiceCategoryLearning => 'Aprendizaje y concentración';

  @override
  String get practiceCategoryWork => 'Trabajo y colaboración';

  @override
  String get practiceCategoryPerspective =>
      'Perspectiva y decisiones cotidianas';

  @override
  String get prInvalidDraft =>
      'Escribe una afirmación de entre 1 y 500 caracteres y elige una categoría válida.';

  @override
  String get prLibraryFull =>
      'La biblioteca de afirmaciones personales está llena.';

  @override
  String get prNoLongerExists => 'Esta afirmación ya no existe.';

  @override
  String get prSavedDataUnreadable =>
      'No se pueden leer los datos guardados del sitio web; no se modificó nada.';

  @override
  String get prSavedLibraryLimit =>
      'La biblioteca guardada del sitio web alcanzó su límite de tamaño.';

  @override
  String get mrRoutineChanged =>
      'Tu rutina cambió en otro lugar. Vuelve a abrir el editor antes de guardar.';

  @override
  String get mrAffirmationsChanged =>
      'Tus afirmaciones de la mañana cambiaron en otro lugar. Vuelve a abrir el editor antes de guardar.';

  @override
  String get atSavedNotPinned =>
      'La pista se guardó, pero no se pudo fijar. Puedes añadirla desde Mi mañana.';

  @override
  String get atChooseAffirmationRecording =>
      'Elige una grabación de afirmaciones.';

  @override
  String get atChooseSoundBed =>
      'Elige una base sonora o una grabación de ambiente.';

  @override
  String get atRestoreMissingAudio =>
      'Restaura el audio que falta antes de guardar esta sesión.';

  @override
  String get atIdenticalSession =>
      'Ya existe una sesión guardada idéntica. No se modificó ninguna sesión ni acceso directo.';

  @override
  String get atRecipeTooLarge =>
      'Esta configuración de sesión es demasiado grande.';

  @override
  String get atSessionStorageUnavailable =>
      'El almacenamiento de sesiones guardadas no está disponible.';

  @override
  String get atAddBlockBeforeSave =>
      'Añade un bloque antes de guardar esta sesión.';

  @override
  String get timelineTitle => 'Línea de tiempo de la sesión';

  @override
  String get timelineDefaultName => 'Mi línea de tiempo';

  @override
  String get timelineChangedBlock =>
      'Este bloque cambió. Vuelve a la biblioteca y comprueba la grabación otra vez.';

  @override
  String get timelineOpenFailed =>
      'No se pudo abrir la línea de tiempo guardada. El archivo no se modificó.';

  @override
  String get timelineNeedBlockNamed =>
      'Añade un bloque antes de guardar una sesión.';

  @override
  String get timelineUpdated => 'Sesión guardada actualizada.';

  @override
  String get timelineNamedSaved =>
      'Sesión con nombre guardada. Añádela a Mi mañana cuando quieras.';

  @override
  String get timelineSaveNamedFailed =>
      'No se pudo guardar la sesión con nombre. Se conservó el borrador.';

  @override
  String get timelineNeedBlockPlay => 'Añade un bloque antes de reproducir.';

  @override
  String get timelineBlocksSaved =>
      'Bloques guardados. Añádelos al orden de reproducción para escucharlos.';

  @override
  String get timelineDraftSaved =>
      'Línea de tiempo y bloques reutilizables guardados en este dispositivo.';

  @override
  String get timelineSaveFailed => 'No se pudo guardar la línea de tiempo.';

  @override
  String get timelineNeedBlockExport => 'Añade un bloque antes de exportar.';

  @override
  String get timelineCoverNamed =>
      'Portada y nombre actualizados. Selecciona Guardar cambios para conservarlos.';

  @override
  String get timelineCoverWorking =>
      'Portada y nombre actualizados. Guarda la línea de tiempo para conservarlos en este dispositivo.';

  @override
  String get timelineBlockKept =>
      'El bloque se conservó en tu biblioteca. Añádelo al orden de reproducción para escucharlo.';

  @override
  String get timelineBrowseSaved => 'Explorar bloques guardados';

  @override
  String timelineVoiceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips de voz',
      one: '1 clip de voz',
    );
    return '$_temp0';
  }

  @override
  String timelineBlockAdded(String title) {
    return 'Se añadió $title al orden de reproducción.';
  }

  @override
  String get timelineSetLevels => 'Ajustar niveles de la línea de tiempo';

  @override
  String get timelineSetLevelsHelp =>
      'Aplica el mismo nivel en todos los lugares del orden de reproducción donde se usa ese audio. Sustituye los ajustes individuales, pero no modifica las grabaciones ya mezcladas ni los bloques guardados.';

  @override
  String get timelineSetBedLevel => 'Ajustar nivel del fondo sonoro';

  @override
  String timelineBedLevel(int number) {
    return 'Fondo sonoro: $number %';
  }

  @override
  String get timelineSetVoiceLevel => 'Ajustar nivel de los clips de voz';

  @override
  String timelineVoiceLevel(int number) {
    return 'Clips de voz: $number %';
  }

  @override
  String get timelineApplyLevels => 'Aplicar niveles';

  @override
  String get timelineLevelsNamed =>
      'Niveles del orden de reproducción actualizados. Selecciona Guardar cambios para conservarlos.';

  @override
  String get timelineLevelsWorking =>
      'Niveles del orden de reproducción actualizados. Guarda la línea de tiempo para conservarlos.';

  @override
  String get timelineAddSavedHint =>
      'Añade un bloque guardado al orden de reproducción para poder reproducir la sesión.';

  @override
  String get timelineKeepCurrent => 'Conservar como línea de tiempo actual';

  @override
  String get timelineSave => 'Guardar línea de tiempo';

  @override
  String get timelineSaveNamed => 'Guardar como sesión con nombre';

  @override
  String get timelinePlay => 'Reproducir línea de tiempo';

  @override
  String timelineTemplate(String title) {
    return 'Personalizada a partir de $title';
  }

  @override
  String get timelineIntro =>
      'Crea bloques reutilizables y añádelos en el orden que quieras. Si añades uno dos veces, se reproducirá dos veces.';

  @override
  String get timelineImported =>
      'Línea de tiempo importada. Reprodúcela sin reemplazar tu borrador actual.';

  @override
  String get timelineCustomCopy =>
      'Copia personalizada. Al principio solo incluye los bloques de esta plantilla. Reprodúcela sin reemplazar tu borrador actual.';

  @override
  String get timelineName => 'Nombre de la línea de tiempo';

  @override
  String get timelineLimit => 'Límite de duración total (opcional)';

  @override
  String get timelineLimitExample => 'Por ejemplo, 15:00';

  @override
  String get timelineLimitHelp =>
      'Déjalo en blanco para reproducir todos los bloques completos.';

  @override
  String get timelineEnding => 'Final';

  @override
  String get timelineNoSignal => 'Sin señal adicional';

  @override
  String get timelineLeaveAsleep => 'Seguir durmiendo';

  @override
  String get timelineWakingSignal => 'Señal C1 para despertar';

  @override
  String get timelineWakingTail =>
      'Reproducir la señal para despertar durante los últimos';

  @override
  String get timelineTimeFormat => 'Segundos o minutos:segundos';

  @override
  String get timelineWakingHelp =>
      'Por ejemplo, 30 o 1:00. La señal sube y baja gradualmente dentro del último bloque que se reproduce, sin añadir tiempo ni instrucciones habladas.';

  @override
  String get timelineLegacyHelp =>
      'Esta línea de tiempo ya tiene marcas de tiempo exactas. Consérvalas o indica una duración a partir del final.';

  @override
  String get timelineUseLastDuration =>
      'Usar una duración dentro del último bloque';

  @override
  String get timelineWakingReturnComplete =>
      'Fin del regreso al estado de vigilia';

  @override
  String get timelineCloserStarts => 'Inicio de la primera palabra del cierre';

  @override
  String get timelineCloserEnds => 'Fin de la última palabra del cierre';

  @override
  String get timelineMarkerExample => 'Por ejemplo, 1:35';

  @override
  String get timelinePortability => 'Exportar línea de tiempo o elegir portada';

  @override
  String get timelineOrder => 'Orden de reproducción';

  @override
  String get timelineNoBlocks =>
      'No hay bloques en la cola. Crea uno o elígelo en tu biblioteca.';

  @override
  String timelineTotal(String duration) {
    return 'Total antes del límite de tiempo: $duration';
  }

  @override
  String timelineNumberedBlock(int number, String title) {
    return '$number. $title';
  }

  @override
  String timelineMoveUp(int number) {
    return 'Subir el bloque $number';
  }

  @override
  String timelineMoveDown(int number) {
    return 'Bajar el bloque $number';
  }

  @override
  String timelineEditBlock(int number) {
    return 'Editar bloque $number';
  }

  @override
  String timelineRemoveBlock(int number) {
    return 'Quitar bloque $number';
  }

  @override
  String get timelineReusable => 'Bloques reutilizables';

  @override
  String get timelineSavedStay =>
      'Los bloques guardados permanecen en tu biblioteca hasta que elijas uno.';

  @override
  String get timelineEditsLocal =>
      'Los cambios de aquí no modifican los bloques que ya añadiste a la línea de tiempo.';

  @override
  String get timelineNewBlock => 'Nuevo bloque';

  @override
  String get timelineNoMedia =>
      'Elige un fondo sonoro oficial de Focus en un bloque nuevo o añade audio local a tu biblioteca.';

  @override
  String timelineEditSaved(String title) {
    return 'Editar bloque guardado $title';
  }

  @override
  String timelineAddedNumber(String title, int number) {
    return 'Se añadió $title como bloque $number.';
  }

  @override
  String timelineAddSaved(String title) {
    return 'Añadir $title al orden de reproducción';
  }

  @override
  String timelineRemoveSaved(String title) {
    return 'Quitar el bloque guardado $title';
  }

  @override
  String get timelineErrorTimingMethod =>
      'Elige un solo método para programar la señal C1 para despertar.';

  @override
  String get timelineErrorMarkerOrder =>
      'Coloca el cierre después del regreso a la vigilia y su última palabra después de que empiece el cierre.';

  @override
  String get timelineErrorIncomplete =>
      'Faltan marcas de tiempo en la línea de tiempo.';

  @override
  String timelineErrorSweepLength(String title) {
    return 'El barrido de «$title» necesita 30 segundos antes de la unión y 4 segundos en el siguiente bloque.';
  }

  @override
  String timelineErrorSweepOverlap(String title) {
    return 'El barrido después de «$title» coincide con otro barrido o supera el límite de tiempo. Ajusta la línea de tiempo o desactiva el barrido.';
  }

  @override
  String get timelineErrorFinalExit =>
      'Desactiva la señal de salida del último bloque para seguir durmiendo al terminar la sesión.';

  @override
  String timelineErrorExitSweep(String title) {
    return 'La señal de salida de «$title» coincide con un barrido estéreo.';
  }

  @override
  String timelineErrorExitWaking(String title) {
    return 'La señal de salida de «$title» coincide con el regreso a la vigilia de la sesión.';
  }

  @override
  String get timelineErrorSleepBlock =>
      'El último bloque que se reproduce es Focus 20 de sueño. Elige Seguir durmiendo o añade un cierre de vigilia.';

  @override
  String get timelineErrorWakingSweep =>
      'La señal para despertar coincidiría con un barrido estéreo. Reduce su duración o desactiva el barrido.';

  @override
  String get timelineErrorFinalBlock =>
      'Añade un bloque final para la señal C1 para despertar.';

  @override
  String timelineErrorNeedTail(String duration) {
    return 'La señal C1 para despertar necesita 30 segundos después de la última palabra. Añade o permite al menos $duration segundos más, o desactiva la señal.';
  }

  @override
  String get timelineErrorC1Sleep =>
      'La señal C1 para despertar no puede sonar durante ni antes de un bloque de sueño en Focus 20. Coloca el regreso a la vigilia después de ese bloque o elige Seguir durmiendo.';

  @override
  String get timelineErrorC1Sweep =>
      'La señal C1 para despertar coincide con un barrido estéreo. Ajusta los tiempos del cierre o desactiva el barrido.';

  @override
  String get timelineErrorTooLarge =>
      'La biblioteca de líneas de tiempo es demasiado grande.';

  @override
  String get timelineErrorInvalid =>
      'Este elemento de la línea de tiempo tiene un formato no válido.';

  @override
  String get timelineErrorIdentity =>
      'El identificador de la función personal no es válido.';

  @override
  String timelinePercent(int number) {
    return '$number %';
  }

  @override
  String get timelineErrorNamedAudio =>
      'Restablece el audio que falta antes de guardar esta sesión.';

  @override
  String get timelineErrorNamedCover =>
      'Restablece la portada guardada antes de editar esta sesión.';

  @override
  String get timelineErrorNamedSize =>
      'La receta de esta sesión es demasiado grande.';

  @override
  String get timelineErrorNamedIdentity =>
      'La sesión guardada no coincide con su identificador.';

  @override
  String settingsLocationSemantics(String path) {
    return 'Ubicación: $path';
  }

  @override
  String get reminderCustomEditTitle => 'Editar prueba personalizada';

  @override
  String get reminderCustomEditorHelp =>
      'Elige una prueba segura que puedas hacer sin fuerza ni riesgo. El texto personalizado se queda en este dispositivo. Android decide si se ven los detalles de las notificaciones en la pantalla de bloqueo.';

  @override
  String get reminderCustomNameLabel => 'Nombre de la prueba';

  @override
  String get reminderCustomPromptLabel => 'Qué comprobar';

  @override
  String get reminderCustomUse => 'Usar esta prueba';

  @override
  String get reminderCustomInvalid =>
      'Escribe un nombre corto y una instrucción de una sola línea para la prueba.';

  @override
  String get backupPrepareSpaceLow =>
      'No hay suficiente espacio libre para preparar esta copia de seguridad. Libera espacio e inténtalo de nuevo.';

  @override
  String get backupSelectedSpaceLimit =>
      'Los archivos seleccionados de la copia de seguridad superan el espacio disponible para la preparación.';

  @override
  String get backupPrepareSpaceUnavailable =>
      'No se pudo comprobar el espacio para preparar esta copia de seguridad.';

  @override
  String get backupPrepareSelectedSpaceUnavailable =>
      'No se pudo comprobar el espacio para preparar los elementos seleccionados de la copia de seguridad.';

  @override
  String get backupRestoreSpaceUnavailable =>
      'No se pudo comprobar el espacio para restaurar esta copia de seguridad. Vuelve a intentar la restauración desde esta revisión.';

  @override
  String backupRestoreSpaceRetry(int extraMiB) {
    return 'No hay suficiente espacio libre para restaurar. Libera al menos $extraMiB MiB y vuelve a intentar la restauración desde esta revisión. No hace falta volver a abrir la copia de seguridad.';
  }

  @override
  String get workingMixSaved => 'Mezcla guardada en este dispositivo.';

  @override
  String get workingMixTimingInvalid =>
      'Revisa los tiempos del fragmento de voz antes de guardar.';

  @override
  String get workingMixSaveFailed => 'No se pudo guardar la mezcla.';

  @override
  String get sessionUiNeedName => 'Introduce un nombre para la sesión.';

  @override
  String get sessionUiPickerFile =>
      'El selector del sistema devolvió un archivo inesperado.';

  @override
  String get sessionUiCoverImage => 'Imagen de portada';

  @override
  String get sessionUiCoverReady =>
      'Portada lista. Aplícala o inclúyela en un ZIP de sesión.';

  @override
  String get sessionUiCoverOpenFailed =>
      'No se pudo abrir esa imagen de portada.';

  @override
  String sessionUiCompactExported(String size, String fullSize) {
    return 'Sesión compacta exportada: $size en lugar de $fullSize.';
  }

  @override
  String sessionUiFullExported(String size) {
    return 'Sesión exportada con las fuentes completas ($size). No se encontró una copia más pequeña que se pudiera verificar.';
  }

  @override
  String get sessionUiExported => 'Sesión exportada.';

  @override
  String get sessionUiRestoreSources =>
      'Restablece todas las fuentes antes de exportar la sesión actual.';

  @override
  String get sessionUiZipCoverFailed =>
      'No se pudo crear la portada de este ZIP.';

  @override
  String get sessionUiFileType => 'Sesión de OCF';

  @override
  String get sessionUiExportCancelled => 'Exportación cancelada.';

  @override
  String get sessionUiExportFailed =>
      'No se pudo terminar de exportar la sesión. Comprueba el destino y el espacio libre.';

  @override
  String get sessionUiAudioNeedBlock =>
      'Añade un bloque al orden de reproducción antes de exportar el audio.';

  @override
  String get sessionUiCoverPrepareFailed =>
      'No se pudo preparar la portada de la sesión.';

  @override
  String get sessionUiFlacType => 'Audio FLAC';

  @override
  String get sessionUiAudioCancelled => 'Exportación de audio cancelada.';

  @override
  String get sessionUiNameExists =>
      'Ya existe un archivo con ese nombre. Elige otro nombre.';

  @override
  String get sessionUiFlacSaved => 'Audio FLAC guardado.';

  @override
  String get sessionUiAudioSaveFailed => 'No se pudo guardar el audio.';

  @override
  String get sessionUiAudioExportFailed =>
      'No se pudo exportar el audio. Comprueba las fuentes y el espacio libre.';

  @override
  String get sessionUiImportCancelled => 'Importación cancelada.';

  @override
  String get sessionUiChoosePack => 'Elige un archivo de sesión JSON o ZIP.';

  @override
  String sessionUiVerifiedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos de audio verificados en esta sesión.',
      one: '1 archivo de audio verificado en esta sesión.',
    );
    return '$_temp0';
  }

  @override
  String sessionUiOrderedBlocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bloques en el orden de reproducción',
      one: '1 bloque en el orden de reproducción',
    );
    return '$_temp0';
  }

  @override
  String get sessionUiImportedCover => 'Portada de la sesión importada';

  @override
  String get sessionUiRelinkSources =>
      'Faltan fuentes. Añade los archivos correspondientes a la biblioteca para volver a vincularlas:';

  @override
  String get sessionUiNoAutoPlay =>
      'Esto abrirá la sesión sin iniciar la reproducción.';

  @override
  String get sessionUiImport => 'Importar sesión';

  @override
  String get sessionUiImportFailed =>
      'No se pudo importar esta sesión. No se reemplazó nada en tu biblioteca.';

  @override
  String get sessionUiMixRecipe =>
      'Una receta guarda los ajustes de tu mezcla. Un ZIP de sesión incluye la portada y solo el audio que elijas abajo.';

  @override
  String get sessionUiTimelineRecipe =>
      'Una receta guarda el orden de reproducción. Incluye todo el audio para reproducir el ZIP sin conexión y sin los archivos originales.';

  @override
  String get sessionUiSelectedCover => 'Portada elegida para la sesión';

  @override
  String get sessionUiGeneratedCover =>
      'Portada: generada a partir de esta sesión';

  @override
  String get sessionUiChooseCover => 'Elegir imagen de portada';

  @override
  String get sessionUiWillGenerateCover =>
      'Esta sesión usará una portada generada.';

  @override
  String get sessionUiUseGeneratedCover => 'Usar portada generada';

  @override
  String get sessionUiApply => 'Aplicar a la sesión actual';

  @override
  String get sessionUiInclude => 'Incluir este audio en el ZIP';

  @override
  String get sessionUiPreferCompact => 'Preferir un ZIP de sesión más pequeño';

  @override
  String get sessionUiCompactHelp =>
      'Copia solo los tramos usados de los fondos sonoros cuando se conserva la reproducción y se ahorra espacio. Los clips de voz y los fondos que necesitan un bucle completo quedan intactos. Déjalo desactivado para incluir los archivos completos.';

  @override
  String get sessionUiNeedFullAudio =>
      'Incluye todo el audio de la sesión para usar esta opción.';

  @override
  String get sessionUiExportJson => 'Exportar receta JSON';

  @override
  String get sessionUiExportZip => 'Exportar ZIP de sesión';

  @override
  String get sessionUiExportFlac => 'Exportar audio combinado (FLAC)';

  @override
  String get sessionUiFlacHelp =>
      'Un solo archivo de audio con la portada de la sesión. Usa un ZIP para que la sesión siga siendo editable.';

  @override
  String get sessionUiAudioCancelling => 'Cancelando la exportación de audio…';

  @override
  String get sessionUiCancelAudio => 'Cancelar exportación de audio';

  @override
  String get sessionUiOpenPack => 'Abrir receta JSON o ZIP de sesión';

  @override
  String get sessionUiWorking => 'Procesando el archivo de sesión';

  @override
  String get sessionUiRendering => 'Procesando el audio combinado';

  @override
  String get sessionUiSaveSession => 'Guardar sesión';

  @override
  String get sessionUiNamedMixFailed =>
      'No se pudo guardar la mezcla con nombre. Se conservó el borrador.';

  @override
  String get sessionUiMissingToPlay =>
      'Restablece el audio que falta para reproducir esta sesión.';

  @override
  String get sessionUiSavedMissing => 'No se encuentra esta sesión guardada.';

  @override
  String get sessionUiPlayerNotReady =>
      'El reproductor no está listo. Vuelve a intentarlo en un momento.';

  @override
  String get sessionUiNeedMixSource =>
      'Añade una fuente antes de guardar esta mezcla.';

  @override
  String get sessionUiProtectedImport =>
      'Esta sesión contiene archivos importados protegidos.';

  @override
  String get sessionUiUnsafeRemoval =>
      'Esta sesión contiene archivos que no se pudieron quitar de forma segura.';

  @override
  String get sessionUiStorageUnavailable =>
      'No está disponible el almacenamiento de sesiones guardadas.';

  @override
  String get sessionUiRecipeUnavailable =>
      'No está disponible la receta de la sesión guardada.';

  @override
  String get sessionUiUnsupportedRecipe =>
      'Receta de sesión de OCF no compatible.';

  @override
  String get sessionUiInvalidRecipe =>
      'La receta de sesión de OCF no es válida.';

  @override
  String get sessionUiInvalidZip =>
      'El ZIP de sesión de OCF no es válido o no es compatible.';

  @override
  String get sessionUiArtworkSize => 'Elige una imagen de menos de 8 MB.';

  @override
  String get sessionUiArtworkType =>
      'Elige una imagen PNG o JPEG de menos de 8 MB.';

  @override
  String get sessionUiSavedMixDuplicate =>
      'Ya existe una mezcla guardada idéntica. Cambia el nombre o los ajustes de la mezcla.';

  @override
  String get mixUiRecorded => 'Fondo sonoro grabado o grabación completa';

  @override
  String get mixUiSpoken => 'Clip de voz';

  @override
  String get mixUiGenerated => 'Sonido de fondo';

  @override
  String get mixUiSource => 'Fuente de audio';

  @override
  String mixUiLevel(String amount) {
    return 'Nivel de la capa: $amount';
  }

  @override
  String mixUiLevelMuted(String amount) {
    return 'Nivel de la capa: $amount (silenciada)';
  }

  @override
  String mixUiLayerLevel(String layer) {
    return 'Nivel: $layer';
  }

  @override
  String mixUiMute(String layer) {
    return 'Silenciar $layer';
  }

  @override
  String mixUiUnmute(String layer) {
    return 'Activar sonido de $layer';
  }

  @override
  String get mixUiOff => 'Desactivado';

  @override
  String get mixUiMissing => 'Falta la fuente';

  @override
  String get mixUiRepeatGap => 'Repetir tras una pausa';

  @override
  String get mixUiLoopWhole => 'Repetir el archivo completo';

  @override
  String get mixUiCrossfade => 'Fundido cruzado del bucle de ambiente';

  @override
  String get mixUiCrossfadeHelp =>
      'Mezcla hasta 0,2 segundos al reiniciar el bucle.';

  @override
  String get mixUiFirstClip => 'Primer clip de voz después de (segundos)';

  @override
  String get mixUiGap => 'Pausa tras el final del clip (segundos)';

  @override
  String get mixUiSecondsRange => 'De 0 a 86.400 segundos';

  @override
  String get mixUiInvalidSeconds =>
      'Introduce una cantidad de segundos válida.';

  @override
  String get mixUiInstructions =>
      'Añade archivos arriba y elige una fuente para cada capa. La capa de sonido de fondo puede reproducir ruido, lluvia u oleaje sin sustituir las otras capas. Las grabaciones completas no se separan en pistas.';

  @override
  String get mixUiNextMix =>
      'Los niveles de las capas se aplican a la próxima mezcla personalizada que reproduzcas.';

  @override
  String get mixUiLiveMix =>
      'Los niveles de las capas actualizan la mezcla que se está reproduciendo y tu borrador.';

  @override
  String get mixUiSaveDevice => 'Guardar mezcla en este dispositivo';

  @override
  String get mixUiWhite => 'blanco';

  @override
  String get mixUiPink => 'rosa';

  @override
  String get mixUiBrown => 'marrón';

  @override
  String mixUiPercent(int number) {
    return '$number %';
  }

  @override
  String mixUiPercentSpoken(int number) {
    return '$number por ciento';
  }

  @override
  String get sessionUiTrimPreview => 'Vista previa del recorte';

  @override
  String get sessionUiBedChanged =>
      'El fondo sonoro elegido o la sesión guardada cambió.';

  @override
  String get officialEnglishRecording => 'Grabación oficial en inglés';

  @override
  String get projectLinksSourceLabel => 'Código fuente de la app';

  @override
  String get projectLinksSourceDetails =>
      'Lee el código o contribuye con un cambio en GitHub.';

  @override
  String get projectLinksIssuesLabel => 'Problemas y propuestas';

  @override
  String get projectLinksIssuesDetails =>
      'Informa de un error o comenta una mejora para la app.';

  @override
  String get projectLinksDiscordDetails =>
      'Conoce a otras personas, haz preguntas y comparte ideas.';

  @override
  String get projectLinksBrowserFailed =>
      'No se pudo abrir el navegador. Copia el enlace para abrirlo por tu cuenta.';

  @override
  String get projectLinksCopied => 'Enlace copiado.';

  @override
  String get projectLinksCopyFailed =>
      'No se pudo copiar el enlace. La dirección aparece arriba.';

  @override
  String get projectLinksReport =>
      'Al informar de un error, indica la versión de la app, qué esperabas y qué ocurrió. No incluyas grabaciones privadas ni otros datos personales.';

  @override
  String projectLinksOpen(String label) {
    return 'Abrir $label';
  }

  @override
  String projectLinksCopy(String label) {
    return 'Copiar enlace: $label';
  }

  @override
  String get tourTitle => 'Recorrido breve';

  @override
  String tourGreeting(String appName) {
    return 'Te damos la bienvenida a $appName';
  }

  @override
  String get tourIntroduction =>
      'Empieza con una grabación oficial o crea tu propia sesión. No necesitas crear una cuenta.';

  @override
  String get tourPlayBody =>
      'Explora grabaciones oficiales, abre Favoritas para acceder a grabaciones, secuencias y configuraciones de Reproducción rápida guardadas o usa Reproducción rápida con bases de Focus y tu propio audio, con repetición y sonidos de fondo opcionales. Cuando esté disponible, abre Visualizador desde En reproducción. Guarda para escuchar sin conexión si quieres conservar una copia. Ajusta los niveles del audio principal y del fondo por separado. Elige un archivo de fondo personalizado o uno de los sonidos incluidos.';

  @override
  String get tourLibraryBody =>
      'Añade archivos WAV, FLAC, MP3 o M4A de tu dispositivo. Android y Linux también aceptan archivos OGG compatibles. M4A y OGG se decodifican localmente a WAV y pueden ocupar más espacio. Reutiliza grabaciones en sesiones personalizadas o afirmaciones. El audio importado y las grabaciones se quedan en este dispositivo.';

  @override
  String get tourCreateBody =>
      'Crea una secuencia con bloques reutilizables, sonidos de fondo opcionales, sonidos de transición, fundidos entre bases, un fundido final opcional y bloques en silencio con duración fija. Las bases de los bloques nuevos se repiten de forma predeterminada. Construye un recorrido Focus editable con preparación guiada, o crea y comparte tu propia función OCF personalizada. Una plantilla de función personal te permite grabar los fragmentos compartidos una sola vez para reutilizarlos.';

  @override
  String get tourSettingsBody =>
      'Elige la apariencia o el idioma de la app si está disponible. Gestiona descargas, recordatorios, copias de seguridad y exportaciones. Las versiones Preview de GitHub pueden buscar actualizaciones en Acerca de OCF; las instaladas desde una tienda se actualizan allí.';

  @override
  String get diagAndroidExitInfo =>
      'En Android 11 o posterior, la revisión de informes puede incluir los cierres recientes de OCF registrados por el sistema solo desde la última activación. No se incluyen trazas sin procesar.';

  @override
  String get diagAndroidExitHeading =>
      'Cierres recientes de la aplicación registrados por Android desde la activación:';

  @override
  String get diagAndroidExitNone =>
      'No hay cierres recientes de la aplicación que coincidan.';

  @override
  String get diagEnable => 'Activar diagnósticos';

  @override
  String get diagConsentFailed =>
      'No se pudo guardar la preferencia de diagnósticos. La recopilación está desactivada en esta sesión; comprueba el almacenamiento e inténtalo de nuevo.';

  @override
  String get diagConsentRevoked =>
      'Se desactivaron los diagnósticos. Este informe ya no está disponible.';

  @override
  String get timelineEndFadeLabel => 'Fundido al final de la secuencia';

  @override
  String get timelineEndFadeOff => 'Desactivado (final actual)';

  @override
  String get timelineEndFadeHelp =>
      'Atenúa la mezcla completa en su final natural. Los límites anticipados conservan su fundido existente. Deja espacio después de las señales de despertar, los barridos Focus y los sonidos de transición.';

  @override
  String get timelineEndFadeRange =>
      'El fundido final debe durar entre 1 y 300 segundos.';

  @override
  String get timelineEndFadeLong =>
      'El fundido final supera la duración de la secuencia.';

  @override
  String get timelineEndFadeSignalOverlap =>
      'El fundido final se superpone a una señal de despertar o un barrido Focus. Acorta el fundido o añade un bloque posterior.';

  @override
  String get timelineEndFadeTransitionOverlap =>
      'El fundido final se superpone a un sonido de transición. Acorta el fundido o añade un bloque posterior.';

  @override
  String segBedMeasuredLength(String duration) {
    return 'Duración de la base incluida: $duration';
  }

  @override
  String segBedRemainingLength(String duration) {
    return 'Disponible desde el inicio seleccionado: $duration';
  }

  @override
  String get segBedHoldLoops =>
      'La espera supera la duración de la base. Se repetirá.';

  @override
  String get segBedHoldEnds =>
      'La espera supera la duración de la base. La base terminará antes.';

  @override
  String get segBedCompactExceeds =>
      'La espera supera el audio compacto incluido. Restaura la base completa o acorta la espera si es necesario.';

  @override
  String get helpPlayFavorites =>
      'En Escuchar, abre Favoritas para ver juntas las grabaciones oficiales, las secuencias personalizadas guardadas y las favoritas de Reproducción rápida. Usa el corazón en la grabación oficial o en Crear → Sesiones guardadas para añadir o quitar una favorita. Al abrir una favorita, revisas sus detalles; no se inicia la reproducción ni se modifica la secuencia de trabajo. Las favoritas se quedan en el dispositivo y se incluyen en las categorías de copia de seguridad correspondientes.';

  @override
  String get helpTelevisionTitle => 'Android TV y Google TV';

  @override
  String get helpTelevisionNavigation =>
      'En un dispositivo Android TV o Google TV compatible, usa las flechas del mando para resaltar los controles y el botón central o de selección para activarlos. Arriba y Abajo cambian de control; Izquierda y Derecha ajustan un control de volumen o de posición enfocado. Atrás vuelve a la pantalla anterior. Si el Visualizador opcional oculta sus controles en pantalla completa, pulsa una flecha o Seleccionar para mostrarlos.';

  @override
  String get helpTelevisionStorage =>
      'Usa Escuchar para grabaciones oficiales y Reproducción rápida, y Biblioteca para elementos guardados. Descarga las grabaciones o bases Focus que quieras mientras tengas conexión y después utiliza el audio guardado sin conexión. Algunos televisores no disponen de selector de archivos del sistema ni de micrófono. Importar archivos, seleccionar archivos para copias de seguridad y grabar dependen de esas capacidades; el audio guardado o descargado sigue disponible. Usa auriculares estéreo si tu televisor los admite y realiza la Prueba estéreo antes de practicar. Una instalación para iPhone o iPad no es una app para Apple TV.';

  @override
  String get helpTimelineEndFade =>
      'El fundido al final de la secuencia atenúa suavemente toda la mezcla en su final natural. Los límites anticipados conservan su fundido existente. Deja espacio después de las señales de despertar, los barridos Focus y los sonidos de transición. Las bases de los bloques nuevos se repiten de forma predeterminada; el editor muestra la duración incluida y la disponible desde el inicio seleccionado, para que decidas si repetir o dejar que termine la base. Las opciones guardadas no cambian.';

  @override
  String get timelineLinkedEditor => 'Editor de bloques vinculados';

  @override
  String get timelineLinkedConvertHelp =>
      '¿Convertir esta secuencia en definiciones y posiciones vinculadas? Los bloques existentes quedan independientes; añade usos vinculados de forma explícita. Nada se guarda hasta guardar la secuencia.';

  @override
  String get timelineLinkedContinue => 'Continuar';

  @override
  String get timelineLinkedActive =>
      'El modo vinculado está activo. Edita el contenido, los tiempos de cada posición y las uniones en el editor de bloques vinculados.';

  @override
  String get timelineLinkedEditContent => 'Editar contenido compartido';

  @override
  String timelineLinkedSharedEdit(int count) {
    return 'Esta definición tiene $count usos vinculados. Editar su contenido cambia todos; crea una copia independiente para editar solo uno.';
  }

  @override
  String get timelineLinkedCopyPreset => 'Copiar definición de bloque guardado';

  @override
  String get timelineLinkedOrderChange => 'Cambiar el orden de reproducción';

  @override
  String timelineLinkedRemoveJoins(int count) {
    return 'Este cambio elimina $count uniones cuyas posiciones ya no son adyacentes. No se moverán automáticamente a otro par.';
  }

  @override
  String get timelineLinkedKeep => 'Conservar distribución vinculada';

  @override
  String get timelineLinkedHelp =>
      'Las definiciones contienen el contenido. Cada posición vinculada tiene su duración y señal de salida; cada par adyacente tiene su transición, fundido y barrido Focus.';

  @override
  String get timelineLinkedDefinitions => 'Definiciones de bloques';

  @override
  String get timelineLinkedNewDefinition => 'Nueva definición reutilizable';

  @override
  String timelineLinkedUses(int count) {
    return 'Usos vinculados: $count';
  }

  @override
  String get timelineLinkedAddOccurrence => 'Añadir posición vinculada';

  @override
  String get timelineLinkedDeleteDefinition => 'Eliminar definición sin uso';

  @override
  String get timelineLinkedEditTiming => 'Editar duración de la posición';

  @override
  String get timelineLinkedClone => 'Crear copia independiente';

  @override
  String timelineLinkedJoinTo(String title) {
    return 'Unión con $title';
  }

  @override
  String get timelineLinkedEditJoin => 'Editar unión';

  @override
  String get timelineLinkedInherit =>
      'Usar valor predeterminado de la secuencia';

  @override
  String get timelineLinkedExplicitFade => 'Duración específica del fundido';

  @override
  String get timelineLinkedFadeRange =>
      'De 0,25 a 10 segundos. Auto utiliza el comportamiento de unión existente.';

  @override
  String get helpLinkedTimeline =>
      'Abre el editor de bloques vinculados en Crear → Secuencia. Los bloques existentes permanecen independientes al convertirlos. Añade usos vinculados para reutilizar contenido con distintas duraciones y crea una copia independiente antes de cambiar un solo uso. Una transición se aplica solo a su par adyacente ordenado; al reordenar se puede eliminar tras confirmarlo. Los bloques nuevos con fondo se repiten por defecto; las opciones guardadas no cambian. Guarda la secuencia para conservar la disposición o exporta una sesión portátil; las versiones anteriores no admiten disposiciones vinculadas.';

  @override
  String get timelineLinkedKeepTiming => 'Conservar duración';

  @override
  String get timelineLinkedKeepJoin => 'Conservar transición';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => 'Corrige primero los campos resaltados.';

  @override
  String get fjLocalBed => 'Fondo de audio propio';

  @override
  String get fjOperationFailed =>
      'No se pudo completar esta operación del recorrido.';

  @override
  String get fjPreparationFailed =>
      'No se pudo preparar este componente. Selecciona o graba una narración local.';

  @override
  String get fjInvalidTime => 'Introduce una duración válida en segundos.';

  @override
  String get fjChoose => 'Seleccionar';

  @override
  String get fjPreparationChoice => 'Opción de preparación';

  @override
  String get fjPreparationMode => 'Modo de preparación';

  @override
  String get fjGuided => 'Narración guiada';

  @override
  String get fjSilent => 'Intervalo de silencio';

  @override
  String get fjResolveShared => 'Configurar la narración compartida exacta';

  @override
  String get fjSharedUnavailable =>
      'No hay una fuente compartida admitida para esta opción e idioma. Selecciona o graba una narración local.';

  @override
  String get fjRecordLocal => 'Grabar narración local';

  @override
  String get fjNeedsNarration =>
      'Selecciona o graba una narración para esta etapa.';

  @override
  String get fjMissingNarration => 'Falta la narración seleccionada';

  @override
  String get fjLocalNarration => 'Seleccionar o reemplazar narración local';

  @override
  String get fjGuidedDuration =>
      'Duración en segundos (vacío: sigue la narración)';

  @override
  String get fjDurationSeconds => 'Duración en segundos';

  @override
  String get fjNotSaved => 'no guardado localmente';

  @override
  String get fjUnavailableBed => 'El fondo seleccionado no está disponible';

  @override
  String get fjMoveEarlier => 'Mover antes';

  @override
  String get fjMoveLater => 'Mover después';

  @override
  String get fjRemoveHold => 'Eliminar etapa';

  @override
  String get fjLevel => 'Nivel Focus';

  @override
  String get fjSleep20 =>
      'Bloque explícito de sueño Focus 20; sin fondo Focus.';

  @override
  String get fjNoCatalogBed =>
      'No hay un fondo verificado para este nivel. Selecciona uno propio o cambia el nivel.';

  @override
  String get fjBed => 'Fondo o variante exactos';

  @override
  String get fjExperimentalAccept => 'Elijo este perfil experimental.';

  @override
  String get fjBedGain => 'Volumen del fondo';

  @override
  String get fjSweep => 'Movimiento estéreo al siguiente bloque';

  @override
  String get fjSweepEligibility =>
      'Movimiento estéreo direccional opcional, independiente del fondo. Requiere tiempo de transición suficiente.';

  @override
  String get fjHoldSeconds => 'Duración de la etapa en segundos';

  @override
  String get fjLimit => 'Límite total en segundos (cero usa todo el recorrido)';

  @override
  String get fjFade => 'Transición del fondo en segundos (vacío: automático)';

  @override
  String get fjBackground => 'Ambiente de fondo';

  @override
  String get fjNone => 'Ninguno';

  @override
  String get fjTransitionCue => 'Señal al comenzar la transición';

  @override
  String get fjEnding => 'Final';

  @override
  String get fjEndingUnchanged => 'Sin señal de despertar adicional';

  @override
  String get fjLeaveAsleep => 'Permanecer dormido';

  @override
  String get fjWakeC1 => 'Despertar con C1';

  @override
  String get fjWakingSeconds => 'Duración de la señal de despertar en segundos';

  @override
  String get fjTitle => 'Crear un recorrido Focus';

  @override
  String get fjName => 'Nombre del recorrido';

  @override
  String get fjNameRequired => 'Introduce un nombre para el recorrido.';

  @override
  String get fjPreparation => 'Preparación';

  @override
  String get fjPreparationHelp =>
      'La preparación guiada completa es la opción inicial. Selecciona una narración real o personaliza cada etapa explícitamente.';

  @override
  String get fjProgression => 'Progresión Focus sin guía';

  @override
  String get fjTarget => 'Nivel Focus de destino';

  @override
  String get fjUseProgression => 'Usar la progresión sugerida';

  @override
  String get fjAddHold => 'Añadir etapa';

  @override
  String get fjCustomLevel => 'Nivel de etapa definido por el usuario (1–99)';

  @override
  String get fjAddCustomHold => 'Añadir etapa personalizada';

  @override
  String get fjSaveDraft => 'Guardar borrador editable';

  @override
  String get fjReview => 'Revisar recorrido';

  @override
  String get fjReviewReady => 'La secuencia revisada está lista.';

  @override
  String get fjSecondsUnit => 's';

  @override
  String get fjTotal => 'Duración de reproducción';

  @override
  String get fjContinue => 'Continuar con la secuencia revisada';

  @override
  String get fjPartBodyComfort => 'Acomodarse';

  @override
  String get fjPartPreparation => 'Caja de transmutación';

  @override
  String get fjPartRelaxation => 'Relajación';

  @override
  String get fjPartResonantTuning => 'Afinación resonante';

  @override
  String get fjPartEnergyBall => 'Bola de energía';

  @override
  String get fjPartFocusTen => 'Entrada en Focus 10';

  @override
  String get fjOptionFull => 'Completa';

  @override
  String get fjOptionShort => 'Breve';

  @override
  String get fjOptionReminder => 'Recordatorio';

  @override
  String get fjOptionOff => 'Omitir';

  @override
  String get fjBackgroundWhite => 'Ruido blanco';

  @override
  String get fjBackgroundPink => 'Ruido rosa';

  @override
  String get fjBackgroundBrown => 'Ruido marrón';

  @override
  String get fjBackgroundRain => 'Lluvia';

  @override
  String get fjBackgroundOcean => 'Océano';

  @override
  String get fjCueChime => 'Campanilla';

  @override
  String get fjCueGong => 'Gong';

  @override
  String get fjJourneysTitle => 'Recorridos Focus';

  @override
  String get fjNewJourney => 'Nuevo recorrido Focus';

  @override
  String get fjImportJourney => 'Importar recorrido editable';

  @override
  String get fjExportJourney => 'Exportar receta editable';

  @override
  String get fjRemoveJourney => 'Eliminar recorrido guardado';

  @override
  String get fjConfirmRemove =>
      '¿Eliminar solo este borrador editable? El audio y las secuencias guardadas permanecerán.';

  @override
  String get fjEmptyJourneys =>
      'Aún no hay recorridos Focus editables guardados.';

  @override
  String get fjSaveImported => 'Guardar borrador importado';

  @override
  String get fjImportReview =>
      'Revisa la preparación importada y el orden Focus. El audio local debe estar disponible y verificado antes de revisar o reproducir.';

  @override
  String get fjLocalReferencesOnly =>
      'El JSON editable solo contiene opciones y referencias de audio. No incluye audio ni inicia la reproducción.';

  @override
  String get fjSaved => 'Recorrido editable guardado.';

  @override
  String get fjExported => 'Receta editable exportada.';

  @override
  String get fjCancelled => 'Operación cancelada.';

  @override
  String get fjInvalidRecipe =>
      'No se pudo leer ni guardar esta receta de recorrido editable.';

  @override
  String get fjSourceVerificationFailed =>
      'Falta una fuente de audio o ha cambiado. Restaura la fuente local exacta antes de continuar.';

  @override
  String get fjSharedChoiceUnavailable =>
      'Las tomas compartidas exactas no están listas. Graba las indicaciones que faltan o selecciona una narración local.';

  @override
  String get fjReviewInvalid =>
      'Comprueba el audio local, las tomas compartidas exactas, las duraciones, las transiciones y el final antes de revisar.';

  @override
  String fjMissingBed(int level) {
    return 'Selecciona el fondo Focus $level exacto antes de reproducir. No se sustituye por otro fondo.';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return 'Selecciona o graba narración real para $part, o elige explícitamente silencio u omisión.';
  }

  @override
  String get fjFileType => 'Receta de recorrido Focus OCF';

  @override
  String get fjCueAllJoins =>
      'La señal elegida suena en las uniones de la secuencia, incluida la preparación.';

  @override
  String get cfTitle => 'Crear una función OCF personalizada';

  @override
  String get cfShelf => 'Funciones OCF personalizadas';

  @override
  String get cfNew => 'Nueva función personalizada';

  @override
  String get cfImport => 'Importar receta de función';

  @override
  String get cfExport => 'Exportar receta de función';

  @override
  String get cfEmpty => 'Aún no hay funciones personalizadas guardadas.';

  @override
  String get cfCommunity =>
      'Función personalizada o comunitaria, no oficial de OCF.';

  @override
  String get cfTextOnly =>
      'La receta contiene tus palabras e indicaciones exactas, no grabaciones, rutas locales ni el estado de aprendizaje oficial. Revísala antes de compartirla.';

  @override
  String get cfSourceUnavailable =>
      'La plantilla inicial exacta para el idioma o la revisión de este guion no está disponible. Puedes revisar o exportar la receta de texto; no se puede grabar.';

  @override
  String get cfSaveRevision => 'Guardar esta nueva revisión por separado';

  @override
  String get cfAlreadySaved => 'Esta revisión exacta ya está guardada.';

  @override
  String get cfRevisionNotice =>
      'Esta función tiene otra revisión guardada. Guardar esta conserva las revisiones existentes.';

  @override
  String get cfRecipeSaved => 'Receta de función guardada.';

  @override
  String get cfRecipeExported => 'Receta de función exportada.';

  @override
  String get cfFileType => 'Receta JSON de función OCF personalizada';

  @override
  String get cfEdit => 'Editar el texto de la función';

  @override
  String get cfPrepare => 'Preparar grabaciones de la función personalizada';

  @override
  String get cfReview => 'Revisar función';

  @override
  String get cfName => 'Nombre de la función';

  @override
  String get cfDescription => 'Descripción (opcional)';

  @override
  String get cfCues => 'Indicaciones de la función';

  @override
  String get cfAddCue => 'Añadir indicación';

  @override
  String get cfRemoveCue => 'Eliminar indicación';

  @override
  String get cfCueRole => 'Propósito o función de la indicación';

  @override
  String get cfDisplayCue => 'Indicación mostrada';

  @override
  String get cfSpokenCue => 'Indicación pronunciada';

  @override
  String get cfPronunciation => 'Pronunciación (opcional)';

  @override
  String get cfUsedIn => 'Se utiliza en estas secciones';

  @override
  String get cfOrderedSections => 'Bloques de sesión predeterminados en orden';

  @override
  String get cfSave => 'Guardar receta de función';

  @override
  String get cfInvalidDraft =>
      'Comprueba el nombre, los tres guiones y los campos y referencias de las indicaciones.';

  @override
  String get cfFileFailed =>
      'No se pudo abrir, verificar o exportar esta receta de función. Las recetas guardadas no cambiaron.';

  @override
  String get cfSaveBeforeRecording =>
      'Guarda la receta de función revisada antes de grabar cualquier parte.';

  @override
  String get cfInvalidTake => 'Falta la grabación o no se pudo verificar';

  @override
  String get cfRefresh => 'Actualizar grabaciones';

  @override
  String get cfSaveFailed => 'No se pudo guardar la revisión de la función.';

  @override
  String get cfReadOnly => 'Revisar texto de la receta';

  @override
  String get cfScriptLanguage => 'Idioma del guion';

  @override
  String get cfImportReview =>
      'Revisa el guion exacto, la revisión de origen y las indicaciones antes de guardar. Importar nunca inicia la reproducción.';

  @override
  String get cfPreparationDefault => 'Usar la preparación guiada estándar';

  @override
  String get cfPreparationCustom =>
      'Personalizar la preparación de esta sesión';

  @override
  String get cfPreparationHelp =>
      'Los cambios sustituyen, no repiten, la preparación predeterminada. La apertura, el cuerpo y el cierre no cambian.';

  @override
  String get cfPrepReview => 'Revisar preparación';

  @override
  String get cfPrepReady => 'La preparación verificada está lista.';

  @override
  String get cfPrepUse => 'Usar preparación revisada';

  @override
  String get cfPrepSessionOnly =>
      'Esta elección solo afecta a la sesión creada; la receta de texto compartida conserva la plantilla estándar. Mantén guiada la entrada en Focus 10.';

  @override
  String get cfHelpTemplates =>
      'En Crear, elige Crear una función OCF personalizada para indicar un nombre, la apertura, el cuerpo, el cierre y las indicaciones. Revisa los bloques predeterminados, guarda la receta de texto y graba las palabras necesarias. Los textos compartidos pueden reutilizar tomas exactas aceptadas. Prepara la guía estándar o personalízala explícitamente para la sesión creada, elige archivos de Focus 10 y 11 y un final, y revisa la línea de tiempo. Las funciones personalizadas son independientes del aprendizaje oficial. Exporta o importa la receta de texto revisada desde la colección de funciones personalizadas; el audio y la sesión creada tienen opciones de exportación independientes.';

  @override
  String get fjHelpTemplates =>
      'En Crear, elige Construir un recorrido Focus. Empieza con la preparación guiada completa, ajusta cada componente y elige una sucesión ordenada de etapas Focus sin guía y sus duraciones. La narración y los archivos locales exactos deben estar disponibles antes de revisar. Los niveles no disponibles exigen un archivo propio elegido explícitamente; nunca se sustituyen por otro nivel. Guarda recorridos editables y revisa, importa o exporta la receta JSON desde su colección. Continúa desde un recorrido revisado al editor habitual de línea de tiempo. El movimiento estéreo personalizado funciona con cualquier fondo elegido; no verifica una transición de frecuencia. Los fondos descargados que coinciden con el catálogo pueden elegirse como preajustes tras verificar su identidad exacta. La preparación guiada sigue de forma predeterminada la duración de la narración seleccionada; elige deliberadamente una duración fija o vuelve a ajustar la duración a la voz para recuperar el cálculo automático. Una etapa ascendente puede incluir una narración opcional para contar y un tiempo de conteo en silencio antes de la transición o el movimiento estéreo. Graba o selecciona la narración; el texto editable no genera audio. Una etapa no puede usar a la vez esta indicación y un recordatorio periódico. Los bloques nuevos de preparación guiada preseleccionan la base exacta de Focus 10: la fuente numerada o la única variante exacta ya disponible localmente; puedes quitarla o cambiarla. Graba narración local con las palabras reales y las indicaciones de ritmo separadas. La Bola de energía es la preparación de OCF centrada en el corazón, distinta de REBAL. Las grabaciones del recorrido son narración, no afirmaciones.';

  @override
  String get fjPreparationBed => 'Fondo sonoro de preparación';

  @override
  String get fjPreparationBedHelp =>
      'Opcional: un fondo Focus del catálogo establece su nivel verificado. Un fondo propio no tiene un nivel Focus verificado. El fondo se repite bajo la narración.';

  @override
  String get fjPickNarrationFile => 'Elegir archivo de narración';

  @override
  String get fjPickBedFile => 'Elegir archivo de fondo sonoro';

  @override
  String get fjPreparationFileHelp =>
      'Los archivos elegidos se copian a la biblioteca para poder reabrir y exportar las sesiones guardadas.';

  @override
  String get fjBedSources => 'Biblioteca / preajustes Focus';

  @override
  String get fjNarrationLibrary => 'Elegir narración de la biblioteca';

  @override
  String get fjSweepNoAwakeJoin => 'El barrido necesita un bloque siguiente.';

  @override
  String get fjSweepShortJoin =>
      'El barrido requiere 30 segundos antes de la unión y 4 segundos en la etapa siguiente.';

  @override
  String get fjSweepOverlap =>
      'Este barrido se superpone al anterior. Alarga la etapa o usa una transición normal.';

  @override
  String get fjSweepReviewBlocked =>
      'Revisión en pausa: corrige los barridos estéreo destacados o usa transiciones normales.';

  @override
  String get fjUseRegularTransition => 'Usar transición normal';

  @override
  String get fjUseRegularTransitions =>
      'Usar transiciones normales para barridos incompatibles';

  @override
  String get fjUseVerifiedPreset =>
      'Usar el preajuste coincidente del catálogo (se verifica al revisar)';

  @override
  String get fjPrepDurationFit =>
      'Aumenta la duración de esta preparación o déjala en blanco para seguir la narración.';

  @override
  String get fjHoldReviewSource =>
      'Comprueba el fondo, nivel, duración y barrido de esta etapa.';

  @override
  String get segUserSweep => 'Movimiento estéreo personalizado';

  @override
  String get segUserSweepOff => 'Desactivado';

  @override
  String get segUserSweepUp => 'Movimiento ascendente';

  @override
  String get segUserSweepDown => 'Movimiento descendente';

  @override
  String get segUserSweepHelp =>
      'Textura estéreo direccional opcional, independiente del audio elegido. No es una transición de frecuencia verificada. Empieza 30 segundos antes de la unión y se desvanece en los primeros 4 segundos del bloque siguiente.';

  @override
  String get fjMatchingCatalogAudio => 'Audio coincidente del catálogo';

  @override
  String get fjLegacySelected => 'Selección anterior';

  @override
  String get fjLegacySourceHelp =>
      'Se conserva esta selección anterior, pero no se ofrece para nuevas selecciones en este campo. Sustitúyela o elimínala si no es la deseada.';

  @override
  String get fjClearNarration => 'Quitar narración seleccionada';

  @override
  String get fjClearBed => 'Quitar fondo seleccionado';

  @override
  String get audioSourceLibrary => 'Biblioteca';

  @override
  String get audioSourcePresets => 'Preajustes';

  @override
  String get audioSourceFile => 'Archivo';

  @override
  String get audioSourceChooseFile => 'Elegir archivo';

  @override
  String get audioSourceNone => 'Ninguno (sin audio)';

  @override
  String get audioSourceNotSelected => 'No se ha seleccionado audio';

  @override
  String get audioSourceLoading => 'Abriendo audio…';

  @override
  String get audioImportValidating => 'Validando el archivo…';

  @override
  String get audioImportDecoding => 'Decodificando audio localmente…';

  @override
  String get audioImportVerifying => 'Verificando el audio decodificado…';

  @override
  String get audioImportSaving => 'Guardando en la Biblioteca…';

  @override
  String get audioImportStorage =>
      'No hay espacio suficiente para el audio decodificado. Libera espacio e inténtalo de nuevo. Se conservó la selección anterior.';

  @override
  String get audioImportRoleMismatch =>
      'Este audio ya está en la Biblioteca con otra función. Elige audio para la función solicitada; se conservó la copia existente.';

  @override
  String get audioImportCancelling => 'Cancelando la importación…';

  @override
  String audioImportBytes(int amount) {
    return 'Procesados $amount MiB';
  }

  @override
  String get audioSourceFailed =>
      'No se pudo abrir el audio. Se conservó la selección anterior.';

  @override
  String get audioSourceUnavailable =>
      'No hay ninguna fuente de audio compatible disponible.';

  @override
  String get audioSourceReplace => 'Cambiar audio';

  @override
  String get audioSourceRemove => 'Quitar audio';

  @override
  String get managedSourceImportHelp =>
      'Elegir un archivo o un preajuste de grabación aquí conserva una copia local en la Biblioteca, aunque después canceles la edición. Los archivos comprimidos largos muestran el progreso local y permiten cancelar. Los mismos bytes y función reutilizan la copia verificada; no hace falta decodificar de nuevo.';

  @override
  String get localSourceTemporaryHelp =>
      'Elegir archivo reproduce el audio temporalmente sin añadirlo a la Biblioteca. La selección del archivo se borra cuando comienza la reproducción.';

  @override
  String segUserSweepNextInvalid(String block) {
    return 'Para el movimiento estéreo después de «$block», añade un bloque siguiente o desactiva el movimiento estéreo.';
  }

  @override
  String get reminderAppleInstruction =>
      'En dispositivos Apple, las notificaciones muestran solo un recordatorio general de práctica. Toca uno para abrir tus comprobaciones elegidas en OCF.';

  @override
  String get reminderAppleBedtimeHelp =>
      'Tonos breves opcionales en el horario que elijas. OCF no detecta el sueño. Se aplican los ajustes de Concentración, notificaciones y volumen del sistema. El sistema operativo puede retrasar u omitir un aviso.';

  @override
  String get reminderApplePreviewPolicy =>
      'Las muestras utilizan la salida de audio actual. Los avisos programados utilizan los ajustes de sonido y notificaciones de Apple.';

  @override
  String get reminderAppleDreamHelp =>
      'Una notificación programada con un tono breve. Se aplican los ajustes de Concentración y notificaciones; no se garantizan el momento exacto ni el sonido.';

  @override
  String get reminderAppleSchedule =>
      'Los horarios diarios, por hora y de acostarse se repiten según el reloj del dispositivo. Las comprobaciones aleatorias usan una cola limitada (hasta 60 solicitudes en total); abre OCF con regularidad para renovarla. Las notificaciones pueden llegar con OCF cerrado, según los ajustes del sistema.';

  @override
  String get reminderAppleCustomUnsupported =>
      'El audio personalizado de acostarse aún no se puede programar en Apple. No se ha aplicado esta configuración importada; la copia de seguridad y los recordatorios guardados no han cambiado.';

  @override
  String get reminderLinuxInstruction =>
      'Las notificaciones de Linux muestran un recordatorio general de práctica. Si el escritorio permite acciones, tócalo para abrir tus comprobaciones elegidas en OCF.';

  @override
  String get reminderLinuxBedtimeHelp =>
      'Recordatorios breves opcionales en el horario que elijas. OCF no detecta el sueño. El escritorio puede ignorar el sonido elegido, retrasar u omitir un aviso.';

  @override
  String get reminderLinuxPreviewPolicy =>
      'Las muestras de tonos utilizan la salida de audio actual si está disponible la utilidad local de sonido. El servicio de notificaciones del escritorio decide si los recordatorios programados emiten sonido.';

  @override
  String get reminderLinuxDreamHelp =>
      'Una notificación programada a la hora elegida. El escritorio controla la hora y el sonido; los avisos pueden perderse al cerrar sesión, suspender o apagar.';

  @override
  String get reminderLinuxSchedule =>
      'Los horarios diarios, por hora y de acostarse se repiten según el reloj local. Las comprobaciones aleatorias usan una cola limitada (hasta 60 solicitudes en total); abre OCF regularmente para renovarla. La entrega requiere una sesión de usuario activa con un servicio de notificaciones.';

  @override
  String get reminderLinuxCustomUnsupported =>
      'El audio personalizado de acostarse aún no se puede programar en Linux. Esta configuración importada no se ha aplicado; la copia de seguridad y los recordatorios guardados no han cambiado.';

  @override
  String get reminderLinuxOptIn =>
      'Guardar recordatorios activados crea temporizadores locales de usuario de systemd. OCF no tiene que permanecer abierto. Desactiva todos los recordatorios y guarda para quitar sus temporizadores, incluso antes de desinstalar. No se utiliza acceso de administrador ni red.';

  @override
  String get reminderChecksOnOpen => 'Comprobaciones al abrir un recordatorio';

  @override
  String get reminderWindowsUnavailable =>
      'Los recordatorios de práctica requieren la versión instalada de Windows Setup, registrada para notificaciones, y un servicio de notificaciones de Windows disponible. Las copias portátiles no registran recordatorios.';

  @override
  String get reminderWindowsInstruction =>
      'Las notificaciones de Windows muestran un recordatorio general de práctica. Tócalo para abrir la página de práctica correspondiente y tus comprobaciones elegidas.';

  @override
  String get reminderWindowsBedtimeHelp =>
      'Recordatorios breves opcionales en el horario elegido. OCF no detecta el sueño. Windows puede retrasar u omitir un aviso según los ajustes de energía, Concentración y notificaciones.';

  @override
  String get reminderWindowsTone =>
      'Windows determina el sonido de las notificaciones. Los tonos incluidos y personalizados de OCF no se utilizan en Windows; el tono guardado se conserva en los ajustes portátiles.';

  @override
  String get reminderWindowsDreamHelp =>
      'Una notificación de Windows programada a la hora elegida. El sistema controla el sonido y la entrega; el aviso puede perderse si el equipo está apagado.';

  @override
  String get reminderWindowsSchedule =>
      'Windows programa una cola finita de hasta 18 días, más un recordatorio de sueños único de hasta 30 días. Abre OCF regularmente para renovarla. Las notificaciones pueden llegar con OCF cerrado; Windows puede descartar avisos si el equipo estuvo apagado más allá de su ventana de entrega. Si están bloqueadas, habilita OCF en los ajustes de notificaciones de Windows y vuelve a guardar.';

  @override
  String get reminderWindowsCustomUnsupported =>
      'El audio personalizado de acostarse aún no se puede programar en Windows. Esta configuración importada no se ha aplicado; la copia de seguridad y los recordatorios guardados no han cambiado.';

  @override
  String get reminderWindowsSaving =>
      'Guardando recordatorios de Windows. Una programación extensa puede tardar un minuto o más. Espera el resultado antes de volver a guardar.';

  @override
  String get reminderLibraryToneHelp =>
      'Elige un sonido ambiental o una grabación completa independiente de la biblioteca (0,05–8 segundos, hasta 2 MiB), un tono incluido o un archivo WAV, MP3, FLAC, M4A u OGG compatible. Las tomas de narración aceptadas, las bases Focus y el audio incluido en paquetes no son fuentes válidas de la Biblioteca. OCF prepara una copia local suave para la señal; el audio de la biblioteca no cambia. La vista previa no activa los recordatorios; guarda para aplicar.';

  @override
  String get reminderLibraryToneEmpty =>
      'No hay clips cortos compatibles en la biblioteca. Puedes usar un ajuste preestablecido o elegir un archivo.';

  @override
  String get reminderBedtimePresetOnly =>
      'Esta plataforma solo admite los tonos nocturnos incluidos. Aquí no se pueden programar sonidos personalizados de la biblioteca ni archivos.';

  @override
  String get reminderLinuxSessionUnavailable =>
      'El bus de notificaciones de la sesión de usuario estándar no está disponible. No se pueden guardar nuevos horarios. Si el gestor de usuario está en ejecución, desactiva todos los recordatorios y guarda para eliminar los temporizadores existentes de OCF.';

  @override
  String get fjCountTitle =>
      'Narración de conteo ascendente antes de la transición';

  @override
  String get fjCountHelp =>
      'La narración personal opcional y el tiempo de conteo en silencio se añaden a esta etapa. La base sonora continúa; la transición llega después del conteo.';

  @override
  String get fjCountWording => 'Texto para leer (editable; sin audio generado)';

  @override
  String get fjCountWait => 'Tiempo de conteo en silencio (segundos)';

  @override
  String get fjCountPairChanged =>
      'Esta indicación de conteo ya no coincide con la transición. Desactívala y configúrala de nuevo.';

  @override
  String get fjCountIntervalConflict =>
      'Desactiva el recordatorio de intervalo o la indicación de conteo de esta etapa.';

  @override
  String get fjCountMissing =>
      'Selecciona o graba una narración local propia para esta indicación de conteo.';

  @override
  String get fjCountTooShort =>
      'Alarga esta etapa para que la indicación de conteo quepa entre las transiciones.';

  @override
  String get fjCountAdded => 'Tiempo añadido';

  @override
  String fjCountPrompt(int from, int to) {
    return 'Por favor, cuenta lentamente del $from al $to.';
  }

  @override
  String get fjRecordPreparationPacing =>
      'Guía de grabación (no leer): Lee a tu ritmo y haz pausas entre párrafos. El texto es para tu propia grabación local, no una pista oficial. El texto traducido es provisional.';

  @override
  String get fjRecordCountPacing =>
      'Guía de grabación (no leer): Di cada número despacio, con una pausa cómoda.';

  @override
  String get fjRecordTuningPacing =>
      'Guía de grabación (no leer): Deja tiempo para respirar o tararear cómodamente entre la apertura y el cierre.';

  @override
  String get fjRecordNoSource =>
      'No hay un texto de autor disponible para este idioma y opción. Graba tu propia narración; no se atribuye ningún texto fuente.';

  @override
  String get fjRecordRoleConflict =>
      'Este audio exacto ya tiene otra función en tu Biblioteca. Se conserva el borrador. Graba otra toma sin cambiar el fragmento existente.';

  @override
  String get directUpdateHistoryIncomplete =>
      'El historial completo de la actualización no está disponible; solo se muestran las notas disponibles.';

  @override
  String get directUpdateOtherNotes => 'Notas de mantenimiento y repetidas';

  @override
  String get clRecentChanges => 'Cambios recientes para usuarios';

  @override
  String directUpdateChangesSince(String version) {
    return 'Cambios desde $version';
  }
}
