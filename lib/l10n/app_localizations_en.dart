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
}
