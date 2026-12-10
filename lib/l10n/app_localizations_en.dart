// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tabPlay => 'Play';

  @override
  String get tabLibrary => 'Library';

  @override
  String get tabCreate => 'Create';

  @override
  String get tabSettings => 'Settings';

  @override
  String get listenHeading => 'Listen';

  @override
  String get listenDescription =>
      'Choose an official OCF recording and start listening.';

  @override
  String get checkStereo => 'Check left and right audio';

  @override
  String get hideStereoTip => 'Hide stereo tip';

  @override
  String get browseOfficial => 'Browse official recordings';

  @override
  String get playTabPaths =>
      'Use Library for audio you added, or Create to build a custom session.';

  @override
  String get personalPractice => 'Personal practice';

  @override
  String get affirmations => 'Affirmations';

  @override
  String get myMorning => 'My Morning';

  @override
  String get newToOcf => 'New to OCF?';

  @override
  String get quickTourDescription =>
      'See where to listen, create and change settings.';

  @override
  String get takeQuickTour => 'Take a quick tour';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get realityChecks => 'Reality checks';

  @override
  String get addAudio => 'Add WAV, FLAC, or MP3';

  @override
  String get trimAudio => 'Open audio to trim';

  @override
  String get addSyntheticReference => 'Add synthetic stereo reference';

  @override
  String get officialAudio => 'Official OCF audio';

  @override
  String get templateRecordings => 'Template recordings';

  @override
  String get libraryEmpty => 'Your imported or recorded audio appears here.';

  @override
  String get createDescription =>
      'Mix a sound bed with your own audio, build a timeline, or open a saved session.';

  @override
  String get customMix => 'Custom mix';

  @override
  String get buildMix => 'Build a custom mix';

  @override
  String get buildTimeline => 'Build a session timeline';

  @override
  String get playLocal => 'Play local audio or noise';

  @override
  String get buildPersonalFunction => 'Build a Personal Function';

  @override
  String get spanishRecordingPreview => 'Record Nutricia in Spanish (preview)';

  @override
  String get spanishRecordingPreviewDetail =>
      'Provisional Spanish prompts for your own recordings. This preview uses the default waking ending and includes no official Spanish audio.';

  @override
  String get sharedVoice => 'Set up shared voice';

  @override
  String get recordClip => 'Record a spoken clip';

  @override
  String get importExportSession => 'Import or export a session';

  @override
  String get openQuickTour => 'Open quick tour';

  @override
  String get listeningHelp => 'Listening help';

  @override
  String get appearance => 'Appearance';

  @override
  String get appTheme => 'App theme';

  @override
  String get systemTheme => 'System';

  @override
  String get lightTheme => 'Light';

  @override
  String get darkTheme => 'Dark';

  @override
  String get themeDescription =>
      'System follows your device’s light or dark setting.';

  @override
  String get stereoCheck => 'Stereo check';

  @override
  String get practiceReminders => 'Practice reminders';

  @override
  String get importWebsiteBackup => 'Import website backup';

  @override
  String get backupRestore => 'App backup and restore';

  @override
  String get manageStorage => 'Manage local storage';

  @override
  String get openSessionPortability => 'Open session import and export';

  @override
  String get licenses => 'Open-source licenses';

  @override
  String get nowPlaying => 'Now playing';

  @override
  String get backToBrowsing => 'Back to browsing';

  @override
  String get preparingPlayback => 'Preparing playback';

  @override
  String get playing => 'Playing';

  @override
  String get paused => 'Paused';

  @override
  String get stopped => 'Stopped';

  @override
  String get timerEnded => 'Timer ended';

  @override
  String get decodeFailed => 'Playback stopped. A source could not be decoded.';

  @override
  String get localPlayback => 'Local playback';

  @override
  String get localPlaybackIntro =>
      'Local audio and stereo noise. No account or connection required.';

  @override
  String get importingAudio => 'Importing audio…';

  @override
  String get sessionsPortability => 'Sessions and portability';

  @override
  String get mixLayers => 'Mix multiple layers';

  @override
  String get saveMix => 'Save mix as named session';

  @override
  String get repeatRecording => 'Repeat whole recording';

  @override
  String get fadeSleep => 'Fade out before timer ends';

  @override
  String get stop => 'Stop';

  @override
  String get cancel => 'Cancel';

  @override
  String get languageLabel => 'App language';

  @override
  String get systemLanguage => 'Follow device';

  @override
  String get languageHelp =>
      'Changes the app’s menus and translated controls. Recording language and cue wording do not change.';

  @override
  String get languageLoadError => 'Could not read the saved app language.';

  @override
  String get languageSaveError => 'Could not save the app language. Try again.';

  @override
  String get couldNotSavePreference =>
      'Could not save that preference. Try again.';

  @override
  String backToDestination(String destination) {
    return 'Back to $destination';
  }

  @override
  String savedTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved takes',
      one: '1 saved take',
    );
    return '$_temp0';
  }

  @override
  String get guideIndexTitle => 'Function guides';

  @override
  String get guideIndexButton => 'Function guides and chains';

  @override
  String get guideHowTo => 'How to use this function';

  @override
  String get guideStackCue => 'Selected stack cue';

  @override
  String get guidePrimaryCue => 'Primary activation';

  @override
  String get guideSecondaryCue => 'Secondary command';

  @override
  String get guideStepsPending =>
      'No activation steps are published for this command.';

  @override
  String get guideStepsAbsent =>
      'No activation steps are specified. Don’t infer a procedure from the cue.';

  @override
  String get guideDuration => 'Use and duration';

  @override
  String get guideAphantasia => 'Aphantasia-friendly tip';

  @override
  String get guidePreparationTitle => 'Preparation Learning';

  @override
  String get guidePreparationFirst => 'Preparation first';

  @override
  String get guidePreparationBody =>
      'Complete Preparation Learning before using any OCF function. Only people who have already learned the official Human Plus preparation track may skip it.';

  @override
  String get guideOpenPreparation => 'Open Preparation Learning';

  @override
  String get guidePrior => 'Optional prior practice';

  @override
  String get guideEnergyPrior =>
      'If you already know it, you can use it during Energy Ball. You can also learn Energy Ball on its own.';

  @override
  String get guideRelated => 'Explore related practices';

  @override
  String get guideNoRelated =>
      'No related practice is listed. You can choose this one independently.';

  @override
  String get guideRelatedOptional =>
      'These links are optional, one-way suggestions, not prerequisites.';

  @override
  String get guideChains => 'Function Chains';

  @override
  String get guideChainDescription =>
      'Optional sequences. You can use the whole chain or choose individual practices. Nothing plays automatically.';

  @override
  String get guideHistory => 'Function change history';

  @override
  String guideHistoryNotes(String revision) {
    return 'Up to five canonical-file source revisions through $revision. This does not include older or shared-file changes, and it does not establish that a new recording was published.';
  }

  @override
  String get guideNoHistory =>
      'No source revision records are available at this revision.';

  @override
  String get guideOpenRecordings => 'Open available recordings';

  @override
  String get guideNoRecordings =>
      'No published recording is listed in this app’s catalog.';

  @override
  String get guideAll => 'All function guides';

  @override
  String get guideEnglishProse =>
      'Some guide details are currently in English.';

  @override
  String get guideEnglishOnly =>
      'This function guide is not translated yet. It is shown in English.';

  @override
  String guideNumberedEntry(int index, String title) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return '$indexString. $title';
  }

  @override
  String get browseHelp =>
      'Play the latest recording from the list, or open a session for older editions and Smart Play. Keep offline saves a copy for later.';

  @override
  String get browseRetryFormat => 'Retry reading the audio format preference';

  @override
  String get browseCatalogOpening => 'Opening official catalog';

  @override
  String get browseCatalogLoad => 'Load official catalog';

  @override
  String get browseCatalogRefresh => 'Refresh catalog';

  @override
  String get browseEditionDownload => 'Download a whole edition';

  @override
  String get browseExternalPreparationLearned =>
      'Official Human Plus preparation marked learned';

  @override
  String get browseSearch => 'Search sessions';

  @override
  String get browseFilter => 'Filter sessions';

  @override
  String get browseSurprise => 'Surprise me';

  @override
  String get browseLearnedDescription =>
      'Shows the newest marked edition of each session.';

  @override
  String get browseUnlearnedDescription =>
      'Shows sessions whose latest edition is not marked learned.';

  @override
  String get browseNoMatches => 'No sessions match this search and filter.';

  @override
  String browseCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String get browseBack => 'Back to sessions';

  @override
  String browsePlayLatest(String title) {
    return 'Play latest $title';
  }

  @override
  String browsePlayEdition(String title, String edition) {
    return 'Play $title, edition $edition';
  }

  @override
  String get browseAll => 'All sessions';

  @override
  String get browseUnlearned => 'Not learned';

  @override
  String get browseLearned => 'Learned';

  @override
  String get browseTodo => 'To do';

  @override
  String get browseFavorites => 'Favorites';

  @override
  String get browseNoListens => 'No completed listens';

  @override
  String get browseListenedOnce => 'Completed once';

  @override
  String get browseListenedAgain => 'Completed twice or more';

  @override
  String get detailCuesAndPractice => 'Cues and ways to practice';

  @override
  String get detailCues => 'Cues';

  @override
  String get detailEditionLabel => 'Recording edition';

  @override
  String detailEditionIdentity(String edition, String locale, String voice) {
    return 'Edition $edition · $locale · $voice';
  }

  @override
  String get detailReadingFormat => 'Reading preferred audio format…';

  @override
  String detailOriginal(String format, double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Original recording · $format · $sizeString MB';
  }

  @override
  String detailFormatUnavailable(String format) {
    return '$format is not available for this recording. You can choose another published format below.';
  }

  @override
  String detailSource(String revision) {
    return 'Source revision $revision';
  }

  @override
  String get detailPlayOffline => 'Play offline recording';

  @override
  String detailWillFetch(String format) {
    return 'Playing will fetch $format unless you keep it offline first.';
  }

  @override
  String detailPlaySavedFormat(String format) {
    return 'Play saved $format instead';
  }

  @override
  String detailPlayPublishedFormat(String format) {
    return 'Play published $format instead';
  }

  @override
  String detailReadTranscript(String edition) {
    return 'Read transcript · edition $edition';
  }

  @override
  String get detailNoTranscript =>
      'No verified transcript is listed in the app for this recording.';

  @override
  String get detailReleaseNotes => 'Recording release notes';

  @override
  String detailReleaseScope(String release) {
    return 'Audio release: $release. These notes cover the release, not necessarily this function.';
  }

  @override
  String get detailNoReleaseNotes =>
      'No audio release notes are available in the app for this edition.';

  @override
  String detailSavedFormats(String formats) {
    return 'Saved on this device: $formats.';
  }

  @override
  String get detailFavorite => 'Favorite';

  @override
  String get detailImportedLearned =>
      'This edition was marked learned in an imported library.';

  @override
  String get detailUnmarkLearned => 'Unmark this edition as learned';

  @override
  String get detailMarkLearned => 'Mark this edition learned';

  @override
  String get detailPlaybackActive =>
      'Stop the current session to start another.';

  @override
  String get detailEditableCopy => 'Build an editable copy';

  @override
  String get detailSmartSettings => 'Smart Play settings';

  @override
  String get detailCopyToFolder => 'Copy recording to a folder';

  @override
  String get detailKeepOffline => 'Keep offline';

  @override
  String detailVerifyFormat(String format) {
    return 'Verify or re-download $format';
  }

  @override
  String detailKeepFormat(String format) {
    return 'Keep $format offline';
  }

  @override
  String detailKeepAlternate(String format) {
    return 'Keep $format offline instead';
  }

  @override
  String get detailProgress => 'Official download progress';

  @override
  String get transcriptTitle => 'Recording transcript';

  @override
  String get transcriptFailed =>
      'Could not load the verified transcript for this edition. Check the connection and try again. No other edition will be substituted.';

  @override
  String get transcriptRetry => 'Retry transcript';

  @override
  String get transcriptProgress => 'Loading edition-matched transcript';

  @override
  String get detailCopyTitle => 'Copy recording';

  @override
  String get detailCopyIntro =>
      'Choose the format for this copy. Your audio preference will not change.';

  @override
  String get detailCopyFormat => 'Copy format';

  @override
  String detailCopyNotPublished(String format) {
    return 'No published $format for this recording.';
  }

  @override
  String detailCopyDownloadFirst(String format) {
    return 'Download and keep the original $format for offline listening, then choose where to copy it.';
  }

  @override
  String detailCopyWithoutConversion(String format) {
    return 'Copy the original $format without converting it.';
  }

  @override
  String get detailCopyChooseFolder => 'Choose folder';

  @override
  String get detailCopyDownloadAndCopy => 'Download and copy';

  @override
  String get offlineEditionTitle => 'Download an offline edition';

  @override
  String get offlineEditionMissing =>
      'Load the official catalog to choose a recording edition.';

  @override
  String get offlineEditionIntro =>
      'Choose one release to keep in OCF. Keep the app open while downloading, or pause and resume later. Once verified, its recordings can play without internet.';

  @override
  String get offlineEditionSelector => 'Recording edition';

  @override
  String get offlineEditionFormat => 'Original recording format';

  @override
  String offlineEditionInventory(String format, int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString original recordings',
      one: '$countString original recording',
    );
    return '$_temp0 ($format) · $size';
  }

  @override
  String offlineEditionFormatUnavailable(String format) {
    return '$format is not available for every recording in this edition. Choose another format to download it.';
  }

  @override
  String offlineEditionExtrasSize(String size) {
    return 'Smart Play and transcripts · $size';
  }

  @override
  String offlineEditionTotalSize(String size) {
    return 'Total package size · $size';
  }

  @override
  String get offlineEditionTranscripts =>
      'Includes matching published transcripts when listed.';

  @override
  String get offlineEditionAddSmart => 'Add Smart Play';

  @override
  String get offlineEditionIncludeSmart => 'Include Smart Play';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Adds offline playback choices in OCF only. Leave it unchecked to download just the originals and available transcripts.';

  @override
  String get offlineEditionNoMp3Smart =>
      'MP3 Smart Play is not published for this edition. No FLAC Smart Play files will be downloaded.';

  @override
  String get offlineEditionNoSmart =>
      'This edition has no supported Smart Play download.';

  @override
  String get offlineEditionSmartUnavailable =>
      'The verified Smart Play inventory for this edition is not available in this build.';

  @override
  String get offlineEditionMetered => 'Allow a metered download';

  @override
  String get offlineEditionMeteredHelp =>
      'Off by default. Mobile data can count against your plan.';

  @override
  String get offlineEditionVerified => 'Downloaded and verified.';

  @override
  String get offlineEditionResume => 'Resume or repair edition';

  @override
  String get offlineEditionDownload => 'Download this edition';

  @override
  String get offlineEditionPause => 'Pause download';

  @override
  String offlineEditionCopy(String format) {
    return 'Copy $format recordings to a folder';
  }

  @override
  String offlineEditionTranscriptSize(String size) {
    return 'Transcripts · $size';
  }

  @override
  String get offlineEditionRemoveDownload => 'Remove edition download';

  @override
  String get offlineEditionPausing => 'Pausing. Completed files will be kept.';

  @override
  String get offlineEditionPaused =>
      'Paused. You can resume without re-downloading completed files.';

  @override
  String get offlineEditionInternet =>
      'Connect to a network with internet access to continue.';

  @override
  String get offlineEditionUnmetered =>
      'Use an unmetered network or choose Allow a metered download.';

  @override
  String offlineEditionSpace(String size) {
    return 'Not enough free space. The download still needs about $size plus working space.';
  }

  @override
  String get offlineEditionCheck => 'Checking the release and available space…';

  @override
  String get offlineEditionConnectionChanged =>
      'Connection changed. Completed files are kept; resume on an allowed network.';

  @override
  String offlineEditionReady(String version) {
    return 'Edition $version is ready to use offline.';
  }

  @override
  String get offlineEditionFailed =>
      'Download stopped. Check the connection and free space, then resume. Completed files are kept.';

  @override
  String offlineEditionRemoveTitle(String version) {
    return 'Remove edition $version?';
  }

  @override
  String get offlineEditionDownloadedHeading => 'Downloaded editions';

  @override
  String get offlineEditionRemoveHelp =>
      'This removes all in-app downloads for this edition, including both recording formats and any Smart Play files and transcripts. Individual Keep offline recordings and exported folders are unchanged. Your custom sessions, templates, voice recordings, and other editions stay on this device.';

  @override
  String get offlineEditionKeep => 'Keep it';

  @override
  String get offlineEditionRemove => 'Remove edition';

  @override
  String get offlineEditionRemoved => 'Edition removed.';

  @override
  String get offlineEditionRemoveFailed =>
      'Could not remove this edition. Stop playback or transfers and try again.';

  @override
  String get offlineEditionCopyFailed =>
      'Could not copy the edition. Check your destination and free space.';

  @override
  String offlineEditionTrack(int current, int total, String title) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Recording $currentString of $totalString: $title';
  }

  @override
  String get offlineEditionSmartProgress => 'Saving Smart Play for offline use';

  @override
  String get offlineEditionVerifiedProgress => 'Edition verified';

  @override
  String get officialStatusCheckOffline => 'Could not check the offline copy.';

  @override
  String get officialStatusListFailed =>
      'Could not save this list change. Try again.';

  @override
  String get officialStatusMissingCatalog =>
      'No local catalog is available. Try loading the official catalog.';

  @override
  String officialStatusCheckRelease(String format) {
    return 'Checking release and starting $format download…';
  }

  @override
  String get officialStatusCheckCatalog => 'Checking the official catalog…';

  @override
  String officialStatusDownloading(String format) {
    return 'Downloading verified $format…';
  }

  @override
  String officialStatusSaved(String format) {
    return '$format saved for offline listening.';
  }

  @override
  String get officialStatusCatalogCheckingGuides =>
      'Catalog updated. Checking session guides…';

  @override
  String get officialStatusCatalogUpdated =>
      'Catalog and guides updated. No audio downloaded.';

  @override
  String get officialStatusGuidesCancelled =>
      'Guide refresh cancelled. Existing guides were kept.';

  @override
  String get officialStatusGuidesFailed =>
      'Catalog updated. Could not refresh the session guides.';

  @override
  String get officialStatusCancelled =>
      'Cancelled. Existing offline audio was kept.';

  @override
  String get officialStatusReleaseFailed =>
      'Could not reach the official release. Existing offline audio was kept.';

  @override
  String get officialStatusReleaseInvalid =>
      'The official release could not be verified. Existing offline audio was kept.';

  @override
  String get officialStatusEditionInvalid =>
      'Could not open the offline editions. Refresh the official catalog and try again.';

  @override
  String officialStatusVerifyingCopy(String format) {
    return 'Verifying the saved $format…';
  }

  @override
  String officialStatusCopyFailed(String format) {
    return 'Could not copy this $format. Check the destination and free space.';
  }

  @override
  String officialStatusCopyInvalid(String format) {
    return 'Could not verify the saved $format. Download it again before copying.';
  }

  @override
  String officialStatusCopyOne(String name, String folder) {
    return 'Copied $name to $folder.';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Copied $countString MP3s to $folder.';
  }

  @override
  String officialStatusCopyPartial(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString copied before the copy stopped. Check offline files, folder access and free space. An incomplete file may remain in the selected folder.';
  }

  @override
  String officialStatusPreparing(String format) {
    return 'Preparing $format…';
  }

  @override
  String officialStatusSavedInvalid(String format) {
    return 'The saved $format could not be verified. No download started.';
  }

  @override
  String officialStatusDownloadingTemporary(String format) {
    return 'Downloading $format for this play only…';
  }

  @override
  String get officialStatusPlaybackCancelled => 'Playback download cancelled.';

  @override
  String officialStatusPlaybackFailed(String format) {
    return 'Could not play the $format recording. Check your connection or choose a saved format.';
  }

  @override
  String officialStatusPlaybackInvalid(String format) {
    return 'The $format recording could not be verified. Try refreshing the catalog or choose a saved format.';
  }

  @override
  String get officialStatusTemplateInvalid =>
      'Could not open an editable copy of this recording.';

  @override
  String helpTopic(String topic) {
    return 'Help: $topic';
  }

  @override
  String get helpTitle => 'Listening help';

  @override
  String get helpBackSettings => 'Back to Settings';

  @override
  String get helpBackArticle => 'Back to previous help page';

  @override
  String get helpLoadFailed => 'The bundled guides could not be read.';

  @override
  String get helpIntro =>
      'Find out how to listen, use Smart Play, and make sessions in this app. These guides are available offline.';

  @override
  String get helpSearch => 'Search listening help';

  @override
  String get helpReference => 'OCF reference';

  @override
  String get helpNoMatch => 'No matching guide sections.';

  @override
  String get helpOpenCreate => 'Open Create';

  @override
  String get helpOpenOfficial => 'Browse official recordings in the app';

  @override
  String get helpOpenStereo => 'Open stereo check';

  @override
  String get helpOpenFailed => 'Could not open the website.';

  @override
  String get helpWebsitePlayerNote =>
      'This reference describes the website player. In this app, open Smart Play settings from an eligible recording’s details instead.';

  @override
  String get helpWebsiteSmartPlay => 'Website Smart Play reference';

  @override
  String get helpWebsiteOriginal => 'Open original on the OCF website';

  @override
  String get helpEnglishGuideNotice =>
      'The guide text and search are currently in English.';

  @override
  String get helpTopicListen => 'getting started';

  @override
  String get helpTopicPlayer => 'playback and timers';

  @override
  String get helpTopicSmartPlay => 'Smart Play';

  @override
  String get helpTopicOffline => 'official recordings and offline listening';

  @override
  String get helpTopicStereo => 'the stereo check';

  @override
  String get helpTopicLibrary => 'your Library';

  @override
  String get helpTopicTrim => 'trimming audio';

  @override
  String get helpTopicCreate => 'mixes and timelines';

  @override
  String get helpTopicVoices => 'recording and reusable voices';

  @override
  String get helpTopicPractice => 'Affirmations and My Morning';

  @override
  String get helpTopicReminders => 'practice reminders';

  @override
  String get helpTopicReality => 'reality checks';

  @override
  String get helpTopicSessionFiles => 'session files and exports';

  @override
  String get helpTopicAppBackup => 'app backup and restore';

  @override
  String get helpTopicWebsiteBackup => 'website backup import';

  @override
  String get reminderBack => 'Back to previous page';

  @override
  String get reminderRealityPage => 'Reality check reminders';

  @override
  String get reminderTitle => 'Practice reminders';

  @override
  String get reminderRealityPath => 'Reality check';

  @override
  String get reminderPath => 'Reminders';

  @override
  String get reminderPrivacy =>
      'All reminders are optional. They stay on this device and don’t show your personal text on the lock screen.';

  @override
  String get reminderChecking => 'Checking reminders';

  @override
  String get reminderAndroidOnly =>
      'Reminder delivery is currently available on Android.';

  @override
  String get reminderAffirmation => 'Daily affirmation reminder';

  @override
  String get reminderAffirmationTime => 'Affirmations time';

  @override
  String get reminderMorning => 'Daily My Morning reminder';

  @override
  String get reminderMorningTime => 'My Morning time';

  @override
  String get reminderReality => 'Reality checks';

  @override
  String get reminderSafeCheck =>
      'Choose a check you can do safely where you are. Your reminders use its instruction.';

  @override
  String get reminderChooseChecks => 'Choose reality checks';

  @override
  String get reminderChecksPer => 'Checks per notification';

  @override
  String get reminderAllChecks => 'All selected checks';

  @override
  String reminderShuffle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Shuffle $countString checks';
  }

  @override
  String get reminderNotificationPreview => 'Notification preview';

  @override
  String get reminderNotificationExample =>
      'Notification preview (example mix)';

  @override
  String get reminderCadence => 'How often';

  @override
  String get reminderHourly => 'Hourly';

  @override
  String get reminderRandom => 'Random times';

  @override
  String get reminderDayStart => 'Start of check window';

  @override
  String get reminderDayEnd => 'End of check window';

  @override
  String get reminderRandomCount => 'Random checks per day';

  @override
  String get reminderQuietDay =>
      'No reality checks outside the selected daytime window.';

  @override
  String get reminderBedtime => 'Bedtime cues';

  @override
  String get reminderEnableBedtime => 'Enable bedtime cues';

  @override
  String get reminderBedtimeHelp =>
      'Optional short tones in a clock window you choose. OCF does not detect sleep. Android may delay or skip a cue; notification volume and Do Not Disturb still apply.';

  @override
  String get reminderBedtimeTone => 'Bedtime tone';

  @override
  String get reminderPreviewTone => 'Preview tone';

  @override
  String get reminderPreviewPolicy =>
      'Samples use your media volume and current audio output. Scheduled cues use Android notification settings.';

  @override
  String get reminderBedtimeStart => 'Bedtime window start';

  @override
  String get reminderBedtimeEnd => 'Bedtime window end';

  @override
  String get reminderInterval => 'Interval';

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
  String get reminderCap => 'Maximum cues per night';

  @override
  String get reminderPair => 'Pair with a check (optional)';

  @override
  String get reminderNoPreference => 'No preference';

  @override
  String get reminderBedtimeQuiet =>
      'The first cue is planned one interval after the window opens. The end time is quiet.';

  @override
  String get reminderDream => 'Dream reminder';

  @override
  String get reminderDreamOnce => 'One-time dream tone';

  @override
  String get reminderDreamHelp =>
      'Plays one short tone, with no looping or dismissal needed. Your phone’s volume, notification, and Do Not Disturb settings still apply.';

  @override
  String get reminderChooseDate => 'Choose date and time';

  @override
  String get reminderDreamTone => 'Dream tone';

  @override
  String get reminderPrecise => 'Android precise alarm settings';

  @override
  String get reminderDeliveryLate =>
      'Android may deliver ordinary reminders late.';

  @override
  String get reminderRefill =>
      'Daily reminders and reality checks are scheduled up to 18 days ahead. Opening OCF refreshes them. Android may deliver ordinary reminders late.';

  @override
  String get reminderSave => 'Save reminders';

  @override
  String get reminderDeviceTone => 'Device notification tone';

  @override
  String get reminderChime => 'Soft chime';

  @override
  String get reminderBell => 'Soft bell';

  @override
  String reminderPreviewing(String tone) {
    return 'Previewing $tone…';
  }

  @override
  String get reminderMuted =>
      'Media volume is muted. Turn it up and try Preview tone again.';

  @override
  String get reminderPreviewFailed =>
      'Could not play that sample. Check your audio output and try again.';

  @override
  String reminderClockLabel(String label, String time) {
    return '$label: $time';
  }

  @override
  String get reminderOpenFailed =>
      'Could not open reminder settings. Nothing was changed.';

  @override
  String get reminderBedtimeOff =>
      'Bedtime cues are off. Other changes need notification permission to save.';

  @override
  String get reminderRealityOff => 'Reality check saved. Reminders are off.';

  @override
  String get reminderOff => 'Reminders are off.';

  @override
  String get reminderInexact =>
      'Saved. The dream tone may be delayed unless you allow precise alarms in Android settings.';

  @override
  String get reminderSaved => 'Reminders saved.';

  @override
  String get reminderSaveFailed =>
      'Could not schedule reminders. Check notification settings and try again.';

  @override
  String get reminderAlarmSettingsFailed =>
      'Could not open Android alarm settings.';

  @override
  String get reminderClockSkipped =>
      'That local time is skipped by a clock change. Choose another time.';

  @override
  String get reminderInvalidDraft =>
      'Could not save these reminder settings. Check your choices and try again.';

  @override
  String get reminderUnsupported =>
      'Notifications aren’t supported on this build.';

  @override
  String get reminderDenied =>
      'Notifications weren’t enabled. Your previous settings are unchanged.';

  @override
  String get reminderDreamFuture =>
      'Choose a future dream reminder within 30 days.';

  @override
  String get reminderShortWindow =>
      'Choose a same-day check window at least 15 minutes long.';

  @override
  String get reminderRandomFit =>
      'Choose 1 to 12 random checks that fit the selected window.';

  @override
  String get reminderWindowAndCap =>
      'Choose a bedtime window longer than the interval, with at most four cues.';

  @override
  String get reminderCheckDialog => 'Reality checks in reminders';

  @override
  String get reminderCheckDialogHelp =>
      'Choose at least one. A notification can show all selected checks or shuffle a smaller mix.';

  @override
  String reminderManageCheck(String name) {
    return 'Manage $name';
  }

  @override
  String get reminderEditCheck => 'Edit';

  @override
  String get reminderRemoveCheck => 'Remove';

  @override
  String get reminderAddCheck => 'Add custom check';

  @override
  String get reminderCancel => 'Cancel';

  @override
  String get reminderUseChecks => 'Use selected checks';

  @override
  String reminderDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String get realityCheckStandardLabel => 'Ask and observe';

  @override
  String get realityCheckStandardPrompt =>
      'Am I dreaming? Pause and notice what is happening around you.';

  @override
  String get realityCheckFingerThroughPalmLabel => 'Finger through palm';

  @override
  String get realityCheckFingerThroughPalmPrompt =>
      'Gently press one finger against your opposite palm. Does it pass through unexpectedly? Never force it.';

  @override
  String get realityCheckStretchFingerLabel => 'Finger stretch';

  @override
  String get realityCheckStretchFingerPrompt =>
      'Lightly tug a finger without bending or forcing it. Does it seem to stretch in an impossible way?';

  @override
  String get realityCheckPinchNoseLabel => 'Pinch nose and breathe';

  @override
  String get realityCheckPinchNosePrompt =>
      'Gently pinch your nostrils and try one light breath through your nose. Let go right away. Does air still pass?';

  @override
  String get realityCheckReadTwiceLabel => 'Read twice';

  @override
  String get realityCheckReadTwicePrompt =>
      'Read a short line. Look away, then reread it. Did anything change?';

  @override
  String get realityCheckCountFingersLabel => 'Count your fingers';

  @override
  String get realityCheckCountFingersPrompt =>
      'Look at one hand and count your fingers slowly. Look again. Is anything unusual?';

  @override
  String get realityCheckCheckTimeLabel => 'Check the time twice';

  @override
  String get realityCheckCheckTimePrompt =>
      'Look at a clock, look away, then check again. Did the time or display change unexpectedly?';

  @override
  String get realityCheckSimpleMathLabel => 'Do simple math';

  @override
  String get realityCheckSimpleMathPrompt =>
      'Try a simple sum in your head, then check it again. Does the answer stay consistent?';

  @override
  String get realityCheckMentalFlightLabel => 'Imagine floating';

  @override
  String get realityCheckMentalFlightPrompt =>
      'With your feet on the ground, imagine floating or flying. Notice what happens. Never actually jump.';

  @override
  String get realityCheckCheckReflectionLabel => 'Check a reflection';

  @override
  String get realityCheckCheckReflectionPrompt =>
      'If a mirror is nearby, look away and back. Does anything about the reflection seem off?';

  @override
  String get realityCheckPersonalTotemLabel => 'Personal totem';

  @override
  String get realityCheckPersonalTotemPrompt =>
      'Think of your usual reality-check object. Does it look or behave the way you expect?';

  @override
  String get realityCheckTraceStepsLabel => 'Trace your steps';

  @override
  String get realityCheckTraceStepsPrompt =>
      'Think back a few minutes. What were you doing, and how did you get here?';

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
  String get previewTextTitle => 'Translation preview';

  @override
  String get previewTextNotice =>
      'Provisional text only. The official recording and its cues are still in English.';

  @override
  String get previewTextNoAudio => 'No official translated audio is included.';

  @override
  String get previewTextUnavailable => 'The translation could not be opened.';

  @override
  String get previewTextSpoken => 'Spoken cue';

  @override
  String get previewTextScript => 'Script';

  @override
  String get previewFullSpanishTitle => 'Full Spanish session script';

  @override
  String get previewFullSpanishNotice =>
      'Provisional text for the default Nutricia session. Optional stages, playback, and recording are not included.';

  @override
  String get aboutHeading => 'About OCF';

  @override
  String get aboutReadingBuild => 'Reading build information…';

  @override
  String aboutVersion(String version) {
    return 'Version: $version';
  }

  @override
  String get aboutChangelog => 'App changelog';

  @override
  String aboutBuildNumber(String buildNumber) {
    return 'Build number: $buildNumber';
  }

  @override
  String aboutBuildDateUtc(String buildDateUtc) {
    return 'Build date (UTC): $buildDateUtc';
  }

  @override
  String get aboutDetailsCopied => 'Build details copied.';

  @override
  String get aboutCopyDetails => 'Copy build details';

  @override
  String get aboutDiagnostics => 'App diagnostics';

  @override
  String get aboutPrivacyAndroid => 'Android app privacy policy';

  @override
  String get aboutSourceContribute => 'Source code and contribute';

  @override
  String get aboutCommunityDiscord => 'OCF Community Discord';

  @override
  String get changelogOpenFailed => 'Could not open the changelog. Try again';

  @override
  String get changelogOpening => 'Opening app changelog';

  @override
  String changelogInstalledWithVersion(String installedVersion) {
    return 'Installed version: $installedVersion';
  }

  @override
  String get changelogInstalledNotesMissing =>
      'No notes for this installed version are bundled.';

  @override
  String get changelogAllNotesMissing => 'No release notes are bundled.';

  @override
  String get changelogLatest => 'Latest bundled release';

  @override
  String get changelogOlder => 'Older releases';

  @override
  String get changelogInstalled => 'Installed version';

  @override
  String get diagnosticsCleared => 'Diagnostics cleared.';

  @override
  String get diagnosticsClearFailed => 'Could not clear saved diagnostics.';

  @override
  String get diagnosticsReading => 'Reading diagnostics';

  @override
  String get diagnosticsPrivacy =>
      'OCF keeps a small log of app steps and failure codes on this device. It does not include your titles, recordings, settings, file paths, or raw errors. Nothing is sent automatically.';

  @override
  String get diagnosticsReview => 'Review issue report';

  @override
  String get diagnosticsRefresh => 'Refresh';

  @override
  String get diagnosticsClear => 'Clear diagnostics';

  @override
  String get diagnosticsUnavailable =>
      'Saved diagnostics are unavailable. Some recent events may only be available until the app closes.';

  @override
  String get diagnosticsRecent => 'Recent app events';

  @override
  String get diagnosticsEmpty => 'No diagnostic events yet.';

  @override
  String get diagnosticsScreenshotFailed =>
      'Could not preview that screenshot. Choose a still PNG or JPEG under 8 MB.';

  @override
  String get diagnosticsActionFailed =>
      'Could not complete that action. You can select the report text below.';

  @override
  String get diagnosticsShareUnavailable => 'Android sharing is not available.';

  @override
  String get diagnosticsShareCanceled => 'Sharing canceled.';

  @override
  String get diagnosticsScreenshotPrepareFailed =>
      'Could not prepare the screenshot. Remove it and retry, or attach it yourself.';

  @override
  String get diagnosticsShareOpened => 'Android share sheet opened.';

  @override
  String get diagnosticsShareOpenFailed =>
      'Could not open the share sheet. Copy the report or attach the image yourself.';

  @override
  String get diagnosticsCopied => 'Reviewed report copied.';

  @override
  String get diagnosticsEmailOpened =>
      'Email draft opened. OCF did not send it.';

  @override
  String diagnosticsEmailFailed(String support) {
    return 'Could not open an email draft. Copy the report and email $support.';
  }

  @override
  String get diagnosticsGithubOpened =>
      'GitHub opened. Paste the report if you choose to post it.';

  @override
  String get diagnosticsGithubFailed =>
      'Could not open GitHub. Copy the report and visit the OCF app Issues page.';

  @override
  String get diagnosticsPreparing => 'Preparing report';

  @override
  String get diagnosticsInstructions =>
      'Review the exact report below. Add what happened in your draft and leave out private details. Email opens a draft. GitHub issues are public: copy this report, then open GitHub and paste it only if you want to share it. OCF does not send or post anything.';

  @override
  String get diagnosticsNoteLabel => 'What were you trying to do? (optional)';

  @override
  String get diagnosticsNoteHelp =>
      'Leave out personal information, passwords and private links.';

  @override
  String get diagnosticsIncludeDevice => 'Include device make/model';

  @override
  String get diagnosticsReadingDevice => 'Reading make/model…';

  @override
  String get diagnosticsDeviceUnavailable =>
      'Make/model is not available on this device.';

  @override
  String get diagnosticsDeviceOptional =>
      'Optional. Off unless you include it.';

  @override
  String get diagnosticsReportText => 'Report text';

  @override
  String get diagnosticsEmailTo => 'Email to: ocf-app@ocfproject.org';

  @override
  String diagnosticsSubjectDisplay(String subject) {
    return 'Email subject and GitHub title: $subject';
  }

  @override
  String get diagnosticsGithubLink =>
      'GitHub: github.com/ocfproject-org/ocf-app/issues';

  @override
  String diagnosticsGithubDraft(String githubBody) {
    return 'GitHub draft text: $githubBody';
  }

  @override
  String get diagnosticsScreenshotGuidance =>
      'Optional screenshot: check for personal details. Email and GitHub draft buttons do not attach images. If you want to add one there, attach it from your device after opening the draft.';

  @override
  String get diagnosticsChooseScreenshot => 'Preview a screenshot';

  @override
  String get diagnosticsReplaceScreenshot => 'Choose a different screenshot';

  @override
  String get diagnosticsRemoveScreenshot => 'Remove screenshot';

  @override
  String get diagnosticsScreenshotUnavailable =>
      'In-app screenshot preview is not available on this platform.';

  @override
  String get diagnosticsScreenshotAccessibility =>
      'Selected screenshot, local review only';

  @override
  String get diagnosticsShareGuidance =>
      'Share on this device opens Android’s share sheet with the reviewed text and, if selected, the previewed image. You choose the receiving app. The receiving app may keep a copy.';

  @override
  String get diagnosticsShare => 'Share on this device';

  @override
  String get diagnosticsCopy => 'Copy report';

  @override
  String get diagnosticsEmail => 'Open email draft';

  @override
  String get diagnosticsGithub => 'Open GitHub draft';

  @override
  String get aboutNotRecorded => 'Not recorded';

  @override
  String get storageActionFailed => 'Could not finish the storage action.';

  @override
  String get storageChecking => 'Checking…';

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
  String get storageRemoveTitle => 'Remove offline recordings?';

  @override
  String get storageRemoveExplanation =>
      'Individually pinned recordings will be removed. Whole editions, exported copies, your own audio, sessions and settings will stay.';

  @override
  String get storageRemoveDownloads => 'Remove downloads';

  @override
  String storageFreed(String size) {
    return 'Freed $size.';
  }

  @override
  String storageFreedPartial(String size, String skipped) {
    return 'Freed $size. $skipped files could not be removed.';
  }

  @override
  String get storageCopyTitle => 'Copy app data to another folder?';

  @override
  String get storageCopyExplanation =>
      'OCF will use the new folder after you quit and reopen the app. Your existing data stays where it is as a backup. The copy needs room for all your app data, including offline recordings.';

  @override
  String get storageChooseParent => 'Choose parent folder';

  @override
  String get storageHeading => 'Local storage';

  @override
  String get storageBack => 'Back to Settings';

  @override
  String get storageTemporaryHeading => 'Temporary official audio';

  @override
  String get storageTemporaryExplanation =>
      'Clears temporary plays and reusable Smart Play audio. Keeps the catalog list, offline downloads, your recordings, sessions and settings.';

  @override
  String get storageClearTemporary => 'Clear temporary audio';

  @override
  String get storageIndividualHeading => 'Individually kept offline';

  @override
  String get storageWholePath =>
      'To remove or copy a whole edition, go to Play → Browse official recordings → Download a whole edition.';

  @override
  String get storageIndividualExplanation =>
      'Official recordings you explicitly kept on this device.';

  @override
  String get storageRemoveOffline => 'Remove offline downloads';

  @override
  String get storageRefresh => 'Refresh storage sizes';

  @override
  String get storageExportHeading => 'Session export folder';

  @override
  String get storageExportUnavailable =>
      'This folder is unavailable. Save As will use another location.';

  @override
  String get storageExportExplanation =>
      'The suggested folder for session ZIP and JSON exports. You can still choose a different folder when saving. Existing files and app data do not move.';

  @override
  String get storageChooseExport => 'Choose export folder';

  @override
  String get storageResetExport => 'Reset export folder';

  @override
  String get storageDataHeading => 'App data folder';

  @override
  String get storagePreviousFolder => 'Previous folder, kept as a backup:';

  @override
  String get storagePendingFolder =>
      'Quit and reopen OCF to copy app data and switch to:';

  @override
  String get storageCancelFolder => 'Cancel folder change';

  @override
  String get storageChooseData => 'Choose app data folder';

  @override
  String get storageAndroidStorage =>
      'Android keeps the app’s recordings, settings and sessions in its private app storage. Export sessions you want to move elsewhere.';

  @override
  String get storageCheckingSemantics => 'Checking local storage';

  @override
  String get nativeBackupCancelled => 'Backup operation cancelled.';

  @override
  String get nativeBackupDataBusy =>
      'Local data is busy. Finish the other change and try again.';

  @override
  String get nativeBackupPickerFailed =>
      'The document picker could not finish.';

  @override
  String get nativeBackupOperationFailed =>
      'Could not complete the backup operation. Check available storage and try again.';

  @override
  String get nativeBackupPreparing => 'Preparing and verifying your backup';

  @override
  String get nativeBackupSaving => 'Saving and verifying your backup';

  @override
  String get nativeBackupSaveCanceled =>
      'Save cancelled. You can choose another location.';

  @override
  String nativeBackupSaved(String name) {
    return 'Saved and verified $name.';
  }

  @override
  String get nativeBackupOpening => 'Opening backup';

  @override
  String get nativeBackupOpenCanceled => 'Open cancelled.';

  @override
  String get nativeBackupRestoring => 'Restoring reviewed data';

  @override
  String get nativeBackupRestorePlayback =>
      'Stop playback before restoring an app backup.';

  @override
  String get nativeBackupRestoreReopen =>
      'Backup restored. Reopen OCF to refresh the restored data.';

  @override
  String nativeBackupRestoreFinished(String files, String takes) {
    return 'Restore finished. Added $files files and $takes reusable voice takes.';
  }

  @override
  String get nativeBackupOpeningReview => 'Opening saved backup review';

  @override
  String get nativeBackupReviewingChanges => 'Reviewing local changes';

  @override
  String get nativeBackupCheckingChanges =>
      'Checking backup and reviewing changes';

  @override
  String get nativeBackupGuidance =>
      'Keep a backup outside the app before uninstalling or switching between the preview and store versions. The backup can contain personal voice clips, sessions, settings, and practice data. It does not include downloaded official audio.';

  @override
  String get nativeBackupPrepare => 'Prepare an app backup';

  @override
  String get nativeBackupOpen => 'Open an app backup';

  @override
  String get nativeBackupNotify =>
      'Notify when the next backup can be reviewed';

  @override
  String get nativeBackupNotifyHelp =>
      'Optional. The alert contains no backup details. If Android stops the app before preparation finishes, reopen the backup to retry.';

  @override
  String get nativeBackupRecheck => 'Recheck saved backup';

  @override
  String get nativeBackupDiscardSavedProgress =>
      'Discarding saved backup review';

  @override
  String get nativeBackupDiscardSaved => 'Discard saved backup review';

  @override
  String get nativeBackupCancelPreparation => 'Cancel preparation';

  @override
  String nativeBackupReadyToSave(String sessions, String reusableTakes) {
    return 'Ready to save: $sessions sessions and $reusableTakes reusable voice takes.';
  }

  @override
  String nativeBackupUnresolvedExport(String unresolvedMedia) {
    return '$unresolvedMedia media references could not be included.';
  }

  @override
  String get nativeBackupSaveAs => 'Save backup as…';

  @override
  String nativeBackupReview(String reviewName) {
    return 'Review: $reviewName';
  }

  @override
  String get nativeBackupConflictPreservation =>
      'Existing conflicting files and recordings will be kept. Only reviewed additions and compatible records are restored.';

  @override
  String nativeBackupRestoreSummary(String sessions, String reusableTakes) {
    return '$sessions sessions in the backup · $reusableTakes new reusable voice takes';
  }

  @override
  String nativeBackupRestoreConflict(
    String conflictingGroups,
    String conflictingTakes,
  ) {
    return '$conflictingGroups conflicting file groups and $conflictingTakes conflicting takes kept as-is';
  }

  @override
  String nativeBackupUnresolvedRestore(String unresolvedMedia) {
    return '$unresolvedMedia media references still need their source files.';
  }

  @override
  String nativeBackupLibraryCounts(
    String added,
    String duplicates,
    String conflicts,
  ) {
    return 'Library records: $added new, $duplicates already present, $conflicts conflicting.';
  }

  @override
  String get nativeBackupRestore => 'Restore reviewed data';

  @override
  String get nativeBackupClosingReview => 'Closing backup review';

  @override
  String get nativeBackupDiscardReview => 'Discard backup review';

  @override
  String get nativeBackupRecoveryTitle => 'Interrupted backup restore';

  @override
  String get nativeBackupRecoveryBlocked =>
      'OCF could not safely finish recovering an interrupted restore, so it did not open your library.';

  @override
  String get nativeBackupRecoverySafety =>
      'Do not uninstall OCF, clear app data, or delete the backup. If your app data is on a disconnected drive, reconnect it and reopen OCF. If this persists, keep the data folder and external backup as they are.';

  @override
  String webBackupShowSection(String name, String count) {
    return 'Show $name ($count)';
  }

  @override
  String webBackupHideSection(String name, String count) {
    return 'Hide $name ($count)';
  }

  @override
  String get webBackupImportFailed =>
      'Could not import this backup. Check the file or review it again. Saved data was not replaced.';

  @override
  String get webBackupPickerFailed =>
      'The document picker could not read the backup.';

  @override
  String get webBackupOperationFailed => 'Could not finish the backup action.';

  @override
  String get webBackupReviewedAndSaved =>
      'Website backup reviewed and saved on this device.';

  @override
  String get webBackupHumanPlusPrep => 'Official Human Plus preparation';

  @override
  String get webBackupOcfPrep => 'OCF Preparation Learning';

  @override
  String get webBackupUnknown => 'Unknown entry';

  @override
  String get webBackupPrivateLibrary => 'Private library';

  @override
  String get webBackupSitePreferences => 'Site and audio preferences';

  @override
  String get webBackupSiteBackup => 'Site backup';

  @override
  String webBackupCounts(String added, String duplicates, String conflicts) {
    return '$added new · $duplicates already saved · $conflicts conflicts';
  }

  @override
  String get webBackupHeading => 'Website backups';

  @override
  String get webBackupGuidance =>
      'Bring your OCF website data into the app from a backup file. Nothing is uploaded.';

  @override
  String get webBackupChoose => 'Choose website backup';

  @override
  String get webBackupChecking => 'Checking backup';

  @override
  String webBackupSectionCounts(String section, String counts) {
    return '$section: $counts';
  }

  @override
  String get webBackupLibraryPreserve =>
      'Existing items stay. A conflicting personal line is kept as a separate copy.';

  @override
  String get webBackupSitePreserve =>
      'Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change.';

  @override
  String get webBackupSmartPreserve =>
      'Web Smart Play selections are kept for review, not automatically applied to the player.';

  @override
  String get webBackupReplaceConflicting =>
      'Replace conflicting copies of imported website settings';

  @override
  String get webBackupReplaceHelp =>
      'Does not replace native audio settings or learned history.';

  @override
  String get webBackupConfirm => 'Confirm import';

  @override
  String get webBackupCancel => 'Cancel import';

  @override
  String get webBackupSummaryHelp =>
      'This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations.';

  @override
  String get webBackupSavedSettings => 'Saved website settings';

  @override
  String webBackupSiteDetails(String theme, String edition, String format) {
    return 'Theme: $theme · Edition: $edition · Format: $format';
  }

  @override
  String get webBackupThemeUnavailable =>
      'This theme is saved as a preference from the website. It is not available in the app.';

  @override
  String get webBackupApplyTheme => 'Use this theme in the app';

  @override
  String get webBackupSavedSmart =>
      'Saved website Smart Play selections (not active in the player)';

  @override
  String webBackupSmartDefault(String mode) {
    return 'Default: $mode';
  }

  @override
  String get webBackupSessionSettings => 'session settings';

  @override
  String get webBackupLearnedHistory => 'learned history';

  @override
  String webBackupGuideDetails(String locale, String fingerprint) {
    return 'Guide · $locale · $fingerprint';
  }

  @override
  String get webBackupAffirmations => 'affirmations';

  @override
  String get webBackupSavedWebsiteFavorite => 'Saved website favorite';

  @override
  String get webBackupFlaggedSessions => 'favorite and to-do sessions';

  @override
  String get webBackupToDo => 'To do';

  @override
  String get webBackupRoutineCues => 'routine cues';

  @override
  String get webBackupHistoricalHumanPlus => 'Historical Human Plus';

  @override
  String get webBackupCustomCue => 'Custom cue';

  @override
  String get timelineEditorOpenError =>
      'Could not open the saved timeline. The existing file was not changed.';

  @override
  String get timelineEditorNamedSaved =>
      'Named session saved. Add it in My Morning when you want.';

  @override
  String get timelineEditorNamedSaveError =>
      'Could not save the named session. Your draft was kept.';

  @override
  String get timelineEditorBlocksSaved =>
      'Building blocks saved. Add them to Play order to listen.';

  @override
  String get timelineEditorTimelineSaved =>
      'Timeline and reusable blocks saved on this device.';

  @override
  String get timelineEditorTimelineSaveError => 'Could not save the timeline.';

  @override
  String get timelineEditorCoverUpdated =>
      'Cover and name updated. Save timeline to keep them on this device.';

  @override
  String get timelineEditorKeepBlock =>
      'Block kept in your library. Add it to Play order to listen.';

  @override
  String get timelineEditorBrowseBlocks => 'Browse saved blocks';

  @override
  String timelineEditorAddedToOrder(String title) {
    return 'Added $title to play order.';
  }

  @override
  String get timelineEditorSetLevels => 'Set timeline levels';

  @override
  String get timelineEditorSetLevelsHelp =>
      'Sets the same level wherever that audio is used in Play order, replacing individual levels. Premixed recordings and saved building blocks are not changed.';

  @override
  String get timelineEditorSetBed => 'Set background bed level';

  @override
  String get timelineEditorSetVoice => 'Set voice clip level';

  @override
  String get timelineEditorApplyLevels => 'Apply levels';

  @override
  String get timelineEditorLevelsUpdated =>
      'Play order levels updated. Save timeline to keep them.';

  @override
  String timelineEditorStartsAndLasts(String start, String duration) {
    return 'Starts $start · $duration long';
  }

  @override
  String timelineEditorDuration(String duration) {
    return 'Duration $duration';
  }

  @override
  String get timelineEditorTitle => 'Session timeline';

  @override
  String get timelineEditorNeedQueue =>
      'Add a saved block to Play order to enable playback.';

  @override
  String get timelineEditorKeepCurrent => 'Keep as current timeline';

  @override
  String get timelineEditorSave => 'Save timeline';

  @override
  String get timelineEditorSaveNamed => 'Save as named session';

  @override
  String get timelineEditorPlay => 'Play timeline';

  @override
  String timelineEditorCustomBasedOn(String source) {
    return 'Custom based on $source';
  }

  @override
  String get timelineEditorExplanation =>
      'Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.';

  @override
  String get timelineEditorImportedHelp =>
      'Imported timeline. Play it without replacing your current draft.';

  @override
  String get timelineEditorCustomHelp =>
      'Custom copy. It starts with this template’s blocks only. Play it without replacing your current draft.';

  @override
  String get timelineEditorName => 'Timeline name';

  @override
  String get timelineEditorTimeLimit => 'Overall time limit (optional)';

  @override
  String get timelineEditorLimitExample => 'For example 15:00';

  @override
  String get timelineEditorLimitHelp =>
      'Leave blank to play every block in full.';

  @override
  String get timelineEditorNoSignal => 'No extra signal';

  @override
  String get timelineEditorLeaveAsleep => 'Leave asleep';

  @override
  String get timelineEditorWakeSignal => 'Waking C1 signal';

  @override
  String get timelineEditorWakeLast => 'Play waking signal for the last';

  @override
  String get timelineEditorSecondsMinutes => 'Seconds or minutes:seconds';

  @override
  String get timelineEditorWakeLastHelp =>
      'For example, 30 or 1:00. The signal fades in and out within the last playable block, without adding time. It does not add spoken instructions.';

  @override
  String get timelineEditorExactMarkers =>
      'This timeline already has exact timing markers. Keep them or switch to a duration from the end.';

  @override
  String get timelineEditorUseLastDuration => 'Use last-block duration instead';

  @override
  String get timelineEditorReturnComplete => 'Waking return complete';

  @override
  String get timelineEditorCloserStarts => 'First closer word starts';

  @override
  String get timelineEditorCloserEnds => 'Last closer word ends';

  @override
  String get timelineEditorMarkerExample => 'For example 1:35';

  @override
  String get timelineEditorExportCover => 'Export timeline or choose cover';

  @override
  String get timelineEditorOrder => 'Play order';

  @override
  String get timelineEditorEmptyQueue =>
      'Nothing is queued. Create a block or choose one from your library.';

  @override
  String timelineEditorTotal(String total) {
    return 'Total before time limit: $total';
  }

  @override
  String timelineEditorMoveUp(String number) {
    return 'Move block $number up';
  }

  @override
  String timelineEditorMoveDown(String number) {
    return 'Move block $number down';
  }

  @override
  String timelineEditorEditBlock(String number) {
    return 'Edit block $number';
  }

  @override
  String timelineEditorRemoveBlock(String number) {
    return 'Remove block $number';
  }

  @override
  String get timelineEditorReusable => 'Reusable building blocks';

  @override
  String get timelineEditorReusableEmptyHelp =>
      'Saved blocks stay in your library until you choose one.';

  @override
  String get timelineEditorReusableEditHelp =>
      'Edits here do not change blocks already added to your timeline.';

  @override
  String get timelineEditorNewBlock => 'New building block';

  @override
  String get timelineEditorBedHelp =>
      'Choose an official Focus bed in a new block, or add local audio to your Library.';

  @override
  String timelineEditorEditSaved(String title) {
    return 'Edit saved block $title';
  }

  @override
  String timelineEditorAddedAs(String title, String number) {
    return 'Added $title as block $number.';
  }

  @override
  String timelineEditorAddSaved(String title) {
    return 'Add $title to play order';
  }

  @override
  String timelineEditorRemoveSaved(String title) {
    return 'Remove saved $title';
  }

  @override
  String get timelineEditorSoundBed => 'Sound bed';

  @override
  String get timelineEditorNone => 'None';

  @override
  String get timelineEditorMissingAudio => 'Missing audio';

  @override
  String get timelineEditorBlockTitle => 'Building block';

  @override
  String get timelineEditorBlockName => 'Block name';

  @override
  String get timelineEditorBedStart => 'Start within bed (seconds or mm:ss)';

  @override
  String get timelineEditorBedStartRelative =>
      'Time is relative to the included compact audio.';

  @override
  String get timelineEditorBedStartExample =>
      'For example, 5:00 skips the first five minutes.';

  @override
  String get timelineEditorLoopBed => 'Loop the bed if it ends early';

  @override
  String get timelineEditorLoopBedHelp =>
      'The start offset applies only on entry. Loops restart at the beginning of the source.';

  @override
  String get timelineEditorBedVolume => 'Bed volume';

  @override
  String get timelineEditorFocusOptional => 'Focus level (optional)';

  @override
  String get timelineEditorFocus20 => 'Focus 20 (sleep)';

  @override
  String timelineEditorFocus(String level) {
    return 'Focus $level';
  }

  @override
  String get timelineEditorSweep => 'Stereo sweep into next block';

  @override
  String get timelineEditorSweepHelp =>
      'For a change between awake Focus levels. Blends the beds at the join, and the sweep fades over the next 4 seconds.';

  @override
  String get timelineEditorExitSignal => 'Exit signal';

  @override
  String get timelineEditorExitHelp =>
      'Play the waking C1 tone near the end of this block. The next block still plays.';

  @override
  String get timelineEditorExitDuration =>
      'Exit signal duration (seconds or mm:ss)';

  @override
  String get timelineEditorExitExample => 'For example, 30 or 1:00.';

  @override
  String timelineEditorVoiceClip(String number) {
    return 'Voice clip $number';
  }

  @override
  String get timelineEditorVoiceStart => 'Voice starts at (seconds or mm:ss)';

  @override
  String timelineEditorVoiceVolume(String number) {
    return 'Voice clip $number volume';
  }

  @override
  String timelineEditorRemoveVoice(String number) {
    return 'Remove voice clip $number';
  }

  @override
  String get timelineEditorAddVoice => 'Add voice clip';

  @override
  String get timelineEditorFitVoice => 'Fit duration to voice';

  @override
  String get timelineEditorFitVoiceHelp =>
      'Use the last voice ending plus your chosen tail.';

  @override
  String get timelineEditorTail => 'Tail after last voice (seconds or mm:ss)';

  @override
  String get timelineEditorBlockLength => 'Block length (seconds or mm:ss)';

  @override
  String get timelineEditorKeepAndAdd => 'Keep block and add to play order';

  @override
  String get timelineEditorKeepOnly => 'Keep in building blocks only';

  @override
  String get timelineEditorSaveBlock => 'Save block';

  @override
  String get trimEditorPreviewSubtitle => 'Trim preview';

  @override
  String get trimEditorPlayError => 'Could not play from this point.';

  @override
  String get trimEditorRangeError =>
      'Choose a start and end within the original audio. End must be after start.';

  @override
  String get trimEditorNameError => 'Enter a name up to 120 characters.';

  @override
  String get trimEditorSaving => 'Saving excerpt…';

  @override
  String get trimEditorExporting => 'Exporting excerpt…';

  @override
  String get trimEditorExportCancelled => 'Export cancelled.';

  @override
  String get trimEditorWavSaved => 'WAV excerpt saved.';

  @override
  String get trimEditorSaveFailed => 'Could not save the excerpt.';

  @override
  String get trimEditorPrepareFailed =>
      'Could not prepare this excerpt. Check available storage.';

  @override
  String trimEditorPlaybackPosition(String seconds) {
    return 'Playback position: $seconds s';
  }

  @override
  String get trimEditorPlot => 'Audio plot';

  @override
  String get trimEditorPlotHint =>
      'Use the range slider or Precise times to adjust the cut.';

  @override
  String trimEditorRange(String start, String end) {
    return 'Start $start s · End $end s';
  }

  @override
  String get trimEditorPreviewError =>
      'Choose a valid start and end to preview.';

  @override
  String get trimEditorPause => 'Pause';

  @override
  String get trimEditorPlayFrom => 'Play from playhead';

  @override
  String get trimEditorPreviewSelection => 'Preview selection';

  @override
  String get trimEditorZoomIn => 'Zoom in around playhead';

  @override
  String get trimEditorZoomOut => 'Zoom out around playhead';

  @override
  String get trimEditorMoreTools => 'More timeline tools';

  @override
  String get trimEditorEarlier => 'View earlier';

  @override
  String get trimEditorLater => 'View later';

  @override
  String get trimEditorFit => 'Fit track';

  @override
  String get trimEditorMarkStart => 'Set start at playhead';

  @override
  String get trimEditorMarkEnd => 'Set end at playhead';

  @override
  String get trimEditorPreciseTimes => 'Precise times';

  @override
  String get trimEditorPlayhead => 'Playhead position';

  @override
  String get trimEditorStartTime => 'Start time';

  @override
  String get trimEditorEndTime => 'End time';

  @override
  String get trimEditorTimeFormat =>
      'Use seconds or minutes:seconds, such as 1:30.5.';

  @override
  String get trimEditorDetails => 'Excerpt details';

  @override
  String get trimEditorExcerptName => 'Excerpt name';

  @override
  String get trimEditorUseAs => 'Use excerpt as';

  @override
  String get trimEditorBedRole => 'Binaural or sound bed';

  @override
  String get trimEditorVoiceRole => 'Spoken clip';

  @override
  String get trimEditorSaveCopy => 'Save a trimmed copy';

  @override
  String get trimEditorSaveExcerpt => 'Save excerpt to library';

  @override
  String get trimEditorExportWav => 'Export WAV excerpt';

  @override
  String get trimEditorTrimCopy => 'Trim a copy';

  @override
  String get trimEditorCreate => 'Create audio excerpt';

  @override
  String get trimEditorViewUnavailable => 'Audio view unavailable';

  @override
  String get trimEditorReadingView => 'Reading audio view…';

  @override
  String get trimEditorSpectrogram => 'Spectrogram (0–12 kHz)';

  @override
  String get trimEditorWaveform => 'Stereo waveform';

  @override
  String get trimGraphDragStart => 'Drag start marker';

  @override
  String get trimGraphDragEnd => 'Drag end marker';

  @override
  String get mixerAmbience => 'Ambience';

  @override
  String get mixerBed => 'Recorded bed or complete recording';

  @override
  String get mixerNoise => 'Generated noise';

  @override
  String mixerLevelLabel(String layer) {
    return '$layer level';
  }

  @override
  String mixerUnmute(String layer) {
    return 'Unmute $layer';
  }

  @override
  String mixerMute(String layer) {
    return 'Mute $layer';
  }

  @override
  String get mixerOff => 'Off';

  @override
  String get mixerMissing => 'Missing source';

  @override
  String get mixerRepeatGap => 'Repeat after gap';

  @override
  String get mixerLoop => 'Loop whole file';

  @override
  String get mixerAmbienceFade => 'Crossfade ambience loop';

  @override
  String get mixerAmbienceFadeHelp => 'Blend up to 0.2 seconds at each wrap.';

  @override
  String get mixerVoiceDelay => 'First spoken clip after (seconds)';

  @override
  String get mixerVoiceGap => 'Gap after the clip ends (seconds)';

  @override
  String get mixerSecondsRange => '0 to 86,400 seconds';

  @override
  String get mixerSecondsError => 'Enter valid seconds.';

  @override
  String get mixerFilesHelp =>
      'Add files above and choose a source for each layer. Complete recordings are not split into stems.';

  @override
  String get mixerLevelsNext =>
      'Layer levels apply to the next custom mix you play.';

  @override
  String get mixerLevelsNow =>
      'Layer levels update the playing mix and your draft.';

  @override
  String get mixerSave => 'Save mix on this device';

  @override
  String mixerLevel(String level) {
    return 'Layer level: $level';
  }

  @override
  String mixerLevelMuted(String level) {
    return 'Layer level: $level (muted)';
  }

  @override
  String get timelineEditorNeedBlockSave =>
      'Add a block before saving a session.';

  @override
  String get timelineEditorNeedBlockPlay =>
      'Add a building block before playing.';

  @override
  String get timelineEditorNeedBlockExport =>
      'Add a building block before exporting.';

  @override
  String get timelineEditorVoiceRequired =>
      'Pick an audio file for each voice clip.';

  @override
  String timelineEditorBedPercent(String percent) {
    return 'Background bed: $percent%';
  }

  @override
  String timelineEditorVoicePercent(String percent) {
    return 'Voice clips: $percent%';
  }

  @override
  String timelineEditorFocusSweep(String level) {
    return 'Focus $level · Stereo sweep into next block';
  }

  @override
  String get trimEditorNameConflict =>
      'A file already has that name. Choose a new name.';

  @override
  String get personalFunctionLocalLoadError =>
      'Could not load local prompts or recordings. Your saved materials were not changed.';

  @override
  String get personalFunctionFunctionOpener => 'Function opener';

  @override
  String get personalFunctionFunctionBody => 'Function body';

  @override
  String get personalFunctionFunctionCloser => 'Function closer';

  @override
  String get personalFunctionDifferentRole =>
      'That file is already in the library with a different role.';

  @override
  String get personalFunctionImportError =>
      'This local audio could not be imported.';

  @override
  String personalFunctionImportLabeled(String label) {
    return 'Import $label';
  }

  @override
  String get personalFunctionTitle => 'Personal Function';

  @override
  String get personalFunctionCustom => 'Custom function';

  @override
  String get personalFunctionBackToCreate => 'Back to Create';

  @override
  String get personalFunctionBack => 'Back';

  @override
  String get personalFunctionRetry => 'Retry';

  @override
  String get personalFunctionTakeReady => 'Accepted take ready';

  @override
  String get personalFunctionTakeNeeded => 'Needs a take';

  @override
  String get personalFunctionSharedIntro =>
      'Record the shared speech once. Each function keeps its own opener, body and closer. Everything stays on this device.';

  @override
  String personalFunctionCustomBasedOn(String source) {
    return 'Custom based on $source. Use your own recordings and sound beds. This does not change the official recording.';
  }

  @override
  String get personalFunctionTemplate => 'Function template';

  @override
  String get personalFunctionName => 'Session name';

  @override
  String get personalFunctionFocus10Bed => 'Focus 10 bed';

  @override
  String get personalFunctionFocus11Bed => 'Focus 11 bed';

  @override
  String get personalFunctionEnding => 'Ending';

  @override
  String get personalFunctionSleepThenWake =>
      'Sleep reinforcement, then waking return';

  @override
  String get personalFunctionWakingNoSleep => 'Waking return without sleep';

  @override
  String get personalFunctionVerifyCloser =>
      'I checked that the function closer is suitable for sleep';

  @override
  String get personalFunctionCloserStillPlays =>
      'The closer still plays, but the waking return and C1 signal do not.';

  @override
  String get personalFunctionPremixed => 'Use a premixed preparation instead';

  @override
  String get personalFunctionPremixedHelp =>
      'Choose only a preparation excerpt that ends in Focus 10. Do not use a full session with a waking return. This replaces settling through the Focus 10 count, not the other shared narration.';

  @override
  String get personalFunctionPreparationExcerpt => 'Preparation excerpt';

  @override
  String get personalFunctionVerifyPremix =>
      'The excerpt ends in Focus 10 without a waking return';

  @override
  String get personalFunctionUsePrompts => 'Use recorded preparation prompts';

  @override
  String personalFunctionRequiredTakes(String ready, String total) {
    return '$ready of $total required takes ready';
  }

  @override
  String personalFunctionGuidedCount(String ready, String total) {
    return 'Function-specific guided practice ($ready/$total)';
  }

  @override
  String personalFunctionSharedCount(String ready, String total) {
    return 'Reusable shared speech ($ready/$total)';
  }

  @override
  String get personalFunctionReviewTimeline => 'Review in timeline';

  @override
  String get personalFunctionChooseFunction => 'Choose a function';

  @override
  String get personalFunctionSearch => 'Search functions';

  @override
  String get personalFunctionNoMatches => 'No matching functions';

  @override
  String get personalFunctionBackToFunction => 'Back to function setup';

  @override
  String get personalFunctionWordingHelp =>
      'Edit the wording before recording. Changes match only recordings accepted for these exact words.';

  @override
  String get personalFunctionWords => 'Words to read';

  @override
  String get personalFunctionRestoreWording => 'Restore OCF wording';

  @override
  String personalFunctionPriorWording(String wording) {
    return 'Load previously accepted wording: $wording';
  }

  @override
  String get personalFunctionUseWording => 'Use this wording';

  @override
  String get personalFunctionOpenRecorder => 'Open recorder';

  @override
  String get sharedVoiceSetupLoadError =>
      'Could not check your saved takes. Try again.';

  @override
  String get sharedVoiceSetupRecordError =>
      'Could not open the recorder. Your saved takes are unchanged.';

  @override
  String get sharedVoiceSetupDone => 'Done for now';

  @override
  String sharedVoiceSetupProgress(String ready, String total) {
    return '$ready of $total shared takes ready';
  }

  @override
  String get sharedVoiceSetupRetry => 'Try again';

  @override
  String sharedVoiceSetupRecordNext(String prompt) {
    return 'Record next: $prompt';
  }

  @override
  String get sharedVoiceSetupAllReady => 'All standard shared takes are ready.';

  @override
  String get sharedVoiceSetupHelp =>
      'Record these standard prompts once, then reuse them in Personal Functions. Do as many as you like and come back any time. Function-specific scripts stay in the builder.';

  @override
  String get sharedVoiceSetupShowPrompts => 'See individual shared prompts';

  @override
  String get recordingAffirmationsTitle => 'Record affirmations';

  @override
  String get recordingLocalPrivacy =>
      'Recordings stay on this device. Use headphones for auditioning.';

  @override
  String get recordingStopRecording => 'Stop recording';

  @override
  String get recordingRecord => 'Record';

  @override
  String get recordingStopAudition => 'Stop audition';

  @override
  String get recordingAudition => 'Audition recording';

  @override
  String get recordingSave => 'Save recording';

  @override
  String get recordingAccept => 'Accept this take';

  @override
  String get recordingRecordingMic => 'Recording microphone';

  @override
  String get recordingClipName => 'Clip name';

  @override
  String get recordingIsAffirmation => 'This clip is an affirmation';

  @override
  String get recordingAffirmationNote => 'Affirmation text or note (optional)';

  @override
  String get recordingResumeAudition => 'Resume audition';

  @override
  String get recordingPauseAudition => 'Pause audition';

  @override
  String get recordingAuditionProgress => 'Recording audition progress';

  @override
  String get recordingStarting => 'Starting';

  @override
  String recordingProgressTime(String elapsed, String duration) {
    return '$elapsed of $duration';
  }

  @override
  String get recordingStartingAudition => 'Starting audition…';

  @override
  String get recordingAuditionComplete =>
      'Audition complete. You can accept this take.';

  @override
  String get recordingAuditionRequired =>
      'Play the draft to the end to enable Accept this take.';

  @override
  String get recordingVoiceAdjustments => 'Optional voice adjustments';

  @override
  String get recordingAdjustedAudition => 'Audition adjusted audio';

  @override
  String get recordingOriginalAudio => 'Original audio';

  @override
  String get recordingReduceRumble => 'Reduce low rumble';

  @override
  String get recordingReduceRumbleHelp =>
      'Reduces low-frequency noise, not background voices.';

  @override
  String get recordingNormalizeTake => 'Even out take volume';

  @override
  String get recordingNormalizeTakeHelp =>
      'Adjusts the whole take without cutting pauses.';

  @override
  String get recordingReAudition =>
      'Audition again after a change. If you accept adjusted audio, the original is also kept in Library.';

  @override
  String get recordingDiscard => 'Discard this draft';

  @override
  String get recordingSmallerScript => 'Smaller script text';

  @override
  String get recordingLargerScript => 'Larger script text';

  @override
  String get affirmationTrackFinishFailed =>
      'Could not finish. Your recordings and saved sessions are unchanged.';

  @override
  String get affirmationTrackTitle => 'Recorded affirmation track';

  @override
  String get affirmationTrackBreadcrumb => 'Record a track';

  @override
  String get affirmationTrackInstructions =>
      'Record your own words or choose a voice clip you already recorded. A local background or binaural bed is optional.';

  @override
  String get affirmationTrackTrackName => 'Track name';

  @override
  String get affirmationTrackRecordVoice => 'Record your voice';

  @override
  String get affirmationTrackRecording => 'Affirmation recording';

  @override
  String get affirmationTrackVoiceLevel => 'Voice level';

  @override
  String get affirmationTrackBackground => 'Background bed';

  @override
  String get affirmationTrackNoBackground => 'No background';

  @override
  String get affirmationTrackImportBed => 'Import a sound bed';

  @override
  String get affirmationTrackBackgroundLevel => 'Background level';

  @override
  String get affirmationTrackRepeatExplanation =>
      'The bed repeats if needed and ends with the recording.';

  @override
  String get affirmationTrackPinWhenSaved =>
      'Pin this track to My Morning when saved';

  @override
  String get affirmationTrackPreview => 'Preview track';

  @override
  String get affirmationTrackSavedPinned =>
      'Track saved and pinned to My Morning.';

  @override
  String get affirmationTrackSavedLocal => 'Track saved on this device.';

  @override
  String get affirmationTrackSave => 'Save affirmation track';

  @override
  String get affirmationTrackWorking => 'Working on affirmation track';

  @override
  String get practiceReaderAdded => 'Affirmation added.';

  @override
  String get practiceReaderUpdated => 'Affirmation updated.';

  @override
  String get practiceReaderFavoriteError => 'Could not change the favorite.';

  @override
  String get practiceReaderDeleteConfirm => 'Delete this affirmation?';

  @override
  String get practiceReaderDeleteExplanation =>
      'This removes the personal line and its favorite mark on this device. Copies in backups are unchanged.';

  @override
  String get practiceReaderDelete => 'Delete affirmation';

  @override
  String get practiceReaderDeleted => 'Affirmation deleted.';

  @override
  String get practiceReaderDeleteError =>
      'Could not delete the affirmation. Check your saved items before retrying.';

  @override
  String get practiceReaderSavedOpenError =>
      'Could not open saved items. No changes were made.';

  @override
  String get practiceReaderCatalogOpenError =>
      'Could not open the offline public affirmation library.';

  @override
  String get practiceReaderLoading => 'Loading practice items';

  @override
  String get practiceReaderEditHelp =>
      'Edit personal lines or make a copy of a published line.';

  @override
  String get practiceReaderAdd => 'Add affirmation';

  @override
  String get practiceReaderRecordTrack => 'Record an affirmation track';

  @override
  String get practiceReaderSearch => 'Search affirmations';

  @override
  String get practiceReaderBrowse => 'Browse';

  @override
  String get practiceReaderPersonal => 'My affirmations';

  @override
  String get practiceReaderCategory => 'Category';

  @override
  String get practiceReaderAllCategories => 'All categories';

  @override
  String get practiceReaderSort => 'Sort by';

  @override
  String practiceReaderUnresolved(String count) {
    return '$count saved favorite(s) aren’t in this offline catalog. Their references are still saved.';
  }

  @override
  String get practiceReaderNoMatching => 'No matching affirmations.';

  @override
  String get practiceReaderNoFavorites => 'No favorites to show.';

  @override
  String get practiceReaderNoPersonal => 'No personal affirmations yet.';

  @override
  String get practiceReaderNone => 'No affirmations available.';

  @override
  String get practiceReaderPersonalOptions => 'Personal affirmation options';

  @override
  String get practiceReaderOptions => 'Affirmation options';

  @override
  String get practiceReaderEdit => 'Edit affirmation';

  @override
  String get practiceReaderMakeCopy => 'Make a personal copy';

  @override
  String get practiceReaderRemoveFavorite => 'Remove from favorites';

  @override
  String get practiceReaderAddFavorite => 'Add to favorites';

  @override
  String get practiceReaderRecordThis => 'Record this affirmation';

  @override
  String get practiceReaderUnavailableCue => 'Cue text unavailable';

  @override
  String get practiceReaderOcfFunction => 'OCF function';

  @override
  String get practiceReaderMorningIntro =>
      'Your morning cues in the order you saved them.';

  @override
  String get practiceReaderEditRoutine => 'Edit morning routine';

  @override
  String get practiceReaderNoRoutineReadOnly =>
      'No routine yet. Import a website backup with your My Morning routine.';

  @override
  String get practiceReaderNoRoutine =>
      'No routine yet. Edit to add a personal cue, or import a website backup.';

  @override
  String get practiceReaderMorningAffirmations => 'Morning affirmations';

  @override
  String get practiceReaderFavoriteHelp =>
      'Favorite a line in Affirmations to show it here.';

  @override
  String get practiceReaderChooseRoutineHelp =>
      'Use Edit morning routine to choose the lines you want here.';

  @override
  String get practiceReaderOpenAffirmations => 'Open Affirmations';

  @override
  String get practiceReaderDreaming => 'Am I dreaming?';

  @override
  String get practiceReaderDreamCheckSafety =>
      'Pause and notice what you actually observe. Try a check only when it is safe to stop and pay attention.';

  @override
  String get practiceReaderChooseCheck => 'Choose check and reminders';

  @override
  String get practiceReaderHabit => 'Build the habit';

  @override
  String get practiceReaderOtherChecks => 'Other checks to try';

  @override
  String get practiceReaderAffirmationRequired => 'Enter your affirmation.';

  @override
  String get practiceReaderAffirmationLength => 'Use 500 characters or fewer.';

  @override
  String get practiceReaderSaveError =>
      'Could not save. Your draft is still here.';

  @override
  String get practiceReaderNewAffirmation => 'New affirmation';

  @override
  String get practiceReaderPrivateWords =>
      'Your words stay on this device unless you export a backup.';

  @override
  String get practiceReaderYourAffirmation => 'Your affirmation';

  @override
  String get practiceReaderAffirmationCategory => 'Affirmation category';

  @override
  String get practiceReaderSaving => 'Saving…';

  @override
  String get practiceReaderSave => 'Save affirmation';

  @override
  String get morningEditorAddCue => 'Add personal cue';

  @override
  String get morningEditorEditPersonal => 'Edit personal cue';

  @override
  String get morningEditorCueText => 'Cue text';

  @override
  String get morningEditorKeepCue => 'Keep cue';

  @override
  String get morningEditorSaveError =>
      'Could not save. Your changes are still here.';

  @override
  String get morningEditorChooseGuide => 'Choose a guide cue';

  @override
  String get morningEditorSave => 'Save routine';

  @override
  String get morningEditorReorderHelp =>
      'Reorder or remove any cue. Official wording stays unchanged; personal cues can be edited. Nothing changes until you save.';

  @override
  String morningEditorCueOptions(String cue) {
    return 'Options for $cue';
  }

  @override
  String get morningEditorEditCue => 'Edit cue';

  @override
  String get morningEditorRemove => 'Remove from routine';

  @override
  String get morningEditorAffirmationHelp =>
      'Choose and order the lines you want to read here. Removing a line from My Morning keeps it in Affirmations.';

  @override
  String get morningEditorAddAffirmations => 'Add affirmations';

  @override
  String get morningEditorUnavailable => 'Unavailable affirmation';

  @override
  String morningEditorAffirmationOptions(String wording) {
    return 'Options for $wording';
  }

  @override
  String morningEditorMoveUp(String wording) {
    return 'Move up: $wording';
  }

  @override
  String morningEditorMoveDown(String wording) {
    return 'Move down: $wording';
  }

  @override
  String get morningEditorChooseAffirmations => 'Choose affirmations';

  @override
  String get morningEditorNoMatching => 'No more matching affirmations to add.';

  @override
  String morningEditorAddSelected(String count) {
    return 'Add selected ($count)';
  }

  @override
  String get morningPlaybackActionFailed =>
      'Could not complete that action. Check your saved sessions.';

  @override
  String get morningPlaybackNoAdditional =>
      'No additional saved sessions. Save a custom mix, timeline, or recorded affirmation track first.';

  @override
  String get morningPlaybackAdded => 'Session added to My Morning.';

  @override
  String morningPlaybackRemove(String title) {
    return 'Remove $title from My Morning';
  }

  @override
  String get morningPlaybackPlay => 'Play session';

  @override
  String get morningPlaybackRemoved =>
      'Shortcut removed. The saved session is still in your library.';

  @override
  String get morningPlaybackHeading => 'Pinned sessions';

  @override
  String get morningPlaybackGuidance =>
      'Start any saved session you added here. Nothing plays automatically.';

  @override
  String get morningPlaybackEmpty => 'No sessions pinned yet.';

  @override
  String get morningPlaybackAdd => 'Add a saved session';

  @override
  String get morningPlaybackPinPicker => 'Pin a saved session';

  @override
  String get morningPlaybackSearch => 'Search saved sessions';

  @override
  String get morningPlaybackNoMatches => 'No matches.';

  @override
  String get morningPlaybackNarrow => 'Search to narrow the results.';

  @override
  String get sessionPortabilityImportCanceled => 'Import cancelled.';

  @override
  String sessionPortabilityIncludedCount(String included) {
    return '$included verified audio file(s) in this session.';
  }

  @override
  String sessionPortabilityBlockCount(String blockCount) {
    return '$blockCount ordered timeline blocks';
  }

  @override
  String get sessionPortabilityMissingSources =>
      'Missing sources. Add matching files in Library to relink them:';

  @override
  String get sessionPortabilityOpenWithoutPlay =>
      'This will open the session without starting playback.';

  @override
  String get sessionPortabilityImport => 'Import session';

  @override
  String get sessionPortabilityImportFailed =>
      'Could not import this session. Nothing in your library was replaced.';

  @override
  String get sessionPortabilityHeading => 'Sessions and portability';

  @override
  String get sessionPortabilityMixRecipe =>
      'A recipe stores your mix settings. A session ZIP carries the cover and only the audio you choose below.';

  @override
  String get sessionPortabilityTimelineRecipe =>
      'A recipe stores the play order. Include all audio below to play the ZIP offline without the original files.';

  @override
  String get sessionPortabilityChosenCover => 'Selected session cover';

  @override
  String get sessionPortabilityGeneratedCover =>
      'Cover: generated from this session';

  @override
  String get sessionPortabilityChooseCover => 'Choose cover image';

  @override
  String get sessionPortabilityWillGenerate =>
      'This session will use a generated cover.';

  @override
  String get sessionPortabilityUseGenerated => 'Use generated cover';

  @override
  String get sessionPortabilityApply => 'Apply to current session';

  @override
  String get sessionPortabilityIncludeAudio => 'Include this audio in ZIP';

  @override
  String get sessionPortabilityCompact => 'Prefer a smaller session ZIP';

  @override
  String get sessionPortabilityCompactHelp =>
      'Copy only used bed ranges when it preserves playback and saves space. Voice clips and beds that need a full loop stay intact. Leave off to include the full files.';

  @override
  String get sessionPortabilityCompactUnavailable =>
      'Include all session audio to use this option.';

  @override
  String get sessionPortabilityExportJson => 'Export recipe JSON';

  @override
  String get sessionPortabilityExportZip => 'Export session ZIP';

  @override
  String get sessionPortabilityExportFlac => 'Export combined audio (FLAC)';

  @override
  String get sessionPortabilityFlacVsZip =>
      'One audio file with the session cover. Use a ZIP to keep the session editable.';

  @override
  String get sessionPortabilityCancelling => 'Cancelling audio export…';

  @override
  String get sessionPortabilityCancelAudio => 'Cancel audio export';

  @override
  String get sessionPortabilityOpenRecipe => 'Open recipe JSON or session ZIP';

  @override
  String get sessionPortabilityWorkingFile => 'Working on session file';

  @override
  String get sessionPortabilityRenderingAudio => 'Rendering combined audio';

  @override
  String get playerResume => 'Resume';

  @override
  String get playerPause => 'Pause';

  @override
  String get playerOpen => 'Open Now Playing';

  @override
  String playerOpenTitled(String title) {
    return 'Open Now Playing: $title';
  }

  @override
  String playerRemaining(String clock) {
    return '$clock remaining';
  }

  @override
  String playerCover(String title) {
    return 'Cover artwork for $title';
  }

  @override
  String playerElapsed(String clock) {
    return 'Elapsed: $clock';
  }

  @override
  String playerSleepTimer(String time) {
    return 'Sleep timer: $time';
  }

  @override
  String get playerVolume => 'OCF volume';

  @override
  String playerVolumeMuted(String name) {
    return '$name: Muted (0%)';
  }

  @override
  String playerVolumeActive(String name, String volume) {
    return '$name: $volume';
  }

  @override
  String get playerVolumeHelp =>
      'Changes OCF audio only. Use your device controls for system volume.';

  @override
  String get playerStartNew => 'Stop and set up a new session';

  @override
  String get playerSessionDetails => 'Session details';

  @override
  String get playerSleepHelp =>
      'Counts down only while playback runs. Pausing also pauses the timer.';

  @override
  String get playerPosition => 'Playback position';

  @override
  String playerPositionOf(String position, String duration) {
    return '$position of $duration';
  }

  @override
  String playerElapsedSpoken(String time) {
    return 'Elapsed time: $time';
  }

  @override
  String playerTotalSpoken(String time) {
    return 'Total duration: $time';
  }

  @override
  String get playerSeeking => 'Seeking…';

  @override
  String playerHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String playerMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String playerSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int percent) {
    return '$percent percent';
  }

  @override
  String get smartSettingsLoading => 'Loading available Smart Play options…';

  @override
  String get smartSettingsEmpty =>
      'No published Smart Play edits for this session.';

  @override
  String get smartSettingsUnverified =>
      'Could not verify Smart Play options. If using an offline edition, check its download. Original playback is unchanged.';

  @override
  String get smartSettingsCheckingAudio => 'Checking selected audio…';

  @override
  String get smartSettingsCanceled => 'Cancelled. Original audio is unchanged.';

  @override
  String get smartSettingsFailed =>
      'Could not prepare Smart Play. Original audio is unchanged.';

  @override
  String get smartSettingsStopCurrent =>
      'Stop the current session to start another.';

  @override
  String get smartSettingsNavigationRoot => 'Official OCF audio';

  @override
  String get smartSettingsHow =>
      'Choose only the sections you want to change. Smart Play combines the original and shared clips on this device. The first play downloads the required audio.';

  @override
  String get smartSettingsImportOriginal =>
      'The website selection uses the original recording. Go back to play it.';

  @override
  String get smartSettingsImportReview =>
      'Website choices loaded for review. Play to use them.';

  @override
  String get smartSettingsImportSession =>
      'Use imported choices for this session';

  @override
  String get smartSettingsImportDefault => 'Use imported website default';

  @override
  String get smartSettingsRemember => 'Remember these choices for this session';

  @override
  String get smartSettingsPlay => 'Play with these choices';

  @override
  String get smartSettingsNeedChange =>
      'To use Smart Play, change at least one section. For the original recording, go back.';

  @override
  String get smartSettingsPreparing => 'Preparing Smart Play';

  @override
  String get smartSettingsRetry => 'Retry loading Smart Play options';

  @override
  String smartSettingsTitle(String title) {
    return 'Smart Play: $title';
  }

  @override
  String smartSettingsOriginal(String option) {
    return 'Original ($option)';
  }

  @override
  String get smartSettingsVerifyOriginal => 'Verifying original audio…';

  @override
  String smartSettingsVerifyClip(String clip) {
    return 'Verifying $clip…';
  }

  @override
  String get smartSettingsCombine => 'Putting your selected sections together…';

  @override
  String get officialFocusBedChoose => 'Choose an official Focus bed';

  @override
  String get officialFocusBedCancelled => 'Download canceled. You can retry.';

  @override
  String get officialFocusBedDownloadFailed =>
      'Could not download the Focus bed. Check your connection and free space, then retry.';

  @override
  String get officialFocusBedHeading => 'Official Focus beds';

  @override
  String get officialFocusBedDescription =>
      'Narration-free stereo backgrounds. A bed can loop for longer sessions. Your download is saved in Library and works offline. You can also import your own audio.';

  @override
  String get officialFocusBedDownloading => 'Downloading Focus bed';

  @override
  String get officialFocusBedVerifying => 'Verifying and saving…';

  @override
  String get officialFocusBedCancelDownload => 'Cancel download';

  @override
  String officialFocusBedChooseLevel(String level) {
    return 'Choose the official Focus $level bed';
  }

  @override
  String officialFocusBedSizeAndDuration(String minutes, String megabytes) {
    return '$minutes min · $megabytes MB';
  }

  @override
  String get officialFocusBedRoleConflict =>
      'The same file already has a different role in Library.';

  @override
  String get officialFocusBedCopyChanged =>
      'The Library copy changed. Remove it from Library before downloading again.';

  @override
  String get officialFocusBedDurationUnverified =>
      'This device could not verify the Focus bed duration.';

  @override
  String get officialFocusBedEntryMismatch =>
      'The installed bed does not match the official entry.';

  @override
  String get welcomeTourTitle => 'Quick tour';

  @override
  String welcomeTourHeading(String appName) {
    return 'Welcome to $appName';
  }

  @override
  String get welcomeTourIntro =>
      'Start with an official recording or make a session of your own. There’s no account to create.';

  @override
  String welcomeTourPlay(String playAction, String keepAction) {
    return 'Browse official recordings and choose $playAction. Use $keepAction only if you want to save a copy for later.';
  }

  @override
  String get welcomeTourLibrary =>
      'Add WAV, FLAC or MP3 files from your device. Your imported audio and recordings stay on this device.';

  @override
  String get welcomeTourCreate =>
      'Build a timeline from reusable blocks, or try a Personal Function template. Record shared parts once and reuse them.';

  @override
  String welcomeTourSettings(String system, String light, String dark) {
    return 'Choose $system, $light or $dark. Manage the audio cache or set where session exports go.';
  }

  @override
  String get welcomeTourDone => 'Done';

  @override
  String get welcomeTourPlayAction => 'Play latest';

  @override
  String get practiceSettingsReadFailed =>
      'Could not read local practice settings.';

  @override
  String get practiceSettingsWriteFailed =>
      'Could not change local practice settings.';

  @override
  String get practiceClearCountTitle => 'Clear completed listen counts?';

  @override
  String get practiceClearCountBody =>
      'This removes listen counts from this device. Learned marks, favorites, audio and exported backups stay as they are.';

  @override
  String get practiceClearCounts => 'Clear counts';

  @override
  String get practiceHistoryTitle => 'Practice history';

  @override
  String get practiceHistoryCountToggle => 'Count completed listens';

  @override
  String get practiceHistoryCountHelp =>
      'Counts are optional and stay on this device unless you export a backup. Finish an original official recording to count one listen for that edition. Smart Play, stopping early and skipping unheard audio do not count. This does not change your Learned marks.';

  @override
  String get practiceHistoryClearAction => 'Clear completed listen counts';

  @override
  String get morningCueOriginalHumanPlus => 'Original Human Plus';

  @override
  String get morningCueSearch => 'Search cues';

  @override
  String get morningCueLoadFailed =>
      'Could not open the cue catalog. Existing cues were not changed.';

  @override
  String get morningCueLoading => 'Loading guide cues';

  @override
  String get morningCueEmpty => 'No matching cues.';

  @override
  String get morningCueAlreadyAdded => 'Already added';

  @override
  String morningAffirmationPosition(int position) {
    return '$position. Affirmation';
  }

  @override
  String get morningSavedUnavailable => 'Unavailable saved session';

  @override
  String get morningSavedUnavailableHelp =>
      'Restore the saved session or remove it from My Morning.';

  @override
  String get morningSavedRestoreAudioBeforePlay =>
      'Restore the missing audio to play this session.';

  @override
  String get morningSavedCustomTimeline => 'Custom timeline';

  @override
  String createTimelineVoiceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count voice clips',
    );
    return '$_temp0';
  }

  @override
  String get createTimelineUnspecified => 'Unspecified';

  @override
  String get createClipFileType => 'WAV audio';

  @override
  String createClipPositionSeconds(String position) {
    return '$position seconds';
  }

  @override
  String get recorderMicrophoneDenied =>
      'Microphone permission was not granted. Playback is still available.';

  @override
  String get recorderStartFailed =>
      'Could not start recording. Check the microphone and free space.';

  @override
  String get recorderFinishFailed =>
      'Recording did not finish cleanly. Your draft was kept.';

  @override
  String get recorderDraftPlaybackFailed =>
      'This draft did not play successfully.';

  @override
  String get recorderAdjustedCopyFailed =>
      'Could not prepare the adjusted copy. Your original is unchanged.';

  @override
  String get recorderPlaybackFailed => 'Could not play this recording.';

  @override
  String get recorderAuditionControlFailed =>
      'Could not pause or resume this audition.';

  @override
  String get recorderNameRequired => 'Give this recording a name first.';

  @override
  String get recorderNoSignal =>
      'No microphone signal was captured. Check microphone access and try again. Your previous take is unchanged.';

  @override
  String get recorderSaveFailed =>
      'Could not save this recording. Check the free space. The local draft was kept.';

  @override
  String get recorderFinishBeforeLeaving =>
      'Stop, then save or discard your draft before leaving.';

  @override
  String get recorderSpokenClip => 'Spoken clip';

  @override
  String get recorderAdjustedPreview => 'Adjusted recording preview';

  @override
  String get recorderPreview => 'Recording preview';

  @override
  String get backupPrivateStorageUnavailable =>
      'Private backup storage is unavailable.';

  @override
  String get backupChooseOcfFile => 'Choose an OCF app backup (.ocfbackup).';

  @override
  String get backupPriorReviewPending =>
      'Review or discard the previous backup first.';

  @override
  String get backupPreparationInterrupted =>
      'Backup preparation was interrupted. Open the original backup to try again. No changes were restored.';

  @override
  String get backupPreparationFailed =>
      'Could not check that backup. Check available storage and try again.';
}
