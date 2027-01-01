// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get tabPlay => 'Écouter';

  @override
  String get tabLibrary => 'Bibliothèque';

  @override
  String get tabCreate => 'Créer';

  @override
  String get tabSettings => 'Paramètres';

  @override
  String get listenHeading => 'Écouter';

  @override
  String get listenDescription =>
      'Parcourez les enregistrements officiels, ouvrez les Favoris ou lancez la Lecture rapide avec votre propre audio.';

  @override
  String get checkStereo => 'Vérifier les canaux audio gauche et droit';

  @override
  String get hideStereoTip => 'Masquer le conseil stéréo';

  @override
  String get browseOfficial => 'Parcourir les enregistrements officiels';

  @override
  String get playTabPaths =>
      'Utilisez la Bibliothèque pour les fichiers audio que vous avez ajoutés, ou Créer pour composer une session personnalisée.';

  @override
  String get personalPractice => 'Pratique personnelle';

  @override
  String get affirmations => 'Affirmations';

  @override
  String get myMorning => 'Ma routine du matin';

  @override
  String get newToOcf => 'Vous découvrez OCF ?';

  @override
  String get quickTourDescription =>
      'Découvrez où écouter, créer et modifier les paramètres.';

  @override
  String get takeQuickTour => 'Faire une visite rapide';

  @override
  String get dismiss => 'Ignorer';

  @override
  String get realityChecks => 'Tests de réalité';

  @override
  String get addAudio => 'Ajouter un fichier WAV, FLAC, MP3 ou M4A';

  @override
  String get trimAudio => 'Ouvrir un fichier audio à découper';

  @override
  String get addSyntheticReference =>
      'Ajouter une référence stéréo synthétique';

  @override
  String get officialAudio => 'Audio officiel OCF';

  @override
  String get templateRecordings => 'Enregistrements de modèles';

  @override
  String get libraryEmpty =>
      'Vos fichiers audio importés ou enregistrés apparaissent ici.';

  @override
  String get createDescription =>
      'Construisez un mixage, une chronologie, un parcours Focus modifiable ou une fonction OCF personnalisée. Ouvrez des séances enregistrées ou enregistrez votre propre audio.';

  @override
  String get customMix => 'Mixage personnalisé';

  @override
  String get buildMix => 'Créer un mixage personnalisé';

  @override
  String get buildTimeline => 'Créer une chronologie de session';

  @override
  String get playLocal => 'Lire un fichier audio local ou un son de fond';

  @override
  String get buildPersonalFunction => 'Créer une Fonction personnelle';

  @override
  String get acceptedTakesTitle => 'Gérer les prises acceptées';

  @override
  String get acceptedTakesHelp =>
      'Retirez l’attribution d’une prise pour ne plus la réutiliser pour cette consigne. L’enregistrement reste dans votre Bibliothèque et les sessions qui l’utilisent déjà restent inchangées.';

  @override
  String get acceptedTakesEmpty => 'Aucune prise acceptée à gérer.';

  @override
  String get acceptedTakeUnavailable => 'Enregistrement indisponible';

  @override
  String acceptedTakePrompt(String prompt, String locale) {
    return 'Consigne : $prompt · $locale';
  }

  @override
  String get acceptedTakeWording => 'Afficher le texte enregistré';

  @override
  String get acceptedTakeUnassign => 'Retirer l’attribution de la prise';

  @override
  String get acceptedTakeUnassignTitle =>
      'Retirer l’attribution de cette prise ?';

  @override
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  ) {
    return 'Ne plus utiliser « $title » pour la consigne $prompt ($locale) ? L’enregistrement et les sessions existantes seront conservés.';
  }

  @override
  String get acceptedTakeUnassigned =>
      'Attribution de la prise retirée. Votre enregistrement et vos sessions restent inchangés.';

  @override
  String get acceptedTakeUnassignFailed =>
      'Impossible de retirer l’attribution de cette prise. Vérifiez l’attribution actuelle et réessayez.';

  @override
  String get acceptedTakeCancel => 'Annuler';

  @override
  String get acceptedTakeRetry => 'Réessayer de charger les prises acceptées';

  @override
  String get sharedVoice => 'Configurer la voix partagée';

  @override
  String get recordClip => 'Enregistrer un extrait vocal';

  @override
  String get importExportSession => 'Importer ou exporter une session';

  @override
  String get openQuickTour => 'Ouvrir la visite rapide';

  @override
  String get listeningHelp => 'Aide à l’écoute';

  @override
  String get appearance => 'Apparence';

  @override
  String get appTheme => 'Thème de l’application';

  @override
  String get systemTheme => 'Système';

  @override
  String get lightTheme => 'Clair';

  @override
  String get darkTheme => 'Sombre';

  @override
  String get themeDescription =>
      'Le thème Système suit le réglage clair ou sombre de votre appareil.';

  @override
  String get stereoCheck => 'Vérification stéréo';

  @override
  String get practiceReminders => 'Rappels de pratique';

  @override
  String get importWebsiteBackup => 'Importer une sauvegarde du site web';

  @override
  String get backupRestore => 'Sauvegarde et restauration de l’application';

  @override
  String get manageStorage => 'Gérer le stockage local';

  @override
  String get openSessionPortability =>
      'Ouvrir l’importation et l’exportation de sessions';

  @override
  String get licenses => 'Licences open source';

  @override
  String get nowPlaying => 'Lecture en cours';

  @override
  String get backToBrowsing => 'Retour à la navigation';

  @override
  String get preparingPlayback => 'Préparation de la lecture';

  @override
  String get playing => 'Lecture en cours';

  @override
  String get paused => 'En pause';

  @override
  String get stopped => 'Arrêté';

  @override
  String get timerEnded => 'Minuteur terminé';

  @override
  String get decodeFailed =>
      'Lecture interrompue. Une source n’a pas pu être décodée.';

  @override
  String get localPlayback => 'Lecture locale';

  @override
  String get localPlaybackIntro =>
      'Fichiers audio locaux, bruits stéréo, pluie et vagues de l’océan. Aucun compte ni connexion nécessaire.';

  @override
  String get importingAudio => 'Importation du fichier audio…';

  @override
  String get sessionsPortability => 'Sessions et portabilité';

  @override
  String get mixLayers => 'Mixer plusieurs pistes';

  @override
  String get saveMix => 'Enregistrer le mixage comme session nommée';

  @override
  String get repeatRecording => 'Répéter l’enregistrement entier';

  @override
  String get fadeSleep => 'Fondu de sortie avant la fin du minuteur';

  @override
  String get stop => 'Arrêter';

  @override
  String get cancel => 'Annuler';

  @override
  String get languageLabel => 'Langue de l’application';

  @override
  String get systemLanguage => 'Suivre la langue de l’appareil';

  @override
  String get languageHelp =>
      'Modifie les menus et les commandes traduites de l’application. La langue des enregistrements et le texte des commandes d’activation ne changent pas.';

  @override
  String get regularLanguageHelp =>
      'L’espagnol, le portugais brésilien, le français et le chinois simplifié comprennent des textes et des commandes provisoirement traduits pour la pratique personnelle. Les enregistrements officiels restent dans leur langue d’origine. Dans les versions Android prenant en charge les notifications localisées, les messages intégrés de lecture et de rappel suivent la langue de l’application, avec l’anglais comme langue de secours. Votre propre texte reste inchangé. Lorsque vous utilisez l’espagnol, le portugais brésilien, le français ou le chinois simplifié, vous pouvez signaler un problème de traduction depuis l’index des guides de fonctions, un guide ou un script traduit, ou l’aide à l’écoute. Rien n’est envoyé automatiquement.';

  @override
  String get languageLoadError =>
      'Impossible de lire la langue enregistrée de l’application.';

  @override
  String get languageSaveError =>
      'Impossible d’enregistrer la langue de l’application. Réessayez.';

  @override
  String get couldNotSavePreference =>
      'Impossible d’enregistrer cette préférence. Réessayez.';

  @override
  String backToDestination(String destination) {
    return 'Retour à $destination';
  }

  @override
  String savedTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prises enregistrées',
      one: '$count prise enregistrée',
    );
    return '$_temp0';
  }

  @override
  String get guideIndexTitle => 'Guides des fonctions';

  @override
  String get guideIndexButton => 'Guides et enchaînements de fonctions';

  @override
  String get guideHowTo => 'Comment utiliser cette fonction';

  @override
  String get guideStackCue =>
      'Commande d’activation sélectionnée pour l’enchaînement';

  @override
  String get guidePrimaryCue => 'Activation principale';

  @override
  String get guideSecondaryCue => 'Commande secondaire';

  @override
  String get guideStepsPending =>
      'Aucune étape d’activation n’est publiée pour cette commande.';

  @override
  String get guideStepsAbsent =>
      'Aucune étape d’activation n’est précisée. Ne déduisez pas de procédure à partir de la commande.';

  @override
  String get guideDuration => 'Utilisation et durée';

  @override
  String get guideAphantasia => 'Conseil adapté à l’aphantasie';

  @override
  String get guidePreparationTitle => 'Apprentissage de la préparation';

  @override
  String get guidePreparationFirst => 'La préparation d’abord';

  @override
  String get guideOpenPreparation => 'Ouvrir l’apprentissage de la préparation';

  @override
  String get guidePrior => 'Pratique préalable facultative';

  @override
  String get guideEnergyPrior =>
      'Si vous la connaissez déjà, vous pouvez l’utiliser pendant la pratique de la Boule d’énergie. Vous pouvez également apprendre la Boule d’énergie séparément.';

  @override
  String get guideRelated => 'Explorer les pratiques associées';

  @override
  String get guideNoRelated =>
      'Aucune pratique associée n’est répertoriée. Vous pouvez choisir celle-ci indépendamment.';

  @override
  String get guideRelatedOptional =>
      'Ces liens sont des suggestions facultatives à sens unique, et non des prérequis.';

  @override
  String get guideChains => 'Enchaînements de fonctions';

  @override
  String get guideChainDescription =>
      'Séquences facultatives. Vous pouvez utiliser l’ensemble de l’enchaînement ou choisir des pratiques individuelles. Rien ne se lance automatiquement.';

  @override
  String get guideHistory => 'Historique des modifications de la fonction';

  @override
  String guideHistoryNotes(String revision) {
    return 'Jusqu’à cinq révisions du fichier source canonique jusqu’à $revision. Les modifications plus anciennes ou de fichiers partagés ne sont pas incluses, et cet historique ne prouve pas la publication d’un nouvel enregistrement.';
  }

  @override
  String get guideNoHistory =>
      'Aucun historique de révision source n’est disponible à cette révision.';

  @override
  String get guideOpenRecordings => 'Ouvrir les enregistrements disponibles';

  @override
  String get guideNoRecordings =>
      'Aucun enregistrement publié ne figure dans le catalogue de cette application.';

  @override
  String get guideAll => 'Tous les guides de fonctions';

  @override
  String get guideEnglishProse =>
      'Certains détails du guide sont actuellement en anglais.';

  @override
  String get guideEnglishOnly =>
      'Ce guide de fonction n’est pas encore traduit. Il est affiché en anglais.';

  @override
  String guideNumberedEntry(int index, String title) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return '$indexString. $title';
  }

  @override
  String get browseHelp =>
      'Lisez le dernier enregistrement depuis la liste, ou ouvrez une session pour accéder aux éditions précédentes et à la Lecture intelligente. Conserver hors ligne enregistre une copie pour plus tard.';

  @override
  String get browseRetryFormat =>
      'Réessayer de lire la préférence de format audio';

  @override
  String get browseCatalogOpening => 'Ouverture du catalogue officiel';

  @override
  String get browseCatalogLoad => 'Charger le catalogue officiel';

  @override
  String get browseCatalogRefresh => 'Actualiser le catalogue';

  @override
  String get browseEditionDownload => 'Éditions hors ligne';

  @override
  String get browseExternalPreparationLearned =>
      'Préparation officielle Human Plus marquée comme apprise';

  @override
  String get browseSearch => 'Rechercher des sessions';

  @override
  String get browseFilter => 'Filtrer les sessions';

  @override
  String get browseSurprise => 'Surprenez-moi';

  @override
  String get browseLearnedDescription =>
      'Affiche l’édition la plus récente marquée comme apprise de chaque session.';

  @override
  String get browseUnlearnedDescription =>
      'Affiche les sessions dont la dernière édition n’est pas marquée comme apprise.';

  @override
  String get browseNoMatches =>
      'Aucune session ne correspond à cette recherche et à ce filtre.';

  @override
  String browseCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessions',
      one: '$countString session',
    );
    return '$_temp0';
  }

  @override
  String get browseBack => 'Retour aux sessions';

  @override
  String browsePlayLatest(String title) {
    return 'Lire la dernière édition de $title';
  }

  @override
  String browsePlayEdition(String title, String edition) {
    return 'Lire $title, édition $edition';
  }

  @override
  String get browseAll => 'Toutes les sessions';

  @override
  String get browseUnlearned => 'Non apprises';

  @override
  String get browseLearned => 'Apprises';

  @override
  String get browseTodo => 'À faire';

  @override
  String get browseFavorites => 'Favoris';

  @override
  String get browseNoListens => 'Aucune écoute terminée';

  @override
  String get browseListenedOnce => 'Terminée une fois';

  @override
  String get browseListenedAgain => 'Terminée au moins deux fois';

  @override
  String get detailCuesAndPractice =>
      'Commandes d’activation et façons de pratiquer';

  @override
  String get detailCues => 'Commandes d’activation';

  @override
  String get detailEditionLabel => 'Édition de l’enregistrement';

  @override
  String detailEditionIdentity(String edition, String locale, String voice) {
    return 'Édition $edition · $locale · $voice';
  }

  @override
  String get detailReadingFormat => 'Lecture du format audio préféré…';

  @override
  String detailOriginal(String format, double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Enregistrement original · $format · $sizeString Mo';
  }

  @override
  String detailFormatUnavailable(String format) {
    return 'Le format $format n’est pas disponible pour cet enregistrement. Vous pouvez choisir un autre format publié ci-dessous.';
  }

  @override
  String detailSource(String revision) {
    return 'Révision source $revision';
  }

  @override
  String get detailPlayOffline => 'Lire l’enregistrement hors ligne';

  @override
  String detailWillFetch(String format) {
    return 'La lecture téléchargera le fichier $format, sauf si vous le conservez d’abord hors ligne.';
  }

  @override
  String detailPlaySavedFormat(String format) {
    return 'Lire plutôt le fichier $format enregistré';
  }

  @override
  String detailPlayPublishedFormat(String format) {
    return 'Lire plutôt le fichier $format publié';
  }

  @override
  String detailReadTranscript(String edition) {
    return 'Lire la transcription · édition $edition';
  }

  @override
  String get detailNoTranscript =>
      'Aucune transcription vérifiée ne figure dans l’application pour cet enregistrement.';

  @override
  String get detailReleaseNotes => 'Notes de publication de l’enregistrement';

  @override
  String detailReleaseScope(String release) {
    return 'Publication audio : $release. Ces notes concernent la publication, pas nécessairement cette fonction.';
  }

  @override
  String get detailNoReleaseNotes =>
      'Aucune note de publication audio n’est disponible dans l’application pour cette édition.';

  @override
  String detailSavedFormats(String formats) {
    return 'Enregistrés sur cet appareil : $formats.';
  }

  @override
  String get detailFavorite => 'Favori';

  @override
  String get detailImportedLearned =>
      'Cette édition a été marquée comme apprise dans une bibliothèque importée.';

  @override
  String get detailClearPersonalLearned =>
      'Effacer la marque d’apprentissage de la Fonction personnelle';

  @override
  String get detailClearPersonalLearnedTitle =>
      'Effacer la marque d’apprentissage de cette Fonction personnelle ?';

  @override
  String detailClearPersonalLearnedConfirm(String title) {
    return 'Supprimer la marque d’apprentissage de la Fonction personnelle pour « $title » ? Les autres marques d’apprentissage, l’historique des écoutes, les enregistrements et les sessions seront conservés.';
  }

  @override
  String get detailClearPersonalLearnedCancel => 'Annuler';

  @override
  String get detailUnmarkLearned =>
      'Ne plus marquer cette édition comme apprise';

  @override
  String get detailMarkLearned => 'Marquer cette édition comme apprise';

  @override
  String get detailPlaybackActive =>
      'Arrêtez la session en cours pour en démarrer une autre.';

  @override
  String get detailEditableCopy => 'Créer une copie modifiable';

  @override
  String get detailSmartSettings => 'Paramètres de Lecture intelligente';

  @override
  String get detailCopyToFolder => 'Copier l’enregistrement dans un dossier';

  @override
  String get detailKeepOffline => 'Conserver hors ligne';

  @override
  String detailVerifyFormat(String format) {
    return 'Vérifier ou télécharger de nouveau le fichier $format';
  }

  @override
  String detailKeepFormat(String format) {
    return 'Conserver le fichier $format hors ligne';
  }

  @override
  String detailKeepAlternate(String format) {
    return 'Conserver plutôt le fichier $format hors ligne';
  }

  @override
  String get detailProgress => 'Progression du téléchargement officiel';

  @override
  String get transcriptTitle => 'Transcription de l’enregistrement';

  @override
  String get transcriptFailed =>
      'Impossible de charger la transcription vérifiée de cette édition. Vérifiez la connexion et réessayez. Aucune autre édition ne sera utilisée en remplacement.';

  @override
  String get transcriptRetry => 'Réessayer de charger la transcription';

  @override
  String get transcriptProgress =>
      'Chargement de la transcription correspondant à l’édition';

  @override
  String get detailCopyTitle => 'Copier l’enregistrement';

  @override
  String get detailCopyIntro =>
      'Choisissez le format de cette copie. Votre préférence de format audio ne changera pas.';

  @override
  String get detailCopyFormat => 'Format de la copie';

  @override
  String detailCopyNotPublished(String format) {
    return 'Aucun fichier $format publié pour cet enregistrement.';
  }

  @override
  String detailCopyDownloadFirst(String format) {
    return 'Téléchargez et conservez le fichier original $format pour l’écoute hors ligne, puis choisissez où le copier.';
  }

  @override
  String detailCopyWithoutConversion(String format) {
    return 'Copiez le fichier original $format sans le convertir.';
  }

  @override
  String get detailCopyChooseFolder => 'Choisir un dossier';

  @override
  String get detailCopyDownloadAndCopy => 'Télécharger et copier';

  @override
  String get offlineEditionTitle =>
      'Télécharger une édition pour l’écoute hors ligne';

  @override
  String get offlineEditionMissing =>
      'Chargez le catalogue officiel pour choisir une édition des enregistrements.';

  @override
  String get offlineEditionAndroidIntro =>
      'Vous pouvez changer d’application pendant le téléchargement de cette édition. Si Android arrête l’application ou si vous perdez la connexion, rouvrez OCF et reprenez le téléchargement de la même édition et du même format. Les enregistrements vérifiés peuvent être lus sans Internet.';

  @override
  String get offlineEditionBackgroundUnavailable =>
      'Android n’a pas pu poursuivre le téléchargement. Rouvrez OCF et reprenez-le ; les données téléchargées sont conservées.';

  @override
  String get offlineEditionIntro =>
      'Choisissez une publication à conserver dans OCF. Gardez l’application ouverte pendant le téléchargement, ou mettez-le en pause et reprenez-le plus tard. Une fois vérifiés, ses enregistrements peuvent être lus sans Internet.';

  @override
  String get offlineEditionSelector => 'Édition des enregistrements';

  @override
  String get offlineEditionFormat => 'Format des enregistrements originaux';

  @override
  String offlineEditionInventory(String format, int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString enregistrements originaux',
      one: '$countString enregistrement original',
    );
    return '$_temp0 ($format) · $size';
  }

  @override
  String offlineEditionFormatUnavailable(String format) {
    return 'Le format $format n’est pas disponible pour tous les enregistrements de cette édition. Choisissez un autre format pour la télécharger.';
  }

  @override
  String offlineEditionExtrasSize(String size) {
    return 'Lecture intelligente et transcriptions · $size';
  }

  @override
  String offlineEditionTotalSize(String size) {
    return 'Taille totale du téléchargement · $size';
  }

  @override
  String get offlineEditionTranscripts =>
      'Inclut les transcriptions publiées correspondantes lorsqu’elles sont répertoriées.';

  @override
  String get offlineEditionIncludeFocusBeds =>
      'Inclure les fonds sonores Focus pour les personnalisations hors ligne';

  @override
  String get offlineEditionFocusBedsHelp =>
      'Téléchargez une seule fois les fonds sonores Focus partagés sans narration. Vous pouvez les réutiliser dans vos sessions personnalisées, quelle que soit l’édition. Désactivez cette option pour un téléchargement plus léger, destiné uniquement à l’écoute.';

  @override
  String offlineEditionFocusBedsSize(String size) {
    return 'Fonds sonores Focus · $size (partagés entre les éditions)';
  }

  @override
  String offlineEditionFocusBedsRemaining(String size) {
    return 'Il reste $size de fonds sonores Focus à télécharger.';
  }

  @override
  String get offlineEditionFocusBedsReady =>
      'Les fonds sonores Focus sont prêts pour la personnalisation hors ligne.';

  @override
  String get offlineEditionAddFocusBeds => 'Ajouter les fonds sonores Focus';

  @override
  String offlineEditionFocusBedProgress(String level) {
    return 'Enregistrement du fond sonore Focus $level pour l’écoute hors ligne';
  }

  @override
  String get offlineEditionAddTranscripts =>
      'Ajouter les transcriptions disponibles';

  @override
  String get offlineEditionTranscriptsProgress =>
      'Enregistrement des transcriptions pour l’utilisation hors ligne';

  @override
  String get offlineEditionTranscriptsReady =>
      'Les transcriptions sont disponibles hors ligne.';

  @override
  String get offlineEditionOriginalsReady =>
      'Enregistrements originaux déjà téléchargés.';

  @override
  String get offlineEditionAddSmart => 'Ajouter la Lecture intelligente';

  @override
  String get offlineEditionIncludeSmart => 'Inclure la Lecture intelligente';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Ajoute des options de lecture hors ligne dans OCF uniquement.';

  @override
  String get offlineEditionNoMp3Smart =>
      'La Lecture intelligente en MP3 n’est pas publiée pour cette édition. Aucun fichier FLAC de Lecture intelligente ne sera téléchargé.';

  @override
  String get offlineEditionNoSmart =>
      'Cette édition ne propose aucun téléchargement de Lecture intelligente pris en charge.';

  @override
  String get offlineEditionSmartUnavailable =>
      'L’inventaire vérifié de Lecture intelligente pour cette édition n’est pas disponible dans cette version de l’application.';

  @override
  String get offlineEditionMetered =>
      'Autoriser un téléchargement sur réseau à consommation limitée';

  @override
  String get offlineEditionMeteredHelp =>
      'Désactivé par défaut. Les données mobiles peuvent être déduites de votre forfait.';

  @override
  String get offlineEditionVerified => 'Téléchargé et vérifié.';

  @override
  String get offlineEditionResume => 'Reprendre ou réparer l’édition';

  @override
  String get offlineEditionDownload => 'Télécharger cette édition';

  @override
  String get offlineEditionPause => 'Mettre le téléchargement en pause';

  @override
  String offlineEditionCopy(String format) {
    return 'Copier les enregistrements $format dans un dossier';
  }

  @override
  String offlineEditionTranscriptSize(String size) {
    return 'Transcriptions · $size';
  }

  @override
  String get offlineEditionRemoveDownload =>
      'Supprimer le téléchargement de l’édition';

  @override
  String get offlineEditionPausing =>
      'Mise en pause. Les fichiers entièrement téléchargés seront conservés.';

  @override
  String get offlineEditionPaused =>
      'En pause. Vous pouvez reprendre sans télécharger de nouveau les fichiers terminés.';

  @override
  String get offlineEditionInternet =>
      'Connectez-vous à un réseau avec accès à Internet pour continuer.';

  @override
  String get offlineEditionUnmetered =>
      'Utilisez un réseau sans limite de consommation ou choisissez Autoriser un téléchargement sur réseau à consommation limitée.';

  @override
  String offlineEditionSpace(String size) {
    return 'Espace libre insuffisant. Le téléchargement nécessite encore environ $size, plus de l’espace de travail.';
  }

  @override
  String get offlineEditionCheck =>
      'Vérification de la publication et de l’espace disponible…';

  @override
  String get offlineEditionConnectionChanged =>
      'La connexion a changé. Les fichiers entièrement téléchargés sont conservés ; reprenez sur un réseau autorisé.';

  @override
  String offlineEditionReady(String version) {
    return 'L’édition $version est prête à être utilisée hors ligne.';
  }

  @override
  String get offlineEditionFailed =>
      'Téléchargement interrompu. Vérifiez la connexion et l’espace libre, puis reprenez-le. Les fichiers entièrement téléchargés sont conservés.';

  @override
  String offlineEditionRemoveTitle(String version) {
    return 'Supprimer l’édition $version ?';
  }

  @override
  String get offlineEditionDownloadedHeading => 'Éditions téléchargées';

  @override
  String get offlineEditionRemoveHelp =>
      'Cela supprime tous les téléchargements de cette édition dans l’application, y compris les deux formats d’enregistrement ainsi que les fichiers de Lecture intelligente et les transcriptions. Les enregistrements individuels conservés hors ligne et les dossiers exportés restent inchangés. Vos sessions personnalisées, modèles, enregistrements vocaux, autres éditions et fonds sonores Focus partagés restent sur cet appareil.';

  @override
  String get offlineEditionKeep => 'Conserver';

  @override
  String get offlineEditionRemove => 'Supprimer l’édition';

  @override
  String get offlineEditionRemoved => 'Édition supprimée.';

  @override
  String get offlineEditionRemoveFailed =>
      'Impossible de supprimer cette édition. Arrêtez la lecture ou les transferts et réessayez.';

  @override
  String get offlineEditionCopyFailed =>
      'Impossible de copier l’édition. Vérifiez la destination et l’espace libre.';

  @override
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Vérification de l’enregistrement $currentString sur $totalString';
  }

  @override
  String offlineEditionTrack(int current, int total, String title) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Enregistrement $currentString sur $totalString : $title';
  }

  @override
  String get offlineEditionSmartProgress =>
      'Enregistrement de la Lecture intelligente pour l’utilisation hors ligne';

  @override
  String get offlineEditionVerifiedProgress => 'Édition vérifiée';

  @override
  String get officialStatusCheckOffline =>
      'Impossible de vérifier la copie hors ligne.';

  @override
  String get officialStatusListFailed =>
      'Impossible d’enregistrer cette modification de la liste. Réessayez.';

  @override
  String get officialStatusMissingCatalog =>
      'Aucun catalogue local n’est disponible. Essayez de charger le catalogue officiel.';

  @override
  String officialStatusCheckRelease(String format) {
    return 'Vérification de la publication et démarrage du téléchargement $format…';
  }

  @override
  String get officialStatusCheckCatalog =>
      'Vérification du catalogue officiel…';

  @override
  String officialStatusDownloading(String format) {
    return 'Téléchargement du fichier $format vérifié…';
  }

  @override
  String officialStatusSaved(String format) {
    return 'Fichier $format conservé pour l’écoute hors ligne.';
  }

  @override
  String get officialStatusCatalogCheckingGuides =>
      'Catalogue actualisé. Vérification des guides de session…';

  @override
  String get officialStatusCatalogUpdated =>
      'Catalogue et guides actualisés. Aucun fichier audio téléchargé.';

  @override
  String get officialStatusGuidesCancelled =>
      'Actualisation des guides annulée. Les guides existants ont été conservés.';

  @override
  String get officialStatusGuidesFailed =>
      'Catalogue actualisé. Impossible d’actualiser les guides de session.';

  @override
  String get officialStatusCancelled =>
      'Annulé. Les fichiers audio hors ligne existants ont été conservés.';

  @override
  String get officialStatusReleaseFailed =>
      'Impossible d’accéder à la publication officielle. Les fichiers audio hors ligne existants ont été conservés.';

  @override
  String get officialStatusReleaseInvalid =>
      'Impossible de vérifier la publication officielle. Les fichiers audio hors ligne existants ont été conservés.';

  @override
  String get officialStatusEditionInvalid =>
      'Impossible d’ouvrir les éditions hors ligne. Actualisez le catalogue officiel et réessayez.';

  @override
  String officialStatusVerifyingCopy(String format) {
    return 'Vérification du fichier $format enregistré…';
  }

  @override
  String officialStatusCopyFailed(String format) {
    return 'Impossible de copier ce fichier $format. Vérifiez la destination et l’espace libre.';
  }

  @override
  String officialStatusCopyInvalid(String format) {
    return 'Impossible de vérifier le fichier $format enregistré. Téléchargez-le de nouveau avant de le copier.';
  }

  @override
  String officialStatusCopyOne(String name, String folder) {
    return '$name copié dans $folder.';
  }

  @override
  String officialStatusCopyProgress(int count, int total) {
    return 'Copie des enregistrements : $count sur $total vérifiés';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString enregistrements copiés dans $folder.';
  }

  @override
  String officialStatusCopyPartial(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString copiés avant l’interruption de la copie. Vérifiez les fichiers hors ligne, l’accès au dossier et l’espace libre. Un fichier incomplet peut rester dans le dossier sélectionné.';
  }

  @override
  String officialStatusPreparing(String format) {
    return 'Préparation du fichier $format…';
  }

  @override
  String officialStatusSavedInvalid(String format) {
    return 'Impossible de vérifier le fichier $format enregistré. Aucun téléchargement n’a démarré.';
  }

  @override
  String officialStatusDownloadingTemporary(String format) {
    return 'Téléchargement du fichier $format uniquement pour cette lecture…';
  }

  @override
  String get officialStatusPlaybackCancelled =>
      'Téléchargement pour la lecture annulé.';

  @override
  String officialStatusPlaybackFailed(String format) {
    return 'Impossible de lire l’enregistrement $format. Vérifiez votre connexion ou choisissez un format enregistré.';
  }

  @override
  String officialStatusPlaybackInvalid(String format) {
    return 'Impossible de vérifier l’enregistrement $format. Essayez d’actualiser le catalogue ou choisissez un format enregistré.';
  }

  @override
  String get officialStatusTemplateInvalid =>
      'Impossible d’ouvrir une copie modifiable de cet enregistrement.';

  @override
  String helpTopic(String topic) {
    return 'Aide : $topic';
  }

  @override
  String get helpTitle => 'Aide à l’écoute';

  @override
  String get helpBackSettings => 'Retour aux Paramètres';

  @override
  String get helpBackArticle => 'Retour à la page d’aide précédente';

  @override
  String get helpLoadFailed => 'Impossible de lire les guides intégrés.';

  @override
  String get helpIntro =>
      'Découvrez comment écouter, utiliser la Lecture intelligente et créer des sessions dans cette application. Ces guides sont disponibles hors ligne.';

  @override
  String get helpSearch => 'Rechercher dans l’aide à l’écoute';

  @override
  String get helpReference => 'Référence OCF';

  @override
  String get helpNoMatch => 'Aucune section de guide correspondante.';

  @override
  String get helpOpenCreate => 'Ouvrir Créer';

  @override
  String get helpOpenOfficial =>
      'Parcourir les enregistrements officiels dans l’application';

  @override
  String get helpOpenStereo => 'Ouvrir la vérification stéréo';

  @override
  String get helpOpenFailed => 'Impossible d’ouvrir le site web.';

  @override
  String get helpWebsitePlayerNote =>
      'Cette référence décrit le lecteur du site web. Dans cette application, ouvrez plutôt les paramètres de Lecture intelligente depuis les détails d’un enregistrement compatible.';

  @override
  String get helpWebsiteSmartPlay =>
      'Référence de Lecture intelligente du site web';

  @override
  String get helpWebsiteOriginal => 'Ouvrir l’original sur le site web OCF';

  @override
  String get helpEnglishGuideNotice =>
      'Le texte du guide et la recherche sont actuellement en anglais.';

  @override
  String get helpTopicListen => 'premiers pas';

  @override
  String get helpTopicPlayer => 'lecture et minuteurs';

  @override
  String get helpTopicSmartPlay => 'Lecture intelligente';

  @override
  String get helpTopicOffline =>
      'enregistrements officiels et écoute hors ligne';

  @override
  String get helpTopicStereo => 'la vérification stéréo';

  @override
  String get helpTopicLibrary => 'votre Bibliothèque';

  @override
  String get helpTopicTrim => 'découpage audio';

  @override
  String get helpTopicCreate => 'mixages et chronologies';

  @override
  String get helpTopicVoices => 'enregistrement et voix réutilisables';

  @override
  String get helpTopicPractice => 'Affirmations et Ma routine du matin';

  @override
  String get helpTopicReminders => 'rappels de pratique';

  @override
  String get helpTopicReality => 'tests de réalité';

  @override
  String get helpTopicSessionFiles => 'fichiers de session et exportations';

  @override
  String get helpTopicAppBackup =>
      'sauvegarde et restauration de l’application';

  @override
  String get helpTopicWebsiteBackup =>
      'importation d’une sauvegarde du site web';

  @override
  String get reminderBack => 'Retour à la page précédente';

  @override
  String get reminderRealityPage => 'Rappels de tests de réalité';

  @override
  String get reminderTitle => 'Rappels de pratique';

  @override
  String get reminderRealityPath => 'Test de réalité';

  @override
  String get reminderPath => 'Rappels';

  @override
  String get reminderPrivacy =>
      'Tous les rappels sont facultatifs. Ils restent sur cet appareil et n’affichent pas votre texte personnel sur l’écran verrouillé.';

  @override
  String get reminderChecking => 'Vérification des rappels';

  @override
  String get reminderAndroidOnly =>
      'L’envoi des rappels est actuellement disponible sur Android.';

  @override
  String get reminderAffirmation => 'Rappel quotidien d’affirmations';

  @override
  String get reminderAffirmationTime => 'Heure des affirmations';

  @override
  String get reminderMorning => 'Rappel quotidien de Ma routine du matin';

  @override
  String get reminderMorningTime => 'Heure de Ma routine du matin';

  @override
  String get reminderReality => 'Tests de réalité';

  @override
  String get reminderSafeCheck =>
      'Choisissez un test que vous pouvez effectuer en toute sécurité là où vous êtes. Vos rappels utilisent sa consigne.';

  @override
  String get reminderChooseChecks => 'Choisir les tests de réalité';

  @override
  String get reminderChecksPer => 'Tests par notification';

  @override
  String get reminderAllChecks => 'Tous les tests sélectionnés';

  @override
  String reminderShuffle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Choisir $countString tests au hasard';
  }

  @override
  String get reminderNotificationPreview => 'Aperçu de la notification';

  @override
  String get reminderNotificationExample =>
      'Aperçu de la notification (exemple de combinaison)';

  @override
  String get reminderCadence => 'Fréquence';

  @override
  String get reminderHourly => 'Toutes les heures';

  @override
  String get reminderRandom => 'À des heures aléatoires';

  @override
  String get reminderDayStart => 'Début de la plage de tests';

  @override
  String get reminderDayEnd => 'Fin de la plage de tests';

  @override
  String get reminderRandomCount => 'Tests aléatoires par jour';

  @override
  String get reminderQuietDay =>
      'Aucun test de réalité en dehors de la plage horaire diurne sélectionnée.';

  @override
  String get reminderBedtime => 'Signaux du coucher';

  @override
  String get reminderEnableBedtime => 'Activer les signaux du coucher';

  @override
  String get reminderBedtimeHelp =>
      'Brefs signaux sonores facultatifs dans une plage horaire de votre choix. OCF ne détecte pas le sommeil. Android peut retarder ou ignorer un signal ; le volume des notifications et le mode Ne pas déranger continuent de s’appliquer.';

  @override
  String get reminderBedtimeTone => 'Son du coucher';

  @override
  String get reminderPreviewTone => 'Écouter un aperçu du son';

  @override
  String get reminderPreviewPolicy =>
      'Les aperçus utilisent le volume multimédia et la sortie audio actuelle. Les signaux programmés utilisent les paramètres de notification Android.';

  @override
  String get reminderBedtimeStart => 'Début de la plage du coucher';

  @override
  String get reminderBedtimeEnd => 'Fin de la plage du coucher';

  @override
  String get reminderInterval => 'Intervalle';

  @override
  String reminderMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutes',
      one: '$countString minute',
    );
    return '$_temp0';
  }

  @override
  String get reminderCap => 'Nombre maximal de signaux par nuit';

  @override
  String get reminderPair => 'Associer à un test (facultatif)';

  @override
  String get reminderNoPreference => 'Aucune préférence';

  @override
  String get reminderBedtimeQuiet =>
      'Le premier signal est prévu un intervalle après le début de la plage. Aucun signal n’est émis à l’heure de fin.';

  @override
  String get reminderDream => 'Rappel de rêve';

  @override
  String get reminderDreamOnce => 'Signal de rêve ponctuel';

  @override
  String get reminderDreamHelp =>
      'Émet un bref signal sonore, sans répétition ni action nécessaire pour le fermer. Les réglages de volume, de notification et du mode Ne pas déranger de votre téléphone continuent de s’appliquer.';

  @override
  String get reminderChooseDate => 'Choisir la date et l’heure';

  @override
  String get reminderDreamTone => 'Son de rêve';

  @override
  String get reminderPrecise => 'Paramètres d’alarme exacte Android';

  @override
  String get reminderDeliveryLate =>
      'Android peut envoyer les rappels ordinaires en retard.';

  @override
  String get reminderRefill =>
      'Les rappels quotidiens et les tests de réalité sont programmés jusqu’à 18 jours à l’avance. Ouvrir OCF les actualise. Android peut envoyer les rappels ordinaires en retard.';

  @override
  String get reminderSave => 'Enregistrer les rappels';

  @override
  String get reminderDeviceTone => 'Son de notification de l’appareil';

  @override
  String get reminderChime => 'Carillon doux';

  @override
  String get reminderBell => 'Cloche douce';

  @override
  String reminderPreviewing(String tone) {
    return 'Écoute de l’aperçu de $tone…';
  }

  @override
  String get reminderMuted =>
      'Le volume multimédia est coupé. Augmentez-le et réessayez Écouter un aperçu du son.';

  @override
  String get reminderPreviewFailed =>
      'Impossible de lire cet extrait. Vérifiez votre sortie audio et réessayez.';

  @override
  String reminderClockLabel(String label, String time) {
    return '$label : $time';
  }

  @override
  String get reminderOpenFailed =>
      'Impossible d’ouvrir les paramètres des rappels. Rien n’a été modifié.';

  @override
  String get reminderBedtimeOff =>
      'Les signaux du coucher sont désactivés. Les autres modifications nécessitent l’autorisation de notification pour être enregistrées.';

  @override
  String get reminderRealityOff =>
      'Test de réalité enregistré. Les rappels sont désactivés.';

  @override
  String get reminderOff => 'Les rappels sont désactivés.';

  @override
  String get reminderInexact =>
      'Enregistré. Le signal de rêve peut être retardé, sauf si vous autorisez les alarmes exactes dans les paramètres Android.';

  @override
  String get reminderSaved => 'Rappels enregistrés.';

  @override
  String get reminderSaveFailed =>
      'Impossible de programmer les rappels. Vérifiez les paramètres de notification et réessayez.';

  @override
  String get reminderAlarmSettingsFailed =>
      'Impossible d’ouvrir les paramètres d’alarme Android.';

  @override
  String get reminderClockSkipped =>
      'Cette heure locale n’existe pas en raison d’un changement d’heure. Choisissez une autre heure.';

  @override
  String get reminderInvalidDraft =>
      'Impossible d’enregistrer ces paramètres de rappel. Vérifiez vos choix et réessayez.';

  @override
  String get reminderUnsupported =>
      'Les notifications ne sont pas prises en charge dans cette version.';

  @override
  String get reminderDenied =>
      'Les notifications n’ont pas été activées. Vos paramètres précédents restent inchangés.';

  @override
  String get reminderDreamFuture =>
      'Choisissez un rappel de rêve à une date ultérieure, dans les 30 jours.';

  @override
  String get reminderShortWindow =>
      'Choisissez une plage de tests d’au moins 15 minutes, dans la même journée.';

  @override
  String get reminderRandomFit =>
      'Choisissez entre 1 et 12 tests aléatoires qui tiennent dans la plage sélectionnée.';

  @override
  String get reminderWindowAndCap =>
      'Choisissez une plage du coucher plus longue que l’intervalle, avec au maximum quatre signaux.';

  @override
  String get reminderCheckDialog => 'Tests de réalité dans les rappels';

  @override
  String get reminderCheckDialogHelp =>
      'Choisissez-en au moins un. Une notification peut afficher tous les tests sélectionnés ou une combinaison aléatoire plus restreinte.';

  @override
  String reminderManageCheck(String name) {
    return 'Gérer $name';
  }

  @override
  String get reminderEditCheck => 'Modifier';

  @override
  String get reminderRemoveCheck => 'Supprimer';

  @override
  String get reminderAddCheck => 'Ajouter un test personnalisé';

  @override
  String get reminderCancel => 'Annuler';

  @override
  String get reminderUseChecks => 'Utiliser les tests sélectionnés';

  @override
  String reminderDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String get realityCheckStandardLabel => 'Se questionner et observer';

  @override
  String get realityCheckStandardPrompt =>
      'Est-ce que je rêve ? Faites une pause et remarquez ce qui se passe autour de vous.';

  @override
  String get realityCheckFingerThroughPalmLabel => 'Doigt à travers la paume';

  @override
  String get realityCheckFingerThroughPalmPrompt =>
      'Appuyez doucement un doigt contre la paume de la main opposée. La traverse-t-il de manière inattendue ? Ne forcez jamais.';

  @override
  String get realityCheckStretchFingerLabel => 'Étirement du doigt';

  @override
  String get realityCheckStretchFingerPrompt =>
      'Tirez légèrement sur un doigt sans le plier ni forcer. Semble-t-il s’étirer de façon impossible ?';

  @override
  String get realityCheckPinchNoseLabel => 'Se pincer le nez et respirer';

  @override
  String get realityCheckPinchNosePrompt =>
      'Pincez doucement vos narines et essayez d’inspirer légèrement par le nez une fois. Relâchez immédiatement. L’air passe-t-il encore ?';

  @override
  String get realityCheckReadTwiceLabel => 'Lire deux fois';

  @override
  String get realityCheckReadTwicePrompt =>
      'Lisez une courte ligne. Détournez le regard, puis relisez-la. Quelque chose a-t-il changé ?';

  @override
  String get realityCheckCountFingersLabel => 'Compter ses doigts';

  @override
  String get realityCheckCountFingersPrompt =>
      'Regardez une main et comptez lentement vos doigts. Regardez à nouveau. Y a-t-il quelque chose d’inhabituel ?';

  @override
  String get realityCheckCheckTimeLabel => 'Vérifier deux fois l’heure';

  @override
  String get realityCheckCheckTimePrompt =>
      'Regardez une horloge, détournez le regard, puis vérifiez à nouveau. L’heure ou l’affichage ont-ils changé de manière inattendue ?';

  @override
  String get realityCheckSimpleMathLabel => 'Faire un calcul simple';

  @override
  String get realityCheckSimpleMathPrompt =>
      'Faites une addition simple de tête, puis vérifiez-la à nouveau. Le résultat reste-t-il cohérent ?';

  @override
  String get realityCheckMentalFlightLabel => 'Imaginer flotter';

  @override
  String get realityCheckMentalFlightPrompt =>
      'Les pieds au sol, imaginez que vous flottez ou volez. Remarquez ce qui se passe. Ne sautez jamais réellement.';

  @override
  String get realityCheckCheckReflectionLabel => 'Vérifier un reflet';

  @override
  String get realityCheckCheckReflectionPrompt =>
      'Si un miroir se trouve à proximité, détournez le regard puis regardez à nouveau. Quelque chose dans le reflet semble-t-il anormal ?';

  @override
  String get realityCheckPersonalTotemLabel => 'Totem personnel';

  @override
  String get realityCheckPersonalTotemPrompt =>
      'Pensez à l’objet que vous utilisez habituellement pour vos tests de réalité. A-t-il l’apparence ou le comportement attendu ?';

  @override
  String get realityCheckTraceStepsLabel => 'Retracer ses pas';

  @override
  String get realityCheckTraceStepsPrompt =>
      'Repensez à il y a quelques minutes. Que faisiez-vous et comment êtes-vous arrivé ici ?';

  @override
  String get stereoCheckTitle => 'Vérification stéréo';

  @override
  String get stereoCheckBack => 'Quitter la vérification stéréo';

  @override
  String get stereoCheckInstructions =>
      'Mettez votre casque ou vos écouteurs et réglez le volume à un niveau confortable. Écoutez chaque son à tour de rôle. Vous devriez entendre Gauche uniquement à gauche, et Droite uniquement à droite.';

  @override
  String get stereoCheckPlayLeft => 'Lire le son gauche';

  @override
  String get stereoCheckPlayRight => 'Lire le son droit';

  @override
  String get stereoCheckStop => 'Arrêter le test';

  @override
  String get stereoCheckStopped => 'Test stéréo arrêté.';

  @override
  String get stereoCheckBusy =>
      'Arrêtez la session en cours avant de tester la stéréo.';

  @override
  String get stereoCheckLeftSent =>
      'Son gauche envoyé. Vous devriez l’entendre uniquement à gauche.';

  @override
  String get stereoCheckRightSent =>
      'Son droit envoyé. Vous devriez l’entendre uniquement à droite.';

  @override
  String get stereoCheckNotStarted =>
      'Le son n’a pas démarré. Arrêtez toute lecture audio en cours et réessayez.';

  @override
  String get stereoCheckFailed =>
      'Impossible de lire le son de test. Vérifiez votre sortie audio et réessayez.';

  @override
  String get stereoCheckTroubleshooting =>
      'Si les deux sons proviennent des deux côtés, vérifiez si l’audio mono est activé. S’ils sont inversés, vérifiez comment vous portez votre casque ou vos écouteurs. Il s’agit d’un test hors ligne facultatif.';

  @override
  String get affirmationRecorderScript => 'Texte à lire (facultatif)';

  @override
  String get affirmationRecorderNoScript => 'Aucun texte à lire';

  @override
  String get affirmationRecorderMorning =>
      'Affirmations de Ma routine du matin';

  @override
  String get affirmationRecorderCustom => 'Texte personnalisé';

  @override
  String get affirmationRecorderEnterScript =>
      'Texte à lire pendant l’enregistrement';

  @override
  String get affirmationRecorderEmptyMorning =>
      'Aucune affirmation n’est disponible dans Ma routine du matin. Ajoutez-en, choisissez un texte personnalisé ou sélectionnez Aucun texte à lire.';

  @override
  String get savedSessionsTitle => 'Sessions enregistrées';

  @override
  String get savedSessionsConfirmation =>
      'Session enregistrée dans Créer → Sessions enregistrées.';

  @override
  String get savedSessionsEmpty =>
      'Aucune session nommée n’a encore été enregistrée.';

  @override
  String get savedSessionsRetry =>
      'Impossible de charger les sessions enregistrées. Réessayer';

  @override
  String get savedSessionsPlayError =>
      'Impossible de lire cette session enregistrée.';

  @override
  String get savedSessionsTimeline => 'Chronologie personnalisée';

  @override
  String get savedSessionsMix => 'Mixage personnalisé';

  @override
  String get detailMoreRecordingDetails =>
      'Plus de détails sur l’enregistrement';

  @override
  String get detailQuickUse => 'Comment utiliser la commande d’activation';

  @override
  String detailRecommendedFirst(String title) {
    return 'Recommandé en premier : $title';
  }

  @override
  String get savedSessionsManage => 'Gérer la session enregistrée';

  @override
  String get savedSessionsEdit => 'Modifier la session';

  @override
  String get savedSessionsDelete => 'Supprimer la session enregistrée';

  @override
  String savedSessionsConfirmDelete(String title) {
    return 'Supprimer « $title » ? Elle sera également retirée de Ma routine du matin. Les fichiers audio de votre Bibliothèque et votre chronologie de travail ne seront pas supprimés.';
  }

  @override
  String get savedSessionsProtected =>
      'Cette session ne possède pas de configuration locale modifiable.';

  @override
  String get savedSessionsManageError =>
      'Impossible de modifier cette session enregistrée. Rouvrez Sessions enregistrées et réessayez.';

  @override
  String get reminderCustomSound => 'Son personnalisé';

  @override
  String get reminderCustomChoose => 'Choisir un fichier sonore';

  @override
  String get reminderCustomReplace => 'Remplacer le son personnalisé';

  @override
  String get reminderCustomRemove => 'Supprimer le son personnalisé';

  @override
  String get reminderCustomMissing =>
      'Le son personnalisé enregistré est introuvable. Choisissez un son, puis enregistrez pour l’utiliser.';

  @override
  String get reminderCustomFailed =>
      'Choisissez un extrait compatible WAV, MP3, FLAC, M4A ou OGG de 8 secondes au maximum. Votre son précédent n’a pas été modifié.';

  @override
  String get reminderCustomRemovePending =>
      'Enregistrez pour supprimer le son personnalisé. D’ici là, les signaux enregistrés restent inchangés.';

  @override
  String morningPinMoveEarlier(String title) {
    return 'Déplacer $title plus tôt';
  }

  @override
  String morningPinMoveLater(String title) {
    return 'Déplacer $title plus tard';
  }

  @override
  String morningPinMoved(String title, int position) {
    return '$title déplacé à la position $position.';
  }

  @override
  String get morningPinOrderChanged =>
      'Les raccourcis de Ma routine du matin ont changé. Vérifiez l’ordre actuel et réessayez.';

  @override
  String get savedSessionsProtectedMix => 'Mixage protégé';

  @override
  String get savedMixEditTitle => 'Modifier le mixage enregistré';

  @override
  String get savedMixEditHelp =>
      'Les modifications ne s’appliquent qu’à ce mixage enregistré. Le mixage sur lequel vous travailliez et les fichiers audio de votre Bibliothèque restent inchangés.';

  @override
  String get savedMixLayerHelp =>
      'Choisissez une source pour chaque piste dans votre Bibliothèque. Les enregistrements complets ne sont pas séparés en pistes individuelles.';

  @override
  String get savedMixName => 'Nom de la session';

  @override
  String get savedMixNameRequired => 'Saisissez un nom de session.';

  @override
  String get savedMixTimer => 'Minuteur de sommeil (secondes)';

  @override
  String get savedMixTimerHelp =>
      '0 signifie aucun minuteur. Saisissez jusqu’à 86 400 secondes.';

  @override
  String get savedMixTimerInvalid =>
      'Saisissez un nombre entier entre 0 et 86 400.';

  @override
  String get savedMixSave => 'Enregistrer les modifications';

  @override
  String get savedMixCheckFields =>
      'Vérifiez les champs mis en évidence avant d’enregistrer.';

  @override
  String get savedMixSaveError =>
      'Impossible d’enregistrer ce mixage. Vos modifications sont toujours là pour que vous puissiez réessayer.';

  @override
  String get savedSessionsImportedCopy => 'Copie importée';

  @override
  String get savedSessionsRemoveImport => 'Supprimer la copie importée';

  @override
  String savedSessionsConfirmRemoveImport(String title) {
    return 'Supprimer la copie OCF de « $title » de cet appareil ? Les fichiers audio qu’elle contient et son raccourci dans Ma routine du matin seront également supprimés. Le fichier original et les autres copies ne seront pas modifiés.';
  }

  @override
  String get savedSessionsStopToRemoveImport =>
      'Arrêtez la lecture et attendez que toute importation en cours se termine avant de supprimer cette copie.';

  @override
  String get savedSessionsImportInUse =>
      'Les fichiers audio importés sont toujours utilisés';

  @override
  String savedSessionsImportInUseDetails(String title) {
    return '« $title » n’a pas été supprimé. Supprimez ou remplacez ses fichiers audio dans les éléments ci-dessous avant de réessayer.';
  }

  @override
  String get savedBedSwapAction =>
      'Remplacer le fond sonore dans toute la session';

  @override
  String savedBedSwapFrom(String title) {
    return 'Fond sonore actuel : $title';
  }

  @override
  String savedBedSwapTo(String title) {
    return 'Remplacement : $title';
  }

  @override
  String savedBedSwapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocs seront modifiés',
      one: '1 bloc sera modifié',
      zero: 'Aucun bloc ne peut être remplacé en même temps.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapBlock(int number, String title) {
    return 'Bloc $number : $title';
  }

  @override
  String savedBedSwapLinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count blocs utilisent des extraits liés. Modifiez-les séparément pour remplacer leurs fonds sonores.',
      one: '1 bloc utilise un extrait lié. Modifiez-le séparément pour remplacer son fond sonore.',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapEditBlock(int number, String title) {
    return 'Modifier le bloc $number : $title';
  }

  @override
  String savedBedSwapVoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count blocs utilisent aussi cet enregistrement comme voix. Ils auront toujours besoin du fichier original.',
      one: '1 bloc utilise aussi cet enregistrement comme voix. Il aura toujours besoin du fichier original.',
    );
    return '$_temp0';
  }

  @override
  String get savedBedSwapPicker =>
      'Choisir un fond sonore de remplacement dans la Bibliothèque';

  @override
  String get savedBedSwapNoBeds =>
      'Aucun autre fond sonore ne figure dans la Bibliothèque. Choisissez d’abord un fond sonore Focus officiel ou importez-en un.';

  @override
  String get savedBedSwapDoesNotFit =>
      'Ce fond sonore de remplacement est trop court pour la durée enregistrée du fond sonore dans ces blocs. Choisissez un fond sonore plus long.';

  @override
  String get savedBedSwapKeep =>
      'Les voix et les autres paramètres restent inchangés. Cela ne supprime aucun fichier audio de la Bibliothèque.';

  @override
  String get savedBedSwapApply => 'Remplacer et enregistrer';

  @override
  String get savedBedSwapFailed =>
      'Impossible de remplacer le fond sonore. Rouvrez la session enregistrée et réessayez.';

  @override
  String get savedBedSwapSaved =>
      'Session enregistrée actualisée. L’enregistrement original reste dans la Bibliothèque.';

  @override
  String get savedBedSwapStopPlayback =>
      'Arrêtez la lecture avant de remplacer le fond sonore.';

  @override
  String get backupFileType => 'Sauvegarde de l’application OCF';

  @override
  String get backupPrivateStorage =>
      'Le stockage privé des sauvegardes est indisponible.';

  @override
  String get backupOperationCancelled => 'Opération de sauvegarde annulée.';

  @override
  String get backupLocalBusy =>
      'Les données locales sont occupées. Terminez l’autre modification et réessayez.';

  @override
  String get backupPickerFailed =>
      'Le sélecteur de documents n’a pas pu terminer.';

  @override
  String get backupSaveUnverified =>
      'La sauvegarde enregistrée n’a pas pu être vérifiée. Ne l’utilisez pas pour migrer.';

  @override
  String get backupOperationFailed =>
      'Impossible de terminer l’opération de sauvegarde. Vérifiez l’espace de stockage disponible et réessayez.';

  @override
  String get maintenanceBackupInvalid =>
      'Impossible de vérifier cette sauvegarde. Vérifiez le fichier et examinez-le à nouveau.';

  @override
  String get backupExportCopying => 'Copie des données pour la sauvegarde';

  @override
  String get backupExportBuilding => 'Création du fichier de sauvegarde';

  @override
  String get backupExportVerifying => 'Vérification du fichier de sauvegarde';

  @override
  String get backupExportReviewing =>
      'Vérification des enregistrements et des sessions';

  @override
  String get backupPreparing =>
      'Préparation et vérification de votre sauvegarde';

  @override
  String get backupSaving =>
      'Enregistrement et vérification de votre sauvegarde';

  @override
  String get backupSaveCancelled =>
      'Enregistrement annulé. Vous pouvez choisir un autre emplacement.';

  @override
  String backupSaved(String name) {
    return '$name enregistré et vérifié.';
  }

  @override
  String get backupOpening => 'Ouverture de la sauvegarde';

  @override
  String get backupOpenCancelled => 'Ouverture annulée.';

  @override
  String get backupChooseFileType =>
      'Choisissez une sauvegarde de l’application OCF (.ocfbackup).';

  @override
  String get backupRestoring => 'Restauration des données examinées';

  @override
  String get backupStopPlayback =>
      'Arrêtez la lecture avant de restaurer une sauvegarde de l’application.';

  @override
  String get backupReopenAfterRestore =>
      'Sauvegarde restaurée. Rouvrez OCF pour actualiser les données restaurées.';

  @override
  String backupRestoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'fichiers',
      one: 'fichier',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'prises vocales réutilisables',
      one: 'prise vocale réutilisable',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'entrées de la bibliothèque',
      one: 'entrée de la bibliothèque',
    );
    return '$count $_temp0';
  }

  @override
  String get backupRestoredNoAdditions =>
      'Restauration terminée. Aucun nouvel élément n’a été ajouté.';

  @override
  String backupRestoredAdditions(String items) {
    return 'Restauration terminée. Éléments ajoutés : $items.';
  }

  @override
  String get backupOpeningSavedReview =>
      'Ouverture de l’examen de la sauvegarde enregistrée';

  @override
  String get backupChecking => 'Vérification de la sauvegarde';

  @override
  String get backupReviewingLocalChanges => 'Examen des modifications locales';

  @override
  String get backupPreparingSelected => 'Préparation des éléments sélectionnés';

  @override
  String get backupCheckingChanges =>
      'Vérification de la sauvegarde et examen des modifications';

  @override
  String get backupCareNote =>
      'Conservez une sauvegarde en dehors de l’application avant de la désinstaller ou de passer de la version Preview à la version du store, ou inversement. La sauvegarde peut contenir des extraits de votre voix, des sessions, des paramètres et des données de pratique. Elle n’inclut pas les fichiers audio officiels téléchargés.';

  @override
  String get backupExportSection => 'Sauvegarder';

  @override
  String get backupRestoreSection => 'Restaurer depuis une sauvegarde';

  @override
  String get backupAllPortable => 'Toutes les données portables';

  @override
  String get backupFullScope =>
      'Tout sélectionner inclut également votre mixage en cours, votre chronologie de travail et vos fichiers audio importés.';

  @override
  String backupSelectedCategories(String categories) {
    return 'Catégories sélectionnées : $categories.';
  }

  @override
  String get backupSettingsScope =>
      'Inclut les préférences enregistrées d’apparence, de Lecture intelligente et du site web compatibles. La langue de l’application, les préférences du Visualizer et les paramètres système Android ne sont pas inclus.';

  @override
  String backupSettingsSavedScope(String settings) {
    return 'Paramètres inclus : $settings.';
  }

  @override
  String get backupPortableAppearance => 'Apparence';

  @override
  String get backupPortableSmartPlay => 'Lecture intelligente';

  @override
  String get backupPortableWebsite => 'Préférences compatibles du site web';

  @override
  String get backupPortableWelcome => 'Message de bienvenue';

  @override
  String get backupSettingsEmpty =>
      'Aucune préférence enregistrée d’apparence ou de Lecture intelligente n’a été trouvée à inclure.';

  @override
  String get backupSettingsNotSelected =>
      'Les paramètres d’apparence et de Lecture intelligente n’ont pas été sélectionnés.';

  @override
  String get backupRestoreFullScope =>
      'Lorsqu’ils sont disponibles, restaurez les raccourcis de Ma routine du matin, le mixage et la chronologie en cours, ainsi que le reste de la sauvegarde.';

  @override
  String get atReuseVoice =>
      'Utilisez un enregistrement vocal déjà dans votre Bibliothèque, importez un fichier ou enregistrez-en un nouveau.';

  @override
  String get atImportVoice => 'Importer un enregistrement vocal';

  @override
  String get backupPrepare => 'Préparer une sauvegarde de l’application';

  @override
  String get backupSelectExport => 'Choisir les éléments à sauvegarder';

  @override
  String get backupOpen => 'Ouvrir une sauvegarde de l’application';

  @override
  String get backupSelectRestore => 'Choisir les éléments à restaurer';

  @override
  String get backupNotifyReview =>
      'M’avertir lorsque la prochaine sauvegarde peut être examinée';

  @override
  String get backupNotifyReviewHelp =>
      'Facultatif. L’alerte ne contient aucun détail de la sauvegarde. Si Android arrête l’application avant la fin de la préparation, rouvrez la sauvegarde pour réessayer.';

  @override
  String get backupRecheck => 'Vérifier de nouveau la sauvegarde enregistrée';

  @override
  String get backupDiscardingSavedReview =>
      'Abandon de l’examen de la sauvegarde enregistré';

  @override
  String get backupDiscardSavedReview =>
      'Abandonner l’examen de la sauvegarde enregistré';

  @override
  String get backupCancelPreparation => 'Annuler la préparation';

  @override
  String backupReadyToSave(int sessions, int takes) {
    return 'Prêt à enregistrer : $sessions sessions et $takes prises vocales réutilisables.';
  }

  @override
  String backupIncludedCategories(String categories) {
    return 'Catégories incluses : $categories.';
  }

  @override
  String get backupSessionsAudio =>
      'La sauvegarde peut inclure les enregistrements utilisés par ces sessions.';

  @override
  String backupMediaNotIncluded(int count) {
    return '$count références de médias n’ont pas pu être incluses.';
  }

  @override
  String get backupSaveAs => 'Enregistrer la sauvegarde sous…';

  @override
  String backupReviewName(String name) {
    return 'Examen : $name';
  }

  @override
  String get backupConflictHelp =>
      'Les fichiers et les enregistrements existants en conflit seront conservés. Seuls les ajouts examinés et les éléments compatibles sont restaurés.';

  @override
  String backupReviewCounts(int sessions, int takes) {
    return '$sessions sessions dans la sauvegarde · $takes nouvelles prises vocales réutilisables';
  }

  @override
  String backupReviewConflicts(int groups, int takes) {
    return '$groups groupes de fichiers en conflit et $takes prises en conflit conservés tels quels';
  }

  @override
  String backupReviewMediaNeeded(int count) {
    return '$count références de médias nécessitent encore leurs fichiers sources.';
  }

  @override
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts) {
    return 'Entrées de la Bibliothèque : $added nouvelles, $duplicates déjà présentes, $conflicts en conflit.';
  }

  @override
  String get backupRestoreReviewed => 'Restaurer les données examinées';

  @override
  String get backupClosingReview => 'Fermeture de l’examen de la sauvegarde';

  @override
  String get backupDiscardReview => 'Abandonner l’examen de la sauvegarde';

  @override
  String get backupCategoryVoice => 'Prises vocales réutilisables';

  @override
  String get backupCategoryAffirmations => 'Affirmations et favoris';

  @override
  String get backupCategoryLearned => 'Progression de l’apprentissage';

  @override
  String get backupCategorySessions =>
      'Sessions enregistrées et leurs fichiers audio';

  @override
  String get backupCategorySettings =>
      'Paramètres d’apparence et de Lecture intelligente';

  @override
  String get backupExportSelectionHelp =>
      'Seuls les éléments sélectionnés sont inclus dans cette sauvegarde. Les sessions enregistrées comprennent les enregistrements qu’elles utilisent lorsqu’ils sont disponibles, même si les prises vocales réutilisables ne sont pas cochées.';

  @override
  String get backupRestoreSelectionHelp =>
      'Nous vérifions d’abord la sauvegarde. Les éléments existants sont conservés. Rien n’est restauré avant votre confirmation.';

  @override
  String get backupPrepareSelected => 'Préparer la sauvegarde sélectionnée';

  @override
  String get backupChooseFile => 'Choisir un fichier de sauvegarde';

  @override
  String get backupInterruptedTitle => 'Restauration de sauvegarde interrompue';

  @override
  String get backupInterruptedHelp =>
      'OCF n’a pas pu terminer en toute sécurité la récupération d’une restauration interrompue et n’a donc pas ouvert votre bibliothèque.';

  @override
  String get backupInterruptedPreserve =>
      'Ne désinstallez pas OCF, n’effacez pas les données de l’application et ne supprimez pas la sauvegarde. Si les données de votre application se trouvent sur un disque déconnecté, reconnectez-le et rouvrez OCF. Si le problème persiste, laissez le dossier de données et la sauvegarde externe tels quels.';

  @override
  String get storageActionFailed =>
      'Impossible de terminer l’opération de stockage.';

  @override
  String get storageChecking => 'Vérification…';

  @override
  String storageBytes(String size) {
    return '$size o';
  }

  @override
  String storageKib(String size) {
    return '$size Kio';
  }

  @override
  String storageMib(String size) {
    return '$size Mio';
  }

  @override
  String get storageRemoveOfflineConfirm =>
      'Supprimer les enregistrements hors ligne ?';

  @override
  String get storageRemoveOfflineHelp =>
      'Les enregistrements épinglés individuellement seront supprimés. Les éditions complètes, les copies exportées, vos propres fichiers audio, les sessions et les paramètres seront conservés.';

  @override
  String get storageRemoveDownloads => 'Supprimer les téléchargements';

  @override
  String storageFreed(String size) {
    return '$size libérés.';
  }

  @override
  String storageFreedWithSkipped(String size, int skipped) {
    return '$size libérés. $skipped fichiers n’ont pas pu être supprimés.';
  }

  @override
  String get storageCopyDataConfirm =>
      'Copier les données de l’application vers un autre dossier ?';

  @override
  String get storageCopyDataHelp =>
      'OCF utilisera le nouveau dossier après avoir quitté et rouvert l’application. Vos données existantes restent à leur emplacement comme sauvegarde. La copie nécessite assez de place pour toutes les données de l’application, y compris les enregistrements hors ligne.';

  @override
  String get storageChooseParent => 'Choisir le dossier parent';

  @override
  String get storageTitle => 'Stockage local';

  @override
  String get storageTemporaryOfficial => 'Fichiers audio officiels temporaires';

  @override
  String get storageTemporaryHelp =>
      'Efface les lectures temporaires et les fichiers audio réutilisables de Lecture intelligente. Conserve le catalogue, les téléchargements hors ligne, vos enregistrements, les sessions et les paramètres.';

  @override
  String get storagePausedFocus => 'Téléchargements audio en pause';

  @override
  String get storageDiscardPausedFocus =>
      'Abandonner les téléchargements audio en pause';

  @override
  String get storageDiscardPausedFocusHelp =>
      'Abandonne uniquement les téléchargements inachevés d’enregistrements individuels, de fonds sonores Focus et de fichiers audio de Lecture intelligente. Le prochain téléchargement recommencera depuis le début. Les téléchargements terminés et les enregistrements personnels sont conservés.';

  @override
  String get storageClearTemporary => 'Effacer les fichiers audio temporaires';

  @override
  String get storageIndividuallyOffline =>
      'Conservés individuellement hors ligne';

  @override
  String storageEditionHelp(String tab, String catalog, String download) {
    return 'Pour supprimer ou copier une édition complète, accédez à $tab → $catalog → $download.';
  }

  @override
  String get storageOfflineHelp =>
      'Enregistrements officiels que vous avez explicitement conservés sur cet appareil.';

  @override
  String get storageRemoveOffline => 'Supprimer les téléchargements hors ligne';

  @override
  String get storageRefreshSizes => 'Actualiser les tailles de stockage';

  @override
  String get storageExportFolder => 'Dossier d’exportation des sessions';

  @override
  String get storageExportUnavailable =>
      'Ce dossier est indisponible. Enregistrer sous utilisera un autre emplacement.';

  @override
  String get storageExportHelp =>
      'Dossier suggéré pour les exportations de sessions ZIP et JSON. Vous pouvez toujours choisir un autre dossier lors de l’enregistrement. Les fichiers existants et les données de l’application ne sont pas déplacés.';

  @override
  String get storageAppleExportHelp =>
      'Sur les appareils Apple, choisissez la destination de chaque exportation dans le sélecteur Fichiers ou la boîte de dialogue Enregistrer du système. Vos fichiers existants et les données privées de l’application ne sont pas déplacés.';

  @override
  String get storageChooseExport => 'Choisir le dossier d’exportation';

  @override
  String get storageResetExport => 'Réinitialiser le dossier d’exportation';

  @override
  String get storageDataFolder => 'Dossier de données de l’application';

  @override
  String get storagePreviousFolder =>
      'Dossier précédent, conservé comme sauvegarde :';

  @override
  String get storagePendingFolder =>
      'Quittez et rouvrez OCF pour copier les données de l’application et utiliser :';

  @override
  String get storageCancelFolderChange => 'Annuler le changement de dossier';

  @override
  String get storageChooseDataFolder =>
      'Choisir le dossier de données de l’application';

  @override
  String get storageAndroidPrivateHelp =>
      'Android conserve les enregistrements, paramètres et sessions dans le stockage privé de l’application. Exportez les sessions que vous souhaitez déplacer ailleurs.';

  @override
  String get storageCheckingSemantics => 'Vérification du stockage local';

  @override
  String get storageAndroidPicker => 'Sélecteur de fichiers Android';

  @override
  String get storageSystemPicker => 'Sélecteur de fichiers du système';

  @override
  String get storageStopPlaybackTransfer =>
      'Arrêtez la lecture et attendez la fin de tous les transferts.';

  @override
  String get storageStopPlaybackBeforeClear =>
      'Arrêtez la lecture avant d’effacer les fichiers audio.';

  @override
  String get storagePlaybackStarted =>
      'La lecture a commencé ; le nettoyage a été interrompu.';

  @override
  String get storageTargetUnavailable =>
      'Le dossier sélectionné est indisponible.';

  @override
  String get storageChooseOutsideCurrent =>
      'Choisissez un dossier en dehors du dossier actuel des données de l’application.';

  @override
  String get storageCancelPendingTarget =>
      'Annulez d’abord le changement en attente avant de choisir un autre dossier.';

  @override
  String get personalDraftTitle => 'Aperçu du texte de la Fonction personnelle';

  @override
  String get personalDraftNotBundled =>
      'Aucun aperçu du texte de la Fonction personnelle n’est intégré pour cette langue.';

  @override
  String get personalDraftInvalid =>
      'Impossible de vérifier l’aperçu du texte local.';

  @override
  String get personalDraftFunctionUnavailable =>
      'Cette fonction ne dispose pas d’un aperçu du texte dans la langue sélectionnée.';

  @override
  String personalDraftGated(String reference) {
    return 'Cet aperçu du texte est indisponible. La commande vocale référencée $reference n’a pas encore satisfait aux vérifications des sources Core pour cette langue.';
  }

  @override
  String get personalDraftReadFailed =>
      'Impossible de lire les textes locaux ou les prises enregistrées. Aucune donnée n’a été modifiée.';

  @override
  String get personalDraftReadOnly =>
      'Texte provisoire uniquement. L’enregistrement et la lecture ne sont pas disponibles dans cet aperçu.';

  @override
  String personalDraftSavedTake(String section) {
    return '$section · Prise enregistrée';
  }

  @override
  String get libraryAudioKind => 'De quel type de fichier audio s’agit-il ?';

  @override
  String get libraryRoleAmbience => 'Ambiance';

  @override
  String get libraryRoleNarration => 'Narration';

  @override
  String get libraryRoleAffirmation => 'Affirmation';

  @override
  String get libraryRoleSignalBed => 'Fond sonore de signal';

  @override
  String get libraryRoleComplete => 'Enregistrement complet';

  @override
  String get libraryImportFailed =>
      'Impossible d’importer le fichier audio. Vérifiez le fichier et l’espace de stockage disponible, puis réessayez.';

  @override
  String get libraryRenamed => 'Enregistrement renommé.';

  @override
  String get libraryRenameFailed =>
      'Impossible de renommer cet enregistrement.';

  @override
  String get libraryDeleteConfirmation => 'Supprimer cet enregistrement ?';

  @override
  String libraryDeleteWarning(String title) {
    return '« $title » sera supprimé de la Bibliothèque OCF de cet appareil. Les fichiers originaux et les copies exportées ne seront pas modifiés.';
  }

  @override
  String get libraryRemoveTitle => 'Supprimer l’enregistrement';

  @override
  String get libraryDeleted => 'Enregistrement supprimé.';

  @override
  String get libraryRemoveFailed =>
      'Impossible de supprimer l’enregistrement. Rouvrez la Bibliothèque et réessayez.';

  @override
  String get libraryReferencedSessionStale =>
      'Cette session enregistrée n’est plus modifiable.';

  @override
  String get libraryOpenSessionFailed =>
      'Impossible d’ouvrir la session enregistrée.';

  @override
  String get libraryReadAudioFailed => 'Impossible de lire ce fichier audio.';

  @override
  String get libraryOpenAudioFailed => 'Impossible d’ouvrir ce fichier audio.';

  @override
  String get libraryOpenAudioRetry =>
      'Impossible d’ouvrir ce fichier audio. Vérifiez le format et l’espace disponible.';

  @override
  String get libraryStarterFailed => 'Impossible de charger le son de départ.';

  @override
  String get libraryExcerptBadge => 'Extrait';

  @override
  String libraryRecordingOptions(String title) {
    return 'Options pour $title';
  }

  @override
  String get libraryRenameMenu => 'Renommer…';

  @override
  String get libraryTrimMenu => 'Découper une copie…';

  @override
  String get libraryDeleteMenu => 'Supprimer l’enregistrement…';

  @override
  String get libraryRenameTitle => 'Renommer l’enregistrement';

  @override
  String get libraryRecordingName => 'Nom de l’enregistrement';

  @override
  String get libraryRenameAction => 'Renommer';

  @override
  String get libraryAudioInUse => 'Le fichier audio est toujours utilisé';

  @override
  String libraryAudioInUseHelp(String title) {
    return '« $title » n’a pas été supprimé. Supprimez-le ou remplacez-le dans les éléments ci-dessous, lorsque leur modification est possible.';
  }

  @override
  String get libraryEditReference => 'Modifier';

  @override
  String get libraryProtectedImport => 'Session importée protégée';

  @override
  String get libraryNotEditableHere => 'Modification impossible ici';

  @override
  String get libraryEditBlock => 'Modifier le bloc';

  @override
  String get libraryDone => 'Terminé';

  @override
  String libraryTimelineReference(String title, int number, String block) {
    return 'Chronologie en cours « $title » · Bloc $number : « $block »';
  }

  @override
  String libraryPresetReference(int number, String block) {
    return 'Bloc de construction enregistré $number : « $block »';
  }

  @override
  String get libraryUseAcceptedTake => 'une prise de modèle acceptée';

  @override
  String get libraryUseSavedMix => 'le mixage enregistré';

  @override
  String get libraryUseOpenMix => 'le mixage ouvert';

  @override
  String get libraryNameLimit =>
      'Saisissez un nom d’enregistrement de 120 caractères au maximum.';

  @override
  String get libraryImportedRenameGuard =>
      'Les fichiers audio d’une session importée ne peuvent pas être renommés.';

  @override
  String get libraryRecordingUnavailable =>
      'L’enregistrement sélectionné est indisponible.';

  @override
  String get libraryRecordingMetadataMismatch =>
      'Les métadonnées de l’enregistrement sélectionné ne correspondent pas.';

  @override
  String get libraryChooseAudioFormat =>
      'Choisissez un fichier WAV, FLAC, MP3 ou M4A (OGG sur Android et Linux).';

  @override
  String get libraryUnsupportedEncoding =>
      'Ce fichier audio est endommagé ou utilise un codec incompatible avec cet appareil. Essayez WAV, FLAC ou MP3.';

  @override
  String get libraryLocalCopyChanged =>
      'La copie locale a changé. Elle n’a pas été écrasée.';

  @override
  String get libraryAndroidPickerRetry =>
      'Le sélecteur Android n’a pas pu ouvrir le fichier sélectionné. Choisissez-le de nouveau.';

  @override
  String get libraryTelevisionPickerUnavailable =>
      'Ce téléviseur ne dispose pas de sélecteur de fichiers système. Utilisez un élément enregistré dans la bibliothèque ou un contenu audio OCF téléchargé.';

  @override
  String get libraryProtectedAudioGuard =>
      'Ce fichier audio appartient à une session importée. Ses fichiers n’ont pas été modifiés.';

  @override
  String get libraryReopenBeforeDelete =>
      'Rouvrez la Bibliothèque avant de réessayer.';

  @override
  String get libraryVerifyReferencesFailed =>
      'Impossible de vérifier les sessions ou les modèles enregistrés. Le fichier audio n’a pas été supprimé.';

  @override
  String get diagTitle => 'Diagnostics de l’application';

  @override
  String get diagCleared => 'Diagnostics effacés.';

  @override
  String get diagClearFailed =>
      'Impossible d’effacer les diagnostics enregistrés.';

  @override
  String get diagReading => 'Lecture des diagnostics';

  @override
  String get diagIntro =>
      'Les diagnostics sont désactivés par défaut. Si vous les activez, OCF conserve un petit journal local des étapes de l’application et des codes d’échec. Aucun titre, enregistrement, paramètre, chemin de fichier ni erreur brute n’y figure. Rien n’est envoyé automatiquement. Désactiver les diagnostics arrête la collecte et l’examen des rapports. Vous pouvez effacer les événements enregistrés à tout moment.';

  @override
  String get diagReview => 'Examiner le rapport de problème';

  @override
  String get diagRefresh => 'Actualiser';

  @override
  String get diagClear => 'Effacer les diagnostics';

  @override
  String get diagDiskUnavailable =>
      'Les diagnostics enregistrés sont indisponibles. Certains événements récents peuvent n’être disponibles que jusqu’à la fermeture de l’application.';

  @override
  String get diagRecent => 'Événements récents de l’application';

  @override
  String get diagEmpty => 'Aucun événement de diagnostic pour le moment.';

  @override
  String get diagScreenshotFailed =>
      'Impossible d’afficher l’aperçu de cette capture d’écran. Choisissez une image fixe PNG ou JPEG de moins de 8 Mo.';

  @override
  String get diagActionFailed =>
      'Impossible de terminer cette action. Vous pouvez sélectionner le texte du rapport ci-dessous.';

  @override
  String get diagShareUnavailable => 'Le partage Android est indisponible.';

  @override
  String get diagShareCanceled => 'Partage annulé.';

  @override
  String get diagScreenshotEncodingFailed =>
      'Impossible de préparer la capture d’écran. Retirez-la et réessayez, ou joignez-la vous-même.';

  @override
  String get diagShareOpened => 'Le menu de partage Android est ouvert.';

  @override
  String get diagShareFailed =>
      'Impossible d’ouvrir le menu de partage. Copiez le rapport ou joignez l’image vous-même.';

  @override
  String get diagCopied => 'Rapport examiné copié.';

  @override
  String get diagEmailOpened =>
      'Brouillon d’e-mail ouvert. OCF ne l’a pas envoyé.';

  @override
  String diagEmailLaunchFailed(String address) {
    return 'Impossible d’ouvrir un brouillon d’e-mail. Copiez le rapport et envoyez un e-mail à $address.';
  }

  @override
  String get diagGithubOpened =>
      'GitHub est ouvert. Collez le rapport si vous choisissez de le publier.';

  @override
  String get diagGithubFailed =>
      'Impossible d’ouvrir GitHub. Copiez le rapport et accédez à la page Issues de l’application OCF.';

  @override
  String get diagPreparing => 'Préparation du rapport';

  @override
  String get diagReviewInstructions =>
      'Examinez le rapport exact ci-dessous. Ajoutez dans votre brouillon ce qui s’est passé et omettez les informations privées. L’e-mail ouvre un brouillon. Les tickets GitHub sont publics : copiez ce rapport, puis ouvrez GitHub et collez-le uniquement si vous souhaitez le partager. OCF n’envoie et ne publie rien.';

  @override
  String get diagNoteLabel => 'Que tentiez-vous de faire ? (facultatif)';

  @override
  String get diagNoteHelp =>
      'N’incluez pas d’informations personnelles, de mots de passe ni de liens privés.';

  @override
  String get diagIncludeModel => 'Inclure la marque et le modèle de l’appareil';

  @override
  String get diagReadingModel => 'Lecture de la marque et du modèle…';

  @override
  String get diagModelUnavailable =>
      'La marque et le modèle ne sont pas disponibles sur cet appareil.';

  @override
  String get diagModelOptional =>
      'Facultatif. Désactivé sauf si vous choisissez de l’inclure.';

  @override
  String get diagReportText => 'Texte du rapport';

  @override
  String diagEmailRecipient(String address) {
    return 'E-mail à : $address';
  }

  @override
  String diagDraftSubject(String subject) {
    return 'Objet de l’e-mail et titre GitHub : $subject';
  }

  @override
  String diagGithubAddress(String address) {
    return 'GitHub : $address';
  }

  @override
  String diagGithubDraft(String body) {
    return 'Texte du brouillon GitHub : $body';
  }

  @override
  String get diagScreenshotHelp =>
      'Capture d’écran facultative : vérifiez qu’elle ne contient pas de détails personnels. Les boutons de brouillon d’e-mail et GitHub ne joignent pas d’images. Si vous voulez en ajouter une, joignez-la depuis votre appareil après avoir ouvert le brouillon.';

  @override
  String get diagChooseScreenshot => 'Afficher l’aperçu d’une capture d’écran';

  @override
  String get diagReplaceScreenshot => 'Choisir une autre capture d’écran';

  @override
  String get diagRemoveScreenshot => 'Retirer la capture d’écran';

  @override
  String get diagNoScreenshot =>
      'L’aperçu des captures d’écran dans l’application n’est pas disponible sur cette plateforme.';

  @override
  String get diagScreenshotSemantics =>
      'Capture d’écran sélectionnée, examen local uniquement';

  @override
  String get diagShareInstructions =>
      'Partager sur cet appareil ouvre le menu de partage Android avec le texte examiné et, si elle a été sélectionnée, l’image prévisualisée. Vous choisissez l’application destinataire. Elle peut conserver une copie.';

  @override
  String get diagShare => 'Partager sur cet appareil';

  @override
  String get diagCopy => 'Copier le rapport';

  @override
  String get diagEmail => 'Ouvrir le brouillon d’e-mail';

  @override
  String get diagGithub => 'Ouvrir le brouillon GitHub';

  @override
  String get diagFallback =>
      'Impossible de terminer le chargement de cet écran. Pour plus de détails, ouvrez Paramètres → À propos d’OCF → Diagnostics de l’application.';

  @override
  String get maintenanceDiagSubject => 'Problème de l’application OCF';

  @override
  String get maintenanceDiagGitHubBody =>
      'Collez ici le rapport que vous avez examiné dans OCF. Ajoutez les étapes suivies et vérifiez l’absence de détails privés avant de publier.';

  @override
  String get maintenanceDiagNotRecorded => 'Non enregistré';

  @override
  String get maintenanceDiagOther => 'Autre';

  @override
  String get maintenanceDiagWhatHappened => 'Ce qui s’est passé :';

  @override
  String get maintenanceDiagWhatExpected => 'Ce à quoi je m’attendais :';

  @override
  String get maintenanceDiagSteps => 'Étapes pour reproduire le problème :';

  @override
  String maintenanceDiagVersion(String version, String build) {
    return 'Version OCF : $version (build $build)';
  }

  @override
  String maintenanceDiagOS(String platform, String release) {
    return 'Système d’exploitation : $platform $release';
  }

  @override
  String maintenanceDiagArch(String arch) {
    return 'Architecture : $arch';
  }

  @override
  String get maintenanceDiagRecent =>
      'Événements de diagnostic récents (du plus récent au plus ancien) :';

  @override
  String get maintenanceDiagNoEvents => 'Aucun événement enregistré.';

  @override
  String maintenanceDiagNote(String note) {
    return 'Ce que je tentais de faire :\n$note\n';
  }

  @override
  String maintenanceDiagDevice(String device) {
    return 'Marque/modèle de l’appareil : $device';
  }

  @override
  String get recMicDenied =>
      'L’autorisation d’accès au microphone n’a pas été accordée. La lecture reste disponible.';

  @override
  String get recStartFailed =>
      'Impossible de démarrer l’enregistrement. Vérifiez le microphone et l’espace libre.';

  @override
  String get recFinishFailed =>
      'L’enregistrement ne s’est pas terminé correctement. Votre brouillon a été conservé.';

  @override
  String get recSpokenClip => 'Extrait vocal';

  @override
  String get recAdjustedPreview => 'Aperçu de l’enregistrement ajusté';

  @override
  String get recPreview => 'Aperçu de l’enregistrement';

  @override
  String get recDraftDidNotPlay =>
      'Ce brouillon n’a pas pu être lu correctement.';

  @override
  String get recAdjustFailed =>
      'Impossible de préparer la copie ajustée. Votre original reste inchangé.';

  @override
  String get recPlayFailed => 'Impossible de lire cet enregistrement.';

  @override
  String get recPauseFailed =>
      'Impossible de mettre en pause ou de reprendre cette écoute de contrôle.';

  @override
  String get recNameFirst => 'Donnez d’abord un nom à cet enregistrement.';

  @override
  String get recNoSignal =>
      'Aucun signal du microphone n’a été capté. Vérifiez l’accès au microphone et réessayez. Votre prise précédente reste inchangée.';

  @override
  String get recStoreBusy =>
      'Les données enregistrées sont en cours d’utilisation. Réessayez lorsque l’opération en cours sera terminée.';

  @override
  String get recSaveFailed =>
      'Impossible d’enregistrer cet enregistrement. Vérifiez l’espace libre. Le brouillon local a été conservé.';

  @override
  String get recBeforeLeaving =>
      'Arrêtez, puis enregistrez ou abandonnez votre brouillon avant de quitter.';

  @override
  String get recBackToSetup => 'Retour à la configuration de la fonction';

  @override
  String get recAffirmations => 'Enregistrer des affirmations';

  @override
  String get recPrivacyHelp =>
      'Les enregistrements restent sur cet appareil. Utilisez un casque ou des écouteurs pour l’écoute de contrôle.';

  @override
  String get recStop => 'Arrêter l’enregistrement';

  @override
  String get recRecord => 'Enregistrer';

  @override
  String get recStopAudition => 'Arrêter l’écoute de contrôle';

  @override
  String get recAudition => 'Écouter l’enregistrement de contrôle';

  @override
  String get recSave => 'Sauvegarder l’enregistrement';

  @override
  String get recAccept => 'Accepter cette prise';

  @override
  String get recRecordingLive => 'Enregistrement du microphone en cours';

  @override
  String get recClipName => 'Nom de l’extrait';

  @override
  String get recIsAffirmation => 'Cet extrait est une affirmation';

  @override
  String get recAffirmationNote =>
      'Texte de l’affirmation ou note (facultatif)';

  @override
  String get recResumeAudition => 'Reprendre l’écoute de contrôle';

  @override
  String get recPauseAudition => 'Mettre l’écoute de contrôle en pause';

  @override
  String get recProgress =>
      'Progression de l’écoute de contrôle de l’enregistrement';

  @override
  String get recStarting => 'Démarrage';

  @override
  String recProgressOf(String elapsed, String duration) {
    return '$elapsed sur $duration';
  }

  @override
  String get recStartingAudition => 'Démarrage de l’écoute de contrôle…';

  @override
  String get recAuditionComplete =>
      'Écoute de contrôle terminée. Vous pouvez accepter cette prise.';

  @override
  String get recAuditionRequired =>
      'Écoutez le brouillon jusqu’à la fin pour activer Accepter cette prise.';

  @override
  String get recOptionalAdjustments => 'Ajustements vocaux facultatifs';

  @override
  String get recAuditionAdjusted => 'Écouter le fichier audio ajusté';

  @override
  String get recOriginalAudio => 'Audio original';

  @override
  String get recReduceRumble => 'Réduire les grondements graves';

  @override
  String get recReduceRumbleHelp =>
      'Réduit le bruit de basse fréquence, pas les voix en arrière-plan.';

  @override
  String get recLevelVolume => 'Uniformiser le volume de la prise';

  @override
  String get recLevelVolumeHelp =>
      'Ajuste l’ensemble de la prise sans couper les pauses.';

  @override
  String get recReadjustHelp =>
      'Réécoutez après une modification. Si vous acceptez l’audio ajusté, l’original est également conservé dans la Bibliothèque.';

  @override
  String get recDiscard => 'Abandonner ce brouillon';

  @override
  String get recReadAloud => 'Lisez ceci à voix haute';

  @override
  String get recSmaller => 'Réduire la taille du texte';

  @override
  String get recLarger => 'Agrandir la taille du texte';

  @override
  String get pfBackCreate => 'Retour à Créer';

  @override
  String get pfBack => 'Retour';

  @override
  String get pfBackSetup => 'Retour à la configuration de la fonction';

  @override
  String get pfTitle => 'Fonction personnelle';

  @override
  String get pfCustom => 'Fonction personnalisée';

  @override
  String get pfLoadFailed =>
      'Impossible de charger les consignes ou les enregistrements locaux. Vos éléments enregistrés n’ont pas été modifiés.';

  @override
  String get pfRoleConflict =>
      'Ce fichier est déjà dans la Bibliothèque avec un autre rôle.';

  @override
  String get pfImportFailed => 'Impossible d’importer ce fichier audio local.';

  @override
  String get pfChooseOptions =>
      'Terminez la sélection des fonds sonores et confirmez vos choix de fin et de préparation.';

  @override
  String get pfChooseBeds =>
      'Choisissez des fonds sonores locaux utilisables pour les Focus 10 et 11.';

  @override
  String get pfChoosePremix =>
      'Choisissez un enregistrement de préparation prémixé.';

  @override
  String get pfTimingOverlap =>
      'Une phrase parlée dépasse la limite d’un bloc modifiable.';

  @override
  String get pfUnknownSection => 'Section de session OCF inconnue.';

  @override
  String get pfRequiresOwnPrep =>
      'Enregistrez la préparation pour cette fonction afin de conserver l’ordre de ses exercices guidés.';

  @override
  String get pfNeedsSleep => 'Rester endormi nécessite la phase de sommeil.';

  @override
  String get pfPremixDoesNotFit =>
      'La préparation prémixée sélectionnée ne tient pas dans la durée prévue.';

  @override
  String get pfTimingLinks =>
      'Le plan de la Fonction personnelle contient des liens de synchronisation rompus.';

  @override
  String get pfMissingTake => 'Une prise vocale requise est manquante.';

  @override
  String get pfTakesOverlap =>
      'Les prises enregistrées se chevauchent ou dépassent la limite de la chronologie.';

  @override
  String get pfInvalidName => 'Utilisez un nom de 1 à 120 caractères.';

  @override
  String get pfInvalidAudio =>
      'Sélectionnez un fichier audio dans la Bibliothèque.';

  @override
  String get pfInvalidTime =>
      'Réglez une durée comprise entre zéro et 24 heures.';

  @override
  String get pfInvalidLevels => 'Réglez les niveaux audio entre zéro et 100 %.';

  @override
  String get pfInvalidBlock =>
      'Choisissez un fond sonore et une durée, ou ajoutez une voix de longueur adaptée.';

  @override
  String pfVoicePastEnd(String title) {
    return 'Un extrait vocal dépasse la fin de « $title ».';
  }

  @override
  String get pfAssembleFailed => 'Impossible d’assembler cette session.';

  @override
  String get pfRetry => 'Réessayer';

  @override
  String get pfAcceptedTake => 'Prise acceptée prête';

  @override
  String get pfNeedsTake => 'Prise nécessaire';

  @override
  String get pfSetupHelp =>
      'Enregistrez une seule fois les paroles partagées. Chaque fonction conserve sa propre introduction, sa partie principale et sa conclusion. Tout reste sur cet appareil.';

  @override
  String pfSeedHelp(String title) {
    return 'Personnalisation à partir de $title. Utilisez vos propres enregistrements et fonds sonores. Cela ne modifie pas l’enregistrement officiel.';
  }

  @override
  String get pfTemplate => 'Modèle de fonction';

  @override
  String get pfSessionName => 'Nom de la session';

  @override
  String pfFocusBed(int level) {
    return 'Fond sonore Focus $level';
  }

  @override
  String pfImportFocus(int level) {
    return 'Importer un fond sonore Focus $level';
  }

  @override
  String get pfEnding => 'Fin de la session';

  @override
  String get pfSleepWake =>
      'Renforcement pendant le sommeil, puis retour à l’état d’éveil';

  @override
  String get pfWakeOnly => 'Retour à l’état d’éveil sans sommeil';

  @override
  String get pfLeaveAsleep => 'Rester endormi';

  @override
  String get pfSleepConfirm =>
      'J’ai vérifié que la conclusion de la fonction convient au sommeil';

  @override
  String get pfSleepHelp =>
      'La conclusion est toujours lue, mais le retour à l’état d’éveil et le signal C1 ne sont pas lus.';

  @override
  String get pfPremix => 'Utiliser plutôt une préparation prémixée';

  @override
  String get pfPremixHelp =>
      'Choisissez uniquement un extrait de préparation qui se termine en Focus 10. N’utilisez pas une session complète avec un retour à l’état d’éveil. Cela remplace la phase d’installation jusqu’au décompte du Focus 10, et non le reste de la narration partagée.';

  @override
  String get pfPrepExcerpt => 'Extrait de préparation';

  @override
  String get pfImportPrep => 'Importer un extrait de préparation';

  @override
  String get pfPremixConfirm =>
      'L’extrait se termine en Focus 10 sans retour à l’état d’éveil';

  @override
  String get pfUsePrompts =>
      'Utiliser les consignes de préparation enregistrées';

  @override
  String pfReadyCount(int ready, int total) {
    return '$ready prises requises prêtes sur $total';
  }

  @override
  String pfPracticeCount(int ready, int total) {
    return 'Pratique guidée propre à la fonction ($ready/$total)';
  }

  @override
  String pfSharedCount(int ready, int total) {
    return 'Paroles partagées réutilisables ($ready/$total)';
  }

  @override
  String get pfReview => 'Examiner dans la chronologie';

  @override
  String get pfChoose => 'Choisir une fonction';

  @override
  String get pfSearch => 'Rechercher des fonctions';

  @override
  String get pfNoMatch => 'Aucune fonction correspondante';

  @override
  String get pfWordingHelp =>
      'Modifiez le texte avant d’enregistrer. Les modifications correspondent uniquement aux enregistrements acceptés pour ces mots exacts.';

  @override
  String get pfWords => 'Texte à lire';

  @override
  String get pfRestore => 'Rétablir le texte OCF';

  @override
  String pfAcceptedWords(String title) {
    return 'Charger le texte précédemment accepté : $title';
  }

  @override
  String get pfUseWords => 'Utiliser ce texte';

  @override
  String get pfOpenRecorder => 'Ouvrir l’enregistreur';

  @override
  String get pfOpener => 'Introduction de la fonction';

  @override
  String get pfBody => 'Partie principale de la fonction';

  @override
  String get pfCloser => 'Conclusion de la fonction';

  @override
  String get pfLabelBodyComfort => 'Confort corporel';

  @override
  String get pfLabelFocus10Approach => 'Approche du Focus 10';

  @override
  String get pfLabelFocus10Ready => 'Focus 10 prêt';

  @override
  String get pfLabelFocus10ReturnReady => 'Retour au Focus 10 prêt';

  @override
  String get pfLabelFocus11Close => 'Fermeture du Focus 11';

  @override
  String get pfLabelFocus11ClosePrepare =>
      'Préparation à la fermeture du Focus 11';

  @override
  String get pfLabelFocus11Closed => 'Focus 11 fermé';

  @override
  String get pfLabelFocus11Open => 'Ouverture du Focus 11';

  @override
  String get pfLabelFocus11OpenPrepare =>
      'Préparation à l’ouverture du Focus 11';

  @override
  String get pfLabelFocus11Ready => 'Focus 11 prêt';

  @override
  String get pfLabelFocus20CloseReady =>
      'Préparation à la fermeture du Focus 20';

  @override
  String get pfLabelFocus20Enter => 'Entrée en Focus 20';

  @override
  String get pfLabelRelaxationShortOne => 'Relaxation courte un';

  @override
  String get pfLabelRelaxationShortTwo => 'Relaxation courte deux';

  @override
  String get pfLabelRelaxationShortThree => 'Relaxation courte trois';

  @override
  String get pfLabelRelaxationShortFour => 'Relaxation courte quatre';

  @override
  String get pfLabelRelaxationShortFive => 'Relaxation courte cinq';

  @override
  String get pfLabelRelaxationShortSix => 'Relaxation courte six';

  @override
  String get pfLabelRelaxationShortSeven => 'Relaxation courte sept';

  @override
  String get pfLabelRelaxationShortEight => 'Relaxation courte huit';

  @override
  String get pfLabelRelaxationShortNine => 'Relaxation courte neuf';

  @override
  String get pfLabelRelaxationShortTen => 'Relaxation courte dix';

  @override
  String get pfLabelResonantTuningV3Begin =>
      'Harmonisation résonante v3 : début';

  @override
  String get pfLabelResonantTuningV3Complete =>
      'Harmonisation résonante v3 : fin';

  @override
  String get pfLabelSettlingAbdomenLowerBack =>
      'Installation : abdomen et bas du dos';

  @override
  String get pfLabelSettlingBegin => 'Début de l’installation';

  @override
  String get pfLabelSettlingChestBreathing =>
      'Installation : respiration thoracique';

  @override
  String get pfLabelSettlingFace => 'Installation : visage';

  @override
  String get pfLabelSettlingHands => 'Installation : mains';

  @override
  String get pfLabelSettlingHipsThighs => 'Installation : hanches et cuisses';

  @override
  String get pfLabelSettlingJawNeck => 'Installation : mâchoire et cou';

  @override
  String get pfLabelSettlingLowerLegsFeet =>
      'Installation : bas des jambes et pieds';

  @override
  String get pfLabelSettlingShoulders => 'Installation : épaules';

  @override
  String get pfLabelSettlingSupport => 'Installation : appuis';

  @override
  String get pfLabelSettlingWholeBodyAwareness =>
      'Installation : conscience du corps entier';

  @override
  String get pfLabelTransmutationBoxBegin => 'Boîte de transmutation : début';

  @override
  String get pfLabelTransmutationBoxComplete => 'Boîte de transmutation : fin';

  @override
  String get pfLabelTransmutationBoxPlace =>
      'Boîte de transmutation : placement';

  @override
  String get pfLabelWakingBegin => 'Début du retour à l’éveil';

  @override
  String get pfLabelAccessClosePrepare =>
      'Préparation à la fermeture de l’accès';

  @override
  String get pfLabelGuidedContinuation => 'Suite guidée';

  @override
  String get pfLabelGuidedFirst => 'Première partie guidée';

  @override
  String get pfLabelGuidedHealingStart => 'Début de la guérison guidée';

  @override
  String get pfLabelGuidedHealing2 => 'Guérison guidée 2';

  @override
  String get pfLabelGuidedHealing3 => 'Guérison guidée 3';

  @override
  String get pfLabelGuidedHealing4 => 'Guérison guidée 4';

  @override
  String get pfLabelGuidedHealing5 => 'Guérison guidée 5';

  @override
  String get pfLabelGuidedHealing6 => 'Guérison guidée 6';

  @override
  String get pfLabelGuidedProtectionStart => 'Début de la protection guidée';

  @override
  String get pfLabelGuidedProtection2 => 'Protection guidée 2';

  @override
  String get pfLabelGuidedProtection3 => 'Protection guidée 3';

  @override
  String get pfLabelGuidedProtection4 => 'Protection guidée 4';

  @override
  String get pfLabelGuidedSecond => 'Deuxième partie guidée';

  @override
  String get pfLabelGuidedWithdrawal => 'Retrait guidé';

  @override
  String get pfLabelWakingAlert => 'Retour à l’éveil : vigilance';

  @override
  String get pfLabelWakingCountToOne =>
      'Décompte de retour à l’éveil jusqu’à un';

  @override
  String get pfLabelWakingDescent => 'Descente de retour à l’éveil';

  @override
  String get pfLabelWakingTen => 'Retour à l’éveil : dix';

  @override
  String get ofbedChoose => 'Choisir un fond sonore Focus officiel';

  @override
  String ofbedChooseLevel(int level) {
    return 'Choisir le fond sonore Focus $level officiel';
  }

  @override
  String get ofbedTitle => 'Fonds sonores Focus officiels';

  @override
  String get ofbedHelp =>
      'Fonds sonores stéréo sans narration. Un fond sonore peut être répété en boucle pour les sessions plus longues. Votre téléchargement est enregistré dans la Bibliothèque et fonctionne hors ligne. Vous pouvez également importer vos propres fichiers audio.';

  @override
  String get ofbedGone =>
      'Ce fond sonore ne figure plus dans la Bibliothèque. Rouvrez le sélecteur pour le télécharger à nouveau.';

  @override
  String get ofbedSavedRead =>
      'Impossible de lire le fond sonore Focus enregistré dans la Bibliothèque.';

  @override
  String get ofbedCanceled => 'Téléchargement annulé. Vous pouvez réessayer.';

  @override
  String get ofbedDownloadFailed =>
      'Impossible de télécharger le fond sonore Focus. Vérifiez votre connexion et l’espace libre, puis réessayez.';

  @override
  String get ofbedDownloading => 'Téléchargement du fond sonore Focus';

  @override
  String get ofbedVerifying => 'Vérification et enregistrement…';

  @override
  String get ofbedCancel => 'Annuler le téléchargement';

  @override
  String get ofbedListError =>
      'Impossible de vérifier la présence de fonds sonores Focus téléchargés dans la Bibliothèque.';

  @override
  String get ofbedChecking =>
      'Recherche des fonds sonores Focus enregistrés dans la Bibliothèque';

  @override
  String ofbedSaved(int duration) {
    return '$duration min · Enregistré dans la Bibliothèque · Fonctionne hors ligne';
  }

  @override
  String ofbedSize(int duration, String size) {
    return '$duration min · $size Mo';
  }

  @override
  String get ofbedUnavailable => 'Indisponible comme fond sonore';

  @override
  String get ofbedUseSaved => 'Utiliser le fond sonore enregistré';

  @override
  String get ofbedDownload => 'Télécharger le fond sonore';

  @override
  String get ofbedConflictNarration =>
      'Cet enregistrement de la Bibliothèque est marqué Narration et ne peut pas être utilisé comme fond sonore Focus.';

  @override
  String get ofbedConflictAffirmation =>
      'Cet enregistrement de la Bibliothèque est marqué Affirmation et ne peut pas être utilisé comme fond sonore Focus.';

  @override
  String get ofbedConflictComplete =>
      'Cet enregistrement de la Bibliothèque est marqué Enregistrement complet et ne peut pas être utilisé comme fond sonore Focus.';

  @override
  String get ofbedConflictOther =>
      'Cet enregistrement de la Bibliothèque ne peut pas être utilisé comme fond sonore Focus.';

  @override
  String get ofbedChanged =>
      'La copie de la Bibliothèque a changé. Retirez-la de la Bibliothèque avant de la télécharger de nouveau.';

  @override
  String get ofbedBadDuration =>
      'Cet appareil n’a pas pu vérifier la durée du fond sonore Focus.';

  @override
  String get ofbedWrongInstall =>
      'Le fond sonore installé ne correspond pas à l’entrée officielle.';

  @override
  String get ofbedBadPin => 'Ressource OCF épinglée invalide.';

  @override
  String get ofbedBadSize =>
      'La taille du fichier audio ne correspondait pas à la publication.';

  @override
  String get ofbedExceededSize =>
      'La taille du fichier audio dépassait celle de la publication.';

  @override
  String get ofbedBadDigest =>
      'La somme de contrôle du téléchargement ne correspondait pas. Rien n’a été installé.';

  @override
  String get segName => 'Bloc de construction';

  @override
  String segDefaultBlockName(int number) {
    return 'Bloc $number';
  }

  @override
  String get segBlockName => 'Nom du bloc';

  @override
  String get segBed => 'Fond sonore';

  @override
  String get segNone => 'Aucun';

  @override
  String get segMissing => 'Fichier audio manquant';

  @override
  String get segBedStart => 'Début dans le fond sonore (secondes ou mm:ss)';

  @override
  String get segCompactTime =>
      'Le temps est relatif au fichier audio compact inclus.';

  @override
  String get segBedExample =>
      'Par exemple, 5:00 ignore les cinq premières minutes.';

  @override
  String get segLoop => 'Répéter le fond sonore s’il se termine trop tôt';

  @override
  String get segLoopHelp =>
      'Le décalage de départ ne s’applique qu’à l’entrée. Les répétitions reprennent au début de la source.';

  @override
  String get segBedVolume => 'Volume du fond sonore';

  @override
  String get segFocusLevel => 'Niveau Focus (facultatif)';

  @override
  String get segUnspecified => 'Non précisé';

  @override
  String segFocus(int number) {
    return 'Focus $number';
  }

  @override
  String get segSleepFocus => 'Focus 20 (sommeil)';

  @override
  String get segSweep => 'Balayage stéréo vers le bloc suivant';

  @override
  String get segSweepHelp =>
      'Entre deux niveaux Focus différents : 10, 11, 12, 15 ou 21. Le balayage commence 30 secondes avant la jonction et s’estompe pendant les 4 premières secondes du bloc suivant. Il est distinct du fondu entre les fonds sonores.';

  @override
  String get segExit => 'Signal de sortie';

  @override
  String get segExitHelp =>
      'Jouez la tonalité de réveil C1 vers la fin de ce bloc. Le bloc suivant est tout de même lu.';

  @override
  String get segExitDuration => 'Durée du signal de sortie (secondes ou mm:ss)';

  @override
  String get segExitExample => 'Par exemple, 30 ou 1:00.';

  @override
  String segVoice(int number) {
    return 'Extrait vocal $number';
  }

  @override
  String get segVoiceStart => 'Début de la voix (secondes ou mm:ss)';

  @override
  String segVoiceVolume(int number) {
    return 'Volume de l’extrait vocal $number';
  }

  @override
  String segRemoveVoice(int number) {
    return 'Supprimer l’extrait vocal $number';
  }

  @override
  String get segAddVoice => 'Ajouter un extrait vocal';

  @override
  String get segFit => 'Adapter la durée à la voix';

  @override
  String get segFitHelp =>
      'Utilisez la fin du dernier extrait vocal, suivie de la durée de prolongation choisie.';

  @override
  String get segTail =>
      'Prolongation après la dernière voix (secondes ou mm:ss)';

  @override
  String get segLength => 'Durée du bloc (secondes ou mm:ss)';

  @override
  String get segKeepOrder =>
      'Conserver le bloc et l’ajouter à l’ordre de lecture';

  @override
  String get segKeepOnly =>
      'Conserver uniquement dans les blocs de construction';

  @override
  String get segSave => 'Enregistrer le bloc';

  @override
  String segPercent(String label, int number) {
    return '$label : $number%';
  }

  @override
  String get segNeedVoice =>
      'Choisissez un fichier audio pour chaque extrait vocal.';

  @override
  String get segTimeInvalid =>
      'Utilisez les secondes ou le format minutes:secondes, par exemple 5:00.';

  @override
  String get segItemsInvalid =>
      'Cette chronologie contient trop d’éléments ou n’est pas valide.';

  @override
  String get segSweepInvalid =>
      'Choisissez Focus 10, 11, 12, 15 ou 21 pour le balayage stéréo de ce bloc.';

  @override
  String segSweepNextInvalid(String block) {
    return 'Pour le balayage stéréo après « $block », choisissez un niveau Focus différent pour le bloc suivant : 10, 11, 12, 15 ou 21.';
  }

  @override
  String get segSweepOrExit =>
      'Choisissez soit un signal de sortie, soit un balayage stéréo à la fin de ce bloc.';

  @override
  String segMissingBed(String title) {
    return 'Restaurez le fond sonore manquant pour « $title ».';
  }

  @override
  String segBadBedRange(String title) {
    return 'Le début ou la plage du fond sonore n’est pas disponible dans « $title ».';
  }

  @override
  String segMissingVoice(String title) {
    return 'Restaurez l’extrait vocal manquant pour « $title ».';
  }

  @override
  String segCompactShort(String title) {
    return '« $title » nécessite plus d’audio que cette copie compacte n’en contient. Choisissez le fond sonore complet ou raccourcissez le bloc.';
  }

  @override
  String get segSaveFailed => 'Impossible d’enregistrer ce bloc.';

  @override
  String get clipCouldNotPlay => 'Impossible de lire à partir de ce point.';

  @override
  String get clipInvalidRange =>
      'Choisissez un début et une fin dans l’audio d’origine. La fin doit être après le début.';

  @override
  String get clipNameLimit => 'Saisissez un nom de 120 caractères au maximum.';

  @override
  String get clipSaving => 'Enregistrement de l’extrait…';

  @override
  String get clipExporting => 'Exportation de l’extrait…';

  @override
  String get clipWav => 'Audio WAV';

  @override
  String get clipCanceled => 'Exportation annulée.';

  @override
  String get clipFileExists =>
      'Un fichier porte déjà ce nom. Choisissez un autre nom.';

  @override
  String get clipSaved => 'Extrait WAV enregistré.';

  @override
  String get clipSaveFailed => 'Impossible d’enregistrer l’extrait.';

  @override
  String get clipPrepareFailed =>
      'Impossible de préparer cet extrait. Vérifiez l’espace de stockage disponible.';

  @override
  String clipPosition(String time) {
    return 'Position de lecture : $time s';
  }

  @override
  String get clipPlot => 'Graphique audio';

  @override
  String get clipPlotHelp =>
      'Utilisez le curseur de plage ou les temps précis pour ajuster la découpe.';

  @override
  String clipViewRange(String start, String end, String view) {
    return '$start–$end s · $view';
  }

  @override
  String get clipUnavailable => 'Visualisation audio indisponible';

  @override
  String get clipReading => 'Lecture de la visualisation audio…';

  @override
  String get clipSpectrumDetail => 'Spectrogramme (0–12 kHz)';

  @override
  String get clipStereoWave => 'Forme d’onde stéréo';

  @override
  String clipSeconds(String time) {
    return '$time secondes';
  }

  @override
  String clipMarks(String start, String end) {
    return 'Début $start s · Fin $end s';
  }

  @override
  String get clipInvalidPreview =>
      'Choisissez un début et une fin valides pour l’aperçu.';

  @override
  String get clipPause => 'Pause';

  @override
  String get clipFromPlayhead => 'Lire depuis la tête de lecture';

  @override
  String get clipPreview => 'Écouter la sélection';

  @override
  String get clipZoomIn => 'Zoom avant autour de la tête de lecture';

  @override
  String get clipZoomOut => 'Zoom arrière autour de la tête de lecture';

  @override
  String get clipTools => 'Autres outils de chronologie';

  @override
  String get clipEarlier => 'Afficher la partie précédente';

  @override
  String get clipLater => 'Afficher la partie suivante';

  @override
  String get clipFit => 'Afficher la piste entière';

  @override
  String get clipWaveform => 'Forme d’onde';

  @override
  String get clipSpectrogram => 'Spectrogramme';

  @override
  String get clipSetStart => 'Définir le début à la tête de lecture';

  @override
  String get clipSetEnd => 'Définir la fin à la tête de lecture';

  @override
  String get clipPrecise => 'Temps précis';

  @override
  String get clipHead => 'Position de la tête de lecture';

  @override
  String get clipStart => 'Temps de début';

  @override
  String get clipEnd => 'Temps de fin';

  @override
  String get clipTimeExample =>
      'Utilisez les secondes ou le format minutes:secondes, par exemple 1:30.5.';

  @override
  String get clipDetails => 'Détails de l’extrait';

  @override
  String get clipExcerptName => 'Nom de l’extrait';

  @override
  String get clipRole => 'Utiliser l’extrait comme';

  @override
  String get clipBed => 'Fond sonore binaural ou autre';

  @override
  String get clipSaveTrim => 'Enregistrer une copie découpée';

  @override
  String get clipSaveLibrary => 'Enregistrer l’extrait dans la bibliothèque';

  @override
  String get clipExport => 'Exporter l’extrait WAV';

  @override
  String get clipTrim => 'Découper une copie';

  @override
  String get clipCreate => 'Créer un extrait audio';

  @override
  String get settingsCopyPrivacyTitle => 'Stockage local et confidentialité';

  @override
  String get settingsCopyPrivacy =>
      'Aucun compte, aucune mesure d’audience, aucune publicité ni aucun envoi automatique. Les enregistrements, les fichiers importés et les mixages restent sur cet appareil. La vérification ou le téléchargement d’un enregistrement OCF public utilise le réseau uniquement à votre demande.';

  @override
  String get settingsCopyPortable =>
      'L’exportation d’une recette JSON partage les réglages et les références audio. L’exportation d’une session ZIP inclut sa pochette et uniquement les fichiers audio sélectionnés. Vérifiez les pochettes personnelles et les notes avant de partager.';

  @override
  String get settingsCopyToneNotice =>
      'Les bruits génériques et les tonalités de test synthétiques ne sont pas des profils OCF ou Farfield. Les pistes officielles téléchargées sont lues sous forme d’enregistrements complets.';

  @override
  String get settingsCopyClosingDesktop =>
      'Sur ordinateur, fermer la fenêtre arrête la lecture et quitte l’application.';

  @override
  String get settingsCopyCopyingAudio =>
      'Copie des fichiers audio sur cet appareil';

  @override
  String get settingsCopyThemeLoadFailed =>
      'Impossible de charger le thème enregistré.';

  @override
  String get settingsCopyThemeSaveFailed =>
      'Impossible d’enregistrer le thème. Réessayez.';

  @override
  String get settingsCopyFormatTitle => 'Format des enregistrements officiels';

  @override
  String get settingsCopyPreferredFormat =>
      'Format préféré des enregistrements officiels';

  @override
  String get settingsCopyFormatReading => 'Lecture du format préféré…';

  @override
  String get settingsCopyFormatHelp =>
      'Le FLAC est sans perte et occupe plus d’espace. Le MP3 occupe moins d’espace. Ce réglage s’applique aux options Écouter et Garder hors ligne pour les enregistrements officiels d’origine. Les copies existantes et les packs d’éditions complètes restent inchangés.';

  @override
  String get settingsCopyFormatLoadFailed =>
      'Impossible de lire le format audio préféré.';

  @override
  String get settingsCopyFormatSaveFailed =>
      'Impossible d’enregistrer le format audio préféré. Réessayez.';

  @override
  String get settingsCopyFormatRetry => 'Réessayer de lire le format préféré';

  @override
  String get settingsCopyPracticeTitle => 'Historique de pratique';

  @override
  String get settingsCopyPracticeCount => 'Compter les écoutes terminées';

  @override
  String get settingsCopyPracticeHelp =>
      'Le comptage est activé au départ pour les nouvelles bibliothèques locales. Les compteurs restent sur cet appareil, sauf si vous exportez une sauvegarde. Terminez un enregistrement officiel d’origine pour compter une écoute de cette édition. La Lecture intelligente, les arrêts anticipés et les passages non écoutés ne sont pas comptabilisés. Cela ne modifie pas vos marques d’apprentissage.';

  @override
  String get settingsCopyPracticeClear =>
      'Effacer les compteurs d’écoutes terminées';

  @override
  String get settingsCopyPracticeConfirm =>
      'Effacer les compteurs d’écoutes terminées ?';

  @override
  String get settingsCopyPracticeClearAction => 'Effacer les compteurs';

  @override
  String get settingsCopyPracticeClearHelp =>
      'Cette action supprime les compteurs d’écoutes de cet appareil. Les marques d’apprentissage, les favoris, les fichiers audio et les sauvegardes exportées restent inchangés.';

  @override
  String get settingsCopyPracticeLoadFailed =>
      'Impossible de lire les réglages locaux de pratique.';

  @override
  String get settingsCopyPracticeSaveFailed =>
      'Impossible de modifier les réglages locaux de pratique.';

  @override
  String get settingsCopyAbout => 'À propos d’OCF';

  @override
  String get settingsCopyBuildReading =>
      'Lecture des informations de compilation…';

  @override
  String settingsCopyBuildVersion(String value) {
    return 'Version : $value';
  }

  @override
  String settingsCopyBuildNumber(String value) {
    return 'Numéro de compilation : $value';
  }

  @override
  String settingsCopyBuildDate(String value) {
    return 'Date de compilation (UTC) : $value';
  }

  @override
  String get settingsCopyBuildMissing => 'Non enregistré';

  @override
  String get settingsCopyChangelog =>
      'Historique des versions de l’application';

  @override
  String get settingsCopyBuildCopied => 'Informations de compilation copiées.';

  @override
  String get settingsCopyBuildCopy => 'Copier les informations de compilation';

  @override
  String get settingsCopyAndroidPrivacy =>
      'Politique de confidentialité de l’application Android';

  @override
  String get settingsCopySource => 'Code source et contribution';

  @override
  String get settingsCopyDiscord => 'Discord de la communauté OCF';

  @override
  String get playerOpen => 'Ouvrir la lecture en cours';

  @override
  String playerOpenNamed(String title) {
    return 'Ouvrir la lecture en cours : $title';
  }

  @override
  String get playerResume => 'Reprendre';

  @override
  String playerRemaining(String time) {
    return '$time restantes';
  }

  @override
  String playerCover(String title) {
    return 'Pochette de $title';
  }

  @override
  String playerElapsed(String time) {
    return 'Temps écoulé : $time';
  }

  @override
  String playerTimer(String time) {
    return 'Minuterie de sommeil : $time';
  }

  @override
  String playerLimit(String time) {
    return 'Limite de durée totale : $time';
  }

  @override
  String get playerVolume => 'Volume';

  @override
  String get playerMuted => 'Volume : coupé (0%)';

  @override
  String playerLevel(String percent) {
    return 'Volume : $percent';
  }

  @override
  String get playerVolumeHelp =>
      'Modifie uniquement le son d’OCF. Utilisez les commandes de votre appareil pour régler le volume système.';

  @override
  String get playerTimerHelp =>
      'Le décompte ne s’effectue que pendant la lecture. Mettre la lecture en pause suspend également la minuterie.';

  @override
  String get playerRestart => 'Arrêter et configurer une nouvelle session';

  @override
  String get playerDetails => 'Détails de la session';

  @override
  String get playerPosition => 'Position de lecture';

  @override
  String playerPositionValue(String current, String total) {
    return '$current sur $total';
  }

  @override
  String playerElapsedTime(String time) {
    return 'Temps écoulé : $time';
  }

  @override
  String playerTotalTime(String time) {
    return 'Durée totale : $time';
  }

  @override
  String get playerSeeking => 'Déplacement en cours…';

  @override
  String playerHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count heures',
      one: '$count heure',
    );
    return '$_temp0';
  }

  @override
  String playerMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '$count minute',
    );
    return '$_temp0';
  }

  @override
  String playerSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count secondes',
      one: '$count seconde',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int count) {
    return '$count pour cent';
  }

  @override
  String get playerLocal => 'Audio local';

  @override
  String get playerTimeline => 'Chronologie personnalisée';

  @override
  String get playerSavedMix => 'Mixage personnalisé enregistré';

  @override
  String get playerOriginal => 'Enregistrement d’origine';

  @override
  String playerBasedOn(String origin) {
    return 'Personnalisé · d’après $origin';
  }

  @override
  String get playerSeekFailed =>
      'Impossible de déplacer la lecture. La position de lecture n’a pas changé.';

  @override
  String get workingBedSwapAction =>
      'Remplacer le fond sonore dans toute la chronologie de travail';

  @override
  String get workingTimelineSeparate =>
      'La chronologie de travail est un brouillon distinct, même après la suppression d’une session nommée. Ces modifications ne changeront aucune session nommée.';

  @override
  String get workingBedSwapSaved =>
      'Chronologie de travail mise à jour. L’enregistrement d’origine reste dans la bibliothèque.';

  @override
  String get workingTimelineChanged =>
      'La chronologie de travail a changé. Rouvrez-la et vérifiez le brouillon actuel.';

  @override
  String get workingTimelineReset => 'Réinitialiser la chronologie de travail';

  @override
  String get workingTimelineResetHelp =>
      'Effacer le brouillon de travail actuel, y compris les modifications non enregistrées et sa pochette ? Les sessions nommées, les blocs enregistrés et les enregistrements de la bibliothèque seront conservés.';

  @override
  String get workingTimelineResetApply => 'Réinitialiser le brouillon';

  @override
  String get workingTimelineResetDone =>
      'Chronologie de travail réinitialisée. Les sessions et enregistrements sauvegardés ont été conservés.';

  @override
  String get workingTimelineResetFailed =>
      'Impossible de réinitialiser la chronologie de travail. Votre brouillon a été conservé.';

  @override
  String get backupCategoryReminders => 'Rappels et son du coucher';

  @override
  String get reminderBackupPending =>
      'Votre sauvegarde contenait des rappels. Vérifiez-les avant qu’ils puissent envoyer des notifications.';

  @override
  String get reminderBackupReview => 'Vérifier les rappels importés';

  @override
  String get reminderBackupReviewHelp =>
      'Les rappels de la sauvegarde conservent leurs réglages et leur état d’activation. Les autres rappels restent inchangés. Les rappels récurrents utilisent l’heure locale du nouvel appareil ; un rappel unique conserve son instant d’origine et s’affiche en heure locale.';

  @override
  String get reminderBackupEnabled => 'Activé';

  @override
  String get reminderBackupDisabled => 'Désactivé';

  @override
  String get reminderBackupExpired => 'Expiré. Ne sera pas programmé.';

  @override
  String reminderBackupScheduledAt(String dateTime) {
    return 'Activé : $dateTime';
  }

  @override
  String get reminderBackupSoundIncluded =>
      'Inclut votre son personnalisé du coucher.';

  @override
  String get reminderBackupApply => 'Restaurer ces rappels';

  @override
  String get reminderBackupDiscard => 'Ignorer la configuration importée';

  @override
  String get reminderBackupDiscardHelp =>
      'Ignorer cette configuration en attente ? Vos rappels actuels et la sauvegarde d’origine resteront inchangés.';

  @override
  String get reminderBackupApplied => 'Rappels restaurés.';

  @override
  String get reminderBackupFailed =>
      'Impossible de restaurer cette configuration de rappels. Vous pouvez la vérifier et réessayer.';

  @override
  String get audioReplaceAll => 'Remplacer dans toutes les utilisations';

  @override
  String audioReplaceFor(String title) {
    return 'Choisissez ce qui doit remplacer « $title ». Vérifiez où les modifications auront lieu avant de continuer.';
  }

  @override
  String get audioReplaceChoose => 'Choisir l’audio de remplacement';

  @override
  String get audioReplaceNoCandidates =>
      'Aucun enregistrement compatible dans la bibliothèque pour le moment. Ajoutez-en d’abord un.';

  @override
  String get audioReplaceReviewAgain =>
      'Le remplacement n’a pas pu être effectué. Choisissez à nouveau l’enregistrement pour vérifier les utilisations actuelles.';

  @override
  String audioReplaceWorkingCount(int count) {
    return 'Blocs de la chronologie de travail : $count';
  }

  @override
  String audioReplacePresetCount(int count) {
    return 'Blocs réutilisables : $count';
  }

  @override
  String audioReplaceIncomplete(int count) {
    return 'Utilisations qui ne peuvent pas être remplacées en toute sécurité : $count. L’enregistrement d’origine restera dans la bibliothèque.';
  }

  @override
  String get audioReplaceAndDelete => 'Remplacer et supprimer l’original';

  @override
  String get audioReplaceEditable => 'Remplacer les utilisations modifiables';

  @override
  String get audioReplaceDeleted =>
      'Audio remplacé. L’enregistrement d’origine a été supprimé.';

  @override
  String get audioReplaceKept =>
      'Audio remplacé partout où c’était possible. L’enregistrement d’origine est toujours dans la bibliothèque.';

  @override
  String get smartDefaultTitle => 'Lecture intelligente par défaut';

  @override
  String get smartDefaultHelp =>
      'Ouvrez les réglages de Lecture intelligente d’un enregistrement et choisissez Utiliser par défaut dans l’application. Les autres sessions compatibles démarreront avec les mêmes options lorsqu’elles sont disponibles. Les choix enregistrés pour une session particulière sont prioritaires. Cela ne modifie pas le bouton de lecture originale et ne télécharge aucun audio.';

  @override
  String get smartDefaultNone => 'Aucun choix global n’est enregistré.';

  @override
  String get smartDefaultClear =>
      'Effacer les réglages par défaut de l’application';

  @override
  String get smartDefaultCleared =>
      'Réglages par défaut de l’application effacés. Les choix de chaque session n’ont pas changé.';

  @override
  String get smartDefaultUse => 'Utiliser par défaut dans l’application';

  @override
  String get smartDefaultSaved =>
      'Réglages par défaut enregistrés. Aucun téléchargement effectué.';

  @override
  String get smartDefaultApplied =>
      'Utilisation des réglages par défaut de l’application lorsqu’ils sont disponibles.';

  @override
  String get smartDefaultLoadFailed =>
      'Impossible de lire les réglages par défaut de Lecture intelligente.';

  @override
  String get smartDefaultSaveFailed =>
      'Impossible d’enregistrer le choix de Lecture intelligente. Réessayez.';

  @override
  String get smartSessionOverrideHelp =>
      'Cette session possède ses propres choix enregistrés.';

  @override
  String get smartSessionUseDefault =>
      'Supprimer les choix enregistrés pour cette session';

  @override
  String get smartSessionReset =>
      'Choix enregistrés supprimés pour cette session. Les réglages par défaut de l’application s’appliquent lorsqu’ils sont disponibles.';

  @override
  String get smartSessionRememberOriginal =>
      'Mémoriser la lecture originale pour cette session';

  @override
  String get smartSessionOriginalSaved =>
      'Lecture originale enregistrée pour cette session. Vos réglages par défaut restent inchangés.';

  @override
  String get clOpenError =>
      'Impossible d’ouvrir l’historique des versions. Réessayez';

  @override
  String get clOpening =>
      'Ouverture de l’historique des versions de l’application';

  @override
  String get clInstalled => 'Version installée';

  @override
  String clInstalledVersion(String version) {
    return 'Version installée : $version';
  }

  @override
  String get clNoInstalledNotes =>
      'Aucune note relative à cette version installée n’est incluse.';

  @override
  String get clNoNotes => 'Aucune note de version n’est incluse.';

  @override
  String get clLatest => 'Dernière version incluse';

  @override
  String get clOlder => 'Versions précédentes';

  @override
  String get clEnglishNotes => 'Les notes de version sont en anglais.';

  @override
  String get privacyOpenError => 'Impossible d’ouvrir la politique. Réessayez';

  @override
  String get privacyOpening => 'Ouverture de la politique de confidentialité';

  @override
  String privacyWebsite(String url) {
    return 'Site web : $url';
  }

  @override
  String get privacyEnglishPolicy => 'La politique incluse est en anglais.';

  @override
  String get morningCuePickerTitle => 'Choisir une commande du guide';

  @override
  String get morningCuePickerHistorical => 'Human Plus d’origine';

  @override
  String get morningCuePickerSearch => 'Rechercher des commandes';

  @override
  String get morningCuePickerLoadError =>
      'Impossible d’ouvrir le catalogue des commandes. Les commandes existantes n’ont pas été modifiées.';

  @override
  String get morningCuePickerLoading => 'Chargement des commandes du guide';

  @override
  String get morningCuePickerEmpty => 'Aucune commande correspondante.';

  @override
  String get morningCuePickerAlreadyAdded => 'Déjà ajoutée';

  @override
  String get prFavoriteFailed => 'Impossible de modifier le favori.';

  @override
  String get prDeleteConfirm => 'Supprimer cette affirmation ?';

  @override
  String get prDeleteBody =>
      'Cette action supprime la phrase personnelle et sa marque de favori sur cet appareil. Les copies dans les sauvegardes restent inchangées.';

  @override
  String get prCancel => 'Annuler';

  @override
  String get prDelete => 'Supprimer l’affirmation';

  @override
  String get prDeleted => 'Affirmation supprimée.';

  @override
  String get prDeleteFailed =>
      'Impossible de supprimer l’affirmation. Vérifiez vos éléments enregistrés avant de réessayer.';

  @override
  String get prSavedItemsError =>
      'Impossible d’ouvrir les éléments enregistrés. Aucune modification n’a été effectuée.';

  @override
  String get prOfflineCatalogError =>
      'Impossible d’ouvrir la bibliothèque publique d’affirmations hors ligne.';

  @override
  String get prRetry => 'Réessayer';

  @override
  String get prLoading => 'Chargement des éléments de pratique';

  @override
  String get prEditOrCopy =>
      'Modifiez les phrases personnelles ou créez une copie d’une phrase publiée.';

  @override
  String get prAdd => 'Ajouter une affirmation';

  @override
  String get prRecord => 'Enregistrer une piste d’affirmations';

  @override
  String get prSearch => 'Rechercher des affirmations';

  @override
  String get prBrowse => 'Parcourir';

  @override
  String get prFavorites => 'Favoris';

  @override
  String get prPersonal => 'Mes affirmations';

  @override
  String get prCategory => 'Catégorie';

  @override
  String get prAllCategories => 'Toutes les catégories';

  @override
  String get prSort => 'Trier par';

  @override
  String get prRecommended => 'Recommandé';

  @override
  String get prAscending => 'A–Z';

  @override
  String get prDescending => 'Z–A';

  @override
  String get prNoMatch => 'Aucune affirmation correspondante.';

  @override
  String get prNoFavorites => 'Aucun favori à afficher.';

  @override
  String get prNoPersonal => 'Aucune affirmation personnelle pour le moment.';

  @override
  String get prNoAffirmations => 'Aucune affirmation disponible.';

  @override
  String get prFavoriteSuffix => ' · Favori';

  @override
  String get prPersonalOptions => 'Options de l’affirmation personnelle';

  @override
  String get prOptions => 'Options de l’affirmation';

  @override
  String get prEdit => 'Modifier l’affirmation';

  @override
  String get prCopy => 'Créer une copie personnelle';

  @override
  String get prUnfavorite => 'Retirer des favoris';

  @override
  String get prFavorite => 'Ajouter aux favoris';

  @override
  String get prRecordThis => 'Enregistrer cette affirmation';

  @override
  String get prCueMissing => 'Texte de la commande indisponible';

  @override
  String get prOcfFunction => 'Fonction OCF';

  @override
  String get prHistorical => 'Human Plus historique';

  @override
  String get prCustomCue => 'Commande personnalisée';

  @override
  String get prRoutineIntro =>
      'Vos commandes matinales dans l’ordre où vous les avez enregistrées.';

  @override
  String get prEditMorning => 'Modifier la routine du matin';

  @override
  String get prEmptyMorningImport =>
      'Aucune routine pour le moment. Importez une sauvegarde du site web contenant Ma routine du matin.';

  @override
  String get prEmptyMorningEdit =>
      'Aucune routine pour le moment. Modifiez-la pour ajouter une commande personnelle ou importez une sauvegarde du site web.';

  @override
  String get prMorningAffirmations => 'Affirmations du matin';

  @override
  String get prFavoriteToAdd =>
      'Ajoutez une phrase aux favoris dans Affirmations pour l’afficher ici.';

  @override
  String get prEditToAdd =>
      'Utilisez Modifier la routine du matin pour choisir les phrases à afficher ici.';

  @override
  String get prOpenAffirmations => 'Ouvrir Affirmations';

  @override
  String get prBack => 'Retour à la page précédente';

  @override
  String get prAdded => 'Affirmation ajoutée.';

  @override
  String get prUpdated => 'Affirmation mise à jour.';

  @override
  String get prEnterAffirmation => 'Saisissez votre affirmation.';

  @override
  String get prLength => 'Utilisez 500 caractères au maximum.';

  @override
  String get prSaveFailed =>
      'Impossible d’enregistrer. Votre brouillon est toujours ici.';

  @override
  String get prNew => 'Nouvelle affirmation';

  @override
  String get prPrivateWording =>
      'Vos mots restent sur cet appareil, sauf si vous exportez une sauvegarde.';

  @override
  String get prYourAffirmation => 'Votre affirmation';

  @override
  String get prAffirmationCategory => 'Catégorie d’affirmation';

  @override
  String get prSaving => 'Enregistrement…';

  @override
  String get prSave => 'Enregistrer l’affirmation';

  @override
  String get mrAddCue => 'Ajouter une commande personnelle';

  @override
  String get mrEditCue => 'Modifier la commande personnelle';

  @override
  String get mrCueText => 'Texte de la commande';

  @override
  String get mrKeepCue => 'Conserver la commande';

  @override
  String get mrSaveError =>
      'Impossible d’enregistrer. Vos modifications sont toujours ici.';

  @override
  String get mrChooseCue => 'Choisir une commande du guide';

  @override
  String get mrSave => 'Enregistrer la routine';

  @override
  String get mrReorderHelp =>
      'Réorganisez ou retirez n’importe quelle commande. Le libellé officiel reste inchangé ; les commandes personnelles peuvent être modifiées. Rien ne change tant que vous n’avez pas enregistré.';

  @override
  String get mrEditShort => 'Modifier la commande';

  @override
  String get mrRemove => 'Retirer de la routine';

  @override
  String get mrAffirmationHelp =>
      'Choisissez et ordonnez les phrases que vous souhaitez lire ici. Retirer une phrase de Ma routine du matin la conserve dans Affirmations.';

  @override
  String get mrAddAffirmations => 'Ajouter des affirmations';

  @override
  String get mrUnavailable => 'Affirmation indisponible';

  @override
  String get mrChooseAffirmations => 'Choisir des affirmations';

  @override
  String get mrNoMore => 'Aucune autre affirmation correspondante à ajouter.';

  @override
  String prMissingFavorites(int count) {
    return '$count favori(s) enregistré(s) ne figurent pas dans ce catalogue hors ligne. Leurs références sont toujours enregistrées.';
  }

  @override
  String mrOptionsFor(String wording) {
    return 'Options pour $wording';
  }

  @override
  String mrAffirmationOrdinal(int position) {
    return '$position. Affirmation';
  }

  @override
  String mrMoveUp(String wording) {
    return 'Déplacer vers le haut : $wording';
  }

  @override
  String mrMoveDown(String wording) {
    return 'Déplacer vers le bas : $wording';
  }

  @override
  String mrAddSelected(int count) {
    return 'Ajouter la sélection ($count)';
  }

  @override
  String get mpActionFailed =>
      'Impossible d’effectuer cette action. Vérifiez vos sessions enregistrées.';

  @override
  String get mpNoMoreSessions =>
      'Aucune autre session enregistrée. Enregistrez d’abord un mixage personnalisé, une chronologie ou une piste d’affirmations enregistrée.';

  @override
  String get mpSessionAdded => 'Session ajoutée à Ma routine du matin.';

  @override
  String get mpPlaySession => 'Lire la session';

  @override
  String get mpRemoved =>
      'Raccourci supprimé. La session enregistrée est toujours dans votre bibliothèque.';

  @override
  String get mpPinned => 'Sessions épinglées';

  @override
  String get mpHelp =>
      'Démarrez n’importe quelle session enregistrée que vous avez ajoutée ici. Rien ne se lance automatiquement.';

  @override
  String get mpEmpty => 'Aucune session épinglée pour le moment.';

  @override
  String get mpAddSession => 'Ajouter une session enregistrée';

  @override
  String get mpPinSession => 'Épingler une session enregistrée';

  @override
  String get mpSearchSession => 'Rechercher des sessions enregistrées';

  @override
  String get mpNoMatch => 'Aucun résultat.';

  @override
  String get mpNarrow => 'Recherchez pour affiner les résultats.';

  @override
  String get atFailed =>
      'Impossible de terminer. Vos enregistrements et sessions enregistrées restent inchangés.';

  @override
  String get atChooseVoiceAndBed =>
      'Choisissez une voix et un fond sonore disponible, ou désactivez le fond sonore.';

  @override
  String get atHeading => 'Piste d’affirmations enregistrée';

  @override
  String get atBreadcrumb => 'Enregistrer une piste';

  @override
  String get atDescription =>
      'Enregistrez vos propres mots ou choisissez un extrait vocal déjà enregistré. Un fond sonore local ou binaural est facultatif.';

  @override
  String get atTrackName => 'Nom de la piste';

  @override
  String get atRecordVoice => 'Enregistrer votre voix';

  @override
  String get atVoiceClip => 'Enregistrement d’affirmations';

  @override
  String get atVoiceLevel => 'Niveau de la voix';

  @override
  String get atBackground => 'Fond sonore';

  @override
  String get atNoBackground => 'Sans fond sonore';

  @override
  String get atImport => 'Importer un fond sonore';

  @override
  String get atBackgroundLevel => 'Niveau du fond sonore';

  @override
  String get atLoop =>
      'Le fond sonore se répète si nécessaire et se termine avec l’enregistrement.';

  @override
  String get atPin =>
      'Épingler cette piste à Ma routine du matin lors de l’enregistrement';

  @override
  String get atPreview => 'Écouter un aperçu de la piste';

  @override
  String get atPinned => 'Piste enregistrée et épinglée à Ma routine du matin.';

  @override
  String get atSaved => 'Piste enregistrée sur cet appareil.';

  @override
  String get atSave => 'Enregistrer la piste d’affirmations';

  @override
  String get atWorking => 'Traitement de la piste d’affirmations';

  @override
  String mpRemoveNamed(String title) {
    return 'Retirer $title de Ma routine du matin';
  }

  @override
  String get sharedVoiceLoadFailed =>
      'Impossible de vérifier vos prises enregistrées. Réessayez.';

  @override
  String get sharedVoiceRecordFailed =>
      'Impossible d’ouvrir l’enregistreur. Vos prises enregistrées restent inchangées.';

  @override
  String get sharedVoiceDone => 'Terminé pour le moment';

  @override
  String get sharedVoiceRetry => 'Réessayer';

  @override
  String sharedVoiceProgress(int ready, int total) {
    return '$ready prises communes prêtes sur $total';
  }

  @override
  String sharedVoiceRecordNext(String label) {
    return 'Enregistrer ensuite : $label';
  }

  @override
  String get sharedVoiceComplete =>
      'Toutes les prises communes standard sont prêtes.';

  @override
  String get sharedVoiceHowTo =>
      'Enregistrez ces textes standard une fois, puis réutilisez-les dans les fonctions personnelles. Enregistrez-en autant que vous le souhaitez et revenez à tout moment. Les scripts propres à chaque fonction restent dans l’éditeur.';

  @override
  String get sharedVoiceIndividual =>
      'Voir les textes communs individuellement';

  @override
  String get sharedVoiceAccepted => 'Prise acceptée prête';

  @override
  String get sharedVoiceMissing => 'Prise nécessaire';

  @override
  String sharedVoicePromptNumber(int number) {
    return 'Texte commun $number';
  }

  @override
  String get helpQuickPlaySourceTitle => 'Choisir l’audio et un fond sonore';

  @override
  String get helpQuickPlaySource =>
      'Ouvrez Écouter → Lecture rapide. Utilisez Préréglages pour un fond sonore Focus ou un préréglage Farfield exact, Bibliothèque pour une piste enregistrée, ou Choisir un fichier sur Android, Linux, Windows, macOS et iOS pour lire des fichiers WAV, FLAC, MP3 ou M4A sans les ajouter à la bibliothèque. La Lecture rapide ne crée pas de session enregistrée. Android et Linux acceptent aussi les fichiers OGG compatibles. M4A et OGG sont décodés localement en fichiers WAV temporaires ; ils peuvent occuper plus d’espace.';

  @override
  String get helpQuickPlayOffline =>
      'Téléchargez un préréglage une fois en étant connecté. Les fonds sonores Focus numérotés et leurs variantes MSS sont regroupés. Le préréglage enregistré et les fichiers audio déjà dans la bibliothèque fonctionnent hors ligne.';

  @override
  String get helpQuickPlayBackground =>
      'Choisissez un bruit rose, brun ou blanc, un bruit rose à balayage stéréo lent, la pluie ou le ressac de l’océan. Seul le bruit rose à balayage se déplace doucement de gauche à droite et revient en 20 secondes ; votre audio principal conserve son équilibre stéréo. Ajustez le volume du fond sonore, ou choisissez Retirer l’audio pour entendre uniquement votre audio. Les enregistrements de terrain (pluie et océan en stéréo, mer en mono) sont distincts des sons synthétiques de pluie et de vagues. Consultez les crédits CC0 et les auteurs dans Paramètres → Licences open source.';

  @override
  String get helpQuickPlayTimerTitle => 'Choisir quand la lecture s’arrête';

  @override
  String get helpQuickPlayTimer =>
      'Désactivez Répéter l’audio pour une seule lecture. Choisissez Lire pendant une durée ou Terminer à une heure donnée. Une durée compte le temps de lecture et se suspend avec l’audio. Une heure fixe reste inchangée même en pause. Les minuteries peuvent être programmées jusqu’à 24 heures à l’avance.';

  @override
  String get helpQuickPlayUntimed =>
      'Pour répéter sans limite de temps, activez Répéter l’audio et choisissez Jusqu’à l’arrêt. Utilisez Arrêter dans Lecture en cours pour terminer la lecture.';

  @override
  String get helpQuickPlayScreenshot =>
      'Configuration installée de Lecture rapide avec le fichier audio sélectionné, le niveau de l’audio principal à 100 %, le ressac et le volume du fond sonore à 25 %.';

  @override
  String get helpQuickCustomBackgroundScreenshot =>
      'Lecture rapide avec un fichier de fond sonore personnalisé externe, répétition du fond activée et niveaux audio indépendants.';

  @override
  String get quickPlay => 'Lecture rapide';

  @override
  String get quickSaveFavorite => 'Enregistrer dans les favoris';

  @override
  String get quickFavoriteName => 'Nom du favori';

  @override
  String get quickFavoriteTemporaryHelp =>
      'Choisir un fichier est temporaire. Enregistrer un favori copie les fichiers sélectionnés dans la bibliothèque uniquement après confirmation.';

  @override
  String get quickFavoriteCopyFiles =>
      'Enregistrer ce favori copie les fichiers audio externes sélectionnés dans votre bibliothèque. Les fichiers originaux ne sont pas modifiés.';

  @override
  String get quickFavoriteSaving => 'Enregistrement du favori…';

  @override
  String get quickFavoriteSaved => 'Favori de Lecture rapide enregistré.';

  @override
  String get quickFavoriteMissing =>
      'Audio indisponible. Restaurez ou téléchargez l’audio original pour utiliser ce favori.';

  @override
  String get helpQuickFavoriteScreenshot =>
      'Boîte de dialogue pour nommer le favori de Lecture rapide, avec confirmation explicite de la copie des fichiers externes dans la bibliothèque.';

  @override
  String get helpQuickPlayFavorites =>
      'Utilisez Enregistrer dans les favoris dans Lecture rapide ou le cœur dans Lecture en cours pour conserver la source, le fond sonore, les niveaux, les options de répétition et la minuterie. Les fichiers ouverts directement sont copiés dans la bibliothèque uniquement lorsque vous les enregistrez explicitement. Ouvrez Écouter → Favoris pour vérifier et lancer une configuration enregistrée. Une heure de fin utilise la prochaine occurrence de cette heure. Les configurations enregistrées et leurs fichiers audio disponibles sont inclus dans les sauvegardes de sessions enregistrées ; la Lecture rapide ordinaire reste temporaire.';

  @override
  String get helpQuickIntervalReminder =>
      'Activez Rappel périodique dans un bloc avec fond sonore, un bloc réutilisable ou une occurrence, une étape Focus ou la Lecture rapide. Il est désactivé par défaut. Choisissez Gong, Carillon ou un son de la bibliothèque ou un fichier de 8 secondes maximum, un intervalle de 1 à 60 minutes et son niveau. La pause arrête le compteur ; un déplacement ne rejoue pas les rappels manqués. Les rappels ne chevauchent pas le fondu final, la minuterie ni un son explicite de transition ou de réveil. Choisir un fichier ajoute ce son à votre bibliothèque ; les configurations enregistrées conservent sa référence.';

  @override
  String get quickPlayHelp =>
      'Lire ou répéter de l’audio sans créer de session.';

  @override
  String get quickFocus => 'Focus ou préréglage';

  @override
  String get quickAudioFile => 'Fichier audio';

  @override
  String get quickLibrary => 'Choisir dans la bibliothèque';

  @override
  String get quickImport => 'Ouvrir un fichier audio';

  @override
  String get quickImportFailed => 'Impossible d’ouvrir ce fichier audio.';

  @override
  String get quickNoBackground => 'Sans fond sonore';

  @override
  String get quickPinkNoise => 'Bruit rose';

  @override
  String get quickSweepingPinkNoise => 'Bruit rose à balayage stéréo lent';

  @override
  String get quickBrownNoise => 'Bruit brun';

  @override
  String get quickWhiteNoise => 'Bruit blanc';

  @override
  String get quickRainField => 'Pluie (enregistrement de terrain, stéréo)';

  @override
  String get quickOceanField => 'Océan (enregistrement de terrain, stéréo)';

  @override
  String get quickSeaField => 'Mer (enregistrement de terrain, mono)';

  @override
  String get quickRain => 'Pluie';

  @override
  String get quickOcean => 'Ressac de l’océan';

  @override
  String get quickLoop => 'Répéter l’audio';

  @override
  String get quickBackground => 'Fond sonore';

  @override
  String get quickBackgroundVolume => 'Volume du fond sonore';

  @override
  String get quickCustomBackground => 'Audio de fond personnalisé';

  @override
  String get quickBackgroundLibrary =>
      'Choisir un fond sonore dans la bibliothèque';

  @override
  String get quickOpenBackground => 'Ouvrir un fichier audio de fond';

  @override
  String get quickClearBackground => 'Effacer la sélection du fond sonore';

  @override
  String get quickLoopBackground => 'Répéter l’audio de fond';

  @override
  String get quickLoopBackgroundHelp =>
      'Si cette option est désactivée, le fond sonore est lu une fois et l’audio principal continue seul.';

  @override
  String get quickChooseBackground =>
      'Choisissez d’abord un fichier audio de fond personnalisé.';

  @override
  String get quickBackgroundOpenFailed =>
      'Impossible d’ouvrir ce fichier audio de fond.';

  @override
  String get quickBackgroundUnavailable =>
      'L’audio de fond sélectionné n’est pas disponible. Choisissez-le à nouveau.';

  @override
  String get helpQuickCustomBackground =>
      'Dans Fond sonore, utilisez Préréglages pour les sons intégrés, Bibliothèque pour une piste enregistrée, ou Choisir un fichier pour ouvrir un WAV, FLAC, MP3 ou M4A avec le sélecteur du système. Il s’agit d’une couche audio stéréo distincte, et non d’un remplacement du fond sonore Focus. Répéter l’audio de fond est activé par défaut ; désactivez cette option pour que le fond sonore s’arrête tandis que l’audio principal continue. Effacez la sélection ou choisissez un autre fichier avant de commencer. Les fichiers ouverts directement sont utilisés temporairement, sauf si vous enregistrez explicitement un favori. Les niveaux de l’audio principal et du fond sonore restent réglables séparément. Le nom du fond sonore personnalisé n’apparaît que dans le lecteur de l’application ; les commandes et notifications de lecture du système affichent le libellé générique du fond sonore. Android et Linux acceptent aussi les fichiers OGG compatibles. M4A et OGG sont décodés localement en fichiers WAV temporaires ; ils peuvent occuper plus d’espace.';

  @override
  String get quickRealtimeBed => 'Générer en direct';

  @override
  String get helpQuickRealtimeBed =>
      'Si Générer en direct apparaît, la lecture rapide peut synthétiser ce fond sur votre appareil sans téléchargement. Ce choix est temporaire. Pour ajouter un favori, utilisez la version téléchargée.';

  @override
  String get quickFocusBedVolume => 'Niveau du fond sonore Focus';

  @override
  String get quickSourceVolume => 'Niveau de l’audio principal';

  @override
  String get helpQuickPlayLevels =>
      'Réglez le niveau du fond sonore Focus (ou de l’audio principal) indépendamment du fond sonore, de 0 % à 100 %. Lorsqu’un fond sonore est sélectionné, les deux réglages restent disponibles dans Lecture en cours. L’audio principal démarre à 100 % à chaque nouvelle configuration de Lecture rapide. Volume règle l’ensemble du mixage ; baisser l’audio principal conserve son équilibre stéréo et n’augmente pas le fond sonore. La Lecture rapide ordinaire n’enregistre pas de session et n’inclut pas ces niveaux temporaires dans les sauvegardes, sauf si vous enregistrez explicitement un favori. Retirez le fond sonore pour lire l’audio principal à son niveau habituel maximal.';

  @override
  String get quickDuration => 'Lire pendant une durée';

  @override
  String get quickUntilStopped => 'Jusqu’à l’arrêt';

  @override
  String get quickEndAt => 'Terminer à une heure donnée';

  @override
  String get quickPickTime => 'Choisir une heure de fin';

  @override
  String get quickHours => 'Heures';

  @override
  String get quickMinutes => 'Minutes';

  @override
  String get quickChooseSource =>
      'Choisissez d’abord un fond sonore Focus ou un fichier audio.';

  @override
  String get quickInvalidDuration =>
      'Saisissez une durée comprise entre 1 minute et 24 heures.';

  @override
  String get quickInvalidEnd =>
      'Choisissez une heure de fin valide dans les 24 prochaines heures.';

  @override
  String get quickStart => 'Démarrer la lecture';

  @override
  String get quickStartFailed =>
      'Impossible de démarrer la Lecture rapide. Vérifiez l’audio et réessayez.';

  @override
  String quickEndsAt(String time) {
    return 'Se termine à $time';
  }

  @override
  String get quickWallTimerHelp =>
      'L’heure de fin reste fixe lorsque vous mettez en pause.';

  @override
  String get quickPresetPicker =>
      'Choisir un fond sonore Focus ou un préréglage Farfield';

  @override
  String get quickPresetSearch => 'Rechercher dans Focus et Farfield';

  @override
  String quickPresetDownloading(String name, int current, int total) {
    return 'Téléchargement de $name ($current sur $total)';
  }

  @override
  String quickPresetVerifying(String name, int current, int total) {
    return 'Vérification de $name ($current sur $total)…';
  }

  @override
  String get quickPresetDownloadMissing =>
      'Télécharger les préréglages manquants';

  @override
  String quickPresetBatchConfirm(int count, String size) {
    return 'Télécharger $count préréglages manquants ? Environ $size restent à transférer. Les préréglages enregistrés seront ignorés.';
  }

  @override
  String quickPresetBatchSaved(int count) {
    return '$count préréglages enregistrés pour une utilisation hors ligne.';
  }

  @override
  String quickPresetSaved(String name) {
    return 'Enregistré pour une utilisation hors ligne : $name';
  }

  @override
  String quickPresetQueued(String name) {
    return 'En attente : $name';
  }

  @override
  String get quickPresetPaused =>
      'Téléchargement en pause. Relancez-le pour reprendre le transfert des données restantes.';

  @override
  String get quickPresetForegroundOnly =>
      'Les téléchargements en arrière-plan sur Android sont actuellement indisponibles. Laissez OCF ouvert pour continuer.';

  @override
  String get helpQuickPlayDownloads =>
      'Utilisez Télécharger les préréglages manquants pour voir la quantité de données restante avant de commencer. Pendant le téléchargement, vous pouvez continuer à parcourir, lire un préréglage enregistré ou quitter le sélecteur. Un bref message apparaît lorsque le téléchargement se termine. Sur Android, consultez la notification de téléchargement si elle est disponible. En cas d’interruption, choisissez à nouveau le préréglage ou Télécharger les préréglages manquants pour réutiliser les fichiers enregistrés et les téléchargements partiels.';

  @override
  String get quickPresetStorageBusy =>
      'Attendez la fin du nettoyage du stockage, puis réessayez.';

  @override
  String get officialSaveQueued => 'En attente pour une utilisation hors ligne';

  @override
  String officialSaveWaiting(int count) {
    return 'En attente dans la file : $count';
  }

  @override
  String get officialSaveQueuedCopy =>
      'Ce téléchargement attendra dans la file. Une fois enregistré, choisissez à nouveau Copier dans un dossier.';

  @override
  String get officialSavePause => 'Mettre le téléchargement en pause';

  @override
  String get officialSavePaused =>
      'Téléchargement en pause. Choisissez à nouveau Garder hors ligne pour reprendre.';

  @override
  String get officialSaveBackgroundPaused =>
      'Android a suspendu le téléchargement en arrière-plan. Choisissez à nouveau Garder hors ligne pour reprendre.';

  @override
  String smartDownloadAudio(String name) {
    return 'Téléchargement de $name…';
  }

  @override
  String get pfBlockOpener => 'Ouverture';

  @override
  String get pfBlockSettleIn => 'Installation confortable';

  @override
  String get pfBlockTransmutationBox => 'Boîte de transmutation';

  @override
  String get pfBlockRelaxation => 'Relaxation';

  @override
  String get pfBlockFocusTen => 'Focus 10';

  @override
  String get pfBlockResonantTuning => 'Accordage résonant';

  @override
  String get pfBlockGuidedPractice => 'Pratique guidée';

  @override
  String get pfBlockOpenFocusEleven => 'Ouvrir Focus 11';

  @override
  String get pfBlockFunctionPractice => 'Focus 11 : pratique de la fonction';

  @override
  String get pfBlockReturnToFocusTen => 'Retour à Focus 10';

  @override
  String get pfBlockFocusTenRest => 'Repos en Focus 10';

  @override
  String get pfBlockEnterFocusTwenty => 'Entrer en Focus 20';

  @override
  String get pfBlockQuietRepetitions => 'Focus 20 : répétitions silencieuses';

  @override
  String get pfBlockLeaveFocusTwenty => 'Quitter Focus 20';

  @override
  String get pfBlockWakingReturn => 'Retour à l’état de veille';

  @override
  String get pfBlockCloser => 'Clôture';

  @override
  String get pfBlockFinish => 'Terminer';

  @override
  String get pfBlockPremixedPreparation => 'Préparation prémixée';

  @override
  String get labsOpenEyesOpen => 'Visualiseur';

  @override
  String get labsExitFullScreen => 'Quitter le plein écran';

  @override
  String get labsPauseVisuals => 'Mettre les visuels en pause';

  @override
  String get labsResumeVisuals => 'Reprendre les visuels';

  @override
  String get labsReduceMotion => 'Réduire les animations est activé';

  @override
  String get labsVisualFailed =>
      'Impossible de démarrer le visualiseur. Votre audio n’a pas été modifié.';

  @override
  String get labsShowVisualControls => 'Afficher les commandes visuelles';

  @override
  String get labsEnterFullScreen => 'Ouvrir en plein écran';

  @override
  String get labsCloseVisual => 'Fermer le visualiseur';

  @override
  String get labsSelectPreset => 'Choisir un préréglage visuel';

  @override
  String get labsPresetSquares => 'Carrés flottants';

  @override
  String get labsPresetOrbit => 'Lueur orbitale';

  @override
  String get labsPresetRibbons => 'Rubans fluides';

  @override
  String get labsPresetRotation => 'Rotation automatique des préréglages';

  @override
  String get labsRotationOff => 'Désactivée';

  @override
  String labsRotationSeconds(int seconds) {
    return 'Toutes les $seconds secondes';
  }

  @override
  String get offlineEditionRestoreParkedOptions =>
      'Restaurer les options de téléchargement en pause';

  @override
  String get offlineEditionResumeTranscripts =>
      'Reprendre le téléchargement des transcriptions';

  @override
  String get offlineEditionFileActionsQueued =>
      'Les options Copier et Supprimer sont indisponibles tant que des téléchargements sont en attente.';

  @override
  String get offlineEditionQueueSession =>
      'Les téléchargements en attente restent dans la file tant que l’application est ouverte. Après redémarrage, seule l’édition active peut reprendre.';

  @override
  String get offlineEditionQueueAdd => 'Mettre le téléchargement en attente';

  @override
  String get backupChooseDestination =>
      'Choisir l’emplacement d’enregistrement';

  @override
  String get backupChoosingDestination =>
      'Ouverture du sélecteur d’enregistrement…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return 'La sauvegarde contient $sessions sessions et $takes prises vocales réutilisables.';
  }

  @override
  String backupSavedAt(String name, String location) {
    return '$name enregistré et vérifié. Emplacement : $location.';
  }

  @override
  String get timelineBedTransitionLabel =>
      'Fondu de transition des fonds sonores';

  @override
  String get timelineBedTransitionAuto => 'Auto';

  @override
  String timelineBedTransitionDuration(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString s';
  }

  @override
  String get timelineBedTransitionHelp =>
      'Mélange les fonds sonores voisins. Les blocs courts ou l’audio limité peuvent raccourcir le fondu. La voix, les balayages Focus et la fin restent inchangés.';

  @override
  String get helpPreviewUpdatesScreenshot =>
      'Boîte de dialogue de mise à jour de la version Preview pour Android, avec les notes de la version exacte et l’option de télécharger une mise à jour vérifiée.';

  @override
  String get helpPreviewUpdatesCheck =>
      'Dans la version Preview pour Android de GitHub, ouvrez Paramètres → À propos d’OCF → Mises à jour de l’application et touchez Vérifier maintenant. Si vous avez installé OCF via Google Play, vérifiez plutôt les mises à jour dans Google Play.';

  @override
  String get helpPreviewUpdatesPreferences =>
      'Les vérifications automatiques et les notifications de mise à jour sont indépendantes et toutes deux désactivées au départ. Si elles sont activées, les vérifications ont lieu environ une fois par jour lorsque vous ouvrez OCF ou y revenez. Les notifications apparaissent uniquement dans OCF. Vérifier maintenant fonctionne même si les deux options sont désactivées.';

  @override
  String get helpPreviewUpdatesRelease =>
      'La boîte de dialogue de mise à jour affiche les notes de la version exacte lorsqu’elles sont disponibles. Si Android n’a pas autorisé OCF Preview comme source d’installation, l’offre affiche Ouvrir les paramètres d’installation Android avant le téléchargement. Accordez ou refusez l’autorisation. Revenez dans OCF ; l’app vérifie à nouveau l’autorisation, et vous pouvez la vérifier manuellement si nécessaire. Rien ne démarre automatiquement. Avec l’autorisation accordée, choisissez Télécharger la mise à jour vérifiée pour vérifier l’APK compatible et demander son installation. Sur Android 10 ou ultérieur, Enregistrer l’APK vérifié dans Téléchargements permet de vérifier et d’enregistrer plutôt l’APK ; Ouvrir Téléchargements ouvre l’application Fichiers pour que vous puissiez le toucher vous-même. Android exige toujours votre autorisation et votre confirmation. Historique des versions et Ouvrir la version GitHub restent disponibles.';

  @override
  String get helpPreviewUpdatesKeepData =>
      'Sauvegardez et vérifiez d’abord vos données locales. Effectuez la mise à jour sur place avec l’APK Preview signé et vérifié. Si Android refuse de mettre à jour l’application existante, arrêtez-vous. Ne la désinstallez pas et n’effacez pas ses données. Les installations Google Play sont mises à jour par Google Play.';

  @override
  String get directUpdateTitle => 'Mises à jour de l’application';

  @override
  String get directUpdateAutomatic =>
      'Vérifier automatiquement les mises à jour';

  @override
  String get directUpdateNotifications =>
      'Afficher les notifications de mise à jour';

  @override
  String get directUpdateCheck => 'Vérifier maintenant';

  @override
  String get directUpdateChecking => 'Vérification des mises à jour…';

  @override
  String get directUpdateCurrent =>
      'Aucune mise à jour compatible n’a été trouvée.';

  @override
  String get directUpdateCheckFailed =>
      'Impossible de vérifier les mises à jour. Réessayez.';

  @override
  String get directUpdateLinkFailed => 'Impossible d’ouvrir le lien.';

  @override
  String get directUpdatePreferencesFailed =>
      'Impossible de charger ou d’enregistrer les réglages de mise à jour.';

  @override
  String get directUpdateRetry => 'Réessayer';

  @override
  String directUpdateAvailable(String version) {
    return 'La mise à jour $version est disponible';
  }

  @override
  String directUpdateSize(String size) {
    return 'Taille du téléchargement : $size';
  }

  @override
  String directUpdateMiB(String amount) {
    return '$amount Mio';
  }

  @override
  String directUpdateKiB(String amount) {
    return '$amount Kio';
  }

  @override
  String get directUpdateNotesMissing =>
      'Les notes de cette version ne sont pas disponibles.';

  @override
  String directUpdateWhatsNew(String version) {
    return 'Nouveautés de la version $version';
  }

  @override
  String get directUpdateReleaseHistory => 'Historique des versions sur GitHub';

  @override
  String get directUpdateRelease => 'Ouvrir la version GitHub';

  @override
  String get directUpdateClose => 'Fermer';

  @override
  String get directUpdateOffline =>
      'Impossible de joindre GitHub. Vérifiez votre connexion et réessayez.';

  @override
  String get directUpdateRateLimited =>
      'GitHub limite actuellement les vérifications de mise à jour. Réessayez plus tard.';

  @override
  String get directInstallStart => 'Télécharger la mise à jour vérifiée';

  @override
  String get directInstallCancel => 'Annuler le téléchargement';

  @override
  String get directInstallCancelling => 'Annulation…';

  @override
  String get directInstallVerifying => 'Vérification de l’APK téléchargé…';

  @override
  String directInstallDownloading(String percent) {
    return 'Téléchargement de la mise à jour… $percent';
  }

  @override
  String get directInstallConfirmAndroid =>
      'Android vous demandera de confirmer la mise à jour. Vous pourrez l’annuler à cette étape.';

  @override
  String get directInstallFailed =>
      'Impossible de préparer cette mise à jour. Réessayez ou ouvrez sa version GitHub.';

  @override
  String get directInstallNotAllowed =>
      'Android n’a pas approuvé OCF Preview comme source d’installation. Rien n’a été installé. Vous pouvez plutôt ouvrir la version GitHub.';

  @override
  String get directInstallSaveDownloads =>
      'Enregistrer l’APK vérifié dans Téléchargements';

  @override
  String get directInstallSavedDownloads =>
      'APK vérifié enregistré dans Téléchargements. Ouvrez Téléchargements dans Fichiers et touchez l’APK pour demander la mise à jour. Android exige toujours votre confirmation.';

  @override
  String get directInstallOpenDownloads => 'Ouvrir Téléchargements';

  @override
  String get directInstallDownloadsFailed =>
      'Impossible d’ouvrir Téléchargements. Ouvrez l’application Fichiers et choisissez Téléchargements.';

  @override
  String get directInstallCheckingPermission =>
      'Vérification de l’autorisation d’installation Android…';

  @override
  String get directInstallCheckPermission =>
      'Vérifier à nouveau l’autorisation';

  @override
  String get directInstallPermissionHint =>
      'Dans les paramètres Android, autorisez les installations depuis cette source, puis revenez ici. Android vous demandera toujours de confirmer la mise à jour.';

  @override
  String get directInstallOpenSettings =>
      'Ouvrir les paramètres d’installation Android';

  @override
  String get directInstallSourceReady =>
      'Android autorise maintenant OCF Preview à demander l’installation. Touchez Télécharger la mise à jour vérifiée pour continuer.';

  @override
  String get directInstallSettingsFailed =>
      'Impossible d’ouvrir les paramètres d’installation Android. Vous pouvez plutôt ouvrir la version GitHub.';

  @override
  String get directInstallInvalid =>
      'Le paquet n’a pas passé la vérification. Rien n’a été installé.';

  @override
  String get directInstallCancelled =>
      'Téléchargement de la mise à jour annulé.';

  @override
  String get linuxUpdateCheck => 'Vérifier les mises à jour Preview sur GitHub';

  @override
  String get linuxUpdateNone =>
      'Aucune version Preview Debian compatible plus récente n’a été trouvée sur GitHub.';

  @override
  String get linuxUpdateUnavailable =>
      'Impossible de vérifier les mises à jour sur GitHub. Réessayez plus tard.';

  @override
  String linuxUpdatePrompt(String tag) {
    return 'Télécharger $tag ?';
  }

  @override
  String linuxUpdateExplain(String bytes) {
    return 'OCF téléchargera $bytes octets depuis GitHub, vérifiera le paquet Debian et demandera au programme d’installation de votre système de l’ouvrir. Les sommes de contrôle GitHub ne sont pas des signatures indépendantes. Votre système d’exploitation contrôle l’autorisation. OCF n’autorise pas et n’installe pas la mise à jour.';
  }

  @override
  String get linuxUpdateCancel => 'Annuler';

  @override
  String get linuxUpdateDownload =>
      'Télécharger et ouvrir le programme d’installation';

  @override
  String get linuxUpdateSent =>
      'Transmis au gestionnaire du système. Terminez dans votre programme d’installation de paquets ; OCF n’a pas vérifié l’installation.';

  @override
  String get linuxUpdateFallback =>
      'Le programme d’installation du système ne s’est pas ouvert. Vous pouvez ouvrir manuellement le fichier vérifié.';

  @override
  String get linuxUpdateFailed =>
      'Impossible de préparer et de vérifier le téléchargement. Rien n’a été transmis au programme d’installation. Ouvrez la version GitHub exacte pour un téléchargement manuel.';

  @override
  String linuxUpdateNotesTitle(String tag) {
    return 'Notes de version de $tag (telles que publiées sur GitHub)';
  }

  @override
  String get linuxUpdateClose => 'Fermer';

  @override
  String linuxUpdateVersion(String tag, String bytes) {
    return '$tag • $bytes octets';
  }

  @override
  String get linuxUpdateNotes => 'Lire les notes de version exactes';

  @override
  String get linuxUpdateInstall => 'Installer cette version Preview de GitHub';

  @override
  String get linuxUpdateGitHub => 'Ouvrir la version exacte sur GitHub';

  @override
  String get linuxUpdateCopy => 'Copier le chemin du paquet vérifié';

  @override
  String get linuxUpdateUseFile =>
      'Si le programme d’installation ne s’est pas ouvert, utilisez ce fichier avec votre gestionnaire de paquets ou téléchargez manuellement la version depuis GitHub.';

  @override
  String get linuxUpdateHeld =>
      'Un téléchargement vérifié est déjà réservé pour cette session de connexion. Utilisez le fichier existant si vous disposez toujours de son chemin, ou téléchargez-le manuellement depuis GitHub. La déconnexion efface le téléchargement temporaire.';

  @override
  String get linuxUpdateCleanup =>
      'Ne supprimez le paquet temporaire qu’après la fermeture du programme d’installation du système. Sinon, la copie reste dans le stockage de la session utilisateur jusqu’à la déconnexion.';

  @override
  String get linuxUpdateRemove => 'Supprimer le paquet temporaire';

  @override
  String get linuxUpdateReopen => 'Ouvrir à nouveau le paquet vérifié';

  @override
  String get linuxUpdateReopenFailed =>
      'Impossible de vérifier à nouveau ce paquet pour la version Preview actuellement installée. Rien n’a été transmis au programme d’installation.';

  @override
  String get linuxUpdateRemoveFailure =>
      'Impossible de supprimer le paquet temporaire. Il reste disponible pour cette session de connexion.';

  @override
  String timelineBlockClock(String start, String end, String duration) {
    return 'Entrée $start · Sortie $end · Durée $duration';
  }

  @override
  String timelineBlockDuration(String duration) {
    return 'Durée $duration';
  }

  @override
  String get timelineSilentBlockHint =>
      'Si aucun audio n’est sélectionné, il s’agit d’un bloc silencieux à durée définie.';

  @override
  String get timelineBackgroundLabel => 'Fond sonore continu';

  @override
  String get timelineBackgroundOff => 'Aucun';

  @override
  String get timelineBackgroundWhite => 'Bruit blanc';

  @override
  String get timelineBackgroundPink => 'Bruit rose';

  @override
  String get timelineBackgroundBrown => 'Bruit brun';

  @override
  String get timelineBackgroundHelp =>
      'Joué en arrière-plan pendant toute la chronologie, y compris les blocs à durée définie sans audio.';

  @override
  String get timelineCueLabel => 'Son de transition entre les blocs';

  @override
  String get timelineCueOff => 'Aucun';

  @override
  String get timelineCueChime => 'Carillon doux';

  @override
  String get timelineCueGong => 'Gong doux';

  @override
  String get timelineCueHelp =>
      'Retentit lorsque le bloc suivant commence son fondu d’entrée, ou à son heure d’entrée s’il n’y a pas de fondu anticipé. Aucun son au début de la lecture. Se déplacer au milieu d’un son en ignore la durée restante.';

  @override
  String get timelineCueTimingHint =>
      'Le son de transition suit la jonction réelle des fonds sonores, qui peut commencer avant l’heure d’entrée.';

  @override
  String get timelineMixEngineUnsupported =>
      'Ce moteur audio ne prend pas en charge les blocs silencieux, les fonds sonores ou les sons de transition.';

  @override
  String get timelineOptionalSounds => 'Sons facultatifs de la chronologie';

  @override
  String get helpTimelineSounds =>
      'Dans Créer → Chronologie → Sons facultatifs de la chronologie, ajoutez un bruit blanc, rose ou brun continu, un bruit rose à balayage stéréo lent, de la pluie ou le ressac de l’océan, et choisissez un carillon ou un gong pour les transitions. Les deux sont facultatifs et désactivés par défaut. Pour créer un bloc silencieux à durée définie, fixez une durée et laissez le fond sonore et la voix vides. Si vous activez un fond sonore continu, il continue de jouer pendant ce bloc. La pluie et l’océan utilisent les mêmes sons inclus que la Lecture rapide et fonctionnent hors ligne. Le fondu de transition mélange les fonds sonores voisins ; Auto conserve le fondu précédent et des blocs courts ou un audio limité peuvent raccourcir les fondus plus longs. Le fondu entre fonds sonores ne change pas les voix, les balayages Focus ni la fin. Les enregistrements de terrain (pluie et océan en stéréo, mer en mono) sont distincts des sons synthétiques de pluie et de vagues. Consultez les crédits CC0 et les auteurs dans Paramètres → Licences open source. Choisissez Bibliothèque, Préréglages ou Choisir un fichier pour le fond continu ; les fichiers personnalisés sont copiés dans la bibliothèque pour la chronologie enregistrée. Les clips vocaux acceptent la narration ou les affirmations et les fonds des blocs proposent les préréglages Focus officiels.';

  @override
  String get helpTimelineClock =>
      'Entrée et Sortie indiquent les temps logiques du bloc. Le son de transition peut commencer avant Entrée si le fond sonore suivant commence son fondu d’entrée plus tôt. Il n’est pas joué lorsque la chronologie démarre et se déplacer au milieu d’un signal en ignore la fin. La lecture et le FLAC utilisent le même mixage.';

  @override
  String get winUpdateCheck => 'Vérifier les mises à jour Windows';

  @override
  String get winUpdateNone =>
      'Aucun programme d’installation Windows plus récent n’est disponible.';

  @override
  String get winUpdateError =>
      'Impossible de vérifier la mise à jour Windows. Réessayez ou consultez la page officielle des versions.';

  @override
  String get winUpdateDownload => 'Télécharger le programme d’installation';

  @override
  String get winUpdateCopyInstaller =>
      'Copier le chemin du programme d’installation';

  @override
  String get winUpdatePathCopied =>
      'Chemin du programme d’installation copié. Ouvrez-le dans l’Explorateur de fichiers et suivez les invites Windows.';

  @override
  String get winUpdateWaiting =>
      'En attente de Windows. Consultez la barre des tâches pour rechercher une invite de sécurité ou d’installation et examinez-la. Vous pouvez fermer cette boîte de dialogue et continuer à utiliser OCF pendant la réponse de Windows. N’ouvrez pas de seconde copie.';

  @override
  String get winUpdateOpen => 'Ouvrir le programme d’installation Windows';

  @override
  String get winUpdateUnsigned =>
      'Ce programme d’installation n’est pas signé. Son téléchargement a été vérifié à l’aide du SHA-256 publié sur GitHub ; il ne s’agit pas d’une signature d’éditeur. Windows peut afficher un avertissement de sécurité. Enregistrez votre travail, puis fermez OCF normalement lorsque le programme d’installation le demande. Rien ne se ferme automatiquement.';

  @override
  String winUpdateNotes(String version) {
    return 'Nouveautés de la version $version';
  }

  @override
  String winUpdateVersion(String version) {
    return 'Mise à jour Windows $version';
  }

  @override
  String get winUpdateHelpTitle =>
      'Mises à jour du programme d’installation Windows';

  @override
  String get winUpdateHelpCheck =>
      'Dans l’édition Windows Setup installée pour l’utilisateur, ouvrez Paramètres → À propos d’OCF → Vérifier les mises à jour Windows. Choisissez si vous souhaitez télécharger un programme d’installation plus récent. Aucune vérification ni aucun téléchargement ne se fait automatiquement. Les éditions ZIP portables et celles des boutiques d’applications sont mises à jour via leurs propres canaux.';

  @override
  String get winUpdateHelpConsent =>
      'Une fois le téléchargement vérifié, choisissez si vous souhaitez ouvrir le programme d’installation. Celui-ci n’est pas signé et Windows peut vous avertir. Enregistrez votre travail et fermez OCF normalement si le programme d’installation le demande. Annulez si vous souhaitez continuer à utiliser votre version actuelle.';

  @override
  String get winUpdateOpenNotes => 'Ouvrir les notes de version';

  @override
  String get translationReportReport => 'Signaler un problème de traduction';

  @override
  String get translationReportLabel => 'Traduction communautaire provisoire';

  @override
  String get translationReportDraftButton => 'Ouvrir le brouillon de courriel';

  @override
  String get translationReportDiscordButton =>
      'Ouvrir le Discord officiel d’OCF';

  @override
  String get translationReportCopyButton => 'Copier le modèle';

  @override
  String get translationReportPrivacy =>
      'Vérifiez le modèle et ajoutez votre correction dans votre courriel ou sur Discord. L’application n’envoie rien.';

  @override
  String get translationReportEmailFailure =>
      'Impossible d’ouvrir le courriel. Vous pouvez copier le modèle.';

  @override
  String get translationReportDiscordFailure =>
      'Impossible d’ouvrir Discord. Vous pouvez copier le lien affiché ici.';

  @override
  String get translationReportCopied => 'Modèle copié.';

  @override
  String get translationReportCopyFailure =>
      'Impossible de copier le modèle. Vous pouvez sélectionner le texte.';

  @override
  String get translationReportLanguage => 'Langue';

  @override
  String get translationReportReference => 'Référence';

  @override
  String get translationReportSurface => 'Section';

  @override
  String get translationReportVersion => 'Version de l’application';

  @override
  String get translationReportUnknown => 'Indisponible';

  @override
  String get translationReportCorrection => 'Correction proposée';

  @override
  String get labsVisualSource => 'Source visuelle';

  @override
  String get labsVisualSourceAudio => 'Audio (par défaut)';

  @override
  String get labsVisualSourceIndependent =>
      'Signal indépendant (silencieux, non lié à Focus)';

  @override
  String get labsVisualSourceFlow => 'Flux fluide (silencieux)';

  @override
  String get labsVisualSourceReference =>
      'Référence du profil Focus (lente, non synchronisée en phase)';

  @override
  String get labsVisualSourceMeasured => 'Stéréo mesurée (expérimental)';

  @override
  String get labsMeasuredUnavailable =>
      'L’analyse mesurée n’est pas disponible dans cette version.';

  @override
  String get labsMeasuredWaiting =>
      'En attente de quatre secondes d’audio stéréo continu…';

  @override
  String get labsMeasuredAmbiguous =>
      'Mesure stéréo incertaine. Aucune couche mesurée n’est utilisée.';

  @override
  String get labsMeasuredMultiple =>
      'Plusieurs paires stéréo distinctes ont été mesurées. Choisissez une couche à suivre.';

  @override
  String get labsMeasuredLayerLost =>
      'La couche sélectionnée n’est plus fiable. Choisissez à nouveau une couche lorsqu’elle est disponible.';

  @override
  String get labsMeasuredChooseLayer => 'Choisir une couche mesurée';

  @override
  String get labsMeasuredFallback =>
      'Mouvement visuel indépendant (non mesuré et non lié à Focus).';

  @override
  String get labsMeasuredNoSignal =>
      'Aucune paire stéréo fiable n’a été mesurée.';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return 'Candidat : gauche $left Hz, droite $right Hz, différence $difference Hz.';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return 'Modulation d’amplitude possible : $rate Hz.';
  }

  @override
  String get playbackEffectsTitle => 'Effet audio détecté';

  @override
  String get playbackEffectsSpatial =>
      'L’audio spatial est activé pour cette sortie.';

  @override
  String get playbackEffectsMono => 'L’audio mono est activé.';

  @override
  String get playbackEffectsRecommendation =>
      'Pour OCF, désactivez ces effets afin de préserver les canaux gauche et droit d’origine.';

  @override
  String get playbackEffectsContinue => 'Lire quand même';

  @override
  String get shellNativeAudioUnavailable =>
      'L’audio natif n’est pas disponible dans cette version.';

  @override
  String get shellWelcomeChoiceNotSaved =>
      'Impossible d’enregistrer votre choix. Réessayez.';

  @override
  String get shellPersonalLearnedWriteFailed =>
      'Impossible d’enregistrer la progression d’apprentissage de cette fonction.';

  @override
  String get shellOfficialLearnedWriteFailed =>
      'Impossible de marquer localement l’enregistrement terminé comme appris.';

  @override
  String get shellStorageInUse =>
      'Le stockage OCF est déjà ouvert dans une autre fenêtre. Utilisez cette fenêtre ou fermez-la d’abord.';

  @override
  String get shellStorageOpenFailed =>
      'Impossible d’ouvrir le stockage audio local.';

  @override
  String get shellDataLocationUnreadable =>
      'L’enregistrement de l’emplacement des données de l’application est illisible.';

  @override
  String shellDataFolderUnavailable(String path) {
    return 'Dossier de données de l’application indisponible : $path. Reconnectez son lecteur et redémarrez OCF.';
  }

  @override
  String shellDataFolderCopied(String path) {
    return 'Données de l’application copiées. Votre dossier précédent a été conservé à l’emplacement $path.';
  }

  @override
  String shellDataFolderSwitchFailed(String path) {
    return 'Impossible de changer de dossier de données de l’application. OCF utilise toujours $path. Vérifiez la destination et redémarrez, ou annulez la modification.';
  }

  @override
  String get practiceCategoryLettingGo => 'Lâcher prise et croyances';

  @override
  String get practiceCategorySelfKindness =>
      'Bienveillance envers soi et respect du corps';

  @override
  String get practiceCategoryConfidence => 'Confiance et limites';

  @override
  String get practiceCategoryCalm => 'Calme et stabilité';

  @override
  String get practiceCategoryPurpose => 'But et valeurs';

  @override
  String get practiceCategoryGratitude => 'Gratitude et opportunités';

  @override
  String get practiceCategoryConnection => 'Amour et amitié';

  @override
  String get practiceCategoryCreativity => 'Créativité';

  @override
  String get practiceCategoryFollowThrough => 'Motivation et persévérance';

  @override
  String get practiceCategoryLearning => 'Apprentissage et concentration';

  @override
  String get practiceCategoryWork => 'Travail et travail d’équipe';

  @override
  String get practiceCategoryPerspective => 'Perspective et choix quotidiens';

  @override
  String get prInvalidDraft =>
      'Saisissez une affirmation de 1 à 500 caractères et une catégorie valide.';

  @override
  String get prLibraryFull =>
      'La bibliothèque d’affirmations personnelles est pleine.';

  @override
  String get prNoLongerExists => 'Cette affirmation n’existe plus.';

  @override
  String get prSavedDataUnreadable =>
      'Les données enregistrées du site web sont illisibles ; rien n’a changé.';

  @override
  String get prSavedLibraryLimit =>
      'La bibliothèque enregistrée du site web a atteint sa taille maximale.';

  @override
  String get mrRoutineChanged =>
      'Votre routine a changé ailleurs. Rouvrez l’éditeur avant d’enregistrer.';

  @override
  String get mrAffirmationsChanged =>
      'Vos affirmations du matin ont changé ailleurs. Rouvrez l’éditeur avant d’enregistrer.';

  @override
  String get atSavedNotPinned =>
      'Piste enregistrée, mais impossible de l’épingler. Vous pouvez l’ajouter depuis Ma routine du matin.';

  @override
  String get atChooseAffirmationRecording =>
      'Choisissez un enregistrement d’affirmations.';

  @override
  String get atChooseSoundBed =>
      'Choisissez un fond sonore ou un enregistrement d’ambiance.';

  @override
  String get atRestoreMissingAudio =>
      'Restaurez l’audio manquant avant d’enregistrer cette session.';

  @override
  String get atIdenticalSession =>
      'Une session enregistrée identique existe déjà. Aucune session ni aucun raccourci n’a été modifié.';

  @override
  String get atRecipeTooLarge =>
      'Cette recette de session est trop volumineuse.';

  @override
  String get atSessionStorageUnavailable =>
      'Le stockage des sessions enregistrées est indisponible.';

  @override
  String get atAddBlockBeforeSave =>
      'Ajoutez un bloc avant d’enregistrer cette session.';

  @override
  String get timelineTitle => 'Chronologie de la session';

  @override
  String get timelineDefaultName => 'Ma chronologie';

  @override
  String get timelineChangedBlock =>
      'Ce bloc a changé. Revenez à la bibliothèque et vérifiez à nouveau l’enregistrement.';

  @override
  String get timelineOpenFailed =>
      'Impossible d’ouvrir la chronologie enregistrée. Le fichier existant n’a pas été modifié.';

  @override
  String get timelineNeedBlockNamed =>
      'Ajoutez un bloc avant d’enregistrer une session.';

  @override
  String get timelineUpdated => 'Session enregistrée mise à jour.';

  @override
  String get timelineNamedSaved =>
      'Session nommée enregistrée. Ajoutez-la dans Ma routine du matin quand vous le souhaitez.';

  @override
  String get timelineSaveNamedFailed =>
      'Impossible d’enregistrer la session nommée. Votre brouillon a été conservé.';

  @override
  String get timelineNeedBlockPlay =>
      'Ajoutez un bloc de construction avant de démarrer la lecture.';

  @override
  String get timelineBlocksSaved =>
      'Blocs de construction enregistrés. Ajoutez-les à l’ordre de lecture pour les écouter.';

  @override
  String get timelineDraftSaved =>
      'Chronologie et blocs réutilisables enregistrés sur cet appareil.';

  @override
  String get timelineSaveFailed => 'Impossible d’enregistrer la chronologie.';

  @override
  String get timelineNeedBlockExport =>
      'Ajoutez un bloc de construction avant d’exporter.';

  @override
  String get timelineCoverNamed =>
      'Pochette et nom mis à jour. Utilisez Enregistrer les modifications pour les conserver.';

  @override
  String get timelineCoverWorking =>
      'Pochette et nom mis à jour. Enregistrez la chronologie pour les conserver sur cet appareil.';

  @override
  String get timelineBlockKept =>
      'Bloc conservé dans votre bibliothèque. Ajoutez-le à l’ordre de lecture pour l’écouter.';

  @override
  String get timelineBrowseSaved => 'Parcourir les blocs enregistrés';

  @override
  String timelineVoiceCount(int count) {
    return '$count extraits vocaux';
  }

  @override
  String timelineBlockAdded(String title) {
    return '$title ajouté à l’ordre de lecture.';
  }

  @override
  String get timelineSetLevels => 'Définir les niveaux de la chronologie';

  @override
  String get timelineSetLevelsHelp =>
      'Définit le même niveau partout où cet audio est utilisé dans l’ordre de lecture, en remplaçant les niveaux individuels. Les enregistrements prémixés et les blocs de construction enregistrés restent inchangés.';

  @override
  String get timelineSetBedLevel => 'Définir le niveau du fond sonore';

  @override
  String timelineBedLevel(int number) {
    return 'Fond sonore : $number%';
  }

  @override
  String get timelineSetVoiceLevel => 'Définir le niveau des extraits vocaux';

  @override
  String timelineVoiceLevel(int number) {
    return 'Extraits vocaux : $number%';
  }

  @override
  String get timelineApplyLevels => 'Appliquer les niveaux';

  @override
  String get timelineLevelsNamed =>
      'Niveaux de l’ordre de lecture mis à jour. Utilisez Enregistrer les modifications pour les conserver.';

  @override
  String get timelineLevelsWorking =>
      'Niveaux de l’ordre de lecture mis à jour. Enregistrez la chronologie pour les conserver.';

  @override
  String get timelineAddSavedHint =>
      'Ajoutez un bloc enregistré à l’ordre de lecture pour activer la lecture.';

  @override
  String get timelineKeepCurrent => 'Conserver comme chronologie actuelle';

  @override
  String get timelineSave => 'Enregistrer la chronologie';

  @override
  String get timelineSaveNamed => 'Enregistrer comme session nommée';

  @override
  String get timelinePlay => 'Lire la chronologie';

  @override
  String timelineTemplate(String title) {
    return 'Personnalisé d’après $title';
  }

  @override
  String get timelineIntro =>
      'Créez des blocs réutilisables, puis ajoutez-les dans l’ordre de votre choix. Ajouter deux fois un bloc le joue deux fois.';

  @override
  String get timelineImported =>
      'Chronologie importée. Lisez-la sans remplacer votre brouillon actuel.';

  @override
  String get timelineCustomCopy =>
      'Copie personnalisée. Elle commence uniquement avec les blocs de ce modèle. Lisez-la sans remplacer votre brouillon actuel.';

  @override
  String get timelineName => 'Nom de la chronologie';

  @override
  String get timelineLimit => 'Limite de durée totale (facultatif)';

  @override
  String get timelineLimitExample => 'Par exemple 15:00';

  @override
  String get timelineLimitHelp =>
      'Laissez vide pour lire chaque bloc dans son intégralité.';

  @override
  String get timelineEnding => 'Fin';

  @override
  String get timelineNoSignal => 'Aucun signal supplémentaire';

  @override
  String get timelineLeaveAsleep => 'Rester endormi';

  @override
  String get timelineWakingSignal => 'Signal de réveil C1';

  @override
  String get timelineWakingTail =>
      'Jouer le signal de réveil pendant les dernières';

  @override
  String get timelineTimeFormat => 'Secondes ou minutes:secondes';

  @override
  String get timelineWakingHelp =>
      'Par exemple, 30 ou 1:00. Le signal apparaît et s’estompe progressivement dans le dernier bloc lisible, sans ajouter de temps. Il n’ajoute aucune instruction parlée.';

  @override
  String get timelineLegacyHelp =>
      'Cette chronologie possède déjà des marqueurs temporels exacts. Conservez-les ou passez à une durée calculée depuis la fin.';

  @override
  String get timelineUseLastDuration =>
      'Utiliser plutôt une durée dans le dernier bloc';

  @override
  String get timelineWakingReturnComplete =>
      'Retour à l’état de veille terminé';

  @override
  String get timelineCloserStarts => 'Début du premier mot de clôture';

  @override
  String get timelineCloserEnds => 'Fin du dernier mot de clôture';

  @override
  String get timelineMarkerExample => 'Par exemple 1:35';

  @override
  String get timelinePortability =>
      'Exporter la chronologie ou choisir la pochette';

  @override
  String get timelineOrder => 'Ordre de lecture';

  @override
  String get timelineNoBlocks =>
      'Rien n’est en attente. Créez un bloc ou choisissez-en un dans votre bibliothèque.';

  @override
  String timelineTotal(String duration) {
    return 'Total avant la limite de durée : $duration';
  }

  @override
  String timelineNumberedBlock(int number, String title) {
    return '$number. $title';
  }

  @override
  String timelineMoveUp(int number) {
    return 'Déplacer le bloc $number vers le haut';
  }

  @override
  String timelineMoveDown(int number) {
    return 'Déplacer le bloc $number vers le bas';
  }

  @override
  String timelineEditBlock(int number) {
    return 'Modifier le bloc $number';
  }

  @override
  String timelineRemoveBlock(int number) {
    return 'Retirer le bloc $number';
  }

  @override
  String get timelineReusable => 'Blocs de construction réutilisables';

  @override
  String get timelineSavedStay =>
      'Les blocs enregistrés restent dans votre bibliothèque jusqu’à ce que vous en choisissiez un.';

  @override
  String get timelineEditsLocal =>
      'Les modifications effectuées ici ne changent pas les blocs déjà ajoutés à votre chronologie.';

  @override
  String get timelineNewBlock => 'Nouveau bloc de construction';

  @override
  String get timelineNoMedia =>
      'Choisissez un fond sonore Focus officiel dans un nouveau bloc ou ajoutez de l’audio local à votre bibliothèque.';

  @override
  String timelineEditSaved(String title) {
    return 'Modifier le bloc enregistré $title';
  }

  @override
  String timelineAddedNumber(String title, int number) {
    return '$title ajouté en tant que bloc $number.';
  }

  @override
  String timelineAddSaved(String title) {
    return 'Ajouter $title à l’ordre de lecture';
  }

  @override
  String timelineRemoveSaved(String title) {
    return 'Retirer $title des blocs enregistrés';
  }

  @override
  String get timelineErrorTimingMethod =>
      'Choisissez une seule méthode de programmation du signal de réveil C1.';

  @override
  String get timelineErrorMarkerOrder =>
      'Placez la clôture après le retour à l’état de veille, et son dernier mot après le début de la clôture.';

  @override
  String get timelineErrorIncomplete =>
      'Les temps de la chronologie sont incomplets.';

  @override
  String timelineErrorSweepLength(String title) {
    return '« $title » nécessite 30 secondes avant la jonction et 4 secondes dans le bloc suivant pour son balayage.';
  }

  @override
  String timelineErrorSweepOverlap(String title) {
    return 'Le balayage après « $title » chevauche un autre balayage ou la limite de durée. Ajustez la chronologie ou désactivez le balayage.';
  }

  @override
  String get timelineErrorFinalExit =>
      'Désactivez le signal de sortie du dernier bloc pour terminer la session en restant endormi.';

  @override
  String timelineErrorExitSweep(String title) {
    return 'Le signal de sortie de « $title » chevauche un balayage stéréo.';
  }

  @override
  String timelineErrorExitWaking(String title) {
    return 'Le signal de sortie de « $title » chevauche le retour à l’état de veille de la session.';
  }

  @override
  String get timelineErrorSleepBlock =>
      'Le dernier bloc lisible est le sommeil en Focus 20. Choisissez Rester endormi ou ajoutez une fin à l’état de veille.';

  @override
  String get timelineErrorWakingSweep =>
      'Le signal de réveil chevaucherait un balayage stéréo. Raccourcissez sa durée ou désactivez le balayage.';

  @override
  String get timelineErrorFinalBlock =>
      'Ajoutez un bloc final pour le signal de réveil C1.';

  @override
  String timelineErrorNeedTail(String duration) {
    return 'Le signal de réveil C1 nécessite 30 secondes après le dernier mot prononcé. Ajoutez ou prévoyez au moins $duration secondes supplémentaires, ou désactivez le signal.';
  }

  @override
  String get timelineErrorC1Sleep =>
      'Le signal de réveil C1 ne peut pas être joué pendant ou avant un bloc de sommeil en Focus 20. Placez le retour à l’état de veille après ce bloc ou choisissez Rester endormi.';

  @override
  String get timelineErrorC1Sweep =>
      'Le signal de réveil C1 chevauche un balayage stéréo. Ajustez les temps de fin ou désactivez ce balayage.';

  @override
  String get timelineErrorTooLarge =>
      'La bibliothèque de chronologies est trop volumineuse.';

  @override
  String get timelineErrorInvalid =>
      'Cet élément de chronologie a un format invalide.';

  @override
  String get timelineErrorIdentity =>
      'Identité de fonction personnelle invalide.';

  @override
  String timelinePercent(int number) {
    return '$number%';
  }

  @override
  String get timelineErrorNamedAudio =>
      'Restaurez l’audio manquant avant d’enregistrer cette session.';

  @override
  String get timelineErrorNamedCover =>
      'Restaurez la pochette enregistrée avant de modifier cette session.';

  @override
  String get timelineErrorNamedSize =>
      'Cette recette de session est trop volumineuse.';

  @override
  String get timelineErrorNamedIdentity =>
      'La session enregistrée ne correspond pas à son identifiant.';

  @override
  String settingsLocationSemantics(String path) {
    return 'Emplacement : $path';
  }

  @override
  String get reminderCustomEditTitle => 'Modifier le test personnalisé';

  @override
  String get reminderCustomEditorHelp =>
      'Utilisez un test sûr que vous pouvez effectuer sans force ni risque. Le texte personnalisé reste sur cet appareil. Android détermine si les détails des notifications s’affichent sur l’écran de verrouillage.';

  @override
  String get reminderCustomNameLabel => 'Nom du test';

  @override
  String get reminderCustomPromptLabel => 'Ce qu’il faut vérifier';

  @override
  String get reminderCustomUse => 'Utiliser ce test';

  @override
  String get reminderCustomInvalid =>
      'Saisissez un nom court et une instruction d’une ligne pour votre test.';

  @override
  String get backupPrepareSpaceLow =>
      'Espace libre insuffisant pour préparer cette sauvegarde. Libérez de l’espace et réessayez.';

  @override
  String get backupSelectedSpaceLimit =>
      'Les fichiers de sauvegarde sélectionnés dépassent la limite de préparation.';

  @override
  String get backupPrepareSpaceUnavailable =>
      'Impossible de vérifier l’espace nécessaire à la préparation de cette sauvegarde.';

  @override
  String get backupPrepareSelectedSpaceUnavailable =>
      'Impossible de vérifier l’espace nécessaire à la préparation des éléments de sauvegarde sélectionnés.';

  @override
  String get backupRestoreSpaceUnavailable =>
      'Impossible de vérifier l’espace nécessaire à la restauration de cette sauvegarde. Réessayez cette vérification.';

  @override
  String backupRestoreSpaceRetry(int extraMiB) {
    return 'Espace libre insuffisant pour restaurer. Libérez au moins $extraMiB Mio, puis réessayez cette vérification. Vous n’avez pas besoin de rouvrir la sauvegarde.';
  }

  @override
  String get workingMixSaved => 'Mixage enregistré sur cet appareil.';

  @override
  String get workingMixTimingInvalid =>
      'Vérifiez les temps des extraits parlés avant d’enregistrer.';

  @override
  String get workingMixSaveFailed => 'Impossible d’enregistrer le mixage.';

  @override
  String get sessionUiNeedName => 'Saisissez un nom de session.';

  @override
  String get sessionUiPickerFile =>
      'Le sélecteur du système a renvoyé un fichier inattendu.';

  @override
  String get sessionUiCoverImage => 'Image de pochette';

  @override
  String get sessionUiCoverReady =>
      'Pochette prête. Appliquez-la ou incluez-la dans un ZIP de session.';

  @override
  String get sessionUiCoverOpenFailed =>
      'Impossible d’ouvrir cette image de pochette.';

  @override
  String sessionUiCompactExported(String size, String fullSize) {
    return 'Session compacte exportée : $size au lieu de $fullSize.';
  }

  @override
  String sessionUiFullExported(String size) {
    return 'Session exportée avec les sources complètes ($size). Aucune copie plus petite et vérifiée n’était disponible.';
  }

  @override
  String get sessionUiExported => 'Session exportée.';

  @override
  String get sessionUiRestoreSources =>
      'Restaurez toutes les sources avant d’exporter la session actuelle.';

  @override
  String get sessionUiZipCoverFailed =>
      'Impossible de créer la pochette pour ce ZIP.';

  @override
  String get sessionUiFileType => 'Session OCF';

  @override
  String get sessionUiExportCancelled => 'Exportation annulée.';

  @override
  String get sessionUiExportFailed =>
      'Impossible de terminer l’exportation de la session. Vérifiez la destination et l’espace libre.';

  @override
  String get sessionUiAudioNeedBlock =>
      'Ajoutez un bloc à l’ordre de lecture avant d’exporter l’audio.';

  @override
  String get sessionUiCoverPrepareFailed =>
      'Impossible de préparer la pochette de la session.';

  @override
  String get sessionUiFlacType => 'Audio FLAC';

  @override
  String get sessionUiAudioCancelled => 'Exportation audio annulée.';

  @override
  String get sessionUiNameExists =>
      'Un fichier porte déjà ce nom. Choisissez un autre nom.';

  @override
  String get sessionUiFlacSaved => 'Audio FLAC enregistré.';

  @override
  String get sessionUiAudioSaveFailed => 'Impossible d’enregistrer l’audio.';

  @override
  String get sessionUiAudioExportFailed =>
      'Impossible d’exporter l’audio. Vérifiez les sources et l’espace libre.';

  @override
  String get sessionUiImportCancelled => 'Importation annulée.';

  @override
  String get sessionUiChoosePack => 'Choisissez un JSON ou un ZIP de session.';

  @override
  String sessionUiVerifiedFiles(int count) {
    return '$count fichier(s) audio vérifié(s) dans cette session.';
  }

  @override
  String sessionUiOrderedBlocks(int count) {
    return '$count blocs de chronologie ordonnés';
  }

  @override
  String get sessionUiImportedCover => 'Pochette de session importée';

  @override
  String get sessionUiRelinkSources =>
      'Sources manquantes. Ajoutez les fichiers correspondants dans la bibliothèque pour les relier à nouveau :';

  @override
  String get sessionUiNoAutoPlay =>
      'La session s’ouvrira sans démarrer la lecture.';

  @override
  String get sessionUiImport => 'Importer une session';

  @override
  String get sessionUiImportFailed =>
      'Impossible d’importer cette session. Rien dans votre bibliothèque n’a été remplacé.';

  @override
  String get sessionUiMixRecipe =>
      'Une recette conserve les réglages de votre mixage. Un ZIP de session contient la pochette et uniquement l’audio que vous choisissez ci-dessous.';

  @override
  String get sessionUiTimelineRecipe =>
      'Une recette conserve l’ordre de lecture. Incluez tout l’audio ci-dessous pour lire le ZIP hors ligne sans les fichiers d’origine.';

  @override
  String get sessionUiSelectedCover => 'Pochette de session sélectionnée';

  @override
  String get sessionUiGeneratedCover =>
      'Pochette : générée à partir de cette session';

  @override
  String get sessionUiChooseCover => 'Choisir une image de pochette';

  @override
  String get sessionUiWillGenerateCover =>
      'Cette session utilisera une pochette générée.';

  @override
  String get sessionUiUseGeneratedCover => 'Utiliser une pochette générée';

  @override
  String get sessionUiApply => 'Appliquer à la session actuelle';

  @override
  String get sessionUiInclude => 'Inclure cet audio dans le ZIP';

  @override
  String get sessionUiPreferCompact => 'Préférer un ZIP de session plus petit';

  @override
  String get sessionUiCompactHelp =>
      'Copie uniquement les plages utilisées du fond sonore lorsque cela préserve la lecture et économise de l’espace. Les extraits vocaux et les fonds sonores nécessitant une boucle complète restent intacts. Laissez désactivé pour inclure les fichiers complets.';

  @override
  String get sessionUiNeedFullAudio =>
      'Incluez tout l’audio de la session pour utiliser cette option.';

  @override
  String get sessionUiExportJson => 'Exporter la recette JSON';

  @override
  String get sessionUiExportZip => 'Exporter le ZIP de session';

  @override
  String get sessionUiExportFlac => 'Exporter l’audio combiné (FLAC)';

  @override
  String get sessionUiFlacHelp =>
      'Un seul fichier audio avec la pochette de la session. Utilisez un ZIP pour que la session reste modifiable.';

  @override
  String get sessionUiAudioCancelling => 'Annulation de l’exportation audio…';

  @override
  String get sessionUiCancelAudio => 'Annuler l’exportation audio';

  @override
  String get sessionUiOpenPack =>
      'Ouvrir une recette JSON ou un ZIP de session';

  @override
  String get sessionUiWorking => 'Traitement du fichier de session';

  @override
  String get sessionUiRendering => 'Rendu de l’audio combiné';

  @override
  String get sessionUiSaveSession => 'Enregistrer la session';

  @override
  String get sessionUiNamedMixFailed =>
      'Impossible d’enregistrer le mixage nommé. Votre brouillon a été conservé.';

  @override
  String get sessionUiMissingToPlay =>
      'Restaurez l’audio manquant pour lire cette session.';

  @override
  String get sessionUiSavedMissing =>
      'Cette session enregistrée est manquante.';

  @override
  String get sessionUiPlayerNotReady =>
      'Le lecteur n’est pas prêt. Réessayez dans un instant.';

  @override
  String get sessionUiNeedMixSource =>
      'Ajoutez une source avant d’enregistrer ce mixage.';

  @override
  String get sessionUiProtectedImport =>
      'Cette session contient des fichiers importés protégés.';

  @override
  String get sessionUiUnsafeRemoval =>
      'Cette session contient des fichiers qui n’ont pas pu être supprimés en toute sécurité.';

  @override
  String get sessionUiStorageUnavailable =>
      'Le stockage des sessions enregistrées est indisponible.';

  @override
  String get sessionUiRecipeUnavailable =>
      'La recette de session enregistrée est indisponible.';

  @override
  String get sessionUiUnsupportedRecipe =>
      'Recette de session OCF non prise en charge.';

  @override
  String get sessionUiInvalidRecipe => 'Recette de session OCF invalide.';

  @override
  String get sessionUiInvalidZip =>
      'ZIP de session OCF invalide ou non pris en charge.';

  @override
  String get sessionUiArtworkSize => 'Choisissez une image de moins de 8 Mo.';

  @override
  String get sessionUiArtworkType =>
      'Choisissez une image PNG ou JPEG de moins de 8 Mo.';

  @override
  String get sessionUiSavedMixDuplicate =>
      'Un mixage enregistré identique existe déjà. Modifiez le nom ou les réglages du mixage.';

  @override
  String get mixUiRecorded =>
      'Fond sonore enregistré ou enregistrement complet';

  @override
  String get mixUiSpoken => 'Extrait parlé';

  @override
  String get mixUiGenerated => 'Fond sonore';

  @override
  String get mixUiSource => 'Source audio';

  @override
  String mixUiLevel(String amount) {
    return 'Niveau de la couche : $amount';
  }

  @override
  String mixUiLevelMuted(String amount) {
    return 'Niveau de la couche : $amount (coupé)';
  }

  @override
  String mixUiLayerLevel(String layer) {
    return 'Niveau de $layer';
  }

  @override
  String mixUiMute(String layer) {
    return 'Couper $layer';
  }

  @override
  String mixUiUnmute(String layer) {
    return 'Rétablir le son de $layer';
  }

  @override
  String get mixUiOff => 'Désactivé';

  @override
  String get mixUiMissing => 'Source manquante';

  @override
  String get mixUiRepeatGap => 'Répéter après un intervalle';

  @override
  String get mixUiLoopWhole => 'Répéter le fichier entier';

  @override
  String get mixUiCrossfade => 'Fondu enchaîné de la boucle d’ambiance';

  @override
  String get mixUiCrossfadeHelp =>
      'Mélange jusqu’à 0,2 seconde à chaque reprise de la boucle.';

  @override
  String get mixUiFirstClip => 'Premier extrait parlé après (secondes)';

  @override
  String get mixUiGap => 'Intervalle après la fin de l’extrait (secondes)';

  @override
  String get mixUiSecondsRange => '0 à 86 400 secondes';

  @override
  String get mixUiInvalidSeconds => 'Saisissez une durée valide en secondes.';

  @override
  String get mixUiInstructions =>
      'Ajoutez des fichiers ci-dessus et choisissez une source pour chaque couche. La couche de fond sonore peut jouer du bruit, de la pluie ou le ressac de l’océan sans remplacer vos autres couches. Les enregistrements complets ne sont pas séparés en pistes individuelles.';

  @override
  String get mixUiNextMix =>
      'Les niveaux des couches s’appliquent au prochain mixage personnalisé que vous lisez.';

  @override
  String get mixUiLiveMix =>
      'Les niveaux des couches mettent à jour le mixage en cours et votre brouillon.';

  @override
  String get mixUiSaveDevice => 'Enregistrer le mixage sur cet appareil';

  @override
  String get mixUiWhite => 'blanc';

  @override
  String get mixUiPink => 'rose';

  @override
  String get mixUiBrown => 'brun';

  @override
  String mixUiPercent(int number) {
    return '$number%';
  }

  @override
  String mixUiPercentSpoken(int number) {
    return '$number pour cent';
  }

  @override
  String get sessionUiTrimPreview => 'Aperçu de la découpe';

  @override
  String get sessionUiBedChanged =>
      'Le fond sonore sélectionné ou la session enregistrée a changé.';

  @override
  String get officialEnglishRecording => 'Enregistrement officiel en anglais';

  @override
  String get projectLinksSourceLabel => 'Code source de l’application';

  @override
  String get projectLinksSourceDetails =>
      'Lisez le code ou proposez une modification sur GitHub.';

  @override
  String get projectLinksIssuesLabel =>
      'Problèmes et demandes de fonctionnalités';

  @override
  String get projectLinksIssuesDetails =>
      'Signalez un problème ou discutez d’une amélioration de l’application.';

  @override
  String get projectLinksDiscordDetails =>
      'Rencontrez d’autres auditeurs, posez des questions et partagez des idées.';

  @override
  String get projectLinksBrowserFailed =>
      'Impossible d’ouvrir un navigateur. Copiez le lien pour l’ouvrir vous-même.';

  @override
  String get projectLinksCopied => 'Lien copié.';

  @override
  String get projectLinksCopyFailed =>
      'Impossible de copier le lien. L’adresse est affichée ci-dessus.';

  @override
  String get projectLinksReport =>
      'Pour signaler un problème, indiquez la version de l’application, ce que vous attendiez et ce qui s’est passé. N’incluez pas d’enregistrements privés ni d’autres informations personnelles.';

  @override
  String projectLinksOpen(String label) {
    return 'Ouvrir $label';
  }

  @override
  String projectLinksCopy(String label) {
    return 'Copier le lien de $label';
  }

  @override
  String get tourTitle => 'Visite rapide';

  @override
  String tourGreeting(String appName) {
    return 'Bienvenue dans $appName';
  }

  @override
  String get tourIntroduction =>
      'Commencez par un enregistrement officiel ou créez votre propre session. Aucun compte à créer.';

  @override
  String get tourPlayBody =>
      'Parcourez les enregistrements officiels, ouvrez Favoris pour retrouver des enregistrements, chronologies et configurations de Lecture rapide enregistrés ou utilisez la Lecture rapide pour les fonds sonores Focus et vos propres fichiers audio, avec répétition et fonds sonores facultatifs. Lorsqu’il est disponible, ouvrez le Visualiseur depuis Lecture en cours. Garder hors ligne enregistre une copie pour plus tard. Réglez séparément les niveaux de l’audio principal et du fond sonore. Choisissez un fichier audio de fond personnalisé ou l’un des sons intégrés.';

  @override
  String get tourLibraryBody =>
      'Ajoutez des fichiers WAV, FLAC, MP3 ou M4A depuis votre appareil. Android et Linux acceptent aussi les fichiers OGG compatibles. M4A et OGG sont décodés localement en WAV et peuvent occuper plus d’espace. Réutilisez les enregistrements dans des sessions personnalisées ou des affirmations. Vos fichiers audio importés et vos enregistrements restent sur cet appareil.';

  @override
  String get tourCreateBody =>
      'Construisez une chronologie avec des blocs réutilisables, des fonds sonores facultatifs, des sons de transition, des fondus entre fonds sonores, un fondu final facultatif et des blocs silencieux à durée définie. Les fonds sonores des nouveaux blocs sont répétés par défaut. Construisez un parcours Focus modifiable avec préparation guidée, ou créez et partagez votre propre fonction OCF personnalisée. Un modèle de fonction personnelle vous permet d’enregistrer une fois les parties communes pour les réutiliser.';

  @override
  String get tourSettingsBody =>
      'Choisissez l’apparence ou la langue de l’application si elle est disponible. Gérez les téléchargements audio, les rappels de pratique, les sauvegardes et les exportations de sessions. Les versions Preview de GitHub peuvent vérifier les mises à jour depuis À propos d’OCF ; les installations issues de boutiques d’applications se mettent à jour via leur boutique.';

  @override
  String get diagAndroidExitInfo =>
      'Sur Android 11 ou ultérieur, la vérification d’un rapport peut inclure les arrêts récents d’OCF signalés par le système uniquement depuis la dernière activation explicite. Aucune trace brute n’est incluse.';

  @override
  String get diagAndroidExitHeading =>
      'Arrêts récents de l’application signalés par Android depuis l’activation explicite :';

  @override
  String get diagAndroidExitNone =>
      'Aucun arrêt récent correspondant de l’application n’a été enregistré.';

  @override
  String get diagEnable => 'Activer les diagnostics';

  @override
  String get diagConsentFailed =>
      'Impossible d’enregistrer le réglage des diagnostics. La collecte est désactivée pour cette session ; vérifiez le stockage et réessayez.';

  @override
  String get diagConsentRevoked =>
      'Les diagnostics ont été désactivés. Ce rapport n’est plus disponible.';

  @override
  String get timelineEndFadeLabel => 'Fondu en fin de chronologie';

  @override
  String get timelineEndFadeOff => 'Désactivé (fin actuelle)';

  @override
  String get timelineEndFadeHelp =>
      'Atténue le mixage complet à sa fin naturelle. Les limites de durée anticipées conservent leur fondu actuel. Laissez suffisamment de temps après les signaux de réveil, les balayages Focus et les sons de transition.';

  @override
  String get timelineEndFadeRange =>
      'Le fondu final doit durer entre 1 et 300 secondes.';

  @override
  String get timelineEndFadeLong =>
      'Le fondu final dépasse la durée de la chronologie.';

  @override
  String get timelineEndFadeSignalOverlap =>
      'Le fondu final chevauche un signal de réveil ou un balayage Focus. Raccourcissez le fondu ou ajoutez un bloc après.';

  @override
  String get timelineEndFadeTransitionOverlap =>
      'Le fondu final chevauche un son de transition. Raccourcissez le fondu ou ajoutez un bloc après.';

  @override
  String segBedMeasuredLength(String duration) {
    return 'Durée incluse du fond sonore : $duration';
  }

  @override
  String segBedRemainingLength(String duration) {
    return 'Durée disponible depuis le début sélectionné : $duration';
  }

  @override
  String get segBedHoldLoops =>
      'La durée du bloc dépasse celle du fond sonore. Il sera répété.';

  @override
  String get segBedHoldEnds =>
      'La durée du bloc dépasse celle du fond sonore. Il se terminera plus tôt.';

  @override
  String get segBedCompactExceeds =>
      'La durée du bloc dépasse l’extrait audio inclus. Restaurez le fond sonore complet ou raccourcissez le bloc si nécessaire.';

  @override
  String get helpPlayFavorites =>
      'Dans Écouter, ouvrez Favoris pour retrouver ensemble vos enregistrements officiels, vos chronologies personnalisées enregistrées et vos favoris de Lecture rapide. Utilisez le cœur sur un enregistrement officiel ou dans Créer → Sessions enregistrées pour ajouter ou retirer un favori. Ouvrir un favori permet de consulter ses détails sans lancer la lecture ni modifier la chronologie en cours de création. Les favoris restent sur cet appareil et sont inclus dans les catégories de sauvegarde correspondantes.';

  @override
  String get helpTelevisionTitle => 'Android TV et Google TV';

  @override
  String get helpTelevisionNavigation =>
      'Sur un appareil Android TV ou Google TV compatible, utilisez les flèches de la télécommande pour mettre les commandes en surbrillance et le bouton central de sélection pour les activer. Haut et Bas changent de commande ; Gauche et Droite règlent le curseur de volume ou de position sélectionné. Retour revient à l’écran précédent. Si le Visualiseur facultatif masque ses commandes en plein écran, appuyez sur une flèche ou Sélectionner pour les afficher.';

  @override
  String get helpTelevisionStorage =>
      'Utilisez Écouter pour les enregistrements officiels et la Lecture rapide, et Bibliothèque pour les éléments enregistrés. Téléchargez les enregistrements ou les fonds Focus souhaités lorsque vous êtes connecté, puis écoutez les fichiers enregistrés hors ligne. Certains téléviseurs ne disposent pas de sélecteur de fichiers système ni de microphone. L’importation, la sélection de fichiers de sauvegarde et l’enregistrement dépendent de ces capacités ; la lecture des fichiers enregistrés ou téléchargés reste disponible. Utilisez un casque ou des écouteurs stéréo si le téléviseur le permet, puis effectuez le test stéréo avant la pratique. Une installation iPhone ou iPad n’est pas une app Apple TV.';

  @override
  String get helpTimelineEndFade =>
      'Le fondu en fin de chronologie atténue doucement le mixage complet à sa fin naturelle. Les limites de durée anticipées conservent leur fondu actuel. Laissez suffisamment de temps après les signaux de réveil, les balayages Focus et les sons de transition. Les fonds sonores des nouveaux blocs sont répétés par défaut ; l’éditeur affiche leur durée incluse et la durée disponible depuis le début sélectionné pour vous aider à choisir la répétition ou la fin du fond sonore. Les choix enregistrés restent inchangés.';

  @override
  String get timelineLinkedEditor => 'Éditeur de blocs liés';

  @override
  String get timelineLinkedConvertHelp =>
      'Convertir cette chronologie en définitions et occurrences liées ? Les blocs existants restent indépendants ; ajoutez vous-même les occurrences liées. Rien n’est enregistré tant que vous n’enregistrez pas la chronologie.';

  @override
  String get timelineLinkedContinue => 'Continuer';

  @override
  String get timelineLinkedActive =>
      'Le mode lié est actif. Modifiez le contenu, la durée des occurrences et les transitions dans l’éditeur de blocs liés.';

  @override
  String get timelineLinkedEditContent => 'Modifier le contenu partagé';

  @override
  String timelineLinkedSharedEdit(int count) {
    return 'Cette définition a $count utilisations liées. Modifier son contenu les change toutes ; créez une copie indépendante pour ne modifier qu’une utilisation.';
  }

  @override
  String get timelineLinkedCopyPreset =>
      'Copier une définition de bloc enregistrée';

  @override
  String get timelineLinkedOrderChange => 'Modification de l’ordre de lecture';

  @override
  String timelineLinkedRemoveJoins(int count) {
    return 'Cette modification supprime $count transitions dont les occurrences ne sont plus voisines. Elles ne sont pas transférées automatiquement vers une autre paire.';
  }

  @override
  String get timelineLinkedKeep => 'Conserver la disposition liée';

  @override
  String get timelineLinkedHelp =>
      'Les définitions contiennent le contenu. Chaque occurrence liée possède sa propre durée et son propre signal de sortie ; chaque paire voisine possède sa propre transition, son fondu et son balayage Focus.';

  @override
  String get timelineLinkedDefinitions => 'Définitions des blocs';

  @override
  String get timelineLinkedNewDefinition => 'Nouvelle définition réutilisable';

  @override
  String timelineLinkedUses(int count) {
    return 'Utilisations liées : $count';
  }

  @override
  String get timelineLinkedAddOccurrence => 'Ajouter une occurrence liée';

  @override
  String get timelineLinkedDeleteDefinition =>
      'Supprimer la définition inutilisée';

  @override
  String get timelineLinkedEditTiming => 'Modifier la durée de l’occurrence';

  @override
  String get timelineLinkedClone => 'Créer une copie indépendante';

  @override
  String timelineLinkedJoinTo(String title) {
    return 'Transition vers $title';
  }

  @override
  String get timelineLinkedEditJoin => 'Modifier la transition';

  @override
  String get timelineLinkedInherit => 'Utiliser le réglage de la chronologie';

  @override
  String get timelineLinkedExplicitFade => 'Durée de fondu spécifique';

  @override
  String get timelineLinkedFadeRange =>
      'De 0,25 à 10 secondes. Auto utilise le comportement de transition actuel.';

  @override
  String get helpLinkedTimeline =>
      'Ouvrez l’éditeur de blocs liés dans Créer → Chronologie. Les blocs existants restent indépendants après la conversion. Ajoutez des occurrences liées pour réutiliser le contenu à des durées différentes et créez une copie indépendante avant de modifier une seule utilisation. Une transition s’applique uniquement à sa paire de blocs voisins dans l’ordre de lecture ; un changement d’ordre peut la supprimer après confirmation. Les nouveaux blocs avec fond sonore le répètent par défaut ; les choix enregistrés restent inchangés. Enregistrez la chronologie pour conserver sa disposition ou exportez une session portable ; les anciennes versions de l’application ne peuvent pas lire les dispositions liées.';

  @override
  String get timelineLinkedKeepTiming => 'Conserver la durée';

  @override
  String get timelineLinkedKeepJoin => 'Conserver la transition';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => 'Corrigez d’abord les champs signalés.';

  @override
  String get fjLocalBed => 'Fond audio personnel';

  @override
  String get fjOperationFailed =>
      'Impossible de terminer cette opération du parcours.';

  @override
  String get fjPreparationFailed =>
      'Impossible de préparer cette étape. Sélectionnez ou enregistrez une narration locale.';

  @override
  String get fjInvalidTime => 'Saisissez une durée valide en secondes.';

  @override
  String get fjChoose => 'Choisir';

  @override
  String get fjPreparationChoice => 'Choix de préparation';

  @override
  String get fjPreparationMode => 'Mode de préparation';

  @override
  String get fjGuided => 'Narration guidée';

  @override
  String get fjSilent => 'Intervalle silencieux';

  @override
  String get fjResolveShared => 'Configurer la narration partagée exacte';

  @override
  String get fjSharedUnavailable =>
      'Aucune source partagée admise pour cette option et cette langue. Sélectionnez ou enregistrez une narration locale.';

  @override
  String get fjRecordLocal => 'Enregistrer une narration locale';

  @override
  String get fjNeedsNarration =>
      'Sélectionnez ou enregistrez une narration pour cette étape.';

  @override
  String get fjMissingNarration => 'La narration sélectionnée est manquante';

  @override
  String get fjLocalNarration =>
      'Sélectionner ou remplacer une narration locale';

  @override
  String get fjGuidedDuration => 'Durée en secondes (vide : suit la narration)';

  @override
  String get fjDurationSeconds => 'Durée en secondes';

  @override
  String get fjNotSaved => 'non enregistré localement';

  @override
  String get fjUnavailableBed => 'Le fond sélectionné est indisponible';

  @override
  String get fjMoveEarlier => 'Déplacer plus tôt';

  @override
  String get fjMoveLater => 'Déplacer plus tard';

  @override
  String get fjRemoveHold => 'Supprimer le maintien';

  @override
  String get fjLevel => 'Niveau Focus';

  @override
  String get fjSleep20 =>
      'Bloc de sommeil Focus 20 explicite ; sans fond sonore Focus.';

  @override
  String get fjNoCatalogBed =>
      'Aucun fond vérifié pour ce niveau. Sélectionnez un fond personnel ou changez de niveau.';

  @override
  String get fjBed => 'Fond ou variante exacts';

  @override
  String get fjExperimentalAccept => 'Je choisis ce profil expérimental.';

  @override
  String get fjBedGain => 'Volume du fond';

  @override
  String get fjSweep => 'Mouvement stéréo vers le bloc suivant';

  @override
  String get fjSweepEligibility =>
      'Mouvement stéréo directionnel facultatif, indépendant du fond sonore. Nécessite un temps de transition suffisant.';

  @override
  String get fjHoldSeconds => 'Durée du maintien en secondes';

  @override
  String get fjLimit =>
      'Limite globale en secondes (zéro utilise le parcours entier)';

  @override
  String get fjFade => 'Transition du fond en secondes (vide : automatique)';

  @override
  String get fjBackground => 'Ambiance de fond';

  @override
  String get fjNone => 'Aucun';

  @override
  String get fjTransitionCue => 'Signal au début de la transition';

  @override
  String get fjEnding => 'Fin';

  @override
  String get fjEndingUnchanged => 'Sans signal de réveil supplémentaire';

  @override
  String get fjLeaveAsleep => 'Rester endormi';

  @override
  String get fjWakeC1 => 'Réveil avec C1';

  @override
  String get fjWakingSeconds => 'Durée du signal de réveil en secondes';

  @override
  String get fjTitle => 'Créer un parcours Focus';

  @override
  String get fjName => 'Nom du parcours';

  @override
  String get fjNameRequired => 'Saisissez un nom pour le parcours.';

  @override
  String get fjPreparation => 'Préparation';

  @override
  String get fjPreparationHelp =>
      'La préparation guidée complète est le choix initial. Sélectionnez une narration réelle ou personnalisez explicitement chaque étape.';

  @override
  String get fjProgression => 'Progression Focus sans guide';

  @override
  String get fjTarget => 'Niveau Focus cible';

  @override
  String get fjUseProgression => 'Utiliser la progression suggérée';

  @override
  String get fjAddHold => 'Ajouter un maintien';

  @override
  String get fjCustomLevel => 'Niveau de maintien personnalisé (1–99)';

  @override
  String get fjAddCustomHold => 'Ajouter un maintien personnalisé';

  @override
  String get fjSaveDraft => 'Enregistrer le brouillon modifiable';

  @override
  String get fjReview => 'Vérifier le parcours';

  @override
  String get fjReviewReady => 'La chronologie vérifiée est prête.';

  @override
  String get fjSecondsUnit => 's';

  @override
  String get fjTotal => 'Durée de lecture';

  @override
  String get fjContinue => 'Continuer avec la chronologie vérifiée';

  @override
  String get fjPartBodyComfort => 'S’installer';

  @override
  String get fjPartPreparation => 'Boîte de transmutation';

  @override
  String get fjPartRelaxation => 'Relaxation';

  @override
  String get fjPartResonantTuning => 'Accord résonant';

  @override
  String get fjPartEnergyBall => 'Boule d’énergie';

  @override
  String get fjPartFocusTen => 'Entrée en Focus 10';

  @override
  String get fjOptionFull => 'Complète';

  @override
  String get fjOptionShort => 'Abrégée';

  @override
  String get fjOptionReminder => 'Rappel';

  @override
  String get fjOptionOff => 'Omettre';

  @override
  String get fjBackgroundWhite => 'Bruit blanc';

  @override
  String get fjBackgroundPink => 'Bruit rose';

  @override
  String get fjBackgroundBrown => 'Bruit brun';

  @override
  String get fjBackgroundRain => 'Pluie';

  @override
  String get fjBackgroundOcean => 'Océan';

  @override
  String get fjCueChime => 'Carillon';

  @override
  String get fjCueGong => 'Gong';

  @override
  String get fjJourneysTitle => 'Parcours Focus';

  @override
  String get fjNewJourney => 'Nouveau parcours Focus';

  @override
  String get fjImportJourney => 'Importer un parcours modifiable';

  @override
  String get fjExportJourney => 'Exporter la recette modifiable';

  @override
  String get fjRemoveJourney => 'Supprimer le parcours enregistré';

  @override
  String get fjConfirmRemove =>
      'Supprimer uniquement ce brouillon modifiable ? Son audio et ses chronologies enregistrées seront conservés.';

  @override
  String get fjEmptyJourneys =>
      'Aucun parcours Focus modifiable enregistré pour le moment.';

  @override
  String get fjSaveImported => 'Enregistrer le brouillon importé';

  @override
  String get fjImportReview =>
      'Vérifiez la préparation importée et l’ordre Focus. L’audio local doit être disponible et vérifié avant la vérification ou la lecture.';

  @override
  String get fjLocalReferencesOnly =>
      'Le JSON modifiable ne contient que les choix et les références audio. Il n’inclut pas d’audio et ne lance pas la lecture.';

  @override
  String get fjSaved => 'Parcours modifiable enregistré.';

  @override
  String get fjExported => 'Recette modifiable exportée.';

  @override
  String get fjCancelled => 'Opération annulée.';

  @override
  String get fjInvalidRecipe =>
      'Impossible de lire ou d’enregistrer cette recette de parcours modifiable.';

  @override
  String get fjSourceVerificationFailed =>
      'Une source audio manque ou a changé. Restaurez la source locale exacte avant de continuer.';

  @override
  String get fjSharedChoiceUnavailable =>
      'Les prises partagées exactes ne sont pas prêtes. Enregistrez les textes manquants ou sélectionnez une narration locale.';

  @override
  String get fjReviewInvalid =>
      'Vérifiez l’audio local, les prises partagées exactes, les durées, transitions et la fin avant la vérification.';

  @override
  String fjMissingBed(int level) {
    return 'Sélectionnez le fond Focus $level exact avant de lire. Aucun fond de remplacement n’est utilisé.';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return 'Sélectionnez ou enregistrez une narration réelle pour $part, ou choisissez explicitement le silence ou l’omission.';
  }

  @override
  String get fjFileType => 'Recette de parcours Focus OCF';

  @override
  String get fjCueAllJoins =>
      'Le signal choisi retentit aux jonctions de la chronologie, y compris la préparation.';

  @override
  String get cfTitle => 'Créer une fonction OCF personnalisée';

  @override
  String get cfShelf => 'Fonctions OCF personnalisées';

  @override
  String get cfNew => 'Nouvelle fonction personnalisée';

  @override
  String get cfImport => 'Importer une recette de fonction';

  @override
  String get cfExport => 'Exporter la recette de fonction';

  @override
  String get cfEmpty => 'Aucune fonction personnalisée enregistrée.';

  @override
  String get cfCommunity =>
      'Fonction personnalisée ou communautaire, non officielle d’OCF.';

  @override
  String get cfTextOnly =>
      'La recette contient vos mots et signaux exacts, pas les enregistrements, les chemins locaux ni le statut d’apprentissage officiel. Vérifiez-la avant de la partager.';

  @override
  String get cfSourceUnavailable =>
      'Le modèle de départ exact pour la langue ou la révision de ce texte est indisponible. Vous pouvez vérifier ou exporter la recette textuelle ; l’enregistrement reste indisponible.';

  @override
  String get cfSaveRevision => 'Enregistrer séparément cette nouvelle révision';

  @override
  String get cfAlreadySaved => 'Cette révision exacte est déjà enregistrée.';

  @override
  String get cfRevisionNotice =>
      'Cette fonction possède une autre révision enregistrée. Enregistrer celle-ci conserve les précédentes.';

  @override
  String get cfRecipeSaved => 'Recette de fonction enregistrée.';

  @override
  String get cfRecipeExported => 'Recette de fonction exportée.';

  @override
  String get cfFileType => 'Recette JSON de fonction OCF personnalisée';

  @override
  String get cfEdit => 'Modifier le texte de la fonction';

  @override
  String get cfPrepare =>
      'Préparer les enregistrements de la fonction personnalisée';

  @override
  String get cfReview => 'Vérifier la fonction';

  @override
  String get cfName => 'Nom de la fonction';

  @override
  String get cfDescription => 'Description (facultative)';

  @override
  String get cfCues => 'Signaux de la fonction';

  @override
  String get cfAddCue => 'Ajouter un signal';

  @override
  String get cfRemoveCue => 'Supprimer le signal';

  @override
  String get cfCueRole => 'But ou rôle du signal';

  @override
  String get cfDisplayCue => 'Signal affiché';

  @override
  String get cfSpokenCue => 'Signal prononcé';

  @override
  String get cfPronunciation => 'Prononciation (facultative)';

  @override
  String get cfUsedIn => 'Utilisé dans ces sections';

  @override
  String get cfOrderedSections => 'Blocs de séance par défaut, dans l’ordre';

  @override
  String get cfSave => 'Enregistrer la recette de fonction';

  @override
  String get cfInvalidDraft =>
      'Vérifiez le nom, les trois textes et les champs et références des signaux.';

  @override
  String get cfFileFailed =>
      'Impossible d’ouvrir, de vérifier ou d’exporter cette recette de fonction. Les recettes enregistrées n’ont pas été modifiées.';

  @override
  String get cfSaveBeforeRecording =>
      'Enregistrez la recette de fonction vérifiée avant d’enregistrer les différentes parties.';

  @override
  String get cfInvalidTake =>
      'Enregistrement manquant ou impossible à vérifier';

  @override
  String get cfRefresh => 'Actualiser les enregistrements';

  @override
  String get cfSaveFailed =>
      'Impossible d’enregistrer la révision de la fonction.';

  @override
  String get cfReadOnly => 'Vérifier le texte de la recette';

  @override
  String get cfScriptLanguage => 'Langue du texte';

  @override
  String get cfImportReview =>
      'Vérifiez le texte exact, la révision source et les signaux avant d’enregistrer. L’importation ne démarre jamais la lecture.';

  @override
  String get cfPreparationDefault => 'Utiliser la préparation guidée standard';

  @override
  String get cfPreparationCustom =>
      'Personnaliser la préparation de cette séance';

  @override
  String get cfPreparationHelp =>
      'Les changements remplacent la préparation par défaut sans la répéter. L’ouverture, le corps et la clôture restent inchangés.';

  @override
  String get cfPrepReview => 'Vérifier la préparation';

  @override
  String get cfPrepReady => 'La préparation vérifiée est prête.';

  @override
  String get cfPrepUse => 'Utiliser la préparation vérifiée';

  @override
  String get cfPrepSessionOnly =>
      'Ce choix concerne uniquement la séance assemblée ; la recette textuelle partagée conserve le modèle standard. Gardez l’entrée en Focus 10 guidée.';

  @override
  String get cfHelpTemplates =>
      'Dans Créer, choisissez Créer une fonction OCF personnalisée pour fournir un nom, une ouverture, un corps, une clôture et des signaux. Vérifiez les blocs par défaut, enregistrez la recette textuelle et enregistrez les mots nécessaires. Les textes partagés peuvent réutiliser les prises exactes acceptées. Préparez le guidage standard ou personnalisez-le explicitement pour la séance assemblée, choisissez des fonds sonores locaux Focus 10 et 11 et une fin, puis vérifiez la chronologie. Les fonctions personnalisées sont indépendantes de l’apprentissage officiel. Exportez ou importez la recette textuelle vérifiée depuis la collection de fonctions personnalisées ; l’audio et la séance assemblée utilisent des options d’exportation distinctes.';

  @override
  String get fjHelpTemplates =>
      'Dans Créer, choisissez Construire un parcours Focus. Commencez par la préparation guidée complète, ajustez chaque composant, puis choisissez une suite ordonnée de paliers Focus non guidés et leurs durées. La narration et les fonds sonores locaux exacts doivent être disponibles avant la vérification. Les niveaux indisponibles exigent un fond sonore personnel choisi explicitement ; aucun autre niveau n’est substitué. Enregistrez les parcours modifiables, vérifiez, importez ou exportez leur recette JSON depuis leur collection. Passez d’un parcours vérifié à l’éditeur de chronologie ordinaire. Le mouvement stéréo personnalisé fonctionne avec tout fond choisi ; ce n’est pas une transition de fréquence vérifiée. Les fonds téléchargés correspondant au catalogue peuvent être sélectionnés comme préréglages après vérification de leur identité exacte. La préparation guidée suit par défaut la durée de la narration sélectionnée ; choisissez volontairement une durée fixe ou ajustez la durée à la voix pour retrouver le calcul automatique. Un palier ascendant peut inclure une narration facultative de comptage et un temps de comptage silencieux avant sa transition ou son mouvement stéréo. Enregistrez ou sélectionnez la narration ; le texte modifiable ne génère pas d’audio. Un palier ne peut pas utiliser simultanément cette indication et un rappel périodique. Les nouveaux blocs de préparation guidée présélectionnent le fond exact de Focus 10 : la source numérotée ou l’unique variante exacte déjà disponible localement ; vous pouvez le supprimer ou le remplacer. Enregistrez la narration locale avec les mots à lire et des conseils de rythme séparés. La Boule d’énergie est la préparation OCF centrée sur le cœur, distincte du REBAL. Les enregistrements du parcours sont des narrations, pas des affirmations.';

  @override
  String get fjPreparationBed => 'Fond sonore de préparation';

  @override
  String get fjPreparationBedHelp =>
      'Facultatif : un fond Focus du catalogue définit son niveau vérifié. Un fond personnel n’a pas de niveau Focus vérifié. Le fond se répète sous la narration.';

  @override
  String get fjPickNarrationFile => 'Choisir un fichier de narration';

  @override
  String get fjPickBedFile => 'Choisir un fichier de fond sonore';

  @override
  String get fjPreparationFileHelp =>
      'Les fichiers choisis sont copiés dans la bibliothèque pour rouvrir et exporter les sessions enregistrées.';

  @override
  String get fjBedSources => 'Bibliothèque / préréglages Focus';

  @override
  String get fjNarrationLibrary => 'Choisir une narration de la bibliothèque';

  @override
  String get fjSweepNoAwakeJoin => 'Le balayage nécessite un bloc suivant.';

  @override
  String get fjSweepShortJoin =>
      'Un balayage nécessite 30 secondes avant la jonction et 4 secondes dans le palier suivant.';

  @override
  String get fjSweepOverlap =>
      'Ce balayage chevauche le précédent. Prolongez le palier ou utilisez une transition ordinaire.';

  @override
  String get fjSweepReviewBlocked =>
      'Vérification suspendue : corrigez les balayages stéréo signalés ou utilisez des transitions ordinaires.';

  @override
  String get fjUseRegularTransition => 'Utiliser une transition ordinaire';

  @override
  String get fjUseRegularTransitions =>
      'Utiliser des transitions ordinaires pour les balayages incompatibles';

  @override
  String get fjUseVerifiedPreset =>
      'Utiliser le préréglage correspondant du catalogue (vérifié lors de la révision)';

  @override
  String get fjPrepDurationFit =>
      'Augmentez la durée de cette préparation ou laissez-la vide pour suivre la narration.';

  @override
  String get fjHoldReviewSource =>
      'Vérifiez le fond sonore, le niveau, la durée et le balayage de ce palier.';

  @override
  String get segUserSweep => 'Mouvement stéréo personnalisé';

  @override
  String get segUserSweepOff => 'Désactivé';

  @override
  String get segUserSweepUp => 'Mouvement ascendant';

  @override
  String get segUserSweepDown => 'Mouvement descendant';

  @override
  String get segUserSweepHelp =>
      'Texture stéréo directionnelle facultative, indépendante de l’audio choisi. Ce n’est pas une transition de fréquence vérifiée. Commence 30 secondes avant la jonction et s’estompe pendant les 4 premières secondes du bloc suivant.';

  @override
  String get fjMatchingCatalogAudio => 'Audio correspondant du catalogue';

  @override
  String get fjLegacySelected => 'Sélection précédente';

  @override
  String get fjLegacySourceHelp =>
      'Cette sélection précédente est conservée, mais n’est pas proposée pour de nouveaux choix dans ce champ. Remplacez-la ou supprimez-la si elle n’est pas souhaitée.';

  @override
  String get fjClearNarration => 'Supprimer la narration sélectionnée';

  @override
  String get fjClearBed => 'Supprimer le fond sélectionné';

  @override
  String get audioSourceLibrary => 'Bibliothèque';

  @override
  String get audioSourcePresets => 'Préréglages';

  @override
  String get audioSourceFile => 'Fichier';

  @override
  String get audioSourceChooseFile => 'Choisir un fichier';

  @override
  String get audioSourceNone => 'Aucun (sans audio)';

  @override
  String get audioSourceNotSelected => 'Aucun audio sélectionné';

  @override
  String get audioSourceLoading => 'Ouverture de l’audio…';

  @override
  String get audioImportValidating => 'Validation du fichier…';

  @override
  String get audioImportDecoding => 'Décodage audio local…';

  @override
  String get audioImportVerifying => 'Vérification de l’audio décodé…';

  @override
  String get audioImportSaving => 'Enregistrement dans la bibliothèque…';

  @override
  String get audioImportStorage =>
      'Espace insuffisant pour l’audio décodé. Libérez de l’espace et réessayez. La sélection précédente a été conservée.';

  @override
  String get audioImportRoleMismatch =>
      'Cet audio existe déjà dans la bibliothèque avec un rôle différent. Choisissez un audio du rôle demandé ; la copie existante est conservée.';

  @override
  String get audioImportCancelling => 'Annulation de l’importation…';

  @override
  String audioImportBytes(int amount) {
    return '$amount Mio traités';
  }

  @override
  String get audioSourceFailed =>
      'Impossible d’ouvrir l’audio. La sélection précédente a été conservée.';

  @override
  String get audioSourceUnavailable =>
      'Aucune source audio compatible n’est disponible.';

  @override
  String get audioSourceReplace => 'Remplacer l’audio';

  @override
  String get audioSourceRemove => 'Retirer l’audio';

  @override
  String get managedSourceImportHelp =>
      'Choisir ici un fichier ou un préréglage enregistré conserve une copie locale dans la Bibliothèque, même si vous annulez ensuite la modification. Les fichiers compressés longs affichent la progression locale et permettent l’annulation. Les mêmes octets et le même rôle réutilisent la copie vérifiée sans nouveau décodage.';

  @override
  String get localSourceTemporaryHelp =>
      'Choisir un fichier lit l’audio temporairement sans l’ajouter à la Bibliothèque. La sélection du fichier est effacée au début de la lecture.';

  @override
  String segUserSweepNextInvalid(String block) {
    return 'Pour le mouvement stéréo après « $block », ajoutez un bloc suivant ou désactivez le mouvement stéréo.';
  }

  @override
  String get reminderAppleInstruction =>
      'Sur les appareils Apple, les notifications affichent uniquement un rappel général de pratique. Touchez-le pour ouvrir les tests choisis dans OCF.';

  @override
  String get reminderAppleBedtimeHelp =>
      'Tons courts facultatifs dans la plage horaire choisie. OCF ne détecte pas le sommeil. Les réglages Concentration, notifications et volume du système restent applicables. Le système peut retarder ou ignorer un signal.';

  @override
  String get reminderApplePreviewPolicy =>
      'Les échantillons utilisent la sortie audio actuelle. Les signaux programmés utilisent les réglages de son et de notifications Apple.';

  @override
  String get reminderAppleDreamHelp =>
      'Une notification programmée avec un ton court. Les réglages Concentration et notifications restent applicables ; ni l’heure exacte ni le son ne sont garantis.';

  @override
  String get reminderAppleSchedule =>
      'Les horaires quotidiens, horaires et du coucher se répètent selon l’horloge de l’appareil. Les tests aléatoires utilisent une file limitée (60 demandes au total au maximum) ; ouvrez OCF régulièrement pour la renouveler. Les notifications peuvent arriver quand OCF est fermé, selon les réglages du système.';

  @override
  String get reminderAppleCustomUnsupported =>
      'L’audio personnalisé du coucher ne peut pas encore être programmé sur Apple. Cette configuration importée n’a pas été appliquée ; la sauvegarde et les rappels enregistrés restent inchangés.';

  @override
  String get reminderLinuxInstruction =>
      'Les notifications Linux affichent un rappel général de pratique. Si le bureau prend en charge les actions, touchez-le pour ouvrir les tests choisis dans OCF.';

  @override
  String get reminderLinuxBedtimeHelp =>
      'Rappels courts facultatifs dans la plage horaire choisie. OCF ne détecte pas le sommeil. Le bureau peut ignorer le son choisi, retarder ou omettre un rappel.';

  @override
  String get reminderLinuxPreviewPolicy =>
      'Les échantillons utilisent la sortie audio actuelle si l’utilitaire audio local est disponible. Le service de notifications du bureau décide si les rappels programmés émettent un son.';

  @override
  String get reminderLinuxDreamHelp =>
      'Une notification programmée à l’heure choisie. Le bureau contrôle l’heure et le son ; des alertes peuvent être manquées lorsque la session est fermée, l’ordinateur en veille ou éteint.';

  @override
  String get reminderLinuxSchedule =>
      'Les horaires quotidiens, toutes les heures et du coucher se répètent selon l’horloge locale. Les tests aléatoires utilisent une file limitée à 60 demandes au total ; ouvrez OCF régulièrement pour la renouveler. La livraison exige une session utilisateur active avec un service de notifications.';

  @override
  String get reminderLinuxCustomUnsupported =>
      'L’audio personnalisé du coucher ne peut pas encore être programmé sous Linux. Cette configuration importée n’a pas été appliquée ; la sauvegarde et les rappels enregistrés restent inchangés.';

  @override
  String get reminderLinuxOptIn =>
      'Enregistrer des rappels activés crée des minuteurs locaux systemd de l’utilisateur. OCF n’a pas besoin de rester ouvert. Désactivez tous les rappels et enregistrez pour supprimer ses minuteurs, y compris avant la désinstallation. Aucun accès administrateur ni réseau n’est utilisé.';

  @override
  String get reminderChecksOnOpen => 'Tests à l’ouverture d’un rappel';

  @override
  String get reminderWindowsUnavailable =>
      'Les rappels de pratique nécessitent la version Windows Setup installée et enregistrée pour les notifications, ainsi qu’un service de notifications Windows disponible. Les copies portables n’enregistrent pas de rappels.';

  @override
  String get reminderWindowsInstruction =>
      'Les notifications Windows affichent un rappel général de pratique. Touchez-le pour ouvrir la page de pratique correspondante et les tests choisis.';

  @override
  String get reminderWindowsBedtimeHelp =>
      'Rappels courts facultatifs dans la plage horaire choisie. OCF ne détecte pas le sommeil. Windows peut retarder ou ignorer un signal selon les réglages d’alimentation, de concentration et de notifications.';

  @override
  String get reminderWindowsTone =>
      'Windows détermine le son des notifications. Les tons inclus et personnalisés d’OCF ne sont pas utilisés sous Windows ; le ton enregistré reste conservé dans les réglages portables.';

  @override
  String get reminderWindowsDreamHelp =>
      'Une notification Windows programmée à l’heure choisie. Le système contrôle le son et la livraison ; l’alerte peut être manquée si l’ordinateur est éteint.';

  @override
  String get reminderWindowsSchedule =>
      'Windows programme une file limitée à 18 jours, plus un rappel de rêve unique jusqu’à 30 jours. Ouvrez OCF régulièrement pour la renouveler. Les notifications peuvent arriver quand OCF est fermé ; Windows peut ignorer des alertes si l’ordinateur est resté éteint au-delà de sa fenêtre de livraison. Si elles sont bloquées, autorisez OCF dans les paramètres de notifications Windows, puis enregistrez à nouveau.';

  @override
  String get reminderWindowsCustomUnsupported =>
      'L’audio personnalisé du coucher ne peut pas encore être programmé sous Windows. Cette configuration importée n’a pas été appliquée ; la sauvegarde et les rappels enregistrés restent inchangés.';

  @override
  String get reminderWindowsSaving =>
      'Enregistrement des rappels Windows. Une programmation importante peut prendre une minute ou plus. Attendez le résultat avant de réenregistrer.';

  @override
  String get reminderLibraryToneHelp =>
      'Choisissez un son d’ambiance ou un enregistrement complet autonome de la Bibliothèque (0,05–8 secondes, jusqu’à 2 Mio), une tonalité incluse ou un fichier WAV, MP3, FLAC, M4A ou OGG compatible. Les prises de narration acceptées, les fonds Focus et les fichiers audio de paquets ne sont pas des sources admissibles de la Bibliothèque. OCF prépare une copie locale douce pour le signal ; l’audio de la Bibliothèque reste inchangé. L’aperçu n’active pas les rappels ; enregistrez pour appliquer.';

  @override
  String get reminderLibraryToneEmpty =>
      'Aucun extrait court compatible dans la Bibliothèque. Vous pouvez utiliser un préréglage ou choisir un fichier.';

  @override
  String get reminderBedtimePresetOnly =>
      'Cette plateforme prend uniquement en charge les tonalités du coucher incluses. Les sons personnalisés de la Bibliothèque et les fichiers ne peuvent pas être programmés ici.';

  @override
  String get reminderLinuxSessionUnavailable =>
      'Le bus de notifications standard de la session utilisateur est indisponible. Les nouveaux horaires ne peuvent pas être enregistrés. Si le gestionnaire utilisateur fonctionne, désactivez tous les rappels et enregistrez pour supprimer les minuteurs OCF existants.';

  @override
  String get fjCountTitle =>
      'Narration de comptage ascendant avant la transition';

  @override
  String get fjCountHelp =>
      'La narration personnelle facultative et le temps de comptage en silence s’ajoutent à ce palier. Le fond sonore continue ; la transition suit le comptage.';

  @override
  String get fjCountWording => 'Texte à lire (modifiable ; sans audio généré)';

  @override
  String get fjCountWait => 'Temps de comptage en silence (secondes)';

  @override
  String get fjCountPairChanged =>
      'Cette consigne de comptage ne correspond plus à la transition. Désactivez-la et configurez-la à nouveau.';

  @override
  String get fjCountIntervalConflict =>
      'Désactivez le rappel périodique ou la consigne de comptage de ce palier.';

  @override
  String get fjCountMissing =>
      'Sélectionnez ou enregistrez votre propre narration locale pour cette consigne de comptage.';

  @override
  String get fjCountTooShort =>
      'Prolongez ce palier afin que la consigne de comptage tienne entre les transitions.';

  @override
  String get fjCountAdded => 'Temps ajouté';

  @override
  String fjCountPrompt(int from, int to) {
    return 'Veuillez compter lentement de $from à $to.';
  }

  @override
  String get fjRecordPreparationPacing =>
      'Conseil d’enregistrement (ne pas lire) : Lisez à votre rythme et marquez des pauses entre les paragraphes. Ce texte est destiné à votre enregistrement local, pas à une piste officielle. Le texte traduit est provisoire.';

  @override
  String get fjRecordCountPacing =>
      'Conseil d’enregistrement (ne pas lire) : Prononcez chaque nombre lentement, avec une pause confortable.';

  @override
  String get fjRecordTuningPacing =>
      'Conseil d’enregistrement (ne pas lire) : Laissez le temps de respirer ou de fredonner confortablement entre le début et la fin.';

  @override
  String get fjRecordNoSource =>
      'Aucun texte d’auteur n’est disponible pour cette langue et cette option. Enregistrez votre propre narration ; aucun texte source n’est attribué.';

  @override
  String get fjRecordRoleConflict =>
      'Cet audio exact a déjà un autre rôle dans votre Bibliothèque. Le brouillon est conservé. Enregistrez une nouvelle prise sans modifier l’extrait existant.';

  @override
  String get directUpdateHistoryIncomplete =>
      'L’historique complet de la mise à jour est indisponible ; seules les notes disponibles sont affichées.';

  @override
  String get directUpdateOtherNotes => 'Notes de maintenance et répétées';

  @override
  String get clRecentChanges => 'Modifications récentes pour les utilisateurs';

  @override
  String directUpdateChangesSince(String version) {
    return 'Modifications depuis $version';
  }
}
