// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('pt'),
    Locale('pt', 'BR'),
  ];

  /// Main navigation tab for choosing audio to listen to, not a transport button.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get tabPlay;

  /// No description provided for @tabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// Main navigation tab for creating sessions, recordings, and mixes.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get tabCreate;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @listenHeading.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listenHeading;

  /// No description provided for @listenDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose an official OCF recording and start listening.'**
  String get listenDescription;

  /// No description provided for @checkStereo.
  ///
  /// In en, this message translates to:
  /// **'Check left and right audio'**
  String get checkStereo;

  /// No description provided for @hideStereoTip.
  ///
  /// In en, this message translates to:
  /// **'Hide stereo tip'**
  String get hideStereoTip;

  /// No description provided for @browseOfficial.
  ///
  /// In en, this message translates to:
  /// **'Browse official recordings'**
  String get browseOfficial;

  /// No description provided for @playTabPaths.
  ///
  /// In en, this message translates to:
  /// **'Use Library for audio you added, or Create to build a custom session.'**
  String get playTabPaths;

  /// No description provided for @personalPractice.
  ///
  /// In en, this message translates to:
  /// **'Personal practice'**
  String get personalPractice;

  /// No description provided for @affirmations.
  ///
  /// In en, this message translates to:
  /// **'Affirmations'**
  String get affirmations;

  /// Name of the personal morning practice dashboard.
  ///
  /// In en, this message translates to:
  /// **'My Morning'**
  String get myMorning;

  /// No description provided for @newToOcf.
  ///
  /// In en, this message translates to:
  /// **'New to OCF?'**
  String get newToOcf;

  /// No description provided for @quickTourDescription.
  ///
  /// In en, this message translates to:
  /// **'See where to listen, create and change settings.'**
  String get quickTourDescription;

  /// No description provided for @takeQuickTour.
  ///
  /// In en, this message translates to:
  /// **'Take a quick tour'**
  String get takeQuickTour;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @realityChecks.
  ///
  /// In en, this message translates to:
  /// **'Reality checks'**
  String get realityChecks;

  /// No description provided for @addAudio.
  ///
  /// In en, this message translates to:
  /// **'Add WAV, FLAC, or MP3'**
  String get addAudio;

  /// No description provided for @trimAudio.
  ///
  /// In en, this message translates to:
  /// **'Open audio to trim'**
  String get trimAudio;

  /// No description provided for @addSyntheticReference.
  ///
  /// In en, this message translates to:
  /// **'Add synthetic stereo reference'**
  String get addSyntheticReference;

  /// Label for the library of project-published official audio.
  ///
  /// In en, this message translates to:
  /// **'Official OCF audio'**
  String get officialAudio;

  /// No description provided for @templateRecordings.
  ///
  /// In en, this message translates to:
  /// **'Template recordings'**
  String get templateRecordings;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your imported or recorded audio appears here.'**
  String get libraryEmpty;

  /// No description provided for @createDescription.
  ///
  /// In en, this message translates to:
  /// **'Mix a sound bed with your own audio, build a timeline, or open a saved session.'**
  String get createDescription;

  /// No description provided for @customMix.
  ///
  /// In en, this message translates to:
  /// **'Custom mix'**
  String get customMix;

  /// No description provided for @buildMix.
  ///
  /// In en, this message translates to:
  /// **'Build a custom mix'**
  String get buildMix;

  /// No description provided for @buildTimeline.
  ///
  /// In en, this message translates to:
  /// **'Build a session timeline'**
  String get buildTimeline;

  /// No description provided for @playLocal.
  ///
  /// In en, this message translates to:
  /// **'Play local audio or noise'**
  String get playLocal;

  /// No description provided for @buildPersonalFunction.
  ///
  /// In en, this message translates to:
  /// **'Build a Personal Function'**
  String get buildPersonalFunction;

  /// No description provided for @spanishRecordingPreview.
  ///
  /// In en, this message translates to:
  /// **'Record Nutricia in Spanish (preview)'**
  String get spanishRecordingPreview;

  /// No description provided for @spanishRecordingPreviewDetail.
  ///
  /// In en, this message translates to:
  /// **'Provisional Spanish prompts for your own recordings. This preview uses the default waking ending and includes no official Spanish audio.'**
  String get spanishRecordingPreviewDetail;

  /// No description provided for @sharedVoice.
  ///
  /// In en, this message translates to:
  /// **'Set up shared voice'**
  String get sharedVoice;

  /// No description provided for @recordClip.
  ///
  /// In en, this message translates to:
  /// **'Record a spoken clip'**
  String get recordClip;

  /// No description provided for @importExportSession.
  ///
  /// In en, this message translates to:
  /// **'Import or export a session'**
  String get importExportSession;

  /// No description provided for @openQuickTour.
  ///
  /// In en, this message translates to:
  /// **'Open quick tour'**
  String get openQuickTour;

  /// No description provided for @listeningHelp.
  ///
  /// In en, this message translates to:
  /// **'Listening help'**
  String get listeningHelp;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @appTheme.
  ///
  /// In en, this message translates to:
  /// **'App theme'**
  String get appTheme;

  /// No description provided for @systemTheme.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemTheme;

  /// No description provided for @lightTheme.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get darkTheme;

  /// No description provided for @themeDescription.
  ///
  /// In en, this message translates to:
  /// **'System follows your device’s light or dark setting.'**
  String get themeDescription;

  /// No description provided for @stereoCheck.
  ///
  /// In en, this message translates to:
  /// **'Stereo check'**
  String get stereoCheck;

  /// No description provided for @practiceReminders.
  ///
  /// In en, this message translates to:
  /// **'Practice reminders'**
  String get practiceReminders;

  /// No description provided for @importWebsiteBackup.
  ///
  /// In en, this message translates to:
  /// **'Import website backup'**
  String get importWebsiteBackup;

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'App backup and restore'**
  String get backupRestore;

  /// No description provided for @manageStorage.
  ///
  /// In en, this message translates to:
  /// **'Manage local storage'**
  String get manageStorage;

  /// No description provided for @openSessionPortability.
  ///
  /// In en, this message translates to:
  /// **'Open session import and export'**
  String get openSessionPortability;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get licenses;

  /// No description provided for @nowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get nowPlaying;

  /// No description provided for @backToBrowsing.
  ///
  /// In en, this message translates to:
  /// **'Back to browsing'**
  String get backToBrowsing;

  /// No description provided for @preparingPlayback.
  ///
  /// In en, this message translates to:
  /// **'Preparing playback'**
  String get preparingPlayback;

  /// No description provided for @playing.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get playing;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get stopped;

  /// No description provided for @timerEnded.
  ///
  /// In en, this message translates to:
  /// **'Timer ended'**
  String get timerEnded;

  /// No description provided for @decodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Playback stopped. A source could not be decoded.'**
  String get decodeFailed;

  /// No description provided for @localPlayback.
  ///
  /// In en, this message translates to:
  /// **'Local playback'**
  String get localPlayback;

  /// No description provided for @localPlaybackIntro.
  ///
  /// In en, this message translates to:
  /// **'Local audio and stereo noise. No account or connection required.'**
  String get localPlaybackIntro;

  /// No description provided for @importingAudio.
  ///
  /// In en, this message translates to:
  /// **'Importing audio…'**
  String get importingAudio;

  /// No description provided for @sessionsPortability.
  ///
  /// In en, this message translates to:
  /// **'Sessions and portability'**
  String get sessionsPortability;

  /// No description provided for @mixLayers.
  ///
  /// In en, this message translates to:
  /// **'Mix multiple layers'**
  String get mixLayers;

  /// No description provided for @saveMix.
  ///
  /// In en, this message translates to:
  /// **'Save mix as named session'**
  String get saveMix;

  /// No description provided for @repeatRecording.
  ///
  /// In en, this message translates to:
  /// **'Repeat whole recording'**
  String get repeatRecording;

  /// No description provided for @fadeSleep.
  ///
  /// In en, this message translates to:
  /// **'Fade out before timer ends'**
  String get fadeSleep;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get languageLabel;

  /// Language option that follows the device preference.
  ///
  /// In en, this message translates to:
  /// **'Follow device'**
  String get systemLanguage;

  /// Explains that app interface language does not replace recordings or cue wording.
  ///
  /// In en, this message translates to:
  /// **'Changes the app’s menus and translated controls. Recording language and cue wording do not change.'**
  String get languageHelp;

  /// No description provided for @languageLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the saved app language.'**
  String get languageLoadError;

  /// No description provided for @languageSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the app language. Try again.'**
  String get languageSaveError;

  /// No description provided for @couldNotSavePreference.
  ///
  /// In en, this message translates to:
  /// **'Could not save that preference. Try again.'**
  String get couldNotSavePreference;

  /// Accessibility tooltip for a back button with a localized destination label.
  ///
  /// In en, this message translates to:
  /// **'Back to {destination}'**
  String backToDestination(String destination);

  /// Number of saved template voice recordings.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 saved take} other{{count} saved takes}}'**
  String savedTakes(int count);

  /// No description provided for @guideIndexTitle.
  ///
  /// In en, this message translates to:
  /// **'Function guides'**
  String get guideIndexTitle;

  /// No description provided for @guideIndexButton.
  ///
  /// In en, this message translates to:
  /// **'Function guides and chains'**
  String get guideIndexButton;

  /// No description provided for @guideHowTo.
  ///
  /// In en, this message translates to:
  /// **'How to use this function'**
  String get guideHowTo;

  /// No description provided for @guideStackCue.
  ///
  /// In en, this message translates to:
  /// **'Selected stack cue'**
  String get guideStackCue;

  /// No description provided for @guidePrimaryCue.
  ///
  /// In en, this message translates to:
  /// **'Primary activation'**
  String get guidePrimaryCue;

  /// No description provided for @guideSecondaryCue.
  ///
  /// In en, this message translates to:
  /// **'Secondary command'**
  String get guideSecondaryCue;

  /// No description provided for @guideStepsPending.
  ///
  /// In en, this message translates to:
  /// **'No activation steps are published for this command.'**
  String get guideStepsPending;

  /// No description provided for @guideStepsAbsent.
  ///
  /// In en, this message translates to:
  /// **'No activation steps are specified. Don’t infer a procedure from the cue.'**
  String get guideStepsAbsent;

  /// No description provided for @guideDuration.
  ///
  /// In en, this message translates to:
  /// **'Use and duration'**
  String get guideDuration;

  /// No description provided for @guideAphantasia.
  ///
  /// In en, this message translates to:
  /// **'Aphantasia-friendly tip'**
  String get guideAphantasia;

  /// No description provided for @guidePreparationTitle.
  ///
  /// In en, this message translates to:
  /// **'Preparation Learning'**
  String get guidePreparationTitle;

  /// No description provided for @guidePreparationFirst.
  ///
  /// In en, this message translates to:
  /// **'Preparation first'**
  String get guidePreparationFirst;

  /// No description provided for @guidePreparationBody.
  ///
  /// In en, this message translates to:
  /// **'Complete Preparation Learning before using any OCF function. Only people who have already learned the official Human Plus preparation track may skip it.'**
  String get guidePreparationBody;

  /// No description provided for @guideOpenPreparation.
  ///
  /// In en, this message translates to:
  /// **'Open Preparation Learning'**
  String get guideOpenPreparation;

  /// No description provided for @guidePrior.
  ///
  /// In en, this message translates to:
  /// **'Optional prior practice'**
  String get guidePrior;

  /// No description provided for @guideEnergyPrior.
  ///
  /// In en, this message translates to:
  /// **'If you already know it, you can use it during Energy Ball. You can also learn Energy Ball on its own.'**
  String get guideEnergyPrior;

  /// No description provided for @guideRelated.
  ///
  /// In en, this message translates to:
  /// **'Explore related practices'**
  String get guideRelated;

  /// No description provided for @guideNoRelated.
  ///
  /// In en, this message translates to:
  /// **'No related practice is listed. You can choose this one independently.'**
  String get guideNoRelated;

  /// No description provided for @guideRelatedOptional.
  ///
  /// In en, this message translates to:
  /// **'These links are optional, one-way suggestions, not prerequisites.'**
  String get guideRelatedOptional;

  /// No description provided for @guideChains.
  ///
  /// In en, this message translates to:
  /// **'Function Chains'**
  String get guideChains;

  /// No description provided for @guideChainDescription.
  ///
  /// In en, this message translates to:
  /// **'Optional sequences. You can use the whole chain or choose individual practices. Nothing plays automatically.'**
  String get guideChainDescription;

  /// No description provided for @guideHistory.
  ///
  /// In en, this message translates to:
  /// **'Function change history'**
  String get guideHistory;

  /// Scope of function source history, not audio publication history.
  ///
  /// In en, this message translates to:
  /// **'Up to five canonical-file source revisions through {revision}. This does not include older or shared-file changes, and it does not establish that a new recording was published.'**
  String guideHistoryNotes(String revision);

  /// No description provided for @guideNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No source revision records are available at this revision.'**
  String get guideNoHistory;

  /// No description provided for @guideOpenRecordings.
  ///
  /// In en, this message translates to:
  /// **'Open available recordings'**
  String get guideOpenRecordings;

  /// No description provided for @guideNoRecordings.
  ///
  /// In en, this message translates to:
  /// **'No published recording is listed in this app’s catalog.'**
  String get guideNoRecordings;

  /// No description provided for @guideAll.
  ///
  /// In en, this message translates to:
  /// **'All function guides'**
  String get guideAll;

  /// No description provided for @guideEnglishProse.
  ///
  /// In en, this message translates to:
  /// **'Some guide details are currently in English.'**
  String get guideEnglishProse;

  /// No description provided for @guideEnglishOnly.
  ///
  /// In en, this message translates to:
  /// **'This function guide is not translated yet. It is shown in English.'**
  String get guideEnglishOnly;

  /// Numbered entry in an ordered cue chain.
  ///
  /// In en, this message translates to:
  /// **'{index}. {title}'**
  String guideNumberedEntry(int index, String title);

  /// No description provided for @browseHelp.
  ///
  /// In en, this message translates to:
  /// **'Play the latest recording from the list, or open a session for older editions and Smart Play. Keep offline saves a copy for later.'**
  String get browseHelp;

  /// No description provided for @browseRetryFormat.
  ///
  /// In en, this message translates to:
  /// **'Retry reading the audio format preference'**
  String get browseRetryFormat;

  /// No description provided for @browseCatalogOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening official catalog'**
  String get browseCatalogOpening;

  /// No description provided for @browseCatalogLoad.
  ///
  /// In en, this message translates to:
  /// **'Load official catalog'**
  String get browseCatalogLoad;

  /// No description provided for @browseCatalogRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh catalog'**
  String get browseCatalogRefresh;

  /// No description provided for @browseEditionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download a whole edition'**
  String get browseEditionDownload;

  /// No description provided for @browseExternalPreparationLearned.
  ///
  /// In en, this message translates to:
  /// **'Official Human Plus preparation marked learned'**
  String get browseExternalPreparationLearned;

  /// No description provided for @browseSearch.
  ///
  /// In en, this message translates to:
  /// **'Search sessions'**
  String get browseSearch;

  /// No description provided for @browseFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter sessions'**
  String get browseFilter;

  /// No description provided for @browseSurprise.
  ///
  /// In en, this message translates to:
  /// **'Surprise me'**
  String get browseSurprise;

  /// No description provided for @browseLearnedDescription.
  ///
  /// In en, this message translates to:
  /// **'Shows the newest marked edition of each session.'**
  String get browseLearnedDescription;

  /// No description provided for @browseUnlearnedDescription.
  ///
  /// In en, this message translates to:
  /// **'Shows sessions whose latest edition is not marked learned.'**
  String get browseUnlearnedDescription;

  /// No description provided for @browseNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No sessions match this search and filter.'**
  String get browseNoMatches;

  /// Number of sessions matching the current search and filter.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 session} other{{count} sessions}}'**
  String browseCount(int count);

  /// No description provided for @browseBack.
  ///
  /// In en, this message translates to:
  /// **'Back to sessions'**
  String get browseBack;

  /// Play button tooltip. Keep the authored recording title unchanged.
  ///
  /// In en, this message translates to:
  /// **'Play latest {title}'**
  String browsePlayLatest(String title);

  /// Tooltip. Title and version are authored recording metadata, not translated UI.
  ///
  /// In en, this message translates to:
  /// **'Play {title}, edition {edition}'**
  String browsePlayEdition(String title, String edition);

  /// No description provided for @browseAll.
  ///
  /// In en, this message translates to:
  /// **'All sessions'**
  String get browseAll;

  /// No description provided for @browseUnlearned.
  ///
  /// In en, this message translates to:
  /// **'Not learned'**
  String get browseUnlearned;

  /// No description provided for @browseLearned.
  ///
  /// In en, this message translates to:
  /// **'Learned'**
  String get browseLearned;

  /// No description provided for @browseTodo.
  ///
  /// In en, this message translates to:
  /// **'To do'**
  String get browseTodo;

  /// No description provided for @browseFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get browseFavorites;

  /// No description provided for @browseNoListens.
  ///
  /// In en, this message translates to:
  /// **'No completed listens'**
  String get browseNoListens;

  /// No description provided for @browseListenedOnce.
  ///
  /// In en, this message translates to:
  /// **'Completed once'**
  String get browseListenedOnce;

  /// No description provided for @browseListenedAgain.
  ///
  /// In en, this message translates to:
  /// **'Completed twice or more'**
  String get browseListenedAgain;

  /// No description provided for @detailCuesAndPractice.
  ///
  /// In en, this message translates to:
  /// **'Cues and ways to practice'**
  String get detailCuesAndPractice;

  /// No description provided for @detailCues.
  ///
  /// In en, this message translates to:
  /// **'Cues'**
  String get detailCues;

  /// No description provided for @detailEditionLabel.
  ///
  /// In en, this message translates to:
  /// **'Recording edition'**
  String get detailEditionLabel;

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Edition {edition} · {locale} · {voice}'**
  String detailEditionIdentity(String edition, String locale, String voice);

  /// No description provided for @detailReadingFormat.
  ///
  /// In en, this message translates to:
  /// **'Reading preferred audio format…'**
  String get detailReadingFormat;

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Original recording · {format} · {size} MB'**
  String detailOriginal(String format, double size);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'{format} is not available for this recording. You can choose another published format below.'**
  String detailFormatUnavailable(String format);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Source revision {revision}'**
  String detailSource(String revision);

  /// No description provided for @detailPlayOffline.
  ///
  /// In en, this message translates to:
  /// **'Play offline recording'**
  String get detailPlayOffline;

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Playing will fetch {format} unless you keep it offline first.'**
  String detailWillFetch(String format);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Play saved {format} instead'**
  String detailPlaySavedFormat(String format);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Play published {format} instead'**
  String detailPlayPublishedFormat(String format);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Read transcript · edition {edition}'**
  String detailReadTranscript(String edition);

  /// No description provided for @detailNoTranscript.
  ///
  /// In en, this message translates to:
  /// **'No verified transcript is listed in the app for this recording.'**
  String get detailNoTranscript;

  /// No description provided for @detailReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Recording release notes'**
  String get detailReleaseNotes;

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Audio release: {release}. These notes cover the release, not necessarily this function.'**
  String detailReleaseScope(String release);

  /// No description provided for @detailNoReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'No audio release notes are available in the app for this edition.'**
  String get detailNoReleaseNotes;

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device: {formats}.'**
  String detailSavedFormats(String formats);

  /// No description provided for @detailFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get detailFavorite;

  /// No description provided for @detailImportedLearned.
  ///
  /// In en, this message translates to:
  /// **'This edition was marked learned in an imported library.'**
  String get detailImportedLearned;

  /// No description provided for @detailUnmarkLearned.
  ///
  /// In en, this message translates to:
  /// **'Unmark this edition as learned'**
  String get detailUnmarkLearned;

  /// No description provided for @detailMarkLearned.
  ///
  /// In en, this message translates to:
  /// **'Mark this edition learned'**
  String get detailMarkLearned;

  /// No description provided for @detailPlaybackActive.
  ///
  /// In en, this message translates to:
  /// **'Stop the current session to start another.'**
  String get detailPlaybackActive;

  /// No description provided for @detailEditableCopy.
  ///
  /// In en, this message translates to:
  /// **'Build an editable copy'**
  String get detailEditableCopy;

  /// No description provided for @detailSmartSettings.
  ///
  /// In en, this message translates to:
  /// **'Smart Play settings'**
  String get detailSmartSettings;

  /// No description provided for @detailCopyToFolder.
  ///
  /// In en, this message translates to:
  /// **'Copy recording to a folder'**
  String get detailCopyToFolder;

  /// No description provided for @detailKeepOffline.
  ///
  /// In en, this message translates to:
  /// **'Keep offline'**
  String get detailKeepOffline;

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Verify or re-download {format}'**
  String detailVerifyFormat(String format);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Keep {format} offline'**
  String detailKeepFormat(String format);

  /// Recording interface. Keep titles, version, source references, spoken cues and format names unchanged.
  ///
  /// In en, this message translates to:
  /// **'Keep {format} offline instead'**
  String detailKeepAlternate(String format);

  /// No description provided for @detailProgress.
  ///
  /// In en, this message translates to:
  /// **'Official download progress'**
  String get detailProgress;

  /// No description provided for @transcriptTitle.
  ///
  /// In en, this message translates to:
  /// **'Recording transcript'**
  String get transcriptTitle;

  /// No description provided for @transcriptFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the verified transcript for this edition. Check the connection and try again. No other edition will be substituted.'**
  String get transcriptFailed;

  /// No description provided for @transcriptRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry transcript'**
  String get transcriptRetry;

  /// No description provided for @transcriptProgress.
  ///
  /// In en, this message translates to:
  /// **'Loading edition-matched transcript'**
  String get transcriptProgress;

  /// No description provided for @detailCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy recording'**
  String get detailCopyTitle;

  /// No description provided for @detailCopyIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose the format for this copy. Your audio preference will not change.'**
  String get detailCopyIntro;

  /// No description provided for @detailCopyFormat.
  ///
  /// In en, this message translates to:
  /// **'Copy format'**
  String get detailCopyFormat;

  /// The format placeholder is an unchanged encoding label such as FLAC or MP3.
  ///
  /// In en, this message translates to:
  /// **'No published {format} for this recording.'**
  String detailCopyNotPublished(String format);

  /// The format placeholder is an unchanged encoding label such as FLAC or MP3.
  ///
  /// In en, this message translates to:
  /// **'Download and keep the original {format} for offline listening, then choose where to copy it.'**
  String detailCopyDownloadFirst(String format);

  /// The format placeholder is an unchanged encoding label such as FLAC or MP3.
  ///
  /// In en, this message translates to:
  /// **'Copy the original {format} without converting it.'**
  String detailCopyWithoutConversion(String format);

  /// No description provided for @detailCopyChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get detailCopyChooseFolder;

  /// No description provided for @detailCopyDownloadAndCopy.
  ///
  /// In en, this message translates to:
  /// **'Download and copy'**
  String get detailCopyDownloadAndCopy;

  /// No description provided for @offlineEditionTitle.
  ///
  /// In en, this message translates to:
  /// **'Download an offline edition'**
  String get offlineEditionTitle;

  /// No description provided for @offlineEditionMissing.
  ///
  /// In en, this message translates to:
  /// **'Load the official catalog to choose a recording edition.'**
  String get offlineEditionMissing;

  /// No description provided for @offlineEditionIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose one release to keep in OCF. Keep the app open while downloading, or pause and resume later. Once verified, its recordings can play without internet.'**
  String get offlineEditionIntro;

  /// No description provided for @offlineEditionSelector.
  ///
  /// In en, this message translates to:
  /// **'Recording edition'**
  String get offlineEditionSelector;

  /// No description provided for @offlineEditionFormat.
  ///
  /// In en, this message translates to:
  /// **'Original recording format'**
  String get offlineEditionFormat;

  /// No description provided for @offlineEditionInventory.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} original recording} other{{count} original recordings}} ({format}) · {size}'**
  String offlineEditionInventory(String format, int count, String size);

  /// No description provided for @offlineEditionFormatUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{format} is not available for every recording in this edition. Choose another format to download it.'**
  String offlineEditionFormatUnavailable(String format);

  /// No description provided for @offlineEditionExtrasSize.
  ///
  /// In en, this message translates to:
  /// **'Smart Play and transcripts · {size}'**
  String offlineEditionExtrasSize(String size);

  /// No description provided for @offlineEditionTotalSize.
  ///
  /// In en, this message translates to:
  /// **'Total package size · {size}'**
  String offlineEditionTotalSize(String size);

  /// No description provided for @offlineEditionTranscripts.
  ///
  /// In en, this message translates to:
  /// **'Includes matching published transcripts when listed.'**
  String get offlineEditionTranscripts;

  /// No description provided for @offlineEditionAddSmart.
  ///
  /// In en, this message translates to:
  /// **'Add Smart Play'**
  String get offlineEditionAddSmart;

  /// No description provided for @offlineEditionIncludeSmart.
  ///
  /// In en, this message translates to:
  /// **'Include Smart Play'**
  String get offlineEditionIncludeSmart;

  /// No description provided for @offlineEditionSmartDownloadHelp.
  ///
  /// In en, this message translates to:
  /// **'Adds offline playback choices in OCF only. Leave it unchecked to download just the originals and available transcripts.'**
  String get offlineEditionSmartDownloadHelp;

  /// No description provided for @offlineEditionNoMp3Smart.
  ///
  /// In en, this message translates to:
  /// **'MP3 Smart Play is not published for this edition. No FLAC Smart Play files will be downloaded.'**
  String get offlineEditionNoMp3Smart;

  /// No description provided for @offlineEditionNoSmart.
  ///
  /// In en, this message translates to:
  /// **'This edition has no supported Smart Play download.'**
  String get offlineEditionNoSmart;

  /// No description provided for @offlineEditionSmartUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The verified Smart Play inventory for this edition is not available in this build.'**
  String get offlineEditionSmartUnavailable;

  /// No description provided for @offlineEditionMetered.
  ///
  /// In en, this message translates to:
  /// **'Allow a metered download'**
  String get offlineEditionMetered;

  /// No description provided for @offlineEditionMeteredHelp.
  ///
  /// In en, this message translates to:
  /// **'Off by default. Mobile data can count against your plan.'**
  String get offlineEditionMeteredHelp;

  /// No description provided for @offlineEditionVerified.
  ///
  /// In en, this message translates to:
  /// **'Downloaded and verified.'**
  String get offlineEditionVerified;

  /// No description provided for @offlineEditionResume.
  ///
  /// In en, this message translates to:
  /// **'Resume or repair edition'**
  String get offlineEditionResume;

  /// No description provided for @offlineEditionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download this edition'**
  String get offlineEditionDownload;

  /// No description provided for @offlineEditionPause.
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get offlineEditionPause;

  /// No description provided for @offlineEditionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy {format} recordings to a folder'**
  String offlineEditionCopy(String format);

  /// No description provided for @offlineEditionTranscriptSize.
  ///
  /// In en, this message translates to:
  /// **'Transcripts · {size}'**
  String offlineEditionTranscriptSize(String size);

  /// No description provided for @offlineEditionRemoveDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove edition download'**
  String get offlineEditionRemoveDownload;

  /// No description provided for @offlineEditionPausing.
  ///
  /// In en, this message translates to:
  /// **'Pausing. Completed files will be kept.'**
  String get offlineEditionPausing;

  /// No description provided for @offlineEditionPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused. You can resume without re-downloading completed files.'**
  String get offlineEditionPaused;

  /// No description provided for @offlineEditionInternet.
  ///
  /// In en, this message translates to:
  /// **'Connect to a network with internet access to continue.'**
  String get offlineEditionInternet;

  /// No description provided for @offlineEditionUnmetered.
  ///
  /// In en, this message translates to:
  /// **'Use an unmetered network or choose Allow a metered download.'**
  String get offlineEditionUnmetered;

  /// No description provided for @offlineEditionSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space. The download still needs about {size} plus working space.'**
  String offlineEditionSpace(String size);

  /// No description provided for @offlineEditionCheck.
  ///
  /// In en, this message translates to:
  /// **'Checking the release and available space…'**
  String get offlineEditionCheck;

  /// No description provided for @offlineEditionConnectionChanged.
  ///
  /// In en, this message translates to:
  /// **'Connection changed. Completed files are kept; resume on an allowed network.'**
  String get offlineEditionConnectionChanged;

  /// No description provided for @offlineEditionReady.
  ///
  /// In en, this message translates to:
  /// **'Edition {version} is ready to use offline.'**
  String offlineEditionReady(String version);

  /// No description provided for @offlineEditionFailed.
  ///
  /// In en, this message translates to:
  /// **'Download stopped. Check the connection and free space, then resume. Completed files are kept.'**
  String get offlineEditionFailed;

  /// No description provided for @offlineEditionRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove edition {version}?'**
  String offlineEditionRemoveTitle(String version);

  /// No description provided for @offlineEditionDownloadedHeading.
  ///
  /// In en, this message translates to:
  /// **'Downloaded editions'**
  String get offlineEditionDownloadedHeading;

  /// No description provided for @offlineEditionRemoveHelp.
  ///
  /// In en, this message translates to:
  /// **'This removes all in-app downloads for this edition, including both recording formats and any Smart Play files and transcripts. Individual Keep offline recordings and exported folders are unchanged. Your custom sessions, templates, voice recordings, and other editions stay on this device.'**
  String get offlineEditionRemoveHelp;

  /// No description provided for @offlineEditionKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get offlineEditionKeep;

  /// No description provided for @offlineEditionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove edition'**
  String get offlineEditionRemove;

  /// No description provided for @offlineEditionRemoved.
  ///
  /// In en, this message translates to:
  /// **'Edition removed.'**
  String get offlineEditionRemoved;

  /// No description provided for @offlineEditionRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove this edition. Stop playback or transfers and try again.'**
  String get offlineEditionRemoveFailed;

  /// No description provided for @offlineEditionCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the edition. Check your destination and free space.'**
  String get offlineEditionCopyFailed;

  /// No description provided for @offlineEditionTrack.
  ///
  /// In en, this message translates to:
  /// **'Recording {current} of {total}: {title}'**
  String offlineEditionTrack(int current, int total, String title);

  /// No description provided for @offlineEditionSmartProgress.
  ///
  /// In en, this message translates to:
  /// **'Saving Smart Play for offline use'**
  String get offlineEditionSmartProgress;

  /// No description provided for @offlineEditionVerifiedProgress.
  ///
  /// In en, this message translates to:
  /// **'Edition verified'**
  String get offlineEditionVerifiedProgress;

  /// No description provided for @officialStatusCheckOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not check the offline copy.'**
  String get officialStatusCheckOffline;

  /// No description provided for @officialStatusListFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this list change. Try again.'**
  String get officialStatusListFailed;

  /// No description provided for @officialStatusMissingCatalog.
  ///
  /// In en, this message translates to:
  /// **'No local catalog is available. Try loading the official catalog.'**
  String get officialStatusMissingCatalog;

  /// No description provided for @officialStatusCheckRelease.
  ///
  /// In en, this message translates to:
  /// **'Checking release and starting {format} download…'**
  String officialStatusCheckRelease(String format);

  /// No description provided for @officialStatusCheckCatalog.
  ///
  /// In en, this message translates to:
  /// **'Checking the official catalog…'**
  String get officialStatusCheckCatalog;

  /// No description provided for @officialStatusDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading verified {format}…'**
  String officialStatusDownloading(String format);

  /// No description provided for @officialStatusSaved.
  ///
  /// In en, this message translates to:
  /// **'{format} saved for offline listening.'**
  String officialStatusSaved(String format);

  /// No description provided for @officialStatusCatalogCheckingGuides.
  ///
  /// In en, this message translates to:
  /// **'Catalog updated. Checking session guides…'**
  String get officialStatusCatalogCheckingGuides;

  /// No description provided for @officialStatusCatalogUpdated.
  ///
  /// In en, this message translates to:
  /// **'Catalog and guides updated. No audio downloaded.'**
  String get officialStatusCatalogUpdated;

  /// No description provided for @officialStatusGuidesCancelled.
  ///
  /// In en, this message translates to:
  /// **'Guide refresh cancelled. Existing guides were kept.'**
  String get officialStatusGuidesCancelled;

  /// No description provided for @officialStatusGuidesFailed.
  ///
  /// In en, this message translates to:
  /// **'Catalog updated. Could not refresh the session guides.'**
  String get officialStatusGuidesFailed;

  /// No description provided for @officialStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Existing offline audio was kept.'**
  String get officialStatusCancelled;

  /// No description provided for @officialStatusReleaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the official release. Existing offline audio was kept.'**
  String get officialStatusReleaseFailed;

  /// No description provided for @officialStatusReleaseInvalid.
  ///
  /// In en, this message translates to:
  /// **'The official release could not be verified. Existing offline audio was kept.'**
  String get officialStatusReleaseInvalid;

  /// No description provided for @officialStatusEditionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not open the offline editions. Refresh the official catalog and try again.'**
  String get officialStatusEditionInvalid;

  /// No description provided for @officialStatusVerifyingCopy.
  ///
  /// In en, this message translates to:
  /// **'Verifying the saved {format}…'**
  String officialStatusVerifyingCopy(String format);

  /// No description provided for @officialStatusCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy this {format}. Check the destination and free space.'**
  String officialStatusCopyFailed(String format);

  /// No description provided for @officialStatusCopyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not verify the saved {format}. Download it again before copying.'**
  String officialStatusCopyInvalid(String format);

  /// No description provided for @officialStatusCopyOne.
  ///
  /// In en, this message translates to:
  /// **'Copied {name} to {folder}.'**
  String officialStatusCopyOne(String name, String folder);

  /// No description provided for @officialStatusCopyMany.
  ///
  /// In en, this message translates to:
  /// **'Copied {count} MP3s to {folder}.'**
  String officialStatusCopyMany(int count, String folder);

  /// No description provided for @officialStatusCopyPartial.
  ///
  /// In en, this message translates to:
  /// **'{count} copied before the copy stopped. Check offline files, folder access and free space. An incomplete file may remain in the selected folder.'**
  String officialStatusCopyPartial(int count);

  /// No description provided for @officialStatusPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing {format}…'**
  String officialStatusPreparing(String format);

  /// No description provided for @officialStatusSavedInvalid.
  ///
  /// In en, this message translates to:
  /// **'The saved {format} could not be verified. No download started.'**
  String officialStatusSavedInvalid(String format);

  /// No description provided for @officialStatusDownloadingTemporary.
  ///
  /// In en, this message translates to:
  /// **'Downloading {format} for this play only…'**
  String officialStatusDownloadingTemporary(String format);

  /// No description provided for @officialStatusPlaybackCancelled.
  ///
  /// In en, this message translates to:
  /// **'Playback download cancelled.'**
  String get officialStatusPlaybackCancelled;

  /// No description provided for @officialStatusPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play the {format} recording. Check your connection or choose a saved format.'**
  String officialStatusPlaybackFailed(String format);

  /// No description provided for @officialStatusPlaybackInvalid.
  ///
  /// In en, this message translates to:
  /// **'The {format} recording could not be verified. Try refreshing the catalog or choose a saved format.'**
  String officialStatusPlaybackInvalid(String format);

  /// No description provided for @officialStatusTemplateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not open an editable copy of this recording.'**
  String get officialStatusTemplateInvalid;

  /// No description provided for @helpTopic.
  ///
  /// In en, this message translates to:
  /// **'Help: {topic}'**
  String helpTopic(String topic);

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening help'**
  String get helpTitle;

  /// No description provided for @helpBackSettings.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get helpBackSettings;

  /// No description provided for @helpBackArticle.
  ///
  /// In en, this message translates to:
  /// **'Back to previous help page'**
  String get helpBackArticle;

  /// No description provided for @helpLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The bundled guides could not be read.'**
  String get helpLoadFailed;

  /// No description provided for @helpIntro.
  ///
  /// In en, this message translates to:
  /// **'Find out how to listen, use Smart Play, and make sessions in this app. These guides are available offline.'**
  String get helpIntro;

  /// No description provided for @helpSearch.
  ///
  /// In en, this message translates to:
  /// **'Search listening help'**
  String get helpSearch;

  /// No description provided for @helpReference.
  ///
  /// In en, this message translates to:
  /// **'OCF reference'**
  String get helpReference;

  /// No description provided for @helpNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching guide sections.'**
  String get helpNoMatch;

  /// No description provided for @helpOpenCreate.
  ///
  /// In en, this message translates to:
  /// **'Open Create'**
  String get helpOpenCreate;

  /// No description provided for @helpOpenOfficial.
  ///
  /// In en, this message translates to:
  /// **'Browse official recordings in the app'**
  String get helpOpenOfficial;

  /// No description provided for @helpOpenStereo.
  ///
  /// In en, this message translates to:
  /// **'Open stereo check'**
  String get helpOpenStereo;

  /// No description provided for @helpOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the website.'**
  String get helpOpenFailed;

  /// No description provided for @helpWebsitePlayerNote.
  ///
  /// In en, this message translates to:
  /// **'This reference describes the website player. In this app, open Smart Play settings from an eligible recording’s details instead.'**
  String get helpWebsitePlayerNote;

  /// No description provided for @helpWebsiteSmartPlay.
  ///
  /// In en, this message translates to:
  /// **'Website Smart Play reference'**
  String get helpWebsiteSmartPlay;

  /// No description provided for @helpWebsiteOriginal.
  ///
  /// In en, this message translates to:
  /// **'Open original on the OCF website'**
  String get helpWebsiteOriginal;

  /// No description provided for @helpEnglishGuideNotice.
  ///
  /// In en, this message translates to:
  /// **'The guide text and search are currently in English.'**
  String get helpEnglishGuideNotice;

  /// No description provided for @helpTopicListen.
  ///
  /// In en, this message translates to:
  /// **'getting started'**
  String get helpTopicListen;

  /// No description provided for @helpTopicPlayer.
  ///
  /// In en, this message translates to:
  /// **'playback and timers'**
  String get helpTopicPlayer;

  /// No description provided for @helpTopicSmartPlay.
  ///
  /// In en, this message translates to:
  /// **'Smart Play'**
  String get helpTopicSmartPlay;

  /// No description provided for @helpTopicOffline.
  ///
  /// In en, this message translates to:
  /// **'official recordings and offline listening'**
  String get helpTopicOffline;

  /// No description provided for @helpTopicStereo.
  ///
  /// In en, this message translates to:
  /// **'the stereo check'**
  String get helpTopicStereo;

  /// No description provided for @helpTopicLibrary.
  ///
  /// In en, this message translates to:
  /// **'your Library'**
  String get helpTopicLibrary;

  /// No description provided for @helpTopicTrim.
  ///
  /// In en, this message translates to:
  /// **'trimming audio'**
  String get helpTopicTrim;

  /// No description provided for @helpTopicCreate.
  ///
  /// In en, this message translates to:
  /// **'mixes and timelines'**
  String get helpTopicCreate;

  /// No description provided for @helpTopicVoices.
  ///
  /// In en, this message translates to:
  /// **'recording and reusable voices'**
  String get helpTopicVoices;

  /// No description provided for @helpTopicPractice.
  ///
  /// In en, this message translates to:
  /// **'Affirmations and My Morning'**
  String get helpTopicPractice;

  /// No description provided for @helpTopicReminders.
  ///
  /// In en, this message translates to:
  /// **'practice reminders'**
  String get helpTopicReminders;

  /// No description provided for @helpTopicReality.
  ///
  /// In en, this message translates to:
  /// **'reality checks'**
  String get helpTopicReality;

  /// No description provided for @helpTopicSessionFiles.
  ///
  /// In en, this message translates to:
  /// **'session files and exports'**
  String get helpTopicSessionFiles;

  /// No description provided for @helpTopicAppBackup.
  ///
  /// In en, this message translates to:
  /// **'app backup and restore'**
  String get helpTopicAppBackup;

  /// No description provided for @helpTopicWebsiteBackup.
  ///
  /// In en, this message translates to:
  /// **'website backup import'**
  String get helpTopicWebsiteBackup;

  /// No description provided for @reminderBack.
  ///
  /// In en, this message translates to:
  /// **'Back to previous page'**
  String get reminderBack;

  /// No description provided for @reminderRealityPage.
  ///
  /// In en, this message translates to:
  /// **'Reality check reminders'**
  String get reminderRealityPage;

  /// No description provided for @reminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice reminders'**
  String get reminderTitle;

  /// No description provided for @reminderRealityPath.
  ///
  /// In en, this message translates to:
  /// **'Reality check'**
  String get reminderRealityPath;

  /// No description provided for @reminderPath.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminderPath;

  /// No description provided for @reminderPrivacy.
  ///
  /// In en, this message translates to:
  /// **'All reminders are optional. They stay on this device and don’t show your personal text on the lock screen.'**
  String get reminderPrivacy;

  /// No description provided for @reminderChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking reminders'**
  String get reminderChecking;

  /// No description provided for @reminderAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Reminder delivery is currently available on Android.'**
  String get reminderAndroidOnly;

  /// No description provided for @reminderAffirmation.
  ///
  /// In en, this message translates to:
  /// **'Daily affirmation reminder'**
  String get reminderAffirmation;

  /// No description provided for @reminderAffirmationTime.
  ///
  /// In en, this message translates to:
  /// **'Affirmations time'**
  String get reminderAffirmationTime;

  /// No description provided for @reminderMorning.
  ///
  /// In en, this message translates to:
  /// **'Daily My Morning reminder'**
  String get reminderMorning;

  /// No description provided for @reminderMorningTime.
  ///
  /// In en, this message translates to:
  /// **'My Morning time'**
  String get reminderMorningTime;

  /// No description provided for @reminderReality.
  ///
  /// In en, this message translates to:
  /// **'Reality checks'**
  String get reminderReality;

  /// No description provided for @reminderSafeCheck.
  ///
  /// In en, this message translates to:
  /// **'Choose a check you can do safely where you are. Your reminders use its instruction.'**
  String get reminderSafeCheck;

  /// No description provided for @reminderChooseChecks.
  ///
  /// In en, this message translates to:
  /// **'Choose reality checks'**
  String get reminderChooseChecks;

  /// No description provided for @reminderChecksPer.
  ///
  /// In en, this message translates to:
  /// **'Checks per notification'**
  String get reminderChecksPer;

  /// No description provided for @reminderAllChecks.
  ///
  /// In en, this message translates to:
  /// **'All selected checks'**
  String get reminderAllChecks;

  /// No description provided for @reminderShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle {count} checks'**
  String reminderShuffle(int count);

  /// No description provided for @reminderNotificationPreview.
  ///
  /// In en, this message translates to:
  /// **'Notification preview'**
  String get reminderNotificationPreview;

  /// No description provided for @reminderNotificationExample.
  ///
  /// In en, this message translates to:
  /// **'Notification preview (example mix)'**
  String get reminderNotificationExample;

  /// No description provided for @reminderCadence.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get reminderCadence;

  /// No description provided for @reminderHourly.
  ///
  /// In en, this message translates to:
  /// **'Hourly'**
  String get reminderHourly;

  /// No description provided for @reminderRandom.
  ///
  /// In en, this message translates to:
  /// **'Random times'**
  String get reminderRandom;

  /// No description provided for @reminderDayStart.
  ///
  /// In en, this message translates to:
  /// **'Start of check window'**
  String get reminderDayStart;

  /// No description provided for @reminderDayEnd.
  ///
  /// In en, this message translates to:
  /// **'End of check window'**
  String get reminderDayEnd;

  /// No description provided for @reminderRandomCount.
  ///
  /// In en, this message translates to:
  /// **'Random checks per day'**
  String get reminderRandomCount;

  /// No description provided for @reminderQuietDay.
  ///
  /// In en, this message translates to:
  /// **'No reality checks outside the selected daytime window.'**
  String get reminderQuietDay;

  /// No description provided for @reminderBedtime.
  ///
  /// In en, this message translates to:
  /// **'Bedtime cues'**
  String get reminderBedtime;

  /// No description provided for @reminderEnableBedtime.
  ///
  /// In en, this message translates to:
  /// **'Enable bedtime cues'**
  String get reminderEnableBedtime;

  /// No description provided for @reminderBedtimeHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional short tones in a clock window you choose. OCF does not detect sleep. Android may delay or skip a cue; notification volume and Do Not Disturb still apply.'**
  String get reminderBedtimeHelp;

  /// No description provided for @reminderBedtimeTone.
  ///
  /// In en, this message translates to:
  /// **'Bedtime tone'**
  String get reminderBedtimeTone;

  /// No description provided for @reminderPreviewTone.
  ///
  /// In en, this message translates to:
  /// **'Preview tone'**
  String get reminderPreviewTone;

  /// No description provided for @reminderPreviewPolicy.
  ///
  /// In en, this message translates to:
  /// **'Samples use your media volume and current audio output. Scheduled cues use Android notification settings.'**
  String get reminderPreviewPolicy;

  /// No description provided for @reminderBedtimeStart.
  ///
  /// In en, this message translates to:
  /// **'Bedtime window start'**
  String get reminderBedtimeStart;

  /// No description provided for @reminderBedtimeEnd.
  ///
  /// In en, this message translates to:
  /// **'Bedtime window end'**
  String get reminderBedtimeEnd;

  /// No description provided for @reminderInterval.
  ///
  /// In en, this message translates to:
  /// **'Interval'**
  String get reminderInterval;

  /// No description provided for @reminderMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} minute} other{{count} minutes}}'**
  String reminderMinutes(int count);

  /// No description provided for @reminderCap.
  ///
  /// In en, this message translates to:
  /// **'Maximum cues per night'**
  String get reminderCap;

  /// No description provided for @reminderPair.
  ///
  /// In en, this message translates to:
  /// **'Pair with a check (optional)'**
  String get reminderPair;

  /// No description provided for @reminderNoPreference.
  ///
  /// In en, this message translates to:
  /// **'No preference'**
  String get reminderNoPreference;

  /// No description provided for @reminderBedtimeQuiet.
  ///
  /// In en, this message translates to:
  /// **'The first cue is planned one interval after the window opens. The end time is quiet.'**
  String get reminderBedtimeQuiet;

  /// No description provided for @reminderDream.
  ///
  /// In en, this message translates to:
  /// **'Dream reminder'**
  String get reminderDream;

  /// No description provided for @reminderDreamOnce.
  ///
  /// In en, this message translates to:
  /// **'One-time dream tone'**
  String get reminderDreamOnce;

  /// No description provided for @reminderDreamHelp.
  ///
  /// In en, this message translates to:
  /// **'Plays one short tone, with no looping or dismissal needed. Your phone’s volume, notification, and Do Not Disturb settings still apply.'**
  String get reminderDreamHelp;

  /// No description provided for @reminderChooseDate.
  ///
  /// In en, this message translates to:
  /// **'Choose date and time'**
  String get reminderChooseDate;

  /// No description provided for @reminderDreamTone.
  ///
  /// In en, this message translates to:
  /// **'Dream tone'**
  String get reminderDreamTone;

  /// No description provided for @reminderPrecise.
  ///
  /// In en, this message translates to:
  /// **'Android precise alarm settings'**
  String get reminderPrecise;

  /// No description provided for @reminderDeliveryLate.
  ///
  /// In en, this message translates to:
  /// **'Android may deliver ordinary reminders late.'**
  String get reminderDeliveryLate;

  /// No description provided for @reminderRefill.
  ///
  /// In en, this message translates to:
  /// **'Daily reminders and reality checks are scheduled up to 18 days ahead. Opening OCF refreshes them. Android may deliver ordinary reminders late.'**
  String get reminderRefill;

  /// No description provided for @reminderSave.
  ///
  /// In en, this message translates to:
  /// **'Save reminders'**
  String get reminderSave;

  /// No description provided for @reminderDeviceTone.
  ///
  /// In en, this message translates to:
  /// **'Device notification tone'**
  String get reminderDeviceTone;

  /// No description provided for @reminderChime.
  ///
  /// In en, this message translates to:
  /// **'Soft chime'**
  String get reminderChime;

  /// No description provided for @reminderBell.
  ///
  /// In en, this message translates to:
  /// **'Soft bell'**
  String get reminderBell;

  /// No description provided for @reminderPreviewing.
  ///
  /// In en, this message translates to:
  /// **'Previewing {tone}…'**
  String reminderPreviewing(String tone);

  /// No description provided for @reminderMuted.
  ///
  /// In en, this message translates to:
  /// **'Media volume is muted. Turn it up and try Preview tone again.'**
  String get reminderMuted;

  /// No description provided for @reminderPreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play that sample. Check your audio output and try again.'**
  String get reminderPreviewFailed;

  /// No description provided for @reminderClockLabel.
  ///
  /// In en, this message translates to:
  /// **'{label}: {time}'**
  String reminderClockLabel(String label, String time);

  /// No description provided for @reminderOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open reminder settings. Nothing was changed.'**
  String get reminderOpenFailed;

  /// No description provided for @reminderBedtimeOff.
  ///
  /// In en, this message translates to:
  /// **'Bedtime cues are off. Other changes need notification permission to save.'**
  String get reminderBedtimeOff;

  /// No description provided for @reminderRealityOff.
  ///
  /// In en, this message translates to:
  /// **'Reality check saved. Reminders are off.'**
  String get reminderRealityOff;

  /// No description provided for @reminderOff.
  ///
  /// In en, this message translates to:
  /// **'Reminders are off.'**
  String get reminderOff;

  /// No description provided for @reminderInexact.
  ///
  /// In en, this message translates to:
  /// **'Saved. The dream tone may be delayed unless you allow precise alarms in Android settings.'**
  String get reminderInexact;

  /// No description provided for @reminderSaved.
  ///
  /// In en, this message translates to:
  /// **'Reminders saved.'**
  String get reminderSaved;

  /// No description provided for @reminderSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not schedule reminders. Check notification settings and try again.'**
  String get reminderSaveFailed;

  /// No description provided for @reminderAlarmSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open Android alarm settings.'**
  String get reminderAlarmSettingsFailed;

  /// No description provided for @reminderClockSkipped.
  ///
  /// In en, this message translates to:
  /// **'That local time is skipped by a clock change. Choose another time.'**
  String get reminderClockSkipped;

  /// No description provided for @reminderInvalidDraft.
  ///
  /// In en, this message translates to:
  /// **'Could not save these reminder settings. Check your choices and try again.'**
  String get reminderInvalidDraft;

  /// No description provided for @reminderUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Notifications aren’t supported on this build.'**
  String get reminderUnsupported;

  /// No description provided for @reminderDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications weren’t enabled. Your previous settings are unchanged.'**
  String get reminderDenied;

  /// No description provided for @reminderDreamFuture.
  ///
  /// In en, this message translates to:
  /// **'Choose a future dream reminder within 30 days.'**
  String get reminderDreamFuture;

  /// No description provided for @reminderShortWindow.
  ///
  /// In en, this message translates to:
  /// **'Choose a same-day check window at least 15 minutes long.'**
  String get reminderShortWindow;

  /// No description provided for @reminderRandomFit.
  ///
  /// In en, this message translates to:
  /// **'Choose 1 to 12 random checks that fit the selected window.'**
  String get reminderRandomFit;

  /// No description provided for @reminderWindowAndCap.
  ///
  /// In en, this message translates to:
  /// **'Choose a bedtime window longer than the interval, with at most four cues.'**
  String get reminderWindowAndCap;

  /// No description provided for @reminderCheckDialog.
  ///
  /// In en, this message translates to:
  /// **'Reality checks in reminders'**
  String get reminderCheckDialog;

  /// No description provided for @reminderCheckDialogHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one. A notification can show all selected checks or shuffle a smaller mix.'**
  String get reminderCheckDialogHelp;

  /// No description provided for @reminderManageCheck.
  ///
  /// In en, this message translates to:
  /// **'Manage {name}'**
  String reminderManageCheck(String name);

  /// No description provided for @reminderEditCheck.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get reminderEditCheck;

  /// No description provided for @reminderRemoveCheck.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get reminderRemoveCheck;

  /// No description provided for @reminderAddCheck.
  ///
  /// In en, this message translates to:
  /// **'Add custom check'**
  String get reminderAddCheck;

  /// No description provided for @reminderCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get reminderCancel;

  /// No description provided for @reminderUseChecks.
  ///
  /// In en, this message translates to:
  /// **'Use selected checks'**
  String get reminderUseChecks;

  /// No description provided for @reminderDateTime.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String reminderDateTime(String date, String time);

  /// No description provided for @realityCheckStandardLabel.
  ///
  /// In en, this message translates to:
  /// **'Ask and observe'**
  String get realityCheckStandardLabel;

  /// No description provided for @realityCheckStandardPrompt.
  ///
  /// In en, this message translates to:
  /// **'Am I dreaming? Pause and notice what is happening around you.'**
  String get realityCheckStandardPrompt;

  /// No description provided for @realityCheckFingerThroughPalmLabel.
  ///
  /// In en, this message translates to:
  /// **'Finger through palm'**
  String get realityCheckFingerThroughPalmLabel;

  /// No description provided for @realityCheckFingerThroughPalmPrompt.
  ///
  /// In en, this message translates to:
  /// **'Gently press one finger against your opposite palm. Does it pass through unexpectedly? Never force it.'**
  String get realityCheckFingerThroughPalmPrompt;

  /// No description provided for @realityCheckStretchFingerLabel.
  ///
  /// In en, this message translates to:
  /// **'Finger stretch'**
  String get realityCheckStretchFingerLabel;

  /// No description provided for @realityCheckStretchFingerPrompt.
  ///
  /// In en, this message translates to:
  /// **'Lightly tug a finger without bending or forcing it. Does it seem to stretch in an impossible way?'**
  String get realityCheckStretchFingerPrompt;

  /// No description provided for @realityCheckPinchNoseLabel.
  ///
  /// In en, this message translates to:
  /// **'Pinch nose and breathe'**
  String get realityCheckPinchNoseLabel;

  /// No description provided for @realityCheckPinchNosePrompt.
  ///
  /// In en, this message translates to:
  /// **'Gently pinch your nostrils and try one light breath through your nose. Let go right away. Does air still pass?'**
  String get realityCheckPinchNosePrompt;

  /// No description provided for @realityCheckReadTwiceLabel.
  ///
  /// In en, this message translates to:
  /// **'Read twice'**
  String get realityCheckReadTwiceLabel;

  /// No description provided for @realityCheckReadTwicePrompt.
  ///
  /// In en, this message translates to:
  /// **'Read a short line. Look away, then reread it. Did anything change?'**
  String get realityCheckReadTwicePrompt;

  /// No description provided for @realityCheckCountFingersLabel.
  ///
  /// In en, this message translates to:
  /// **'Count your fingers'**
  String get realityCheckCountFingersLabel;

  /// No description provided for @realityCheckCountFingersPrompt.
  ///
  /// In en, this message translates to:
  /// **'Look at one hand and count your fingers slowly. Look again. Is anything unusual?'**
  String get realityCheckCountFingersPrompt;

  /// No description provided for @realityCheckCheckTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Check the time twice'**
  String get realityCheckCheckTimeLabel;

  /// No description provided for @realityCheckCheckTimePrompt.
  ///
  /// In en, this message translates to:
  /// **'Look at a clock, look away, then check again. Did the time or display change unexpectedly?'**
  String get realityCheckCheckTimePrompt;

  /// No description provided for @realityCheckSimpleMathLabel.
  ///
  /// In en, this message translates to:
  /// **'Do simple math'**
  String get realityCheckSimpleMathLabel;

  /// No description provided for @realityCheckSimpleMathPrompt.
  ///
  /// In en, this message translates to:
  /// **'Try a simple sum in your head, then check it again. Does the answer stay consistent?'**
  String get realityCheckSimpleMathPrompt;

  /// No description provided for @realityCheckMentalFlightLabel.
  ///
  /// In en, this message translates to:
  /// **'Imagine floating'**
  String get realityCheckMentalFlightLabel;

  /// No description provided for @realityCheckMentalFlightPrompt.
  ///
  /// In en, this message translates to:
  /// **'With your feet on the ground, imagine floating or flying. Notice what happens. Never actually jump.'**
  String get realityCheckMentalFlightPrompt;

  /// No description provided for @realityCheckCheckReflectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Check a reflection'**
  String get realityCheckCheckReflectionLabel;

  /// No description provided for @realityCheckCheckReflectionPrompt.
  ///
  /// In en, this message translates to:
  /// **'If a mirror is nearby, look away and back. Does anything about the reflection seem off?'**
  String get realityCheckCheckReflectionPrompt;

  /// No description provided for @realityCheckPersonalTotemLabel.
  ///
  /// In en, this message translates to:
  /// **'Personal totem'**
  String get realityCheckPersonalTotemLabel;

  /// No description provided for @realityCheckPersonalTotemPrompt.
  ///
  /// In en, this message translates to:
  /// **'Think of your usual reality-check object. Does it look or behave the way you expect?'**
  String get realityCheckPersonalTotemPrompt;

  /// No description provided for @realityCheckTraceStepsLabel.
  ///
  /// In en, this message translates to:
  /// **'Trace your steps'**
  String get realityCheckTraceStepsLabel;

  /// No description provided for @realityCheckTraceStepsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Think back a few minutes. What were you doing, and how did you get here?'**
  String get realityCheckTraceStepsPrompt;

  /// No description provided for @stereoCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Stereo check'**
  String get stereoCheckTitle;

  /// No description provided for @stereoCheckBack.
  ///
  /// In en, this message translates to:
  /// **'Back from stereo check'**
  String get stereoCheckBack;

  /// No description provided for @stereoCheckInstructions.
  ///
  /// In en, this message translates to:
  /// **'Put on your headphones or earbuds and set a comfortable volume. Play each tone in turn. You should hear Left only on your left, and Right only on your right.'**
  String get stereoCheckInstructions;

  /// No description provided for @stereoCheckPlayLeft.
  ///
  /// In en, this message translates to:
  /// **'Play left tone'**
  String get stereoCheckPlayLeft;

  /// No description provided for @stereoCheckPlayRight.
  ///
  /// In en, this message translates to:
  /// **'Play right tone'**
  String get stereoCheckPlayRight;

  /// No description provided for @stereoCheckStop.
  ///
  /// In en, this message translates to:
  /// **'Stop test'**
  String get stereoCheckStop;

  /// No description provided for @stereoCheckStopped.
  ///
  /// In en, this message translates to:
  /// **'Stereo test stopped.'**
  String get stereoCheckStopped;

  /// No description provided for @stereoCheckBusy.
  ///
  /// In en, this message translates to:
  /// **'Stop the current session before testing stereo.'**
  String get stereoCheckBusy;

  /// No description provided for @stereoCheckLeftSent.
  ///
  /// In en, this message translates to:
  /// **'Left tone sent. You should hear it only on the left.'**
  String get stereoCheckLeftSent;

  /// No description provided for @stereoCheckRightSent.
  ///
  /// In en, this message translates to:
  /// **'Right tone sent. You should hear it only on the right.'**
  String get stereoCheckRightSent;

  /// No description provided for @stereoCheckNotStarted.
  ///
  /// In en, this message translates to:
  /// **'The tone did not start. Stop any active audio and try again.'**
  String get stereoCheckNotStarted;

  /// No description provided for @stereoCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play the test tone. Check your audio output and try again.'**
  String get stereoCheckFailed;

  /// No description provided for @stereoCheckTroubleshooting.
  ///
  /// In en, this message translates to:
  /// **'If both tones come from both sides, check whether mono audio is enabled. If they are reversed, check how you are wearing your headphones. This is an optional offline test.'**
  String get stereoCheckTroubleshooting;

  /// No description provided for @previewTextTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation preview'**
  String get previewTextTitle;

  /// No description provided for @previewTextNotice.
  ///
  /// In en, this message translates to:
  /// **'Provisional text only. The official recording and its cues are still in English.'**
  String get previewTextNotice;

  /// No description provided for @previewTextNoAudio.
  ///
  /// In en, this message translates to:
  /// **'No official translated audio is included.'**
  String get previewTextNoAudio;

  /// No description provided for @previewTextUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The translation could not be opened.'**
  String get previewTextUnavailable;

  /// No description provided for @previewTextSpoken.
  ///
  /// In en, this message translates to:
  /// **'Spoken cue'**
  String get previewTextSpoken;

  /// No description provided for @previewTextScript.
  ///
  /// In en, this message translates to:
  /// **'Script'**
  String get previewTextScript;

  /// No description provided for @previewFullSpanishTitle.
  ///
  /// In en, this message translates to:
  /// **'Full Spanish session script'**
  String get previewFullSpanishTitle;

  /// No description provided for @previewFullSpanishNotice.
  ///
  /// In en, this message translates to:
  /// **'Provisional text for the default Nutricia session. Optional stages, playback, and recording are not included.'**
  String get previewFullSpanishNotice;

  /// No description provided for @aboutHeading.
  ///
  /// In en, this message translates to:
  /// **'About OCF'**
  String get aboutHeading;

  /// No description provided for @aboutReadingBuild.
  ///
  /// In en, this message translates to:
  /// **'Reading build information…'**
  String get aboutReadingBuild;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version: {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutChangelog.
  ///
  /// In en, this message translates to:
  /// **'App changelog'**
  String get aboutChangelog;

  /// No description provided for @aboutBuildNumber.
  ///
  /// In en, this message translates to:
  /// **'Build number: {buildNumber}'**
  String aboutBuildNumber(String buildNumber);

  /// No description provided for @aboutBuildDateUtc.
  ///
  /// In en, this message translates to:
  /// **'Build date (UTC): {buildDateUtc}'**
  String aboutBuildDateUtc(String buildDateUtc);

  /// No description provided for @aboutDetailsCopied.
  ///
  /// In en, this message translates to:
  /// **'Build details copied.'**
  String get aboutDetailsCopied;

  /// No description provided for @aboutCopyDetails.
  ///
  /// In en, this message translates to:
  /// **'Copy build details'**
  String get aboutCopyDetails;

  /// No description provided for @aboutDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'App diagnostics'**
  String get aboutDiagnostics;

  /// No description provided for @aboutPrivacyAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android app privacy policy'**
  String get aboutPrivacyAndroid;

  /// No description provided for @aboutSourceContribute.
  ///
  /// In en, this message translates to:
  /// **'Source code and contribute'**
  String get aboutSourceContribute;

  /// No description provided for @aboutCommunityDiscord.
  ///
  /// In en, this message translates to:
  /// **'OCF Community Discord'**
  String get aboutCommunityDiscord;

  /// No description provided for @changelogOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the changelog. Try again'**
  String get changelogOpenFailed;

  /// No description provided for @changelogOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening app changelog'**
  String get changelogOpening;

  /// No description provided for @changelogInstalledWithVersion.
  ///
  /// In en, this message translates to:
  /// **'Installed version: {installedVersion}'**
  String changelogInstalledWithVersion(String installedVersion);

  /// No description provided for @changelogInstalledNotesMissing.
  ///
  /// In en, this message translates to:
  /// **'No notes for this installed version are bundled.'**
  String get changelogInstalledNotesMissing;

  /// No description provided for @changelogAllNotesMissing.
  ///
  /// In en, this message translates to:
  /// **'No release notes are bundled.'**
  String get changelogAllNotesMissing;

  /// No description provided for @changelogLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest bundled release'**
  String get changelogLatest;

  /// No description provided for @changelogOlder.
  ///
  /// In en, this message translates to:
  /// **'Older releases'**
  String get changelogOlder;

  /// No description provided for @changelogInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed version'**
  String get changelogInstalled;

  /// No description provided for @diagnosticsCleared.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics cleared.'**
  String get diagnosticsCleared;

  /// No description provided for @diagnosticsClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not clear saved diagnostics.'**
  String get diagnosticsClearFailed;

  /// No description provided for @diagnosticsReading.
  ///
  /// In en, this message translates to:
  /// **'Reading diagnostics'**
  String get diagnosticsReading;

  /// No description provided for @diagnosticsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'OCF keeps a small log of app steps and failure codes on this device. It does not include your titles, recordings, settings, file paths, or raw errors. Nothing is sent automatically.'**
  String get diagnosticsPrivacy;

  /// No description provided for @diagnosticsReview.
  ///
  /// In en, this message translates to:
  /// **'Review issue report'**
  String get diagnosticsReview;

  /// No description provided for @diagnosticsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get diagnosticsRefresh;

  /// No description provided for @diagnosticsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear diagnostics'**
  String get diagnosticsClear;

  /// No description provided for @diagnosticsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Saved diagnostics are unavailable. Some recent events may only be available until the app closes.'**
  String get diagnosticsUnavailable;

  /// No description provided for @diagnosticsRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent app events'**
  String get diagnosticsRecent;

  /// No description provided for @diagnosticsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No diagnostic events yet.'**
  String get diagnosticsEmpty;

  /// No description provided for @diagnosticsScreenshotFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not preview that screenshot. Choose a still PNG or JPEG under 8 MB.'**
  String get diagnosticsScreenshotFailed;

  /// No description provided for @diagnosticsActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete that action. You can select the report text below.'**
  String get diagnosticsActionFailed;

  /// No description provided for @diagnosticsShareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Android sharing is not available.'**
  String get diagnosticsShareUnavailable;

  /// No description provided for @diagnosticsShareCanceled.
  ///
  /// In en, this message translates to:
  /// **'Sharing canceled.'**
  String get diagnosticsShareCanceled;

  /// No description provided for @diagnosticsScreenshotPrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the screenshot. Remove it and retry, or attach it yourself.'**
  String get diagnosticsScreenshotPrepareFailed;

  /// No description provided for @diagnosticsShareOpened.
  ///
  /// In en, this message translates to:
  /// **'Android share sheet opened.'**
  String get diagnosticsShareOpened;

  /// No description provided for @diagnosticsShareOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the share sheet. Copy the report or attach the image yourself.'**
  String get diagnosticsShareOpenFailed;

  /// No description provided for @diagnosticsCopied.
  ///
  /// In en, this message translates to:
  /// **'Reviewed report copied.'**
  String get diagnosticsCopied;

  /// No description provided for @diagnosticsEmailOpened.
  ///
  /// In en, this message translates to:
  /// **'Email draft opened. OCF did not send it.'**
  String get diagnosticsEmailOpened;

  /// No description provided for @diagnosticsEmailFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open an email draft. Copy the report and email {support}.'**
  String diagnosticsEmailFailed(String support);

  /// No description provided for @diagnosticsGithubOpened.
  ///
  /// In en, this message translates to:
  /// **'GitHub opened. Paste the report if you choose to post it.'**
  String get diagnosticsGithubOpened;

  /// No description provided for @diagnosticsGithubFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open GitHub. Copy the report and visit the OCF app Issues page.'**
  String get diagnosticsGithubFailed;

  /// No description provided for @diagnosticsPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing report'**
  String get diagnosticsPreparing;

  /// No description provided for @diagnosticsInstructions.
  ///
  /// In en, this message translates to:
  /// **'Review the exact report below. Add what happened in your draft and leave out private details. Email opens a draft. GitHub issues are public: copy this report, then open GitHub and paste it only if you want to share it. OCF does not send or post anything.'**
  String get diagnosticsInstructions;

  /// No description provided for @diagnosticsNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'What were you trying to do? (optional)'**
  String get diagnosticsNoteLabel;

  /// No description provided for @diagnosticsNoteHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave out personal information, passwords and private links.'**
  String get diagnosticsNoteHelp;

  /// No description provided for @diagnosticsIncludeDevice.
  ///
  /// In en, this message translates to:
  /// **'Include device make/model'**
  String get diagnosticsIncludeDevice;

  /// No description provided for @diagnosticsReadingDevice.
  ///
  /// In en, this message translates to:
  /// **'Reading make/model…'**
  String get diagnosticsReadingDevice;

  /// No description provided for @diagnosticsDeviceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Make/model is not available on this device.'**
  String get diagnosticsDeviceUnavailable;

  /// No description provided for @diagnosticsDeviceOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional. Off unless you include it.'**
  String get diagnosticsDeviceOptional;

  /// No description provided for @diagnosticsReportText.
  ///
  /// In en, this message translates to:
  /// **'Report text'**
  String get diagnosticsReportText;

  /// No description provided for @diagnosticsEmailTo.
  ///
  /// In en, this message translates to:
  /// **'Email to: ocf-app@ocfproject.org'**
  String get diagnosticsEmailTo;

  /// No description provided for @diagnosticsSubjectDisplay.
  ///
  /// In en, this message translates to:
  /// **'Email subject and GitHub title: {subject}'**
  String diagnosticsSubjectDisplay(String subject);

  /// No description provided for @diagnosticsGithubLink.
  ///
  /// In en, this message translates to:
  /// **'GitHub: github.com/ocfproject-org/ocf-app/issues'**
  String get diagnosticsGithubLink;

  /// No description provided for @diagnosticsGithubDraft.
  ///
  /// In en, this message translates to:
  /// **'GitHub draft text: {githubBody}'**
  String diagnosticsGithubDraft(String githubBody);

  /// No description provided for @diagnosticsScreenshotGuidance.
  ///
  /// In en, this message translates to:
  /// **'Optional screenshot: check for personal details. Email and GitHub draft buttons do not attach images. If you want to add one there, attach it from your device after opening the draft.'**
  String get diagnosticsScreenshotGuidance;

  /// No description provided for @diagnosticsChooseScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Preview a screenshot'**
  String get diagnosticsChooseScreenshot;

  /// No description provided for @diagnosticsReplaceScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Choose a different screenshot'**
  String get diagnosticsReplaceScreenshot;

  /// No description provided for @diagnosticsRemoveScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Remove screenshot'**
  String get diagnosticsRemoveScreenshot;

  /// No description provided for @diagnosticsScreenshotUnavailable.
  ///
  /// In en, this message translates to:
  /// **'In-app screenshot preview is not available on this platform.'**
  String get diagnosticsScreenshotUnavailable;

  /// No description provided for @diagnosticsScreenshotAccessibility.
  ///
  /// In en, this message translates to:
  /// **'Selected screenshot, local review only'**
  String get diagnosticsScreenshotAccessibility;

  /// No description provided for @diagnosticsShareGuidance.
  ///
  /// In en, this message translates to:
  /// **'Share on this device opens Android’s share sheet with the reviewed text and, if selected, the previewed image. You choose the receiving app. The receiving app may keep a copy.'**
  String get diagnosticsShareGuidance;

  /// No description provided for @diagnosticsShare.
  ///
  /// In en, this message translates to:
  /// **'Share on this device'**
  String get diagnosticsShare;

  /// No description provided for @diagnosticsCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get diagnosticsCopy;

  /// No description provided for @diagnosticsEmail.
  ///
  /// In en, this message translates to:
  /// **'Open email draft'**
  String get diagnosticsEmail;

  /// No description provided for @diagnosticsGithub.
  ///
  /// In en, this message translates to:
  /// **'Open GitHub draft'**
  String get diagnosticsGithub;

  /// No description provided for @aboutNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get aboutNotRecorded;

  /// No description provided for @storageActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish the storage action.'**
  String get storageActionFailed;

  /// No description provided for @storageChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get storageChecking;

  /// No description provided for @storageSizeBytes.
  ///
  /// In en, this message translates to:
  /// **'{bytes} B'**
  String storageSizeBytes(String bytes);

  /// No description provided for @storageSizeKiB.
  ///
  /// In en, this message translates to:
  /// **'{size} KiB'**
  String storageSizeKiB(String size);

  /// No description provided for @storageSizeMiB.
  ///
  /// In en, this message translates to:
  /// **'{size} MiB'**
  String storageSizeMiB(String size);

  /// No description provided for @storageRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove offline recordings?'**
  String get storageRemoveTitle;

  /// No description provided for @storageRemoveExplanation.
  ///
  /// In en, this message translates to:
  /// **'Individually pinned recordings will be removed. Whole editions, exported copies, your own audio, sessions and settings will stay.'**
  String get storageRemoveExplanation;

  /// No description provided for @storageRemoveDownloads.
  ///
  /// In en, this message translates to:
  /// **'Remove downloads'**
  String get storageRemoveDownloads;

  /// No description provided for @storageFreed.
  ///
  /// In en, this message translates to:
  /// **'Freed {size}.'**
  String storageFreed(String size);

  /// No description provided for @storageFreedPartial.
  ///
  /// In en, this message translates to:
  /// **'Freed {size}. {skipped} files could not be removed.'**
  String storageFreedPartial(String size, String skipped);

  /// No description provided for @storageCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy app data to another folder?'**
  String get storageCopyTitle;

  /// No description provided for @storageCopyExplanation.
  ///
  /// In en, this message translates to:
  /// **'OCF will use the new folder after you quit and reopen the app. Your existing data stays where it is as a backup. The copy needs room for all your app data, including offline recordings.'**
  String get storageCopyExplanation;

  /// No description provided for @storageChooseParent.
  ///
  /// In en, this message translates to:
  /// **'Choose parent folder'**
  String get storageChooseParent;

  /// No description provided for @storageHeading.
  ///
  /// In en, this message translates to:
  /// **'Local storage'**
  String get storageHeading;

  /// No description provided for @storageBack.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get storageBack;

  /// No description provided for @storageTemporaryHeading.
  ///
  /// In en, this message translates to:
  /// **'Temporary official audio'**
  String get storageTemporaryHeading;

  /// No description provided for @storageTemporaryExplanation.
  ///
  /// In en, this message translates to:
  /// **'Clears temporary plays and reusable Smart Play audio. Keeps the catalog list, offline downloads, your recordings, sessions and settings.'**
  String get storageTemporaryExplanation;

  /// No description provided for @storageClearTemporary.
  ///
  /// In en, this message translates to:
  /// **'Clear temporary audio'**
  String get storageClearTemporary;

  /// No description provided for @storageIndividualHeading.
  ///
  /// In en, this message translates to:
  /// **'Individually kept offline'**
  String get storageIndividualHeading;

  /// No description provided for @storageWholePath.
  ///
  /// In en, this message translates to:
  /// **'To remove or copy a whole edition, go to Play → Browse official recordings → Download a whole edition.'**
  String get storageWholePath;

  /// No description provided for @storageIndividualExplanation.
  ///
  /// In en, this message translates to:
  /// **'Official recordings you explicitly kept on this device.'**
  String get storageIndividualExplanation;

  /// No description provided for @storageRemoveOffline.
  ///
  /// In en, this message translates to:
  /// **'Remove offline downloads'**
  String get storageRemoveOffline;

  /// No description provided for @storageRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh storage sizes'**
  String get storageRefresh;

  /// No description provided for @storageExportHeading.
  ///
  /// In en, this message translates to:
  /// **'Session export folder'**
  String get storageExportHeading;

  /// No description provided for @storageExportUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This folder is unavailable. Save As will use another location.'**
  String get storageExportUnavailable;

  /// No description provided for @storageExportExplanation.
  ///
  /// In en, this message translates to:
  /// **'The suggested folder for session ZIP and JSON exports. You can still choose a different folder when saving. Existing files and app data do not move.'**
  String get storageExportExplanation;

  /// No description provided for @storageChooseExport.
  ///
  /// In en, this message translates to:
  /// **'Choose export folder'**
  String get storageChooseExport;

  /// No description provided for @storageResetExport.
  ///
  /// In en, this message translates to:
  /// **'Reset export folder'**
  String get storageResetExport;

  /// No description provided for @storageDataHeading.
  ///
  /// In en, this message translates to:
  /// **'App data folder'**
  String get storageDataHeading;

  /// No description provided for @storagePreviousFolder.
  ///
  /// In en, this message translates to:
  /// **'Previous folder, kept as a backup:'**
  String get storagePreviousFolder;

  /// No description provided for @storagePendingFolder.
  ///
  /// In en, this message translates to:
  /// **'Quit and reopen OCF to copy app data and switch to:'**
  String get storagePendingFolder;

  /// No description provided for @storageCancelFolder.
  ///
  /// In en, this message translates to:
  /// **'Cancel folder change'**
  String get storageCancelFolder;

  /// No description provided for @storageChooseData.
  ///
  /// In en, this message translates to:
  /// **'Choose app data folder'**
  String get storageChooseData;

  /// No description provided for @storageAndroidStorage.
  ///
  /// In en, this message translates to:
  /// **'Android keeps the app’s recordings, settings and sessions in its private app storage. Export sessions you want to move elsewhere.'**
  String get storageAndroidStorage;

  /// No description provided for @storageCheckingSemantics.
  ///
  /// In en, this message translates to:
  /// **'Checking local storage'**
  String get storageCheckingSemantics;

  /// No description provided for @nativeBackupCancelled.
  ///
  /// In en, this message translates to:
  /// **'Backup operation cancelled.'**
  String get nativeBackupCancelled;

  /// No description provided for @nativeBackupDataBusy.
  ///
  /// In en, this message translates to:
  /// **'Local data is busy. Finish the other change and try again.'**
  String get nativeBackupDataBusy;

  /// No description provided for @nativeBackupPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'The document picker could not finish.'**
  String get nativeBackupPickerFailed;

  /// No description provided for @nativeBackupOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the backup operation. Check available storage and try again.'**
  String get nativeBackupOperationFailed;

  /// No description provided for @nativeBackupPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing and verifying your backup'**
  String get nativeBackupPreparing;

  /// No description provided for @nativeBackupSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving and verifying your backup'**
  String get nativeBackupSaving;

  /// No description provided for @nativeBackupSaveCanceled.
  ///
  /// In en, this message translates to:
  /// **'Save cancelled. You can choose another location.'**
  String get nativeBackupSaveCanceled;

  /// No description provided for @nativeBackupSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved and verified {name}.'**
  String nativeBackupSaved(String name);

  /// No description provided for @nativeBackupOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening backup'**
  String get nativeBackupOpening;

  /// No description provided for @nativeBackupOpenCanceled.
  ///
  /// In en, this message translates to:
  /// **'Open cancelled.'**
  String get nativeBackupOpenCanceled;

  /// No description provided for @nativeBackupRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring reviewed data'**
  String get nativeBackupRestoring;

  /// No description provided for @nativeBackupRestorePlayback.
  ///
  /// In en, this message translates to:
  /// **'Stop playback before restoring an app backup.'**
  String get nativeBackupRestorePlayback;

  /// No description provided for @nativeBackupRestoreReopen.
  ///
  /// In en, this message translates to:
  /// **'Backup restored. Reopen OCF to refresh the restored data.'**
  String get nativeBackupRestoreReopen;

  /// No description provided for @nativeBackupRestoreFinished.
  ///
  /// In en, this message translates to:
  /// **'Restore finished. Added {files} files and {takes} reusable voice takes.'**
  String nativeBackupRestoreFinished(String files, String takes);

  /// No description provided for @nativeBackupOpeningReview.
  ///
  /// In en, this message translates to:
  /// **'Opening saved backup review'**
  String get nativeBackupOpeningReview;

  /// No description provided for @nativeBackupReviewingChanges.
  ///
  /// In en, this message translates to:
  /// **'Reviewing local changes'**
  String get nativeBackupReviewingChanges;

  /// No description provided for @nativeBackupCheckingChanges.
  ///
  /// In en, this message translates to:
  /// **'Checking backup and reviewing changes'**
  String get nativeBackupCheckingChanges;

  /// No description provided for @nativeBackupGuidance.
  ///
  /// In en, this message translates to:
  /// **'Keep a backup outside the app before uninstalling or switching between the preview and store versions. The backup can contain personal voice clips, sessions, settings, and practice data. It does not include downloaded official audio.'**
  String get nativeBackupGuidance;

  /// No description provided for @nativeBackupPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare an app backup'**
  String get nativeBackupPrepare;

  /// No description provided for @nativeBackupOpen.
  ///
  /// In en, this message translates to:
  /// **'Open an app backup'**
  String get nativeBackupOpen;

  /// No description provided for @nativeBackupNotify.
  ///
  /// In en, this message translates to:
  /// **'Notify when the next backup can be reviewed'**
  String get nativeBackupNotify;

  /// No description provided for @nativeBackupNotifyHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional. The alert contains no backup details. If Android stops the app before preparation finishes, reopen the backup to retry.'**
  String get nativeBackupNotifyHelp;

  /// No description provided for @nativeBackupRecheck.
  ///
  /// In en, this message translates to:
  /// **'Recheck saved backup'**
  String get nativeBackupRecheck;

  /// No description provided for @nativeBackupDiscardSavedProgress.
  ///
  /// In en, this message translates to:
  /// **'Discarding saved backup review'**
  String get nativeBackupDiscardSavedProgress;

  /// No description provided for @nativeBackupDiscardSaved.
  ///
  /// In en, this message translates to:
  /// **'Discard saved backup review'**
  String get nativeBackupDiscardSaved;

  /// No description provided for @nativeBackupCancelPreparation.
  ///
  /// In en, this message translates to:
  /// **'Cancel preparation'**
  String get nativeBackupCancelPreparation;

  /// No description provided for @nativeBackupReadyToSave.
  ///
  /// In en, this message translates to:
  /// **'Ready to save: {sessions} sessions and {reusableTakes} reusable voice takes.'**
  String nativeBackupReadyToSave(String sessions, String reusableTakes);

  /// No description provided for @nativeBackupUnresolvedExport.
  ///
  /// In en, this message translates to:
  /// **'{unresolvedMedia} media references could not be included.'**
  String nativeBackupUnresolvedExport(String unresolvedMedia);

  /// No description provided for @nativeBackupSaveAs.
  ///
  /// In en, this message translates to:
  /// **'Save backup as…'**
  String get nativeBackupSaveAs;

  /// No description provided for @nativeBackupReview.
  ///
  /// In en, this message translates to:
  /// **'Review: {reviewName}'**
  String nativeBackupReview(String reviewName);

  /// No description provided for @nativeBackupConflictPreservation.
  ///
  /// In en, this message translates to:
  /// **'Existing conflicting files and recordings will be kept. Only reviewed additions and compatible records are restored.'**
  String get nativeBackupConflictPreservation;

  /// No description provided for @nativeBackupRestoreSummary.
  ///
  /// In en, this message translates to:
  /// **'{sessions} sessions in the backup · {reusableTakes} new reusable voice takes'**
  String nativeBackupRestoreSummary(String sessions, String reusableTakes);

  /// No description provided for @nativeBackupRestoreConflict.
  ///
  /// In en, this message translates to:
  /// **'{conflictingGroups} conflicting file groups and {conflictingTakes} conflicting takes kept as-is'**
  String nativeBackupRestoreConflict(
    String conflictingGroups,
    String conflictingTakes,
  );

  /// No description provided for @nativeBackupUnresolvedRestore.
  ///
  /// In en, this message translates to:
  /// **'{unresolvedMedia} media references still need their source files.'**
  String nativeBackupUnresolvedRestore(String unresolvedMedia);

  /// No description provided for @nativeBackupLibraryCounts.
  ///
  /// In en, this message translates to:
  /// **'Library records: {added} new, {duplicates} already present, {conflicts} conflicting.'**
  String nativeBackupLibraryCounts(
    String added,
    String duplicates,
    String conflicts,
  );

  /// No description provided for @nativeBackupRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore reviewed data'**
  String get nativeBackupRestore;

  /// No description provided for @nativeBackupClosingReview.
  ///
  /// In en, this message translates to:
  /// **'Closing backup review'**
  String get nativeBackupClosingReview;

  /// No description provided for @nativeBackupDiscardReview.
  ///
  /// In en, this message translates to:
  /// **'Discard backup review'**
  String get nativeBackupDiscardReview;

  /// No description provided for @nativeBackupRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Interrupted backup restore'**
  String get nativeBackupRecoveryTitle;

  /// No description provided for @nativeBackupRecoveryBlocked.
  ///
  /// In en, this message translates to:
  /// **'OCF could not safely finish recovering an interrupted restore, so it did not open your library.'**
  String get nativeBackupRecoveryBlocked;

  /// No description provided for @nativeBackupRecoverySafety.
  ///
  /// In en, this message translates to:
  /// **'Do not uninstall OCF, clear app data, or delete the backup. If your app data is on a disconnected drive, reconnect it and reopen OCF. If this persists, keep the data folder and external backup as they are.'**
  String get nativeBackupRecoverySafety;

  /// No description provided for @webBackupShowSection.
  ///
  /// In en, this message translates to:
  /// **'Show {name} ({count})'**
  String webBackupShowSection(String name, String count);

  /// No description provided for @webBackupHideSection.
  ///
  /// In en, this message translates to:
  /// **'Hide {name} ({count})'**
  String webBackupHideSection(String name, String count);

  /// No description provided for @webBackupImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import this backup. Check the file or review it again. Saved data was not replaced.'**
  String get webBackupImportFailed;

  /// No description provided for @webBackupPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'The document picker could not read the backup.'**
  String get webBackupPickerFailed;

  /// No description provided for @webBackupOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish the backup action.'**
  String get webBackupOperationFailed;

  /// No description provided for @webBackupReviewedAndSaved.
  ///
  /// In en, this message translates to:
  /// **'Website backup reviewed and saved on this device.'**
  String get webBackupReviewedAndSaved;

  /// No description provided for @webBackupHumanPlusPrep.
  ///
  /// In en, this message translates to:
  /// **'Official Human Plus preparation'**
  String get webBackupHumanPlusPrep;

  /// No description provided for @webBackupOcfPrep.
  ///
  /// In en, this message translates to:
  /// **'OCF Preparation Learning'**
  String get webBackupOcfPrep;

  /// No description provided for @webBackupUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown entry'**
  String get webBackupUnknown;

  /// No description provided for @webBackupPrivateLibrary.
  ///
  /// In en, this message translates to:
  /// **'Private library'**
  String get webBackupPrivateLibrary;

  /// No description provided for @webBackupSitePreferences.
  ///
  /// In en, this message translates to:
  /// **'Site and audio preferences'**
  String get webBackupSitePreferences;

  /// No description provided for @webBackupSiteBackup.
  ///
  /// In en, this message translates to:
  /// **'Site backup'**
  String get webBackupSiteBackup;

  /// No description provided for @webBackupCounts.
  ///
  /// In en, this message translates to:
  /// **'{added} new · {duplicates} already saved · {conflicts} conflicts'**
  String webBackupCounts(String added, String duplicates, String conflicts);

  /// No description provided for @webBackupHeading.
  ///
  /// In en, this message translates to:
  /// **'Website backups'**
  String get webBackupHeading;

  /// No description provided for @webBackupGuidance.
  ///
  /// In en, this message translates to:
  /// **'Bring your OCF website data into the app from a backup file. Nothing is uploaded.'**
  String get webBackupGuidance;

  /// No description provided for @webBackupChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose website backup'**
  String get webBackupChoose;

  /// No description provided for @webBackupChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking backup'**
  String get webBackupChecking;

  /// No description provided for @webBackupSectionCounts.
  ///
  /// In en, this message translates to:
  /// **'{section}: {counts}'**
  String webBackupSectionCounts(String section, String counts);

  /// No description provided for @webBackupLibraryPreserve.
  ///
  /// In en, this message translates to:
  /// **'Existing items stay. A conflicting personal line is kept as a separate copy.'**
  String get webBackupLibraryPreserve;

  /// No description provided for @webBackupSitePreserve.
  ///
  /// In en, this message translates to:
  /// **'Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change.'**
  String get webBackupSitePreserve;

  /// No description provided for @webBackupSmartPreserve.
  ///
  /// In en, this message translates to:
  /// **'Web Smart Play selections are kept for review, not automatically applied to the player.'**
  String get webBackupSmartPreserve;

  /// No description provided for @webBackupReplaceConflicting.
  ///
  /// In en, this message translates to:
  /// **'Replace conflicting copies of imported website settings'**
  String get webBackupReplaceConflicting;

  /// No description provided for @webBackupReplaceHelp.
  ///
  /// In en, this message translates to:
  /// **'Does not replace native audio settings or learned history.'**
  String get webBackupReplaceHelp;

  /// No description provided for @webBackupConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm import'**
  String get webBackupConfirm;

  /// No description provided for @webBackupCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel import'**
  String get webBackupCancel;

  /// No description provided for @webBackupSummaryHelp.
  ///
  /// In en, this message translates to:
  /// **'This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations.'**
  String get webBackupSummaryHelp;

  /// No description provided for @webBackupSavedSettings.
  ///
  /// In en, this message translates to:
  /// **'Saved website settings'**
  String get webBackupSavedSettings;

  /// No description provided for @webBackupSiteDetails.
  ///
  /// In en, this message translates to:
  /// **'Theme: {theme} · Edition: {edition} · Format: {format}'**
  String webBackupSiteDetails(String theme, String edition, String format);

  /// No description provided for @webBackupThemeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This theme is saved as a preference from the website. It is not available in the app.'**
  String get webBackupThemeUnavailable;

  /// No description provided for @webBackupApplyTheme.
  ///
  /// In en, this message translates to:
  /// **'Use this theme in the app'**
  String get webBackupApplyTheme;

  /// No description provided for @webBackupSavedSmart.
  ///
  /// In en, this message translates to:
  /// **'Saved website Smart Play selections (not active in the player)'**
  String get webBackupSavedSmart;

  /// No description provided for @webBackupSmartDefault.
  ///
  /// In en, this message translates to:
  /// **'Default: {mode}'**
  String webBackupSmartDefault(String mode);

  /// No description provided for @webBackupSessionSettings.
  ///
  /// In en, this message translates to:
  /// **'session settings'**
  String get webBackupSessionSettings;

  /// No description provided for @webBackupLearnedHistory.
  ///
  /// In en, this message translates to:
  /// **'learned history'**
  String get webBackupLearnedHistory;

  /// No description provided for @webBackupGuideDetails.
  ///
  /// In en, this message translates to:
  /// **'Guide · {locale} · {fingerprint}'**
  String webBackupGuideDetails(String locale, String fingerprint);

  /// No description provided for @webBackupAffirmations.
  ///
  /// In en, this message translates to:
  /// **'affirmations'**
  String get webBackupAffirmations;

  /// No description provided for @webBackupSavedWebsiteFavorite.
  ///
  /// In en, this message translates to:
  /// **'Saved website favorite'**
  String get webBackupSavedWebsiteFavorite;

  /// No description provided for @webBackupFlaggedSessions.
  ///
  /// In en, this message translates to:
  /// **'favorite and to-do sessions'**
  String get webBackupFlaggedSessions;

  /// No description provided for @webBackupToDo.
  ///
  /// In en, this message translates to:
  /// **'To do'**
  String get webBackupToDo;

  /// No description provided for @webBackupRoutineCues.
  ///
  /// In en, this message translates to:
  /// **'routine cues'**
  String get webBackupRoutineCues;

  /// No description provided for @webBackupHistoricalHumanPlus.
  ///
  /// In en, this message translates to:
  /// **'Historical Human Plus'**
  String get webBackupHistoricalHumanPlus;

  /// No description provided for @webBackupCustomCue.
  ///
  /// In en, this message translates to:
  /// **'Custom cue'**
  String get webBackupCustomCue;

  /// No description provided for @timelineEditorOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the saved timeline. The existing file was not changed.'**
  String get timelineEditorOpenError;

  /// No description provided for @timelineEditorNamedSaved.
  ///
  /// In en, this message translates to:
  /// **'Named session saved. Add it in My Morning when you want.'**
  String get timelineEditorNamedSaved;

  /// No description provided for @timelineEditorNamedSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the named session. Your draft was kept.'**
  String get timelineEditorNamedSaveError;

  /// No description provided for @timelineEditorBlocksSaved.
  ///
  /// In en, this message translates to:
  /// **'Building blocks saved. Add them to Play order to listen.'**
  String get timelineEditorBlocksSaved;

  /// No description provided for @timelineEditorTimelineSaved.
  ///
  /// In en, this message translates to:
  /// **'Timeline and reusable blocks saved on this device.'**
  String get timelineEditorTimelineSaved;

  /// No description provided for @timelineEditorTimelineSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the timeline.'**
  String get timelineEditorTimelineSaveError;

  /// No description provided for @timelineEditorCoverUpdated.
  ///
  /// In en, this message translates to:
  /// **'Cover and name updated. Save timeline to keep them on this device.'**
  String get timelineEditorCoverUpdated;

  /// No description provided for @timelineEditorKeepBlock.
  ///
  /// In en, this message translates to:
  /// **'Block kept in your library. Add it to Play order to listen.'**
  String get timelineEditorKeepBlock;

  /// No description provided for @timelineEditorBrowseBlocks.
  ///
  /// In en, this message translates to:
  /// **'Browse saved blocks'**
  String get timelineEditorBrowseBlocks;

  /// No description provided for @timelineEditorAddedToOrder.
  ///
  /// In en, this message translates to:
  /// **'Added {title} to play order.'**
  String timelineEditorAddedToOrder(String title);

  /// No description provided for @timelineEditorSetLevels.
  ///
  /// In en, this message translates to:
  /// **'Set timeline levels'**
  String get timelineEditorSetLevels;

  /// No description provided for @timelineEditorSetLevelsHelp.
  ///
  /// In en, this message translates to:
  /// **'Sets the same level wherever that audio is used in Play order, replacing individual levels. Premixed recordings and saved building blocks are not changed.'**
  String get timelineEditorSetLevelsHelp;

  /// No description provided for @timelineEditorSetBed.
  ///
  /// In en, this message translates to:
  /// **'Set background bed level'**
  String get timelineEditorSetBed;

  /// No description provided for @timelineEditorSetVoice.
  ///
  /// In en, this message translates to:
  /// **'Set voice clip level'**
  String get timelineEditorSetVoice;

  /// No description provided for @timelineEditorApplyLevels.
  ///
  /// In en, this message translates to:
  /// **'Apply levels'**
  String get timelineEditorApplyLevels;

  /// No description provided for @timelineEditorLevelsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Play order levels updated. Save timeline to keep them.'**
  String get timelineEditorLevelsUpdated;

  /// No description provided for @timelineEditorStartsAndLasts.
  ///
  /// In en, this message translates to:
  /// **'Starts {start} · {duration} long'**
  String timelineEditorStartsAndLasts(String start, String duration);

  /// No description provided for @timelineEditorDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration {duration}'**
  String timelineEditorDuration(String duration);

  /// No description provided for @timelineEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Session timeline'**
  String get timelineEditorTitle;

  /// No description provided for @timelineEditorNeedQueue.
  ///
  /// In en, this message translates to:
  /// **'Add a saved block to Play order to enable playback.'**
  String get timelineEditorNeedQueue;

  /// No description provided for @timelineEditorKeepCurrent.
  ///
  /// In en, this message translates to:
  /// **'Keep as current timeline'**
  String get timelineEditorKeepCurrent;

  /// No description provided for @timelineEditorSave.
  ///
  /// In en, this message translates to:
  /// **'Save timeline'**
  String get timelineEditorSave;

  /// No description provided for @timelineEditorSaveNamed.
  ///
  /// In en, this message translates to:
  /// **'Save as named session'**
  String get timelineEditorSaveNamed;

  /// No description provided for @timelineEditorPlay.
  ///
  /// In en, this message translates to:
  /// **'Play timeline'**
  String get timelineEditorPlay;

  /// No description provided for @timelineEditorCustomBasedOn.
  ///
  /// In en, this message translates to:
  /// **'Custom based on {source}'**
  String timelineEditorCustomBasedOn(String source);

  /// No description provided for @timelineEditorExplanation.
  ///
  /// In en, this message translates to:
  /// **'Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.'**
  String get timelineEditorExplanation;

  /// No description provided for @timelineEditorImportedHelp.
  ///
  /// In en, this message translates to:
  /// **'Imported timeline. Play it without replacing your current draft.'**
  String get timelineEditorImportedHelp;

  /// No description provided for @timelineEditorCustomHelp.
  ///
  /// In en, this message translates to:
  /// **'Custom copy. It starts with this template’s blocks only. Play it without replacing your current draft.'**
  String get timelineEditorCustomHelp;

  /// No description provided for @timelineEditorName.
  ///
  /// In en, this message translates to:
  /// **'Timeline name'**
  String get timelineEditorName;

  /// No description provided for @timelineEditorTimeLimit.
  ///
  /// In en, this message translates to:
  /// **'Overall time limit (optional)'**
  String get timelineEditorTimeLimit;

  /// No description provided for @timelineEditorLimitExample.
  ///
  /// In en, this message translates to:
  /// **'For example 15:00'**
  String get timelineEditorLimitExample;

  /// No description provided for @timelineEditorLimitHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to play every block in full.'**
  String get timelineEditorLimitHelp;

  /// No description provided for @timelineEditorNoSignal.
  ///
  /// In en, this message translates to:
  /// **'No extra signal'**
  String get timelineEditorNoSignal;

  /// No description provided for @timelineEditorLeaveAsleep.
  ///
  /// In en, this message translates to:
  /// **'Leave asleep'**
  String get timelineEditorLeaveAsleep;

  /// No description provided for @timelineEditorWakeSignal.
  ///
  /// In en, this message translates to:
  /// **'Waking C1 signal'**
  String get timelineEditorWakeSignal;

  /// No description provided for @timelineEditorWakeLast.
  ///
  /// In en, this message translates to:
  /// **'Play waking signal for the last'**
  String get timelineEditorWakeLast;

  /// No description provided for @timelineEditorSecondsMinutes.
  ///
  /// In en, this message translates to:
  /// **'Seconds or minutes:seconds'**
  String get timelineEditorSecondsMinutes;

  /// No description provided for @timelineEditorWakeLastHelp.
  ///
  /// In en, this message translates to:
  /// **'For example, 30 or 1:00. The signal fades in and out within the last playable block, without adding time. It does not add spoken instructions.'**
  String get timelineEditorWakeLastHelp;

  /// No description provided for @timelineEditorExactMarkers.
  ///
  /// In en, this message translates to:
  /// **'This timeline already has exact timing markers. Keep them or switch to a duration from the end.'**
  String get timelineEditorExactMarkers;

  /// No description provided for @timelineEditorUseLastDuration.
  ///
  /// In en, this message translates to:
  /// **'Use last-block duration instead'**
  String get timelineEditorUseLastDuration;

  /// No description provided for @timelineEditorReturnComplete.
  ///
  /// In en, this message translates to:
  /// **'Waking return complete'**
  String get timelineEditorReturnComplete;

  /// No description provided for @timelineEditorCloserStarts.
  ///
  /// In en, this message translates to:
  /// **'First closer word starts'**
  String get timelineEditorCloserStarts;

  /// No description provided for @timelineEditorCloserEnds.
  ///
  /// In en, this message translates to:
  /// **'Last closer word ends'**
  String get timelineEditorCloserEnds;

  /// No description provided for @timelineEditorMarkerExample.
  ///
  /// In en, this message translates to:
  /// **'For example 1:35'**
  String get timelineEditorMarkerExample;

  /// No description provided for @timelineEditorExportCover.
  ///
  /// In en, this message translates to:
  /// **'Export timeline or choose cover'**
  String get timelineEditorExportCover;

  /// No description provided for @timelineEditorOrder.
  ///
  /// In en, this message translates to:
  /// **'Play order'**
  String get timelineEditorOrder;

  /// No description provided for @timelineEditorEmptyQueue.
  ///
  /// In en, this message translates to:
  /// **'Nothing is queued. Create a block or choose one from your library.'**
  String get timelineEditorEmptyQueue;

  /// No description provided for @timelineEditorTotal.
  ///
  /// In en, this message translates to:
  /// **'Total before time limit: {total}'**
  String timelineEditorTotal(String total);

  /// No description provided for @timelineEditorMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move block {number} up'**
  String timelineEditorMoveUp(String number);

  /// No description provided for @timelineEditorMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move block {number} down'**
  String timelineEditorMoveDown(String number);

  /// No description provided for @timelineEditorEditBlock.
  ///
  /// In en, this message translates to:
  /// **'Edit block {number}'**
  String timelineEditorEditBlock(String number);

  /// No description provided for @timelineEditorRemoveBlock.
  ///
  /// In en, this message translates to:
  /// **'Remove block {number}'**
  String timelineEditorRemoveBlock(String number);

  /// No description provided for @timelineEditorReusable.
  ///
  /// In en, this message translates to:
  /// **'Reusable building blocks'**
  String get timelineEditorReusable;

  /// No description provided for @timelineEditorReusableEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'Saved blocks stay in your library until you choose one.'**
  String get timelineEditorReusableEmptyHelp;

  /// No description provided for @timelineEditorReusableEditHelp.
  ///
  /// In en, this message translates to:
  /// **'Edits here do not change blocks already added to your timeline.'**
  String get timelineEditorReusableEditHelp;

  /// No description provided for @timelineEditorNewBlock.
  ///
  /// In en, this message translates to:
  /// **'New building block'**
  String get timelineEditorNewBlock;

  /// No description provided for @timelineEditorBedHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose an official Focus bed in a new block, or add local audio to your Library.'**
  String get timelineEditorBedHelp;

  /// No description provided for @timelineEditorEditSaved.
  ///
  /// In en, this message translates to:
  /// **'Edit saved block {title}'**
  String timelineEditorEditSaved(String title);

  /// No description provided for @timelineEditorAddedAs.
  ///
  /// In en, this message translates to:
  /// **'Added {title} as block {number}.'**
  String timelineEditorAddedAs(String title, String number);

  /// No description provided for @timelineEditorAddSaved.
  ///
  /// In en, this message translates to:
  /// **'Add {title} to play order'**
  String timelineEditorAddSaved(String title);

  /// No description provided for @timelineEditorRemoveSaved.
  ///
  /// In en, this message translates to:
  /// **'Remove saved {title}'**
  String timelineEditorRemoveSaved(String title);

  /// No description provided for @timelineEditorSoundBed.
  ///
  /// In en, this message translates to:
  /// **'Sound bed'**
  String get timelineEditorSoundBed;

  /// No description provided for @timelineEditorNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get timelineEditorNone;

  /// No description provided for @timelineEditorMissingAudio.
  ///
  /// In en, this message translates to:
  /// **'Missing audio'**
  String get timelineEditorMissingAudio;

  /// No description provided for @timelineEditorBlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Building block'**
  String get timelineEditorBlockTitle;

  /// No description provided for @timelineEditorBlockName.
  ///
  /// In en, this message translates to:
  /// **'Block name'**
  String get timelineEditorBlockName;

  /// No description provided for @timelineEditorBedStart.
  ///
  /// In en, this message translates to:
  /// **'Start within bed (seconds or mm:ss)'**
  String get timelineEditorBedStart;

  /// No description provided for @timelineEditorBedStartRelative.
  ///
  /// In en, this message translates to:
  /// **'Time is relative to the included compact audio.'**
  String get timelineEditorBedStartRelative;

  /// No description provided for @timelineEditorBedStartExample.
  ///
  /// In en, this message translates to:
  /// **'For example, 5:00 skips the first five minutes.'**
  String get timelineEditorBedStartExample;

  /// No description provided for @timelineEditorLoopBed.
  ///
  /// In en, this message translates to:
  /// **'Loop the bed if it ends early'**
  String get timelineEditorLoopBed;

  /// No description provided for @timelineEditorLoopBedHelp.
  ///
  /// In en, this message translates to:
  /// **'The start offset applies only on entry. Loops restart at the beginning of the source.'**
  String get timelineEditorLoopBedHelp;

  /// No description provided for @timelineEditorBedVolume.
  ///
  /// In en, this message translates to:
  /// **'Bed volume'**
  String get timelineEditorBedVolume;

  /// No description provided for @timelineEditorFocusOptional.
  ///
  /// In en, this message translates to:
  /// **'Focus level (optional)'**
  String get timelineEditorFocusOptional;

  /// No description provided for @timelineEditorFocus20.
  ///
  /// In en, this message translates to:
  /// **'Focus 20 (sleep)'**
  String get timelineEditorFocus20;

  /// No description provided for @timelineEditorFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus {level}'**
  String timelineEditorFocus(String level);

  /// No description provided for @timelineEditorSweep.
  ///
  /// In en, this message translates to:
  /// **'Stereo sweep into next block'**
  String get timelineEditorSweep;

  /// No description provided for @timelineEditorSweepHelp.
  ///
  /// In en, this message translates to:
  /// **'For a change between awake Focus levels. Blends the beds at the join, and the sweep fades over the next 4 seconds.'**
  String get timelineEditorSweepHelp;

  /// No description provided for @timelineEditorExitSignal.
  ///
  /// In en, this message translates to:
  /// **'Exit signal'**
  String get timelineEditorExitSignal;

  /// No description provided for @timelineEditorExitHelp.
  ///
  /// In en, this message translates to:
  /// **'Play the waking C1 tone near the end of this block. The next block still plays.'**
  String get timelineEditorExitHelp;

  /// No description provided for @timelineEditorExitDuration.
  ///
  /// In en, this message translates to:
  /// **'Exit signal duration (seconds or mm:ss)'**
  String get timelineEditorExitDuration;

  /// No description provided for @timelineEditorExitExample.
  ///
  /// In en, this message translates to:
  /// **'For example, 30 or 1:00.'**
  String get timelineEditorExitExample;

  /// No description provided for @timelineEditorVoiceClip.
  ///
  /// In en, this message translates to:
  /// **'Voice clip {number}'**
  String timelineEditorVoiceClip(String number);

  /// No description provided for @timelineEditorVoiceStart.
  ///
  /// In en, this message translates to:
  /// **'Voice starts at (seconds or mm:ss)'**
  String get timelineEditorVoiceStart;

  /// No description provided for @timelineEditorVoiceVolume.
  ///
  /// In en, this message translates to:
  /// **'Voice clip {number} volume'**
  String timelineEditorVoiceVolume(String number);

  /// No description provided for @timelineEditorRemoveVoice.
  ///
  /// In en, this message translates to:
  /// **'Remove voice clip {number}'**
  String timelineEditorRemoveVoice(String number);

  /// No description provided for @timelineEditorAddVoice.
  ///
  /// In en, this message translates to:
  /// **'Add voice clip'**
  String get timelineEditorAddVoice;

  /// No description provided for @timelineEditorFitVoice.
  ///
  /// In en, this message translates to:
  /// **'Fit duration to voice'**
  String get timelineEditorFitVoice;

  /// No description provided for @timelineEditorFitVoiceHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the last voice ending plus your chosen tail.'**
  String get timelineEditorFitVoiceHelp;

  /// No description provided for @timelineEditorTail.
  ///
  /// In en, this message translates to:
  /// **'Tail after last voice (seconds or mm:ss)'**
  String get timelineEditorTail;

  /// No description provided for @timelineEditorBlockLength.
  ///
  /// In en, this message translates to:
  /// **'Block length (seconds or mm:ss)'**
  String get timelineEditorBlockLength;

  /// No description provided for @timelineEditorKeepAndAdd.
  ///
  /// In en, this message translates to:
  /// **'Keep block and add to play order'**
  String get timelineEditorKeepAndAdd;

  /// No description provided for @timelineEditorKeepOnly.
  ///
  /// In en, this message translates to:
  /// **'Keep in building blocks only'**
  String get timelineEditorKeepOnly;

  /// No description provided for @timelineEditorSaveBlock.
  ///
  /// In en, this message translates to:
  /// **'Save block'**
  String get timelineEditorSaveBlock;

  /// No description provided for @trimEditorPreviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Trim preview'**
  String get trimEditorPreviewSubtitle;

  /// No description provided for @trimEditorPlayError.
  ///
  /// In en, this message translates to:
  /// **'Could not play from this point.'**
  String get trimEditorPlayError;

  /// No description provided for @trimEditorRangeError.
  ///
  /// In en, this message translates to:
  /// **'Choose a start and end within the original audio. End must be after start.'**
  String get trimEditorRangeError;

  /// No description provided for @trimEditorNameError.
  ///
  /// In en, this message translates to:
  /// **'Enter a name up to 120 characters.'**
  String get trimEditorNameError;

  /// No description provided for @trimEditorSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving excerpt…'**
  String get trimEditorSaving;

  /// No description provided for @trimEditorExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting excerpt…'**
  String get trimEditorExporting;

  /// No description provided for @trimEditorExportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled.'**
  String get trimEditorExportCancelled;

  /// No description provided for @trimEditorWavSaved.
  ///
  /// In en, this message translates to:
  /// **'WAV excerpt saved.'**
  String get trimEditorWavSaved;

  /// No description provided for @trimEditorSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the excerpt.'**
  String get trimEditorSaveFailed;

  /// No description provided for @trimEditorPrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare this excerpt. Check available storage.'**
  String get trimEditorPrepareFailed;

  /// No description provided for @trimEditorPlaybackPosition.
  ///
  /// In en, this message translates to:
  /// **'Playback position: {seconds} s'**
  String trimEditorPlaybackPosition(String seconds);

  /// No description provided for @trimEditorPlot.
  ///
  /// In en, this message translates to:
  /// **'Audio plot'**
  String get trimEditorPlot;

  /// No description provided for @trimEditorPlotHint.
  ///
  /// In en, this message translates to:
  /// **'Use the range slider or Precise times to adjust the cut.'**
  String get trimEditorPlotHint;

  /// No description provided for @trimEditorRange.
  ///
  /// In en, this message translates to:
  /// **'Start {start} s · End {end} s'**
  String trimEditorRange(String start, String end);

  /// No description provided for @trimEditorPreviewError.
  ///
  /// In en, this message translates to:
  /// **'Choose a valid start and end to preview.'**
  String get trimEditorPreviewError;

  /// No description provided for @trimEditorPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get trimEditorPause;

  /// No description provided for @trimEditorPlayFrom.
  ///
  /// In en, this message translates to:
  /// **'Play from playhead'**
  String get trimEditorPlayFrom;

  /// No description provided for @trimEditorPreviewSelection.
  ///
  /// In en, this message translates to:
  /// **'Preview selection'**
  String get trimEditorPreviewSelection;

  /// No description provided for @trimEditorZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in around playhead'**
  String get trimEditorZoomIn;

  /// No description provided for @trimEditorZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out around playhead'**
  String get trimEditorZoomOut;

  /// No description provided for @trimEditorMoreTools.
  ///
  /// In en, this message translates to:
  /// **'More timeline tools'**
  String get trimEditorMoreTools;

  /// No description provided for @trimEditorEarlier.
  ///
  /// In en, this message translates to:
  /// **'View earlier'**
  String get trimEditorEarlier;

  /// No description provided for @trimEditorLater.
  ///
  /// In en, this message translates to:
  /// **'View later'**
  String get trimEditorLater;

  /// No description provided for @trimEditorFit.
  ///
  /// In en, this message translates to:
  /// **'Fit track'**
  String get trimEditorFit;

  /// No description provided for @trimEditorMarkStart.
  ///
  /// In en, this message translates to:
  /// **'Set start at playhead'**
  String get trimEditorMarkStart;

  /// No description provided for @trimEditorMarkEnd.
  ///
  /// In en, this message translates to:
  /// **'Set end at playhead'**
  String get trimEditorMarkEnd;

  /// No description provided for @trimEditorPreciseTimes.
  ///
  /// In en, this message translates to:
  /// **'Precise times'**
  String get trimEditorPreciseTimes;

  /// No description provided for @trimEditorPlayhead.
  ///
  /// In en, this message translates to:
  /// **'Playhead position'**
  String get trimEditorPlayhead;

  /// No description provided for @trimEditorStartTime.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get trimEditorStartTime;

  /// No description provided for @trimEditorEndTime.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get trimEditorEndTime;

  /// No description provided for @trimEditorTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'Use seconds or minutes:seconds, such as 1:30.5.'**
  String get trimEditorTimeFormat;

  /// No description provided for @trimEditorDetails.
  ///
  /// In en, this message translates to:
  /// **'Excerpt details'**
  String get trimEditorDetails;

  /// No description provided for @trimEditorExcerptName.
  ///
  /// In en, this message translates to:
  /// **'Excerpt name'**
  String get trimEditorExcerptName;

  /// No description provided for @trimEditorUseAs.
  ///
  /// In en, this message translates to:
  /// **'Use excerpt as'**
  String get trimEditorUseAs;

  /// No description provided for @trimEditorBedRole.
  ///
  /// In en, this message translates to:
  /// **'Binaural or sound bed'**
  String get trimEditorBedRole;

  /// No description provided for @trimEditorVoiceRole.
  ///
  /// In en, this message translates to:
  /// **'Spoken clip'**
  String get trimEditorVoiceRole;

  /// No description provided for @trimEditorSaveCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a trimmed copy'**
  String get trimEditorSaveCopy;

  /// No description provided for @trimEditorSaveExcerpt.
  ///
  /// In en, this message translates to:
  /// **'Save excerpt to library'**
  String get trimEditorSaveExcerpt;

  /// No description provided for @trimEditorExportWav.
  ///
  /// In en, this message translates to:
  /// **'Export WAV excerpt'**
  String get trimEditorExportWav;

  /// No description provided for @trimEditorTrimCopy.
  ///
  /// In en, this message translates to:
  /// **'Trim a copy'**
  String get trimEditorTrimCopy;

  /// No description provided for @trimEditorCreate.
  ///
  /// In en, this message translates to:
  /// **'Create audio excerpt'**
  String get trimEditorCreate;

  /// No description provided for @trimEditorViewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio view unavailable'**
  String get trimEditorViewUnavailable;

  /// No description provided for @trimEditorReadingView.
  ///
  /// In en, this message translates to:
  /// **'Reading audio view…'**
  String get trimEditorReadingView;

  /// No description provided for @trimEditorSpectrogram.
  ///
  /// In en, this message translates to:
  /// **'Spectrogram (0–12 kHz)'**
  String get trimEditorSpectrogram;

  /// No description provided for @trimEditorWaveform.
  ///
  /// In en, this message translates to:
  /// **'Stereo waveform'**
  String get trimEditorWaveform;

  /// No description provided for @trimGraphDragStart.
  ///
  /// In en, this message translates to:
  /// **'Drag start marker'**
  String get trimGraphDragStart;

  /// No description provided for @trimGraphDragEnd.
  ///
  /// In en, this message translates to:
  /// **'Drag end marker'**
  String get trimGraphDragEnd;

  /// No description provided for @mixerAmbience.
  ///
  /// In en, this message translates to:
  /// **'Ambience'**
  String get mixerAmbience;

  /// No description provided for @mixerBed.
  ///
  /// In en, this message translates to:
  /// **'Recorded bed or complete recording'**
  String get mixerBed;

  /// No description provided for @mixerNoise.
  ///
  /// In en, this message translates to:
  /// **'Generated noise'**
  String get mixerNoise;

  /// No description provided for @mixerLevelLabel.
  ///
  /// In en, this message translates to:
  /// **'{layer} level'**
  String mixerLevelLabel(String layer);

  /// No description provided for @mixerUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute {layer}'**
  String mixerUnmute(String layer);

  /// No description provided for @mixerMute.
  ///
  /// In en, this message translates to:
  /// **'Mute {layer}'**
  String mixerMute(String layer);

  /// No description provided for @mixerOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get mixerOff;

  /// No description provided for @mixerMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing source'**
  String get mixerMissing;

  /// No description provided for @mixerRepeatGap.
  ///
  /// In en, this message translates to:
  /// **'Repeat after gap'**
  String get mixerRepeatGap;

  /// No description provided for @mixerLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop whole file'**
  String get mixerLoop;

  /// No description provided for @mixerAmbienceFade.
  ///
  /// In en, this message translates to:
  /// **'Crossfade ambience loop'**
  String get mixerAmbienceFade;

  /// No description provided for @mixerAmbienceFadeHelp.
  ///
  /// In en, this message translates to:
  /// **'Blend up to 0.2 seconds at each wrap.'**
  String get mixerAmbienceFadeHelp;

  /// No description provided for @mixerVoiceDelay.
  ///
  /// In en, this message translates to:
  /// **'First spoken clip after (seconds)'**
  String get mixerVoiceDelay;

  /// No description provided for @mixerVoiceGap.
  ///
  /// In en, this message translates to:
  /// **'Gap after the clip ends (seconds)'**
  String get mixerVoiceGap;

  /// No description provided for @mixerSecondsRange.
  ///
  /// In en, this message translates to:
  /// **'0 to 86,400 seconds'**
  String get mixerSecondsRange;

  /// No description provided for @mixerSecondsError.
  ///
  /// In en, this message translates to:
  /// **'Enter valid seconds.'**
  String get mixerSecondsError;

  /// No description provided for @mixerFilesHelp.
  ///
  /// In en, this message translates to:
  /// **'Add files above and choose a source for each layer. Complete recordings are not split into stems.'**
  String get mixerFilesHelp;

  /// No description provided for @mixerLevelsNext.
  ///
  /// In en, this message translates to:
  /// **'Layer levels apply to the next custom mix you play.'**
  String get mixerLevelsNext;

  /// No description provided for @mixerLevelsNow.
  ///
  /// In en, this message translates to:
  /// **'Layer levels update the playing mix and your draft.'**
  String get mixerLevelsNow;

  /// No description provided for @mixerSave.
  ///
  /// In en, this message translates to:
  /// **'Save mix on this device'**
  String get mixerSave;

  /// No description provided for @mixerLevel.
  ///
  /// In en, this message translates to:
  /// **'Layer level: {level}'**
  String mixerLevel(String level);

  /// No description provided for @mixerLevelMuted.
  ///
  /// In en, this message translates to:
  /// **'Layer level: {level} (muted)'**
  String mixerLevelMuted(String level);

  /// No description provided for @timelineEditorNeedBlockSave.
  ///
  /// In en, this message translates to:
  /// **'Add a block before saving a session.'**
  String get timelineEditorNeedBlockSave;

  /// No description provided for @timelineEditorNeedBlockPlay.
  ///
  /// In en, this message translates to:
  /// **'Add a building block before playing.'**
  String get timelineEditorNeedBlockPlay;

  /// No description provided for @timelineEditorNeedBlockExport.
  ///
  /// In en, this message translates to:
  /// **'Add a building block before exporting.'**
  String get timelineEditorNeedBlockExport;

  /// No description provided for @timelineEditorVoiceRequired.
  ///
  /// In en, this message translates to:
  /// **'Pick an audio file for each voice clip.'**
  String get timelineEditorVoiceRequired;

  /// No description provided for @timelineEditorBedPercent.
  ///
  /// In en, this message translates to:
  /// **'Background bed: {percent}%'**
  String timelineEditorBedPercent(String percent);

  /// No description provided for @timelineEditorVoicePercent.
  ///
  /// In en, this message translates to:
  /// **'Voice clips: {percent}%'**
  String timelineEditorVoicePercent(String percent);

  /// No description provided for @timelineEditorFocusSweep.
  ///
  /// In en, this message translates to:
  /// **'Focus {level} · Stereo sweep into next block'**
  String timelineEditorFocusSweep(String level);

  /// No description provided for @trimEditorNameConflict.
  ///
  /// In en, this message translates to:
  /// **'A file already has that name. Choose a new name.'**
  String get trimEditorNameConflict;

  /// No description provided for @personalFunctionLocalLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load local prompts or recordings. Your saved materials were not changed.'**
  String get personalFunctionLocalLoadError;

  /// No description provided for @personalFunctionFunctionOpener.
  ///
  /// In en, this message translates to:
  /// **'Function opener'**
  String get personalFunctionFunctionOpener;

  /// No description provided for @personalFunctionFunctionBody.
  ///
  /// In en, this message translates to:
  /// **'Function body'**
  String get personalFunctionFunctionBody;

  /// No description provided for @personalFunctionFunctionCloser.
  ///
  /// In en, this message translates to:
  /// **'Function closer'**
  String get personalFunctionFunctionCloser;

  /// No description provided for @personalFunctionDifferentRole.
  ///
  /// In en, this message translates to:
  /// **'That file is already in the library with a different role.'**
  String get personalFunctionDifferentRole;

  /// No description provided for @personalFunctionImportError.
  ///
  /// In en, this message translates to:
  /// **'This local audio could not be imported.'**
  String get personalFunctionImportError;

  /// No description provided for @personalFunctionImportLabeled.
  ///
  /// In en, this message translates to:
  /// **'Import {label}'**
  String personalFunctionImportLabeled(String label);

  /// No description provided for @personalFunctionTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Function'**
  String get personalFunctionTitle;

  /// No description provided for @personalFunctionCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom function'**
  String get personalFunctionCustom;

  /// No description provided for @personalFunctionBackToCreate.
  ///
  /// In en, this message translates to:
  /// **'Back to Create'**
  String get personalFunctionBackToCreate;

  /// No description provided for @personalFunctionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get personalFunctionBack;

  /// No description provided for @personalFunctionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get personalFunctionRetry;

  /// No description provided for @personalFunctionTakeReady.
  ///
  /// In en, this message translates to:
  /// **'Accepted take ready'**
  String get personalFunctionTakeReady;

  /// No description provided for @personalFunctionTakeNeeded.
  ///
  /// In en, this message translates to:
  /// **'Needs a take'**
  String get personalFunctionTakeNeeded;

  /// No description provided for @personalFunctionSharedIntro.
  ///
  /// In en, this message translates to:
  /// **'Record the shared speech once. Each function keeps its own opener, body and closer. Everything stays on this device.'**
  String get personalFunctionSharedIntro;

  /// No description provided for @personalFunctionCustomBasedOn.
  ///
  /// In en, this message translates to:
  /// **'Custom based on {source}. Use your own recordings and sound beds. This does not change the official recording.'**
  String personalFunctionCustomBasedOn(String source);

  /// No description provided for @personalFunctionTemplate.
  ///
  /// In en, this message translates to:
  /// **'Function template'**
  String get personalFunctionTemplate;

  /// No description provided for @personalFunctionName.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get personalFunctionName;

  /// No description provided for @personalFunctionFocus10Bed.
  ///
  /// In en, this message translates to:
  /// **'Focus 10 bed'**
  String get personalFunctionFocus10Bed;

  /// No description provided for @personalFunctionFocus11Bed.
  ///
  /// In en, this message translates to:
  /// **'Focus 11 bed'**
  String get personalFunctionFocus11Bed;

  /// No description provided for @personalFunctionEnding.
  ///
  /// In en, this message translates to:
  /// **'Ending'**
  String get personalFunctionEnding;

  /// No description provided for @personalFunctionSleepThenWake.
  ///
  /// In en, this message translates to:
  /// **'Sleep reinforcement, then waking return'**
  String get personalFunctionSleepThenWake;

  /// No description provided for @personalFunctionWakingNoSleep.
  ///
  /// In en, this message translates to:
  /// **'Waking return without sleep'**
  String get personalFunctionWakingNoSleep;

  /// No description provided for @personalFunctionVerifyCloser.
  ///
  /// In en, this message translates to:
  /// **'I checked that the function closer is suitable for sleep'**
  String get personalFunctionVerifyCloser;

  /// No description provided for @personalFunctionCloserStillPlays.
  ///
  /// In en, this message translates to:
  /// **'The closer still plays, but the waking return and C1 signal do not.'**
  String get personalFunctionCloserStillPlays;

  /// No description provided for @personalFunctionPremixed.
  ///
  /// In en, this message translates to:
  /// **'Use a premixed preparation instead'**
  String get personalFunctionPremixed;

  /// No description provided for @personalFunctionPremixedHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose only a preparation excerpt that ends in Focus 10. Do not use a full session with a waking return. This replaces settling through the Focus 10 count, not the other shared narration.'**
  String get personalFunctionPremixedHelp;

  /// No description provided for @personalFunctionPreparationExcerpt.
  ///
  /// In en, this message translates to:
  /// **'Preparation excerpt'**
  String get personalFunctionPreparationExcerpt;

  /// No description provided for @personalFunctionVerifyPremix.
  ///
  /// In en, this message translates to:
  /// **'The excerpt ends in Focus 10 without a waking return'**
  String get personalFunctionVerifyPremix;

  /// No description provided for @personalFunctionUsePrompts.
  ///
  /// In en, this message translates to:
  /// **'Use recorded preparation prompts'**
  String get personalFunctionUsePrompts;

  /// No description provided for @personalFunctionRequiredTakes.
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total} required takes ready'**
  String personalFunctionRequiredTakes(String ready, String total);

  /// No description provided for @personalFunctionGuidedCount.
  ///
  /// In en, this message translates to:
  /// **'Function-specific guided practice ({ready}/{total})'**
  String personalFunctionGuidedCount(String ready, String total);

  /// No description provided for @personalFunctionSharedCount.
  ///
  /// In en, this message translates to:
  /// **'Reusable shared speech ({ready}/{total})'**
  String personalFunctionSharedCount(String ready, String total);

  /// No description provided for @personalFunctionReviewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Review in timeline'**
  String get personalFunctionReviewTimeline;

  /// No description provided for @personalFunctionChooseFunction.
  ///
  /// In en, this message translates to:
  /// **'Choose a function'**
  String get personalFunctionChooseFunction;

  /// No description provided for @personalFunctionSearch.
  ///
  /// In en, this message translates to:
  /// **'Search functions'**
  String get personalFunctionSearch;

  /// No description provided for @personalFunctionNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching functions'**
  String get personalFunctionNoMatches;

  /// No description provided for @personalFunctionBackToFunction.
  ///
  /// In en, this message translates to:
  /// **'Back to function setup'**
  String get personalFunctionBackToFunction;

  /// No description provided for @personalFunctionWordingHelp.
  ///
  /// In en, this message translates to:
  /// **'Edit the wording before recording. Changes match only recordings accepted for these exact words.'**
  String get personalFunctionWordingHelp;

  /// No description provided for @personalFunctionWords.
  ///
  /// In en, this message translates to:
  /// **'Words to read'**
  String get personalFunctionWords;

  /// No description provided for @personalFunctionRestoreWording.
  ///
  /// In en, this message translates to:
  /// **'Restore OCF wording'**
  String get personalFunctionRestoreWording;

  /// No description provided for @personalFunctionPriorWording.
  ///
  /// In en, this message translates to:
  /// **'Load previously accepted wording: {wording}'**
  String personalFunctionPriorWording(String wording);

  /// No description provided for @personalFunctionUseWording.
  ///
  /// In en, this message translates to:
  /// **'Use this wording'**
  String get personalFunctionUseWording;

  /// No description provided for @personalFunctionOpenRecorder.
  ///
  /// In en, this message translates to:
  /// **'Open recorder'**
  String get personalFunctionOpenRecorder;

  /// No description provided for @sharedVoiceSetupLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not check your saved takes. Try again.'**
  String get sharedVoiceSetupLoadError;

  /// No description provided for @sharedVoiceSetupRecordError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the recorder. Your saved takes are unchanged.'**
  String get sharedVoiceSetupRecordError;

  /// No description provided for @sharedVoiceSetupDone.
  ///
  /// In en, this message translates to:
  /// **'Done for now'**
  String get sharedVoiceSetupDone;

  /// No description provided for @sharedVoiceSetupProgress.
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total} shared takes ready'**
  String sharedVoiceSetupProgress(String ready, String total);

  /// No description provided for @sharedVoiceSetupRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get sharedVoiceSetupRetry;

  /// No description provided for @sharedVoiceSetupRecordNext.
  ///
  /// In en, this message translates to:
  /// **'Record next: {prompt}'**
  String sharedVoiceSetupRecordNext(String prompt);

  /// No description provided for @sharedVoiceSetupAllReady.
  ///
  /// In en, this message translates to:
  /// **'All standard shared takes are ready.'**
  String get sharedVoiceSetupAllReady;

  /// No description provided for @sharedVoiceSetupHelp.
  ///
  /// In en, this message translates to:
  /// **'Record these standard prompts once, then reuse them in Personal Functions. Do as many as you like and come back any time. Function-specific scripts stay in the builder.'**
  String get sharedVoiceSetupHelp;

  /// No description provided for @sharedVoiceSetupShowPrompts.
  ///
  /// In en, this message translates to:
  /// **'See individual shared prompts'**
  String get sharedVoiceSetupShowPrompts;

  /// No description provided for @recordingAffirmationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Record affirmations'**
  String get recordingAffirmationsTitle;

  /// No description provided for @recordingLocalPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Recordings stay on this device. Use headphones for auditioning.'**
  String get recordingLocalPrivacy;

  /// No description provided for @recordingStopRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get recordingStopRecording;

  /// No description provided for @recordingRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get recordingRecord;

  /// No description provided for @recordingStopAudition.
  ///
  /// In en, this message translates to:
  /// **'Stop audition'**
  String get recordingStopAudition;

  /// No description provided for @recordingAudition.
  ///
  /// In en, this message translates to:
  /// **'Audition recording'**
  String get recordingAudition;

  /// No description provided for @recordingSave.
  ///
  /// In en, this message translates to:
  /// **'Save recording'**
  String get recordingSave;

  /// No description provided for @recordingAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept this take'**
  String get recordingAccept;

  /// No description provided for @recordingRecordingMic.
  ///
  /// In en, this message translates to:
  /// **'Recording microphone'**
  String get recordingRecordingMic;

  /// No description provided for @recordingClipName.
  ///
  /// In en, this message translates to:
  /// **'Clip name'**
  String get recordingClipName;

  /// No description provided for @recordingIsAffirmation.
  ///
  /// In en, this message translates to:
  /// **'This clip is an affirmation'**
  String get recordingIsAffirmation;

  /// No description provided for @recordingAffirmationNote.
  ///
  /// In en, this message translates to:
  /// **'Affirmation text or note (optional)'**
  String get recordingAffirmationNote;

  /// No description provided for @recordingResumeAudition.
  ///
  /// In en, this message translates to:
  /// **'Resume audition'**
  String get recordingResumeAudition;

  /// No description provided for @recordingPauseAudition.
  ///
  /// In en, this message translates to:
  /// **'Pause audition'**
  String get recordingPauseAudition;

  /// No description provided for @recordingAuditionProgress.
  ///
  /// In en, this message translates to:
  /// **'Recording audition progress'**
  String get recordingAuditionProgress;

  /// No description provided for @recordingStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get recordingStarting;

  /// No description provided for @recordingProgressTime.
  ///
  /// In en, this message translates to:
  /// **'{elapsed} of {duration}'**
  String recordingProgressTime(String elapsed, String duration);

  /// No description provided for @recordingStartingAudition.
  ///
  /// In en, this message translates to:
  /// **'Starting audition…'**
  String get recordingStartingAudition;

  /// No description provided for @recordingAuditionComplete.
  ///
  /// In en, this message translates to:
  /// **'Audition complete. You can accept this take.'**
  String get recordingAuditionComplete;

  /// No description provided for @recordingAuditionRequired.
  ///
  /// In en, this message translates to:
  /// **'Play the draft to the end to enable Accept this take.'**
  String get recordingAuditionRequired;

  /// No description provided for @recordingVoiceAdjustments.
  ///
  /// In en, this message translates to:
  /// **'Optional voice adjustments'**
  String get recordingVoiceAdjustments;

  /// No description provided for @recordingAdjustedAudition.
  ///
  /// In en, this message translates to:
  /// **'Audition adjusted audio'**
  String get recordingAdjustedAudition;

  /// No description provided for @recordingOriginalAudio.
  ///
  /// In en, this message translates to:
  /// **'Original audio'**
  String get recordingOriginalAudio;

  /// No description provided for @recordingReduceRumble.
  ///
  /// In en, this message translates to:
  /// **'Reduce low rumble'**
  String get recordingReduceRumble;

  /// No description provided for @recordingReduceRumbleHelp.
  ///
  /// In en, this message translates to:
  /// **'Reduces low-frequency noise, not background voices.'**
  String get recordingReduceRumbleHelp;

  /// No description provided for @recordingNormalizeTake.
  ///
  /// In en, this message translates to:
  /// **'Even out take volume'**
  String get recordingNormalizeTake;

  /// No description provided for @recordingNormalizeTakeHelp.
  ///
  /// In en, this message translates to:
  /// **'Adjusts the whole take without cutting pauses.'**
  String get recordingNormalizeTakeHelp;

  /// No description provided for @recordingReAudition.
  ///
  /// In en, this message translates to:
  /// **'Audition again after a change. If you accept adjusted audio, the original is also kept in Library.'**
  String get recordingReAudition;

  /// No description provided for @recordingDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard this draft'**
  String get recordingDiscard;

  /// No description provided for @recordingSmallerScript.
  ///
  /// In en, this message translates to:
  /// **'Smaller script text'**
  String get recordingSmallerScript;

  /// No description provided for @recordingLargerScript.
  ///
  /// In en, this message translates to:
  /// **'Larger script text'**
  String get recordingLargerScript;

  /// No description provided for @affirmationTrackFinishFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish. Your recordings and saved sessions are unchanged.'**
  String get affirmationTrackFinishFailed;

  /// No description provided for @affirmationTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Recorded affirmation track'**
  String get affirmationTrackTitle;

  /// No description provided for @affirmationTrackBreadcrumb.
  ///
  /// In en, this message translates to:
  /// **'Record a track'**
  String get affirmationTrackBreadcrumb;

  /// No description provided for @affirmationTrackInstructions.
  ///
  /// In en, this message translates to:
  /// **'Record your own words or choose a voice clip you already recorded. A local background or binaural bed is optional.'**
  String get affirmationTrackInstructions;

  /// No description provided for @affirmationTrackTrackName.
  ///
  /// In en, this message translates to:
  /// **'Track name'**
  String get affirmationTrackTrackName;

  /// No description provided for @affirmationTrackRecordVoice.
  ///
  /// In en, this message translates to:
  /// **'Record your voice'**
  String get affirmationTrackRecordVoice;

  /// No description provided for @affirmationTrackRecording.
  ///
  /// In en, this message translates to:
  /// **'Affirmation recording'**
  String get affirmationTrackRecording;

  /// No description provided for @affirmationTrackVoiceLevel.
  ///
  /// In en, this message translates to:
  /// **'Voice level'**
  String get affirmationTrackVoiceLevel;

  /// No description provided for @affirmationTrackBackground.
  ///
  /// In en, this message translates to:
  /// **'Background bed'**
  String get affirmationTrackBackground;

  /// No description provided for @affirmationTrackNoBackground.
  ///
  /// In en, this message translates to:
  /// **'No background'**
  String get affirmationTrackNoBackground;

  /// No description provided for @affirmationTrackImportBed.
  ///
  /// In en, this message translates to:
  /// **'Import a sound bed'**
  String get affirmationTrackImportBed;

  /// No description provided for @affirmationTrackBackgroundLevel.
  ///
  /// In en, this message translates to:
  /// **'Background level'**
  String get affirmationTrackBackgroundLevel;

  /// No description provided for @affirmationTrackRepeatExplanation.
  ///
  /// In en, this message translates to:
  /// **'The bed repeats if needed and ends with the recording.'**
  String get affirmationTrackRepeatExplanation;

  /// No description provided for @affirmationTrackPinWhenSaved.
  ///
  /// In en, this message translates to:
  /// **'Pin this track to My Morning when saved'**
  String get affirmationTrackPinWhenSaved;

  /// No description provided for @affirmationTrackPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview track'**
  String get affirmationTrackPreview;

  /// No description provided for @affirmationTrackSavedPinned.
  ///
  /// In en, this message translates to:
  /// **'Track saved and pinned to My Morning.'**
  String get affirmationTrackSavedPinned;

  /// No description provided for @affirmationTrackSavedLocal.
  ///
  /// In en, this message translates to:
  /// **'Track saved on this device.'**
  String get affirmationTrackSavedLocal;

  /// No description provided for @affirmationTrackSave.
  ///
  /// In en, this message translates to:
  /// **'Save affirmation track'**
  String get affirmationTrackSave;

  /// No description provided for @affirmationTrackWorking.
  ///
  /// In en, this message translates to:
  /// **'Working on affirmation track'**
  String get affirmationTrackWorking;

  /// No description provided for @practiceReaderAdded.
  ///
  /// In en, this message translates to:
  /// **'Affirmation added.'**
  String get practiceReaderAdded;

  /// No description provided for @practiceReaderUpdated.
  ///
  /// In en, this message translates to:
  /// **'Affirmation updated.'**
  String get practiceReaderUpdated;

  /// No description provided for @practiceReaderFavoriteError.
  ///
  /// In en, this message translates to:
  /// **'Could not change the favorite.'**
  String get practiceReaderFavoriteError;

  /// No description provided for @practiceReaderDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this affirmation?'**
  String get practiceReaderDeleteConfirm;

  /// No description provided for @practiceReaderDeleteExplanation.
  ///
  /// In en, this message translates to:
  /// **'This removes the personal line and its favorite mark on this device. Copies in backups are unchanged.'**
  String get practiceReaderDeleteExplanation;

  /// No description provided for @practiceReaderDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete affirmation'**
  String get practiceReaderDelete;

  /// No description provided for @practiceReaderDeleted.
  ///
  /// In en, this message translates to:
  /// **'Affirmation deleted.'**
  String get practiceReaderDeleted;

  /// No description provided for @practiceReaderDeleteError.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the affirmation. Check your saved items before retrying.'**
  String get practiceReaderDeleteError;

  /// No description provided for @practiceReaderSavedOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open saved items. No changes were made.'**
  String get practiceReaderSavedOpenError;

  /// No description provided for @practiceReaderCatalogOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the offline public affirmation library.'**
  String get practiceReaderCatalogOpenError;

  /// No description provided for @practiceReaderLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading practice items'**
  String get practiceReaderLoading;

  /// No description provided for @practiceReaderEditHelp.
  ///
  /// In en, this message translates to:
  /// **'Edit personal lines or make a copy of a published line.'**
  String get practiceReaderEditHelp;

  /// No description provided for @practiceReaderAdd.
  ///
  /// In en, this message translates to:
  /// **'Add affirmation'**
  String get practiceReaderAdd;

  /// No description provided for @practiceReaderRecordTrack.
  ///
  /// In en, this message translates to:
  /// **'Record an affirmation track'**
  String get practiceReaderRecordTrack;

  /// No description provided for @practiceReaderSearch.
  ///
  /// In en, this message translates to:
  /// **'Search affirmations'**
  String get practiceReaderSearch;

  /// No description provided for @practiceReaderBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get practiceReaderBrowse;

  /// No description provided for @practiceReaderPersonal.
  ///
  /// In en, this message translates to:
  /// **'My affirmations'**
  String get practiceReaderPersonal;

  /// No description provided for @practiceReaderCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get practiceReaderCategory;

  /// No description provided for @practiceReaderAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get practiceReaderAllCategories;

  /// No description provided for @practiceReaderSort.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get practiceReaderSort;

  /// No description provided for @practiceReaderUnresolved.
  ///
  /// In en, this message translates to:
  /// **'{count} saved favorite(s) aren’t in this offline catalog. Their references are still saved.'**
  String practiceReaderUnresolved(String count);

  /// No description provided for @practiceReaderNoMatching.
  ///
  /// In en, this message translates to:
  /// **'No matching affirmations.'**
  String get practiceReaderNoMatching;

  /// No description provided for @practiceReaderNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorites to show.'**
  String get practiceReaderNoFavorites;

  /// No description provided for @practiceReaderNoPersonal.
  ///
  /// In en, this message translates to:
  /// **'No personal affirmations yet.'**
  String get practiceReaderNoPersonal;

  /// No description provided for @practiceReaderNone.
  ///
  /// In en, this message translates to:
  /// **'No affirmations available.'**
  String get practiceReaderNone;

  /// No description provided for @practiceReaderPersonalOptions.
  ///
  /// In en, this message translates to:
  /// **'Personal affirmation options'**
  String get practiceReaderPersonalOptions;

  /// No description provided for @practiceReaderOptions.
  ///
  /// In en, this message translates to:
  /// **'Affirmation options'**
  String get practiceReaderOptions;

  /// No description provided for @practiceReaderEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit affirmation'**
  String get practiceReaderEdit;

  /// No description provided for @practiceReaderMakeCopy.
  ///
  /// In en, this message translates to:
  /// **'Make a personal copy'**
  String get practiceReaderMakeCopy;

  /// No description provided for @practiceReaderRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get practiceReaderRemoveFavorite;

  /// No description provided for @practiceReaderAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get practiceReaderAddFavorite;

  /// No description provided for @practiceReaderRecordThis.
  ///
  /// In en, this message translates to:
  /// **'Record this affirmation'**
  String get practiceReaderRecordThis;

  /// No description provided for @practiceReaderUnavailableCue.
  ///
  /// In en, this message translates to:
  /// **'Cue text unavailable'**
  String get practiceReaderUnavailableCue;

  /// No description provided for @practiceReaderOcfFunction.
  ///
  /// In en, this message translates to:
  /// **'OCF function'**
  String get practiceReaderOcfFunction;

  /// No description provided for @practiceReaderMorningIntro.
  ///
  /// In en, this message translates to:
  /// **'Your morning cues in the order you saved them.'**
  String get practiceReaderMorningIntro;

  /// No description provided for @practiceReaderEditRoutine.
  ///
  /// In en, this message translates to:
  /// **'Edit morning routine'**
  String get practiceReaderEditRoutine;

  /// No description provided for @practiceReaderNoRoutineReadOnly.
  ///
  /// In en, this message translates to:
  /// **'No routine yet. Import a website backup with your My Morning routine.'**
  String get practiceReaderNoRoutineReadOnly;

  /// No description provided for @practiceReaderNoRoutine.
  ///
  /// In en, this message translates to:
  /// **'No routine yet. Edit to add a personal cue, or import a website backup.'**
  String get practiceReaderNoRoutine;

  /// No description provided for @practiceReaderMorningAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Morning affirmations'**
  String get practiceReaderMorningAffirmations;

  /// No description provided for @practiceReaderFavoriteHelp.
  ///
  /// In en, this message translates to:
  /// **'Favorite a line in Affirmations to show it here.'**
  String get practiceReaderFavoriteHelp;

  /// No description provided for @practiceReaderChooseRoutineHelp.
  ///
  /// In en, this message translates to:
  /// **'Use Edit morning routine to choose the lines you want here.'**
  String get practiceReaderChooseRoutineHelp;

  /// No description provided for @practiceReaderOpenAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Open Affirmations'**
  String get practiceReaderOpenAffirmations;

  /// No description provided for @practiceReaderDreaming.
  ///
  /// In en, this message translates to:
  /// **'Am I dreaming?'**
  String get practiceReaderDreaming;

  /// No description provided for @practiceReaderDreamCheckSafety.
  ///
  /// In en, this message translates to:
  /// **'Pause and notice what you actually observe. Try a check only when it is safe to stop and pay attention.'**
  String get practiceReaderDreamCheckSafety;

  /// No description provided for @practiceReaderChooseCheck.
  ///
  /// In en, this message translates to:
  /// **'Choose check and reminders'**
  String get practiceReaderChooseCheck;

  /// No description provided for @practiceReaderHabit.
  ///
  /// In en, this message translates to:
  /// **'Build the habit'**
  String get practiceReaderHabit;

  /// No description provided for @practiceReaderOtherChecks.
  ///
  /// In en, this message translates to:
  /// **'Other checks to try'**
  String get practiceReaderOtherChecks;

  /// No description provided for @practiceReaderAffirmationRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your affirmation.'**
  String get practiceReaderAffirmationRequired;

  /// No description provided for @practiceReaderAffirmationLength.
  ///
  /// In en, this message translates to:
  /// **'Use 500 characters or fewer.'**
  String get practiceReaderAffirmationLength;

  /// No description provided for @practiceReaderSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Your draft is still here.'**
  String get practiceReaderSaveError;

  /// No description provided for @practiceReaderNewAffirmation.
  ///
  /// In en, this message translates to:
  /// **'New affirmation'**
  String get practiceReaderNewAffirmation;

  /// No description provided for @practiceReaderPrivateWords.
  ///
  /// In en, this message translates to:
  /// **'Your words stay on this device unless you export a backup.'**
  String get practiceReaderPrivateWords;

  /// No description provided for @practiceReaderYourAffirmation.
  ///
  /// In en, this message translates to:
  /// **'Your affirmation'**
  String get practiceReaderYourAffirmation;

  /// No description provided for @practiceReaderAffirmationCategory.
  ///
  /// In en, this message translates to:
  /// **'Affirmation category'**
  String get practiceReaderAffirmationCategory;

  /// No description provided for @practiceReaderSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get practiceReaderSaving;

  /// No description provided for @practiceReaderSave.
  ///
  /// In en, this message translates to:
  /// **'Save affirmation'**
  String get practiceReaderSave;

  /// No description provided for @morningEditorAddCue.
  ///
  /// In en, this message translates to:
  /// **'Add personal cue'**
  String get morningEditorAddCue;

  /// No description provided for @morningEditorEditPersonal.
  ///
  /// In en, this message translates to:
  /// **'Edit personal cue'**
  String get morningEditorEditPersonal;

  /// No description provided for @morningEditorCueText.
  ///
  /// In en, this message translates to:
  /// **'Cue text'**
  String get morningEditorCueText;

  /// No description provided for @morningEditorKeepCue.
  ///
  /// In en, this message translates to:
  /// **'Keep cue'**
  String get morningEditorKeepCue;

  /// No description provided for @morningEditorSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Your changes are still here.'**
  String get morningEditorSaveError;

  /// No description provided for @morningEditorChooseGuide.
  ///
  /// In en, this message translates to:
  /// **'Choose a guide cue'**
  String get morningEditorChooseGuide;

  /// No description provided for @morningEditorSave.
  ///
  /// In en, this message translates to:
  /// **'Save routine'**
  String get morningEditorSave;

  /// No description provided for @morningEditorReorderHelp.
  ///
  /// In en, this message translates to:
  /// **'Reorder or remove any cue. Official wording stays unchanged; personal cues can be edited. Nothing changes until you save.'**
  String get morningEditorReorderHelp;

  /// No description provided for @morningEditorCueOptions.
  ///
  /// In en, this message translates to:
  /// **'Options for {cue}'**
  String morningEditorCueOptions(String cue);

  /// No description provided for @morningEditorEditCue.
  ///
  /// In en, this message translates to:
  /// **'Edit cue'**
  String get morningEditorEditCue;

  /// No description provided for @morningEditorRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from routine'**
  String get morningEditorRemove;

  /// No description provided for @morningEditorAffirmationHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose and order the lines you want to read here. Removing a line from My Morning keeps it in Affirmations.'**
  String get morningEditorAffirmationHelp;

  /// No description provided for @morningEditorAddAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Add affirmations'**
  String get morningEditorAddAffirmations;

  /// No description provided for @morningEditorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable affirmation'**
  String get morningEditorUnavailable;

  /// No description provided for @morningEditorAffirmationOptions.
  ///
  /// In en, this message translates to:
  /// **'Options for {wording}'**
  String morningEditorAffirmationOptions(String wording);

  /// No description provided for @morningEditorMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up: {wording}'**
  String morningEditorMoveUp(String wording);

  /// No description provided for @morningEditorMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down: {wording}'**
  String morningEditorMoveDown(String wording);

  /// No description provided for @morningEditorChooseAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Choose affirmations'**
  String get morningEditorChooseAffirmations;

  /// No description provided for @morningEditorNoMatching.
  ///
  /// In en, this message translates to:
  /// **'No more matching affirmations to add.'**
  String get morningEditorNoMatching;

  /// No description provided for @morningEditorAddSelected.
  ///
  /// In en, this message translates to:
  /// **'Add selected ({count})'**
  String morningEditorAddSelected(String count);

  /// No description provided for @morningPlaybackActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete that action. Check your saved sessions.'**
  String get morningPlaybackActionFailed;

  /// No description provided for @morningPlaybackNoAdditional.
  ///
  /// In en, this message translates to:
  /// **'No additional saved sessions. Save a custom mix, timeline, or recorded affirmation track first.'**
  String get morningPlaybackNoAdditional;

  /// No description provided for @morningPlaybackAdded.
  ///
  /// In en, this message translates to:
  /// **'Session added to My Morning.'**
  String get morningPlaybackAdded;

  /// No description provided for @morningPlaybackRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {title} from My Morning'**
  String morningPlaybackRemove(String title);

  /// No description provided for @morningPlaybackPlay.
  ///
  /// In en, this message translates to:
  /// **'Play session'**
  String get morningPlaybackPlay;

  /// No description provided for @morningPlaybackRemoved.
  ///
  /// In en, this message translates to:
  /// **'Shortcut removed. The saved session is still in your library.'**
  String get morningPlaybackRemoved;

  /// No description provided for @morningPlaybackHeading.
  ///
  /// In en, this message translates to:
  /// **'Pinned sessions'**
  String get morningPlaybackHeading;

  /// No description provided for @morningPlaybackGuidance.
  ///
  /// In en, this message translates to:
  /// **'Start any saved session you added here. Nothing plays automatically.'**
  String get morningPlaybackGuidance;

  /// No description provided for @morningPlaybackEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sessions pinned yet.'**
  String get morningPlaybackEmpty;

  /// No description provided for @morningPlaybackAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a saved session'**
  String get morningPlaybackAdd;

  /// No description provided for @morningPlaybackPinPicker.
  ///
  /// In en, this message translates to:
  /// **'Pin a saved session'**
  String get morningPlaybackPinPicker;

  /// No description provided for @morningPlaybackSearch.
  ///
  /// In en, this message translates to:
  /// **'Search saved sessions'**
  String get morningPlaybackSearch;

  /// No description provided for @morningPlaybackNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches.'**
  String get morningPlaybackNoMatches;

  /// No description provided for @morningPlaybackNarrow.
  ///
  /// In en, this message translates to:
  /// **'Search to narrow the results.'**
  String get morningPlaybackNarrow;

  /// No description provided for @sessionPortabilityImportCanceled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled.'**
  String get sessionPortabilityImportCanceled;

  /// No description provided for @sessionPortabilityIncludedCount.
  ///
  /// In en, this message translates to:
  /// **'{included} verified audio file(s) in this session.'**
  String sessionPortabilityIncludedCount(String included);

  /// No description provided for @sessionPortabilityBlockCount.
  ///
  /// In en, this message translates to:
  /// **'{blockCount} ordered timeline blocks'**
  String sessionPortabilityBlockCount(String blockCount);

  /// No description provided for @sessionPortabilityMissingSources.
  ///
  /// In en, this message translates to:
  /// **'Missing sources. Add matching files in Library to relink them:'**
  String get sessionPortabilityMissingSources;

  /// No description provided for @sessionPortabilityOpenWithoutPlay.
  ///
  /// In en, this message translates to:
  /// **'This will open the session without starting playback.'**
  String get sessionPortabilityOpenWithoutPlay;

  /// No description provided for @sessionPortabilityImport.
  ///
  /// In en, this message translates to:
  /// **'Import session'**
  String get sessionPortabilityImport;

  /// No description provided for @sessionPortabilityImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import this session. Nothing in your library was replaced.'**
  String get sessionPortabilityImportFailed;

  /// No description provided for @sessionPortabilityHeading.
  ///
  /// In en, this message translates to:
  /// **'Sessions and portability'**
  String get sessionPortabilityHeading;

  /// No description provided for @sessionPortabilityMixRecipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe stores your mix settings. A session ZIP carries the cover and only the audio you choose below.'**
  String get sessionPortabilityMixRecipe;

  /// No description provided for @sessionPortabilityTimelineRecipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe stores the play order. Include all audio below to play the ZIP offline without the original files.'**
  String get sessionPortabilityTimelineRecipe;

  /// No description provided for @sessionPortabilityChosenCover.
  ///
  /// In en, this message translates to:
  /// **'Selected session cover'**
  String get sessionPortabilityChosenCover;

  /// No description provided for @sessionPortabilityGeneratedCover.
  ///
  /// In en, this message translates to:
  /// **'Cover: generated from this session'**
  String get sessionPortabilityGeneratedCover;

  /// No description provided for @sessionPortabilityChooseCover.
  ///
  /// In en, this message translates to:
  /// **'Choose cover image'**
  String get sessionPortabilityChooseCover;

  /// No description provided for @sessionPortabilityWillGenerate.
  ///
  /// In en, this message translates to:
  /// **'This session will use a generated cover.'**
  String get sessionPortabilityWillGenerate;

  /// No description provided for @sessionPortabilityUseGenerated.
  ///
  /// In en, this message translates to:
  /// **'Use generated cover'**
  String get sessionPortabilityUseGenerated;

  /// No description provided for @sessionPortabilityApply.
  ///
  /// In en, this message translates to:
  /// **'Apply to current session'**
  String get sessionPortabilityApply;

  /// No description provided for @sessionPortabilityIncludeAudio.
  ///
  /// In en, this message translates to:
  /// **'Include this audio in ZIP'**
  String get sessionPortabilityIncludeAudio;

  /// No description provided for @sessionPortabilityCompact.
  ///
  /// In en, this message translates to:
  /// **'Prefer a smaller session ZIP'**
  String get sessionPortabilityCompact;

  /// No description provided for @sessionPortabilityCompactHelp.
  ///
  /// In en, this message translates to:
  /// **'Copy only used bed ranges when it preserves playback and saves space. Voice clips and beds that need a full loop stay intact. Leave off to include the full files.'**
  String get sessionPortabilityCompactHelp;

  /// No description provided for @sessionPortabilityCompactUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Include all session audio to use this option.'**
  String get sessionPortabilityCompactUnavailable;

  /// No description provided for @sessionPortabilityExportJson.
  ///
  /// In en, this message translates to:
  /// **'Export recipe JSON'**
  String get sessionPortabilityExportJson;

  /// No description provided for @sessionPortabilityExportZip.
  ///
  /// In en, this message translates to:
  /// **'Export session ZIP'**
  String get sessionPortabilityExportZip;

  /// No description provided for @sessionPortabilityExportFlac.
  ///
  /// In en, this message translates to:
  /// **'Export combined audio (FLAC)'**
  String get sessionPortabilityExportFlac;

  /// No description provided for @sessionPortabilityFlacVsZip.
  ///
  /// In en, this message translates to:
  /// **'One audio file with the session cover. Use a ZIP to keep the session editable.'**
  String get sessionPortabilityFlacVsZip;

  /// No description provided for @sessionPortabilityCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling audio export…'**
  String get sessionPortabilityCancelling;

  /// No description provided for @sessionPortabilityCancelAudio.
  ///
  /// In en, this message translates to:
  /// **'Cancel audio export'**
  String get sessionPortabilityCancelAudio;

  /// No description provided for @sessionPortabilityOpenRecipe.
  ///
  /// In en, this message translates to:
  /// **'Open recipe JSON or session ZIP'**
  String get sessionPortabilityOpenRecipe;

  /// No description provided for @sessionPortabilityWorkingFile.
  ///
  /// In en, this message translates to:
  /// **'Working on session file'**
  String get sessionPortabilityWorkingFile;

  /// No description provided for @sessionPortabilityRenderingAudio.
  ///
  /// In en, this message translates to:
  /// **'Rendering combined audio'**
  String get sessionPortabilityRenderingAudio;

  /// No description provided for @playerResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get playerResume;

  /// No description provided for @playerPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get playerPause;

  /// No description provided for @playerOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Now Playing'**
  String get playerOpen;

  /// No description provided for @playerOpenTitled.
  ///
  /// In en, this message translates to:
  /// **'Open Now Playing: {title}'**
  String playerOpenTitled(String title);

  /// No description provided for @playerRemaining.
  ///
  /// In en, this message translates to:
  /// **'{clock} remaining'**
  String playerRemaining(String clock);

  /// No description provided for @playerCover.
  ///
  /// In en, this message translates to:
  /// **'Cover artwork for {title}'**
  String playerCover(String title);

  /// No description provided for @playerElapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed: {clock}'**
  String playerElapsed(String clock);

  /// No description provided for @playerSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer: {time}'**
  String playerSleepTimer(String time);

  /// No description provided for @playerVolume.
  ///
  /// In en, this message translates to:
  /// **'OCF volume'**
  String get playerVolume;

  /// No description provided for @playerVolumeMuted.
  ///
  /// In en, this message translates to:
  /// **'{name}: Muted (0%)'**
  String playerVolumeMuted(String name);

  /// No description provided for @playerVolumeActive.
  ///
  /// In en, this message translates to:
  /// **'{name}: {volume}'**
  String playerVolumeActive(String name, String volume);

  /// No description provided for @playerVolumeHelp.
  ///
  /// In en, this message translates to:
  /// **'Changes OCF audio only. Use your device controls for system volume.'**
  String get playerVolumeHelp;

  /// No description provided for @playerStartNew.
  ///
  /// In en, this message translates to:
  /// **'Stop and set up a new session'**
  String get playerStartNew;

  /// No description provided for @playerSessionDetails.
  ///
  /// In en, this message translates to:
  /// **'Session details'**
  String get playerSessionDetails;

  /// No description provided for @playerSleepHelp.
  ///
  /// In en, this message translates to:
  /// **'Counts down only while playback runs. Pausing also pauses the timer.'**
  String get playerSleepHelp;

  /// No description provided for @playerPosition.
  ///
  /// In en, this message translates to:
  /// **'Playback position'**
  String get playerPosition;

  /// No description provided for @playerPositionOf.
  ///
  /// In en, this message translates to:
  /// **'{position} of {duration}'**
  String playerPositionOf(String position, String duration);

  /// No description provided for @playerElapsedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Elapsed time: {time}'**
  String playerElapsedSpoken(String time);

  /// No description provided for @playerTotalSpoken.
  ///
  /// In en, this message translates to:
  /// **'Total duration: {time}'**
  String playerTotalSpoken(String time);

  /// No description provided for @playerSeeking.
  ///
  /// In en, this message translates to:
  /// **'Seeking…'**
  String get playerSeeking;

  /// No description provided for @playerHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 hour} other{{count} hours}}'**
  String playerHours(int count);

  /// No description provided for @playerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 minute} other{{count} minutes}}'**
  String playerMinutes(int count);

  /// No description provided for @playerSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 second} other{{count} seconds}}'**
  String playerSeconds(int count);

  /// No description provided for @playerPercentSpoken.
  ///
  /// In en, this message translates to:
  /// **'{percent} percent'**
  String playerPercentSpoken(int percent);

  /// No description provided for @smartSettingsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading available Smart Play options…'**
  String get smartSettingsLoading;

  /// No description provided for @smartSettingsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No published Smart Play edits for this session.'**
  String get smartSettingsEmpty;

  /// No description provided for @smartSettingsUnverified.
  ///
  /// In en, this message translates to:
  /// **'Could not verify Smart Play options. If using an offline edition, check its download. Original playback is unchanged.'**
  String get smartSettingsUnverified;

  /// No description provided for @smartSettingsCheckingAudio.
  ///
  /// In en, this message translates to:
  /// **'Checking selected audio…'**
  String get smartSettingsCheckingAudio;

  /// No description provided for @smartSettingsCanceled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Original audio is unchanged.'**
  String get smartSettingsCanceled;

  /// No description provided for @smartSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare Smart Play. Original audio is unchanged.'**
  String get smartSettingsFailed;

  /// No description provided for @smartSettingsStopCurrent.
  ///
  /// In en, this message translates to:
  /// **'Stop the current session to start another.'**
  String get smartSettingsStopCurrent;

  /// No description provided for @smartSettingsNavigationRoot.
  ///
  /// In en, this message translates to:
  /// **'Official OCF audio'**
  String get smartSettingsNavigationRoot;

  /// No description provided for @smartSettingsHow.
  ///
  /// In en, this message translates to:
  /// **'Choose only the sections you want to change. Smart Play combines the original and shared clips on this device. The first play downloads the required audio.'**
  String get smartSettingsHow;

  /// No description provided for @smartSettingsImportOriginal.
  ///
  /// In en, this message translates to:
  /// **'The website selection uses the original recording. Go back to play it.'**
  String get smartSettingsImportOriginal;

  /// No description provided for @smartSettingsImportReview.
  ///
  /// In en, this message translates to:
  /// **'Website choices loaded for review. Play to use them.'**
  String get smartSettingsImportReview;

  /// No description provided for @smartSettingsImportSession.
  ///
  /// In en, this message translates to:
  /// **'Use imported choices for this session'**
  String get smartSettingsImportSession;

  /// No description provided for @smartSettingsImportDefault.
  ///
  /// In en, this message translates to:
  /// **'Use imported website default'**
  String get smartSettingsImportDefault;

  /// No description provided for @smartSettingsRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember these choices for this session'**
  String get smartSettingsRemember;

  /// No description provided for @smartSettingsPlay.
  ///
  /// In en, this message translates to:
  /// **'Play with these choices'**
  String get smartSettingsPlay;

  /// No description provided for @smartSettingsNeedChange.
  ///
  /// In en, this message translates to:
  /// **'To use Smart Play, change at least one section. For the original recording, go back.'**
  String get smartSettingsNeedChange;

  /// No description provided for @smartSettingsPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing Smart Play'**
  String get smartSettingsPreparing;

  /// No description provided for @smartSettingsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry loading Smart Play options'**
  String get smartSettingsRetry;

  /// No description provided for @smartSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Play: {title}'**
  String smartSettingsTitle(String title);

  /// No description provided for @smartSettingsOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original ({option})'**
  String smartSettingsOriginal(String option);

  /// No description provided for @smartSettingsVerifyOriginal.
  ///
  /// In en, this message translates to:
  /// **'Verifying original audio…'**
  String get smartSettingsVerifyOriginal;

  /// No description provided for @smartSettingsVerifyClip.
  ///
  /// In en, this message translates to:
  /// **'Verifying {clip}…'**
  String smartSettingsVerifyClip(String clip);

  /// No description provided for @smartSettingsCombine.
  ///
  /// In en, this message translates to:
  /// **'Putting your selected sections together…'**
  String get smartSettingsCombine;

  /// No description provided for @officialFocusBedChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose an official Focus bed'**
  String get officialFocusBedChoose;

  /// No description provided for @officialFocusBedCancelled.
  ///
  /// In en, this message translates to:
  /// **'Download canceled. You can retry.'**
  String get officialFocusBedCancelled;

  /// No description provided for @officialFocusBedDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download the Focus bed. Check your connection and free space, then retry.'**
  String get officialFocusBedDownloadFailed;

  /// No description provided for @officialFocusBedHeading.
  ///
  /// In en, this message translates to:
  /// **'Official Focus beds'**
  String get officialFocusBedHeading;

  /// No description provided for @officialFocusBedDescription.
  ///
  /// In en, this message translates to:
  /// **'Narration-free stereo backgrounds. A bed can loop for longer sessions. Your download is saved in Library and works offline. You can also import your own audio.'**
  String get officialFocusBedDescription;

  /// No description provided for @officialFocusBedDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading Focus bed'**
  String get officialFocusBedDownloading;

  /// No description provided for @officialFocusBedVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying and saving…'**
  String get officialFocusBedVerifying;

  /// No description provided for @officialFocusBedCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get officialFocusBedCancelDownload;

  /// No description provided for @officialFocusBedChooseLevel.
  ///
  /// In en, this message translates to:
  /// **'Choose the official Focus {level} bed'**
  String officialFocusBedChooseLevel(String level);

  /// No description provided for @officialFocusBedSizeAndDuration.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min · {megabytes} MB'**
  String officialFocusBedSizeAndDuration(String minutes, String megabytes);

  /// No description provided for @officialFocusBedRoleConflict.
  ///
  /// In en, this message translates to:
  /// **'The same file already has a different role in Library.'**
  String get officialFocusBedRoleConflict;

  /// No description provided for @officialFocusBedCopyChanged.
  ///
  /// In en, this message translates to:
  /// **'The Library copy changed. Remove it from Library before downloading again.'**
  String get officialFocusBedCopyChanged;

  /// No description provided for @officialFocusBedDurationUnverified.
  ///
  /// In en, this message translates to:
  /// **'This device could not verify the Focus bed duration.'**
  String get officialFocusBedDurationUnverified;

  /// No description provided for @officialFocusBedEntryMismatch.
  ///
  /// In en, this message translates to:
  /// **'The installed bed does not match the official entry.'**
  String get officialFocusBedEntryMismatch;

  /// No description provided for @welcomeTourTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick tour'**
  String get welcomeTourTitle;

  /// No description provided for @welcomeTourHeading.
  ///
  /// In en, this message translates to:
  /// **'Welcome to {appName}'**
  String welcomeTourHeading(String appName);

  /// No description provided for @welcomeTourIntro.
  ///
  /// In en, this message translates to:
  /// **'Start with an official recording or make a session of your own. There’s no account to create.'**
  String get welcomeTourIntro;

  /// No description provided for @welcomeTourPlay.
  ///
  /// In en, this message translates to:
  /// **'Browse official recordings and choose {playAction}. Use {keepAction} only if you want to save a copy for later.'**
  String welcomeTourPlay(String playAction, String keepAction);

  /// No description provided for @welcomeTourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add WAV, FLAC or MP3 files from your device. Your imported audio and recordings stay on this device.'**
  String get welcomeTourLibrary;

  /// No description provided for @welcomeTourCreate.
  ///
  /// In en, this message translates to:
  /// **'Build a timeline from reusable blocks, or try a Personal Function template. Record shared parts once and reuse them.'**
  String get welcomeTourCreate;

  /// No description provided for @welcomeTourSettings.
  ///
  /// In en, this message translates to:
  /// **'Choose {system}, {light} or {dark}. Manage the audio cache or set where session exports go.'**
  String welcomeTourSettings(String system, String light, String dark);

  /// No description provided for @welcomeTourDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get welcomeTourDone;

  /// No description provided for @welcomeTourPlayAction.
  ///
  /// In en, this message translates to:
  /// **'Play latest'**
  String get welcomeTourPlayAction;

  /// No description provided for @practiceSettingsReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read local practice settings.'**
  String get practiceSettingsReadFailed;

  /// No description provided for @practiceSettingsWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change local practice settings.'**
  String get practiceSettingsWriteFailed;

  /// No description provided for @practiceClearCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear completed listen counts?'**
  String get practiceClearCountTitle;

  /// No description provided for @practiceClearCountBody.
  ///
  /// In en, this message translates to:
  /// **'This removes listen counts from this device. Learned marks, favorites, audio and exported backups stay as they are.'**
  String get practiceClearCountBody;

  /// No description provided for @practiceClearCounts.
  ///
  /// In en, this message translates to:
  /// **'Clear counts'**
  String get practiceClearCounts;

  /// No description provided for @practiceHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice history'**
  String get practiceHistoryTitle;

  /// No description provided for @practiceHistoryCountToggle.
  ///
  /// In en, this message translates to:
  /// **'Count completed listens'**
  String get practiceHistoryCountToggle;

  /// No description provided for @practiceHistoryCountHelp.
  ///
  /// In en, this message translates to:
  /// **'Counts are optional and stay on this device unless you export a backup. Finish an original official recording to count one listen for that edition. Smart Play, stopping early and skipping unheard audio do not count. This does not change your Learned marks.'**
  String get practiceHistoryCountHelp;

  /// No description provided for @practiceHistoryClearAction.
  ///
  /// In en, this message translates to:
  /// **'Clear completed listen counts'**
  String get practiceHistoryClearAction;

  /// No description provided for @morningCueOriginalHumanPlus.
  ///
  /// In en, this message translates to:
  /// **'Original Human Plus'**
  String get morningCueOriginalHumanPlus;

  /// No description provided for @morningCueSearch.
  ///
  /// In en, this message translates to:
  /// **'Search cues'**
  String get morningCueSearch;

  /// No description provided for @morningCueLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the cue catalog. Existing cues were not changed.'**
  String get morningCueLoadFailed;

  /// No description provided for @morningCueLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading guide cues'**
  String get morningCueLoading;

  /// No description provided for @morningCueEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching cues.'**
  String get morningCueEmpty;

  /// No description provided for @morningCueAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Already added'**
  String get morningCueAlreadyAdded;

  /// No description provided for @morningAffirmationPosition.
  ///
  /// In en, this message translates to:
  /// **'{position}. Affirmation'**
  String morningAffirmationPosition(int position);

  /// No description provided for @morningSavedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable saved session'**
  String get morningSavedUnavailable;

  /// No description provided for @morningSavedUnavailableHelp.
  ///
  /// In en, this message translates to:
  /// **'Restore the saved session or remove it from My Morning.'**
  String get morningSavedUnavailableHelp;

  /// No description provided for @morningSavedRestoreAudioBeforePlay.
  ///
  /// In en, this message translates to:
  /// **'Restore the missing audio to play this session.'**
  String get morningSavedRestoreAudioBeforePlay;

  /// No description provided for @morningSavedCustomTimeline.
  ///
  /// In en, this message translates to:
  /// **'Custom timeline'**
  String get morningSavedCustomTimeline;

  /// No description provided for @createTimelineVoiceCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other {{count} voice clips}}'**
  String createTimelineVoiceCount(int count);

  /// No description provided for @createTimelineUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get createTimelineUnspecified;

  /// No description provided for @createClipFileType.
  ///
  /// In en, this message translates to:
  /// **'WAV audio'**
  String get createClipFileType;

  /// No description provided for @createClipPositionSeconds.
  ///
  /// In en, this message translates to:
  /// **'{position} seconds'**
  String createClipPositionSeconds(String position);

  /// No description provided for @recorderMicrophoneDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission was not granted. Playback is still available.'**
  String get recorderMicrophoneDenied;

  /// No description provided for @recorderStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording. Check the microphone and free space.'**
  String get recorderStartFailed;

  /// No description provided for @recorderFinishFailed.
  ///
  /// In en, this message translates to:
  /// **'Recording did not finish cleanly. Your draft was kept.'**
  String get recorderFinishFailed;

  /// No description provided for @recorderDraftPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'This draft did not play successfully.'**
  String get recorderDraftPlaybackFailed;

  /// No description provided for @recorderAdjustedCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the adjusted copy. Your original is unchanged.'**
  String get recorderAdjustedCopyFailed;

  /// No description provided for @recorderPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play this recording.'**
  String get recorderPlaybackFailed;

  /// No description provided for @recorderAuditionControlFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not pause or resume this audition.'**
  String get recorderAuditionControlFailed;

  /// No description provided for @recorderNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give this recording a name first.'**
  String get recorderNameRequired;

  /// No description provided for @recorderNoSignal.
  ///
  /// In en, this message translates to:
  /// **'No microphone signal was captured. Check microphone access and try again. Your previous take is unchanged.'**
  String get recorderNoSignal;

  /// No description provided for @recorderSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this recording. Check the free space. The local draft was kept.'**
  String get recorderSaveFailed;

  /// No description provided for @recorderFinishBeforeLeaving.
  ///
  /// In en, this message translates to:
  /// **'Stop, then save or discard your draft before leaving.'**
  String get recorderFinishBeforeLeaving;

  /// No description provided for @recorderSpokenClip.
  ///
  /// In en, this message translates to:
  /// **'Spoken clip'**
  String get recorderSpokenClip;

  /// No description provided for @recorderAdjustedPreview.
  ///
  /// In en, this message translates to:
  /// **'Adjusted recording preview'**
  String get recorderAdjustedPreview;

  /// No description provided for @recorderPreview.
  ///
  /// In en, this message translates to:
  /// **'Recording preview'**
  String get recorderPreview;

  /// No description provided for @backupPrivateStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Private backup storage is unavailable.'**
  String get backupPrivateStorageUnavailable;

  /// No description provided for @backupChooseOcfFile.
  ///
  /// In en, this message translates to:
  /// **'Choose an OCF app backup (.ocfbackup).'**
  String get backupChooseOcfFile;

  /// No description provided for @backupPriorReviewPending.
  ///
  /// In en, this message translates to:
  /// **'Review or discard the previous backup first.'**
  String get backupPriorReviewPending;

  /// No description provided for @backupPreparationInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Backup preparation was interrupted. Open the original backup to try again. No changes were restored.'**
  String get backupPreparationInterrupted;

  /// No description provided for @backupPreparationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check that backup. Check available storage and try again.'**
  String get backupPreparationFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'pt':
      {
        switch (locale.countryCode) {
          case 'BR':
            return AppLocalizationsPtBr();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
