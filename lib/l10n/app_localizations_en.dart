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
      'Browse official recordings, open Favorites, or start Quick Play with your own audio.';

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
  String get addAudio => 'Add WAV, FLAC, MP3 or M4A';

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
      'Build a mix, timeline, editable Focus journey or custom OCF function. Open saved sessions or record your own audio.';

  @override
  String get customMix => 'Custom mix';

  @override
  String get buildMix => 'Build a custom mix';

  @override
  String get buildTimeline => 'Build a session timeline';

  @override
  String get playLocal => 'Play local audio or background sound';

  @override
  String get buildPersonalFunction => 'Build a Personal Function';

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
      'Local audio, stereo noise, rain and ocean surf. No account or connection required.';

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
  String get regularLanguageHelp =>
      'Spanish, Brazilian Portuguese, French and Simplified Chinese include provisional translated text and cues for personal practice. Official recordings remain in their original language. In Android builds with localized notifications, built-in playback and reminder messages follow the app language, with English fallback. Your own text stays unchanged. When using Spanish, Brazilian Portuguese, French or Simplified Chinese, you can report a translation problem from the Function Guide index, a translated guide or script, or Listening help. Nothing is sent automatically.';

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
  String get browseEditionDownload => 'Offline editions';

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
  String get offlineEditionAndroidIntro =>
      'You can switch apps while this edition downloads. If Android stops the app or you lose your connection, reopen OCF and resume with the same edition and format. Verified recordings play without internet.';

  @override
  String get offlineEditionBackgroundUnavailable =>
      'Android could not keep the download running. Reopen OCF and resume; downloaded data is kept.';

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
  String get offlineEditionIncludeFocusBeds =>
      'Include Focus beds for offline customization';

  @override
  String get offlineEditionFocusBedsHelp =>
      'Download the shared narration-free Focus beds once. You can reuse them in custom sessions across editions. Turn this off for a smaller, playback-only download.';

  @override
  String offlineEditionFocusBedsSize(String size) {
    return 'Focus beds · $size (shared across editions)';
  }

  @override
  String offlineEditionFocusBedsRemaining(String size) {
    return '$size of Focus beds still needed.';
  }

  @override
  String get offlineEditionFocusBedsReady =>
      'Focus beds are ready for offline customization.';

  @override
  String get offlineEditionAddFocusBeds => 'Add Focus beds';

  @override
  String offlineEditionFocusBedProgress(String level) {
    return 'Saving the Focus $level bed for offline use';
  }

  @override
  String get offlineEditionAddTranscripts => 'Add available transcripts';

  @override
  String get offlineEditionTranscriptsProgress =>
      'Saving transcripts for offline use';

  @override
  String get offlineEditionTranscriptsReady =>
      'Transcripts are available offline.';

  @override
  String get offlineEditionOriginalsReady =>
      'Original recordings already downloaded.';

  @override
  String get offlineEditionAddSmart => 'Add Smart Play';

  @override
  String get offlineEditionIncludeSmart => 'Include Smart Play';

  @override
  String get offlineEditionSmartDownloadHelp =>
      'Adds offline playback choices in OCF only.';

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
      'This removes all in-app downloads for this edition, including both recording formats and any Smart Play files and transcripts. Individual Keep offline recordings and exported folders are unchanged. Your custom sessions, templates, voice recordings, other editions, and shared Focus beds stay on this device.';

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
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Checking recording $currentString of $totalString';
  }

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
  String officialStatusCopyProgress(int count, int total) {
    return 'Copying recordings: $count of $total verified';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Copied $countString recordings to $folder.';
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
  String get affirmationRecorderScript => 'Reading script (optional)';

  @override
  String get affirmationRecorderNoScript => 'No script';

  @override
  String get affirmationRecorderMorning => 'My Morning affirmations';

  @override
  String get affirmationRecorderCustom => 'Custom text';

  @override
  String get affirmationRecorderEnterScript => 'Text to read while recording';

  @override
  String get affirmationRecorderEmptyMorning =>
      'No affirmations are available in My Morning. Add some, choose custom text, or select No script.';

  @override
  String get savedSessionsTitle => 'Saved sessions';

  @override
  String get savedSessionsConfirmation =>
      'Session saved in Create → Saved sessions.';

  @override
  String get savedSessionsEmpty => 'No named sessions saved yet.';

  @override
  String get savedSessionsRetry => 'Could not load saved sessions. Retry';

  @override
  String get savedSessionsPlayError => 'Could not play this saved session.';

  @override
  String get savedSessionsTimeline => 'Custom timeline';

  @override
  String get savedSessionsMix => 'Custom mix';

  @override
  String get detailMoreRecordingDetails => 'More recording details';

  @override
  String get detailQuickUse => 'How to use the cue';

  @override
  String detailRecommendedFirst(String title) {
    return 'Recommended first: $title';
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
      'Choose a compatible WAV, MP3, FLAC, M4A or OGG clip up to 8 seconds. Your previous tone was not changed.';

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

  @override
  String get backupFileType => 'OCF app backup';

  @override
  String get backupPrivateStorage => 'Private backup storage is unavailable.';

  @override
  String get backupOperationCancelled => 'Backup operation cancelled.';

  @override
  String get backupLocalBusy =>
      'Local data is busy. Finish the other change and try again.';

  @override
  String get backupPickerFailed => 'The document picker could not finish.';

  @override
  String get backupSaveUnverified =>
      'The saved backup could not be verified. Do not use it to migrate.';

  @override
  String get backupOperationFailed =>
      'Could not complete the backup operation. Check available storage and try again.';

  @override
  String get maintenanceBackupInvalid =>
      'Could not verify this backup. Check the file and review it again.';

  @override
  String get backupExportCopying => 'Copying data for the backup';

  @override
  String get backupExportBuilding => 'Building the backup file';

  @override
  String get backupExportVerifying => 'Verifying the backup file';

  @override
  String get backupExportReviewing => 'Checking recordings and sessions';

  @override
  String get backupPreparing => 'Preparing and verifying your backup';

  @override
  String get backupSaving => 'Saving and verifying your backup';

  @override
  String get backupSaveCancelled =>
      'Save cancelled. You can choose another location.';

  @override
  String backupSaved(String name) {
    return 'Saved and verified $name.';
  }

  @override
  String get backupOpening => 'Opening backup';

  @override
  String get backupOpenCancelled => 'Open cancelled.';

  @override
  String get backupChooseFileType => 'Choose an OCF app backup (.ocfbackup).';

  @override
  String get backupRestoring => 'Restoring reviewed data';

  @override
  String get backupStopPlayback =>
      'Stop playback before restoring an app backup.';

  @override
  String get backupReopenAfterRestore =>
      'Backup restored. Reopen OCF to refresh the restored data.';

  @override
  String backupRestoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'files',
      one: 'file',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'takes',
      one: 'take',
    );
    return '$count reusable voice $_temp0';
  }

  @override
  String backupRestoredRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'records',
      one: 'record',
    );
    return '$count library $_temp0';
  }

  @override
  String get backupRestoredNoAdditions =>
      'Restore finished. No new items were added.';

  @override
  String backupRestoredAdditions(String items) {
    return 'Restore finished. Added $items.';
  }

  @override
  String get backupOpeningSavedReview => 'Opening saved backup review';

  @override
  String get backupChecking => 'Checking backup';

  @override
  String get backupReviewingLocalChanges => 'Reviewing local changes';

  @override
  String get backupPreparingSelected => 'Preparing selected items';

  @override
  String get backupCheckingChanges => 'Checking backup and reviewing changes';

  @override
  String get backupCareNote =>
      'Keep a backup outside the app before uninstalling or switching between the preview and store versions. The backup can contain personal voice clips, sessions, settings, and practice data. It does not include downloaded official audio.';

  @override
  String get backupExportSection => 'Back up';

  @override
  String get backupRestoreSection => 'Restore from a backup';

  @override
  String get backupAllPortable => 'All portable data';

  @override
  String get backupFullScope =>
      'Selecting everything also includes your working mix, timeline, and imported audio.';

  @override
  String backupSelectedCategories(String categories) {
    return 'Selected categories: $categories.';
  }

  @override
  String get backupSettingsScope =>
      'Includes saved appearance, Smart Play, and supported website preferences. App language, visualizer preferences, and Android system settings are not included.';

  @override
  String backupSettingsSavedScope(String settings) {
    return 'Settings included: $settings.';
  }

  @override
  String get backupPortableAppearance => 'Appearance';

  @override
  String get backupPortableSmartPlay => 'Smart Play';

  @override
  String get backupPortableWebsite => 'Compatible website preferences';

  @override
  String get backupPortableWelcome => 'Welcome prompt';

  @override
  String get backupSettingsEmpty =>
      'No saved appearance or Smart Play preferences were found to include.';

  @override
  String get backupSettingsNotSelected =>
      'Appearance and Smart Play settings were not selected.';

  @override
  String get backupRestoreFullScope =>
      'When available, restore My Morning pins, the working mix and timeline along with the rest of the backup.';

  @override
  String get atReuseVoice =>
      'Use a voice recording already in your Library, import a file, or record a new one.';

  @override
  String get atImportVoice => 'Import a voice recording';

  @override
  String get backupPrepare => 'Prepare an app backup';

  @override
  String get backupSelectExport => 'Choose what to back up';

  @override
  String get backupOpen => 'Open an app backup';

  @override
  String get backupSelectRestore => 'Choose what to restore';

  @override
  String get backupNotifyReview =>
      'Notify when the next backup can be reviewed';

  @override
  String get backupNotifyReviewHelp =>
      'Optional. The alert contains no backup details. If Android stops the app before preparation finishes, reopen the backup to retry.';

  @override
  String get backupRecheck => 'Recheck saved backup';

  @override
  String get backupDiscardingSavedReview => 'Discarding saved backup review';

  @override
  String get backupDiscardSavedReview => 'Discard saved backup review';

  @override
  String get backupCancelPreparation => 'Cancel preparation';

  @override
  String backupReadyToSave(int sessions, int takes) {
    return 'Ready to save: $sessions sessions and $takes reusable voice takes.';
  }

  @override
  String backupIncludedCategories(String categories) {
    return 'Included categories: $categories.';
  }

  @override
  String get backupSessionsAudio =>
      'The backup may include recordings used by these sessions.';

  @override
  String backupMediaNotIncluded(int count) {
    return '$count media references could not be included.';
  }

  @override
  String get backupSaveAs => 'Save backup as…';

  @override
  String backupReviewName(String name) {
    return 'Review: $name';
  }

  @override
  String get backupConflictHelp =>
      'Existing conflicting files and recordings will be kept. Only reviewed additions and compatible records are restored.';

  @override
  String backupReviewCounts(int sessions, int takes) {
    return '$sessions sessions in the backup · $takes new reusable voice takes';
  }

  @override
  String backupReviewConflicts(int groups, int takes) {
    return '$groups conflicting file groups and $takes conflicting takes kept as-is';
  }

  @override
  String backupReviewMediaNeeded(int count) {
    return '$count media references still need their source files.';
  }

  @override
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts) {
    return 'Library records: $added new, $duplicates already present, $conflicts conflicting.';
  }

  @override
  String get backupRestoreReviewed => 'Restore reviewed data';

  @override
  String get backupClosingReview => 'Closing backup review';

  @override
  String get backupDiscardReview => 'Discard backup review';

  @override
  String get backupCategoryVoice => 'Reusable voice takes';

  @override
  String get backupCategoryAffirmations => 'Affirmations and favorites';

  @override
  String get backupCategoryLearned => 'Learned progress';

  @override
  String get backupCategorySessions => 'Saved sessions and their audio';

  @override
  String get backupCategorySettings => 'Appearance and Smart Play settings';

  @override
  String get backupExportSelectionHelp =>
      'Only selected items go in this backup. Saved sessions include the recordings they use when available, even if reusable voice takes are unchecked.';

  @override
  String get backupRestoreSelectionHelp =>
      'We’ll check the backup first. Existing items are kept. Nothing is restored until you confirm.';

  @override
  String get backupPrepareSelected => 'Prepare selected backup';

  @override
  String get backupChooseFile => 'Choose backup file';

  @override
  String get backupInterruptedTitle => 'Interrupted backup restore';

  @override
  String get backupInterruptedHelp =>
      'OCF could not safely finish recovering an interrupted restore, so it did not open your library.';

  @override
  String get backupInterruptedPreserve =>
      'Do not uninstall OCF, clear app data, or delete the backup. If your app data is on a disconnected drive, reconnect it and reopen OCF. If this persists, keep the data folder and external backup as they are.';

  @override
  String get storageActionFailed => 'Could not finish the storage action.';

  @override
  String get storageChecking => 'Checking…';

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
  String get storageRemoveOfflineConfirm => 'Remove offline recordings?';

  @override
  String get storageRemoveOfflineHelp =>
      'Individually pinned recordings will be removed. Whole editions, exported copies, your own audio, sessions and settings will stay.';

  @override
  String get storageRemoveDownloads => 'Remove downloads';

  @override
  String storageFreed(String size) {
    return 'Freed $size.';
  }

  @override
  String storageFreedWithSkipped(String size, int skipped) {
    return 'Freed $size. $skipped files could not be removed.';
  }

  @override
  String get storageCopyDataConfirm => 'Copy app data to another folder?';

  @override
  String get storageCopyDataHelp =>
      'OCF will use the new folder after you quit and reopen the app. Your existing data stays where it is as a backup. The copy needs room for all your app data, including offline recordings.';

  @override
  String get storageChooseParent => 'Choose parent folder';

  @override
  String get storageTitle => 'Local storage';

  @override
  String get storageTemporaryOfficial => 'Temporary official audio';

  @override
  String get storageTemporaryHelp =>
      'Clears temporary plays and reusable Smart Play audio. Keeps the catalog list, offline downloads, your recordings, sessions and settings.';

  @override
  String get storagePausedFocus => 'Paused audio downloads';

  @override
  String get storageDiscardPausedFocus => 'Discard paused audio downloads';

  @override
  String get storageDiscardPausedFocusHelp =>
      'Discards only unfinished individual recording, Focus bed, and Smart Play audio downloads. The next download starts over. Finished downloads and personal recordings are kept.';

  @override
  String get storageClearTemporary => 'Clear temporary audio';

  @override
  String get storageIndividuallyOffline => 'Individually kept offline';

  @override
  String storageEditionHelp(String tab, String catalog, String download) {
    return 'To remove or copy a whole edition, go to $tab → $catalog → $download.';
  }

  @override
  String get storageOfflineHelp =>
      'Official recordings you explicitly kept on this device.';

  @override
  String get storageRemoveOffline => 'Remove offline downloads';

  @override
  String get storageRefreshSizes => 'Refresh storage sizes';

  @override
  String get storageExportFolder => 'Session export folder';

  @override
  String get storageExportUnavailable =>
      'This folder is unavailable. Save As will use another location.';

  @override
  String get storageExportHelp =>
      'The suggested folder for session ZIP and JSON exports. You can still choose a different folder when saving. Existing files and app data do not move.';

  @override
  String get storageAppleExportHelp =>
      'On Apple devices, choose the destination in the system Files or Save dialog for each export. Your existing files and private app data do not move.';

  @override
  String get storageChooseExport => 'Choose export folder';

  @override
  String get storageResetExport => 'Reset export folder';

  @override
  String get storageDataFolder => 'App data folder';

  @override
  String get storagePreviousFolder => 'Previous folder, kept as a backup:';

  @override
  String get storagePendingFolder =>
      'Quit and reopen OCF to copy app data and switch to:';

  @override
  String get storageCancelFolderChange => 'Cancel folder change';

  @override
  String get storageChooseDataFolder => 'Choose app data folder';

  @override
  String get storageAndroidPrivateHelp =>
      'Android keeps the app’s recordings, settings and sessions in its private app storage. Export sessions you want to move elsewhere.';

  @override
  String get storageCheckingSemantics => 'Checking local storage';

  @override
  String get storageAndroidPicker => 'Android file picker';

  @override
  String get storageSystemPicker => 'System file picker';

  @override
  String get storageStopPlaybackTransfer =>
      'Stop playback and wait for any transfers to finish.';

  @override
  String get storageStopPlaybackBeforeClear =>
      'Stop playback before clearing audio.';

  @override
  String get storagePlaybackStarted => 'Playback started; cleanup stopped.';

  @override
  String get storageTargetUnavailable => 'The selected folder is unavailable.';

  @override
  String get storageChooseOutsideCurrent =>
      'Choose a folder outside the current app data folder.';

  @override
  String get storageCancelPendingTarget =>
      'Cancel the pending change before choosing another folder.';

  @override
  String get personalDraftTitle => 'Personal Function script preview';

  @override
  String get personalDraftNotBundled =>
      'No Personal Function script preview is bundled for this language.';

  @override
  String get personalDraftInvalid =>
      'The local script preview could not be verified.';

  @override
  String get personalDraftFunctionUnavailable =>
      'This function has no script preview in the selected language.';

  @override
  String personalDraftGated(String reference) {
    return 'This script preview is unavailable. Referenced spoken cue $reference has not cleared the Core source checks for this language.';
  }

  @override
  String get personalDraftReadFailed =>
      'Could not read local scripts or saved takes. No data was changed.';

  @override
  String get personalDraftReadOnly =>
      'Provisional text only. Recording and playback are not available in this preview.';

  @override
  String personalDraftSavedTake(String section) {
    return '$section · Saved take';
  }

  @override
  String get libraryAudioKind => 'What kind of audio is this?';

  @override
  String get libraryRoleAmbience => 'Ambience';

  @override
  String get libraryRoleNarration => 'Narration';

  @override
  String get libraryRoleAffirmation => 'Affirmation';

  @override
  String get libraryRoleSignalBed => 'Signal bed';

  @override
  String get libraryRoleComplete => 'Complete recording';

  @override
  String get libraryImportFailed =>
      'Could not import audio. Check the file and available storage, then try again.';

  @override
  String get libraryRenamed => 'Recording renamed.';

  @override
  String get libraryRenameFailed => 'Could not rename this recording.';

  @override
  String get libraryDeleteConfirmation => 'Delete this recording?';

  @override
  String libraryDeleteWarning(String title) {
    return '“$title” will be removed from this device’s OCF Library. Original files and exported copies won’t be changed.';
  }

  @override
  String get libraryRemoveTitle => 'Delete recording';

  @override
  String get libraryDeleted => 'Recording deleted.';

  @override
  String get libraryRemoveFailed =>
      'Could not remove the recording. Reopen Library and try again.';

  @override
  String get libraryReferencedSessionStale =>
      'This saved session is no longer editable.';

  @override
  String get libraryOpenSessionFailed => 'Could not open the saved session.';

  @override
  String get libraryReadAudioFailed => 'Could not read this audio file.';

  @override
  String get libraryOpenAudioFailed => 'Could not open this audio file.';

  @override
  String get libraryOpenAudioRetry =>
      'Could not open this audio file. Check the format and available space.';

  @override
  String get libraryStarterFailed => 'Could not load the starter sound.';

  @override
  String get libraryExcerptBadge => 'Excerpt';

  @override
  String libraryRecordingOptions(String title) {
    return 'Options for $title';
  }

  @override
  String get libraryRenameMenu => 'Rename…';

  @override
  String get libraryTrimMenu => 'Trim a copy…';

  @override
  String get libraryDeleteMenu => 'Delete recording…';

  @override
  String get libraryRenameTitle => 'Rename recording';

  @override
  String get libraryRecordingName => 'Recording name';

  @override
  String get libraryRenameAction => 'Rename';

  @override
  String get libraryAudioInUse => 'Audio is still in use';

  @override
  String libraryAudioInUseHelp(String title) {
    return '“$title” was not deleted. Remove or replace it in the items below where editing is available.';
  }

  @override
  String get libraryEditReference => 'Edit';

  @override
  String get libraryProtectedImport => 'Protected imported session';

  @override
  String get libraryNotEditableHere => 'Cannot be edited here';

  @override
  String get libraryEditBlock => 'Edit block';

  @override
  String get libraryDone => 'Done';

  @override
  String libraryTimelineReference(String title, int number, String block) {
    return 'Working timeline “$title” · Block $number: “$block”';
  }

  @override
  String libraryPresetReference(int number, String block) {
    return 'Saved building block $number: “$block”';
  }

  @override
  String get libraryUseAcceptedTake => 'an accepted template take';

  @override
  String get libraryUseSavedMix => 'the saved mix';

  @override
  String get libraryUseOpenMix => 'the open mix';

  @override
  String get libraryNameLimit => 'Enter a recording name up to 120 characters.';

  @override
  String get libraryImportedRenameGuard =>
      'Audio inside an imported session cannot be renamed.';

  @override
  String get libraryRecordingUnavailable =>
      'The selected recording is unavailable.';

  @override
  String get libraryRecordingMetadataMismatch =>
      'The selected recording metadata does not match.';

  @override
  String get libraryChooseAudioFormat =>
      'Choose a WAV, FLAC, MP3 or M4A file (OGG on Android and Linux).';

  @override
  String get libraryUnsupportedEncoding =>
      'This audio is corrupt or uses a codec not supported on this device. Try WAV, FLAC or MP3.';

  @override
  String get libraryLocalCopyChanged =>
      'The local copy has changed. It was not overwritten.';

  @override
  String get libraryAndroidPickerRetry =>
      'The Android picker could not open the selected file. Choose it again.';

  @override
  String get libraryTelevisionPickerUnavailable =>
      'This TV has no system file picker. Use a saved Library item or downloaded OCF audio.';

  @override
  String get libraryProtectedAudioGuard =>
      'This audio belongs to an imported session. Its files were not changed.';

  @override
  String get libraryReopenBeforeDelete => 'Reopen Library before trying again.';

  @override
  String get libraryVerifyReferencesFailed =>
      'Could not verify saved sessions or templates. The audio was not deleted.';

  @override
  String get diagTitle => 'App diagnostics';

  @override
  String get diagCleared => 'Diagnostics cleared.';

  @override
  String get diagClearFailed => 'Could not clear saved diagnostics.';

  @override
  String get diagReading => 'Reading diagnostics';

  @override
  String get diagIntro =>
      'Diagnostics are off by default. If you turn them on, OCF keeps a small local log of app steps and failure codes. No titles, recordings, settings, file paths, or raw errors are included. Nothing is sent automatically. Turning diagnostics off stops collection and report review. You can clear saved events at any time.';

  @override
  String get diagReview => 'Review issue report';

  @override
  String get diagRefresh => 'Refresh';

  @override
  String get diagClear => 'Clear diagnostics';

  @override
  String get diagDiskUnavailable =>
      'Saved diagnostics are unavailable. Some recent events may only be available until the app closes.';

  @override
  String get diagRecent => 'Recent app events';

  @override
  String get diagEmpty => 'No diagnostic events yet.';

  @override
  String get diagScreenshotFailed =>
      'Could not preview that screenshot. Choose a still PNG or JPEG under 8 MB.';

  @override
  String get diagActionFailed =>
      'Could not complete that action. You can select the report text below.';

  @override
  String get diagShareUnavailable => 'Android sharing is not available.';

  @override
  String get diagShareCanceled => 'Sharing canceled.';

  @override
  String get diagScreenshotEncodingFailed =>
      'Could not prepare the screenshot. Remove it and retry, or attach it yourself.';

  @override
  String get diagShareOpened => 'Android share sheet opened.';

  @override
  String get diagShareFailed =>
      'Could not open the share sheet. Copy the report or attach the image yourself.';

  @override
  String get diagCopied => 'Reviewed report copied.';

  @override
  String get diagEmailOpened => 'Email draft opened. OCF did not send it.';

  @override
  String diagEmailLaunchFailed(String address) {
    return 'Could not open an email draft. Copy the report and email $address.';
  }

  @override
  String get diagGithubOpened =>
      'GitHub opened. Paste the report if you choose to post it.';

  @override
  String get diagGithubFailed =>
      'Could not open GitHub. Copy the report and visit the OCF app Issues page.';

  @override
  String get diagPreparing => 'Preparing report';

  @override
  String get diagReviewInstructions =>
      'Review the exact report below. Add what happened in your draft and leave out private details. Email opens a draft. GitHub issues are public: copy this report, then open GitHub and paste it only if you want to share it. OCF does not send or post anything.';

  @override
  String get diagNoteLabel => 'What were you trying to do? (optional)';

  @override
  String get diagNoteHelp =>
      'Leave out personal information, passwords and private links.';

  @override
  String get diagIncludeModel => 'Include device make/model';

  @override
  String get diagReadingModel => 'Reading make/model…';

  @override
  String get diagModelUnavailable =>
      'Make/model is not available on this device.';

  @override
  String get diagModelOptional => 'Optional. Off unless you include it.';

  @override
  String get diagReportText => 'Report text';

  @override
  String diagEmailRecipient(String address) {
    return 'Email to: $address';
  }

  @override
  String diagDraftSubject(String subject) {
    return 'Email subject and GitHub title: $subject';
  }

  @override
  String diagGithubAddress(String address) {
    return 'GitHub: $address';
  }

  @override
  String diagGithubDraft(String body) {
    return 'GitHub draft text: $body';
  }

  @override
  String get diagScreenshotHelp =>
      'Optional screenshot: check for personal details. Email and GitHub draft buttons do not attach images. If you want to add one there, attach it from your device after opening the draft.';

  @override
  String get diagChooseScreenshot => 'Preview a screenshot';

  @override
  String get diagReplaceScreenshot => 'Choose a different screenshot';

  @override
  String get diagRemoveScreenshot => 'Remove screenshot';

  @override
  String get diagNoScreenshot =>
      'In-app screenshot preview is not available on this platform.';

  @override
  String get diagScreenshotSemantics =>
      'Selected screenshot, local review only';

  @override
  String get diagShareInstructions =>
      'Share on this device opens Android’s share sheet with the reviewed text and, if selected, the previewed image. You choose the receiving app. The receiving app may keep a copy.';

  @override
  String get diagShare => 'Share on this device';

  @override
  String get diagCopy => 'Copy report';

  @override
  String get diagEmail => 'Open email draft';

  @override
  String get diagGithub => 'Open GitHub draft';

  @override
  String get diagFallback =>
      'This screen could not finish loading. For details, open Settings → About OCF → App diagnostics.';

  @override
  String get maintenanceDiagSubject => 'OCF app issue';

  @override
  String get maintenanceDiagGitHubBody =>
      'Paste the report you reviewed in OCF here. Add your steps and check for private details before posting.';

  @override
  String get maintenanceDiagNotRecorded => 'Not recorded';

  @override
  String get maintenanceDiagOther => 'Other';

  @override
  String get maintenanceDiagWhatHappened => 'What happened:';

  @override
  String get maintenanceDiagWhatExpected => 'What I expected:';

  @override
  String get maintenanceDiagSteps => 'Steps to reproduce:';

  @override
  String maintenanceDiagVersion(String version, String build) {
    return 'OCF version: $version (build $build)';
  }

  @override
  String maintenanceDiagOS(String platform, String release) {
    return 'OS: $platform $release';
  }

  @override
  String maintenanceDiagArch(String arch) {
    return 'Architecture: $arch';
  }

  @override
  String get maintenanceDiagRecent =>
      'Recent diagnostic events (newest first):';

  @override
  String get maintenanceDiagNoEvents => 'No events recorded.';

  @override
  String maintenanceDiagNote(String note) {
    return 'What I was trying to do:\n$note\n';
  }

  @override
  String maintenanceDiagDevice(String device) {
    return 'Device make/model: $device';
  }

  @override
  String get recMicDenied =>
      'Microphone permission was not granted. Playback is still available.';

  @override
  String get recStartFailed =>
      'Could not start recording. Check the microphone and free space.';

  @override
  String get recFinishFailed =>
      'Recording did not finish cleanly. Your draft was kept.';

  @override
  String get recSpokenClip => 'Spoken clip';

  @override
  String get recAdjustedPreview => 'Adjusted recording preview';

  @override
  String get recPreview => 'Recording preview';

  @override
  String get recDraftDidNotPlay => 'This draft did not play successfully.';

  @override
  String get recAdjustFailed =>
      'Could not prepare the adjusted copy. Your original is unchanged.';

  @override
  String get recPlayFailed => 'Could not play this recording.';

  @override
  String get recPauseFailed => 'Could not pause or resume this audition.';

  @override
  String get recNameFirst => 'Give this recording a name first.';

  @override
  String get recNoSignal =>
      'No microphone signal was captured. Check microphone access and try again. Your previous take is unchanged.';

  @override
  String get recStoreBusy =>
      'Saved data is in use. Try again when the current operation finishes.';

  @override
  String get recSaveFailed =>
      'Could not save this recording. Check the free space. The local draft was kept.';

  @override
  String get recBeforeLeaving =>
      'Stop, then save or discard your draft before leaving.';

  @override
  String get recBackToSetup => 'Back to function setup';

  @override
  String get recAffirmations => 'Record affirmations';

  @override
  String get recPrivacyHelp =>
      'Recordings stay on this device. Use headphones for auditioning.';

  @override
  String get recStop => 'Stop recording';

  @override
  String get recRecord => 'Record';

  @override
  String get recStopAudition => 'Stop audition';

  @override
  String get recAudition => 'Audition recording';

  @override
  String get recSave => 'Save recording';

  @override
  String get recAccept => 'Accept this take';

  @override
  String get recRecordingLive => 'Recording microphone';

  @override
  String get recClipName => 'Clip name';

  @override
  String get recIsAffirmation => 'This clip is an affirmation';

  @override
  String get recAffirmationNote => 'Affirmation text or note (optional)';

  @override
  String get recResumeAudition => 'Resume audition';

  @override
  String get recPauseAudition => 'Pause audition';

  @override
  String get recProgress => 'Recording audition progress';

  @override
  String get recStarting => 'Starting';

  @override
  String recProgressOf(String elapsed, String duration) {
    return '$elapsed of $duration';
  }

  @override
  String get recStartingAudition => 'Starting audition…';

  @override
  String get recAuditionComplete =>
      'Audition complete. You can accept this take.';

  @override
  String get recAuditionRequired =>
      'Play the draft to the end to enable Accept this take.';

  @override
  String get recOptionalAdjustments => 'Optional voice adjustments';

  @override
  String get recAuditionAdjusted => 'Audition adjusted audio';

  @override
  String get recOriginalAudio => 'Original audio';

  @override
  String get recReduceRumble => 'Reduce low rumble';

  @override
  String get recReduceRumbleHelp =>
      'Reduces low-frequency noise, not background voices.';

  @override
  String get recLevelVolume => 'Even out take volume';

  @override
  String get recLevelVolumeHelp =>
      'Adjusts the whole take without cutting pauses.';

  @override
  String get recReadjustHelp =>
      'Audition again after a change. If you accept adjusted audio, the original is also kept in Library.';

  @override
  String get recDiscard => 'Discard this draft';

  @override
  String get recReadAloud => 'Read this aloud';

  @override
  String get recSmaller => 'Smaller script text';

  @override
  String get recLarger => 'Larger script text';

  @override
  String get pfBackCreate => 'Back to Create';

  @override
  String get pfBack => 'Back';

  @override
  String get pfBackSetup => 'Back to function setup';

  @override
  String get pfTitle => 'Personal Function';

  @override
  String get pfCustom => 'Custom function';

  @override
  String get pfLoadFailed =>
      'Could not load local prompts or recordings. Your saved materials were not changed.';

  @override
  String get pfRoleConflict =>
      'That file is already in the library with a different role.';

  @override
  String get pfImportFailed => 'This local audio could not be imported.';

  @override
  String get pfChooseOptions =>
      'Finish selecting the sound beds and confirm your ending and preparation choices.';

  @override
  String get pfChooseBeds =>
      'Choose usable local sound beds for Focus 10 and 11.';

  @override
  String get pfChoosePremix => 'Choose a premixed preparation recording.';

  @override
  String get pfTimingOverlap =>
      'A spoken line crosses an editable block boundary.';

  @override
  String get pfUnknownSection => 'Unknown OCF session section.';

  @override
  String get pfRequiresOwnPrep =>
      'Record the preparation for this function to keep its guided exercises in order.';

  @override
  String get pfNeedsSleep => 'Leave asleep requires the sleep stage.';

  @override
  String get pfPremixDoesNotFit =>
      'The selected premixed preparation cannot fit.';

  @override
  String get pfTimingLinks =>
      'The Personal Function plan has broken timing links.';

  @override
  String get pfMissingTake => 'A required spoken take is missing.';

  @override
  String get pfTakesOverlap =>
      'The recorded takes overlap or exceed the timeline limit.';

  @override
  String get pfInvalidName => 'Use a name between 1 and 120 characters.';

  @override
  String get pfInvalidAudio => 'Select an audio file from the library.';

  @override
  String get pfInvalidTime => 'Set a time between zero and 24 hours.';

  @override
  String get pfInvalidLevels => 'Set audio levels between zero and 100%.';

  @override
  String get pfInvalidBlock =>
      'Choose a bed and duration, or add voice to fit.';

  @override
  String pfVoicePastEnd(String title) {
    return 'A voice clip runs past the end of “$title”.';
  }

  @override
  String get pfAssembleFailed => 'Could not assemble this session.';

  @override
  String get pfRetry => 'Retry';

  @override
  String get pfAcceptedTake => 'Accepted take ready';

  @override
  String get pfNeedsTake => 'Needs a take';

  @override
  String get pfSetupHelp =>
      'Record the shared speech once. Each function keeps its own opener, body and closer. Everything stays on this device.';

  @override
  String pfSeedHelp(String title) {
    return 'Custom based on $title. Use your own recordings and sound beds. This does not change the official recording.';
  }

  @override
  String get pfTemplate => 'Function template';

  @override
  String get pfSessionName => 'Session name';

  @override
  String pfFocusBed(int level) {
    return 'Focus $level bed';
  }

  @override
  String pfImportFocus(int level) {
    return 'Import Focus $level bed';
  }

  @override
  String get pfEnding => 'Ending';

  @override
  String get pfSleepWake => 'Sleep reinforcement, then waking return';

  @override
  String get pfWakeOnly => 'Waking return without sleep';

  @override
  String get pfLeaveAsleep => 'Leave asleep';

  @override
  String get pfSleepConfirm =>
      'I checked that the function closer is suitable for sleep';

  @override
  String get pfSleepHelp =>
      'The closer still plays, but the waking return and C1 signal do not.';

  @override
  String get pfPremix => 'Use a premixed preparation instead';

  @override
  String get pfPremixHelp =>
      'Choose only a preparation excerpt that ends in Focus 10. Do not use a full session with a waking return. This replaces settling through the Focus 10 count, not the other shared narration.';

  @override
  String get pfPrepExcerpt => 'Preparation excerpt';

  @override
  String get pfImportPrep => 'Import Preparation excerpt';

  @override
  String get pfPremixConfirm =>
      'The excerpt ends in Focus 10 without a waking return';

  @override
  String get pfUsePrompts => 'Use recorded preparation prompts';

  @override
  String pfReadyCount(int ready, int total) {
    return '$ready of $total required takes ready';
  }

  @override
  String pfPracticeCount(int ready, int total) {
    return 'Function-specific guided practice ($ready/$total)';
  }

  @override
  String pfSharedCount(int ready, int total) {
    return 'Reusable shared speech ($ready/$total)';
  }

  @override
  String get pfReview => 'Review in timeline';

  @override
  String get pfChoose => 'Choose a function';

  @override
  String get pfSearch => 'Search functions';

  @override
  String get pfNoMatch => 'No matching functions';

  @override
  String get pfWordingHelp =>
      'Edit the wording before recording. Changes match only recordings accepted for these exact words.';

  @override
  String get pfWords => 'Words to read';

  @override
  String get pfRestore => 'Restore OCF wording';

  @override
  String pfAcceptedWords(String title) {
    return 'Load previously accepted wording: $title';
  }

  @override
  String get pfUseWords => 'Use this wording';

  @override
  String get pfOpenRecorder => 'Open recorder';

  @override
  String get pfOpener => 'Function opener';

  @override
  String get pfBody => 'Function body';

  @override
  String get pfCloser => 'Function closer';

  @override
  String get pfLabelBodyComfort => 'Body comfort';

  @override
  String get pfLabelFocus10Approach => 'Focus10 approach';

  @override
  String get pfLabelFocus10Ready => 'Focus10 ready';

  @override
  String get pfLabelFocus10ReturnReady => 'Focus10 return ready';

  @override
  String get pfLabelFocus11Close => 'Focus11 close';

  @override
  String get pfLabelFocus11ClosePrepare => 'Focus11 close prepare';

  @override
  String get pfLabelFocus11Closed => 'Focus11 closed';

  @override
  String get pfLabelFocus11Open => 'Focus11 open';

  @override
  String get pfLabelFocus11OpenPrepare => 'Focus11 open prepare';

  @override
  String get pfLabelFocus11Ready => 'Focus11 ready';

  @override
  String get pfLabelFocus20CloseReady => 'Focus20 close ready';

  @override
  String get pfLabelFocus20Enter => 'Focus20 enter';

  @override
  String get pfLabelRelaxationShortOne => 'Relaxation short one';

  @override
  String get pfLabelRelaxationShortTwo => 'Relaxation short two';

  @override
  String get pfLabelRelaxationShortThree => 'Relaxation short three';

  @override
  String get pfLabelRelaxationShortFour => 'Relaxation short four';

  @override
  String get pfLabelRelaxationShortFive => 'Relaxation short five';

  @override
  String get pfLabelRelaxationShortSix => 'Relaxation short six';

  @override
  String get pfLabelRelaxationShortSeven => 'Relaxation short seven';

  @override
  String get pfLabelRelaxationShortEight => 'Relaxation short eight';

  @override
  String get pfLabelRelaxationShortNine => 'Relaxation short nine';

  @override
  String get pfLabelRelaxationShortTen => 'Relaxation short ten';

  @override
  String get pfLabelResonantTuningV3Begin => 'Resonant tuning v3 begin';

  @override
  String get pfLabelResonantTuningV3Complete => 'Resonant tuning v3 complete';

  @override
  String get pfLabelSettlingAbdomenLowerBack => 'Settling abdomen lower back';

  @override
  String get pfLabelSettlingBegin => 'Settling begin';

  @override
  String get pfLabelSettlingChestBreathing => 'Settling chest breathing';

  @override
  String get pfLabelSettlingFace => 'Settling face';

  @override
  String get pfLabelSettlingHands => 'Settling hands';

  @override
  String get pfLabelSettlingHipsThighs => 'Settling hips thighs';

  @override
  String get pfLabelSettlingJawNeck => 'Settling jaw neck';

  @override
  String get pfLabelSettlingLowerLegsFeet => 'Settling lower legs feet';

  @override
  String get pfLabelSettlingShoulders => 'Settling shoulders';

  @override
  String get pfLabelSettlingSupport => 'Settling support';

  @override
  String get pfLabelSettlingWholeBodyAwareness =>
      'Settling whole body awareness';

  @override
  String get pfLabelTransmutationBoxBegin => 'Transmutation box begin';

  @override
  String get pfLabelTransmutationBoxComplete => 'Transmutation box complete';

  @override
  String get pfLabelTransmutationBoxPlace => 'Transmutation box place';

  @override
  String get pfLabelWakingBegin => 'Waking begin';

  @override
  String get pfLabelAccessClosePrepare => 'Access close prepare';

  @override
  String get pfLabelGuidedContinuation => 'Guided continuation';

  @override
  String get pfLabelGuidedFirst => 'Guided first';

  @override
  String get pfLabelGuidedHealingStart => 'Guided healing start';

  @override
  String get pfLabelGuidedHealing2 => 'Guided healing 2';

  @override
  String get pfLabelGuidedHealing3 => 'Guided healing 3';

  @override
  String get pfLabelGuidedHealing4 => 'Guided healing 4';

  @override
  String get pfLabelGuidedHealing5 => 'Guided healing 5';

  @override
  String get pfLabelGuidedHealing6 => 'Guided healing 6';

  @override
  String get pfLabelGuidedProtectionStart => 'Guided protection start';

  @override
  String get pfLabelGuidedProtection2 => 'Guided protection 2';

  @override
  String get pfLabelGuidedProtection3 => 'Guided protection 3';

  @override
  String get pfLabelGuidedProtection4 => 'Guided protection 4';

  @override
  String get pfLabelGuidedSecond => 'Guided second';

  @override
  String get pfLabelGuidedWithdrawal => 'Guided withdrawal';

  @override
  String get pfLabelWakingAlert => 'Waking alert';

  @override
  String get pfLabelWakingCountToOne => 'Waking count to one';

  @override
  String get pfLabelWakingDescent => 'Waking descent';

  @override
  String get pfLabelWakingTen => 'Waking ten';

  @override
  String get ofbedChoose => 'Choose an official Focus bed';

  @override
  String ofbedChooseLevel(int level) {
    return 'Choose the official Focus $level bed';
  }

  @override
  String get ofbedTitle => 'Official Focus beds';

  @override
  String get ofbedHelp =>
      'Narration-free stereo backgrounds. A bed can loop for longer sessions. Your download is saved in Library and works offline. You can also import your own audio.';

  @override
  String get ofbedGone =>
      'This bed is no longer in Library. Reopen the picker to download it again.';

  @override
  String get ofbedSavedRead =>
      'Could not read the saved Focus bed from Library.';

  @override
  String get ofbedCanceled => 'Download canceled. You can retry.';

  @override
  String get ofbedDownloadFailed =>
      'Could not download the Focus bed. Check your connection and free space, then retry.';

  @override
  String get ofbedDownloading => 'Downloading Focus bed';

  @override
  String get ofbedVerifying => 'Verifying and saving…';

  @override
  String get ofbedCancel => 'Cancel download';

  @override
  String get ofbedListError =>
      'Could not check Library for downloaded Focus beds.';

  @override
  String get ofbedChecking => 'Checking Library for saved Focus beds';

  @override
  String ofbedSaved(int duration) {
    return '$duration min · Saved in Library · works offline';
  }

  @override
  String ofbedSize(int duration, String size) {
    return '$duration min · $size MB';
  }

  @override
  String get ofbedUnavailable => 'Unavailable as a bed';

  @override
  String get ofbedUseSaved => 'Use saved bed';

  @override
  String get ofbedDownload => 'Download bed';

  @override
  String get ofbedConflictNarration =>
      'This Library recording is marked Narration and can’t be used as a Focus bed.';

  @override
  String get ofbedConflictAffirmation =>
      'This Library recording is marked Affirmation and can’t be used as a Focus bed.';

  @override
  String get ofbedConflictComplete =>
      'This Library recording is marked Complete recording and can’t be used as a Focus bed.';

  @override
  String get ofbedConflictOther =>
      'This Library recording can’t be used as a Focus bed.';

  @override
  String get ofbedChanged =>
      'The Library copy changed. Remove it from Library before downloading again.';

  @override
  String get ofbedBadDuration =>
      'This device could not verify the Focus bed duration.';

  @override
  String get ofbedWrongInstall =>
      'The installed bed does not match the official entry.';

  @override
  String get ofbedBadPin => 'Invalid pinned OCF asset.';

  @override
  String get ofbedBadSize => 'The audio size did not match the release.';

  @override
  String get ofbedExceededSize => 'The audio exceeded the release size.';

  @override
  String get ofbedBadDigest =>
      'The download checksum did not match. Nothing was installed.';

  @override
  String get segName => 'Building block';

  @override
  String segDefaultBlockName(int number) {
    return 'Block $number';
  }

  @override
  String get segBlockName => 'Block name';

  @override
  String get segBed => 'Sound bed';

  @override
  String get segNone => 'None';

  @override
  String get segMissing => 'Missing audio';

  @override
  String get segBedStart => 'Start within bed (seconds or mm:ss)';

  @override
  String get segCompactTime =>
      'Time is relative to the included compact audio.';

  @override
  String get segBedExample => 'For example, 5:00 skips the first five minutes.';

  @override
  String get segLoop => 'Loop the bed if it ends early';

  @override
  String get segLoopHelp =>
      'The start offset applies only on entry. Loops restart at the beginning of the source.';

  @override
  String get segBedVolume => 'Bed volume';

  @override
  String get segFocusLevel => 'Focus level (optional)';

  @override
  String get segUnspecified => 'Unspecified';

  @override
  String segFocus(int number) {
    return 'Focus $number';
  }

  @override
  String get segSleepFocus => 'Focus 20 (sleep)';

  @override
  String get segSweep => 'Stereo sweep into next block';

  @override
  String get segSweepHelp =>
      'Between two different Focus levels: 10, 11, 12, 15, or 21. The sweep starts 30 seconds before the join and fades out over the first 4 seconds of the next block. This is separate from the fade between beds.';

  @override
  String get segExit => 'Exit signal';

  @override
  String get segExitHelp =>
      'Play the waking C1 tone near the end of this block. The next block still plays.';

  @override
  String get segExitDuration => 'Exit signal duration (seconds or mm:ss)';

  @override
  String get segExitExample => 'For example, 30 or 1:00.';

  @override
  String segVoice(int number) {
    return 'Voice clip $number';
  }

  @override
  String get segVoiceStart => 'Voice starts at (seconds or mm:ss)';

  @override
  String segVoiceVolume(int number) {
    return 'Voice clip $number volume';
  }

  @override
  String segRemoveVoice(int number) {
    return 'Remove voice clip $number';
  }

  @override
  String get segAddVoice => 'Add voice clip';

  @override
  String get segFit => 'Fit duration to voice';

  @override
  String get segFitHelp => 'Use the last voice ending plus your chosen tail.';

  @override
  String get segTail => 'Tail after last voice (seconds or mm:ss)';

  @override
  String get segLength => 'Block length (seconds or mm:ss)';

  @override
  String get segKeepOrder => 'Keep block and add to play order';

  @override
  String get segKeepOnly => 'Keep in building blocks only';

  @override
  String get segSave => 'Save block';

  @override
  String segPercent(String label, int number) {
    return '$label: $number%';
  }

  @override
  String get segNeedVoice => 'Pick an audio file for each voice clip.';

  @override
  String get segTimeInvalid =>
      'Use seconds or minutes:seconds, for example 5:00.';

  @override
  String get segItemsInvalid =>
      'This timeline has too many items or is invalid.';

  @override
  String get segSweepInvalid =>
      'Choose Focus 10, 11, 12, 15, or 21 for this block’s stereo sweep.';

  @override
  String segSweepNextInvalid(String block) {
    return 'For the stereo sweep after “$block”, choose a different Focus level for the next block: 10, 11, 12, 15, or 21.';
  }

  @override
  String get segSweepOrExit =>
      'Choose either an exit signal or a stereo sweep at this block’s end.';

  @override
  String segMissingBed(String title) {
    return 'Restore the missing bed for “$title”.';
  }

  @override
  String segBadBedRange(String title) {
    return 'The bed start or range is unavailable in “$title”.';
  }

  @override
  String segMissingVoice(String title) {
    return 'Restore the missing voice clip for “$title”.';
  }

  @override
  String segCompactShort(String title) {
    return '“$title” needs more audio than this compact copy includes. Choose the full bed or shorten the block.';
  }

  @override
  String get segSaveFailed => 'Could not save this block.';

  @override
  String get clipCouldNotPlay => 'Could not play from this point.';

  @override
  String get clipInvalidRange =>
      'Choose a start and end within the original audio. End must be after start.';

  @override
  String get clipNameLimit => 'Enter a name up to 120 characters.';

  @override
  String get clipSaving => 'Saving excerpt…';

  @override
  String get clipExporting => 'Exporting excerpt…';

  @override
  String get clipWav => 'WAV audio';

  @override
  String get clipCanceled => 'Export cancelled.';

  @override
  String get clipFileExists =>
      'A file already has that name. Choose a new name.';

  @override
  String get clipSaved => 'WAV excerpt saved.';

  @override
  String get clipSaveFailed => 'Could not save the excerpt.';

  @override
  String get clipPrepareFailed =>
      'Could not prepare this excerpt. Check available storage.';

  @override
  String clipPosition(String time) {
    return 'Playback position: $time s';
  }

  @override
  String get clipPlot => 'Audio plot';

  @override
  String get clipPlotHelp =>
      'Use the range slider or Precise times to adjust the cut.';

  @override
  String clipViewRange(String start, String end, String view) {
    return '$start–$end s · $view';
  }

  @override
  String get clipUnavailable => 'Audio view unavailable';

  @override
  String get clipReading => 'Reading audio view…';

  @override
  String get clipSpectrumDetail => 'Spectrogram (0–12 kHz)';

  @override
  String get clipStereoWave => 'Stereo waveform';

  @override
  String clipSeconds(String time) {
    return '$time seconds';
  }

  @override
  String clipMarks(String start, String end) {
    return 'Start $start s · End $end s';
  }

  @override
  String get clipInvalidPreview => 'Choose a valid start and end to preview.';

  @override
  String get clipPause => 'Pause';

  @override
  String get clipFromPlayhead => 'Play from playhead';

  @override
  String get clipPreview => 'Preview selection';

  @override
  String get clipZoomIn => 'Zoom in around playhead';

  @override
  String get clipZoomOut => 'Zoom out around playhead';

  @override
  String get clipTools => 'More timeline tools';

  @override
  String get clipEarlier => 'View earlier';

  @override
  String get clipLater => 'View later';

  @override
  String get clipFit => 'Fit track';

  @override
  String get clipWaveform => 'Waveform';

  @override
  String get clipSpectrogram => 'Spectrogram';

  @override
  String get clipSetStart => 'Set start at playhead';

  @override
  String get clipSetEnd => 'Set end at playhead';

  @override
  String get clipPrecise => 'Precise times';

  @override
  String get clipHead => 'Playhead position';

  @override
  String get clipStart => 'Start time';

  @override
  String get clipEnd => 'End time';

  @override
  String get clipTimeExample =>
      'Use seconds or minutes:seconds, such as 1:30.5.';

  @override
  String get clipDetails => 'Excerpt details';

  @override
  String get clipExcerptName => 'Excerpt name';

  @override
  String get clipRole => 'Use excerpt as';

  @override
  String get clipBed => 'Binaural or sound bed';

  @override
  String get clipSaveTrim => 'Save a trimmed copy';

  @override
  String get clipSaveLibrary => 'Save excerpt to library';

  @override
  String get clipExport => 'Export WAV excerpt';

  @override
  String get clipTrim => 'Trim a copy';

  @override
  String get clipCreate => 'Create audio excerpt';

  @override
  String get settingsCopyPrivacyTitle => 'Local storage and privacy';

  @override
  String get settingsCopyPrivacy =>
      'No account, analytics, ads or automatic uploads. Recordings, imported files and mixes stay on this device. Checking or downloading a public OCF recording uses the network only when you ask.';

  @override
  String get settingsCopyPortable =>
      'Exporting recipe JSON shares settings and audio references. Exporting a session ZIP includes its cover and only the audio you select. Review personal covers and notes before sharing.';

  @override
  String get settingsCopyToneNotice =>
      'Generic noise and synthetic test tones are not OCF or Farfield profiles. Downloaded official tracks play as complete recordings.';

  @override
  String get settingsCopyClosingDesktop =>
      'On desktop, closing the window stops playback and exits.';

  @override
  String get settingsCopyCopyingAudio => 'Copying audio to this device';

  @override
  String get settingsCopyThemeLoadFailed => 'Could not load the saved theme.';

  @override
  String get settingsCopyThemeSaveFailed =>
      'Could not save the theme. Try again.';

  @override
  String get settingsCopyFormatTitle => 'Official recording format';

  @override
  String get settingsCopyPreferredFormat =>
      'Preferred official recording format';

  @override
  String get settingsCopyFormatReading => 'Reading format preference…';

  @override
  String get settingsCopyFormatHelp =>
      'FLAC is lossless and uses more space. MP3 uses less space. This applies to Play and Keep offline for original official recordings. Existing copies and whole-edition packs are unchanged.';

  @override
  String get settingsCopyFormatLoadFailed =>
      'Could not read the audio format preference.';

  @override
  String get settingsCopyFormatSaveFailed =>
      'Could not save the audio format preference. Try again.';

  @override
  String get settingsCopyFormatRetry => 'Retry format preference';

  @override
  String get settingsCopyPracticeTitle => 'Practice history';

  @override
  String get settingsCopyPracticeCount => 'Count completed listens';

  @override
  String get settingsCopyPracticeHelp =>
      'Counts start on for new local libraries. They stay on this device unless you export a backup. Finish an original official recording to count one listen for that edition. Smart Play, stopping early and skipping unheard audio do not count. This does not change your Learned marks.';

  @override
  String get settingsCopyPracticeClear => 'Clear completed listen counts';

  @override
  String get settingsCopyPracticeConfirm => 'Clear completed listen counts?';

  @override
  String get settingsCopyPracticeClearAction => 'Clear counts';

  @override
  String get settingsCopyPracticeClearHelp =>
      'This removes listen counts from this device. Learned marks, favorites, audio and exported backups stay as they are.';

  @override
  String get settingsCopyPracticeLoadFailed =>
      'Could not read local practice settings.';

  @override
  String get settingsCopyPracticeSaveFailed =>
      'Could not change local practice settings.';

  @override
  String get settingsCopyAbout => 'About OCF';

  @override
  String get settingsCopyBuildReading => 'Reading build information…';

  @override
  String settingsCopyBuildVersion(String value) {
    return 'Version: $value';
  }

  @override
  String settingsCopyBuildNumber(String value) {
    return 'Build number: $value';
  }

  @override
  String settingsCopyBuildDate(String value) {
    return 'Build date (UTC): $value';
  }

  @override
  String get settingsCopyBuildMissing => 'Not recorded';

  @override
  String get settingsCopyChangelog => 'App changelog';

  @override
  String get settingsCopyBuildCopied => 'Build details copied.';

  @override
  String get settingsCopyBuildCopy => 'Copy build details';

  @override
  String get settingsCopyAndroidPrivacy => 'Android app privacy policy';

  @override
  String get settingsCopySource => 'Source code and contribute';

  @override
  String get settingsCopyDiscord => 'OCF Community Discord';

  @override
  String get playerOpen => 'Open Now Playing';

  @override
  String playerOpenNamed(String title) {
    return 'Open Now Playing: $title';
  }

  @override
  String get playerResume => 'Resume';

  @override
  String playerRemaining(String time) {
    return '$time remaining';
  }

  @override
  String playerCover(String title) {
    return 'Cover artwork for $title';
  }

  @override
  String playerElapsed(String time) {
    return 'Elapsed: $time';
  }

  @override
  String playerTimer(String time) {
    return 'Sleep timer: $time';
  }

  @override
  String playerLimit(String time) {
    return 'Overall time limit: $time';
  }

  @override
  String get playerVolume => 'Volume';

  @override
  String get playerMuted => 'Volume: Muted (0%)';

  @override
  String playerLevel(String percent) {
    return 'Volume: $percent';
  }

  @override
  String get playerVolumeHelp =>
      'Changes OCF audio only. Use your device controls for system volume.';

  @override
  String get playerTimerHelp =>
      'Counts down only while playback runs. Pausing also pauses the timer.';

  @override
  String get playerRestart => 'Stop and set up a new session';

  @override
  String get playerDetails => 'Session details';

  @override
  String get playerPosition => 'Playback position';

  @override
  String playerPositionValue(String current, String total) {
    return '$current of $total';
  }

  @override
  String playerElapsedTime(String time) {
    return 'Elapsed time: $time';
  }

  @override
  String playerTotalTime(String time) {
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
      one: '$count hour',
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
      other: '$count seconds',
      one: '$count second',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int count) {
    return '$count percent';
  }

  @override
  String get playerLocal => 'Local audio';

  @override
  String get playerTimeline => 'Custom timeline';

  @override
  String get playerSavedMix => 'Saved custom mix';

  @override
  String get playerOriginal => 'Original recording';

  @override
  String playerBasedOn(String origin) {
    return 'Custom · based on $origin';
  }

  @override
  String get playerSeekFailed =>
      'Could not seek. Playback position was not changed.';

  @override
  String get workingBedSwapAction => 'Replace bed across working timeline';

  @override
  String get workingTimelineSeparate =>
      'The working timeline is a separate draft, even after you delete a named session. These changes won’t edit any named sessions.';

  @override
  String get workingBedSwapSaved =>
      'Working timeline updated. The original recording remains in Library.';

  @override
  String get workingTimelineChanged =>
      'The working timeline changed. Reopen it and review the current draft.';

  @override
  String get workingTimelineReset => 'Reset working timeline';

  @override
  String get workingTimelineResetHelp =>
      'Clear the current working draft, including any unsaved changes and its cover? Named sessions, saved blocks, and Library recordings will stay.';

  @override
  String get workingTimelineResetApply => 'Reset draft';

  @override
  String get workingTimelineResetDone =>
      'Working timeline reset. Saved sessions and recordings were kept.';

  @override
  String get workingTimelineResetFailed =>
      'Could not reset the working timeline. Your draft was kept.';

  @override
  String get backupCategoryReminders => 'Reminders and bedtime sound';

  @override
  String get reminderBackupPending =>
      'Your backup included reminders. Review them before they can send notifications.';

  @override
  String get reminderBackupReview => 'Review imported reminders';

  @override
  String get reminderBackupReviewHelp =>
      'Reminders in the backup keep their saved settings and on/off state. Other reminders stay as they are. Repeating reminders use the new device’s local clock; a one-time reminder keeps its original instant and is shown in local time.';

  @override
  String get reminderBackupEnabled => 'On';

  @override
  String get reminderBackupDisabled => 'Off';

  @override
  String get reminderBackupExpired => 'Expired. Won’t be scheduled.';

  @override
  String reminderBackupScheduledAt(String dateTime) {
    return 'On: $dateTime';
  }

  @override
  String get reminderBackupSoundIncluded =>
      'Includes your custom bedtime sound.';

  @override
  String get reminderBackupApply => 'Restore these reminders';

  @override
  String get reminderBackupDiscard => 'Discard imported setup';

  @override
  String get reminderBackupDiscardHelp =>
      'Discard this pending setup? Your current reminders and the original backup will stay unchanged.';

  @override
  String get reminderBackupApplied => 'Reminders restored.';

  @override
  String get reminderBackupFailed =>
      'Could not restore this reminder setup. You can review it and try again.';

  @override
  String get audioReplaceAll => 'Replace in all uses';

  @override
  String audioReplaceFor(String title) {
    return 'Choose what should replace “$title”. Review where it will change before you continue.';
  }

  @override
  String get audioReplaceChoose => 'Choose replacement audio';

  @override
  String get audioReplaceNoCandidates =>
      'No compatible recording in Library yet. Add one first.';

  @override
  String get audioReplaceReviewAgain =>
      'The replacement could not be completed. Choose the recording again to review the current uses.';

  @override
  String audioReplaceWorkingCount(int count) {
    return 'Working timeline blocks: $count';
  }

  @override
  String audioReplacePresetCount(int count) {
    return 'Reusable blocks: $count';
  }

  @override
  String audioReplaceIncomplete(int count) {
    return 'Uses that can’t be replaced safely: $count. The original recording will stay in Library.';
  }

  @override
  String get audioReplaceAndDelete => 'Replace and delete original';

  @override
  String get audioReplaceEditable => 'Replace editable uses';

  @override
  String get audioReplaceDeleted =>
      'Audio replaced. The original recording was deleted.';

  @override
  String get audioReplaceKept =>
      'Audio replaced where possible. The original recording is still in Library.';

  @override
  String get smartDefaultTitle => 'Smart Play default';

  @override
  String get smartDefaultHelp =>
      'Open a recording’s Smart Play settings and choose Use as app default. Other supported sessions will start with the same options where available. Choices saved for an individual session take priority. This does not change the original Play button or download audio.';

  @override
  String get smartDefaultNone => 'No app-wide choices are saved.';

  @override
  String get smartDefaultClear => 'Clear app default';

  @override
  String get smartDefaultCleared =>
      'App default cleared. Individual session choices were not changed.';

  @override
  String get smartDefaultUse => 'Use as app default';

  @override
  String get smartDefaultSaved => 'App default saved. Nothing downloaded.';

  @override
  String get smartDefaultApplied => 'Using the app default where available.';

  @override
  String get smartDefaultLoadFailed => 'Could not read the Smart Play default.';

  @override
  String get smartDefaultSaveFailed =>
      'Could not save the Smart Play choice. Try again.';

  @override
  String get smartSessionOverrideHelp =>
      'This session has its own saved choices.';

  @override
  String get smartSessionUseDefault => 'Remove saved session choices';

  @override
  String get smartSessionReset =>
      'Saved choices removed for this session. The app default applies where available.';

  @override
  String get smartSessionRememberOriginal =>
      'Remember Original for this session';

  @override
  String get smartSessionOriginalSaved =>
      'Original saved for this session. Your app default is unchanged.';

  @override
  String get clOpenError => 'Could not open the changelog. Try again';

  @override
  String get clOpening => 'Opening app changelog';

  @override
  String get clInstalled => 'Installed version';

  @override
  String clInstalledVersion(String version) {
    return 'Installed version: $version';
  }

  @override
  String get clNoInstalledNotes =>
      'No notes for this installed version are bundled.';

  @override
  String get clNoNotes => 'No release notes are bundled.';

  @override
  String get clLatest => 'Latest bundled release';

  @override
  String get clOlder => 'Older releases';

  @override
  String get clEnglishNotes => 'Release notes are in English.';

  @override
  String get privacyOpenError => 'Could not open the policy. Try again';

  @override
  String get privacyOpening => 'Opening privacy policy';

  @override
  String privacyWebsite(String url) {
    return 'Website: $url';
  }

  @override
  String get privacyEnglishPolicy => 'The bundled policy is in English.';

  @override
  String get morningCuePickerTitle => 'Choose a guide cue';

  @override
  String get morningCuePickerHistorical => 'Original Human Plus';

  @override
  String get morningCuePickerSearch => 'Search cues';

  @override
  String get morningCuePickerLoadError =>
      'Could not open the cue catalog. Existing cues were not changed.';

  @override
  String get morningCuePickerLoading => 'Loading guide cues';

  @override
  String get morningCuePickerEmpty => 'No matching cues.';

  @override
  String get morningCuePickerAlreadyAdded => 'Already added';

  @override
  String get prFavoriteFailed => 'Could not change the favorite.';

  @override
  String get prDeleteConfirm => 'Delete this affirmation?';

  @override
  String get prDeleteBody =>
      'This removes the personal line and its favorite mark on this device. Copies in backups are unchanged.';

  @override
  String get prCancel => 'Cancel';

  @override
  String get prDelete => 'Delete affirmation';

  @override
  String get prDeleted => 'Affirmation deleted.';

  @override
  String get prDeleteFailed =>
      'Could not delete the affirmation. Check your saved items before retrying.';

  @override
  String get prSavedItemsError =>
      'Could not open saved items. No changes were made.';

  @override
  String get prOfflineCatalogError =>
      'Could not open the offline public affirmation library.';

  @override
  String get prRetry => 'Try again';

  @override
  String get prLoading => 'Loading practice items';

  @override
  String get prEditOrCopy =>
      'Edit personal lines or make a copy of a published line.';

  @override
  String get prAdd => 'Add affirmation';

  @override
  String get prRecord => 'Record an affirmation track';

  @override
  String get prSearch => 'Search affirmations';

  @override
  String get prBrowse => 'Browse';

  @override
  String get prFavorites => 'Favorites';

  @override
  String get prPersonal => 'My affirmations';

  @override
  String get prCategory => 'Category';

  @override
  String get prAllCategories => 'All categories';

  @override
  String get prSort => 'Sort by';

  @override
  String get prRecommended => 'Recommended';

  @override
  String get prAscending => 'A–Z';

  @override
  String get prDescending => 'Z–A';

  @override
  String get prNoMatch => 'No matching affirmations.';

  @override
  String get prNoFavorites => 'No favorites to show.';

  @override
  String get prNoPersonal => 'No personal affirmations yet.';

  @override
  String get prNoAffirmations => 'No affirmations available.';

  @override
  String get prFavoriteSuffix => ' · Favorite';

  @override
  String get prPersonalOptions => 'Personal affirmation options';

  @override
  String get prOptions => 'Affirmation options';

  @override
  String get prEdit => 'Edit affirmation';

  @override
  String get prCopy => 'Make a personal copy';

  @override
  String get prUnfavorite => 'Remove from favorites';

  @override
  String get prFavorite => 'Add to favorites';

  @override
  String get prRecordThis => 'Record this affirmation';

  @override
  String get prCueMissing => 'Cue text unavailable';

  @override
  String get prOcfFunction => 'OCF function';

  @override
  String get prHistorical => 'Historical Human Plus';

  @override
  String get prCustomCue => 'Custom cue';

  @override
  String get prRoutineIntro => 'Your morning cues in the order you saved them.';

  @override
  String get prEditMorning => 'Edit morning routine';

  @override
  String get prEmptyMorningImport =>
      'No routine yet. Import a website backup with your My Morning routine.';

  @override
  String get prEmptyMorningEdit =>
      'No routine yet. Edit to add a personal cue, or import a website backup.';

  @override
  String get prMorningAffirmations => 'Morning affirmations';

  @override
  String get prFavoriteToAdd =>
      'Favorite a line in Affirmations to show it here.';

  @override
  String get prEditToAdd =>
      'Use Edit morning routine to choose the lines you want here.';

  @override
  String get prOpenAffirmations => 'Open Affirmations';

  @override
  String get prBack => 'Back to previous page';

  @override
  String get prAdded => 'Affirmation added.';

  @override
  String get prUpdated => 'Affirmation updated.';

  @override
  String get prEnterAffirmation => 'Enter your affirmation.';

  @override
  String get prLength => 'Use 500 characters or fewer.';

  @override
  String get prSaveFailed => 'Could not save. Your draft is still here.';

  @override
  String get prNew => 'New affirmation';

  @override
  String get prPrivateWording =>
      'Your words stay on this device unless you export a backup.';

  @override
  String get prYourAffirmation => 'Your affirmation';

  @override
  String get prAffirmationCategory => 'Affirmation category';

  @override
  String get prSaving => 'Saving…';

  @override
  String get prSave => 'Save affirmation';

  @override
  String get mrAddCue => 'Add personal cue';

  @override
  String get mrEditCue => 'Edit personal cue';

  @override
  String get mrCueText => 'Cue text';

  @override
  String get mrKeepCue => 'Keep cue';

  @override
  String get mrSaveError => 'Could not save. Your changes are still here.';

  @override
  String get mrChooseCue => 'Choose a guide cue';

  @override
  String get mrSave => 'Save routine';

  @override
  String get mrReorderHelp =>
      'Reorder or remove any cue. Official wording stays unchanged; personal cues can be edited. Nothing changes until you save.';

  @override
  String get mrEditShort => 'Edit cue';

  @override
  String get mrRemove => 'Remove from routine';

  @override
  String get mrAffirmationHelp =>
      'Choose and order the lines you want to read here. Removing a line from My Morning keeps it in Affirmations.';

  @override
  String get mrAddAffirmations => 'Add affirmations';

  @override
  String get mrUnavailable => 'Unavailable affirmation';

  @override
  String get mrChooseAffirmations => 'Choose affirmations';

  @override
  String get mrNoMore => 'No more matching affirmations to add.';

  @override
  String prMissingFavorites(int count) {
    return '$count saved favorite(s) aren’t in this offline catalog. Their references are still saved.';
  }

  @override
  String mrOptionsFor(String wording) {
    return 'Options for $wording';
  }

  @override
  String mrAffirmationOrdinal(int position) {
    return '$position. Affirmation';
  }

  @override
  String mrMoveUp(String wording) {
    return 'Move up: $wording';
  }

  @override
  String mrMoveDown(String wording) {
    return 'Move down: $wording';
  }

  @override
  String mrAddSelected(int count) {
    return 'Add selected ($count)';
  }

  @override
  String get mpActionFailed =>
      'Could not complete that action. Check your saved sessions.';

  @override
  String get mpNoMoreSessions =>
      'No additional saved sessions. Save a custom mix, timeline, or recorded affirmation track first.';

  @override
  String get mpSessionAdded => 'Session added to My Morning.';

  @override
  String get mpPlaySession => 'Play session';

  @override
  String get mpRemoved =>
      'Shortcut removed. The saved session is still in your library.';

  @override
  String get mpPinned => 'Pinned sessions';

  @override
  String get mpHelp =>
      'Start any saved session you added here. Nothing plays automatically.';

  @override
  String get mpEmpty => 'No sessions pinned yet.';

  @override
  String get mpAddSession => 'Add a saved session';

  @override
  String get mpPinSession => 'Pin a saved session';

  @override
  String get mpSearchSession => 'Search saved sessions';

  @override
  String get mpNoMatch => 'No matches.';

  @override
  String get mpNarrow => 'Search to narrow the results.';

  @override
  String get atFailed =>
      'Could not finish. Your recordings and saved sessions are unchanged.';

  @override
  String get atChooseVoiceAndBed =>
      'Choose a voice and an available sound bed, or leave the bed off.';

  @override
  String get atHeading => 'Recorded affirmation track';

  @override
  String get atBreadcrumb => 'Record a track';

  @override
  String get atDescription =>
      'Record your own words or choose a voice clip you already recorded. A local background or binaural bed is optional.';

  @override
  String get atTrackName => 'Track name';

  @override
  String get atRecordVoice => 'Record your voice';

  @override
  String get atVoiceClip => 'Affirmation recording';

  @override
  String get atVoiceLevel => 'Voice level';

  @override
  String get atBackground => 'Background bed';

  @override
  String get atNoBackground => 'No background';

  @override
  String get atImport => 'Import a sound bed';

  @override
  String get atBackgroundLevel => 'Background level';

  @override
  String get atLoop => 'The bed repeats if needed and ends with the recording.';

  @override
  String get atPin => 'Pin this track to My Morning when saved';

  @override
  String get atPreview => 'Preview track';

  @override
  String get atPinned => 'Track saved and pinned to My Morning.';

  @override
  String get atSaved => 'Track saved on this device.';

  @override
  String get atSave => 'Save affirmation track';

  @override
  String get atWorking => 'Working on affirmation track';

  @override
  String mpRemoveNamed(String title) {
    return 'Remove $title from My Morning';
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
  String get helpQuickPlaySourceTitle => 'Choose audio and a background';

  @override
  String get helpQuickPlaySource =>
      'Open Play → Quick Play. Use Presets for an exact Focus bed or Farfield preset, Library for a saved track, or Choose file on Android, Linux, Windows, macOS and iOS to play WAV, FLAC, MP3 or M4A without adding it to the Library. Quick Play does not create a saved session. Compatible OGG files are also accepted on Android and Linux. M4A and OGG are decoded locally to temporary WAV files; they may need more storage.';

  @override
  String get helpQuickPlayOffline =>
      'Download a preset once while connected. Numbered Focus beds and their MSS variants are grouped together. The saved preset and audio already in Library work offline.';

  @override
  String get helpQuickPlayBackground =>
      'Choose pink, brown, or white noise, slow stereo-sweeping pink noise, rain, or ocean surf. Only the sweeping pink noise pans gently from left to right and back in 20 seconds; your main audio keeps its stereo balance. Adjust the background volume, or choose Remove audio to hear only your audio. Field recordings (stereo rain and ocean; mono sea) are separate from synthetic rain and ocean. Find creator and CC0 credits in Settings → Open-source licenses.';

  @override
  String get helpQuickPlayTimerTitle => 'Choose when playback stops';

  @override
  String get helpQuickPlayTimer =>
      'Turn off Loop audio to play once. Choose Play for a duration or End at a time. A duration counts playback time and pauses with the audio. A clock time stays fixed even while paused. Timers can be set up to 24 hours ahead.';

  @override
  String get helpQuickPlayUntimed =>
      'To loop without a time limit, turn on Loop audio and choose Until stopped. Use Stop in Now playing to end playback.';

  @override
  String get helpQuickPlayScreenshot =>
      'Installed Quick Play setup showing the selected audio file, source audio level 100%, Ocean surf and background volume 25%.';

  @override
  String get helpQuickCustomBackgroundScreenshot =>
      'Quick Play with an external custom background file, background looping enabled, and independent audio levels.';

  @override
  String get quickPlay => 'Quick Play';

  @override
  String get quickSaveFavorite => 'Save to Favorites';

  @override
  String get quickFavoriteName => 'Favorite name';

  @override
  String get quickFavoriteTemporaryHelp =>
      'Choose file is temporary. Saving a favorite copies the selected files into Library only after confirmation.';

  @override
  String get quickFavoriteCopyFiles =>
      'Saving this favorite copies the selected external audio into your Library. The original files are not changed.';

  @override
  String get quickFavoriteSaving => 'Saving favorite…';

  @override
  String get quickFavoriteSaved => 'Quick Play favorite saved.';

  @override
  String get quickFavoriteMissing =>
      'Audio unavailable. Restore or download the original audio to use this favorite.';

  @override
  String get helpQuickFavoriteScreenshot =>
      'Quick Play favorite naming dialog, with explicit confirmation that external files are copied into the Library.';

  @override
  String get helpQuickPlayFavorites =>
      'Use Save to Favorites in Quick Play, or the heart in Now playing, to keep the source, background, levels, loop choices and timer. Directly opened files are copied into the Library only when you explicitly save them. Open Play → Favorites to review and start a saved setup. A clock-time stop uses the next occurrence of that time. Saved setups and their available audio travel with saved-session backups; regular Quick Play remains temporary.';

  @override
  String get helpQuickIntervalReminder =>
      'Enable Interval reminder in a block with a sound bed, a reusable block or individual occurrence, a Focus journey hold, or Quick Play. It is off by default. Select Gong, Chime, or a Library/file sound up to 8 seconds, an interval of 1–60 minutes, and its own level. The playback clock stops on pause; seeking does not replay missed reminders. A reminder cannot overlap the ending fade, timer, or explicit transition or waking sound. Choose file explicitly adds this short sound to your Library; saved configurations retain its reference.';

  @override
  String get quickPlayHelp => 'Play or loop audio without creating a session.';

  @override
  String get quickFocus => 'Focus or preset';

  @override
  String get quickAudioFile => 'Audio file';

  @override
  String get quickLibrary => 'Choose from Library';

  @override
  String get quickImport => 'Open an audio file';

  @override
  String get quickImportFailed => 'Couldn’t open that audio file.';

  @override
  String get quickNoBackground => 'No background';

  @override
  String get quickPinkNoise => 'Pink noise';

  @override
  String get quickSweepingPinkNoise => 'Slow stereo-sweeping pink noise';

  @override
  String get quickBrownNoise => 'Brown noise';

  @override
  String get quickWhiteNoise => 'White noise';

  @override
  String get quickRainField => 'Rain (field recording, stereo)';

  @override
  String get quickOceanField => 'Ocean (field recording, stereo)';

  @override
  String get quickSeaField => 'Sea (field recording, mono)';

  @override
  String get quickRain => 'Rain';

  @override
  String get quickOcean => 'Ocean surf';

  @override
  String get quickLoop => 'Loop audio';

  @override
  String get quickBackground => 'Background sound';

  @override
  String get quickBackgroundVolume => 'Background volume';

  @override
  String get quickCustomBackground => 'Custom background audio';

  @override
  String get quickBackgroundLibrary => 'Choose a background from Library';

  @override
  String get quickOpenBackground => 'Open a background audio file';

  @override
  String get quickClearBackground => 'Clear background selection';

  @override
  String get quickLoopBackground => 'Loop background audio';

  @override
  String get quickLoopBackgroundHelp =>
      'When off, the background plays once and the main audio continues on its own.';

  @override
  String get quickChooseBackground =>
      'Choose a custom background audio file first.';

  @override
  String get quickBackgroundOpenFailed =>
      'Couldn’t open that background audio file.';

  @override
  String get quickBackgroundUnavailable =>
      'The selected background audio is unavailable. Choose it again.';

  @override
  String get helpQuickCustomBackground =>
      'In Background sound, use Presets for built-in sounds, Library for a saved track, or Choose file to open a WAV, FLAC, MP3 or M4A from the system picker. It is a separate stereo audio layer, not a replacement for the Focus bed. Loop background audio is on by default; turn it off to let the background end while the main audio continues. Clear or choose another file before starting. Files chosen directly are used temporarily unless explicitly saved as a favorite. Both source and background levels remain independently adjustable. The custom background name is shown only in the app player; system playback controls and notifications show the generic background label. Compatible OGG files are also accepted on Android and Linux. M4A and OGG are decoded locally to temporary WAV files; they may need more storage.';

  @override
  String get quickRealtimeBed => 'Generate live';

  @override
  String get helpQuickRealtimeBed =>
      'If Generate live appears, Quick Play can synthesize this bed on your device without downloading it. The live choice is temporary. To save a favorite, use the downloaded version.';

  @override
  String get quickFocusBedVolume => 'Focus bed level';

  @override
  String get quickSourceVolume => 'Source audio level';

  @override
  String get helpQuickPlayLevels =>
      'Adjust the Focus bed (or source audio) level independently of the background, from 0% to 100%. With a background selected, both levels remain available in Now playing. The source starts at 100% for each new Quick Play setup. Volume controls the whole mix; lowering the source keeps its stereo balance and does not boost the background. Ordinary Quick Play does not save a session or include these temporary levels in backups unless you explicitly save a favorite. Remove the background to play your source at its usual full level.';

  @override
  String get quickDuration => 'Play for a duration';

  @override
  String get quickUntilStopped => 'Until stopped';

  @override
  String get quickEndAt => 'End at a time';

  @override
  String get quickPickTime => 'Choose an end time';

  @override
  String get quickHours => 'Hours';

  @override
  String get quickMinutes => 'Minutes';

  @override
  String get quickChooseSource => 'Choose a Focus bed or an audio file first.';

  @override
  String get quickInvalidDuration =>
      'Enter a duration from 1 minute to 24 hours.';

  @override
  String get quickInvalidEnd =>
      'Choose a valid end time within the next 24 hours.';

  @override
  String get quickStart => 'Start playback';

  @override
  String get quickStartFailed =>
      'Couldn’t start Quick Play. Check the audio and try again.';

  @override
  String quickEndsAt(String time) {
    return 'Ends at $time';
  }

  @override
  String get quickWallTimerHelp => 'The end time stays fixed when you pause.';

  @override
  String get quickPresetPicker => 'Choose a Focus bed or Farfield preset';

  @override
  String get quickPresetSearch => 'Search Focus and Farfield';

  @override
  String quickPresetDownloading(String name, int current, int total) {
    return 'Downloading $name ($current of $total)';
  }

  @override
  String quickPresetVerifying(String name, int current, int total) {
    return 'Verifying $name ($current of $total)…';
  }

  @override
  String get quickPresetDownloadMissing => 'Download missing presets';

  @override
  String quickPresetBatchConfirm(int count, String size) {
    return 'Download $count missing presets? About $size left to transfer. Saved presets are skipped.';
  }

  @override
  String quickPresetBatchSaved(int count) {
    return 'Saved $count presets for offline use.';
  }

  @override
  String quickPresetSaved(String name) {
    return 'Saved for offline use: $name';
  }

  @override
  String quickPresetQueued(String name) {
    return 'Queued: $name';
  }

  @override
  String get quickPresetPaused =>
      'Download paused. Start it again to resume the remaining data.';

  @override
  String get quickPresetForegroundOnly =>
      'Android background downloads are unavailable right now. Keep OCF open to continue.';

  @override
  String get helpQuickPlayDownloads =>
      'Use Download missing presets to see how much data remains before starting. While it downloads, you can keep browsing, play a saved preset, or leave the picker. A brief message appears when the download finishes. On Android, check the download notification if available. If interrupted, choose the preset or Download missing presets again to reuse saved files and partial downloads.';

  @override
  String get quickPresetStorageBusy =>
      'Wait for storage cleanup to finish, then try again.';

  @override
  String get officialSaveQueued => 'Queued for offline';

  @override
  String officialSaveWaiting(int count) {
    return 'Waiting in queue: $count';
  }

  @override
  String get officialSaveQueuedCopy =>
      'This download will wait in the queue. Once it is saved, choose Copy to folder again.';

  @override
  String get officialSavePause => 'Pause download';

  @override
  String get officialSavePaused =>
      'Download paused. Choose Keep offline again to resume.';

  @override
  String get officialSaveBackgroundPaused =>
      'Android paused the background download. Choose Keep offline again to resume.';

  @override
  String smartDownloadAudio(String name) {
    return 'Downloading $name…';
  }

  @override
  String get pfBlockOpener => 'Opener';

  @override
  String get pfBlockSettleIn => 'Settle in';

  @override
  String get pfBlockTransmutationBox => 'Transmutation Box';

  @override
  String get pfBlockRelaxation => 'Relaxation';

  @override
  String get pfBlockFocusTen => 'Focus 10';

  @override
  String get pfBlockResonantTuning => 'Resonant Tuning';

  @override
  String get pfBlockGuidedPractice => 'Guided practice';

  @override
  String get pfBlockOpenFocusEleven => 'Open Focus 11';

  @override
  String get pfBlockFunctionPractice => 'Focus 11: function practice';

  @override
  String get pfBlockReturnToFocusTen => 'Return to Focus 10';

  @override
  String get pfBlockFocusTenRest => 'Focus 10 rest';

  @override
  String get pfBlockEnterFocusTwenty => 'Enter Focus 20';

  @override
  String get pfBlockQuietRepetitions => 'Focus 20: quiet repetitions';

  @override
  String get pfBlockLeaveFocusTwenty => 'Leave Focus 20';

  @override
  String get pfBlockWakingReturn => 'Waking return';

  @override
  String get pfBlockCloser => 'Closer';

  @override
  String get pfBlockFinish => 'Finish';

  @override
  String get pfBlockPremixedPreparation => 'Premixed preparation';

  @override
  String get labsOpenEyesOpen => 'Visualizer';

  @override
  String get labsExitFullScreen => 'Exit full screen';

  @override
  String get labsPauseVisuals => 'Pause visuals';

  @override
  String get labsResumeVisuals => 'Resume visuals';

  @override
  String get labsReduceMotion => 'Reduce Motion is on';

  @override
  String get labsVisualFailed =>
      'Visualizer could not start. Your audio was not changed.';

  @override
  String get labsShowVisualControls => 'Show visual controls';

  @override
  String get labsEnterFullScreen => 'Open full screen';

  @override
  String get labsCloseVisual => 'Close Visualizer';

  @override
  String get labsSelectPreset => 'Choose a visual preset';

  @override
  String get labsPresetSquares => 'Drifting squares';

  @override
  String get labsPresetOrbit => 'Orbital glow';

  @override
  String get labsPresetRibbons => 'Flowing ribbons';

  @override
  String get labsPresetRotation => 'Automatic preset rotation';

  @override
  String get labsRotationOff => 'Off';

  @override
  String labsRotationSeconds(int seconds) {
    return 'Every $seconds seconds';
  }

  @override
  String get offlineEditionRestoreParkedOptions =>
      'Restore paused download options';

  @override
  String get offlineEditionResumeTranscripts => 'Resume transcript download';

  @override
  String get offlineEditionFileActionsQueued =>
      'Copy and Remove are unavailable while downloads are in the queue.';

  @override
  String get offlineEditionQueueSession =>
      'Waiting downloads stay queued while the app is open. After restart only the active edition can resume.';

  @override
  String get offlineEditionQueueAdd => 'Queue download';

  @override
  String get backupChooseDestination => 'Choose save location';

  @override
  String get backupChoosingDestination => 'Opening the save picker…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return 'Backup contains $sessions sessions and $takes reusable voice takes.';
  }

  @override
  String backupSavedAt(String name, String location) {
    return 'Saved and verified $name. Location: $location.';
  }

  @override
  String get timelineBedTransitionLabel => 'Bed transition fade';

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
      'Blends neighboring background beds. Short blocks or limited audio can shorten the fade. Speech, Focus sweeps, and the ending stay unchanged.';

  @override
  String get helpPreviewUpdatesScreenshot =>
      'Android Preview update dialog with exact-version notes and the option to download a verified update.';

  @override
  String get helpPreviewUpdatesCheck =>
      'On the GitHub Android Preview, open Settings → About OCF → App updates and tap Check now. If you installed OCF through Google Play, check for updates there instead.';

  @override
  String get helpPreviewUpdatesPreferences =>
      'Automatic checks and update notices are separate and both start off. If enabled, checks happen about once a day when you open or return to OCF. Notices appear only inside OCF. Check now works even when both switches are off.';

  @override
  String get helpPreviewUpdatesRelease =>
      'The update dialog shows notes for the exact version when available. If Android has not allowed OCF Preview as an install source, the offer shows Open Android install settings before downloading. Grant or decline permission there. Return to OCF; it rechecks permission, and Check permission again is available if needed. Nothing starts automatically. Choose Download verified update when allowed to verify the compatible APK and request installation. On Android 10 or later, Save verified APK to Downloads lets you verify and save the APK instead; Open Downloads opens Files so you can tap it yourself. Android still requires your permission and confirmation. Release history and Open GitHub release remain available.';

  @override
  String get helpPreviewUpdatesKeepData =>
      'Back up and verify your local data first. Update in place with the verified signed Preview APK. If Android will not update the existing app, stop. Do not uninstall it or clear its data. Google Play installations update through Google Play.';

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
    return 'What’s new in $version';
  }

  @override
  String get directUpdateReleaseHistory => 'Release history on GitHub';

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
  String get directInstallStart => 'Download verified update';

  @override
  String get directInstallCancel => 'Cancel download';

  @override
  String get directInstallCancelling => 'Cancelling…';

  @override
  String get directInstallVerifying => 'Verifying the downloaded APK…';

  @override
  String directInstallDownloading(String percent) {
    return 'Downloading update… $percent';
  }

  @override
  String get directInstallConfirmAndroid =>
      'Android will ask you to confirm the update. You can cancel there.';

  @override
  String get directInstallFailed =>
      'Couldn’t prepare this update. Try again or open its GitHub release.';

  @override
  String get directInstallNotAllowed =>
      'Android has not approved OCF Preview as an install source. Nothing was installed. You can open the GitHub release instead.';

  @override
  String get directInstallSaveDownloads => 'Save verified APK to Downloads';

  @override
  String get directInstallSavedDownloads =>
      'Verified APK saved to Downloads. Open Downloads in Files and tap the APK to request the update. Android still requires your confirmation.';

  @override
  String get directInstallOpenDownloads => 'Open Downloads';

  @override
  String get directInstallDownloadsFailed =>
      'Could not open Downloads. Open the Files app and choose Downloads.';

  @override
  String get directInstallCheckingPermission =>
      'Checking Android install permission…';

  @override
  String get directInstallCheckPermission => 'Check permission again';

  @override
  String get directInstallPermissionHint =>
      'In Android settings, allow installs from this source, then return here. Android will still ask you to confirm the update.';

  @override
  String get directInstallOpenSettings => 'Open Android install settings';

  @override
  String get directInstallSourceReady =>
      'Android now allows OCF Preview to request installation. Tap Download verified update to continue.';

  @override
  String get directInstallSettingsFailed =>
      'Couldn’t open Android install settings. You can open the GitHub release instead.';

  @override
  String get directInstallInvalid =>
      'The package did not pass verification. Nothing was installed.';

  @override
  String get directInstallCancelled => 'Update download cancelled.';

  @override
  String get linuxUpdateCheck => 'Check for GitHub preview updates';

  @override
  String get linuxUpdateNone =>
      'No newer compatible GitHub Debian preview was found.';

  @override
  String get linuxUpdateUnavailable =>
      'Couldn\'t check GitHub for updates. Try again later.';

  @override
  String linuxUpdatePrompt(String tag) {
    return 'Download $tag?';
  }

  @override
  String linuxUpdateExplain(String bytes) {
    return 'OCF will download $bytes bytes from GitHub, verify the Debian package, and ask your system installer to open it. GitHub checksums are not independent signatures. Your operating system controls authorization. OCF does not authorize or install the update.';
  }

  @override
  String get linuxUpdateCancel => 'Cancel';

  @override
  String get linuxUpdateDownload => 'Download and open installer';

  @override
  String get linuxUpdateSent =>
      'Sent to the system handler. Finish in your package installer; OCF has not verified installation.';

  @override
  String get linuxUpdateFallback =>
      'The system installer didn\'t open. You can open the verified file manually.';

  @override
  String get linuxUpdateFailed =>
      'Couldn\'t stage and verify the download. Nothing went to the installer. Open the exact GitHub release for a manual download.';

  @override
  String linuxUpdateNotesTitle(String tag) {
    return '$tag release notes (as published on GitHub)';
  }

  @override
  String get linuxUpdateClose => 'Close';

  @override
  String linuxUpdateVersion(String tag, String bytes) {
    return '$tag • $bytes bytes';
  }

  @override
  String get linuxUpdateNotes => 'Read exact release notes';

  @override
  String get linuxUpdateInstall => 'Install this GitHub preview';

  @override
  String get linuxUpdateGitHub => 'Open exact release on GitHub';

  @override
  String get linuxUpdateCopy => 'Copy verified package path';

  @override
  String get linuxUpdateUseFile =>
      'If the installer didn\'t open, use this file with your package manager or download the release manually from GitHub.';

  @override
  String get linuxUpdateHeld =>
      'A verified download is already reserved for this login. Use the existing file if you still have its path, or download manually from GitHub. Signing out clears the temporary download.';

  @override
  String get linuxUpdateCleanup =>
      'Remove the temporary package only after the system installer is closed. Otherwise, the copy remains in user session storage until sign-out.';

  @override
  String get linuxUpdateRemove => 'Remove temporary package';

  @override
  String get linuxUpdateReopen => 'Open verified package again';

  @override
  String get linuxUpdateReopenFailed =>
      'Couldn’t reverify this package for the currently installed preview. Nothing went to the installer.';

  @override
  String get linuxUpdateRemoveFailure =>
      'Couldn\'t remove the temporary package. It remains available for this login.';

  @override
  String timelineBlockClock(String start, String end, String duration) {
    return 'In $start · Out $end · $duration long';
  }

  @override
  String timelineBlockDuration(String duration) {
    return 'Duration $duration';
  }

  @override
  String get timelineSilentBlockHint =>
      'With no audio selected, this is a timed silent block.';

  @override
  String get timelineBackgroundLabel => 'Continuous background sound';

  @override
  String get timelineBackgroundOff => 'None';

  @override
  String get timelineBackgroundWhite => 'White noise';

  @override
  String get timelineBackgroundPink => 'Pink noise';

  @override
  String get timelineBackgroundBrown => 'Brown noise';

  @override
  String get timelineBackgroundHelp =>
      'Plays underneath the entire timeline, including timed blocks with no audio.';

  @override
  String get timelineCueLabel => 'Block transition sound';

  @override
  String get timelineCueOff => 'None';

  @override
  String get timelineCueChime => 'Gentle chime';

  @override
  String get timelineCueGong => 'Soft gong';

  @override
  String get timelineCueHelp =>
      'Sounds when the next block starts to fade in, or at its In time if there is no early fade. No sound at initial playback. Seeking into a sound skips its remainder.';

  @override
  String get timelineCueTimingHint =>
      'Transition sound follows the actual bed join, which can start before In.';

  @override
  String get timelineMixEngineUnsupported =>
      'This audio engine does not support silent blocks, background sounds, or transition sounds.';

  @override
  String get timelineOptionalSounds => 'Optional timeline sounds';

  @override
  String get helpTimelineSounds =>
      'In Create → Timeline → Optional timeline sounds, add continuous white, pink, or brown noise, slow stereo-sweeping pink noise, rain, or ocean surf and choose a chime or gong for transitions. Both are optional and off by default. To make a timed silent block, set a fixed duration and leave the bed and voice empty. If you turn on a continuous background sound, it keeps playing during that block. Rain and ocean use the same bundled sounds as Quick Play and work offline. Bed transition fade blends adjacent backgrounds; Auto keeps the previous fade and short blocks or limited audio can shorten longer fades. Speech, Focus sweeps and the ending stay unchanged. Field recordings (stereo rain and ocean; mono sea) are separate from synthetic rain and ocean. Find creator and CC0 credits in Settings → Open-source licenses. Choose Library, Presets or Choose file for the continuous background; custom files are copied into the Library for the saved timeline. Voice clips accept narration or affirmations, and building-block beds offer official Focus presets.';

  @override
  String get helpTimelineClock =>
      'In and Out show the logical block clock. The transition sound can begin before In if the next bed fades in early. It is not played when the timeline first starts, and seeking into a cue skips the rest of that cue. Playback and FLAC use the same mix.';

  @override
  String get winUpdateCheck => 'Check for Windows updates';

  @override
  String get winUpdateNone => 'No newer Windows setup is available.';

  @override
  String get winUpdateError =>
      'Could not verify the Windows update. Try again or visit the official releases page.';

  @override
  String get winUpdateDownload => 'Download setup';

  @override
  String get winUpdateCopyInstaller => 'Copy installer path';

  @override
  String get winUpdatePathCopied =>
      'Installer path copied. Open it in File Explorer and follow Windows prompts.';

  @override
  String get winUpdateWaiting =>
      'Waiting for Windows. Check the taskbar for a security or Setup prompt and review it there. You can dismiss this dialog and keep using OCF while Windows responds. Do not open a second copy.';

  @override
  String get winUpdateOpen => 'Open Windows setup';

  @override
  String get winUpdateUnsigned =>
      'This installer is unsigned. Its download was checked against the SHA-256 published on GitHub; this is not a publisher signature. Windows may show a security warning. Save your work, then close OCF normally when setup asks. Nothing closes automatically.';

  @override
  String winUpdateNotes(String version) {
    return 'What’s new in $version';
  }

  @override
  String winUpdateVersion(String version) {
    return 'Windows update $version';
  }

  @override
  String get winUpdateHelpTitle => 'Windows Setup updates';

  @override
  String get winUpdateHelpCheck =>
      'In the per-user Windows Setup edition, open Settings → About OCF → Check for Windows updates. Choose whether to download a newer setup. Nothing checks or downloads automatically. Portable ZIP and store editions update through their own channels.';

  @override
  String get winUpdateHelpConsent =>
      'After the download is checked, choose whether to open Setup. The installer is unsigned and Windows may warn you. Save your work and close OCF normally if Setup asks. Cancel if you want to keep using your current version.';

  @override
  String get winUpdateOpenNotes => 'Open release notes';

  @override
  String get translationReportReport => 'Report a translation problem';

  @override
  String get translationReportLabel => 'Provisional community translation';

  @override
  String get translationReportDraftButton => 'Open email draft';

  @override
  String get translationReportDiscordButton => 'Open official OCF Discord';

  @override
  String get translationReportCopyButton => 'Copy template';

  @override
  String get translationReportPrivacy =>
      'Review the template and add your correction in your email or on Discord. The app sends nothing.';

  @override
  String get translationReportEmailFailure =>
      'Could not open email. You can copy the template.';

  @override
  String get translationReportDiscordFailure =>
      'Could not open Discord. You can copy the link shown here.';

  @override
  String get translationReportCopied => 'Template copied.';

  @override
  String get translationReportCopyFailure =>
      'Could not copy the template. You can select the text.';

  @override
  String get translationReportLanguage => 'Language';

  @override
  String get translationReportReference => 'Reference';

  @override
  String get translationReportSurface => 'Surface';

  @override
  String get translationReportVersion => 'App version';

  @override
  String get translationReportUnknown => 'Not available';

  @override
  String get translationReportCorrection => 'Suggested correction';

  @override
  String get labsVisualSource => 'Visual source';

  @override
  String get labsVisualSourceAudio => 'Audio (default)';

  @override
  String get labsVisualSourceIndependent =>
      'Independent signal (silent, not Focus-linked)';

  @override
  String get labsVisualSourceFlow => 'Smooth flow (silent)';

  @override
  String get labsVisualSourceReference =>
      'Focus profile reference (slow, not phase-synced)';

  @override
  String get labsVisualSourceMeasured => 'Measured stereo (experimental)';

  @override
  String get labsMeasuredUnavailable =>
      'Measured analysis is unavailable on this build.';

  @override
  String get labsMeasuredWaiting =>
      'Waiting for four seconds of continuous stereo audio…';

  @override
  String get labsMeasuredAmbiguous =>
      'Uncertain stereo measurement. No measured layer is used.';

  @override
  String get labsMeasuredMultiple =>
      'Several distinct stereo pairs were measured. Choose a layer to follow.';

  @override
  String get labsMeasuredLayerLost =>
      'The selected layer is no longer reliable. Choose a layer again when available.';

  @override
  String get labsMeasuredChooseLayer => 'Choose measured layer';

  @override
  String get labsMeasuredFallback =>
      'Independent visual motion (not measured or Focus-linked).';

  @override
  String get labsMeasuredNoSignal => 'No reliable stereo pair was measured.';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return 'Candidate: left $left Hz, right $right Hz, difference $difference Hz.';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return 'Possible amplitude modulation: $rate Hz.';
  }

  @override
  String get playbackEffectsTitle => 'Audio effect detected';

  @override
  String get playbackEffectsSpatial => 'Spatial Audio is on for this output.';

  @override
  String get playbackEffectsMono => 'Mono Audio is on.';

  @override
  String get playbackEffectsRecommendation =>
      'For OCF, turn these effects off to preserve the original left and right channels.';

  @override
  String get playbackEffectsContinue => 'Play anyway';

  @override
  String get shellNativeAudioUnavailable =>
      'Native audio is unavailable on this build.';

  @override
  String get shellWelcomeChoiceNotSaved =>
      'Could not save your choice. Try again.';

  @override
  String get shellPersonalLearnedWriteFailed =>
      'Could not save learned progress for this function.';

  @override
  String get shellOfficialLearnedWriteFailed =>
      'Could not mark the completed recording learned locally.';

  @override
  String get shellStorageInUse =>
      'OCF storage is already open in another window. Use that window or close it first.';

  @override
  String get shellStorageOpenFailed =>
      'Local audio storage could not be opened.';

  @override
  String get shellDataLocationUnreadable =>
      'The app data location record is unreadable.';

  @override
  String shellDataFolderUnavailable(String path) {
    return 'App data folder unavailable: $path. Reconnect its drive and restart OCF.';
  }

  @override
  String shellDataFolderCopied(String path) {
    return 'App data copied. Your previous folder was kept at $path.';
  }

  @override
  String shellDataFolderSwitchFailed(String path) {
    return 'Could not switch app data folders. OCF is still using $path. Check the destination and restart, or cancel the change.';
  }

  @override
  String get practiceCategoryLettingGo => 'Letting go & beliefs';

  @override
  String get practiceCategorySelfKindness => 'Self-kindness & body respect';

  @override
  String get practiceCategoryConfidence => 'Confidence & boundaries';

  @override
  String get practiceCategoryCalm => 'Calm & steadiness';

  @override
  String get practiceCategoryPurpose => 'Purpose & values';

  @override
  String get practiceCategoryGratitude => 'Gratitude & opportunity';

  @override
  String get practiceCategoryConnection => 'Love & friendship';

  @override
  String get practiceCategoryCreativity => 'Creativity';

  @override
  String get practiceCategoryFollowThrough => 'Motivation & follow-through';

  @override
  String get practiceCategoryLearning => 'Learning & focus';

  @override
  String get practiceCategoryWork => 'Work & teamwork';

  @override
  String get practiceCategoryPerspective => 'Perspective & everyday choices';

  @override
  String get prInvalidDraft =>
      'Enter an affirmation from 1 to 500 characters and a valid category.';

  @override
  String get prLibraryFull => 'The personal affirmation library is full.';

  @override
  String get prNoLongerExists => 'This affirmation no longer exists.';

  @override
  String get prSavedDataUnreadable =>
      'Saved website data is unreadable; nothing changed.';

  @override
  String get prSavedLibraryLimit =>
      'The saved website library has reached its size limit.';

  @override
  String get mrRoutineChanged =>
      'Your routine changed elsewhere. Reopen the editor before saving.';

  @override
  String get mrAffirmationsChanged =>
      'Your morning affirmations changed elsewhere. Reopen the editor before saving.';

  @override
  String get atSavedNotPinned =>
      'Track saved, but it could not be pinned. You can add it from My Morning.';

  @override
  String get atChooseAffirmationRecording => 'Choose an affirmation recording.';

  @override
  String get atChooseSoundBed => 'Choose a sound bed or ambience recording.';

  @override
  String get atRestoreMissingAudio =>
      'Restore the missing audio before saving this session.';

  @override
  String get atIdenticalSession =>
      'An identical saved session already exists. No sessions or shortcuts were changed.';

  @override
  String get atRecipeTooLarge => 'This session recipe is too large.';

  @override
  String get atSessionStorageUnavailable =>
      'Saved session storage is unavailable.';

  @override
  String get atAddBlockBeforeSave => 'Add a block before saving this session.';

  @override
  String get timelineTitle => 'Session timeline';

  @override
  String get timelineDefaultName => 'My timeline';

  @override
  String get timelineChangedBlock =>
      'This block changed. Go back to Library and check the recording again.';

  @override
  String get timelineOpenFailed =>
      'Could not open the saved timeline. The existing file was not changed.';

  @override
  String get timelineNeedBlockNamed => 'Add a block before saving a session.';

  @override
  String get timelineUpdated => 'Saved session updated.';

  @override
  String get timelineNamedSaved =>
      'Named session saved. Add it in My Morning when you want.';

  @override
  String get timelineSaveNamedFailed =>
      'Could not save the named session. Your draft was kept.';

  @override
  String get timelineNeedBlockPlay => 'Add a building block before playing.';

  @override
  String get timelineBlocksSaved =>
      'Building blocks saved. Add them to Play order to listen.';

  @override
  String get timelineDraftSaved =>
      'Timeline and reusable blocks saved on this device.';

  @override
  String get timelineSaveFailed => 'Could not save the timeline.';

  @override
  String get timelineNeedBlockExport =>
      'Add a building block before exporting.';

  @override
  String get timelineCoverNamed =>
      'Cover and name updated. Use Save changes to keep them.';

  @override
  String get timelineCoverWorking =>
      'Cover and name updated. Save timeline to keep them on this device.';

  @override
  String get timelineBlockKept =>
      'Block kept in your library. Add it to Play order to listen.';

  @override
  String get timelineBrowseSaved => 'Browse saved blocks';

  @override
  String timelineVoiceCount(int count) {
    return '$count voice clips';
  }

  @override
  String timelineBlockAdded(String title) {
    return 'Added $title to play order.';
  }

  @override
  String get timelineSetLevels => 'Set timeline levels';

  @override
  String get timelineSetLevelsHelp =>
      'Sets the same level wherever that audio is used in Play order, replacing individual levels. Premixed recordings and saved building blocks are not changed.';

  @override
  String get timelineSetBedLevel => 'Set background bed level';

  @override
  String timelineBedLevel(int number) {
    return 'Background bed: $number%';
  }

  @override
  String get timelineSetVoiceLevel => 'Set voice clip level';

  @override
  String timelineVoiceLevel(int number) {
    return 'Voice clips: $number%';
  }

  @override
  String get timelineApplyLevels => 'Apply levels';

  @override
  String get timelineLevelsNamed =>
      'Play order levels updated. Use Save changes to keep them.';

  @override
  String get timelineLevelsWorking =>
      'Play order levels updated. Save timeline to keep them.';

  @override
  String get timelineAddSavedHint =>
      'Add a saved block to Play order to enable playback.';

  @override
  String get timelineKeepCurrent => 'Keep as current timeline';

  @override
  String get timelineSave => 'Save timeline';

  @override
  String get timelineSaveNamed => 'Save as named session';

  @override
  String get timelinePlay => 'Play timeline';

  @override
  String timelineTemplate(String title) {
    return 'Custom based on $title';
  }

  @override
  String get timelineIntro =>
      'Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.';

  @override
  String get timelineImported =>
      'Imported timeline. Play it without replacing your current draft.';

  @override
  String get timelineCustomCopy =>
      'Custom copy. It starts with this template’s blocks only. Play it without replacing your current draft.';

  @override
  String get timelineName => 'Timeline name';

  @override
  String get timelineLimit => 'Overall time limit (optional)';

  @override
  String get timelineLimitExample => 'For example 15:00';

  @override
  String get timelineLimitHelp => 'Leave blank to play every block in full.';

  @override
  String get timelineEnding => 'Ending';

  @override
  String get timelineNoSignal => 'No extra signal';

  @override
  String get timelineLeaveAsleep => 'Leave asleep';

  @override
  String get timelineWakingSignal => 'Waking C1 signal';

  @override
  String get timelineWakingTail => 'Play waking signal for the last';

  @override
  String get timelineTimeFormat => 'Seconds or minutes:seconds';

  @override
  String get timelineWakingHelp =>
      'For example, 30 or 1:00. The signal fades in and out within the last playable block, without adding time. It does not add spoken instructions.';

  @override
  String get timelineLegacyHelp =>
      'This timeline already has exact timing markers. Keep them or switch to a duration from the end.';

  @override
  String get timelineUseLastDuration => 'Use last-block duration instead';

  @override
  String get timelineWakingReturnComplete => 'Waking return complete';

  @override
  String get timelineCloserStarts => 'First closer word starts';

  @override
  String get timelineCloserEnds => 'Last closer word ends';

  @override
  String get timelineMarkerExample => 'For example 1:35';

  @override
  String get timelinePortability => 'Export timeline or choose cover';

  @override
  String get timelineOrder => 'Play order';

  @override
  String get timelineNoBlocks =>
      'Nothing is queued. Create a block or choose one from your library.';

  @override
  String timelineTotal(String duration) {
    return 'Total before time limit: $duration';
  }

  @override
  String timelineNumberedBlock(int number, String title) {
    return '$number. $title';
  }

  @override
  String timelineMoveUp(int number) {
    return 'Move block $number up';
  }

  @override
  String timelineMoveDown(int number) {
    return 'Move block $number down';
  }

  @override
  String timelineEditBlock(int number) {
    return 'Edit block $number';
  }

  @override
  String timelineRemoveBlock(int number) {
    return 'Remove block $number';
  }

  @override
  String get timelineReusable => 'Reusable building blocks';

  @override
  String get timelineSavedStay =>
      'Saved blocks stay in your library until you choose one.';

  @override
  String get timelineEditsLocal =>
      'Edits here do not change blocks already added to your timeline.';

  @override
  String get timelineNewBlock => 'New building block';

  @override
  String get timelineNoMedia =>
      'Choose an official Focus bed in a new block, or add local audio to your Library.';

  @override
  String timelineEditSaved(String title) {
    return 'Edit saved block $title';
  }

  @override
  String timelineAddedNumber(String title, int number) {
    return 'Added $title as block $number.';
  }

  @override
  String timelineAddSaved(String title) {
    return 'Add $title to play order';
  }

  @override
  String timelineRemoveSaved(String title) {
    return 'Remove saved $title';
  }

  @override
  String get timelineErrorTimingMethod => 'Choose one Waking C1 timing method.';

  @override
  String get timelineErrorMarkerOrder =>
      'Put the closer after the waking return, and its last word after the closer starts.';

  @override
  String get timelineErrorIncomplete => 'The timeline timing is incomplete.';

  @override
  String timelineErrorSweepLength(String title) {
    return '“$title” needs 30 seconds before the join and 4 seconds in the next block for its sweep.';
  }

  @override
  String timelineErrorSweepOverlap(String title) {
    return 'The sweep after “$title” overlaps another sweep or the time limit. Adjust the timeline or turn off the sweep.';
  }

  @override
  String get timelineErrorFinalExit =>
      'Turn off the last block’s exit signal to leave the session asleep.';

  @override
  String timelineErrorExitSweep(String title) {
    return 'The exit signal in “$title” overlaps a stereo sweep.';
  }

  @override
  String timelineErrorExitWaking(String title) {
    return 'The exit signal in “$title” overlaps the session’s waking return.';
  }

  @override
  String get timelineErrorSleepBlock =>
      'The last playable block is Focus 20 sleep. Choose Leave asleep or add an awake ending.';

  @override
  String get timelineErrorWakingSweep =>
      'The waking signal would overlap a stereo sweep. Shorten its duration or turn off the sweep.';

  @override
  String get timelineErrorFinalBlock =>
      'Add a final block for the Waking C1 signal.';

  @override
  String timelineErrorNeedTail(String duration) {
    return 'Waking C1 needs 30 seconds after the last spoken word. Add or allow at least $duration more seconds, or turn the signal off.';
  }

  @override
  String get timelineErrorC1Sleep =>
      'Waking C1 cannot run during or before a Focus 20 sleep block. Put the waking return after that block or choose Leave asleep.';

  @override
  String get timelineErrorC1Sweep =>
      'Waking C1 overlaps a stereo sweep. Adjust the ending timing or turn off that sweep.';

  @override
  String get timelineErrorTooLarge => 'The timeline library is too large.';

  @override
  String get timelineErrorInvalid =>
      'This timeline item has an invalid format.';

  @override
  String get timelineErrorIdentity => 'Invalid Personal Function identity.';

  @override
  String timelinePercent(int number) {
    return '$number%';
  }

  @override
  String get timelineErrorNamedAudio =>
      'Restore the missing audio before saving this session.';

  @override
  String get timelineErrorNamedCover =>
      'Restore the saved cover artwork before editing this session.';

  @override
  String get timelineErrorNamedSize => 'This session recipe is too large.';

  @override
  String get timelineErrorNamedIdentity =>
      'Saved session does not match its ID.';

  @override
  String settingsLocationSemantics(String path) {
    return 'Location: $path';
  }

  @override
  String get reminderCustomEditTitle => 'Edit custom check';

  @override
  String get reminderCustomEditorHelp =>
      'Use a safe check you can do without force or risk. Custom text stays on this device. Android controls whether notification details show on the lock screen.';

  @override
  String get reminderCustomNameLabel => 'Check name';

  @override
  String get reminderCustomPromptLabel => 'What to check';

  @override
  String get reminderCustomUse => 'Use this check';

  @override
  String get reminderCustomInvalid =>
      'Enter a short name and a one-line instruction for your check.';

  @override
  String get backupPrepareSpaceLow =>
      'Not enough free space to prepare this backup. Free up space and try again.';

  @override
  String get backupSelectedSpaceLimit =>
      'The selected backup files exceed the staging limit.';

  @override
  String get backupPrepareSpaceUnavailable =>
      'Could not check space to prepare this backup.';

  @override
  String get backupPrepareSelectedSpaceUnavailable =>
      'Could not check space to prepare the selected backup items.';

  @override
  String get backupRestoreSpaceUnavailable =>
      'Could not check space to restore this backup. Try this review again.';

  @override
  String backupRestoreSpaceRetry(int extraMiB) {
    return 'Not enough free space to restore. Free at least $extraMiB MiB, then retry this review. You do not need to open the backup again.';
  }

  @override
  String get workingMixSaved => 'Mix saved on this device.';

  @override
  String get workingMixTimingInvalid =>
      'Check the spoken clip timing before saving.';

  @override
  String get workingMixSaveFailed => 'Could not save the mix.';

  @override
  String get sessionUiNeedName => 'Enter a session name.';

  @override
  String get sessionUiPickerFile =>
      'The system picker returned an unexpected file.';

  @override
  String get sessionUiCoverImage => 'Cover image';

  @override
  String get sessionUiCoverReady =>
      'Cover ready. Apply it or include it in a session ZIP.';

  @override
  String get sessionUiCoverOpenFailed => 'Could not open that cover image.';

  @override
  String sessionUiCompactExported(String size, String fullSize) {
    return 'Compact session exported: $size instead of $fullSize.';
  }

  @override
  String sessionUiFullExported(String size) {
    return 'Session exported with full sources ($size). No verified smaller copy was available.';
  }

  @override
  String get sessionUiExported => 'Session exported.';

  @override
  String get sessionUiRestoreSources =>
      'Restore every source before exporting the current session.';

  @override
  String get sessionUiZipCoverFailed =>
      'Could not create the cover for this ZIP.';

  @override
  String get sessionUiFileType => 'OCF session';

  @override
  String get sessionUiExportCancelled => 'Export cancelled.';

  @override
  String get sessionUiExportFailed =>
      'Could not finish exporting the session. Check the destination and free space.';

  @override
  String get sessionUiAudioNeedBlock =>
      'Add a block to Play order before exporting audio.';

  @override
  String get sessionUiCoverPrepareFailed =>
      'Could not prepare the session cover.';

  @override
  String get sessionUiFlacType => 'FLAC audio';

  @override
  String get sessionUiAudioCancelled => 'Audio export cancelled.';

  @override
  String get sessionUiNameExists =>
      'A file already has that name. Choose a new name.';

  @override
  String get sessionUiFlacSaved => 'FLAC audio saved.';

  @override
  String get sessionUiAudioSaveFailed => 'Could not save the audio.';

  @override
  String get sessionUiAudioExportFailed =>
      'Could not export the audio. Check the sources and free space.';

  @override
  String get sessionUiImportCancelled => 'Import cancelled.';

  @override
  String get sessionUiChoosePack => 'Choose a session JSON or ZIP.';

  @override
  String sessionUiVerifiedFiles(int count) {
    return '$count verified audio file(s) in this session.';
  }

  @override
  String sessionUiOrderedBlocks(int count) {
    return '$count ordered timeline blocks';
  }

  @override
  String get sessionUiImportedCover => 'Imported session cover';

  @override
  String get sessionUiRelinkSources =>
      'Missing sources. Add matching files in Library to relink them:';

  @override
  String get sessionUiNoAutoPlay =>
      'This will open the session without starting playback.';

  @override
  String get sessionUiImport => 'Import session';

  @override
  String get sessionUiImportFailed =>
      'Could not import this session. Nothing in your library was replaced.';

  @override
  String get sessionUiMixRecipe =>
      'A recipe stores your mix settings. A session ZIP carries the cover and only the audio you choose below.';

  @override
  String get sessionUiTimelineRecipe =>
      'A recipe stores the play order. Include all audio below to play the ZIP offline without the original files.';

  @override
  String get sessionUiSelectedCover => 'Selected session cover';

  @override
  String get sessionUiGeneratedCover => 'Cover: generated from this session';

  @override
  String get sessionUiChooseCover => 'Choose cover image';

  @override
  String get sessionUiWillGenerateCover =>
      'This session will use a generated cover.';

  @override
  String get sessionUiUseGeneratedCover => 'Use generated cover';

  @override
  String get sessionUiApply => 'Apply to current session';

  @override
  String get sessionUiInclude => 'Include this audio in ZIP';

  @override
  String get sessionUiPreferCompact => 'Prefer a smaller session ZIP';

  @override
  String get sessionUiCompactHelp =>
      'Copy only used bed ranges when it preserves playback and saves space. Voice clips and beds that need a full loop stay intact. Leave off to include the full files.';

  @override
  String get sessionUiNeedFullAudio =>
      'Include all session audio to use this option.';

  @override
  String get sessionUiExportJson => 'Export recipe JSON';

  @override
  String get sessionUiExportZip => 'Export session ZIP';

  @override
  String get sessionUiExportFlac => 'Export combined audio (FLAC)';

  @override
  String get sessionUiFlacHelp =>
      'One audio file with the session cover. Use a ZIP to keep the session editable.';

  @override
  String get sessionUiAudioCancelling => 'Cancelling audio export…';

  @override
  String get sessionUiCancelAudio => 'Cancel audio export';

  @override
  String get sessionUiOpenPack => 'Open recipe JSON or session ZIP';

  @override
  String get sessionUiWorking => 'Working on session file';

  @override
  String get sessionUiRendering => 'Rendering combined audio';

  @override
  String get sessionUiSaveSession => 'Save session';

  @override
  String get sessionUiNamedMixFailed =>
      'Could not save the named mix. Your draft was kept.';

  @override
  String get sessionUiMissingToPlay =>
      'Restore the missing audio to play this session.';

  @override
  String get sessionUiSavedMissing => 'This saved session is missing.';

  @override
  String get sessionUiPlayerNotReady =>
      'The player is not ready. Try again in a moment.';

  @override
  String get sessionUiNeedMixSource => 'Add a source before saving this mix.';

  @override
  String get sessionUiProtectedImport =>
      'This session has protected imported files.';

  @override
  String get sessionUiUnsafeRemoval =>
      'This session contains files that could not be safely removed.';

  @override
  String get sessionUiStorageUnavailable =>
      'Saved session storage is unavailable.';

  @override
  String get sessionUiRecipeUnavailable =>
      'Saved session recipe is unavailable.';

  @override
  String get sessionUiUnsupportedRecipe => 'Unsupported OCF session recipe.';

  @override
  String get sessionUiInvalidRecipe => 'Invalid OCF session recipe.';

  @override
  String get sessionUiInvalidZip => 'Invalid or unsupported OCF session ZIP.';

  @override
  String get sessionUiArtworkSize => 'Choose an image smaller than 8 MB.';

  @override
  String get sessionUiArtworkType => 'Choose a PNG or JPEG image under 8 MB.';

  @override
  String get sessionUiSavedMixDuplicate =>
      'An identical saved mix already exists. Change the name or mix settings.';

  @override
  String get mixUiRecorded => 'Recorded bed or complete recording';

  @override
  String get mixUiSpoken => 'Spoken clip';

  @override
  String get mixUiGenerated => 'Background sound';

  @override
  String get mixUiSource => 'Audio source';

  @override
  String mixUiLevel(String amount) {
    return 'Layer level: $amount';
  }

  @override
  String mixUiLevelMuted(String amount) {
    return 'Layer level: $amount (muted)';
  }

  @override
  String mixUiLayerLevel(String layer) {
    return '$layer level';
  }

  @override
  String mixUiMute(String layer) {
    return 'Mute $layer';
  }

  @override
  String mixUiUnmute(String layer) {
    return 'Unmute $layer';
  }

  @override
  String get mixUiOff => 'Off';

  @override
  String get mixUiMissing => 'Missing source';

  @override
  String get mixUiRepeatGap => 'Repeat after gap';

  @override
  String get mixUiLoopWhole => 'Loop whole file';

  @override
  String get mixUiCrossfade => 'Crossfade ambience loop';

  @override
  String get mixUiCrossfadeHelp => 'Blend up to 0.2 seconds at each wrap.';

  @override
  String get mixUiFirstClip => 'First spoken clip after (seconds)';

  @override
  String get mixUiGap => 'Gap after the clip ends (seconds)';

  @override
  String get mixUiSecondsRange => '0 to 86,400 seconds';

  @override
  String get mixUiInvalidSeconds => 'Enter valid seconds.';

  @override
  String get mixUiInstructions =>
      'Add files above and choose a source for each layer. The background sound layer can play noise, rain or ocean surf without replacing your other layers. Complete recordings are not split into stems.';

  @override
  String get mixUiNextMix =>
      'Layer levels apply to the next custom mix you play.';

  @override
  String get mixUiLiveMix =>
      'Layer levels update the playing mix and your draft.';

  @override
  String get mixUiSaveDevice => 'Save mix on this device';

  @override
  String get mixUiWhite => 'white';

  @override
  String get mixUiPink => 'pink';

  @override
  String get mixUiBrown => 'brown';

  @override
  String mixUiPercent(int number) {
    return '$number%';
  }

  @override
  String mixUiPercentSpoken(int number) {
    return '$number percent';
  }

  @override
  String get sessionUiTrimPreview => 'Trim preview';

  @override
  String get sessionUiBedChanged =>
      'The selected bed or saved session changed.';

  @override
  String get officialEnglishRecording => 'Official recording in English';

  @override
  String get projectLinksSourceLabel => 'App source code';

  @override
  String get projectLinksSourceDetails =>
      'Read the code or contribute a change on GitHub.';

  @override
  String get projectLinksIssuesLabel => 'Issues and feature requests';

  @override
  String get projectLinksIssuesDetails =>
      'Report a bug or discuss an improvement for the app.';

  @override
  String get projectLinksDiscordDetails =>
      'Meet other listeners, ask questions, and share ideas.';

  @override
  String get projectLinksBrowserFailed =>
      'Could not open a browser. Copy the link to open it yourself.';

  @override
  String get projectLinksCopied => 'Link copied.';

  @override
  String get projectLinksCopyFailed =>
      'Could not copy the link. The address is shown above.';

  @override
  String get projectLinksReport =>
      'For a bug report, include the app version, what you expected, and what happened. Leave out private recordings and other personal information.';

  @override
  String projectLinksOpen(String label) {
    return 'Open $label';
  }

  @override
  String projectLinksCopy(String label) {
    return 'Copy $label link';
  }

  @override
  String get tourTitle => 'Quick tour';

  @override
  String tourGreeting(String appName) {
    return 'Welcome to $appName';
  }

  @override
  String get tourIntroduction =>
      'Start with an official recording or make a session of your own. There’s no account to create.';

  @override
  String get tourPlayBody =>
      'Browse official recordings, open Favorites for saved recording, timeline and Quick Play shortcuts, or use Quick Play for Focus beds and your own audio, with optional looping and background sounds. Where available, open Visualizer from Now Playing. Keep offline saves a copy for later. Adjust the source and background levels independently. Choose a custom background file or one of the built-in sounds.';

  @override
  String get tourLibraryBody =>
      'Add WAV, FLAC, MP3 or M4A files from your device. Android and Linux also accept compatible OGG files. M4A and OGG are decoded locally into WAV and can use more storage. Reuse recordings in custom sessions or affirmations. Your imported audio and recordings stay on this device.';

  @override
  String get tourCreateBody =>
      'Build a timeline with reusable blocks, optional background sounds, transition sounds, bed fades, an optional end fade, and timed silent blocks. New bed-backed blocks loop by default. Build an editable Focus journey with guided preparation, or create and share your own custom OCF function. A Personal Function template lets you record shared parts once to reuse them.';

  @override
  String get tourSettingsBody =>
      'Choose appearance or app language if available. Manage audio downloads, practice reminders, backups and session exports. GitHub previews can check for updates from About OCF; store installations update through their store.';

  @override
  String get diagAndroidExitInfo =>
      'On Android 11 or later, report review can include recent system-reported OCF exits only since the latest opt-in. No raw traces are included.';

  @override
  String get diagAndroidExitHeading =>
      'Android-reported recent app exits since opt-in:';

  @override
  String get diagAndroidExitNone => 'No matching recent app exits recorded.';

  @override
  String get diagEnable => 'Enable diagnostics';

  @override
  String get diagConsentFailed =>
      'Could not save the diagnostics preference. Collection is off in this session; check storage and try again.';

  @override
  String get diagConsentRevoked =>
      'Diagnostics were turned off. This report is no longer available.';

  @override
  String get timelineEndFadeLabel => 'End-of-timeline fade';

  @override
  String get timelineEndFadeOff => 'Off (existing ending)';

  @override
  String get timelineEndFadeHelp =>
      'Fades the full mix at its natural end. Early time limits keep their existing fade. Leave room after waking signals, Focus sweeps and transition sounds.';

  @override
  String get timelineEndFadeRange =>
      'End fade must be between 1 and 300 seconds.';

  @override
  String get timelineEndFadeLong => 'End fade is longer than the timeline.';

  @override
  String get timelineEndFadeSignalOverlap =>
      'End fade overlaps a waking signal or Focus sweep. Shorten the fade or add a later block.';

  @override
  String get timelineEndFadeTransitionOverlap =>
      'End fade overlaps a transition sound. Shorten the fade or add a later block.';

  @override
  String segBedMeasuredLength(String duration) {
    return 'Included bed duration: $duration';
  }

  @override
  String segBedRemainingLength(String duration) {
    return 'Available from the selected start: $duration';
  }

  @override
  String get segBedHoldLoops => 'The hold exceeds the bed. It will loop.';

  @override
  String get segBedHoldEnds =>
      'The hold exceeds the bed. The bed will end early.';

  @override
  String get segBedCompactExceeds =>
      'This hold exceeds the included compact audio. Restore the full bed or shorten the hold as needed.';

  @override
  String get helpPlayFavorites =>
      'On Play, open Favorites to see official recordings, saved custom timelines and Quick Play favorites together. Use a heart on the official recording or under Create → Saved sessions to add or remove a favorite. Opening a favorite reviews its details; it never starts playback or changes your working timeline. Favorites stay on this device and travel with the relevant backup categories.';

  @override
  String get helpTelevisionTitle => 'Android TV and Google TV';

  @override
  String get helpTelevisionNavigation =>
      'On a compatible Android TV or Google TV device, use your remote’s arrow buttons to highlight controls and the center/select button to activate them. Up and Down move between controls; Left and Right adjust a focused volume or playback-position slider. Back returns to the previous screen. If the optional fullscreen Visualizer hides its controls, press an arrow or Select to show them.';

  @override
  String get helpTelevisionStorage =>
      'Use Play for official recordings and Quick Play, and Library for saved items. Download the recordings or Focus beds you want while connected, then use the saved audio offline. Some TVs have no system file picker or microphone. File import, backup file selection and recording depend on those device capabilities; saved or downloaded audio remains available for playback. Use stereo headphones or earbuds if supported by your TV, and run Stereo check before practice. An iPhone/iPad installation is not an Apple TV app.';

  @override
  String get helpTimelineEndFade =>
      'End-of-timeline fade gently fades the full mix at natural completion. Early time limits keep their existing fade. Leave room after waking signals, Focus sweeps and transition sounds. New bed-backed blocks loop by default; the editor shows the included and available duration from the selected start, so you can decide whether to loop or let the bed end. Saved choices remain unchanged.';

  @override
  String get timelineLinkedEditor => 'Linked block editor';

  @override
  String get timelineLinkedConvertHelp =>
      'Convert this timeline to linked definitions and placements? Existing blocks stay independent; add linked uses deliberately. Nothing is saved until you save the timeline.';

  @override
  String get timelineLinkedContinue => 'Continue';

  @override
  String get timelineLinkedActive =>
      'Linked mode is active. Edit content, occurrence timing and joins in the linked block editor.';

  @override
  String get timelineLinkedEditContent => 'Edit shared content';

  @override
  String timelineLinkedSharedEdit(int count) {
    return 'This definition has $count linked uses. Editing its content changes all of them; make an independent copy to edit only one.';
  }

  @override
  String get timelineLinkedCopyPreset => 'Copy saved block definition';

  @override
  String get timelineLinkedOrderChange => 'Changing the play order';

  @override
  String timelineLinkedRemoveJoins(int count) {
    return 'This change removes $count joins whose placements are no longer adjacent. They will not move to another pair automatically.';
  }

  @override
  String get timelineLinkedKeep => 'Keep linked arrangement';

  @override
  String get timelineLinkedHelp =>
      'Definitions hold content. Each linked occurrence has its own length and exit signal; each adjacent pair has its own transition, fade and Focus sweep.';

  @override
  String get timelineLinkedDefinitions => 'Block definitions';

  @override
  String get timelineLinkedNewDefinition => 'New reusable definition';

  @override
  String timelineLinkedUses(int count) {
    return 'Linked uses: $count';
  }

  @override
  String get timelineLinkedAddOccurrence => 'Add linked occurrence';

  @override
  String get timelineLinkedDeleteDefinition => 'Delete unused definition';

  @override
  String get timelineLinkedEditTiming => 'Edit occurrence timing';

  @override
  String get timelineLinkedClone => 'Make independent copy';

  @override
  String timelineLinkedJoinTo(String title) {
    return 'Join to $title';
  }

  @override
  String get timelineLinkedEditJoin => 'Edit join';

  @override
  String get timelineLinkedInherit => 'Use timeline default';

  @override
  String get timelineLinkedExplicitFade => 'Specific fade length';

  @override
  String get timelineLinkedFadeRange =>
      '0.25 to 10 seconds. Auto uses the existing join behavior.';

  @override
  String get helpLinkedTimeline =>
      'Open Linked block editor in Create → Timeline. Existing blocks remain independent when converted. Add linked occurrences to reuse content with different lengths, and make an independent copy before changing just one use. Joins apply only to their ordered adjacent pair; reordering may remove a join after confirmation. New bed-backed blocks loop by default; existing choices stay unchanged. Save the timeline to keep the arrangement, or export a portable session; older apps cannot read linked arrangements.';

  @override
  String get timelineLinkedKeepTiming => 'Keep timing';

  @override
  String get timelineLinkedKeepJoin => 'Keep join';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => 'Correct the highlighted fields first.';

  @override
  String get fjLocalBed => 'User-owned bed';

  @override
  String get fjOperationFailed => 'Could not complete this journey operation.';

  @override
  String get fjPreparationFailed =>
      'Could not prepare this component. Select or record local narration.';

  @override
  String get fjInvalidTime => 'Enter a valid duration in seconds.';

  @override
  String get fjChoose => 'Choose';

  @override
  String get fjPreparationChoice => 'Preparation choice';

  @override
  String get fjPreparationMode => 'Preparation mode';

  @override
  String get fjGuided => 'Guided narration';

  @override
  String get fjSilent => 'Silent interval';

  @override
  String get fjResolveShared => 'Set up exact shared narration';

  @override
  String get fjSharedUnavailable =>
      'No admitted shared source for this option and language. Select or record local narration.';

  @override
  String get fjRecordLocal => 'Record local narration';

  @override
  String get fjNeedsNarration =>
      'Choose or record narration for this component.';

  @override
  String get fjMissingNarration => 'Selected narration is missing';

  @override
  String get fjLocalNarration => 'Select or replace local narration';

  @override
  String get fjGuidedDuration =>
      'Duration in seconds (blank follows narration)';

  @override
  String get fjDurationSeconds => 'Duration in seconds';

  @override
  String get fjNotSaved => 'not saved locally';

  @override
  String get fjUnavailableBed => 'Selected bed is unavailable';

  @override
  String get fjMoveEarlier => 'Move earlier';

  @override
  String get fjMoveLater => 'Move later';

  @override
  String get fjRemoveHold => 'Remove hold';

  @override
  String get fjLevel => 'Focus level';

  @override
  String get fjSleep20 => 'Explicit Focus 20 sleep hold; no Focus bed.';

  @override
  String get fjNoCatalogBed =>
      'No pinned bed for this level. Select a user-owned bed or change the level.';

  @override
  String get fjBed => 'Exact bed or variant';

  @override
  String get fjExperimentalAccept => 'I choose this experimental profile.';

  @override
  String get fjBedGain => 'Bed volume';

  @override
  String get fjSweep => 'Stereo motion to next hold';

  @override
  String get fjSweepEligibility =>
      'Optional directional stereo motion, independent of the bed. Requires sufficient transition time.';

  @override
  String get fjHoldSeconds => 'Hold duration in seconds';

  @override
  String get fjLimit => 'Overall limit in seconds (zero uses full journey)';

  @override
  String get fjFade => 'Bed transition seconds (blank uses Auto)';

  @override
  String get fjBackground => 'Background ambience';

  @override
  String get fjNone => 'None';

  @override
  String get fjTransitionCue => 'Transition onset cue';

  @override
  String get fjEnding => 'Ending';

  @override
  String get fjEndingUnchanged => 'No added waking signal';

  @override
  String get fjLeaveAsleep => 'Leave asleep';

  @override
  String get fjWakeC1 => 'Wake with C1';

  @override
  String get fjWakingSeconds => 'Waking signal duration in seconds';

  @override
  String get fjTitle => 'Build a Focus journey';

  @override
  String get fjName => 'Journey name';

  @override
  String get fjNameRequired => 'Enter a journey name.';

  @override
  String get fjPreparation => 'Preparation';

  @override
  String get fjPreparationHelp =>
      'Full guided preparation is the starting choice. Select actual narration or explicitly customize each component.';

  @override
  String get fjProgression => 'Unguided Focus progression';

  @override
  String get fjTarget => 'Target Focus level';

  @override
  String get fjUseProgression => 'Use suggested progression';

  @override
  String get fjAddHold => 'Add hold';

  @override
  String get fjCustomLevel => 'User-defined hold level (1–99)';

  @override
  String get fjAddCustomHold => 'Add user-defined hold';

  @override
  String get fjSaveDraft => 'Save editable draft';

  @override
  String get fjReview => 'Review journey';

  @override
  String get fjReviewReady => 'Reviewed timeline is ready.';

  @override
  String get fjSecondsUnit => 's';

  @override
  String get fjTotal => 'Playable duration';

  @override
  String get fjContinue => 'Continue with reviewed timeline';

  @override
  String get fjPartBodyComfort => 'Settle in';

  @override
  String get fjPartPreparation => 'Transmutation Box';

  @override
  String get fjPartRelaxation => 'Relaxation';

  @override
  String get fjPartResonantTuning => 'Resonant Tuning';

  @override
  String get fjPartEnergyBall => 'Energy Ball';

  @override
  String get fjPartFocusTen => 'Focus 10 entry';

  @override
  String get fjOptionFull => 'Full';

  @override
  String get fjOptionShort => 'Short';

  @override
  String get fjOptionReminder => 'Reminder';

  @override
  String get fjOptionOff => 'Omit';

  @override
  String get fjBackgroundWhite => 'White noise';

  @override
  String get fjBackgroundPink => 'Pink noise';

  @override
  String get fjBackgroundBrown => 'Brown noise';

  @override
  String get fjBackgroundRain => 'Rain';

  @override
  String get fjBackgroundOcean => 'Ocean';

  @override
  String get fjCueChime => 'Chime';

  @override
  String get fjCueGong => 'Gong';

  @override
  String get fjJourneysTitle => 'Focus journeys';

  @override
  String get fjNewJourney => 'New Focus journey';

  @override
  String get fjImportJourney => 'Import editable journey';

  @override
  String get fjExportJourney => 'Export editable recipe';

  @override
  String get fjRemoveJourney => 'Delete saved journey';

  @override
  String get fjConfirmRemove =>
      'Delete only this editable draft? Its audio and saved timelines will remain.';

  @override
  String get fjEmptyJourneys => 'No editable Focus journeys saved yet.';

  @override
  String get fjSaveImported => 'Save imported draft';

  @override
  String get fjImportReview =>
      'Review the imported preparation and Focus order. Local audio must be available and verified before review or playback.';

  @override
  String get fjLocalReferencesOnly =>
      'The editable JSON contains choices and audio references only. It does not include audio or start playback.';

  @override
  String get fjSaved => 'Editable journey saved.';

  @override
  String get fjExported => 'Editable recipe exported.';

  @override
  String get fjCancelled => 'Operation cancelled.';

  @override
  String get fjInvalidRecipe =>
      'Could not read or save this editable journey recipe.';

  @override
  String get fjSourceVerificationFailed =>
      'An audio source is missing or has changed. Restore the exact local source before continuing.';

  @override
  String get fjSharedChoiceUnavailable =>
      'The exact shared takes are not ready. Record the missing prompts or select local narration.';

  @override
  String get fjReviewInvalid =>
      'Check the selected local audio, exact shared takes, hold durations, transitions and ending before reviewing.';

  @override
  String fjMissingBed(int level) {
    return 'Choose the exact Focus $level bed before playing. No fallback bed is substituted.';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return 'Choose or record actual narration for $part, or explicitly select silence or omit it.';
  }

  @override
  String get fjFileType => 'OCF Focus journey recipe';

  @override
  String get fjCueAllJoins =>
      'The selected cue sounds at timeline block joins, including preparation.';

  @override
  String get cfTitle => 'Create a custom OCF function';

  @override
  String get cfShelf => 'Custom OCF functions';

  @override
  String get cfNew => 'New custom function';

  @override
  String get cfImport => 'Import function recipe';

  @override
  String get cfExport => 'Export function recipe';

  @override
  String get cfEmpty => 'No saved custom functions yet.';

  @override
  String get cfCommunity => 'Custom/community function, not official OCF.';

  @override
  String get cfTextOnly =>
      'A recipe contains your exact wording and cues, not recordings, local paths, or official learning status. Review before sharing.';

  @override
  String get cfSourceUnavailable =>
      'The exact starter for this script language or revision is not available. You can review or export the text recipe; recording remains unavailable.';

  @override
  String get cfSaveRevision => 'Save this new revision separately';

  @override
  String get cfAlreadySaved => 'This exact revision is already saved.';

  @override
  String get cfRevisionNotice =>
      'This function has another saved revision. Saving this one keeps the existing revisions.';

  @override
  String get cfRecipeSaved => 'Function recipe saved.';

  @override
  String get cfRecipeExported => 'Function recipe exported.';

  @override
  String get cfFileType => 'OCF custom function JSON recipe';

  @override
  String get cfEdit => 'Edit function wording';

  @override
  String get cfPrepare => 'Prepare custom function recordings';

  @override
  String get cfReview => 'Review function';

  @override
  String get cfName => 'Function name';

  @override
  String get cfDescription => 'Description (optional)';

  @override
  String get cfCues => 'Function cues';

  @override
  String get cfAddCue => 'Add cue';

  @override
  String get cfRemoveCue => 'Remove cue';

  @override
  String get cfCueRole => 'Cue purpose or role';

  @override
  String get cfDisplayCue => 'Displayed cue';

  @override
  String get cfSpokenCue => 'Spoken cue';

  @override
  String get cfPronunciation => 'Pronunciation (optional)';

  @override
  String get cfUsedIn => 'Used in these sections';

  @override
  String get cfOrderedSections => 'Default ordered session blocks';

  @override
  String get cfSave => 'Save function recipe';

  @override
  String get cfInvalidDraft =>
      'Check the name, all three scripts and the cue fields and references.';

  @override
  String get cfFileFailed =>
      'Could not open, verify or export this function recipe. Saved recipes were not changed.';

  @override
  String get cfSaveBeforeRecording =>
      'Save the reviewed function recipe before recording any parts.';

  @override
  String get cfInvalidTake => 'Recording missing or could not be verified';

  @override
  String get cfRefresh => 'Refresh recordings';

  @override
  String get cfSaveFailed => 'Could not save the function revision.';

  @override
  String get cfReadOnly => 'Review recipe text';

  @override
  String get cfScriptLanguage => 'Script language';

  @override
  String get cfImportReview =>
      'Review the exact script, source revision and cues before saving. Import never starts playback.';

  @override
  String get cfPreparationDefault => 'Use the standard guided preparation';

  @override
  String get cfPreparationCustom =>
      'Customize preparation for this assembled session';

  @override
  String get cfPreparationHelp =>
      'Changes replace, rather than repeat, the default preparation. The opener, body and closer remain unchanged.';

  @override
  String get cfPrepReview => 'Review preparation';

  @override
  String get cfPrepReady => 'Verified preparation is ready.';

  @override
  String get cfPrepUse => 'Use reviewed preparation';

  @override
  String get cfPrepSessionOnly =>
      'This choice affects the assembled session only; the shared text recipe retains the standard starter. Keep the Focus 10 entry guided.';

  @override
  String get cfHelpTemplates =>
      'In Create, choose Create a custom OCF function to supply a name, opener, body, closer and cues. Review the default blocks, save the text recipe, and record the required words. Shared wording may reuse exact accepted takes. Prepare the standard guidance or explicitly customize it for the assembled session, choose local Focus 10 and 11 beds and an ending, then review in Timeline. Custom functions are independent of official learning. Export or import the reviewed text recipe from the custom function shelf; audio and the compiled session use separate existing export options.';

  @override
  String get fjHelpTemplates =>
      'In Create, choose Build a Focus journey. Start with full guided preparation, adjust each component, then choose an ordered succession of unguided Focus holds and durations. Exact local narration and beds must be available before review. Unsupported levels require an explicit user-owned bed; another level is never substituted. Save editable journeys, review and import or export recipe JSON from their shelf. Continue from a reviewed journey to the ordinary Timeline editor. User-directed stereo motion works with any selected bed; it is not a verified frequency transition. Matching downloaded catalog beds can be selected as catalog presets after exact identity review. Guided preparation follows the selected narration length by default; choose a fixed duration deliberately or use Fit duration to voice to return to automatic timing. An ascending hold can include optional count-up narration and quiet counting time before its transition or stereo sweep. Record or select the narration; the editable prompt does not generate audio. A hold cannot use both the count-up prompt and an interval reminder. New guided preparation blocks preselect the exact Focus 10 bed: the numbered source or the sole exact variant already available locally; remove or replace it as desired. Record local narration with the actual words and separate pacing guidance. Energy Ball is the OCF heart-centered preparation, distinct from REBAL. Journey recordings are narration, not affirmations.';

  @override
  String get fjPreparationBed => 'Preparation sound bed';

  @override
  String get fjPreparationBedHelp =>
      'Optional: a pinned Focus bed sets its verified level. A user-owned bed has no verified Focus level. The bed loops beneath narration.';

  @override
  String get fjPickNarrationFile => 'Choose narration audio file';

  @override
  String get fjPickBedFile => 'Choose sound bed audio file';

  @override
  String get fjPreparationFileHelp =>
      'Selected audio files are copied into the Library so saved sessions can reopen and export.';

  @override
  String get fjBedSources => 'Library / Focus presets';

  @override
  String get fjNarrationLibrary => 'Choose narration from Library';

  @override
  String get fjSweepNoAwakeJoin => 'A sweep needs a next hold.';

  @override
  String get fjSweepShortJoin =>
      'A sweep needs 30 seconds before the join and 4 seconds in the next hold.';

  @override
  String get fjSweepOverlap =>
      'This sweep overlaps the previous sweep. Extend the hold or use a regular transition.';

  @override
  String get fjSweepReviewBlocked =>
      'Review paused: fix the highlighted stereo sweep choices or use regular transitions.';

  @override
  String get fjUseRegularTransition => 'Use regular transition';

  @override
  String get fjUseRegularTransitions =>
      'Use regular transitions for incompatible sweeps';

  @override
  String get fjUseVerifiedPreset =>
      'Use matching catalog preset (verified on review)';

  @override
  String get fjPrepDurationFit =>
      'Increase this preparation duration or leave it blank to follow narration.';

  @override
  String get fjHoldReviewSource =>
      'Check this hold’s selected bed, level, duration and sweep.';

  @override
  String get segUserSweep => 'User stereo motion';

  @override
  String get segUserSweepOff => 'Off';

  @override
  String get segUserSweepUp => 'Upward motion';

  @override
  String get segUserSweepDown => 'Downward motion';

  @override
  String get segUserSweepHelp =>
      'Optional directional stereo texture, independent of selected audio. Not a verified frequency transition. Starts 30 seconds before the join and fades out in the first 4 seconds of the next block.';

  @override
  String get fjMatchingCatalogAudio => 'Matching catalog audio';

  @override
  String get fjLegacySelected => 'Previously selected';

  @override
  String get fjLegacySourceHelp =>
      'This existing selection is kept, but is not offered for new choices in this field. Replace it or remove it if it is not intended.';

  @override
  String get fjClearNarration => 'Remove selected narration';

  @override
  String get fjClearBed => 'Remove selected bed';

  @override
  String get audioSourceLibrary => 'Library';

  @override
  String get audioSourcePresets => 'Presets';

  @override
  String get audioSourceFile => 'File';

  @override
  String get audioSourceChooseFile => 'Choose file';

  @override
  String get audioSourceNone => 'None (no audio)';

  @override
  String get audioSourceNotSelected => 'No audio selected';

  @override
  String get audioSourceLoading => 'Opening audio…';

  @override
  String get audioImportValidating => 'Validating source…';

  @override
  String get audioImportDecoding => 'Decoding audio locally…';

  @override
  String get audioImportVerifying => 'Verifying decoded audio…';

  @override
  String get audioImportSaving => 'Saving to Library…';

  @override
  String get audioImportStorage =>
      'Not enough storage for the decoded audio. Free some space and try again. Your previous selection was kept.';

  @override
  String get audioImportRoleMismatch =>
      'This audio already exists in Library with a different role. Choose audio for the requested role; the existing copy was kept.';

  @override
  String get audioImportCancelling => 'Cancelling audio import…';

  @override
  String audioImportBytes(int amount) {
    return 'Processed $amount MiB';
  }

  @override
  String get audioSourceFailed =>
      'Could not open the audio. The previous selection was kept.';

  @override
  String get audioSourceUnavailable =>
      'No compatible audio source is available.';

  @override
  String get audioSourceReplace => 'Replace audio';

  @override
  String get audioSourceRemove => 'Remove audio';

  @override
  String get managedSourceImportHelp =>
      'Choosing a file or recorded preset here keeps a local copy in Library, even if you cancel editing afterward. Long compressed files show local processing progress and can be cancelled. The same original audio and role reuse the verified managed copy; no need to decode it again.';

  @override
  String get localSourceTemporaryHelp =>
      'Choose file plays audio temporarily without adding it to Library. The file selection is cleared when playback starts.';

  @override
  String segUserSweepNextInvalid(String block) {
    return 'For the stereo motion after “$block”, add a following block or turn off its stereo motion.';
  }

  @override
  String get reminderAppleInstruction =>
      'On Apple devices, notifications show only a general practice reminder. Tap one to open your selected checks in OCF.';

  @override
  String get reminderAppleBedtimeHelp =>
      'Optional short tones in your chosen clock window. OCF does not detect sleep. Focus, notification settings and system volume still apply. The operating system may delay or skip a cue.';

  @override
  String get reminderApplePreviewPolicy =>
      'Samples use the current audio output. Scheduled cues use Apple notification and sound settings.';

  @override
  String get reminderAppleDreamHelp =>
      'One scheduled notification with a short tone. Focus and notification settings still apply; exact timing and sound are not guaranteed.';

  @override
  String get reminderAppleSchedule =>
      'Daily, hourly and bedtime schedules repeat on the device clock. Random checks use a limited queue (up to 60 total requests); open OCF regularly to refill it. Notifications can arrive while OCF is closed, subject to system settings.';

  @override
  String get reminderAppleCustomUnsupported =>
      'Custom bedtime audio cannot yet be scheduled on Apple. This imported setup has not been applied; the backup and your saved reminders are unchanged.';

  @override
  String get reminderLinuxInstruction =>
      'Linux notifications show a general practice reminder. When the desktop supports actions, tap it to open your selected checks in OCF.';

  @override
  String get reminderLinuxBedtimeHelp =>
      'Optional short reminders in your chosen clock window. OCF does not detect sleep. The desktop may ignore the selected sound or delay or skip a reminder.';

  @override
  String get reminderLinuxPreviewPolicy =>
      'Tone samples use your current audio output if the local sound utility is available. The desktop notification service decides whether scheduled reminders play a sound.';

  @override
  String get reminderLinuxDreamHelp =>
      'One scheduled notification at the chosen time. Timing and sound are controlled by the desktop, and alerts may be missed while logged out, asleep or powered off.';

  @override
  String get reminderLinuxSchedule =>
      'Daily, hourly and bedtime schedules repeat using the local clock. Random checks use a limited queue (up to 60 total requests); open OCF regularly to refill it. Delivery requires a running user session with a notification service.';

  @override
  String get reminderLinuxCustomUnsupported =>
      'Custom bedtime audio cannot yet be scheduled on Linux. This imported setup has not been applied; the backup and saved reminders are unchanged.';

  @override
  String get reminderLinuxOptIn =>
      'Saving enabled reminders creates local systemd user timers. OCF does not need to stay open. Disable all reminders and save to remove its timers, including before uninstalling. No administrator access or network is used.';

  @override
  String get reminderChecksOnOpen => 'Checks when opening a reminder';

  @override
  String get reminderWindowsUnavailable =>
      'Practice reminders need the installed, notification-registered Windows Setup build and an available Windows notification service. Portable copies do not register reminders.';

  @override
  String get reminderWindowsInstruction =>
      'Windows notifications show a general practice reminder. Tap it to open the corresponding practice page and your chosen checks.';

  @override
  String get reminderWindowsBedtimeHelp =>
      'Optional short reminders in the selected clock window. OCF does not detect sleep. Windows may delay or skip an alert according to power, Focus and notification settings.';

  @override
  String get reminderWindowsTone =>
      'Windows determines notification sound. OCF’s bundled and custom tones are not used for Windows delivery; the saved tone choice is retained for portable settings.';

  @override
  String get reminderWindowsDreamHelp =>
      'One scheduled Windows notification at the chosen time. Sound and delivery are controlled by the system, and may be missed while the computer is off.';

  @override
  String get reminderWindowsSchedule =>
      'Windows schedules a finite queue of up to 18 days, plus a one-time dream reminder up to 30 days. Open OCF regularly to refresh it. Notifications may arrive while OCF is closed; Windows can discard alerts if the computer was off beyond its delivery window. If notifications are blocked, enable OCF in Windows notification settings, then save again.';

  @override
  String get reminderWindowsCustomUnsupported =>
      'Custom bedtime audio cannot yet be scheduled on Windows. This imported setup has not been applied; the backup and saved reminders are unchanged.';

  @override
  String get reminderWindowsSaving =>
      'Saving Windows reminders. A large schedule can take a minute or longer. Wait for the result before saving again.';

  @override
  String get reminderLibraryToneHelp =>
      'Choose a short standalone Library ambience or complete recording (0.05–8 seconds, up to 2 MiB), a bundled tone, or a compatible WAV, MP3, FLAC, M4A or OGG file. Accepted narration takes, Focus beds and packed media are not eligible Library sources. OCF prepares a gentle local copy for the cue; Library audio stays unchanged. Preview does not enable reminders; save to apply.';

  @override
  String get reminderLibraryToneEmpty =>
      'No compatible short clip in Library. You can use a preset or choose a file instead.';

  @override
  String get reminderBedtimePresetOnly =>
      'This platform supports the bundled bedtime tones only. Custom Library sounds and files cannot be scheduled here.';

  @override
  String get reminderLinuxSessionUnavailable =>
      'The standard user-session notification bus is unavailable. New schedules cannot be saved. If the user manager is running, disable all reminders and save to remove existing OCF timers.';

  @override
  String get fjCountTitle => 'Count-up narration before the transition';

  @override
  String get fjCountHelp =>
      'Optional personal narration and quiet counting time add to this hold. The bed continues; the transition follows the counting time.';

  @override
  String get fjCountWording => 'Reading prompt (editable; no generated audio)';

  @override
  String get fjCountWait => 'Quiet counting time (seconds)';

  @override
  String get fjCountPairChanged =>
      'This count prompt no longer matches the transition. Turn it off and set it up again.';

  @override
  String get fjCountIntervalConflict =>
      'Turn off the interval reminder or the count prompt for this hold.';

  @override
  String get fjCountMissing =>
      'Choose or record ordinary local narration for this count prompt.';

  @override
  String get fjCountTooShort =>
      'Extend this hold so the count prompt fits between transitions.';

  @override
  String get fjCountAdded => 'Added time';

  @override
  String fjCountPrompt(int from, int to) {
    return 'Please count slowly from $from to $to.';
  }

  @override
  String get fjRecordPreparationPacing =>
      'Recording guidance (do not read): Read at your own comfortable pace and pause between paragraphs. The words below are for your own local recording, not an official audio track.';

  @override
  String get fjRecordCountPacing =>
      'Recording guidance (do not read): Say each number slowly with a comfortable pause.';

  @override
  String get fjRecordTuningPacing =>
      'Recording guidance (do not read): Leave time for comfortable breathing or humming between the opening and closing paragraphs.';

  @override
  String get fjRecordNoSource =>
      'No authored reading is available for this language and option. Record your own narration instead; no source wording is implied.';

  @override
  String get fjRecordRoleConflict =>
      'This exact audio already has another role in your Library. Your draft is kept. Record a new take rather than changing the existing clip.';

  @override
  String get directUpdateHistoryIncomplete =>
      'Complete update history is unavailable; showing available release notes only.';

  @override
  String get directUpdateOtherNotes => 'Maintenance and repeated release notes';

  @override
  String get clRecentChanges => 'Recent user-facing changes';

  @override
  String directUpdateChangesSince(String version) {
    return 'Changes since $version';
  }
}
