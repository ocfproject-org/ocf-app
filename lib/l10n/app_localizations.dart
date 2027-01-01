// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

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
    Locale('fr'),
    Locale('pt'),
    Locale('pt', 'BR'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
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
  /// **'Browse official recordings, open Favorites, or start Quick Play with your own audio.'**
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
  /// **'Add WAV, FLAC, MP3 or M4A'**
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
  /// **'Build a mix, timeline, editable Focus journey or custom OCF function. Open saved sessions or record your own audio.'**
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
  /// **'Play local audio or background sound'**
  String get playLocal;

  /// No description provided for @buildPersonalFunction.
  ///
  /// In en, this message translates to:
  /// **'Build a Personal Function'**
  String get buildPersonalFunction;

  /// No description provided for @acceptedTakesTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage accepted takes'**
  String get acceptedTakesTitle;

  /// No description provided for @acceptedTakesHelp.
  ///
  /// In en, this message translates to:
  /// **'Unassign a take to stop reusing it for that prompt. The recording stays in your Library, and sessions that already use it are unchanged.'**
  String get acceptedTakesHelp;

  /// No description provided for @acceptedTakesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No accepted takes to manage.'**
  String get acceptedTakesEmpty;

  /// No description provided for @acceptedTakeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Recording unavailable'**
  String get acceptedTakeUnavailable;

  /// No description provided for @acceptedTakePrompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt: {prompt} · {locale}'**
  String acceptedTakePrompt(String prompt, String locale);

  /// No description provided for @acceptedTakeWording.
  ///
  /// In en, this message translates to:
  /// **'Show recorded wording'**
  String get acceptedTakeWording;

  /// No description provided for @acceptedTakeUnassign.
  ///
  /// In en, this message translates to:
  /// **'Unassign take'**
  String get acceptedTakeUnassign;

  /// No description provided for @acceptedTakeUnassignTitle.
  ///
  /// In en, this message translates to:
  /// **'Unassign this take?'**
  String get acceptedTakeUnassignTitle;

  /// No description provided for @acceptedTakeUnassignConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop using “{title}” for the {prompt} prompt ({locale})? The recording and existing sessions will stay.'**
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  );

  /// No description provided for @acceptedTakeUnassigned.
  ///
  /// In en, this message translates to:
  /// **'Take unassigned. Your recording and sessions are unchanged.'**
  String get acceptedTakeUnassigned;

  /// No description provided for @acceptedTakeUnassignFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not unassign this take. Review the current assignment and try again.'**
  String get acceptedTakeUnassignFailed;

  /// No description provided for @acceptedTakeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get acceptedTakeCancel;

  /// No description provided for @acceptedTakeRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry loading accepted takes'**
  String get acceptedTakeRetry;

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
  /// **'Local audio, stereo noise, rain and ocean surf. No account or connection required.'**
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

  /// No description provided for @regularLanguageHelp.
  ///
  /// In en, this message translates to:
  /// **'Spanish, Brazilian Portuguese, French and Simplified Chinese include provisional translated text and cues for personal practice. Official recordings remain in their original language. In Android builds with localized notifications, built-in playback and reminder messages follow the app language, with English fallback. Your own text stays unchanged. When using Spanish, Brazilian Portuguese, French or Simplified Chinese, you can report a translation problem from the Function Guide index, a translated guide or script, or Listening help. Nothing is sent automatically.'**
  String get regularLanguageHelp;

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
  /// **'Offline editions'**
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

  /// No description provided for @detailClearPersonalLearned.
  ///
  /// In en, this message translates to:
  /// **'Clear Personal Function learned mark'**
  String get detailClearPersonalLearned;

  /// No description provided for @detailClearPersonalLearnedTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear this Personal Function learned mark?'**
  String get detailClearPersonalLearnedTitle;

  /// No description provided for @detailClearPersonalLearnedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove the Personal Function learned mark for “{title}”? Other learned marks, listening history, recordings, and sessions will stay.'**
  String detailClearPersonalLearnedConfirm(String title);

  /// No description provided for @detailClearPersonalLearnedCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get detailClearPersonalLearnedCancel;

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

  /// No description provided for @offlineEditionAndroidIntro.
  ///
  /// In en, this message translates to:
  /// **'You can switch apps while this edition downloads. If Android stops the app or you lose your connection, reopen OCF and resume with the same edition and format. Verified recordings play without internet.'**
  String get offlineEditionAndroidIntro;

  /// No description provided for @offlineEditionBackgroundUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Android could not keep the download running. Reopen OCF and resume; downloaded data is kept.'**
  String get offlineEditionBackgroundUnavailable;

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

  /// No description provided for @offlineEditionIncludeFocusBeds.
  ///
  /// In en, this message translates to:
  /// **'Include Focus beds for offline customization'**
  String get offlineEditionIncludeFocusBeds;

  /// No description provided for @offlineEditionFocusBedsHelp.
  ///
  /// In en, this message translates to:
  /// **'Download the shared narration-free Focus beds once. You can reuse them in custom sessions across editions. Turn this off for a smaller, playback-only download.'**
  String get offlineEditionFocusBedsHelp;

  /// No description provided for @offlineEditionFocusBedsSize.
  ///
  /// In en, this message translates to:
  /// **'Focus beds · {size} (shared across editions)'**
  String offlineEditionFocusBedsSize(String size);

  /// No description provided for @offlineEditionFocusBedsRemaining.
  ///
  /// In en, this message translates to:
  /// **'{size} of Focus beds still needed.'**
  String offlineEditionFocusBedsRemaining(String size);

  /// No description provided for @offlineEditionFocusBedsReady.
  ///
  /// In en, this message translates to:
  /// **'Focus beds are ready for offline customization.'**
  String get offlineEditionFocusBedsReady;

  /// No description provided for @offlineEditionAddFocusBeds.
  ///
  /// In en, this message translates to:
  /// **'Add Focus beds'**
  String get offlineEditionAddFocusBeds;

  /// No description provided for @offlineEditionFocusBedProgress.
  ///
  /// In en, this message translates to:
  /// **'Saving the Focus {level} bed for offline use'**
  String offlineEditionFocusBedProgress(String level);

  /// No description provided for @offlineEditionAddTranscripts.
  ///
  /// In en, this message translates to:
  /// **'Add available transcripts'**
  String get offlineEditionAddTranscripts;

  /// No description provided for @offlineEditionTranscriptsProgress.
  ///
  /// In en, this message translates to:
  /// **'Saving transcripts for offline use'**
  String get offlineEditionTranscriptsProgress;

  /// No description provided for @offlineEditionTranscriptsReady.
  ///
  /// In en, this message translates to:
  /// **'Transcripts are available offline.'**
  String get offlineEditionTranscriptsReady;

  /// No description provided for @offlineEditionOriginalsReady.
  ///
  /// In en, this message translates to:
  /// **'Original recordings already downloaded.'**
  String get offlineEditionOriginalsReady;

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
  /// **'Adds offline playback choices in OCF only.'**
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
  /// **'This removes all in-app downloads for this edition, including both recording formats and any Smart Play files and transcripts. Individual Keep offline recordings and exported folders are unchanged. Your custom sessions, templates, voice recordings, other editions, and shared Focus beds stay on this device.'**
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

  /// No description provided for @offlineEditionCheckingRecordings.
  ///
  /// In en, this message translates to:
  /// **'Checking recording {current} of {total}'**
  String offlineEditionCheckingRecordings(int current, int total);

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

  /// No description provided for @officialStatusCopyProgress.
  ///
  /// In en, this message translates to:
  /// **'Copying recordings: {count} of {total} verified'**
  String officialStatusCopyProgress(int count, int total);

  /// No description provided for @officialStatusCopyMany.
  ///
  /// In en, this message translates to:
  /// **'Copied {count} recordings to {folder}.'**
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

  /// No description provided for @affirmationRecorderScript.
  ///
  /// In en, this message translates to:
  /// **'Reading script (optional)'**
  String get affirmationRecorderScript;

  /// No description provided for @affirmationRecorderNoScript.
  ///
  /// In en, this message translates to:
  /// **'No script'**
  String get affirmationRecorderNoScript;

  /// No description provided for @affirmationRecorderMorning.
  ///
  /// In en, this message translates to:
  /// **'My Morning affirmations'**
  String get affirmationRecorderMorning;

  /// No description provided for @affirmationRecorderCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom text'**
  String get affirmationRecorderCustom;

  /// No description provided for @affirmationRecorderEnterScript.
  ///
  /// In en, this message translates to:
  /// **'Text to read while recording'**
  String get affirmationRecorderEnterScript;

  /// No description provided for @affirmationRecorderEmptyMorning.
  ///
  /// In en, this message translates to:
  /// **'No affirmations are available in My Morning. Add some, choose custom text, or select No script.'**
  String get affirmationRecorderEmptyMorning;

  /// No description provided for @savedSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved sessions'**
  String get savedSessionsTitle;

  /// No description provided for @savedSessionsConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Session saved in Create → Saved sessions.'**
  String get savedSessionsConfirmation;

  /// No description provided for @savedSessionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No named sessions saved yet.'**
  String get savedSessionsEmpty;

  /// No description provided for @savedSessionsRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved sessions. Retry'**
  String get savedSessionsRetry;

  /// No description provided for @savedSessionsPlayError.
  ///
  /// In en, this message translates to:
  /// **'Could not play this saved session.'**
  String get savedSessionsPlayError;

  /// No description provided for @savedSessionsTimeline.
  ///
  /// In en, this message translates to:
  /// **'Custom timeline'**
  String get savedSessionsTimeline;

  /// No description provided for @savedSessionsMix.
  ///
  /// In en, this message translates to:
  /// **'Custom mix'**
  String get savedSessionsMix;

  /// No description provided for @detailMoreRecordingDetails.
  ///
  /// In en, this message translates to:
  /// **'More recording details'**
  String get detailMoreRecordingDetails;

  /// No description provided for @detailQuickUse.
  ///
  /// In en, this message translates to:
  /// **'How to use the cue'**
  String get detailQuickUse;

  /// No description provided for @detailRecommendedFirst.
  ///
  /// In en, this message translates to:
  /// **'Recommended first: {title}'**
  String detailRecommendedFirst(String title);

  /// No description provided for @savedSessionsManage.
  ///
  /// In en, this message translates to:
  /// **'Manage saved session'**
  String get savedSessionsManage;

  /// No description provided for @savedSessionsEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit session'**
  String get savedSessionsEdit;

  /// No description provided for @savedSessionsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete saved session'**
  String get savedSessionsDelete;

  /// No description provided for @savedSessionsConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete “{title}”? It will also be removed from My Morning. Your Library audio and working timeline will not be deleted.'**
  String savedSessionsConfirmDelete(String title);

  /// No description provided for @savedSessionsProtected.
  ///
  /// In en, this message translates to:
  /// **'This session has no editable local recipe.'**
  String get savedSessionsProtected;

  /// No description provided for @savedSessionsManageError.
  ///
  /// In en, this message translates to:
  /// **'Could not change this saved session. Reopen Saved Sessions and try again.'**
  String get savedSessionsManageError;

  /// No description provided for @reminderCustomSound.
  ///
  /// In en, this message translates to:
  /// **'Custom sound'**
  String get reminderCustomSound;

  /// No description provided for @reminderCustomChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a sound file'**
  String get reminderCustomChoose;

  /// No description provided for @reminderCustomReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace custom sound'**
  String get reminderCustomReplace;

  /// No description provided for @reminderCustomRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove custom sound'**
  String get reminderCustomRemove;

  /// No description provided for @reminderCustomMissing.
  ///
  /// In en, this message translates to:
  /// **'The saved custom sound is missing. Choose a sound, then save to use it.'**
  String get reminderCustomMissing;

  /// No description provided for @reminderCustomFailed.
  ///
  /// In en, this message translates to:
  /// **'Choose a compatible WAV, MP3, FLAC, M4A or OGG clip up to 8 seconds. Your previous tone was not changed.'**
  String get reminderCustomFailed;

  /// No description provided for @reminderCustomRemovePending.
  ///
  /// In en, this message translates to:
  /// **'Save to remove the custom sound. Until then, your saved cues are unchanged.'**
  String get reminderCustomRemovePending;

  /// No description provided for @morningPinMoveEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move {title} earlier'**
  String morningPinMoveEarlier(String title);

  /// No description provided for @morningPinMoveLater.
  ///
  /// In en, this message translates to:
  /// **'Move {title} later'**
  String morningPinMoveLater(String title);

  /// No description provided for @morningPinMoved.
  ///
  /// In en, this message translates to:
  /// **'{title} moved to position {position}.'**
  String morningPinMoved(String title, int position);

  /// No description provided for @morningPinOrderChanged.
  ///
  /// In en, this message translates to:
  /// **'My Morning shortcuts changed. Check the current order and try again.'**
  String get morningPinOrderChanged;

  /// No description provided for @savedSessionsProtectedMix.
  ///
  /// In en, this message translates to:
  /// **'Protected mix'**
  String get savedSessionsProtectedMix;

  /// No description provided for @savedMixEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit saved mix'**
  String get savedMixEditTitle;

  /// No description provided for @savedMixEditHelp.
  ///
  /// In en, this message translates to:
  /// **'Changes apply only to this saved mix. The mix you were working on and the audio in your Library stay as they are.'**
  String get savedMixEditHelp;

  /// No description provided for @savedMixLayerHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a source for each layer from your Library. Complete recordings are not split into stems.'**
  String get savedMixLayerHelp;

  /// No description provided for @savedMixName.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get savedMixName;

  /// No description provided for @savedMixNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a session name.'**
  String get savedMixNameRequired;

  /// No description provided for @savedMixTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer (seconds)'**
  String get savedMixTimer;

  /// No description provided for @savedMixTimerHelp.
  ///
  /// In en, this message translates to:
  /// **'0 means no timer. Enter up to 86,400 seconds.'**
  String get savedMixTimerHelp;

  /// No description provided for @savedMixTimerInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number from 0 to 86,400.'**
  String get savedMixTimerInvalid;

  /// No description provided for @savedMixSave.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get savedMixSave;

  /// No description provided for @savedMixCheckFields.
  ///
  /// In en, this message translates to:
  /// **'Check the highlighted fields before saving.'**
  String get savedMixCheckFields;

  /// No description provided for @savedMixSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save this mix. Your changes are still here so you can try again.'**
  String get savedMixSaveError;

  /// No description provided for @savedSessionsImportedCopy.
  ///
  /// In en, this message translates to:
  /// **'Imported copy'**
  String get savedSessionsImportedCopy;

  /// No description provided for @savedSessionsRemoveImport.
  ///
  /// In en, this message translates to:
  /// **'Remove imported copy'**
  String get savedSessionsRemoveImport;

  /// No description provided for @savedSessionsConfirmRemoveImport.
  ///
  /// In en, this message translates to:
  /// **'Remove the OCF copy of “{title}” from this device? Its included audio and My Morning shortcut will also be removed. The original file and other copies are not changed.'**
  String savedSessionsConfirmRemoveImport(String title);

  /// No description provided for @savedSessionsStopToRemoveImport.
  ///
  /// In en, this message translates to:
  /// **'Stop playback and wait for any current import to finish before removing this copy.'**
  String get savedSessionsStopToRemoveImport;

  /// No description provided for @savedSessionsImportInUse.
  ///
  /// In en, this message translates to:
  /// **'Imported audio is still in use'**
  String get savedSessionsImportInUse;

  /// No description provided for @savedSessionsImportInUseDetails.
  ///
  /// In en, this message translates to:
  /// **'“{title}” was not removed. Remove or replace its audio in the items below before trying again.'**
  String savedSessionsImportInUseDetails(String title);

  /// No description provided for @savedBedSwapAction.
  ///
  /// In en, this message translates to:
  /// **'Replace bed across this session'**
  String get savedBedSwapAction;

  /// No description provided for @savedBedSwapFrom.
  ///
  /// In en, this message translates to:
  /// **'Current bed: {title}'**
  String savedBedSwapFrom(String title);

  /// No description provided for @savedBedSwapTo.
  ///
  /// In en, this message translates to:
  /// **'Replacement: {title}'**
  String savedBedSwapTo(String title);

  /// No description provided for @savedBedSwapCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No blocks can be replaced together.} =1{1 block will change} other{{count} blocks will change}}'**
  String savedBedSwapCount(int count);

  /// No description provided for @savedBedSwapBlock.
  ///
  /// In en, this message translates to:
  /// **'Block {number}: {title}'**
  String savedBedSwapBlock(int number, String title);

  /// No description provided for @savedBedSwapLinked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 block uses a linked excerpt. Edit it separately to replace that bed.} other{{count} blocks use linked excerpts. Edit them separately to replace those beds.}}'**
  String savedBedSwapLinked(int count);

  /// No description provided for @savedBedSwapEditBlock.
  ///
  /// In en, this message translates to:
  /// **'Edit block {number}: {title}'**
  String savedBedSwapEditBlock(int number, String title);

  /// No description provided for @savedBedSwapVoices.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 block also uses this recording as a voice. It will still need the original file.} other{{count} blocks also use this recording as a voice. They will still need the original file.}}'**
  String savedBedSwapVoices(int count);

  /// No description provided for @savedBedSwapPicker.
  ///
  /// In en, this message translates to:
  /// **'Choose a replacement bed from Library'**
  String get savedBedSwapPicker;

  /// No description provided for @savedBedSwapNoBeds.
  ///
  /// In en, this message translates to:
  /// **'No other background beds are in Library. Choose an official Focus bed or import one first.'**
  String get savedBedSwapNoBeds;

  /// No description provided for @savedBedSwapDoesNotFit.
  ///
  /// In en, this message translates to:
  /// **'This replacement is too short for the saved bed timing in these blocks. Choose a longer bed.'**
  String get savedBedSwapDoesNotFit;

  /// No description provided for @savedBedSwapKeep.
  ///
  /// In en, this message translates to:
  /// **'Voices and other settings stay as they are. This does not delete audio from Library.'**
  String get savedBedSwapKeep;

  /// No description provided for @savedBedSwapApply.
  ///
  /// In en, this message translates to:
  /// **'Replace and save'**
  String get savedBedSwapApply;

  /// No description provided for @savedBedSwapFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not replace the bed. Reopen the saved session and try again.'**
  String get savedBedSwapFailed;

  /// No description provided for @savedBedSwapSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved session updated. The original recording remains in Library.'**
  String get savedBedSwapSaved;

  /// No description provided for @savedBedSwapStopPlayback.
  ///
  /// In en, this message translates to:
  /// **'Stop playback before replacing the bed.'**
  String get savedBedSwapStopPlayback;

  /// No description provided for @backupFileType.
  ///
  /// In en, this message translates to:
  /// **'OCF app backup'**
  String get backupFileType;

  /// No description provided for @backupPrivateStorage.
  ///
  /// In en, this message translates to:
  /// **'Private backup storage is unavailable.'**
  String get backupPrivateStorage;

  /// No description provided for @backupOperationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Backup operation cancelled.'**
  String get backupOperationCancelled;

  /// No description provided for @backupLocalBusy.
  ///
  /// In en, this message translates to:
  /// **'Local data is busy. Finish the other change and try again.'**
  String get backupLocalBusy;

  /// No description provided for @backupPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'The document picker could not finish.'**
  String get backupPickerFailed;

  /// No description provided for @backupSaveUnverified.
  ///
  /// In en, this message translates to:
  /// **'The saved backup could not be verified. Do not use it to migrate.'**
  String get backupSaveUnverified;

  /// No description provided for @backupOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the backup operation. Check available storage and try again.'**
  String get backupOperationFailed;

  /// No description provided for @maintenanceBackupInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not verify this backup. Check the file and review it again.'**
  String get maintenanceBackupInvalid;

  /// No description provided for @backupExportCopying.
  ///
  /// In en, this message translates to:
  /// **'Copying data for the backup'**
  String get backupExportCopying;

  /// No description provided for @backupExportBuilding.
  ///
  /// In en, this message translates to:
  /// **'Building the backup file'**
  String get backupExportBuilding;

  /// No description provided for @backupExportVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying the backup file'**
  String get backupExportVerifying;

  /// No description provided for @backupExportReviewing.
  ///
  /// In en, this message translates to:
  /// **'Checking recordings and sessions'**
  String get backupExportReviewing;

  /// No description provided for @backupPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing and verifying your backup'**
  String get backupPreparing;

  /// No description provided for @backupSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving and verifying your backup'**
  String get backupSaving;

  /// No description provided for @backupSaveCancelled.
  ///
  /// In en, this message translates to:
  /// **'Save cancelled. You can choose another location.'**
  String get backupSaveCancelled;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved and verified {name}.'**
  String backupSaved(String name);

  /// No description provided for @backupOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening backup'**
  String get backupOpening;

  /// No description provided for @backupOpenCancelled.
  ///
  /// In en, this message translates to:
  /// **'Open cancelled.'**
  String get backupOpenCancelled;

  /// No description provided for @backupChooseFileType.
  ///
  /// In en, this message translates to:
  /// **'Choose an OCF app backup (.ocfbackup).'**
  String get backupChooseFileType;

  /// No description provided for @backupRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring reviewed data'**
  String get backupRestoring;

  /// No description provided for @backupStopPlayback.
  ///
  /// In en, this message translates to:
  /// **'Stop playback before restoring an app backup.'**
  String get backupStopPlayback;

  /// No description provided for @backupReopenAfterRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup restored. Reopen OCF to refresh the restored data.'**
  String get backupReopenAfterRestore;

  /// No description provided for @backupRestoredFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, =1{file} other{files}}'**
  String backupRestoredFiles(int count);

  /// No description provided for @backupRestoredTakes.
  ///
  /// In en, this message translates to:
  /// **'{count} reusable voice {count, plural, =1{take} other{takes}}'**
  String backupRestoredTakes(int count);

  /// No description provided for @backupRestoredRecords.
  ///
  /// In en, this message translates to:
  /// **'{count} library {count, plural, =1{record} other{records}}'**
  String backupRestoredRecords(int count);

  /// No description provided for @backupRestoredNoAdditions.
  ///
  /// In en, this message translates to:
  /// **'Restore finished. No new items were added.'**
  String get backupRestoredNoAdditions;

  /// No description provided for @backupRestoredAdditions.
  ///
  /// In en, this message translates to:
  /// **'Restore finished. Added {items}.'**
  String backupRestoredAdditions(String items);

  /// No description provided for @backupOpeningSavedReview.
  ///
  /// In en, this message translates to:
  /// **'Opening saved backup review'**
  String get backupOpeningSavedReview;

  /// No description provided for @backupChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking backup'**
  String get backupChecking;

  /// No description provided for @backupReviewingLocalChanges.
  ///
  /// In en, this message translates to:
  /// **'Reviewing local changes'**
  String get backupReviewingLocalChanges;

  /// No description provided for @backupPreparingSelected.
  ///
  /// In en, this message translates to:
  /// **'Preparing selected items'**
  String get backupPreparingSelected;

  /// No description provided for @backupCheckingChanges.
  ///
  /// In en, this message translates to:
  /// **'Checking backup and reviewing changes'**
  String get backupCheckingChanges;

  /// No description provided for @backupCareNote.
  ///
  /// In en, this message translates to:
  /// **'Keep a backup outside the app before uninstalling or switching between the preview and store versions. The backup can contain personal voice clips, sessions, settings, and practice data. It does not include downloaded official audio.'**
  String get backupCareNote;

  /// No description provided for @backupExportSection.
  ///
  /// In en, this message translates to:
  /// **'Back up'**
  String get backupExportSection;

  /// No description provided for @backupRestoreSection.
  ///
  /// In en, this message translates to:
  /// **'Restore from a backup'**
  String get backupRestoreSection;

  /// No description provided for @backupAllPortable.
  ///
  /// In en, this message translates to:
  /// **'All portable data'**
  String get backupAllPortable;

  /// No description provided for @backupFullScope.
  ///
  /// In en, this message translates to:
  /// **'Selecting everything also includes your working mix, timeline, and imported audio.'**
  String get backupFullScope;

  /// No description provided for @backupSelectedCategories.
  ///
  /// In en, this message translates to:
  /// **'Selected categories: {categories}.'**
  String backupSelectedCategories(String categories);

  /// No description provided for @backupSettingsScope.
  ///
  /// In en, this message translates to:
  /// **'Includes saved appearance, Smart Play, and supported website preferences. App language, visualizer preferences, and Android system settings are not included.'**
  String get backupSettingsScope;

  /// No description provided for @backupSettingsSavedScope.
  ///
  /// In en, this message translates to:
  /// **'Settings included: {settings}.'**
  String backupSettingsSavedScope(String settings);

  /// No description provided for @backupPortableAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get backupPortableAppearance;

  /// No description provided for @backupPortableSmartPlay.
  ///
  /// In en, this message translates to:
  /// **'Smart Play'**
  String get backupPortableSmartPlay;

  /// No description provided for @backupPortableWebsite.
  ///
  /// In en, this message translates to:
  /// **'Compatible website preferences'**
  String get backupPortableWebsite;

  /// No description provided for @backupPortableWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome prompt'**
  String get backupPortableWelcome;

  /// No description provided for @backupSettingsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved appearance or Smart Play preferences were found to include.'**
  String get backupSettingsEmpty;

  /// No description provided for @backupSettingsNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Appearance and Smart Play settings were not selected.'**
  String get backupSettingsNotSelected;

  /// No description provided for @backupRestoreFullScope.
  ///
  /// In en, this message translates to:
  /// **'When available, restore My Morning pins, the working mix and timeline along with the rest of the backup.'**
  String get backupRestoreFullScope;

  /// No description provided for @atReuseVoice.
  ///
  /// In en, this message translates to:
  /// **'Use a voice recording already in your Library, import a file, or record a new one.'**
  String get atReuseVoice;

  /// No description provided for @atImportVoice.
  ///
  /// In en, this message translates to:
  /// **'Import a voice recording'**
  String get atImportVoice;

  /// No description provided for @backupPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare an app backup'**
  String get backupPrepare;

  /// No description provided for @backupSelectExport.
  ///
  /// In en, this message translates to:
  /// **'Choose what to back up'**
  String get backupSelectExport;

  /// No description provided for @backupOpen.
  ///
  /// In en, this message translates to:
  /// **'Open an app backup'**
  String get backupOpen;

  /// No description provided for @backupSelectRestore.
  ///
  /// In en, this message translates to:
  /// **'Choose what to restore'**
  String get backupSelectRestore;

  /// No description provided for @backupNotifyReview.
  ///
  /// In en, this message translates to:
  /// **'Notify when the next backup can be reviewed'**
  String get backupNotifyReview;

  /// No description provided for @backupNotifyReviewHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional. The alert contains no backup details. If Android stops the app before preparation finishes, reopen the backup to retry.'**
  String get backupNotifyReviewHelp;

  /// No description provided for @backupRecheck.
  ///
  /// In en, this message translates to:
  /// **'Recheck saved backup'**
  String get backupRecheck;

  /// No description provided for @backupDiscardingSavedReview.
  ///
  /// In en, this message translates to:
  /// **'Discarding saved backup review'**
  String get backupDiscardingSavedReview;

  /// No description provided for @backupDiscardSavedReview.
  ///
  /// In en, this message translates to:
  /// **'Discard saved backup review'**
  String get backupDiscardSavedReview;

  /// No description provided for @backupCancelPreparation.
  ///
  /// In en, this message translates to:
  /// **'Cancel preparation'**
  String get backupCancelPreparation;

  /// No description provided for @backupReadyToSave.
  ///
  /// In en, this message translates to:
  /// **'Ready to save: {sessions} sessions and {takes} reusable voice takes.'**
  String backupReadyToSave(int sessions, int takes);

  /// No description provided for @backupIncludedCategories.
  ///
  /// In en, this message translates to:
  /// **'Included categories: {categories}.'**
  String backupIncludedCategories(String categories);

  /// No description provided for @backupSessionsAudio.
  ///
  /// In en, this message translates to:
  /// **'The backup may include recordings used by these sessions.'**
  String get backupSessionsAudio;

  /// No description provided for @backupMediaNotIncluded.
  ///
  /// In en, this message translates to:
  /// **'{count} media references could not be included.'**
  String backupMediaNotIncluded(int count);

  /// No description provided for @backupSaveAs.
  ///
  /// In en, this message translates to:
  /// **'Save backup as…'**
  String get backupSaveAs;

  /// No description provided for @backupReviewName.
  ///
  /// In en, this message translates to:
  /// **'Review: {name}'**
  String backupReviewName(String name);

  /// No description provided for @backupConflictHelp.
  ///
  /// In en, this message translates to:
  /// **'Existing conflicting files and recordings will be kept. Only reviewed additions and compatible records are restored.'**
  String get backupConflictHelp;

  /// No description provided for @backupReviewCounts.
  ///
  /// In en, this message translates to:
  /// **'{sessions} sessions in the backup · {takes} new reusable voice takes'**
  String backupReviewCounts(int sessions, int takes);

  /// No description provided for @backupReviewConflicts.
  ///
  /// In en, this message translates to:
  /// **'{groups} conflicting file groups and {takes} conflicting takes kept as-is'**
  String backupReviewConflicts(int groups, int takes);

  /// No description provided for @backupReviewMediaNeeded.
  ///
  /// In en, this message translates to:
  /// **'{count} media references still need their source files.'**
  String backupReviewMediaNeeded(int count);

  /// No description provided for @backupReviewLibraryCounts.
  ///
  /// In en, this message translates to:
  /// **'Library records: {added} new, {duplicates} already present, {conflicts} conflicting.'**
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts);

  /// No description provided for @backupRestoreReviewed.
  ///
  /// In en, this message translates to:
  /// **'Restore reviewed data'**
  String get backupRestoreReviewed;

  /// No description provided for @backupClosingReview.
  ///
  /// In en, this message translates to:
  /// **'Closing backup review'**
  String get backupClosingReview;

  /// No description provided for @backupDiscardReview.
  ///
  /// In en, this message translates to:
  /// **'Discard backup review'**
  String get backupDiscardReview;

  /// No description provided for @backupCategoryVoice.
  ///
  /// In en, this message translates to:
  /// **'Reusable voice takes'**
  String get backupCategoryVoice;

  /// No description provided for @backupCategoryAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Affirmations and favorites'**
  String get backupCategoryAffirmations;

  /// No description provided for @backupCategoryLearned.
  ///
  /// In en, this message translates to:
  /// **'Learned progress'**
  String get backupCategoryLearned;

  /// No description provided for @backupCategorySessions.
  ///
  /// In en, this message translates to:
  /// **'Saved sessions and their audio'**
  String get backupCategorySessions;

  /// No description provided for @backupCategorySettings.
  ///
  /// In en, this message translates to:
  /// **'Appearance and Smart Play settings'**
  String get backupCategorySettings;

  /// No description provided for @backupExportSelectionHelp.
  ///
  /// In en, this message translates to:
  /// **'Only selected items go in this backup. Saved sessions include the recordings they use when available, even if reusable voice takes are unchecked.'**
  String get backupExportSelectionHelp;

  /// No description provided for @backupRestoreSelectionHelp.
  ///
  /// In en, this message translates to:
  /// **'We’ll check the backup first. Existing items are kept. Nothing is restored until you confirm.'**
  String get backupRestoreSelectionHelp;

  /// No description provided for @backupPrepareSelected.
  ///
  /// In en, this message translates to:
  /// **'Prepare selected backup'**
  String get backupPrepareSelected;

  /// No description provided for @backupChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose backup file'**
  String get backupChooseFile;

  /// No description provided for @backupInterruptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Interrupted backup restore'**
  String get backupInterruptedTitle;

  /// No description provided for @backupInterruptedHelp.
  ///
  /// In en, this message translates to:
  /// **'OCF could not safely finish recovering an interrupted restore, so it did not open your library.'**
  String get backupInterruptedHelp;

  /// No description provided for @backupInterruptedPreserve.
  ///
  /// In en, this message translates to:
  /// **'Do not uninstall OCF, clear app data, or delete the backup. If your app data is on a disconnected drive, reconnect it and reopen OCF. If this persists, keep the data folder and external backup as they are.'**
  String get backupInterruptedPreserve;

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

  /// No description provided for @storageBytes.
  ///
  /// In en, this message translates to:
  /// **'{size} B'**
  String storageBytes(String size);

  /// No description provided for @storageKib.
  ///
  /// In en, this message translates to:
  /// **'{size} KiB'**
  String storageKib(String size);

  /// No description provided for @storageMib.
  ///
  /// In en, this message translates to:
  /// **'{size} MiB'**
  String storageMib(String size);

  /// No description provided for @storageRemoveOfflineConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove offline recordings?'**
  String get storageRemoveOfflineConfirm;

  /// No description provided for @storageRemoveOfflineHelp.
  ///
  /// In en, this message translates to:
  /// **'Individually pinned recordings will be removed. Whole editions, exported copies, your own audio, sessions and settings will stay.'**
  String get storageRemoveOfflineHelp;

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

  /// No description provided for @storageFreedWithSkipped.
  ///
  /// In en, this message translates to:
  /// **'Freed {size}. {skipped} files could not be removed.'**
  String storageFreedWithSkipped(String size, int skipped);

  /// No description provided for @storageCopyDataConfirm.
  ///
  /// In en, this message translates to:
  /// **'Copy app data to another folder?'**
  String get storageCopyDataConfirm;

  /// No description provided for @storageCopyDataHelp.
  ///
  /// In en, this message translates to:
  /// **'OCF will use the new folder after you quit and reopen the app. Your existing data stays where it is as a backup. The copy needs room for all your app data, including offline recordings.'**
  String get storageCopyDataHelp;

  /// No description provided for @storageChooseParent.
  ///
  /// In en, this message translates to:
  /// **'Choose parent folder'**
  String get storageChooseParent;

  /// No description provided for @storageTitle.
  ///
  /// In en, this message translates to:
  /// **'Local storage'**
  String get storageTitle;

  /// No description provided for @storageTemporaryOfficial.
  ///
  /// In en, this message translates to:
  /// **'Temporary official audio'**
  String get storageTemporaryOfficial;

  /// No description provided for @storageTemporaryHelp.
  ///
  /// In en, this message translates to:
  /// **'Clears temporary plays and reusable Smart Play audio. Keeps the catalog list, offline downloads, your recordings, sessions and settings.'**
  String get storageTemporaryHelp;

  /// No description provided for @storagePausedFocus.
  ///
  /// In en, this message translates to:
  /// **'Paused audio downloads'**
  String get storagePausedFocus;

  /// No description provided for @storageDiscardPausedFocus.
  ///
  /// In en, this message translates to:
  /// **'Discard paused audio downloads'**
  String get storageDiscardPausedFocus;

  /// No description provided for @storageDiscardPausedFocusHelp.
  ///
  /// In en, this message translates to:
  /// **'Discards only unfinished individual recording, Focus bed, and Smart Play audio downloads. The next download starts over. Finished downloads and personal recordings are kept.'**
  String get storageDiscardPausedFocusHelp;

  /// No description provided for @storageClearTemporary.
  ///
  /// In en, this message translates to:
  /// **'Clear temporary audio'**
  String get storageClearTemporary;

  /// No description provided for @storageIndividuallyOffline.
  ///
  /// In en, this message translates to:
  /// **'Individually kept offline'**
  String get storageIndividuallyOffline;

  /// No description provided for @storageEditionHelp.
  ///
  /// In en, this message translates to:
  /// **'To remove or copy a whole edition, go to {tab} → {catalog} → {download}.'**
  String storageEditionHelp(String tab, String catalog, String download);

  /// No description provided for @storageOfflineHelp.
  ///
  /// In en, this message translates to:
  /// **'Official recordings you explicitly kept on this device.'**
  String get storageOfflineHelp;

  /// No description provided for @storageRemoveOffline.
  ///
  /// In en, this message translates to:
  /// **'Remove offline downloads'**
  String get storageRemoveOffline;

  /// No description provided for @storageRefreshSizes.
  ///
  /// In en, this message translates to:
  /// **'Refresh storage sizes'**
  String get storageRefreshSizes;

  /// No description provided for @storageExportFolder.
  ///
  /// In en, this message translates to:
  /// **'Session export folder'**
  String get storageExportFolder;

  /// No description provided for @storageExportUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This folder is unavailable. Save As will use another location.'**
  String get storageExportUnavailable;

  /// No description provided for @storageExportHelp.
  ///
  /// In en, this message translates to:
  /// **'The suggested folder for session ZIP and JSON exports. You can still choose a different folder when saving. Existing files and app data do not move.'**
  String get storageExportHelp;

  /// No description provided for @storageAppleExportHelp.
  ///
  /// In en, this message translates to:
  /// **'On Apple devices, choose the destination in the system Files or Save dialog for each export. Your existing files and private app data do not move.'**
  String get storageAppleExportHelp;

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

  /// No description provided for @storageDataFolder.
  ///
  /// In en, this message translates to:
  /// **'App data folder'**
  String get storageDataFolder;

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

  /// No description provided for @storageCancelFolderChange.
  ///
  /// In en, this message translates to:
  /// **'Cancel folder change'**
  String get storageCancelFolderChange;

  /// No description provided for @storageChooseDataFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose app data folder'**
  String get storageChooseDataFolder;

  /// No description provided for @storageAndroidPrivateHelp.
  ///
  /// In en, this message translates to:
  /// **'Android keeps the app’s recordings, settings and sessions in its private app storage. Export sessions you want to move elsewhere.'**
  String get storageAndroidPrivateHelp;

  /// No description provided for @storageCheckingSemantics.
  ///
  /// In en, this message translates to:
  /// **'Checking local storage'**
  String get storageCheckingSemantics;

  /// No description provided for @storageAndroidPicker.
  ///
  /// In en, this message translates to:
  /// **'Android file picker'**
  String get storageAndroidPicker;

  /// No description provided for @storageSystemPicker.
  ///
  /// In en, this message translates to:
  /// **'System file picker'**
  String get storageSystemPicker;

  /// No description provided for @storageStopPlaybackTransfer.
  ///
  /// In en, this message translates to:
  /// **'Stop playback and wait for any transfers to finish.'**
  String get storageStopPlaybackTransfer;

  /// No description provided for @storageStopPlaybackBeforeClear.
  ///
  /// In en, this message translates to:
  /// **'Stop playback before clearing audio.'**
  String get storageStopPlaybackBeforeClear;

  /// No description provided for @storagePlaybackStarted.
  ///
  /// In en, this message translates to:
  /// **'Playback started; cleanup stopped.'**
  String get storagePlaybackStarted;

  /// No description provided for @storageTargetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The selected folder is unavailable.'**
  String get storageTargetUnavailable;

  /// No description provided for @storageChooseOutsideCurrent.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder outside the current app data folder.'**
  String get storageChooseOutsideCurrent;

  /// No description provided for @storageCancelPendingTarget.
  ///
  /// In en, this message translates to:
  /// **'Cancel the pending change before choosing another folder.'**
  String get storageCancelPendingTarget;

  /// No description provided for @personalDraftTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Function script preview'**
  String get personalDraftTitle;

  /// No description provided for @personalDraftNotBundled.
  ///
  /// In en, this message translates to:
  /// **'No Personal Function script preview is bundled for this language.'**
  String get personalDraftNotBundled;

  /// No description provided for @personalDraftInvalid.
  ///
  /// In en, this message translates to:
  /// **'The local script preview could not be verified.'**
  String get personalDraftInvalid;

  /// No description provided for @personalDraftFunctionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This function has no script preview in the selected language.'**
  String get personalDraftFunctionUnavailable;

  /// No description provided for @personalDraftGated.
  ///
  /// In en, this message translates to:
  /// **'This script preview is unavailable. Referenced spoken cue {reference} has not cleared the Core source checks for this language.'**
  String personalDraftGated(String reference);

  /// No description provided for @personalDraftReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read local scripts or saved takes. No data was changed.'**
  String get personalDraftReadFailed;

  /// No description provided for @personalDraftReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Provisional text only. Recording and playback are not available in this preview.'**
  String get personalDraftReadOnly;

  /// No description provided for @personalDraftSavedTake.
  ///
  /// In en, this message translates to:
  /// **'{section} · Saved take'**
  String personalDraftSavedTake(String section);

  /// No description provided for @libraryAudioKind.
  ///
  /// In en, this message translates to:
  /// **'What kind of audio is this?'**
  String get libraryAudioKind;

  /// No description provided for @libraryRoleAmbience.
  ///
  /// In en, this message translates to:
  /// **'Ambience'**
  String get libraryRoleAmbience;

  /// No description provided for @libraryRoleNarration.
  ///
  /// In en, this message translates to:
  /// **'Narration'**
  String get libraryRoleNarration;

  /// No description provided for @libraryRoleAffirmation.
  ///
  /// In en, this message translates to:
  /// **'Affirmation'**
  String get libraryRoleAffirmation;

  /// No description provided for @libraryRoleSignalBed.
  ///
  /// In en, this message translates to:
  /// **'Signal bed'**
  String get libraryRoleSignalBed;

  /// No description provided for @libraryRoleComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete recording'**
  String get libraryRoleComplete;

  /// No description provided for @libraryImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import audio. Check the file and available storage, then try again.'**
  String get libraryImportFailed;

  /// No description provided for @libraryRenamed.
  ///
  /// In en, this message translates to:
  /// **'Recording renamed.'**
  String get libraryRenamed;

  /// No description provided for @libraryRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename this recording.'**
  String get libraryRenameFailed;

  /// No description provided for @libraryDeleteConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete this recording?'**
  String get libraryDeleteConfirmation;

  /// No description provided for @libraryDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be removed from this device’s OCF Library. Original files and exported copies won’t be changed.'**
  String libraryDeleteWarning(String title);

  /// No description provided for @libraryRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete recording'**
  String get libraryRemoveTitle;

  /// No description provided for @libraryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recording deleted.'**
  String get libraryDeleted;

  /// No description provided for @libraryRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove the recording. Reopen Library and try again.'**
  String get libraryRemoveFailed;

  /// No description provided for @libraryReferencedSessionStale.
  ///
  /// In en, this message translates to:
  /// **'This saved session is no longer editable.'**
  String get libraryReferencedSessionStale;

  /// No description provided for @libraryOpenSessionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the saved session.'**
  String get libraryOpenSessionFailed;

  /// No description provided for @libraryReadAudioFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this audio file.'**
  String get libraryReadAudioFailed;

  /// No description provided for @libraryOpenAudioFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this audio file.'**
  String get libraryOpenAudioFailed;

  /// No description provided for @libraryOpenAudioRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not open this audio file. Check the format and available space.'**
  String get libraryOpenAudioRetry;

  /// No description provided for @libraryStarterFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the starter sound.'**
  String get libraryStarterFailed;

  /// No description provided for @libraryExcerptBadge.
  ///
  /// In en, this message translates to:
  /// **'Excerpt'**
  String get libraryExcerptBadge;

  /// No description provided for @libraryRecordingOptions.
  ///
  /// In en, this message translates to:
  /// **'Options for {title}'**
  String libraryRecordingOptions(String title);

  /// No description provided for @libraryRenameMenu.
  ///
  /// In en, this message translates to:
  /// **'Rename…'**
  String get libraryRenameMenu;

  /// No description provided for @libraryTrimMenu.
  ///
  /// In en, this message translates to:
  /// **'Trim a copy…'**
  String get libraryTrimMenu;

  /// No description provided for @libraryDeleteMenu.
  ///
  /// In en, this message translates to:
  /// **'Delete recording…'**
  String get libraryDeleteMenu;

  /// No description provided for @libraryRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename recording'**
  String get libraryRenameTitle;

  /// No description provided for @libraryRecordingName.
  ///
  /// In en, this message translates to:
  /// **'Recording name'**
  String get libraryRecordingName;

  /// No description provided for @libraryRenameAction.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get libraryRenameAction;

  /// No description provided for @libraryAudioInUse.
  ///
  /// In en, this message translates to:
  /// **'Audio is still in use'**
  String get libraryAudioInUse;

  /// No description provided for @libraryAudioInUseHelp.
  ///
  /// In en, this message translates to:
  /// **'“{title}” was not deleted. Remove or replace it in the items below where editing is available.'**
  String libraryAudioInUseHelp(String title);

  /// No description provided for @libraryEditReference.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get libraryEditReference;

  /// No description provided for @libraryProtectedImport.
  ///
  /// In en, this message translates to:
  /// **'Protected imported session'**
  String get libraryProtectedImport;

  /// No description provided for @libraryNotEditableHere.
  ///
  /// In en, this message translates to:
  /// **'Cannot be edited here'**
  String get libraryNotEditableHere;

  /// No description provided for @libraryEditBlock.
  ///
  /// In en, this message translates to:
  /// **'Edit block'**
  String get libraryEditBlock;

  /// No description provided for @libraryDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get libraryDone;

  /// No description provided for @libraryTimelineReference.
  ///
  /// In en, this message translates to:
  /// **'Working timeline “{title}” · Block {number}: “{block}”'**
  String libraryTimelineReference(String title, int number, String block);

  /// No description provided for @libraryPresetReference.
  ///
  /// In en, this message translates to:
  /// **'Saved building block {number}: “{block}”'**
  String libraryPresetReference(int number, String block);

  /// No description provided for @libraryUseAcceptedTake.
  ///
  /// In en, this message translates to:
  /// **'an accepted template take'**
  String get libraryUseAcceptedTake;

  /// No description provided for @libraryUseSavedMix.
  ///
  /// In en, this message translates to:
  /// **'the saved mix'**
  String get libraryUseSavedMix;

  /// No description provided for @libraryUseOpenMix.
  ///
  /// In en, this message translates to:
  /// **'the open mix'**
  String get libraryUseOpenMix;

  /// No description provided for @libraryNameLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter a recording name up to 120 characters.'**
  String get libraryNameLimit;

  /// No description provided for @libraryImportedRenameGuard.
  ///
  /// In en, this message translates to:
  /// **'Audio inside an imported session cannot be renamed.'**
  String get libraryImportedRenameGuard;

  /// No description provided for @libraryRecordingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The selected recording is unavailable.'**
  String get libraryRecordingUnavailable;

  /// No description provided for @libraryRecordingMetadataMismatch.
  ///
  /// In en, this message translates to:
  /// **'The selected recording metadata does not match.'**
  String get libraryRecordingMetadataMismatch;

  /// No description provided for @libraryChooseAudioFormat.
  ///
  /// In en, this message translates to:
  /// **'Choose a WAV, FLAC, MP3 or M4A file (OGG on Android and Linux).'**
  String get libraryChooseAudioFormat;

  /// No description provided for @libraryUnsupportedEncoding.
  ///
  /// In en, this message translates to:
  /// **'This audio is corrupt or uses a codec not supported on this device. Try WAV, FLAC or MP3.'**
  String get libraryUnsupportedEncoding;

  /// No description provided for @libraryLocalCopyChanged.
  ///
  /// In en, this message translates to:
  /// **'The local copy has changed. It was not overwritten.'**
  String get libraryLocalCopyChanged;

  /// No description provided for @libraryAndroidPickerRetry.
  ///
  /// In en, this message translates to:
  /// **'The Android picker could not open the selected file. Choose it again.'**
  String get libraryAndroidPickerRetry;

  /// No description provided for @libraryTelevisionPickerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This TV has no system file picker. Use a saved Library item or downloaded OCF audio.'**
  String get libraryTelevisionPickerUnavailable;

  /// No description provided for @libraryProtectedAudioGuard.
  ///
  /// In en, this message translates to:
  /// **'This audio belongs to an imported session. Its files were not changed.'**
  String get libraryProtectedAudioGuard;

  /// No description provided for @libraryReopenBeforeDelete.
  ///
  /// In en, this message translates to:
  /// **'Reopen Library before trying again.'**
  String get libraryReopenBeforeDelete;

  /// No description provided for @libraryVerifyReferencesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not verify saved sessions or templates. The audio was not deleted.'**
  String get libraryVerifyReferencesFailed;

  /// No description provided for @diagTitle.
  ///
  /// In en, this message translates to:
  /// **'App diagnostics'**
  String get diagTitle;

  /// No description provided for @diagCleared.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics cleared.'**
  String get diagCleared;

  /// No description provided for @diagClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not clear saved diagnostics.'**
  String get diagClearFailed;

  /// No description provided for @diagReading.
  ///
  /// In en, this message translates to:
  /// **'Reading diagnostics'**
  String get diagReading;

  /// No description provided for @diagIntro.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics are off by default. If you turn them on, OCF keeps a small local log of app steps and failure codes. No titles, recordings, settings, file paths, or raw errors are included. Nothing is sent automatically. Turning diagnostics off stops collection and report review. You can clear saved events at any time.'**
  String get diagIntro;

  /// No description provided for @diagReview.
  ///
  /// In en, this message translates to:
  /// **'Review issue report'**
  String get diagReview;

  /// No description provided for @diagRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get diagRefresh;

  /// No description provided for @diagClear.
  ///
  /// In en, this message translates to:
  /// **'Clear diagnostics'**
  String get diagClear;

  /// No description provided for @diagDiskUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Saved diagnostics are unavailable. Some recent events may only be available until the app closes.'**
  String get diagDiskUnavailable;

  /// No description provided for @diagRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent app events'**
  String get diagRecent;

  /// No description provided for @diagEmpty.
  ///
  /// In en, this message translates to:
  /// **'No diagnostic events yet.'**
  String get diagEmpty;

  /// No description provided for @diagScreenshotFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not preview that screenshot. Choose a still PNG or JPEG under 8 MB.'**
  String get diagScreenshotFailed;

  /// No description provided for @diagActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete that action. You can select the report text below.'**
  String get diagActionFailed;

  /// No description provided for @diagShareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Android sharing is not available.'**
  String get diagShareUnavailable;

  /// No description provided for @diagShareCanceled.
  ///
  /// In en, this message translates to:
  /// **'Sharing canceled.'**
  String get diagShareCanceled;

  /// No description provided for @diagScreenshotEncodingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the screenshot. Remove it and retry, or attach it yourself.'**
  String get diagScreenshotEncodingFailed;

  /// No description provided for @diagShareOpened.
  ///
  /// In en, this message translates to:
  /// **'Android share sheet opened.'**
  String get diagShareOpened;

  /// No description provided for @diagShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the share sheet. Copy the report or attach the image yourself.'**
  String get diagShareFailed;

  /// No description provided for @diagCopied.
  ///
  /// In en, this message translates to:
  /// **'Reviewed report copied.'**
  String get diagCopied;

  /// No description provided for @diagEmailOpened.
  ///
  /// In en, this message translates to:
  /// **'Email draft opened. OCF did not send it.'**
  String get diagEmailOpened;

  /// No description provided for @diagEmailLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open an email draft. Copy the report and email {address}.'**
  String diagEmailLaunchFailed(String address);

  /// No description provided for @diagGithubOpened.
  ///
  /// In en, this message translates to:
  /// **'GitHub opened. Paste the report if you choose to post it.'**
  String get diagGithubOpened;

  /// No description provided for @diagGithubFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open GitHub. Copy the report and visit the OCF app Issues page.'**
  String get diagGithubFailed;

  /// No description provided for @diagPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing report'**
  String get diagPreparing;

  /// No description provided for @diagReviewInstructions.
  ///
  /// In en, this message translates to:
  /// **'Review the exact report below. Add what happened in your draft and leave out private details. Email opens a draft. GitHub issues are public: copy this report, then open GitHub and paste it only if you want to share it. OCF does not send or post anything.'**
  String get diagReviewInstructions;

  /// No description provided for @diagNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'What were you trying to do? (optional)'**
  String get diagNoteLabel;

  /// No description provided for @diagNoteHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave out personal information, passwords and private links.'**
  String get diagNoteHelp;

  /// No description provided for @diagIncludeModel.
  ///
  /// In en, this message translates to:
  /// **'Include device make/model'**
  String get diagIncludeModel;

  /// No description provided for @diagReadingModel.
  ///
  /// In en, this message translates to:
  /// **'Reading make/model…'**
  String get diagReadingModel;

  /// No description provided for @diagModelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Make/model is not available on this device.'**
  String get diagModelUnavailable;

  /// No description provided for @diagModelOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional. Off unless you include it.'**
  String get diagModelOptional;

  /// No description provided for @diagReportText.
  ///
  /// In en, this message translates to:
  /// **'Report text'**
  String get diagReportText;

  /// No description provided for @diagEmailRecipient.
  ///
  /// In en, this message translates to:
  /// **'Email to: {address}'**
  String diagEmailRecipient(String address);

  /// No description provided for @diagDraftSubject.
  ///
  /// In en, this message translates to:
  /// **'Email subject and GitHub title: {subject}'**
  String diagDraftSubject(String subject);

  /// No description provided for @diagGithubAddress.
  ///
  /// In en, this message translates to:
  /// **'GitHub: {address}'**
  String diagGithubAddress(String address);

  /// No description provided for @diagGithubDraft.
  ///
  /// In en, this message translates to:
  /// **'GitHub draft text: {body}'**
  String diagGithubDraft(String body);

  /// No description provided for @diagScreenshotHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional screenshot: check for personal details. Email and GitHub draft buttons do not attach images. If you want to add one there, attach it from your device after opening the draft.'**
  String get diagScreenshotHelp;

  /// No description provided for @diagChooseScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Preview a screenshot'**
  String get diagChooseScreenshot;

  /// No description provided for @diagReplaceScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Choose a different screenshot'**
  String get diagReplaceScreenshot;

  /// No description provided for @diagRemoveScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Remove screenshot'**
  String get diagRemoveScreenshot;

  /// No description provided for @diagNoScreenshot.
  ///
  /// In en, this message translates to:
  /// **'In-app screenshot preview is not available on this platform.'**
  String get diagNoScreenshot;

  /// No description provided for @diagScreenshotSemantics.
  ///
  /// In en, this message translates to:
  /// **'Selected screenshot, local review only'**
  String get diagScreenshotSemantics;

  /// No description provided for @diagShareInstructions.
  ///
  /// In en, this message translates to:
  /// **'Share on this device opens Android’s share sheet with the reviewed text and, if selected, the previewed image. You choose the receiving app. The receiving app may keep a copy.'**
  String get diagShareInstructions;

  /// No description provided for @diagShare.
  ///
  /// In en, this message translates to:
  /// **'Share on this device'**
  String get diagShare;

  /// No description provided for @diagCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get diagCopy;

  /// No description provided for @diagEmail.
  ///
  /// In en, this message translates to:
  /// **'Open email draft'**
  String get diagEmail;

  /// No description provided for @diagGithub.
  ///
  /// In en, this message translates to:
  /// **'Open GitHub draft'**
  String get diagGithub;

  /// No description provided for @diagFallback.
  ///
  /// In en, this message translates to:
  /// **'This screen could not finish loading. For details, open Settings → About OCF → App diagnostics.'**
  String get diagFallback;

  /// No description provided for @maintenanceDiagSubject.
  ///
  /// In en, this message translates to:
  /// **'OCF app issue'**
  String get maintenanceDiagSubject;

  /// No description provided for @maintenanceDiagGitHubBody.
  ///
  /// In en, this message translates to:
  /// **'Paste the report you reviewed in OCF here. Add your steps and check for private details before posting.'**
  String get maintenanceDiagGitHubBody;

  /// No description provided for @maintenanceDiagNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get maintenanceDiagNotRecorded;

  /// No description provided for @maintenanceDiagOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get maintenanceDiagOther;

  /// No description provided for @maintenanceDiagWhatHappened.
  ///
  /// In en, this message translates to:
  /// **'What happened:'**
  String get maintenanceDiagWhatHappened;

  /// No description provided for @maintenanceDiagWhatExpected.
  ///
  /// In en, this message translates to:
  /// **'What I expected:'**
  String get maintenanceDiagWhatExpected;

  /// No description provided for @maintenanceDiagSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps to reproduce:'**
  String get maintenanceDiagSteps;

  /// No description provided for @maintenanceDiagVersion.
  ///
  /// In en, this message translates to:
  /// **'OCF version: {version} (build {build})'**
  String maintenanceDiagVersion(String version, String build);

  /// No description provided for @maintenanceDiagOS.
  ///
  /// In en, this message translates to:
  /// **'OS: {platform} {release}'**
  String maintenanceDiagOS(String platform, String release);

  /// No description provided for @maintenanceDiagArch.
  ///
  /// In en, this message translates to:
  /// **'Architecture: {arch}'**
  String maintenanceDiagArch(String arch);

  /// No description provided for @maintenanceDiagRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent diagnostic events (newest first):'**
  String get maintenanceDiagRecent;

  /// No description provided for @maintenanceDiagNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No events recorded.'**
  String get maintenanceDiagNoEvents;

  /// No description provided for @maintenanceDiagNote.
  ///
  /// In en, this message translates to:
  /// **'What I was trying to do:\n{note}\n'**
  String maintenanceDiagNote(String note);

  /// No description provided for @maintenanceDiagDevice.
  ///
  /// In en, this message translates to:
  /// **'Device make/model: {device}'**
  String maintenanceDiagDevice(String device);

  /// No description provided for @recMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission was not granted. Playback is still available.'**
  String get recMicDenied;

  /// No description provided for @recStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording. Check the microphone and free space.'**
  String get recStartFailed;

  /// No description provided for @recFinishFailed.
  ///
  /// In en, this message translates to:
  /// **'Recording did not finish cleanly. Your draft was kept.'**
  String get recFinishFailed;

  /// No description provided for @recSpokenClip.
  ///
  /// In en, this message translates to:
  /// **'Spoken clip'**
  String get recSpokenClip;

  /// No description provided for @recAdjustedPreview.
  ///
  /// In en, this message translates to:
  /// **'Adjusted recording preview'**
  String get recAdjustedPreview;

  /// No description provided for @recPreview.
  ///
  /// In en, this message translates to:
  /// **'Recording preview'**
  String get recPreview;

  /// No description provided for @recDraftDidNotPlay.
  ///
  /// In en, this message translates to:
  /// **'This draft did not play successfully.'**
  String get recDraftDidNotPlay;

  /// No description provided for @recAdjustFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the adjusted copy. Your original is unchanged.'**
  String get recAdjustFailed;

  /// No description provided for @recPlayFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play this recording.'**
  String get recPlayFailed;

  /// No description provided for @recPauseFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not pause or resume this audition.'**
  String get recPauseFailed;

  /// No description provided for @recNameFirst.
  ///
  /// In en, this message translates to:
  /// **'Give this recording a name first.'**
  String get recNameFirst;

  /// No description provided for @recNoSignal.
  ///
  /// In en, this message translates to:
  /// **'No microphone signal was captured. Check microphone access and try again. Your previous take is unchanged.'**
  String get recNoSignal;

  /// No description provided for @recStoreBusy.
  ///
  /// In en, this message translates to:
  /// **'Saved data is in use. Try again when the current operation finishes.'**
  String get recStoreBusy;

  /// No description provided for @recSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this recording. Check the free space. The local draft was kept.'**
  String get recSaveFailed;

  /// No description provided for @recBeforeLeaving.
  ///
  /// In en, this message translates to:
  /// **'Stop, then save or discard your draft before leaving.'**
  String get recBeforeLeaving;

  /// No description provided for @recBackToSetup.
  ///
  /// In en, this message translates to:
  /// **'Back to function setup'**
  String get recBackToSetup;

  /// No description provided for @recAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Record affirmations'**
  String get recAffirmations;

  /// No description provided for @recPrivacyHelp.
  ///
  /// In en, this message translates to:
  /// **'Recordings stay on this device. Use headphones for auditioning.'**
  String get recPrivacyHelp;

  /// No description provided for @recStop.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get recStop;

  /// No description provided for @recRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get recRecord;

  /// No description provided for @recStopAudition.
  ///
  /// In en, this message translates to:
  /// **'Stop audition'**
  String get recStopAudition;

  /// No description provided for @recAudition.
  ///
  /// In en, this message translates to:
  /// **'Audition recording'**
  String get recAudition;

  /// No description provided for @recSave.
  ///
  /// In en, this message translates to:
  /// **'Save recording'**
  String get recSave;

  /// No description provided for @recAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept this take'**
  String get recAccept;

  /// No description provided for @recRecordingLive.
  ///
  /// In en, this message translates to:
  /// **'Recording microphone'**
  String get recRecordingLive;

  /// No description provided for @recClipName.
  ///
  /// In en, this message translates to:
  /// **'Clip name'**
  String get recClipName;

  /// No description provided for @recIsAffirmation.
  ///
  /// In en, this message translates to:
  /// **'This clip is an affirmation'**
  String get recIsAffirmation;

  /// No description provided for @recAffirmationNote.
  ///
  /// In en, this message translates to:
  /// **'Affirmation text or note (optional)'**
  String get recAffirmationNote;

  /// No description provided for @recResumeAudition.
  ///
  /// In en, this message translates to:
  /// **'Resume audition'**
  String get recResumeAudition;

  /// No description provided for @recPauseAudition.
  ///
  /// In en, this message translates to:
  /// **'Pause audition'**
  String get recPauseAudition;

  /// No description provided for @recProgress.
  ///
  /// In en, this message translates to:
  /// **'Recording audition progress'**
  String get recProgress;

  /// No description provided for @recStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get recStarting;

  /// No description provided for @recProgressOf.
  ///
  /// In en, this message translates to:
  /// **'{elapsed} of {duration}'**
  String recProgressOf(String elapsed, String duration);

  /// No description provided for @recStartingAudition.
  ///
  /// In en, this message translates to:
  /// **'Starting audition…'**
  String get recStartingAudition;

  /// No description provided for @recAuditionComplete.
  ///
  /// In en, this message translates to:
  /// **'Audition complete. You can accept this take.'**
  String get recAuditionComplete;

  /// No description provided for @recAuditionRequired.
  ///
  /// In en, this message translates to:
  /// **'Play the draft to the end to enable Accept this take.'**
  String get recAuditionRequired;

  /// No description provided for @recOptionalAdjustments.
  ///
  /// In en, this message translates to:
  /// **'Optional voice adjustments'**
  String get recOptionalAdjustments;

  /// No description provided for @recAuditionAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Audition adjusted audio'**
  String get recAuditionAdjusted;

  /// No description provided for @recOriginalAudio.
  ///
  /// In en, this message translates to:
  /// **'Original audio'**
  String get recOriginalAudio;

  /// No description provided for @recReduceRumble.
  ///
  /// In en, this message translates to:
  /// **'Reduce low rumble'**
  String get recReduceRumble;

  /// No description provided for @recReduceRumbleHelp.
  ///
  /// In en, this message translates to:
  /// **'Reduces low-frequency noise, not background voices.'**
  String get recReduceRumbleHelp;

  /// No description provided for @recLevelVolume.
  ///
  /// In en, this message translates to:
  /// **'Even out take volume'**
  String get recLevelVolume;

  /// No description provided for @recLevelVolumeHelp.
  ///
  /// In en, this message translates to:
  /// **'Adjusts the whole take without cutting pauses.'**
  String get recLevelVolumeHelp;

  /// No description provided for @recReadjustHelp.
  ///
  /// In en, this message translates to:
  /// **'Audition again after a change. If you accept adjusted audio, the original is also kept in Library.'**
  String get recReadjustHelp;

  /// No description provided for @recDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard this draft'**
  String get recDiscard;

  /// No description provided for @recReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read this aloud'**
  String get recReadAloud;

  /// No description provided for @recSmaller.
  ///
  /// In en, this message translates to:
  /// **'Smaller script text'**
  String get recSmaller;

  /// No description provided for @recLarger.
  ///
  /// In en, this message translates to:
  /// **'Larger script text'**
  String get recLarger;

  /// No description provided for @pfBackCreate.
  ///
  /// In en, this message translates to:
  /// **'Back to Create'**
  String get pfBackCreate;

  /// No description provided for @pfBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get pfBack;

  /// No description provided for @pfBackSetup.
  ///
  /// In en, this message translates to:
  /// **'Back to function setup'**
  String get pfBackSetup;

  /// No description provided for @pfTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Function'**
  String get pfTitle;

  /// No description provided for @pfCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom function'**
  String get pfCustom;

  /// No description provided for @pfLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load local prompts or recordings. Your saved materials were not changed.'**
  String get pfLoadFailed;

  /// No description provided for @pfRoleConflict.
  ///
  /// In en, this message translates to:
  /// **'That file is already in the library with a different role.'**
  String get pfRoleConflict;

  /// No description provided for @pfImportFailed.
  ///
  /// In en, this message translates to:
  /// **'This local audio could not be imported.'**
  String get pfImportFailed;

  /// No description provided for @pfChooseOptions.
  ///
  /// In en, this message translates to:
  /// **'Finish selecting the sound beds and confirm your ending and preparation choices.'**
  String get pfChooseOptions;

  /// No description provided for @pfChooseBeds.
  ///
  /// In en, this message translates to:
  /// **'Choose usable local sound beds for Focus 10 and 11.'**
  String get pfChooseBeds;

  /// No description provided for @pfChoosePremix.
  ///
  /// In en, this message translates to:
  /// **'Choose a premixed preparation recording.'**
  String get pfChoosePremix;

  /// No description provided for @pfTimingOverlap.
  ///
  /// In en, this message translates to:
  /// **'A spoken line crosses an editable block boundary.'**
  String get pfTimingOverlap;

  /// No description provided for @pfUnknownSection.
  ///
  /// In en, this message translates to:
  /// **'Unknown OCF session section.'**
  String get pfUnknownSection;

  /// No description provided for @pfRequiresOwnPrep.
  ///
  /// In en, this message translates to:
  /// **'Record the preparation for this function to keep its guided exercises in order.'**
  String get pfRequiresOwnPrep;

  /// No description provided for @pfNeedsSleep.
  ///
  /// In en, this message translates to:
  /// **'Leave asleep requires the sleep stage.'**
  String get pfNeedsSleep;

  /// No description provided for @pfPremixDoesNotFit.
  ///
  /// In en, this message translates to:
  /// **'The selected premixed preparation cannot fit.'**
  String get pfPremixDoesNotFit;

  /// No description provided for @pfTimingLinks.
  ///
  /// In en, this message translates to:
  /// **'The Personal Function plan has broken timing links.'**
  String get pfTimingLinks;

  /// No description provided for @pfMissingTake.
  ///
  /// In en, this message translates to:
  /// **'A required spoken take is missing.'**
  String get pfMissingTake;

  /// No description provided for @pfTakesOverlap.
  ///
  /// In en, this message translates to:
  /// **'The recorded takes overlap or exceed the timeline limit.'**
  String get pfTakesOverlap;

  /// No description provided for @pfInvalidName.
  ///
  /// In en, this message translates to:
  /// **'Use a name between 1 and 120 characters.'**
  String get pfInvalidName;

  /// No description provided for @pfInvalidAudio.
  ///
  /// In en, this message translates to:
  /// **'Select an audio file from the library.'**
  String get pfInvalidAudio;

  /// No description provided for @pfInvalidTime.
  ///
  /// In en, this message translates to:
  /// **'Set a time between zero and 24 hours.'**
  String get pfInvalidTime;

  /// No description provided for @pfInvalidLevels.
  ///
  /// In en, this message translates to:
  /// **'Set audio levels between zero and 100%.'**
  String get pfInvalidLevels;

  /// No description provided for @pfInvalidBlock.
  ///
  /// In en, this message translates to:
  /// **'Choose a bed and duration, or add voice to fit.'**
  String get pfInvalidBlock;

  /// No description provided for @pfVoicePastEnd.
  ///
  /// In en, this message translates to:
  /// **'A voice clip runs past the end of “{title}”.'**
  String pfVoicePastEnd(String title);

  /// No description provided for @pfAssembleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not assemble this session.'**
  String get pfAssembleFailed;

  /// No description provided for @pfRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get pfRetry;

  /// No description provided for @pfAcceptedTake.
  ///
  /// In en, this message translates to:
  /// **'Accepted take ready'**
  String get pfAcceptedTake;

  /// No description provided for @pfNeedsTake.
  ///
  /// In en, this message translates to:
  /// **'Needs a take'**
  String get pfNeedsTake;

  /// No description provided for @pfSetupHelp.
  ///
  /// In en, this message translates to:
  /// **'Record the shared speech once. Each function keeps its own opener, body and closer. Everything stays on this device.'**
  String get pfSetupHelp;

  /// No description provided for @pfSeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Custom based on {title}. Use your own recordings and sound beds. This does not change the official recording.'**
  String pfSeedHelp(String title);

  /// No description provided for @pfTemplate.
  ///
  /// In en, this message translates to:
  /// **'Function template'**
  String get pfTemplate;

  /// No description provided for @pfSessionName.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get pfSessionName;

  /// No description provided for @pfFocusBed.
  ///
  /// In en, this message translates to:
  /// **'Focus {level} bed'**
  String pfFocusBed(int level);

  /// No description provided for @pfImportFocus.
  ///
  /// In en, this message translates to:
  /// **'Import Focus {level} bed'**
  String pfImportFocus(int level);

  /// No description provided for @pfEnding.
  ///
  /// In en, this message translates to:
  /// **'Ending'**
  String get pfEnding;

  /// No description provided for @pfSleepWake.
  ///
  /// In en, this message translates to:
  /// **'Sleep reinforcement, then waking return'**
  String get pfSleepWake;

  /// No description provided for @pfWakeOnly.
  ///
  /// In en, this message translates to:
  /// **'Waking return without sleep'**
  String get pfWakeOnly;

  /// No description provided for @pfLeaveAsleep.
  ///
  /// In en, this message translates to:
  /// **'Leave asleep'**
  String get pfLeaveAsleep;

  /// No description provided for @pfSleepConfirm.
  ///
  /// In en, this message translates to:
  /// **'I checked that the function closer is suitable for sleep'**
  String get pfSleepConfirm;

  /// No description provided for @pfSleepHelp.
  ///
  /// In en, this message translates to:
  /// **'The closer still plays, but the waking return and C1 signal do not.'**
  String get pfSleepHelp;

  /// No description provided for @pfPremix.
  ///
  /// In en, this message translates to:
  /// **'Use a premixed preparation instead'**
  String get pfPremix;

  /// No description provided for @pfPremixHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose only a preparation excerpt that ends in Focus 10. Do not use a full session with a waking return. This replaces settling through the Focus 10 count, not the other shared narration.'**
  String get pfPremixHelp;

  /// No description provided for @pfPrepExcerpt.
  ///
  /// In en, this message translates to:
  /// **'Preparation excerpt'**
  String get pfPrepExcerpt;

  /// No description provided for @pfImportPrep.
  ///
  /// In en, this message translates to:
  /// **'Import Preparation excerpt'**
  String get pfImportPrep;

  /// No description provided for @pfPremixConfirm.
  ///
  /// In en, this message translates to:
  /// **'The excerpt ends in Focus 10 without a waking return'**
  String get pfPremixConfirm;

  /// No description provided for @pfUsePrompts.
  ///
  /// In en, this message translates to:
  /// **'Use recorded preparation prompts'**
  String get pfUsePrompts;

  /// No description provided for @pfReadyCount.
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total} required takes ready'**
  String pfReadyCount(int ready, int total);

  /// No description provided for @pfPracticeCount.
  ///
  /// In en, this message translates to:
  /// **'Function-specific guided practice ({ready}/{total})'**
  String pfPracticeCount(int ready, int total);

  /// No description provided for @pfSharedCount.
  ///
  /// In en, this message translates to:
  /// **'Reusable shared speech ({ready}/{total})'**
  String pfSharedCount(int ready, int total);

  /// No description provided for @pfReview.
  ///
  /// In en, this message translates to:
  /// **'Review in timeline'**
  String get pfReview;

  /// No description provided for @pfChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a function'**
  String get pfChoose;

  /// No description provided for @pfSearch.
  ///
  /// In en, this message translates to:
  /// **'Search functions'**
  String get pfSearch;

  /// No description provided for @pfNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching functions'**
  String get pfNoMatch;

  /// No description provided for @pfWordingHelp.
  ///
  /// In en, this message translates to:
  /// **'Edit the wording before recording. Changes match only recordings accepted for these exact words.'**
  String get pfWordingHelp;

  /// No description provided for @pfWords.
  ///
  /// In en, this message translates to:
  /// **'Words to read'**
  String get pfWords;

  /// No description provided for @pfRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore OCF wording'**
  String get pfRestore;

  /// No description provided for @pfAcceptedWords.
  ///
  /// In en, this message translates to:
  /// **'Load previously accepted wording: {title}'**
  String pfAcceptedWords(String title);

  /// No description provided for @pfUseWords.
  ///
  /// In en, this message translates to:
  /// **'Use this wording'**
  String get pfUseWords;

  /// No description provided for @pfOpenRecorder.
  ///
  /// In en, this message translates to:
  /// **'Open recorder'**
  String get pfOpenRecorder;

  /// No description provided for @pfOpener.
  ///
  /// In en, this message translates to:
  /// **'Function opener'**
  String get pfOpener;

  /// No description provided for @pfBody.
  ///
  /// In en, this message translates to:
  /// **'Function body'**
  String get pfBody;

  /// No description provided for @pfCloser.
  ///
  /// In en, this message translates to:
  /// **'Function closer'**
  String get pfCloser;

  /// No description provided for @pfLabelBodyComfort.
  ///
  /// In en, this message translates to:
  /// **'Body comfort'**
  String get pfLabelBodyComfort;

  /// No description provided for @pfLabelFocus10Approach.
  ///
  /// In en, this message translates to:
  /// **'Focus10 approach'**
  String get pfLabelFocus10Approach;

  /// No description provided for @pfLabelFocus10Ready.
  ///
  /// In en, this message translates to:
  /// **'Focus10 ready'**
  String get pfLabelFocus10Ready;

  /// No description provided for @pfLabelFocus10ReturnReady.
  ///
  /// In en, this message translates to:
  /// **'Focus10 return ready'**
  String get pfLabelFocus10ReturnReady;

  /// No description provided for @pfLabelFocus11Close.
  ///
  /// In en, this message translates to:
  /// **'Focus11 close'**
  String get pfLabelFocus11Close;

  /// No description provided for @pfLabelFocus11ClosePrepare.
  ///
  /// In en, this message translates to:
  /// **'Focus11 close prepare'**
  String get pfLabelFocus11ClosePrepare;

  /// No description provided for @pfLabelFocus11Closed.
  ///
  /// In en, this message translates to:
  /// **'Focus11 closed'**
  String get pfLabelFocus11Closed;

  /// No description provided for @pfLabelFocus11Open.
  ///
  /// In en, this message translates to:
  /// **'Focus11 open'**
  String get pfLabelFocus11Open;

  /// No description provided for @pfLabelFocus11OpenPrepare.
  ///
  /// In en, this message translates to:
  /// **'Focus11 open prepare'**
  String get pfLabelFocus11OpenPrepare;

  /// No description provided for @pfLabelFocus11Ready.
  ///
  /// In en, this message translates to:
  /// **'Focus11 ready'**
  String get pfLabelFocus11Ready;

  /// No description provided for @pfLabelFocus20CloseReady.
  ///
  /// In en, this message translates to:
  /// **'Focus20 close ready'**
  String get pfLabelFocus20CloseReady;

  /// No description provided for @pfLabelFocus20Enter.
  ///
  /// In en, this message translates to:
  /// **'Focus20 enter'**
  String get pfLabelFocus20Enter;

  /// No description provided for @pfLabelRelaxationShortOne.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short one'**
  String get pfLabelRelaxationShortOne;

  /// No description provided for @pfLabelRelaxationShortTwo.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short two'**
  String get pfLabelRelaxationShortTwo;

  /// No description provided for @pfLabelRelaxationShortThree.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short three'**
  String get pfLabelRelaxationShortThree;

  /// No description provided for @pfLabelRelaxationShortFour.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short four'**
  String get pfLabelRelaxationShortFour;

  /// No description provided for @pfLabelRelaxationShortFive.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short five'**
  String get pfLabelRelaxationShortFive;

  /// No description provided for @pfLabelRelaxationShortSix.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short six'**
  String get pfLabelRelaxationShortSix;

  /// No description provided for @pfLabelRelaxationShortSeven.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short seven'**
  String get pfLabelRelaxationShortSeven;

  /// No description provided for @pfLabelRelaxationShortEight.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short eight'**
  String get pfLabelRelaxationShortEight;

  /// No description provided for @pfLabelRelaxationShortNine.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short nine'**
  String get pfLabelRelaxationShortNine;

  /// No description provided for @pfLabelRelaxationShortTen.
  ///
  /// In en, this message translates to:
  /// **'Relaxation short ten'**
  String get pfLabelRelaxationShortTen;

  /// No description provided for @pfLabelResonantTuningV3Begin.
  ///
  /// In en, this message translates to:
  /// **'Resonant tuning v3 begin'**
  String get pfLabelResonantTuningV3Begin;

  /// No description provided for @pfLabelResonantTuningV3Complete.
  ///
  /// In en, this message translates to:
  /// **'Resonant tuning v3 complete'**
  String get pfLabelResonantTuningV3Complete;

  /// No description provided for @pfLabelSettlingAbdomenLowerBack.
  ///
  /// In en, this message translates to:
  /// **'Settling abdomen lower back'**
  String get pfLabelSettlingAbdomenLowerBack;

  /// No description provided for @pfLabelSettlingBegin.
  ///
  /// In en, this message translates to:
  /// **'Settling begin'**
  String get pfLabelSettlingBegin;

  /// No description provided for @pfLabelSettlingChestBreathing.
  ///
  /// In en, this message translates to:
  /// **'Settling chest breathing'**
  String get pfLabelSettlingChestBreathing;

  /// No description provided for @pfLabelSettlingFace.
  ///
  /// In en, this message translates to:
  /// **'Settling face'**
  String get pfLabelSettlingFace;

  /// No description provided for @pfLabelSettlingHands.
  ///
  /// In en, this message translates to:
  /// **'Settling hands'**
  String get pfLabelSettlingHands;

  /// No description provided for @pfLabelSettlingHipsThighs.
  ///
  /// In en, this message translates to:
  /// **'Settling hips thighs'**
  String get pfLabelSettlingHipsThighs;

  /// No description provided for @pfLabelSettlingJawNeck.
  ///
  /// In en, this message translates to:
  /// **'Settling jaw neck'**
  String get pfLabelSettlingJawNeck;

  /// No description provided for @pfLabelSettlingLowerLegsFeet.
  ///
  /// In en, this message translates to:
  /// **'Settling lower legs feet'**
  String get pfLabelSettlingLowerLegsFeet;

  /// No description provided for @pfLabelSettlingShoulders.
  ///
  /// In en, this message translates to:
  /// **'Settling shoulders'**
  String get pfLabelSettlingShoulders;

  /// No description provided for @pfLabelSettlingSupport.
  ///
  /// In en, this message translates to:
  /// **'Settling support'**
  String get pfLabelSettlingSupport;

  /// No description provided for @pfLabelSettlingWholeBodyAwareness.
  ///
  /// In en, this message translates to:
  /// **'Settling whole body awareness'**
  String get pfLabelSettlingWholeBodyAwareness;

  /// No description provided for @pfLabelTransmutationBoxBegin.
  ///
  /// In en, this message translates to:
  /// **'Transmutation box begin'**
  String get pfLabelTransmutationBoxBegin;

  /// No description provided for @pfLabelTransmutationBoxComplete.
  ///
  /// In en, this message translates to:
  /// **'Transmutation box complete'**
  String get pfLabelTransmutationBoxComplete;

  /// No description provided for @pfLabelTransmutationBoxPlace.
  ///
  /// In en, this message translates to:
  /// **'Transmutation box place'**
  String get pfLabelTransmutationBoxPlace;

  /// No description provided for @pfLabelWakingBegin.
  ///
  /// In en, this message translates to:
  /// **'Waking begin'**
  String get pfLabelWakingBegin;

  /// No description provided for @pfLabelAccessClosePrepare.
  ///
  /// In en, this message translates to:
  /// **'Access close prepare'**
  String get pfLabelAccessClosePrepare;

  /// No description provided for @pfLabelGuidedContinuation.
  ///
  /// In en, this message translates to:
  /// **'Guided continuation'**
  String get pfLabelGuidedContinuation;

  /// No description provided for @pfLabelGuidedFirst.
  ///
  /// In en, this message translates to:
  /// **'Guided first'**
  String get pfLabelGuidedFirst;

  /// No description provided for @pfLabelGuidedHealingStart.
  ///
  /// In en, this message translates to:
  /// **'Guided healing start'**
  String get pfLabelGuidedHealingStart;

  /// No description provided for @pfLabelGuidedHealing2.
  ///
  /// In en, this message translates to:
  /// **'Guided healing 2'**
  String get pfLabelGuidedHealing2;

  /// No description provided for @pfLabelGuidedHealing3.
  ///
  /// In en, this message translates to:
  /// **'Guided healing 3'**
  String get pfLabelGuidedHealing3;

  /// No description provided for @pfLabelGuidedHealing4.
  ///
  /// In en, this message translates to:
  /// **'Guided healing 4'**
  String get pfLabelGuidedHealing4;

  /// No description provided for @pfLabelGuidedHealing5.
  ///
  /// In en, this message translates to:
  /// **'Guided healing 5'**
  String get pfLabelGuidedHealing5;

  /// No description provided for @pfLabelGuidedHealing6.
  ///
  /// In en, this message translates to:
  /// **'Guided healing 6'**
  String get pfLabelGuidedHealing6;

  /// No description provided for @pfLabelGuidedProtectionStart.
  ///
  /// In en, this message translates to:
  /// **'Guided protection start'**
  String get pfLabelGuidedProtectionStart;

  /// No description provided for @pfLabelGuidedProtection2.
  ///
  /// In en, this message translates to:
  /// **'Guided protection 2'**
  String get pfLabelGuidedProtection2;

  /// No description provided for @pfLabelGuidedProtection3.
  ///
  /// In en, this message translates to:
  /// **'Guided protection 3'**
  String get pfLabelGuidedProtection3;

  /// No description provided for @pfLabelGuidedProtection4.
  ///
  /// In en, this message translates to:
  /// **'Guided protection 4'**
  String get pfLabelGuidedProtection4;

  /// No description provided for @pfLabelGuidedSecond.
  ///
  /// In en, this message translates to:
  /// **'Guided second'**
  String get pfLabelGuidedSecond;

  /// No description provided for @pfLabelGuidedWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Guided withdrawal'**
  String get pfLabelGuidedWithdrawal;

  /// No description provided for @pfLabelWakingAlert.
  ///
  /// In en, this message translates to:
  /// **'Waking alert'**
  String get pfLabelWakingAlert;

  /// No description provided for @pfLabelWakingCountToOne.
  ///
  /// In en, this message translates to:
  /// **'Waking count to one'**
  String get pfLabelWakingCountToOne;

  /// No description provided for @pfLabelWakingDescent.
  ///
  /// In en, this message translates to:
  /// **'Waking descent'**
  String get pfLabelWakingDescent;

  /// No description provided for @pfLabelWakingTen.
  ///
  /// In en, this message translates to:
  /// **'Waking ten'**
  String get pfLabelWakingTen;

  /// No description provided for @ofbedChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose an official Focus bed'**
  String get ofbedChoose;

  /// No description provided for @ofbedChooseLevel.
  ///
  /// In en, this message translates to:
  /// **'Choose the official Focus {level} bed'**
  String ofbedChooseLevel(int level);

  /// No description provided for @ofbedTitle.
  ///
  /// In en, this message translates to:
  /// **'Official Focus beds'**
  String get ofbedTitle;

  /// No description provided for @ofbedHelp.
  ///
  /// In en, this message translates to:
  /// **'Narration-free stereo backgrounds. A bed can loop for longer sessions. Your download is saved in Library and works offline. You can also import your own audio.'**
  String get ofbedHelp;

  /// No description provided for @ofbedGone.
  ///
  /// In en, this message translates to:
  /// **'This bed is no longer in Library. Reopen the picker to download it again.'**
  String get ofbedGone;

  /// No description provided for @ofbedSavedRead.
  ///
  /// In en, this message translates to:
  /// **'Could not read the saved Focus bed from Library.'**
  String get ofbedSavedRead;

  /// No description provided for @ofbedCanceled.
  ///
  /// In en, this message translates to:
  /// **'Download canceled. You can retry.'**
  String get ofbedCanceled;

  /// No description provided for @ofbedDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download the Focus bed. Check your connection and free space, then retry.'**
  String get ofbedDownloadFailed;

  /// No description provided for @ofbedDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading Focus bed'**
  String get ofbedDownloading;

  /// No description provided for @ofbedVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying and saving…'**
  String get ofbedVerifying;

  /// No description provided for @ofbedCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get ofbedCancel;

  /// No description provided for @ofbedListError.
  ///
  /// In en, this message translates to:
  /// **'Could not check Library for downloaded Focus beds.'**
  String get ofbedListError;

  /// No description provided for @ofbedChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking Library for saved Focus beds'**
  String get ofbedChecking;

  /// No description provided for @ofbedSaved.
  ///
  /// In en, this message translates to:
  /// **'{duration} min · Saved in Library · works offline'**
  String ofbedSaved(int duration);

  /// No description provided for @ofbedSize.
  ///
  /// In en, this message translates to:
  /// **'{duration} min · {size} MB'**
  String ofbedSize(int duration, String size);

  /// No description provided for @ofbedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable as a bed'**
  String get ofbedUnavailable;

  /// No description provided for @ofbedUseSaved.
  ///
  /// In en, this message translates to:
  /// **'Use saved bed'**
  String get ofbedUseSaved;

  /// No description provided for @ofbedDownload.
  ///
  /// In en, this message translates to:
  /// **'Download bed'**
  String get ofbedDownload;

  /// No description provided for @ofbedConflictNarration.
  ///
  /// In en, this message translates to:
  /// **'This Library recording is marked Narration and can’t be used as a Focus bed.'**
  String get ofbedConflictNarration;

  /// No description provided for @ofbedConflictAffirmation.
  ///
  /// In en, this message translates to:
  /// **'This Library recording is marked Affirmation and can’t be used as a Focus bed.'**
  String get ofbedConflictAffirmation;

  /// No description provided for @ofbedConflictComplete.
  ///
  /// In en, this message translates to:
  /// **'This Library recording is marked Complete recording and can’t be used as a Focus bed.'**
  String get ofbedConflictComplete;

  /// No description provided for @ofbedConflictOther.
  ///
  /// In en, this message translates to:
  /// **'This Library recording can’t be used as a Focus bed.'**
  String get ofbedConflictOther;

  /// No description provided for @ofbedChanged.
  ///
  /// In en, this message translates to:
  /// **'The Library copy changed. Remove it from Library before downloading again.'**
  String get ofbedChanged;

  /// No description provided for @ofbedBadDuration.
  ///
  /// In en, this message translates to:
  /// **'This device could not verify the Focus bed duration.'**
  String get ofbedBadDuration;

  /// No description provided for @ofbedWrongInstall.
  ///
  /// In en, this message translates to:
  /// **'The installed bed does not match the official entry.'**
  String get ofbedWrongInstall;

  /// No description provided for @ofbedBadPin.
  ///
  /// In en, this message translates to:
  /// **'Invalid pinned OCF asset.'**
  String get ofbedBadPin;

  /// No description provided for @ofbedBadSize.
  ///
  /// In en, this message translates to:
  /// **'The audio size did not match the release.'**
  String get ofbedBadSize;

  /// No description provided for @ofbedExceededSize.
  ///
  /// In en, this message translates to:
  /// **'The audio exceeded the release size.'**
  String get ofbedExceededSize;

  /// No description provided for @ofbedBadDigest.
  ///
  /// In en, this message translates to:
  /// **'The download checksum did not match. Nothing was installed.'**
  String get ofbedBadDigest;

  /// No description provided for @segName.
  ///
  /// In en, this message translates to:
  /// **'Building block'**
  String get segName;

  /// No description provided for @segDefaultBlockName.
  ///
  /// In en, this message translates to:
  /// **'Block {number}'**
  String segDefaultBlockName(int number);

  /// No description provided for @segBlockName.
  ///
  /// In en, this message translates to:
  /// **'Block name'**
  String get segBlockName;

  /// No description provided for @segBed.
  ///
  /// In en, this message translates to:
  /// **'Sound bed'**
  String get segBed;

  /// No description provided for @segNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get segNone;

  /// No description provided for @segMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing audio'**
  String get segMissing;

  /// No description provided for @segBedStart.
  ///
  /// In en, this message translates to:
  /// **'Start within bed (seconds or mm:ss)'**
  String get segBedStart;

  /// No description provided for @segCompactTime.
  ///
  /// In en, this message translates to:
  /// **'Time is relative to the included compact audio.'**
  String get segCompactTime;

  /// No description provided for @segBedExample.
  ///
  /// In en, this message translates to:
  /// **'For example, 5:00 skips the first five minutes.'**
  String get segBedExample;

  /// No description provided for @segLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop the bed if it ends early'**
  String get segLoop;

  /// No description provided for @segLoopHelp.
  ///
  /// In en, this message translates to:
  /// **'The start offset applies only on entry. Loops restart at the beginning of the source.'**
  String get segLoopHelp;

  /// No description provided for @segBedVolume.
  ///
  /// In en, this message translates to:
  /// **'Bed volume'**
  String get segBedVolume;

  /// No description provided for @segFocusLevel.
  ///
  /// In en, this message translates to:
  /// **'Focus level (optional)'**
  String get segFocusLevel;

  /// No description provided for @segUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get segUnspecified;

  /// No description provided for @segFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus {number}'**
  String segFocus(int number);

  /// No description provided for @segSleepFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus 20 (sleep)'**
  String get segSleepFocus;

  /// No description provided for @segSweep.
  ///
  /// In en, this message translates to:
  /// **'Stereo sweep into next block'**
  String get segSweep;

  /// No description provided for @segSweepHelp.
  ///
  /// In en, this message translates to:
  /// **'Between two different Focus levels: 10, 11, 12, 15, or 21. The sweep starts 30 seconds before the join and fades out over the first 4 seconds of the next block. This is separate from the fade between beds.'**
  String get segSweepHelp;

  /// No description provided for @segExit.
  ///
  /// In en, this message translates to:
  /// **'Exit signal'**
  String get segExit;

  /// No description provided for @segExitHelp.
  ///
  /// In en, this message translates to:
  /// **'Play the waking C1 tone near the end of this block. The next block still plays.'**
  String get segExitHelp;

  /// No description provided for @segExitDuration.
  ///
  /// In en, this message translates to:
  /// **'Exit signal duration (seconds or mm:ss)'**
  String get segExitDuration;

  /// No description provided for @segExitExample.
  ///
  /// In en, this message translates to:
  /// **'For example, 30 or 1:00.'**
  String get segExitExample;

  /// No description provided for @segVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice clip {number}'**
  String segVoice(int number);

  /// No description provided for @segVoiceStart.
  ///
  /// In en, this message translates to:
  /// **'Voice starts at (seconds or mm:ss)'**
  String get segVoiceStart;

  /// No description provided for @segVoiceVolume.
  ///
  /// In en, this message translates to:
  /// **'Voice clip {number} volume'**
  String segVoiceVolume(int number);

  /// No description provided for @segRemoveVoice.
  ///
  /// In en, this message translates to:
  /// **'Remove voice clip {number}'**
  String segRemoveVoice(int number);

  /// No description provided for @segAddVoice.
  ///
  /// In en, this message translates to:
  /// **'Add voice clip'**
  String get segAddVoice;

  /// No description provided for @segFit.
  ///
  /// In en, this message translates to:
  /// **'Fit duration to voice'**
  String get segFit;

  /// No description provided for @segFitHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the last voice ending plus your chosen tail.'**
  String get segFitHelp;

  /// No description provided for @segTail.
  ///
  /// In en, this message translates to:
  /// **'Tail after last voice (seconds or mm:ss)'**
  String get segTail;

  /// No description provided for @segLength.
  ///
  /// In en, this message translates to:
  /// **'Block length (seconds or mm:ss)'**
  String get segLength;

  /// No description provided for @segKeepOrder.
  ///
  /// In en, this message translates to:
  /// **'Keep block and add to play order'**
  String get segKeepOrder;

  /// No description provided for @segKeepOnly.
  ///
  /// In en, this message translates to:
  /// **'Keep in building blocks only'**
  String get segKeepOnly;

  /// No description provided for @segSave.
  ///
  /// In en, this message translates to:
  /// **'Save block'**
  String get segSave;

  /// No description provided for @segPercent.
  ///
  /// In en, this message translates to:
  /// **'{label}: {number}%'**
  String segPercent(String label, int number);

  /// No description provided for @segNeedVoice.
  ///
  /// In en, this message translates to:
  /// **'Pick an audio file for each voice clip.'**
  String get segNeedVoice;

  /// No description provided for @segTimeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use seconds or minutes:seconds, for example 5:00.'**
  String get segTimeInvalid;

  /// No description provided for @segItemsInvalid.
  ///
  /// In en, this message translates to:
  /// **'This timeline has too many items or is invalid.'**
  String get segItemsInvalid;

  /// No description provided for @segSweepInvalid.
  ///
  /// In en, this message translates to:
  /// **'Choose Focus 10, 11, 12, 15, or 21 for this block’s stereo sweep.'**
  String get segSweepInvalid;

  /// No description provided for @segSweepNextInvalid.
  ///
  /// In en, this message translates to:
  /// **'For the stereo sweep after “{block}”, choose a different Focus level for the next block: 10, 11, 12, 15, or 21.'**
  String segSweepNextInvalid(String block);

  /// No description provided for @segSweepOrExit.
  ///
  /// In en, this message translates to:
  /// **'Choose either an exit signal or a stereo sweep at this block’s end.'**
  String get segSweepOrExit;

  /// No description provided for @segMissingBed.
  ///
  /// In en, this message translates to:
  /// **'Restore the missing bed for “{title}”.'**
  String segMissingBed(String title);

  /// No description provided for @segBadBedRange.
  ///
  /// In en, this message translates to:
  /// **'The bed start or range is unavailable in “{title}”.'**
  String segBadBedRange(String title);

  /// No description provided for @segMissingVoice.
  ///
  /// In en, this message translates to:
  /// **'Restore the missing voice clip for “{title}”.'**
  String segMissingVoice(String title);

  /// No description provided for @segCompactShort.
  ///
  /// In en, this message translates to:
  /// **'“{title}” needs more audio than this compact copy includes. Choose the full bed or shorten the block.'**
  String segCompactShort(String title);

  /// No description provided for @segSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this block.'**
  String get segSaveFailed;

  /// No description provided for @clipCouldNotPlay.
  ///
  /// In en, this message translates to:
  /// **'Could not play from this point.'**
  String get clipCouldNotPlay;

  /// No description provided for @clipInvalidRange.
  ///
  /// In en, this message translates to:
  /// **'Choose a start and end within the original audio. End must be after start.'**
  String get clipInvalidRange;

  /// No description provided for @clipNameLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter a name up to 120 characters.'**
  String get clipNameLimit;

  /// No description provided for @clipSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving excerpt…'**
  String get clipSaving;

  /// No description provided for @clipExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting excerpt…'**
  String get clipExporting;

  /// No description provided for @clipWav.
  ///
  /// In en, this message translates to:
  /// **'WAV audio'**
  String get clipWav;

  /// No description provided for @clipCanceled.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled.'**
  String get clipCanceled;

  /// No description provided for @clipFileExists.
  ///
  /// In en, this message translates to:
  /// **'A file already has that name. Choose a new name.'**
  String get clipFileExists;

  /// No description provided for @clipSaved.
  ///
  /// In en, this message translates to:
  /// **'WAV excerpt saved.'**
  String get clipSaved;

  /// No description provided for @clipSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the excerpt.'**
  String get clipSaveFailed;

  /// No description provided for @clipPrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare this excerpt. Check available storage.'**
  String get clipPrepareFailed;

  /// No description provided for @clipPosition.
  ///
  /// In en, this message translates to:
  /// **'Playback position: {time} s'**
  String clipPosition(String time);

  /// No description provided for @clipPlot.
  ///
  /// In en, this message translates to:
  /// **'Audio plot'**
  String get clipPlot;

  /// No description provided for @clipPlotHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the range slider or Precise times to adjust the cut.'**
  String get clipPlotHelp;

  /// No description provided for @clipViewRange.
  ///
  /// In en, this message translates to:
  /// **'{start}–{end} s · {view}'**
  String clipViewRange(String start, String end, String view);

  /// No description provided for @clipUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio view unavailable'**
  String get clipUnavailable;

  /// No description provided for @clipReading.
  ///
  /// In en, this message translates to:
  /// **'Reading audio view…'**
  String get clipReading;

  /// No description provided for @clipSpectrumDetail.
  ///
  /// In en, this message translates to:
  /// **'Spectrogram (0–12 kHz)'**
  String get clipSpectrumDetail;

  /// No description provided for @clipStereoWave.
  ///
  /// In en, this message translates to:
  /// **'Stereo waveform'**
  String get clipStereoWave;

  /// No description provided for @clipSeconds.
  ///
  /// In en, this message translates to:
  /// **'{time} seconds'**
  String clipSeconds(String time);

  /// No description provided for @clipMarks.
  ///
  /// In en, this message translates to:
  /// **'Start {start} s · End {end} s'**
  String clipMarks(String start, String end);

  /// No description provided for @clipInvalidPreview.
  ///
  /// In en, this message translates to:
  /// **'Choose a valid start and end to preview.'**
  String get clipInvalidPreview;

  /// No description provided for @clipPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get clipPause;

  /// No description provided for @clipFromPlayhead.
  ///
  /// In en, this message translates to:
  /// **'Play from playhead'**
  String get clipFromPlayhead;

  /// No description provided for @clipPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview selection'**
  String get clipPreview;

  /// No description provided for @clipZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in around playhead'**
  String get clipZoomIn;

  /// No description provided for @clipZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out around playhead'**
  String get clipZoomOut;

  /// No description provided for @clipTools.
  ///
  /// In en, this message translates to:
  /// **'More timeline tools'**
  String get clipTools;

  /// No description provided for @clipEarlier.
  ///
  /// In en, this message translates to:
  /// **'View earlier'**
  String get clipEarlier;

  /// No description provided for @clipLater.
  ///
  /// In en, this message translates to:
  /// **'View later'**
  String get clipLater;

  /// No description provided for @clipFit.
  ///
  /// In en, this message translates to:
  /// **'Fit track'**
  String get clipFit;

  /// No description provided for @clipWaveform.
  ///
  /// In en, this message translates to:
  /// **'Waveform'**
  String get clipWaveform;

  /// No description provided for @clipSpectrogram.
  ///
  /// In en, this message translates to:
  /// **'Spectrogram'**
  String get clipSpectrogram;

  /// No description provided for @clipSetStart.
  ///
  /// In en, this message translates to:
  /// **'Set start at playhead'**
  String get clipSetStart;

  /// No description provided for @clipSetEnd.
  ///
  /// In en, this message translates to:
  /// **'Set end at playhead'**
  String get clipSetEnd;

  /// No description provided for @clipPrecise.
  ///
  /// In en, this message translates to:
  /// **'Precise times'**
  String get clipPrecise;

  /// No description provided for @clipHead.
  ///
  /// In en, this message translates to:
  /// **'Playhead position'**
  String get clipHead;

  /// No description provided for @clipStart.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get clipStart;

  /// No description provided for @clipEnd.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get clipEnd;

  /// No description provided for @clipTimeExample.
  ///
  /// In en, this message translates to:
  /// **'Use seconds or minutes:seconds, such as 1:30.5.'**
  String get clipTimeExample;

  /// No description provided for @clipDetails.
  ///
  /// In en, this message translates to:
  /// **'Excerpt details'**
  String get clipDetails;

  /// No description provided for @clipExcerptName.
  ///
  /// In en, this message translates to:
  /// **'Excerpt name'**
  String get clipExcerptName;

  /// No description provided for @clipRole.
  ///
  /// In en, this message translates to:
  /// **'Use excerpt as'**
  String get clipRole;

  /// No description provided for @clipBed.
  ///
  /// In en, this message translates to:
  /// **'Binaural or sound bed'**
  String get clipBed;

  /// No description provided for @clipSaveTrim.
  ///
  /// In en, this message translates to:
  /// **'Save a trimmed copy'**
  String get clipSaveTrim;

  /// No description provided for @clipSaveLibrary.
  ///
  /// In en, this message translates to:
  /// **'Save excerpt to library'**
  String get clipSaveLibrary;

  /// No description provided for @clipExport.
  ///
  /// In en, this message translates to:
  /// **'Export WAV excerpt'**
  String get clipExport;

  /// No description provided for @clipTrim.
  ///
  /// In en, this message translates to:
  /// **'Trim a copy'**
  String get clipTrim;

  /// No description provided for @clipCreate.
  ///
  /// In en, this message translates to:
  /// **'Create audio excerpt'**
  String get clipCreate;

  /// No description provided for @settingsCopyPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Local storage and privacy'**
  String get settingsCopyPrivacyTitle;

  /// No description provided for @settingsCopyPrivacy.
  ///
  /// In en, this message translates to:
  /// **'No account, analytics, ads or automatic uploads. Recordings, imported files and mixes stay on this device. Checking or downloading a public OCF recording uses the network only when you ask.'**
  String get settingsCopyPrivacy;

  /// No description provided for @settingsCopyPortable.
  ///
  /// In en, this message translates to:
  /// **'Exporting recipe JSON shares settings and audio references. Exporting a session ZIP includes its cover and only the audio you select. Review personal covers and notes before sharing.'**
  String get settingsCopyPortable;

  /// No description provided for @settingsCopyToneNotice.
  ///
  /// In en, this message translates to:
  /// **'Generic noise and synthetic test tones are not OCF or Farfield profiles. Downloaded official tracks play as complete recordings.'**
  String get settingsCopyToneNotice;

  /// No description provided for @settingsCopyClosingDesktop.
  ///
  /// In en, this message translates to:
  /// **'On desktop, closing the window stops playback and exits.'**
  String get settingsCopyClosingDesktop;

  /// No description provided for @settingsCopyCopyingAudio.
  ///
  /// In en, this message translates to:
  /// **'Copying audio to this device'**
  String get settingsCopyCopyingAudio;

  /// No description provided for @settingsCopyThemeLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the saved theme.'**
  String get settingsCopyThemeLoadFailed;

  /// No description provided for @settingsCopyThemeSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the theme. Try again.'**
  String get settingsCopyThemeSaveFailed;

  /// No description provided for @settingsCopyFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'Official recording format'**
  String get settingsCopyFormatTitle;

  /// No description provided for @settingsCopyPreferredFormat.
  ///
  /// In en, this message translates to:
  /// **'Preferred official recording format'**
  String get settingsCopyPreferredFormat;

  /// No description provided for @settingsCopyFormatReading.
  ///
  /// In en, this message translates to:
  /// **'Reading format preference…'**
  String get settingsCopyFormatReading;

  /// No description provided for @settingsCopyFormatHelp.
  ///
  /// In en, this message translates to:
  /// **'FLAC is lossless and uses more space. MP3 uses less space. This applies to Play and Keep offline for original official recordings. Existing copies and whole-edition packs are unchanged.'**
  String get settingsCopyFormatHelp;

  /// No description provided for @settingsCopyFormatLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the audio format preference.'**
  String get settingsCopyFormatLoadFailed;

  /// No description provided for @settingsCopyFormatSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the audio format preference. Try again.'**
  String get settingsCopyFormatSaveFailed;

  /// No description provided for @settingsCopyFormatRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry format preference'**
  String get settingsCopyFormatRetry;

  /// No description provided for @settingsCopyPracticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice history'**
  String get settingsCopyPracticeTitle;

  /// No description provided for @settingsCopyPracticeCount.
  ///
  /// In en, this message translates to:
  /// **'Count completed listens'**
  String get settingsCopyPracticeCount;

  /// No description provided for @settingsCopyPracticeHelp.
  ///
  /// In en, this message translates to:
  /// **'Counts start on for new local libraries. They stay on this device unless you export a backup. Finish an original official recording to count one listen for that edition. Smart Play, stopping early and skipping unheard audio do not count. This does not change your Learned marks.'**
  String get settingsCopyPracticeHelp;

  /// No description provided for @settingsCopyPracticeClear.
  ///
  /// In en, this message translates to:
  /// **'Clear completed listen counts'**
  String get settingsCopyPracticeClear;

  /// No description provided for @settingsCopyPracticeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear completed listen counts?'**
  String get settingsCopyPracticeConfirm;

  /// No description provided for @settingsCopyPracticeClearAction.
  ///
  /// In en, this message translates to:
  /// **'Clear counts'**
  String get settingsCopyPracticeClearAction;

  /// No description provided for @settingsCopyPracticeClearHelp.
  ///
  /// In en, this message translates to:
  /// **'This removes listen counts from this device. Learned marks, favorites, audio and exported backups stay as they are.'**
  String get settingsCopyPracticeClearHelp;

  /// No description provided for @settingsCopyPracticeLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read local practice settings.'**
  String get settingsCopyPracticeLoadFailed;

  /// No description provided for @settingsCopyPracticeSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change local practice settings.'**
  String get settingsCopyPracticeSaveFailed;

  /// No description provided for @settingsCopyAbout.
  ///
  /// In en, this message translates to:
  /// **'About OCF'**
  String get settingsCopyAbout;

  /// No description provided for @settingsCopyBuildReading.
  ///
  /// In en, this message translates to:
  /// **'Reading build information…'**
  String get settingsCopyBuildReading;

  /// No description provided for @settingsCopyBuildVersion.
  ///
  /// In en, this message translates to:
  /// **'Version: {value}'**
  String settingsCopyBuildVersion(String value);

  /// No description provided for @settingsCopyBuildNumber.
  ///
  /// In en, this message translates to:
  /// **'Build number: {value}'**
  String settingsCopyBuildNumber(String value);

  /// No description provided for @settingsCopyBuildDate.
  ///
  /// In en, this message translates to:
  /// **'Build date (UTC): {value}'**
  String settingsCopyBuildDate(String value);

  /// No description provided for @settingsCopyBuildMissing.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get settingsCopyBuildMissing;

  /// No description provided for @settingsCopyChangelog.
  ///
  /// In en, this message translates to:
  /// **'App changelog'**
  String get settingsCopyChangelog;

  /// No description provided for @settingsCopyBuildCopied.
  ///
  /// In en, this message translates to:
  /// **'Build details copied.'**
  String get settingsCopyBuildCopied;

  /// No description provided for @settingsCopyBuildCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy build details'**
  String get settingsCopyBuildCopy;

  /// No description provided for @settingsCopyAndroidPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Android app privacy policy'**
  String get settingsCopyAndroidPrivacy;

  /// No description provided for @settingsCopySource.
  ///
  /// In en, this message translates to:
  /// **'Source code and contribute'**
  String get settingsCopySource;

  /// No description provided for @settingsCopyDiscord.
  ///
  /// In en, this message translates to:
  /// **'OCF Community Discord'**
  String get settingsCopyDiscord;

  /// No description provided for @playerOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Now Playing'**
  String get playerOpen;

  /// No description provided for @playerOpenNamed.
  ///
  /// In en, this message translates to:
  /// **'Open Now Playing: {title}'**
  String playerOpenNamed(String title);

  /// No description provided for @playerResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get playerResume;

  /// No description provided for @playerRemaining.
  ///
  /// In en, this message translates to:
  /// **'{time} remaining'**
  String playerRemaining(String time);

  /// No description provided for @playerCover.
  ///
  /// In en, this message translates to:
  /// **'Cover artwork for {title}'**
  String playerCover(String title);

  /// No description provided for @playerElapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed: {time}'**
  String playerElapsed(String time);

  /// No description provided for @playerTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer: {time}'**
  String playerTimer(String time);

  /// No description provided for @playerLimit.
  ///
  /// In en, this message translates to:
  /// **'Overall time limit: {time}'**
  String playerLimit(String time);

  /// No description provided for @playerVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get playerVolume;

  /// No description provided for @playerMuted.
  ///
  /// In en, this message translates to:
  /// **'Volume: Muted (0%)'**
  String get playerMuted;

  /// No description provided for @playerLevel.
  ///
  /// In en, this message translates to:
  /// **'Volume: {percent}'**
  String playerLevel(String percent);

  /// No description provided for @playerVolumeHelp.
  ///
  /// In en, this message translates to:
  /// **'Changes OCF audio only. Use your device controls for system volume.'**
  String get playerVolumeHelp;

  /// No description provided for @playerTimerHelp.
  ///
  /// In en, this message translates to:
  /// **'Counts down only while playback runs. Pausing also pauses the timer.'**
  String get playerTimerHelp;

  /// No description provided for @playerRestart.
  ///
  /// In en, this message translates to:
  /// **'Stop and set up a new session'**
  String get playerRestart;

  /// No description provided for @playerDetails.
  ///
  /// In en, this message translates to:
  /// **'Session details'**
  String get playerDetails;

  /// No description provided for @playerPosition.
  ///
  /// In en, this message translates to:
  /// **'Playback position'**
  String get playerPosition;

  /// No description provided for @playerPositionValue.
  ///
  /// In en, this message translates to:
  /// **'{current} of {total}'**
  String playerPositionValue(String current, String total);

  /// No description provided for @playerElapsedTime.
  ///
  /// In en, this message translates to:
  /// **'Elapsed time: {time}'**
  String playerElapsedTime(String time);

  /// No description provided for @playerTotalTime.
  ///
  /// In en, this message translates to:
  /// **'Total duration: {time}'**
  String playerTotalTime(String time);

  /// No description provided for @playerSeeking.
  ///
  /// In en, this message translates to:
  /// **'Seeking…'**
  String get playerSeeking;

  /// No description provided for @playerHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} hour} other{{count} hours}}'**
  String playerHours(int count);

  /// No description provided for @playerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} minute} other{{count} minutes}}'**
  String playerMinutes(int count);

  /// No description provided for @playerSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} second} other{{count} seconds}}'**
  String playerSeconds(int count);

  /// No description provided for @playerPercentSpoken.
  ///
  /// In en, this message translates to:
  /// **'{count} percent'**
  String playerPercentSpoken(int count);

  /// No description provided for @playerLocal.
  ///
  /// In en, this message translates to:
  /// **'Local audio'**
  String get playerLocal;

  /// No description provided for @playerTimeline.
  ///
  /// In en, this message translates to:
  /// **'Custom timeline'**
  String get playerTimeline;

  /// No description provided for @playerSavedMix.
  ///
  /// In en, this message translates to:
  /// **'Saved custom mix'**
  String get playerSavedMix;

  /// No description provided for @playerOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original recording'**
  String get playerOriginal;

  /// No description provided for @playerBasedOn.
  ///
  /// In en, this message translates to:
  /// **'Custom · based on {origin}'**
  String playerBasedOn(String origin);

  /// No description provided for @playerSeekFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not seek. Playback position was not changed.'**
  String get playerSeekFailed;

  /// No description provided for @workingBedSwapAction.
  ///
  /// In en, this message translates to:
  /// **'Replace bed across working timeline'**
  String get workingBedSwapAction;

  /// No description provided for @workingTimelineSeparate.
  ///
  /// In en, this message translates to:
  /// **'The working timeline is a separate draft, even after you delete a named session. These changes won’t edit any named sessions.'**
  String get workingTimelineSeparate;

  /// No description provided for @workingBedSwapSaved.
  ///
  /// In en, this message translates to:
  /// **'Working timeline updated. The original recording remains in Library.'**
  String get workingBedSwapSaved;

  /// No description provided for @workingTimelineChanged.
  ///
  /// In en, this message translates to:
  /// **'The working timeline changed. Reopen it and review the current draft.'**
  String get workingTimelineChanged;

  /// No description provided for @workingTimelineReset.
  ///
  /// In en, this message translates to:
  /// **'Reset working timeline'**
  String get workingTimelineReset;

  /// No description provided for @workingTimelineResetHelp.
  ///
  /// In en, this message translates to:
  /// **'Clear the current working draft, including any unsaved changes and its cover? Named sessions, saved blocks, and Library recordings will stay.'**
  String get workingTimelineResetHelp;

  /// No description provided for @workingTimelineResetApply.
  ///
  /// In en, this message translates to:
  /// **'Reset draft'**
  String get workingTimelineResetApply;

  /// No description provided for @workingTimelineResetDone.
  ///
  /// In en, this message translates to:
  /// **'Working timeline reset. Saved sessions and recordings were kept.'**
  String get workingTimelineResetDone;

  /// No description provided for @workingTimelineResetFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reset the working timeline. Your draft was kept.'**
  String get workingTimelineResetFailed;

  /// No description provided for @backupCategoryReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders and bedtime sound'**
  String get backupCategoryReminders;

  /// No description provided for @reminderBackupPending.
  ///
  /// In en, this message translates to:
  /// **'Your backup included reminders. Review them before they can send notifications.'**
  String get reminderBackupPending;

  /// No description provided for @reminderBackupReview.
  ///
  /// In en, this message translates to:
  /// **'Review imported reminders'**
  String get reminderBackupReview;

  /// No description provided for @reminderBackupReviewHelp.
  ///
  /// In en, this message translates to:
  /// **'Reminders in the backup keep their saved settings and on/off state. Other reminders stay as they are. Repeating reminders use the new device’s local clock; a one-time reminder keeps its original instant and is shown in local time.'**
  String get reminderBackupReviewHelp;

  /// No description provided for @reminderBackupEnabled.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get reminderBackupEnabled;

  /// No description provided for @reminderBackupDisabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get reminderBackupDisabled;

  /// No description provided for @reminderBackupExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired. Won’t be scheduled.'**
  String get reminderBackupExpired;

  /// No description provided for @reminderBackupScheduledAt.
  ///
  /// In en, this message translates to:
  /// **'On: {dateTime}'**
  String reminderBackupScheduledAt(String dateTime);

  /// No description provided for @reminderBackupSoundIncluded.
  ///
  /// In en, this message translates to:
  /// **'Includes your custom bedtime sound.'**
  String get reminderBackupSoundIncluded;

  /// No description provided for @reminderBackupApply.
  ///
  /// In en, this message translates to:
  /// **'Restore these reminders'**
  String get reminderBackupApply;

  /// No description provided for @reminderBackupDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard imported setup'**
  String get reminderBackupDiscard;

  /// No description provided for @reminderBackupDiscardHelp.
  ///
  /// In en, this message translates to:
  /// **'Discard this pending setup? Your current reminders and the original backup will stay unchanged.'**
  String get reminderBackupDiscardHelp;

  /// No description provided for @reminderBackupApplied.
  ///
  /// In en, this message translates to:
  /// **'Reminders restored.'**
  String get reminderBackupApplied;

  /// No description provided for @reminderBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore this reminder setup. You can review it and try again.'**
  String get reminderBackupFailed;

  /// No description provided for @audioReplaceAll.
  ///
  /// In en, this message translates to:
  /// **'Replace in all uses'**
  String get audioReplaceAll;

  /// No description provided for @audioReplaceFor.
  ///
  /// In en, this message translates to:
  /// **'Choose what should replace “{title}”. Review where it will change before you continue.'**
  String audioReplaceFor(String title);

  /// No description provided for @audioReplaceChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose replacement audio'**
  String get audioReplaceChoose;

  /// No description provided for @audioReplaceNoCandidates.
  ///
  /// In en, this message translates to:
  /// **'No compatible recording in Library yet. Add one first.'**
  String get audioReplaceNoCandidates;

  /// No description provided for @audioReplaceReviewAgain.
  ///
  /// In en, this message translates to:
  /// **'The replacement could not be completed. Choose the recording again to review the current uses.'**
  String get audioReplaceReviewAgain;

  /// No description provided for @audioReplaceWorkingCount.
  ///
  /// In en, this message translates to:
  /// **'Working timeline blocks: {count}'**
  String audioReplaceWorkingCount(int count);

  /// No description provided for @audioReplacePresetCount.
  ///
  /// In en, this message translates to:
  /// **'Reusable blocks: {count}'**
  String audioReplacePresetCount(int count);

  /// No description provided for @audioReplaceIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Uses that can’t be replaced safely: {count}. The original recording will stay in Library.'**
  String audioReplaceIncomplete(int count);

  /// No description provided for @audioReplaceAndDelete.
  ///
  /// In en, this message translates to:
  /// **'Replace and delete original'**
  String get audioReplaceAndDelete;

  /// No description provided for @audioReplaceEditable.
  ///
  /// In en, this message translates to:
  /// **'Replace editable uses'**
  String get audioReplaceEditable;

  /// No description provided for @audioReplaceDeleted.
  ///
  /// In en, this message translates to:
  /// **'Audio replaced. The original recording was deleted.'**
  String get audioReplaceDeleted;

  /// No description provided for @audioReplaceKept.
  ///
  /// In en, this message translates to:
  /// **'Audio replaced where possible. The original recording is still in Library.'**
  String get audioReplaceKept;

  /// No description provided for @smartDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Play default'**
  String get smartDefaultTitle;

  /// No description provided for @smartDefaultHelp.
  ///
  /// In en, this message translates to:
  /// **'Open a recording’s Smart Play settings and choose Use as app default. Other supported sessions will start with the same options where available. Choices saved for an individual session take priority. This does not change the original Play button or download audio.'**
  String get smartDefaultHelp;

  /// No description provided for @smartDefaultNone.
  ///
  /// In en, this message translates to:
  /// **'No app-wide choices are saved.'**
  String get smartDefaultNone;

  /// No description provided for @smartDefaultClear.
  ///
  /// In en, this message translates to:
  /// **'Clear app default'**
  String get smartDefaultClear;

  /// No description provided for @smartDefaultCleared.
  ///
  /// In en, this message translates to:
  /// **'App default cleared. Individual session choices were not changed.'**
  String get smartDefaultCleared;

  /// No description provided for @smartDefaultUse.
  ///
  /// In en, this message translates to:
  /// **'Use as app default'**
  String get smartDefaultUse;

  /// No description provided for @smartDefaultSaved.
  ///
  /// In en, this message translates to:
  /// **'App default saved. Nothing downloaded.'**
  String get smartDefaultSaved;

  /// No description provided for @smartDefaultApplied.
  ///
  /// In en, this message translates to:
  /// **'Using the app default where available.'**
  String get smartDefaultApplied;

  /// No description provided for @smartDefaultLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the Smart Play default.'**
  String get smartDefaultLoadFailed;

  /// No description provided for @smartDefaultSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the Smart Play choice. Try again.'**
  String get smartDefaultSaveFailed;

  /// No description provided for @smartSessionOverrideHelp.
  ///
  /// In en, this message translates to:
  /// **'This session has its own saved choices.'**
  String get smartSessionOverrideHelp;

  /// No description provided for @smartSessionUseDefault.
  ///
  /// In en, this message translates to:
  /// **'Remove saved session choices'**
  String get smartSessionUseDefault;

  /// No description provided for @smartSessionReset.
  ///
  /// In en, this message translates to:
  /// **'Saved choices removed for this session. The app default applies where available.'**
  String get smartSessionReset;

  /// No description provided for @smartSessionRememberOriginal.
  ///
  /// In en, this message translates to:
  /// **'Remember Original for this session'**
  String get smartSessionRememberOriginal;

  /// No description provided for @smartSessionOriginalSaved.
  ///
  /// In en, this message translates to:
  /// **'Original saved for this session. Your app default is unchanged.'**
  String get smartSessionOriginalSaved;

  /// No description provided for @clOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the changelog. Try again'**
  String get clOpenError;

  /// No description provided for @clOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening app changelog'**
  String get clOpening;

  /// No description provided for @clInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed version'**
  String get clInstalled;

  /// No description provided for @clInstalledVersion.
  ///
  /// In en, this message translates to:
  /// **'Installed version: {version}'**
  String clInstalledVersion(String version);

  /// No description provided for @clNoInstalledNotes.
  ///
  /// In en, this message translates to:
  /// **'No notes for this installed version are bundled.'**
  String get clNoInstalledNotes;

  /// No description provided for @clNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No release notes are bundled.'**
  String get clNoNotes;

  /// No description provided for @clLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest bundled release'**
  String get clLatest;

  /// No description provided for @clOlder.
  ///
  /// In en, this message translates to:
  /// **'Older releases'**
  String get clOlder;

  /// No description provided for @clEnglishNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes are in English.'**
  String get clEnglishNotes;

  /// No description provided for @privacyOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the policy. Try again'**
  String get privacyOpenError;

  /// No description provided for @privacyOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening privacy policy'**
  String get privacyOpening;

  /// No description provided for @privacyWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website: {url}'**
  String privacyWebsite(String url);

  /// No description provided for @privacyEnglishPolicy.
  ///
  /// In en, this message translates to:
  /// **'The bundled policy is in English.'**
  String get privacyEnglishPolicy;

  /// No description provided for @morningCuePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a guide cue'**
  String get morningCuePickerTitle;

  /// No description provided for @morningCuePickerHistorical.
  ///
  /// In en, this message translates to:
  /// **'Original Human Plus'**
  String get morningCuePickerHistorical;

  /// No description provided for @morningCuePickerSearch.
  ///
  /// In en, this message translates to:
  /// **'Search cues'**
  String get morningCuePickerSearch;

  /// No description provided for @morningCuePickerLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the cue catalog. Existing cues were not changed.'**
  String get morningCuePickerLoadError;

  /// No description provided for @morningCuePickerLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading guide cues'**
  String get morningCuePickerLoading;

  /// No description provided for @morningCuePickerEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching cues.'**
  String get morningCuePickerEmpty;

  /// No description provided for @morningCuePickerAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Already added'**
  String get morningCuePickerAlreadyAdded;

  /// No description provided for @prFavoriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change the favorite.'**
  String get prFavoriteFailed;

  /// No description provided for @prDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this affirmation?'**
  String get prDeleteConfirm;

  /// No description provided for @prDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the personal line and its favorite mark on this device. Copies in backups are unchanged.'**
  String get prDeleteBody;

  /// No description provided for @prCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get prCancel;

  /// No description provided for @prDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete affirmation'**
  String get prDelete;

  /// No description provided for @prDeleted.
  ///
  /// In en, this message translates to:
  /// **'Affirmation deleted.'**
  String get prDeleted;

  /// No description provided for @prDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the affirmation. Check your saved items before retrying.'**
  String get prDeleteFailed;

  /// No description provided for @prSavedItemsError.
  ///
  /// In en, this message translates to:
  /// **'Could not open saved items. No changes were made.'**
  String get prSavedItemsError;

  /// No description provided for @prOfflineCatalogError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the offline public affirmation library.'**
  String get prOfflineCatalogError;

  /// No description provided for @prRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get prRetry;

  /// No description provided for @prLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading practice items'**
  String get prLoading;

  /// No description provided for @prEditOrCopy.
  ///
  /// In en, this message translates to:
  /// **'Edit personal lines or make a copy of a published line.'**
  String get prEditOrCopy;

  /// No description provided for @prAdd.
  ///
  /// In en, this message translates to:
  /// **'Add affirmation'**
  String get prAdd;

  /// No description provided for @prRecord.
  ///
  /// In en, this message translates to:
  /// **'Record an affirmation track'**
  String get prRecord;

  /// No description provided for @prSearch.
  ///
  /// In en, this message translates to:
  /// **'Search affirmations'**
  String get prSearch;

  /// No description provided for @prBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get prBrowse;

  /// No description provided for @prFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get prFavorites;

  /// No description provided for @prPersonal.
  ///
  /// In en, this message translates to:
  /// **'My affirmations'**
  String get prPersonal;

  /// No description provided for @prCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get prCategory;

  /// No description provided for @prAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get prAllCategories;

  /// No description provided for @prSort.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get prSort;

  /// No description provided for @prRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get prRecommended;

  /// No description provided for @prAscending.
  ///
  /// In en, this message translates to:
  /// **'A–Z'**
  String get prAscending;

  /// No description provided for @prDescending.
  ///
  /// In en, this message translates to:
  /// **'Z–A'**
  String get prDescending;

  /// No description provided for @prNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching affirmations.'**
  String get prNoMatch;

  /// No description provided for @prNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorites to show.'**
  String get prNoFavorites;

  /// No description provided for @prNoPersonal.
  ///
  /// In en, this message translates to:
  /// **'No personal affirmations yet.'**
  String get prNoPersonal;

  /// No description provided for @prNoAffirmations.
  ///
  /// In en, this message translates to:
  /// **'No affirmations available.'**
  String get prNoAffirmations;

  /// No description provided for @prFavoriteSuffix.
  ///
  /// In en, this message translates to:
  /// **' · Favorite'**
  String get prFavoriteSuffix;

  /// No description provided for @prPersonalOptions.
  ///
  /// In en, this message translates to:
  /// **'Personal affirmation options'**
  String get prPersonalOptions;

  /// No description provided for @prOptions.
  ///
  /// In en, this message translates to:
  /// **'Affirmation options'**
  String get prOptions;

  /// No description provided for @prEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit affirmation'**
  String get prEdit;

  /// No description provided for @prCopy.
  ///
  /// In en, this message translates to:
  /// **'Make a personal copy'**
  String get prCopy;

  /// No description provided for @prUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get prUnfavorite;

  /// No description provided for @prFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get prFavorite;

  /// No description provided for @prRecordThis.
  ///
  /// In en, this message translates to:
  /// **'Record this affirmation'**
  String get prRecordThis;

  /// No description provided for @prCueMissing.
  ///
  /// In en, this message translates to:
  /// **'Cue text unavailable'**
  String get prCueMissing;

  /// No description provided for @prOcfFunction.
  ///
  /// In en, this message translates to:
  /// **'OCF function'**
  String get prOcfFunction;

  /// No description provided for @prHistorical.
  ///
  /// In en, this message translates to:
  /// **'Historical Human Plus'**
  String get prHistorical;

  /// No description provided for @prCustomCue.
  ///
  /// In en, this message translates to:
  /// **'Custom cue'**
  String get prCustomCue;

  /// No description provided for @prRoutineIntro.
  ///
  /// In en, this message translates to:
  /// **'Your morning cues in the order you saved them.'**
  String get prRoutineIntro;

  /// No description provided for @prEditMorning.
  ///
  /// In en, this message translates to:
  /// **'Edit morning routine'**
  String get prEditMorning;

  /// No description provided for @prEmptyMorningImport.
  ///
  /// In en, this message translates to:
  /// **'No routine yet. Import a website backup with your My Morning routine.'**
  String get prEmptyMorningImport;

  /// No description provided for @prEmptyMorningEdit.
  ///
  /// In en, this message translates to:
  /// **'No routine yet. Edit to add a personal cue, or import a website backup.'**
  String get prEmptyMorningEdit;

  /// No description provided for @prMorningAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Morning affirmations'**
  String get prMorningAffirmations;

  /// No description provided for @prFavoriteToAdd.
  ///
  /// In en, this message translates to:
  /// **'Favorite a line in Affirmations to show it here.'**
  String get prFavoriteToAdd;

  /// No description provided for @prEditToAdd.
  ///
  /// In en, this message translates to:
  /// **'Use Edit morning routine to choose the lines you want here.'**
  String get prEditToAdd;

  /// No description provided for @prOpenAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Open Affirmations'**
  String get prOpenAffirmations;

  /// No description provided for @prBack.
  ///
  /// In en, this message translates to:
  /// **'Back to previous page'**
  String get prBack;

  /// No description provided for @prAdded.
  ///
  /// In en, this message translates to:
  /// **'Affirmation added.'**
  String get prAdded;

  /// No description provided for @prUpdated.
  ///
  /// In en, this message translates to:
  /// **'Affirmation updated.'**
  String get prUpdated;

  /// No description provided for @prEnterAffirmation.
  ///
  /// In en, this message translates to:
  /// **'Enter your affirmation.'**
  String get prEnterAffirmation;

  /// No description provided for @prLength.
  ///
  /// In en, this message translates to:
  /// **'Use 500 characters or fewer.'**
  String get prLength;

  /// No description provided for @prSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Your draft is still here.'**
  String get prSaveFailed;

  /// No description provided for @prNew.
  ///
  /// In en, this message translates to:
  /// **'New affirmation'**
  String get prNew;

  /// No description provided for @prPrivateWording.
  ///
  /// In en, this message translates to:
  /// **'Your words stay on this device unless you export a backup.'**
  String get prPrivateWording;

  /// No description provided for @prYourAffirmation.
  ///
  /// In en, this message translates to:
  /// **'Your affirmation'**
  String get prYourAffirmation;

  /// No description provided for @prAffirmationCategory.
  ///
  /// In en, this message translates to:
  /// **'Affirmation category'**
  String get prAffirmationCategory;

  /// No description provided for @prSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get prSaving;

  /// No description provided for @prSave.
  ///
  /// In en, this message translates to:
  /// **'Save affirmation'**
  String get prSave;

  /// No description provided for @mrAddCue.
  ///
  /// In en, this message translates to:
  /// **'Add personal cue'**
  String get mrAddCue;

  /// No description provided for @mrEditCue.
  ///
  /// In en, this message translates to:
  /// **'Edit personal cue'**
  String get mrEditCue;

  /// No description provided for @mrCueText.
  ///
  /// In en, this message translates to:
  /// **'Cue text'**
  String get mrCueText;

  /// No description provided for @mrKeepCue.
  ///
  /// In en, this message translates to:
  /// **'Keep cue'**
  String get mrKeepCue;

  /// No description provided for @mrSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Your changes are still here.'**
  String get mrSaveError;

  /// No description provided for @mrChooseCue.
  ///
  /// In en, this message translates to:
  /// **'Choose a guide cue'**
  String get mrChooseCue;

  /// No description provided for @mrSave.
  ///
  /// In en, this message translates to:
  /// **'Save routine'**
  String get mrSave;

  /// No description provided for @mrReorderHelp.
  ///
  /// In en, this message translates to:
  /// **'Reorder or remove any cue. Official wording stays unchanged; personal cues can be edited. Nothing changes until you save.'**
  String get mrReorderHelp;

  /// No description provided for @mrEditShort.
  ///
  /// In en, this message translates to:
  /// **'Edit cue'**
  String get mrEditShort;

  /// No description provided for @mrRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from routine'**
  String get mrRemove;

  /// No description provided for @mrAffirmationHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose and order the lines you want to read here. Removing a line from My Morning keeps it in Affirmations.'**
  String get mrAffirmationHelp;

  /// No description provided for @mrAddAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Add affirmations'**
  String get mrAddAffirmations;

  /// No description provided for @mrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable affirmation'**
  String get mrUnavailable;

  /// No description provided for @mrChooseAffirmations.
  ///
  /// In en, this message translates to:
  /// **'Choose affirmations'**
  String get mrChooseAffirmations;

  /// No description provided for @mrNoMore.
  ///
  /// In en, this message translates to:
  /// **'No more matching affirmations to add.'**
  String get mrNoMore;

  /// No description provided for @prMissingFavorites.
  ///
  /// In en, this message translates to:
  /// **'{count} saved favorite(s) aren’t in this offline catalog. Their references are still saved.'**
  String prMissingFavorites(int count);

  /// No description provided for @mrOptionsFor.
  ///
  /// In en, this message translates to:
  /// **'Options for {wording}'**
  String mrOptionsFor(String wording);

  /// No description provided for @mrAffirmationOrdinal.
  ///
  /// In en, this message translates to:
  /// **'{position}. Affirmation'**
  String mrAffirmationOrdinal(int position);

  /// No description provided for @mrMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up: {wording}'**
  String mrMoveUp(String wording);

  /// No description provided for @mrMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down: {wording}'**
  String mrMoveDown(String wording);

  /// No description provided for @mrAddSelected.
  ///
  /// In en, this message translates to:
  /// **'Add selected ({count})'**
  String mrAddSelected(int count);

  /// No description provided for @mpActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete that action. Check your saved sessions.'**
  String get mpActionFailed;

  /// No description provided for @mpNoMoreSessions.
  ///
  /// In en, this message translates to:
  /// **'No additional saved sessions. Save a custom mix, timeline, or recorded affirmation track first.'**
  String get mpNoMoreSessions;

  /// No description provided for @mpSessionAdded.
  ///
  /// In en, this message translates to:
  /// **'Session added to My Morning.'**
  String get mpSessionAdded;

  /// No description provided for @mpPlaySession.
  ///
  /// In en, this message translates to:
  /// **'Play session'**
  String get mpPlaySession;

  /// No description provided for @mpRemoved.
  ///
  /// In en, this message translates to:
  /// **'Shortcut removed. The saved session is still in your library.'**
  String get mpRemoved;

  /// No description provided for @mpPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned sessions'**
  String get mpPinned;

  /// No description provided for @mpHelp.
  ///
  /// In en, this message translates to:
  /// **'Start any saved session you added here. Nothing plays automatically.'**
  String get mpHelp;

  /// No description provided for @mpEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sessions pinned yet.'**
  String get mpEmpty;

  /// No description provided for @mpAddSession.
  ///
  /// In en, this message translates to:
  /// **'Add a saved session'**
  String get mpAddSession;

  /// No description provided for @mpPinSession.
  ///
  /// In en, this message translates to:
  /// **'Pin a saved session'**
  String get mpPinSession;

  /// No description provided for @mpSearchSession.
  ///
  /// In en, this message translates to:
  /// **'Search saved sessions'**
  String get mpSearchSession;

  /// No description provided for @mpNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matches.'**
  String get mpNoMatch;

  /// No description provided for @mpNarrow.
  ///
  /// In en, this message translates to:
  /// **'Search to narrow the results.'**
  String get mpNarrow;

  /// No description provided for @atFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish. Your recordings and saved sessions are unchanged.'**
  String get atFailed;

  /// No description provided for @atChooseVoiceAndBed.
  ///
  /// In en, this message translates to:
  /// **'Choose a voice and an available sound bed, or leave the bed off.'**
  String get atChooseVoiceAndBed;

  /// No description provided for @atHeading.
  ///
  /// In en, this message translates to:
  /// **'Recorded affirmation track'**
  String get atHeading;

  /// No description provided for @atBreadcrumb.
  ///
  /// In en, this message translates to:
  /// **'Record a track'**
  String get atBreadcrumb;

  /// No description provided for @atDescription.
  ///
  /// In en, this message translates to:
  /// **'Record your own words or choose a voice clip you already recorded. A local background or binaural bed is optional.'**
  String get atDescription;

  /// No description provided for @atTrackName.
  ///
  /// In en, this message translates to:
  /// **'Track name'**
  String get atTrackName;

  /// No description provided for @atRecordVoice.
  ///
  /// In en, this message translates to:
  /// **'Record your voice'**
  String get atRecordVoice;

  /// No description provided for @atVoiceClip.
  ///
  /// In en, this message translates to:
  /// **'Affirmation recording'**
  String get atVoiceClip;

  /// No description provided for @atVoiceLevel.
  ///
  /// In en, this message translates to:
  /// **'Voice level'**
  String get atVoiceLevel;

  /// No description provided for @atBackground.
  ///
  /// In en, this message translates to:
  /// **'Background bed'**
  String get atBackground;

  /// No description provided for @atNoBackground.
  ///
  /// In en, this message translates to:
  /// **'No background'**
  String get atNoBackground;

  /// No description provided for @atImport.
  ///
  /// In en, this message translates to:
  /// **'Import a sound bed'**
  String get atImport;

  /// No description provided for @atBackgroundLevel.
  ///
  /// In en, this message translates to:
  /// **'Background level'**
  String get atBackgroundLevel;

  /// No description provided for @atLoop.
  ///
  /// In en, this message translates to:
  /// **'The bed repeats if needed and ends with the recording.'**
  String get atLoop;

  /// No description provided for @atPin.
  ///
  /// In en, this message translates to:
  /// **'Pin this track to My Morning when saved'**
  String get atPin;

  /// No description provided for @atPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview track'**
  String get atPreview;

  /// No description provided for @atPinned.
  ///
  /// In en, this message translates to:
  /// **'Track saved and pinned to My Morning.'**
  String get atPinned;

  /// No description provided for @atSaved.
  ///
  /// In en, this message translates to:
  /// **'Track saved on this device.'**
  String get atSaved;

  /// No description provided for @atSave.
  ///
  /// In en, this message translates to:
  /// **'Save affirmation track'**
  String get atSave;

  /// No description provided for @atWorking.
  ///
  /// In en, this message translates to:
  /// **'Working on affirmation track'**
  String get atWorking;

  /// No description provided for @mpRemoveNamed.
  ///
  /// In en, this message translates to:
  /// **'Remove {title} from My Morning'**
  String mpRemoveNamed(String title);

  /// No description provided for @sharedVoiceLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check your saved takes. Try again.'**
  String get sharedVoiceLoadFailed;

  /// No description provided for @sharedVoiceRecordFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the recorder. Your saved takes are unchanged.'**
  String get sharedVoiceRecordFailed;

  /// No description provided for @sharedVoiceDone.
  ///
  /// In en, this message translates to:
  /// **'Done for now'**
  String get sharedVoiceDone;

  /// No description provided for @sharedVoiceRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get sharedVoiceRetry;

  /// No description provided for @sharedVoiceProgress.
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total} shared takes ready'**
  String sharedVoiceProgress(int ready, int total);

  /// No description provided for @sharedVoiceRecordNext.
  ///
  /// In en, this message translates to:
  /// **'Record next: {label}'**
  String sharedVoiceRecordNext(String label);

  /// No description provided for @sharedVoiceComplete.
  ///
  /// In en, this message translates to:
  /// **'All standard shared takes are ready.'**
  String get sharedVoiceComplete;

  /// No description provided for @sharedVoiceHowTo.
  ///
  /// In en, this message translates to:
  /// **'Record these standard prompts once, then reuse them in Personal Functions. Do as many as you like and come back any time. Function-specific scripts stay in the builder.'**
  String get sharedVoiceHowTo;

  /// No description provided for @sharedVoiceIndividual.
  ///
  /// In en, this message translates to:
  /// **'See individual shared prompts'**
  String get sharedVoiceIndividual;

  /// No description provided for @sharedVoiceAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted take ready'**
  String get sharedVoiceAccepted;

  /// No description provided for @sharedVoiceMissing.
  ///
  /// In en, this message translates to:
  /// **'Needs a take'**
  String get sharedVoiceMissing;

  /// No description provided for @sharedVoicePromptNumber.
  ///
  /// In en, this message translates to:
  /// **'Shared prompt {number}'**
  String sharedVoicePromptNumber(int number);

  /// No description provided for @helpQuickPlaySourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose audio and a background'**
  String get helpQuickPlaySourceTitle;

  /// No description provided for @helpQuickPlaySource.
  ///
  /// In en, this message translates to:
  /// **'Open Play → Quick Play. Use Presets for an exact Focus bed or Farfield preset, Library for a saved track, or Choose file on Android, Linux, Windows, macOS and iOS to play WAV, FLAC, MP3 or M4A without adding it to the Library. Quick Play does not create a saved session. Compatible OGG files are also accepted on Android and Linux. M4A and OGG are decoded locally to temporary WAV files; they may need more storage.'**
  String get helpQuickPlaySource;

  /// No description provided for @helpQuickPlayOffline.
  ///
  /// In en, this message translates to:
  /// **'Download a preset once while connected. Numbered Focus beds and their MSS variants are grouped together. The saved preset and audio already in Library work offline.'**
  String get helpQuickPlayOffline;

  /// No description provided for @helpQuickPlayBackground.
  ///
  /// In en, this message translates to:
  /// **'Choose pink, brown, or white noise, slow stereo-sweeping pink noise, rain, or ocean surf. Only the sweeping pink noise pans gently from left to right and back in 20 seconds; your main audio keeps its stereo balance. Adjust the background volume, or choose Remove audio to hear only your audio. Field recordings (stereo rain and ocean; mono sea) are separate from synthetic rain and ocean. Find creator and CC0 credits in Settings → Open-source licenses.'**
  String get helpQuickPlayBackground;

  /// No description provided for @helpQuickPlayTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose when playback stops'**
  String get helpQuickPlayTimerTitle;

  /// No description provided for @helpQuickPlayTimer.
  ///
  /// In en, this message translates to:
  /// **'Turn off Loop audio to play once. Choose Play for a duration or End at a time. A duration counts playback time and pauses with the audio. A clock time stays fixed even while paused. Timers can be set up to 24 hours ahead.'**
  String get helpQuickPlayTimer;

  /// No description provided for @helpQuickPlayUntimed.
  ///
  /// In en, this message translates to:
  /// **'To loop without a time limit, turn on Loop audio and choose Until stopped. Use Stop in Now playing to end playback.'**
  String get helpQuickPlayUntimed;

  /// No description provided for @helpQuickPlayScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Installed Quick Play setup showing the selected audio file, source audio level 100%, Ocean surf and background volume 25%.'**
  String get helpQuickPlayScreenshot;

  /// No description provided for @helpQuickCustomBackgroundScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Quick Play with an external custom background file, background looping enabled, and independent audio levels.'**
  String get helpQuickCustomBackgroundScreenshot;

  /// No description provided for @quickPlay.
  ///
  /// In en, this message translates to:
  /// **'Quick Play'**
  String get quickPlay;

  /// No description provided for @quickSaveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Save to Favorites'**
  String get quickSaveFavorite;

  /// No description provided for @quickFavoriteName.
  ///
  /// In en, this message translates to:
  /// **'Favorite name'**
  String get quickFavoriteName;

  /// No description provided for @quickFavoriteTemporaryHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose file is temporary. Saving a favorite copies the selected files into Library only after confirmation.'**
  String get quickFavoriteTemporaryHelp;

  /// No description provided for @quickFavoriteCopyFiles.
  ///
  /// In en, this message translates to:
  /// **'Saving this favorite copies the selected external audio into your Library. The original files are not changed.'**
  String get quickFavoriteCopyFiles;

  /// No description provided for @quickFavoriteSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving favorite…'**
  String get quickFavoriteSaving;

  /// No description provided for @quickFavoriteSaved.
  ///
  /// In en, this message translates to:
  /// **'Quick Play favorite saved.'**
  String get quickFavoriteSaved;

  /// No description provided for @quickFavoriteMissing.
  ///
  /// In en, this message translates to:
  /// **'Audio unavailable. Restore or download the original audio to use this favorite.'**
  String get quickFavoriteMissing;

  /// No description provided for @helpQuickFavoriteScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Quick Play favorite naming dialog, with explicit confirmation that external files are copied into the Library.'**
  String get helpQuickFavoriteScreenshot;

  /// No description provided for @helpQuickPlayFavorites.
  ///
  /// In en, this message translates to:
  /// **'Use Save to Favorites in Quick Play, or the heart in Now playing, to keep the source, background, levels, loop choices and timer. Directly opened files are copied into the Library only when you explicitly save them. Open Play → Favorites to review and start a saved setup. A clock-time stop uses the next occurrence of that time. Saved setups and their available audio travel with saved-session backups; regular Quick Play remains temporary.'**
  String get helpQuickPlayFavorites;

  /// No description provided for @helpQuickIntervalReminder.
  ///
  /// In en, this message translates to:
  /// **'Enable Interval reminder in a block with a sound bed, a reusable block or individual occurrence, a Focus journey hold, or Quick Play. It is off by default. Select Gong, Chime, or a Library/file sound up to 8 seconds, an interval of 1–60 minutes, and its own level. The playback clock stops on pause; seeking does not replay missed reminders. A reminder cannot overlap the ending fade, timer, or explicit transition or waking sound. Choose file explicitly adds this short sound to your Library; saved configurations retain its reference.'**
  String get helpQuickIntervalReminder;

  /// No description provided for @quickPlayHelp.
  ///
  /// In en, this message translates to:
  /// **'Play or loop audio without creating a session.'**
  String get quickPlayHelp;

  /// No description provided for @quickFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus or preset'**
  String get quickFocus;

  /// No description provided for @quickAudioFile.
  ///
  /// In en, this message translates to:
  /// **'Audio file'**
  String get quickAudioFile;

  /// No description provided for @quickLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from Library'**
  String get quickLibrary;

  /// No description provided for @quickImport.
  ///
  /// In en, this message translates to:
  /// **'Open an audio file'**
  String get quickImport;

  /// No description provided for @quickImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open that audio file.'**
  String get quickImportFailed;

  /// No description provided for @quickNoBackground.
  ///
  /// In en, this message translates to:
  /// **'No background'**
  String get quickNoBackground;

  /// No description provided for @quickPinkNoise.
  ///
  /// In en, this message translates to:
  /// **'Pink noise'**
  String get quickPinkNoise;

  /// No description provided for @quickSweepingPinkNoise.
  ///
  /// In en, this message translates to:
  /// **'Slow stereo-sweeping pink noise'**
  String get quickSweepingPinkNoise;

  /// No description provided for @quickBrownNoise.
  ///
  /// In en, this message translates to:
  /// **'Brown noise'**
  String get quickBrownNoise;

  /// No description provided for @quickWhiteNoise.
  ///
  /// In en, this message translates to:
  /// **'White noise'**
  String get quickWhiteNoise;

  /// No description provided for @quickRainField.
  ///
  /// In en, this message translates to:
  /// **'Rain (field recording, stereo)'**
  String get quickRainField;

  /// No description provided for @quickOceanField.
  ///
  /// In en, this message translates to:
  /// **'Ocean (field recording, stereo)'**
  String get quickOceanField;

  /// No description provided for @quickSeaField.
  ///
  /// In en, this message translates to:
  /// **'Sea (field recording, mono)'**
  String get quickSeaField;

  /// No description provided for @quickRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get quickRain;

  /// No description provided for @quickOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean surf'**
  String get quickOcean;

  /// No description provided for @quickLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop audio'**
  String get quickLoop;

  /// No description provided for @quickBackground.
  ///
  /// In en, this message translates to:
  /// **'Background sound'**
  String get quickBackground;

  /// No description provided for @quickBackgroundVolume.
  ///
  /// In en, this message translates to:
  /// **'Background volume'**
  String get quickBackgroundVolume;

  /// No description provided for @quickCustomBackground.
  ///
  /// In en, this message translates to:
  /// **'Custom background audio'**
  String get quickCustomBackground;

  /// No description provided for @quickBackgroundLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose a background from Library'**
  String get quickBackgroundLibrary;

  /// No description provided for @quickOpenBackground.
  ///
  /// In en, this message translates to:
  /// **'Open a background audio file'**
  String get quickOpenBackground;

  /// No description provided for @quickClearBackground.
  ///
  /// In en, this message translates to:
  /// **'Clear background selection'**
  String get quickClearBackground;

  /// No description provided for @quickLoopBackground.
  ///
  /// In en, this message translates to:
  /// **'Loop background audio'**
  String get quickLoopBackground;

  /// No description provided for @quickLoopBackgroundHelp.
  ///
  /// In en, this message translates to:
  /// **'When off, the background plays once and the main audio continues on its own.'**
  String get quickLoopBackgroundHelp;

  /// No description provided for @quickChooseBackground.
  ///
  /// In en, this message translates to:
  /// **'Choose a custom background audio file first.'**
  String get quickChooseBackground;

  /// No description provided for @quickBackgroundOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open that background audio file.'**
  String get quickBackgroundOpenFailed;

  /// No description provided for @quickBackgroundUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The selected background audio is unavailable. Choose it again.'**
  String get quickBackgroundUnavailable;

  /// No description provided for @helpQuickCustomBackground.
  ///
  /// In en, this message translates to:
  /// **'In Background sound, use Presets for built-in sounds, Library for a saved track, or Choose file to open a WAV, FLAC, MP3 or M4A from the system picker. It is a separate stereo audio layer, not a replacement for the Focus bed. Loop background audio is on by default; turn it off to let the background end while the main audio continues. Clear or choose another file before starting. Files chosen directly are used temporarily unless explicitly saved as a favorite. Both source and background levels remain independently adjustable. The custom background name is shown only in the app player; system playback controls and notifications show the generic background label. Compatible OGG files are also accepted on Android and Linux. M4A and OGG are decoded locally to temporary WAV files; they may need more storage.'**
  String get helpQuickCustomBackground;

  /// No description provided for @quickRealtimeBed.
  ///
  /// In en, this message translates to:
  /// **'Generate live'**
  String get quickRealtimeBed;

  /// No description provided for @helpQuickRealtimeBed.
  ///
  /// In en, this message translates to:
  /// **'If Generate live appears, Quick Play can synthesize this bed on your device without downloading it. The live choice is temporary. To save a favorite, use the downloaded version.'**
  String get helpQuickRealtimeBed;

  /// No description provided for @quickFocusBedVolume.
  ///
  /// In en, this message translates to:
  /// **'Focus bed level'**
  String get quickFocusBedVolume;

  /// No description provided for @quickSourceVolume.
  ///
  /// In en, this message translates to:
  /// **'Source audio level'**
  String get quickSourceVolume;

  /// No description provided for @helpQuickPlayLevels.
  ///
  /// In en, this message translates to:
  /// **'Adjust the Focus bed (or source audio) level independently of the background, from 0% to 100%. With a background selected, both levels remain available in Now playing. The source starts at 100% for each new Quick Play setup. Volume controls the whole mix; lowering the source keeps its stereo balance and does not boost the background. Ordinary Quick Play does not save a session or include these temporary levels in backups unless you explicitly save a favorite. Remove the background to play your source at its usual full level.'**
  String get helpQuickPlayLevels;

  /// No description provided for @quickDuration.
  ///
  /// In en, this message translates to:
  /// **'Play for a duration'**
  String get quickDuration;

  /// No description provided for @quickUntilStopped.
  ///
  /// In en, this message translates to:
  /// **'Until stopped'**
  String get quickUntilStopped;

  /// No description provided for @quickEndAt.
  ///
  /// In en, this message translates to:
  /// **'End at a time'**
  String get quickEndAt;

  /// No description provided for @quickPickTime.
  ///
  /// In en, this message translates to:
  /// **'Choose an end time'**
  String get quickPickTime;

  /// No description provided for @quickHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get quickHours;

  /// No description provided for @quickMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get quickMinutes;

  /// No description provided for @quickChooseSource.
  ///
  /// In en, this message translates to:
  /// **'Choose a Focus bed or an audio file first.'**
  String get quickChooseSource;

  /// No description provided for @quickInvalidDuration.
  ///
  /// In en, this message translates to:
  /// **'Enter a duration from 1 minute to 24 hours.'**
  String get quickInvalidDuration;

  /// No description provided for @quickInvalidEnd.
  ///
  /// In en, this message translates to:
  /// **'Choose a valid end time within the next 24 hours.'**
  String get quickInvalidEnd;

  /// No description provided for @quickStart.
  ///
  /// In en, this message translates to:
  /// **'Start playback'**
  String get quickStart;

  /// No description provided for @quickStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t start Quick Play. Check the audio and try again.'**
  String get quickStartFailed;

  /// No description provided for @quickEndsAt.
  ///
  /// In en, this message translates to:
  /// **'Ends at {time}'**
  String quickEndsAt(String time);

  /// No description provided for @quickWallTimerHelp.
  ///
  /// In en, this message translates to:
  /// **'The end time stays fixed when you pause.'**
  String get quickWallTimerHelp;

  /// No description provided for @quickPresetPicker.
  ///
  /// In en, this message translates to:
  /// **'Choose a Focus bed or Farfield preset'**
  String get quickPresetPicker;

  /// No description provided for @quickPresetSearch.
  ///
  /// In en, this message translates to:
  /// **'Search Focus and Farfield'**
  String get quickPresetSearch;

  /// No description provided for @quickPresetDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name} ({current} of {total})'**
  String quickPresetDownloading(String name, int current, int total);

  /// No description provided for @quickPresetVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying {name} ({current} of {total})…'**
  String quickPresetVerifying(String name, int current, int total);

  /// No description provided for @quickPresetDownloadMissing.
  ///
  /// In en, this message translates to:
  /// **'Download missing presets'**
  String get quickPresetDownloadMissing;

  /// No description provided for @quickPresetBatchConfirm.
  ///
  /// In en, this message translates to:
  /// **'Download {count} missing presets? About {size} left to transfer. Saved presets are skipped.'**
  String quickPresetBatchConfirm(int count, String size);

  /// No description provided for @quickPresetBatchSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {count} presets for offline use.'**
  String quickPresetBatchSaved(int count);

  /// No description provided for @quickPresetSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved for offline use: {name}'**
  String quickPresetSaved(String name);

  /// No description provided for @quickPresetQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued: {name}'**
  String quickPresetQueued(String name);

  /// No description provided for @quickPresetPaused.
  ///
  /// In en, this message translates to:
  /// **'Download paused. Start it again to resume the remaining data.'**
  String get quickPresetPaused;

  /// No description provided for @quickPresetForegroundOnly.
  ///
  /// In en, this message translates to:
  /// **'Android background downloads are unavailable right now. Keep OCF open to continue.'**
  String get quickPresetForegroundOnly;

  /// No description provided for @helpQuickPlayDownloads.
  ///
  /// In en, this message translates to:
  /// **'Use Download missing presets to see how much data remains before starting. While it downloads, you can keep browsing, play a saved preset, or leave the picker. A brief message appears when the download finishes. On Android, check the download notification if available. If interrupted, choose the preset or Download missing presets again to reuse saved files and partial downloads.'**
  String get helpQuickPlayDownloads;

  /// No description provided for @quickPresetStorageBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for storage cleanup to finish, then try again.'**
  String get quickPresetStorageBusy;

  /// No description provided for @officialSaveQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued for offline'**
  String get officialSaveQueued;

  /// No description provided for @officialSaveWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting in queue: {count}'**
  String officialSaveWaiting(int count);

  /// No description provided for @officialSaveQueuedCopy.
  ///
  /// In en, this message translates to:
  /// **'This download will wait in the queue. Once it is saved, choose Copy to folder again.'**
  String get officialSaveQueuedCopy;

  /// No description provided for @officialSavePause.
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get officialSavePause;

  /// No description provided for @officialSavePaused.
  ///
  /// In en, this message translates to:
  /// **'Download paused. Choose Keep offline again to resume.'**
  String get officialSavePaused;

  /// No description provided for @officialSaveBackgroundPaused.
  ///
  /// In en, this message translates to:
  /// **'Android paused the background download. Choose Keep offline again to resume.'**
  String get officialSaveBackgroundPaused;

  /// No description provided for @smartDownloadAudio.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name}…'**
  String smartDownloadAudio(String name);

  /// No description provided for @pfBlockOpener.
  ///
  /// In en, this message translates to:
  /// **'Opener'**
  String get pfBlockOpener;

  /// No description provided for @pfBlockSettleIn.
  ///
  /// In en, this message translates to:
  /// **'Settle in'**
  String get pfBlockSettleIn;

  /// No description provided for @pfBlockTransmutationBox.
  ///
  /// In en, this message translates to:
  /// **'Transmutation Box'**
  String get pfBlockTransmutationBox;

  /// No description provided for @pfBlockRelaxation.
  ///
  /// In en, this message translates to:
  /// **'Relaxation'**
  String get pfBlockRelaxation;

  /// No description provided for @pfBlockFocusTen.
  ///
  /// In en, this message translates to:
  /// **'Focus 10'**
  String get pfBlockFocusTen;

  /// No description provided for @pfBlockResonantTuning.
  ///
  /// In en, this message translates to:
  /// **'Resonant Tuning'**
  String get pfBlockResonantTuning;

  /// No description provided for @pfBlockGuidedPractice.
  ///
  /// In en, this message translates to:
  /// **'Guided practice'**
  String get pfBlockGuidedPractice;

  /// No description provided for @pfBlockOpenFocusEleven.
  ///
  /// In en, this message translates to:
  /// **'Open Focus 11'**
  String get pfBlockOpenFocusEleven;

  /// No description provided for @pfBlockFunctionPractice.
  ///
  /// In en, this message translates to:
  /// **'Focus 11: function practice'**
  String get pfBlockFunctionPractice;

  /// No description provided for @pfBlockReturnToFocusTen.
  ///
  /// In en, this message translates to:
  /// **'Return to Focus 10'**
  String get pfBlockReturnToFocusTen;

  /// No description provided for @pfBlockFocusTenRest.
  ///
  /// In en, this message translates to:
  /// **'Focus 10 rest'**
  String get pfBlockFocusTenRest;

  /// No description provided for @pfBlockEnterFocusTwenty.
  ///
  /// In en, this message translates to:
  /// **'Enter Focus 20'**
  String get pfBlockEnterFocusTwenty;

  /// No description provided for @pfBlockQuietRepetitions.
  ///
  /// In en, this message translates to:
  /// **'Focus 20: quiet repetitions'**
  String get pfBlockQuietRepetitions;

  /// No description provided for @pfBlockLeaveFocusTwenty.
  ///
  /// In en, this message translates to:
  /// **'Leave Focus 20'**
  String get pfBlockLeaveFocusTwenty;

  /// No description provided for @pfBlockWakingReturn.
  ///
  /// In en, this message translates to:
  /// **'Waking return'**
  String get pfBlockWakingReturn;

  /// No description provided for @pfBlockCloser.
  ///
  /// In en, this message translates to:
  /// **'Closer'**
  String get pfBlockCloser;

  /// No description provided for @pfBlockFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get pfBlockFinish;

  /// No description provided for @pfBlockPremixedPreparation.
  ///
  /// In en, this message translates to:
  /// **'Premixed preparation'**
  String get pfBlockPremixedPreparation;

  /// No description provided for @labsOpenEyesOpen.
  ///
  /// In en, this message translates to:
  /// **'Visualizer'**
  String get labsOpenEyesOpen;

  /// No description provided for @labsExitFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get labsExitFullScreen;

  /// No description provided for @labsPauseVisuals.
  ///
  /// In en, this message translates to:
  /// **'Pause visuals'**
  String get labsPauseVisuals;

  /// No description provided for @labsResumeVisuals.
  ///
  /// In en, this message translates to:
  /// **'Resume visuals'**
  String get labsResumeVisuals;

  /// No description provided for @labsReduceMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce Motion is on'**
  String get labsReduceMotion;

  /// No description provided for @labsVisualFailed.
  ///
  /// In en, this message translates to:
  /// **'Visualizer could not start. Your audio was not changed.'**
  String get labsVisualFailed;

  /// No description provided for @labsShowVisualControls.
  ///
  /// In en, this message translates to:
  /// **'Show visual controls'**
  String get labsShowVisualControls;

  /// No description provided for @labsEnterFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Open full screen'**
  String get labsEnterFullScreen;

  /// No description provided for @labsCloseVisual.
  ///
  /// In en, this message translates to:
  /// **'Close Visualizer'**
  String get labsCloseVisual;

  /// No description provided for @labsSelectPreset.
  ///
  /// In en, this message translates to:
  /// **'Choose a visual preset'**
  String get labsSelectPreset;

  /// No description provided for @labsPresetSquares.
  ///
  /// In en, this message translates to:
  /// **'Drifting squares'**
  String get labsPresetSquares;

  /// No description provided for @labsPresetOrbit.
  ///
  /// In en, this message translates to:
  /// **'Orbital glow'**
  String get labsPresetOrbit;

  /// No description provided for @labsPresetRibbons.
  ///
  /// In en, this message translates to:
  /// **'Flowing ribbons'**
  String get labsPresetRibbons;

  /// No description provided for @labsPresetRotation.
  ///
  /// In en, this message translates to:
  /// **'Automatic preset rotation'**
  String get labsPresetRotation;

  /// No description provided for @labsRotationOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get labsRotationOff;

  /// No description provided for @labsRotationSeconds.
  ///
  /// In en, this message translates to:
  /// **'Every {seconds} seconds'**
  String labsRotationSeconds(int seconds);

  /// No description provided for @offlineEditionRestoreParkedOptions.
  ///
  /// In en, this message translates to:
  /// **'Restore paused download options'**
  String get offlineEditionRestoreParkedOptions;

  /// No description provided for @offlineEditionResumeTranscripts.
  ///
  /// In en, this message translates to:
  /// **'Resume transcript download'**
  String get offlineEditionResumeTranscripts;

  /// No description provided for @offlineEditionFileActionsQueued.
  ///
  /// In en, this message translates to:
  /// **'Copy and Remove are unavailable while downloads are in the queue.'**
  String get offlineEditionFileActionsQueued;

  /// No description provided for @offlineEditionQueueSession.
  ///
  /// In en, this message translates to:
  /// **'Waiting downloads stay queued while the app is open. After restart only the active edition can resume.'**
  String get offlineEditionQueueSession;

  /// No description provided for @offlineEditionQueueAdd.
  ///
  /// In en, this message translates to:
  /// **'Queue download'**
  String get offlineEditionQueueAdd;

  /// No description provided for @backupChooseDestination.
  ///
  /// In en, this message translates to:
  /// **'Choose save location'**
  String get backupChooseDestination;

  /// No description provided for @backupChoosingDestination.
  ///
  /// In en, this message translates to:
  /// **'Opening the save picker…'**
  String get backupChoosingDestination;

  /// No description provided for @backupSavedSummary.
  ///
  /// In en, this message translates to:
  /// **'Backup contains {sessions} sessions and {takes} reusable voice takes.'**
  String backupSavedSummary(int sessions, int takes);

  /// No description provided for @backupSavedAt.
  ///
  /// In en, this message translates to:
  /// **'Saved and verified {name}. Location: {location}.'**
  String backupSavedAt(String name, String location);

  /// No description provided for @timelineBedTransitionLabel.
  ///
  /// In en, this message translates to:
  /// **'Bed transition fade'**
  String get timelineBedTransitionLabel;

  /// No description provided for @timelineBedTransitionAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get timelineBedTransitionAuto;

  /// No description provided for @timelineBedTransitionDuration.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String timelineBedTransitionDuration(double seconds);

  /// No description provided for @timelineBedTransitionHelp.
  ///
  /// In en, this message translates to:
  /// **'Blends neighboring background beds. Short blocks or limited audio can shorten the fade. Speech, Focus sweeps, and the ending stay unchanged.'**
  String get timelineBedTransitionHelp;

  /// No description provided for @helpPreviewUpdatesScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Android Preview update dialog with exact-version notes and the option to download a verified update.'**
  String get helpPreviewUpdatesScreenshot;

  /// No description provided for @helpPreviewUpdatesCheck.
  ///
  /// In en, this message translates to:
  /// **'On the GitHub Android Preview, open Settings → About OCF → App updates and tap Check now. If you installed OCF through Google Play, check for updates there instead.'**
  String get helpPreviewUpdatesCheck;

  /// No description provided for @helpPreviewUpdatesPreferences.
  ///
  /// In en, this message translates to:
  /// **'Automatic checks and update notices are separate and both start off. If enabled, checks happen about once a day when you open or return to OCF. Notices appear only inside OCF. Check now works even when both switches are off.'**
  String get helpPreviewUpdatesPreferences;

  /// No description provided for @helpPreviewUpdatesRelease.
  ///
  /// In en, this message translates to:
  /// **'The update dialog shows notes for the exact version when available. If Android has not allowed OCF Preview as an install source, the offer shows Open Android install settings before downloading. Grant or decline permission there. Return to OCF; it rechecks permission, and Check permission again is available if needed. Nothing starts automatically. Choose Download verified update when allowed to verify the compatible APK and request installation. On Android 10 or later, Save verified APK to Downloads lets you verify and save the APK instead; Open Downloads opens Files so you can tap it yourself. Android still requires your permission and confirmation. Release history and Open GitHub release remain available.'**
  String get helpPreviewUpdatesRelease;

  /// No description provided for @helpPreviewUpdatesKeepData.
  ///
  /// In en, this message translates to:
  /// **'Back up and verify your local data first. Update in place with the verified signed Preview APK. If Android will not update the existing app, stop. Do not uninstall it or clear its data. Google Play installations update through Google Play.'**
  String get helpPreviewUpdatesKeepData;

  /// No description provided for @directUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get directUpdateTitle;

  /// No description provided for @directUpdateAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatically check for updates'**
  String get directUpdateAutomatic;

  /// No description provided for @directUpdateNotifications.
  ///
  /// In en, this message translates to:
  /// **'Show update notifications'**
  String get directUpdateNotifications;

  /// No description provided for @directUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get directUpdateCheck;

  /// No description provided for @directUpdateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get directUpdateChecking;

  /// No description provided for @directUpdateCurrent.
  ///
  /// In en, this message translates to:
  /// **'No compatible update was found.'**
  String get directUpdateCurrent;

  /// No description provided for @directUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t check for updates. Try again.'**
  String get directUpdateCheckFailed;

  /// No description provided for @directUpdateLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the link.'**
  String get directUpdateLinkFailed;

  /// No description provided for @directUpdatePreferencesFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load or save update settings.'**
  String get directUpdatePreferencesFailed;

  /// No description provided for @directUpdateRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get directUpdateRetry;

  /// No description provided for @directUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update {version} is available'**
  String directUpdateAvailable(String version);

  /// No description provided for @directUpdateSize.
  ///
  /// In en, this message translates to:
  /// **'Download size: {size}'**
  String directUpdateSize(String size);

  /// No description provided for @directUpdateMiB.
  ///
  /// In en, this message translates to:
  /// **'{amount} MiB'**
  String directUpdateMiB(String amount);

  /// No description provided for @directUpdateKiB.
  ///
  /// In en, this message translates to:
  /// **'{amount} KiB'**
  String directUpdateKiB(String amount);

  /// No description provided for @directUpdateNotesMissing.
  ///
  /// In en, this message translates to:
  /// **'Release notes for this version aren’t available.'**
  String get directUpdateNotesMissing;

  /// No description provided for @directUpdateWhatsNew.
  ///
  /// In en, this message translates to:
  /// **'What’s new in {version}'**
  String directUpdateWhatsNew(String version);

  /// No description provided for @directUpdateReleaseHistory.
  ///
  /// In en, this message translates to:
  /// **'Release history on GitHub'**
  String get directUpdateReleaseHistory;

  /// No description provided for @directUpdateRelease.
  ///
  /// In en, this message translates to:
  /// **'Open GitHub release'**
  String get directUpdateRelease;

  /// No description provided for @directUpdateClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get directUpdateClose;

  /// No description provided for @directUpdateOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach GitHub. Check your connection and try again.'**
  String get directUpdateOffline;

  /// No description provided for @directUpdateRateLimited.
  ///
  /// In en, this message translates to:
  /// **'GitHub is limiting update checks right now. Try again later.'**
  String get directUpdateRateLimited;

  /// No description provided for @directInstallStart.
  ///
  /// In en, this message translates to:
  /// **'Download verified update'**
  String get directInstallStart;

  /// No description provided for @directInstallCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get directInstallCancel;

  /// No description provided for @directInstallCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get directInstallCancelling;

  /// No description provided for @directInstallVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying the downloaded APK…'**
  String get directInstallVerifying;

  /// No description provided for @directInstallDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading update… {percent}'**
  String directInstallDownloading(String percent);

  /// No description provided for @directInstallConfirmAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android will ask you to confirm the update. You can cancel there.'**
  String get directInstallConfirmAndroid;

  /// No description provided for @directInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t prepare this update. Try again or open its GitHub release.'**
  String get directInstallFailed;

  /// No description provided for @directInstallNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Android has not approved OCF Preview as an install source. Nothing was installed. You can open the GitHub release instead.'**
  String get directInstallNotAllowed;

  /// No description provided for @directInstallSaveDownloads.
  ///
  /// In en, this message translates to:
  /// **'Save verified APK to Downloads'**
  String get directInstallSaveDownloads;

  /// No description provided for @directInstallSavedDownloads.
  ///
  /// In en, this message translates to:
  /// **'Verified APK saved to Downloads. Open Downloads in Files and tap the APK to request the update. Android still requires your confirmation.'**
  String get directInstallSavedDownloads;

  /// No description provided for @directInstallOpenDownloads.
  ///
  /// In en, this message translates to:
  /// **'Open Downloads'**
  String get directInstallOpenDownloads;

  /// No description provided for @directInstallDownloadsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open Downloads. Open the Files app and choose Downloads.'**
  String get directInstallDownloadsFailed;

  /// No description provided for @directInstallCheckingPermission.
  ///
  /// In en, this message translates to:
  /// **'Checking Android install permission…'**
  String get directInstallCheckingPermission;

  /// No description provided for @directInstallCheckPermission.
  ///
  /// In en, this message translates to:
  /// **'Check permission again'**
  String get directInstallCheckPermission;

  /// No description provided for @directInstallPermissionHint.
  ///
  /// In en, this message translates to:
  /// **'In Android settings, allow installs from this source, then return here. Android will still ask you to confirm the update.'**
  String get directInstallPermissionHint;

  /// No description provided for @directInstallOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Android install settings'**
  String get directInstallOpenSettings;

  /// No description provided for @directInstallSourceReady.
  ///
  /// In en, this message translates to:
  /// **'Android now allows OCF Preview to request installation. Tap Download verified update to continue.'**
  String get directInstallSourceReady;

  /// No description provided for @directInstallSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open Android install settings. You can open the GitHub release instead.'**
  String get directInstallSettingsFailed;

  /// No description provided for @directInstallInvalid.
  ///
  /// In en, this message translates to:
  /// **'The package did not pass verification. Nothing was installed.'**
  String get directInstallInvalid;

  /// No description provided for @directInstallCancelled.
  ///
  /// In en, this message translates to:
  /// **'Update download cancelled.'**
  String get directInstallCancelled;

  /// No description provided for @linuxUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for GitHub preview updates'**
  String get linuxUpdateCheck;

  /// No description provided for @linuxUpdateNone.
  ///
  /// In en, this message translates to:
  /// **'No newer compatible GitHub Debian preview was found.'**
  String get linuxUpdateNone;

  /// No description provided for @linuxUpdateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check GitHub for updates. Try again later.'**
  String get linuxUpdateUnavailable;

  /// No description provided for @linuxUpdatePrompt.
  ///
  /// In en, this message translates to:
  /// **'Download {tag}?'**
  String linuxUpdatePrompt(String tag);

  /// No description provided for @linuxUpdateExplain.
  ///
  /// In en, this message translates to:
  /// **'OCF will download {bytes} bytes from GitHub, verify the Debian package, and ask your system installer to open it. GitHub checksums are not independent signatures. Your operating system controls authorization. OCF does not authorize or install the update.'**
  String linuxUpdateExplain(String bytes);

  /// No description provided for @linuxUpdateCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get linuxUpdateCancel;

  /// No description provided for @linuxUpdateDownload.
  ///
  /// In en, this message translates to:
  /// **'Download and open installer'**
  String get linuxUpdateDownload;

  /// No description provided for @linuxUpdateSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to the system handler. Finish in your package installer; OCF has not verified installation.'**
  String get linuxUpdateSent;

  /// No description provided for @linuxUpdateFallback.
  ///
  /// In en, this message translates to:
  /// **'The system installer didn\'t open. You can open the verified file manually.'**
  String get linuxUpdateFallback;

  /// No description provided for @linuxUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t stage and verify the download. Nothing went to the installer. Open the exact GitHub release for a manual download.'**
  String get linuxUpdateFailed;

  /// No description provided for @linuxUpdateNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'{tag} release notes (as published on GitHub)'**
  String linuxUpdateNotesTitle(String tag);

  /// No description provided for @linuxUpdateClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get linuxUpdateClose;

  /// No description provided for @linuxUpdateVersion.
  ///
  /// In en, this message translates to:
  /// **'{tag} • {bytes} bytes'**
  String linuxUpdateVersion(String tag, String bytes);

  /// No description provided for @linuxUpdateNotes.
  ///
  /// In en, this message translates to:
  /// **'Read exact release notes'**
  String get linuxUpdateNotes;

  /// No description provided for @linuxUpdateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install this GitHub preview'**
  String get linuxUpdateInstall;

  /// No description provided for @linuxUpdateGitHub.
  ///
  /// In en, this message translates to:
  /// **'Open exact release on GitHub'**
  String get linuxUpdateGitHub;

  /// No description provided for @linuxUpdateCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy verified package path'**
  String get linuxUpdateCopy;

  /// No description provided for @linuxUpdateUseFile.
  ///
  /// In en, this message translates to:
  /// **'If the installer didn\'t open, use this file with your package manager or download the release manually from GitHub.'**
  String get linuxUpdateUseFile;

  /// No description provided for @linuxUpdateHeld.
  ///
  /// In en, this message translates to:
  /// **'A verified download is already reserved for this login. Use the existing file if you still have its path, or download manually from GitHub. Signing out clears the temporary download.'**
  String get linuxUpdateHeld;

  /// No description provided for @linuxUpdateCleanup.
  ///
  /// In en, this message translates to:
  /// **'Remove the temporary package only after the system installer is closed. Otherwise, the copy remains in user session storage until sign-out.'**
  String get linuxUpdateCleanup;

  /// No description provided for @linuxUpdateRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove temporary package'**
  String get linuxUpdateRemove;

  /// No description provided for @linuxUpdateReopen.
  ///
  /// In en, this message translates to:
  /// **'Open verified package again'**
  String get linuxUpdateReopen;

  /// No description provided for @linuxUpdateReopenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reverify this package for the currently installed preview. Nothing went to the installer.'**
  String get linuxUpdateReopenFailed;

  /// No description provided for @linuxUpdateRemoveFailure.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove the temporary package. It remains available for this login.'**
  String get linuxUpdateRemoveFailure;

  /// No description provided for @timelineBlockClock.
  ///
  /// In en, this message translates to:
  /// **'In {start} · Out {end} · {duration} long'**
  String timelineBlockClock(String start, String end, String duration);

  /// No description provided for @timelineBlockDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration {duration}'**
  String timelineBlockDuration(String duration);

  /// No description provided for @timelineSilentBlockHint.
  ///
  /// In en, this message translates to:
  /// **'With no audio selected, this is a timed silent block.'**
  String get timelineSilentBlockHint;

  /// No description provided for @timelineBackgroundLabel.
  ///
  /// In en, this message translates to:
  /// **'Continuous background sound'**
  String get timelineBackgroundLabel;

  /// No description provided for @timelineBackgroundOff.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get timelineBackgroundOff;

  /// No description provided for @timelineBackgroundWhite.
  ///
  /// In en, this message translates to:
  /// **'White noise'**
  String get timelineBackgroundWhite;

  /// No description provided for @timelineBackgroundPink.
  ///
  /// In en, this message translates to:
  /// **'Pink noise'**
  String get timelineBackgroundPink;

  /// No description provided for @timelineBackgroundBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown noise'**
  String get timelineBackgroundBrown;

  /// No description provided for @timelineBackgroundHelp.
  ///
  /// In en, this message translates to:
  /// **'Plays underneath the entire timeline, including timed blocks with no audio.'**
  String get timelineBackgroundHelp;

  /// No description provided for @timelineCueLabel.
  ///
  /// In en, this message translates to:
  /// **'Block transition sound'**
  String get timelineCueLabel;

  /// No description provided for @timelineCueOff.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get timelineCueOff;

  /// No description provided for @timelineCueChime.
  ///
  /// In en, this message translates to:
  /// **'Gentle chime'**
  String get timelineCueChime;

  /// No description provided for @timelineCueGong.
  ///
  /// In en, this message translates to:
  /// **'Soft gong'**
  String get timelineCueGong;

  /// No description provided for @timelineCueHelp.
  ///
  /// In en, this message translates to:
  /// **'Sounds when the next block starts to fade in, or at its In time if there is no early fade. No sound at initial playback. Seeking into a sound skips its remainder.'**
  String get timelineCueHelp;

  /// No description provided for @timelineCueTimingHint.
  ///
  /// In en, this message translates to:
  /// **'Transition sound follows the actual bed join, which can start before In.'**
  String get timelineCueTimingHint;

  /// No description provided for @timelineMixEngineUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This audio engine does not support silent blocks, background sounds, or transition sounds.'**
  String get timelineMixEngineUnsupported;

  /// No description provided for @timelineOptionalSounds.
  ///
  /// In en, this message translates to:
  /// **'Optional timeline sounds'**
  String get timelineOptionalSounds;

  /// No description provided for @helpTimelineSounds.
  ///
  /// In en, this message translates to:
  /// **'In Create → Timeline → Optional timeline sounds, add continuous white, pink, or brown noise, slow stereo-sweeping pink noise, rain, or ocean surf and choose a chime or gong for transitions. Both are optional and off by default. To make a timed silent block, set a fixed duration and leave the bed and voice empty. If you turn on a continuous background sound, it keeps playing during that block. Rain and ocean use the same bundled sounds as Quick Play and work offline. Bed transition fade blends adjacent backgrounds; Auto keeps the previous fade and short blocks or limited audio can shorten longer fades. Speech, Focus sweeps and the ending stay unchanged. Field recordings (stereo rain and ocean; mono sea) are separate from synthetic rain and ocean. Find creator and CC0 credits in Settings → Open-source licenses. Choose Library, Presets or Choose file for the continuous background; custom files are copied into the Library for the saved timeline. Voice clips accept narration or affirmations, and building-block beds offer official Focus presets.'**
  String get helpTimelineSounds;

  /// No description provided for @helpTimelineClock.
  ///
  /// In en, this message translates to:
  /// **'In and Out show the logical block clock. The transition sound can begin before In if the next bed fades in early. It is not played when the timeline first starts, and seeking into a cue skips the rest of that cue. Playback and FLAC use the same mix.'**
  String get helpTimelineClock;

  /// No description provided for @winUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for Windows updates'**
  String get winUpdateCheck;

  /// No description provided for @winUpdateNone.
  ///
  /// In en, this message translates to:
  /// **'No newer Windows setup is available.'**
  String get winUpdateNone;

  /// No description provided for @winUpdateError.
  ///
  /// In en, this message translates to:
  /// **'Could not verify the Windows update. Try again or visit the official releases page.'**
  String get winUpdateError;

  /// No description provided for @winUpdateDownload.
  ///
  /// In en, this message translates to:
  /// **'Download setup'**
  String get winUpdateDownload;

  /// No description provided for @winUpdateCopyInstaller.
  ///
  /// In en, this message translates to:
  /// **'Copy installer path'**
  String get winUpdateCopyInstaller;

  /// No description provided for @winUpdatePathCopied.
  ///
  /// In en, this message translates to:
  /// **'Installer path copied. Open it in File Explorer and follow Windows prompts.'**
  String get winUpdatePathCopied;

  /// No description provided for @winUpdateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Windows. Check the taskbar for a security or Setup prompt and review it there. You can dismiss this dialog and keep using OCF while Windows responds. Do not open a second copy.'**
  String get winUpdateWaiting;

  /// No description provided for @winUpdateOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Windows setup'**
  String get winUpdateOpen;

  /// No description provided for @winUpdateUnsigned.
  ///
  /// In en, this message translates to:
  /// **'This installer is unsigned. Its download was checked against the SHA-256 published on GitHub; this is not a publisher signature. Windows may show a security warning. Save your work, then close OCF normally when setup asks. Nothing closes automatically.'**
  String get winUpdateUnsigned;

  /// No description provided for @winUpdateNotes.
  ///
  /// In en, this message translates to:
  /// **'What’s new in {version}'**
  String winUpdateNotes(String version);

  /// No description provided for @winUpdateVersion.
  ///
  /// In en, this message translates to:
  /// **'Windows update {version}'**
  String winUpdateVersion(String version);

  /// No description provided for @winUpdateHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Windows Setup updates'**
  String get winUpdateHelpTitle;

  /// No description provided for @winUpdateHelpCheck.
  ///
  /// In en, this message translates to:
  /// **'In the per-user Windows Setup edition, open Settings → About OCF → Check for Windows updates. Choose whether to download a newer setup. Nothing checks or downloads automatically. Portable ZIP and store editions update through their own channels.'**
  String get winUpdateHelpCheck;

  /// No description provided for @winUpdateHelpConsent.
  ///
  /// In en, this message translates to:
  /// **'After the download is checked, choose whether to open Setup. The installer is unsigned and Windows may warn you. Save your work and close OCF normally if Setup asks. Cancel if you want to keep using your current version.'**
  String get winUpdateHelpConsent;

  /// No description provided for @winUpdateOpenNotes.
  ///
  /// In en, this message translates to:
  /// **'Open release notes'**
  String get winUpdateOpenNotes;

  /// No description provided for @translationReportReport.
  ///
  /// In en, this message translates to:
  /// **'Report a translation problem'**
  String get translationReportReport;

  /// No description provided for @translationReportLabel.
  ///
  /// In en, this message translates to:
  /// **'Provisional community translation'**
  String get translationReportLabel;

  /// No description provided for @translationReportDraftButton.
  ///
  /// In en, this message translates to:
  /// **'Open email draft'**
  String get translationReportDraftButton;

  /// No description provided for @translationReportDiscordButton.
  ///
  /// In en, this message translates to:
  /// **'Open official OCF Discord'**
  String get translationReportDiscordButton;

  /// No description provided for @translationReportCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Copy template'**
  String get translationReportCopyButton;

  /// No description provided for @translationReportPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Review the template and add your correction in your email or on Discord. The app sends nothing.'**
  String get translationReportPrivacy;

  /// No description provided for @translationReportEmailFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not open email. You can copy the template.'**
  String get translationReportEmailFailure;

  /// No description provided for @translationReportDiscordFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not open Discord. You can copy the link shown here.'**
  String get translationReportDiscordFailure;

  /// No description provided for @translationReportCopied.
  ///
  /// In en, this message translates to:
  /// **'Template copied.'**
  String get translationReportCopied;

  /// No description provided for @translationReportCopyFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the template. You can select the text.'**
  String get translationReportCopyFailure;

  /// No description provided for @translationReportLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get translationReportLanguage;

  /// No description provided for @translationReportReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get translationReportReference;

  /// No description provided for @translationReportSurface.
  ///
  /// In en, this message translates to:
  /// **'Surface'**
  String get translationReportSurface;

  /// No description provided for @translationReportVersion.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get translationReportVersion;

  /// No description provided for @translationReportUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get translationReportUnknown;

  /// No description provided for @translationReportCorrection.
  ///
  /// In en, this message translates to:
  /// **'Suggested correction'**
  String get translationReportCorrection;

  /// No description provided for @labsVisualSource.
  ///
  /// In en, this message translates to:
  /// **'Visual source'**
  String get labsVisualSource;

  /// No description provided for @labsVisualSourceAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio (default)'**
  String get labsVisualSourceAudio;

  /// No description provided for @labsVisualSourceIndependent.
  ///
  /// In en, this message translates to:
  /// **'Independent signal (silent, not Focus-linked)'**
  String get labsVisualSourceIndependent;

  /// No description provided for @labsVisualSourceFlow.
  ///
  /// In en, this message translates to:
  /// **'Smooth flow (silent)'**
  String get labsVisualSourceFlow;

  /// No description provided for @labsVisualSourceReference.
  ///
  /// In en, this message translates to:
  /// **'Focus profile reference (slow, not phase-synced)'**
  String get labsVisualSourceReference;

  /// No description provided for @labsVisualSourceMeasured.
  ///
  /// In en, this message translates to:
  /// **'Measured stereo (experimental)'**
  String get labsVisualSourceMeasured;

  /// No description provided for @labsMeasuredUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Measured analysis is unavailable on this build.'**
  String get labsMeasuredUnavailable;

  /// No description provided for @labsMeasuredWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for four seconds of continuous stereo audio…'**
  String get labsMeasuredWaiting;

  /// No description provided for @labsMeasuredAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'Uncertain stereo measurement. No measured layer is used.'**
  String get labsMeasuredAmbiguous;

  /// No description provided for @labsMeasuredMultiple.
  ///
  /// In en, this message translates to:
  /// **'Several distinct stereo pairs were measured. Choose a layer to follow.'**
  String get labsMeasuredMultiple;

  /// No description provided for @labsMeasuredLayerLost.
  ///
  /// In en, this message translates to:
  /// **'The selected layer is no longer reliable. Choose a layer again when available.'**
  String get labsMeasuredLayerLost;

  /// No description provided for @labsMeasuredChooseLayer.
  ///
  /// In en, this message translates to:
  /// **'Choose measured layer'**
  String get labsMeasuredChooseLayer;

  /// No description provided for @labsMeasuredFallback.
  ///
  /// In en, this message translates to:
  /// **'Independent visual motion (not measured or Focus-linked).'**
  String get labsMeasuredFallback;

  /// No description provided for @labsMeasuredNoSignal.
  ///
  /// In en, this message translates to:
  /// **'No reliable stereo pair was measured.'**
  String get labsMeasuredNoSignal;

  /// No description provided for @labsMeasuredCandidate.
  ///
  /// In en, this message translates to:
  /// **'Candidate: left {left} Hz, right {right} Hz, difference {difference} Hz.'**
  String labsMeasuredCandidate(String left, String right, String difference);

  /// No description provided for @labsMeasuredModulation.
  ///
  /// In en, this message translates to:
  /// **'Possible amplitude modulation: {rate} Hz.'**
  String labsMeasuredModulation(String rate);

  /// No description provided for @playbackEffectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio effect detected'**
  String get playbackEffectsTitle;

  /// No description provided for @playbackEffectsSpatial.
  ///
  /// In en, this message translates to:
  /// **'Spatial Audio is on for this output.'**
  String get playbackEffectsSpatial;

  /// No description provided for @playbackEffectsMono.
  ///
  /// In en, this message translates to:
  /// **'Mono Audio is on.'**
  String get playbackEffectsMono;

  /// No description provided for @playbackEffectsRecommendation.
  ///
  /// In en, this message translates to:
  /// **'For OCF, turn these effects off to preserve the original left and right channels.'**
  String get playbackEffectsRecommendation;

  /// No description provided for @playbackEffectsContinue.
  ///
  /// In en, this message translates to:
  /// **'Play anyway'**
  String get playbackEffectsContinue;

  /// No description provided for @shellNativeAudioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Native audio is unavailable on this build.'**
  String get shellNativeAudioUnavailable;

  /// No description provided for @shellWelcomeChoiceNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Could not save your choice. Try again.'**
  String get shellWelcomeChoiceNotSaved;

  /// No description provided for @shellPersonalLearnedWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save learned progress for this function.'**
  String get shellPersonalLearnedWriteFailed;

  /// No description provided for @shellOfficialLearnedWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not mark the completed recording learned locally.'**
  String get shellOfficialLearnedWriteFailed;

  /// No description provided for @shellStorageInUse.
  ///
  /// In en, this message translates to:
  /// **'OCF storage is already open in another window. Use that window or close it first.'**
  String get shellStorageInUse;

  /// No description provided for @shellStorageOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Local audio storage could not be opened.'**
  String get shellStorageOpenFailed;

  /// No description provided for @shellDataLocationUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The app data location record is unreadable.'**
  String get shellDataLocationUnreadable;

  /// No description provided for @shellDataFolderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'App data folder unavailable: {path}. Reconnect its drive and restart OCF.'**
  String shellDataFolderUnavailable(String path);

  /// No description provided for @shellDataFolderCopied.
  ///
  /// In en, this message translates to:
  /// **'App data copied. Your previous folder was kept at {path}.'**
  String shellDataFolderCopied(String path);

  /// No description provided for @shellDataFolderSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not switch app data folders. OCF is still using {path}. Check the destination and restart, or cancel the change.'**
  String shellDataFolderSwitchFailed(String path);

  /// No description provided for @practiceCategoryLettingGo.
  ///
  /// In en, this message translates to:
  /// **'Letting go & beliefs'**
  String get practiceCategoryLettingGo;

  /// No description provided for @practiceCategorySelfKindness.
  ///
  /// In en, this message translates to:
  /// **'Self-kindness & body respect'**
  String get practiceCategorySelfKindness;

  /// No description provided for @practiceCategoryConfidence.
  ///
  /// In en, this message translates to:
  /// **'Confidence & boundaries'**
  String get practiceCategoryConfidence;

  /// No description provided for @practiceCategoryCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm & steadiness'**
  String get practiceCategoryCalm;

  /// No description provided for @practiceCategoryPurpose.
  ///
  /// In en, this message translates to:
  /// **'Purpose & values'**
  String get practiceCategoryPurpose;

  /// No description provided for @practiceCategoryGratitude.
  ///
  /// In en, this message translates to:
  /// **'Gratitude & opportunity'**
  String get practiceCategoryGratitude;

  /// No description provided for @practiceCategoryConnection.
  ///
  /// In en, this message translates to:
  /// **'Love & friendship'**
  String get practiceCategoryConnection;

  /// No description provided for @practiceCategoryCreativity.
  ///
  /// In en, this message translates to:
  /// **'Creativity'**
  String get practiceCategoryCreativity;

  /// No description provided for @practiceCategoryFollowThrough.
  ///
  /// In en, this message translates to:
  /// **'Motivation & follow-through'**
  String get practiceCategoryFollowThrough;

  /// No description provided for @practiceCategoryLearning.
  ///
  /// In en, this message translates to:
  /// **'Learning & focus'**
  String get practiceCategoryLearning;

  /// No description provided for @practiceCategoryWork.
  ///
  /// In en, this message translates to:
  /// **'Work & teamwork'**
  String get practiceCategoryWork;

  /// No description provided for @practiceCategoryPerspective.
  ///
  /// In en, this message translates to:
  /// **'Perspective & everyday choices'**
  String get practiceCategoryPerspective;

  /// No description provided for @prInvalidDraft.
  ///
  /// In en, this message translates to:
  /// **'Enter an affirmation from 1 to 500 characters and a valid category.'**
  String get prInvalidDraft;

  /// No description provided for @prLibraryFull.
  ///
  /// In en, this message translates to:
  /// **'The personal affirmation library is full.'**
  String get prLibraryFull;

  /// No description provided for @prNoLongerExists.
  ///
  /// In en, this message translates to:
  /// **'This affirmation no longer exists.'**
  String get prNoLongerExists;

  /// No description provided for @prSavedDataUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Saved website data is unreadable; nothing changed.'**
  String get prSavedDataUnreadable;

  /// No description provided for @prSavedLibraryLimit.
  ///
  /// In en, this message translates to:
  /// **'The saved website library has reached its size limit.'**
  String get prSavedLibraryLimit;

  /// No description provided for @mrRoutineChanged.
  ///
  /// In en, this message translates to:
  /// **'Your routine changed elsewhere. Reopen the editor before saving.'**
  String get mrRoutineChanged;

  /// No description provided for @mrAffirmationsChanged.
  ///
  /// In en, this message translates to:
  /// **'Your morning affirmations changed elsewhere. Reopen the editor before saving.'**
  String get mrAffirmationsChanged;

  /// No description provided for @atSavedNotPinned.
  ///
  /// In en, this message translates to:
  /// **'Track saved, but it could not be pinned. You can add it from My Morning.'**
  String get atSavedNotPinned;

  /// No description provided for @atChooseAffirmationRecording.
  ///
  /// In en, this message translates to:
  /// **'Choose an affirmation recording.'**
  String get atChooseAffirmationRecording;

  /// No description provided for @atChooseSoundBed.
  ///
  /// In en, this message translates to:
  /// **'Choose a sound bed or ambience recording.'**
  String get atChooseSoundBed;

  /// No description provided for @atRestoreMissingAudio.
  ///
  /// In en, this message translates to:
  /// **'Restore the missing audio before saving this session.'**
  String get atRestoreMissingAudio;

  /// No description provided for @atIdenticalSession.
  ///
  /// In en, this message translates to:
  /// **'An identical saved session already exists. No sessions or shortcuts were changed.'**
  String get atIdenticalSession;

  /// No description provided for @atRecipeTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This session recipe is too large.'**
  String get atRecipeTooLarge;

  /// No description provided for @atSessionStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Saved session storage is unavailable.'**
  String get atSessionStorageUnavailable;

  /// No description provided for @atAddBlockBeforeSave.
  ///
  /// In en, this message translates to:
  /// **'Add a block before saving this session.'**
  String get atAddBlockBeforeSave;

  /// No description provided for @timelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Session timeline'**
  String get timelineTitle;

  /// No description provided for @timelineDefaultName.
  ///
  /// In en, this message translates to:
  /// **'My timeline'**
  String get timelineDefaultName;

  /// No description provided for @timelineChangedBlock.
  ///
  /// In en, this message translates to:
  /// **'This block changed. Go back to Library and check the recording again.'**
  String get timelineChangedBlock;

  /// No description provided for @timelineOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the saved timeline. The existing file was not changed.'**
  String get timelineOpenFailed;

  /// No description provided for @timelineNeedBlockNamed.
  ///
  /// In en, this message translates to:
  /// **'Add a block before saving a session.'**
  String get timelineNeedBlockNamed;

  /// No description provided for @timelineUpdated.
  ///
  /// In en, this message translates to:
  /// **'Saved session updated.'**
  String get timelineUpdated;

  /// No description provided for @timelineNamedSaved.
  ///
  /// In en, this message translates to:
  /// **'Named session saved. Add it in My Morning when you want.'**
  String get timelineNamedSaved;

  /// No description provided for @timelineSaveNamedFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the named session. Your draft was kept.'**
  String get timelineSaveNamedFailed;

  /// No description provided for @timelineNeedBlockPlay.
  ///
  /// In en, this message translates to:
  /// **'Add a building block before playing.'**
  String get timelineNeedBlockPlay;

  /// No description provided for @timelineBlocksSaved.
  ///
  /// In en, this message translates to:
  /// **'Building blocks saved. Add them to Play order to listen.'**
  String get timelineBlocksSaved;

  /// No description provided for @timelineDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Timeline and reusable blocks saved on this device.'**
  String get timelineDraftSaved;

  /// No description provided for @timelineSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the timeline.'**
  String get timelineSaveFailed;

  /// No description provided for @timelineNeedBlockExport.
  ///
  /// In en, this message translates to:
  /// **'Add a building block before exporting.'**
  String get timelineNeedBlockExport;

  /// No description provided for @timelineCoverNamed.
  ///
  /// In en, this message translates to:
  /// **'Cover and name updated. Use Save changes to keep them.'**
  String get timelineCoverNamed;

  /// No description provided for @timelineCoverWorking.
  ///
  /// In en, this message translates to:
  /// **'Cover and name updated. Save timeline to keep them on this device.'**
  String get timelineCoverWorking;

  /// No description provided for @timelineBlockKept.
  ///
  /// In en, this message translates to:
  /// **'Block kept in your library. Add it to Play order to listen.'**
  String get timelineBlockKept;

  /// No description provided for @timelineBrowseSaved.
  ///
  /// In en, this message translates to:
  /// **'Browse saved blocks'**
  String get timelineBrowseSaved;

  /// No description provided for @timelineVoiceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} voice clips'**
  String timelineVoiceCount(int count);

  /// No description provided for @timelineBlockAdded.
  ///
  /// In en, this message translates to:
  /// **'Added {title} to play order.'**
  String timelineBlockAdded(String title);

  /// No description provided for @timelineSetLevels.
  ///
  /// In en, this message translates to:
  /// **'Set timeline levels'**
  String get timelineSetLevels;

  /// No description provided for @timelineSetLevelsHelp.
  ///
  /// In en, this message translates to:
  /// **'Sets the same level wherever that audio is used in Play order, replacing individual levels. Premixed recordings and saved building blocks are not changed.'**
  String get timelineSetLevelsHelp;

  /// No description provided for @timelineSetBedLevel.
  ///
  /// In en, this message translates to:
  /// **'Set background bed level'**
  String get timelineSetBedLevel;

  /// No description provided for @timelineBedLevel.
  ///
  /// In en, this message translates to:
  /// **'Background bed: {number}%'**
  String timelineBedLevel(int number);

  /// No description provided for @timelineSetVoiceLevel.
  ///
  /// In en, this message translates to:
  /// **'Set voice clip level'**
  String get timelineSetVoiceLevel;

  /// No description provided for @timelineVoiceLevel.
  ///
  /// In en, this message translates to:
  /// **'Voice clips: {number}%'**
  String timelineVoiceLevel(int number);

  /// No description provided for @timelineApplyLevels.
  ///
  /// In en, this message translates to:
  /// **'Apply levels'**
  String get timelineApplyLevels;

  /// No description provided for @timelineLevelsNamed.
  ///
  /// In en, this message translates to:
  /// **'Play order levels updated. Use Save changes to keep them.'**
  String get timelineLevelsNamed;

  /// No description provided for @timelineLevelsWorking.
  ///
  /// In en, this message translates to:
  /// **'Play order levels updated. Save timeline to keep them.'**
  String get timelineLevelsWorking;

  /// No description provided for @timelineAddSavedHint.
  ///
  /// In en, this message translates to:
  /// **'Add a saved block to Play order to enable playback.'**
  String get timelineAddSavedHint;

  /// No description provided for @timelineKeepCurrent.
  ///
  /// In en, this message translates to:
  /// **'Keep as current timeline'**
  String get timelineKeepCurrent;

  /// No description provided for @timelineSave.
  ///
  /// In en, this message translates to:
  /// **'Save timeline'**
  String get timelineSave;

  /// No description provided for @timelineSaveNamed.
  ///
  /// In en, this message translates to:
  /// **'Save as named session'**
  String get timelineSaveNamed;

  /// No description provided for @timelinePlay.
  ///
  /// In en, this message translates to:
  /// **'Play timeline'**
  String get timelinePlay;

  /// No description provided for @timelineTemplate.
  ///
  /// In en, this message translates to:
  /// **'Custom based on {title}'**
  String timelineTemplate(String title);

  /// No description provided for @timelineIntro.
  ///
  /// In en, this message translates to:
  /// **'Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.'**
  String get timelineIntro;

  /// No description provided for @timelineImported.
  ///
  /// In en, this message translates to:
  /// **'Imported timeline. Play it without replacing your current draft.'**
  String get timelineImported;

  /// No description provided for @timelineCustomCopy.
  ///
  /// In en, this message translates to:
  /// **'Custom copy. It starts with this template’s blocks only. Play it without replacing your current draft.'**
  String get timelineCustomCopy;

  /// No description provided for @timelineName.
  ///
  /// In en, this message translates to:
  /// **'Timeline name'**
  String get timelineName;

  /// No description provided for @timelineLimit.
  ///
  /// In en, this message translates to:
  /// **'Overall time limit (optional)'**
  String get timelineLimit;

  /// No description provided for @timelineLimitExample.
  ///
  /// In en, this message translates to:
  /// **'For example 15:00'**
  String get timelineLimitExample;

  /// No description provided for @timelineLimitHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to play every block in full.'**
  String get timelineLimitHelp;

  /// No description provided for @timelineEnding.
  ///
  /// In en, this message translates to:
  /// **'Ending'**
  String get timelineEnding;

  /// No description provided for @timelineNoSignal.
  ///
  /// In en, this message translates to:
  /// **'No extra signal'**
  String get timelineNoSignal;

  /// No description provided for @timelineLeaveAsleep.
  ///
  /// In en, this message translates to:
  /// **'Leave asleep'**
  String get timelineLeaveAsleep;

  /// No description provided for @timelineWakingSignal.
  ///
  /// In en, this message translates to:
  /// **'Waking C1 signal'**
  String get timelineWakingSignal;

  /// No description provided for @timelineWakingTail.
  ///
  /// In en, this message translates to:
  /// **'Play waking signal for the last'**
  String get timelineWakingTail;

  /// No description provided for @timelineTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'Seconds or minutes:seconds'**
  String get timelineTimeFormat;

  /// No description provided for @timelineWakingHelp.
  ///
  /// In en, this message translates to:
  /// **'For example, 30 or 1:00. The signal fades in and out within the last playable block, without adding time. It does not add spoken instructions.'**
  String get timelineWakingHelp;

  /// No description provided for @timelineLegacyHelp.
  ///
  /// In en, this message translates to:
  /// **'This timeline already has exact timing markers. Keep them or switch to a duration from the end.'**
  String get timelineLegacyHelp;

  /// No description provided for @timelineUseLastDuration.
  ///
  /// In en, this message translates to:
  /// **'Use last-block duration instead'**
  String get timelineUseLastDuration;

  /// No description provided for @timelineWakingReturnComplete.
  ///
  /// In en, this message translates to:
  /// **'Waking return complete'**
  String get timelineWakingReturnComplete;

  /// No description provided for @timelineCloserStarts.
  ///
  /// In en, this message translates to:
  /// **'First closer word starts'**
  String get timelineCloserStarts;

  /// No description provided for @timelineCloserEnds.
  ///
  /// In en, this message translates to:
  /// **'Last closer word ends'**
  String get timelineCloserEnds;

  /// No description provided for @timelineMarkerExample.
  ///
  /// In en, this message translates to:
  /// **'For example 1:35'**
  String get timelineMarkerExample;

  /// No description provided for @timelinePortability.
  ///
  /// In en, this message translates to:
  /// **'Export timeline or choose cover'**
  String get timelinePortability;

  /// No description provided for @timelineOrder.
  ///
  /// In en, this message translates to:
  /// **'Play order'**
  String get timelineOrder;

  /// No description provided for @timelineNoBlocks.
  ///
  /// In en, this message translates to:
  /// **'Nothing is queued. Create a block or choose one from your library.'**
  String get timelineNoBlocks;

  /// No description provided for @timelineTotal.
  ///
  /// In en, this message translates to:
  /// **'Total before time limit: {duration}'**
  String timelineTotal(String duration);

  /// No description provided for @timelineNumberedBlock.
  ///
  /// In en, this message translates to:
  /// **'{number}. {title}'**
  String timelineNumberedBlock(int number, String title);

  /// No description provided for @timelineMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move block {number} up'**
  String timelineMoveUp(int number);

  /// No description provided for @timelineMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move block {number} down'**
  String timelineMoveDown(int number);

  /// No description provided for @timelineEditBlock.
  ///
  /// In en, this message translates to:
  /// **'Edit block {number}'**
  String timelineEditBlock(int number);

  /// No description provided for @timelineRemoveBlock.
  ///
  /// In en, this message translates to:
  /// **'Remove block {number}'**
  String timelineRemoveBlock(int number);

  /// No description provided for @timelineReusable.
  ///
  /// In en, this message translates to:
  /// **'Reusable building blocks'**
  String get timelineReusable;

  /// No description provided for @timelineSavedStay.
  ///
  /// In en, this message translates to:
  /// **'Saved blocks stay in your library until you choose one.'**
  String get timelineSavedStay;

  /// No description provided for @timelineEditsLocal.
  ///
  /// In en, this message translates to:
  /// **'Edits here do not change blocks already added to your timeline.'**
  String get timelineEditsLocal;

  /// No description provided for @timelineNewBlock.
  ///
  /// In en, this message translates to:
  /// **'New building block'**
  String get timelineNewBlock;

  /// No description provided for @timelineNoMedia.
  ///
  /// In en, this message translates to:
  /// **'Choose an official Focus bed in a new block, or add local audio to your Library.'**
  String get timelineNoMedia;

  /// No description provided for @timelineEditSaved.
  ///
  /// In en, this message translates to:
  /// **'Edit saved block {title}'**
  String timelineEditSaved(String title);

  /// No description provided for @timelineAddedNumber.
  ///
  /// In en, this message translates to:
  /// **'Added {title} as block {number}.'**
  String timelineAddedNumber(String title, int number);

  /// No description provided for @timelineAddSaved.
  ///
  /// In en, this message translates to:
  /// **'Add {title} to play order'**
  String timelineAddSaved(String title);

  /// No description provided for @timelineRemoveSaved.
  ///
  /// In en, this message translates to:
  /// **'Remove saved {title}'**
  String timelineRemoveSaved(String title);

  /// No description provided for @timelineErrorTimingMethod.
  ///
  /// In en, this message translates to:
  /// **'Choose one Waking C1 timing method.'**
  String get timelineErrorTimingMethod;

  /// No description provided for @timelineErrorMarkerOrder.
  ///
  /// In en, this message translates to:
  /// **'Put the closer after the waking return, and its last word after the closer starts.'**
  String get timelineErrorMarkerOrder;

  /// No description provided for @timelineErrorIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The timeline timing is incomplete.'**
  String get timelineErrorIncomplete;

  /// No description provided for @timelineErrorSweepLength.
  ///
  /// In en, this message translates to:
  /// **'“{title}” needs 30 seconds before the join and 4 seconds in the next block for its sweep.'**
  String timelineErrorSweepLength(String title);

  /// No description provided for @timelineErrorSweepOverlap.
  ///
  /// In en, this message translates to:
  /// **'The sweep after “{title}” overlaps another sweep or the time limit. Adjust the timeline or turn off the sweep.'**
  String timelineErrorSweepOverlap(String title);

  /// No description provided for @timelineErrorFinalExit.
  ///
  /// In en, this message translates to:
  /// **'Turn off the last block’s exit signal to leave the session asleep.'**
  String get timelineErrorFinalExit;

  /// No description provided for @timelineErrorExitSweep.
  ///
  /// In en, this message translates to:
  /// **'The exit signal in “{title}” overlaps a stereo sweep.'**
  String timelineErrorExitSweep(String title);

  /// No description provided for @timelineErrorExitWaking.
  ///
  /// In en, this message translates to:
  /// **'The exit signal in “{title}” overlaps the session’s waking return.'**
  String timelineErrorExitWaking(String title);

  /// No description provided for @timelineErrorSleepBlock.
  ///
  /// In en, this message translates to:
  /// **'The last playable block is Focus 20 sleep. Choose Leave asleep or add an awake ending.'**
  String get timelineErrorSleepBlock;

  /// No description provided for @timelineErrorWakingSweep.
  ///
  /// In en, this message translates to:
  /// **'The waking signal would overlap a stereo sweep. Shorten its duration or turn off the sweep.'**
  String get timelineErrorWakingSweep;

  /// No description provided for @timelineErrorFinalBlock.
  ///
  /// In en, this message translates to:
  /// **'Add a final block for the Waking C1 signal.'**
  String get timelineErrorFinalBlock;

  /// No description provided for @timelineErrorNeedTail.
  ///
  /// In en, this message translates to:
  /// **'Waking C1 needs 30 seconds after the last spoken word. Add or allow at least {duration} more seconds, or turn the signal off.'**
  String timelineErrorNeedTail(String duration);

  /// No description provided for @timelineErrorC1Sleep.
  ///
  /// In en, this message translates to:
  /// **'Waking C1 cannot run during or before a Focus 20 sleep block. Put the waking return after that block or choose Leave asleep.'**
  String get timelineErrorC1Sleep;

  /// No description provided for @timelineErrorC1Sweep.
  ///
  /// In en, this message translates to:
  /// **'Waking C1 overlaps a stereo sweep. Adjust the ending timing or turn off that sweep.'**
  String get timelineErrorC1Sweep;

  /// No description provided for @timelineErrorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The timeline library is too large.'**
  String get timelineErrorTooLarge;

  /// No description provided for @timelineErrorInvalid.
  ///
  /// In en, this message translates to:
  /// **'This timeline item has an invalid format.'**
  String get timelineErrorInvalid;

  /// No description provided for @timelineErrorIdentity.
  ///
  /// In en, this message translates to:
  /// **'Invalid Personal Function identity.'**
  String get timelineErrorIdentity;

  /// No description provided for @timelinePercent.
  ///
  /// In en, this message translates to:
  /// **'{number}%'**
  String timelinePercent(int number);

  /// No description provided for @timelineErrorNamedAudio.
  ///
  /// In en, this message translates to:
  /// **'Restore the missing audio before saving this session.'**
  String get timelineErrorNamedAudio;

  /// No description provided for @timelineErrorNamedCover.
  ///
  /// In en, this message translates to:
  /// **'Restore the saved cover artwork before editing this session.'**
  String get timelineErrorNamedCover;

  /// No description provided for @timelineErrorNamedSize.
  ///
  /// In en, this message translates to:
  /// **'This session recipe is too large.'**
  String get timelineErrorNamedSize;

  /// No description provided for @timelineErrorNamedIdentity.
  ///
  /// In en, this message translates to:
  /// **'Saved session does not match its ID.'**
  String get timelineErrorNamedIdentity;

  /// No description provided for @settingsLocationSemantics.
  ///
  /// In en, this message translates to:
  /// **'Location: {path}'**
  String settingsLocationSemantics(String path);

  /// No description provided for @reminderCustomEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit custom check'**
  String get reminderCustomEditTitle;

  /// No description provided for @reminderCustomEditorHelp.
  ///
  /// In en, this message translates to:
  /// **'Use a safe check you can do without force or risk. Custom text stays on this device. Android controls whether notification details show on the lock screen.'**
  String get reminderCustomEditorHelp;

  /// No description provided for @reminderCustomNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Check name'**
  String get reminderCustomNameLabel;

  /// No description provided for @reminderCustomPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'What to check'**
  String get reminderCustomPromptLabel;

  /// No description provided for @reminderCustomUse.
  ///
  /// In en, this message translates to:
  /// **'Use this check'**
  String get reminderCustomUse;

  /// No description provided for @reminderCustomInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a short name and a one-line instruction for your check.'**
  String get reminderCustomInvalid;

  /// No description provided for @backupPrepareSpaceLow.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space to prepare this backup. Free up space and try again.'**
  String get backupPrepareSpaceLow;

  /// No description provided for @backupSelectedSpaceLimit.
  ///
  /// In en, this message translates to:
  /// **'The selected backup files exceed the staging limit.'**
  String get backupSelectedSpaceLimit;

  /// No description provided for @backupPrepareSpaceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not check space to prepare this backup.'**
  String get backupPrepareSpaceUnavailable;

  /// No description provided for @backupPrepareSelectedSpaceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not check space to prepare the selected backup items.'**
  String get backupPrepareSelectedSpaceUnavailable;

  /// No description provided for @backupRestoreSpaceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not check space to restore this backup. Try this review again.'**
  String get backupRestoreSpaceUnavailable;

  /// No description provided for @backupRestoreSpaceRetry.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space to restore. Free at least {extraMiB} MiB, then retry this review. You do not need to open the backup again.'**
  String backupRestoreSpaceRetry(int extraMiB);

  /// No description provided for @workingMixSaved.
  ///
  /// In en, this message translates to:
  /// **'Mix saved on this device.'**
  String get workingMixSaved;

  /// No description provided for @workingMixTimingInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the spoken clip timing before saving.'**
  String get workingMixTimingInvalid;

  /// No description provided for @workingMixSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the mix.'**
  String get workingMixSaveFailed;

  /// No description provided for @sessionUiNeedName.
  ///
  /// In en, this message translates to:
  /// **'Enter a session name.'**
  String get sessionUiNeedName;

  /// No description provided for @sessionUiPickerFile.
  ///
  /// In en, this message translates to:
  /// **'The system picker returned an unexpected file.'**
  String get sessionUiPickerFile;

  /// No description provided for @sessionUiCoverImage.
  ///
  /// In en, this message translates to:
  /// **'Cover image'**
  String get sessionUiCoverImage;

  /// No description provided for @sessionUiCoverReady.
  ///
  /// In en, this message translates to:
  /// **'Cover ready. Apply it or include it in a session ZIP.'**
  String get sessionUiCoverReady;

  /// No description provided for @sessionUiCoverOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open that cover image.'**
  String get sessionUiCoverOpenFailed;

  /// No description provided for @sessionUiCompactExported.
  ///
  /// In en, this message translates to:
  /// **'Compact session exported: {size} instead of {fullSize}.'**
  String sessionUiCompactExported(String size, String fullSize);

  /// No description provided for @sessionUiFullExported.
  ///
  /// In en, this message translates to:
  /// **'Session exported with full sources ({size}). No verified smaller copy was available.'**
  String sessionUiFullExported(String size);

  /// No description provided for @sessionUiExported.
  ///
  /// In en, this message translates to:
  /// **'Session exported.'**
  String get sessionUiExported;

  /// No description provided for @sessionUiRestoreSources.
  ///
  /// In en, this message translates to:
  /// **'Restore every source before exporting the current session.'**
  String get sessionUiRestoreSources;

  /// No description provided for @sessionUiZipCoverFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the cover for this ZIP.'**
  String get sessionUiZipCoverFailed;

  /// No description provided for @sessionUiFileType.
  ///
  /// In en, this message translates to:
  /// **'OCF session'**
  String get sessionUiFileType;

  /// No description provided for @sessionUiExportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled.'**
  String get sessionUiExportCancelled;

  /// No description provided for @sessionUiExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish exporting the session. Check the destination and free space.'**
  String get sessionUiExportFailed;

  /// No description provided for @sessionUiAudioNeedBlock.
  ///
  /// In en, this message translates to:
  /// **'Add a block to Play order before exporting audio.'**
  String get sessionUiAudioNeedBlock;

  /// No description provided for @sessionUiCoverPrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the session cover.'**
  String get sessionUiCoverPrepareFailed;

  /// No description provided for @sessionUiFlacType.
  ///
  /// In en, this message translates to:
  /// **'FLAC audio'**
  String get sessionUiFlacType;

  /// No description provided for @sessionUiAudioCancelled.
  ///
  /// In en, this message translates to:
  /// **'Audio export cancelled.'**
  String get sessionUiAudioCancelled;

  /// No description provided for @sessionUiNameExists.
  ///
  /// In en, this message translates to:
  /// **'A file already has that name. Choose a new name.'**
  String get sessionUiNameExists;

  /// No description provided for @sessionUiFlacSaved.
  ///
  /// In en, this message translates to:
  /// **'FLAC audio saved.'**
  String get sessionUiFlacSaved;

  /// No description provided for @sessionUiAudioSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the audio.'**
  String get sessionUiAudioSaveFailed;

  /// No description provided for @sessionUiAudioExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the audio. Check the sources and free space.'**
  String get sessionUiAudioExportFailed;

  /// No description provided for @sessionUiImportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled.'**
  String get sessionUiImportCancelled;

  /// No description provided for @sessionUiChoosePack.
  ///
  /// In en, this message translates to:
  /// **'Choose a session JSON or ZIP.'**
  String get sessionUiChoosePack;

  /// No description provided for @sessionUiVerifiedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} verified audio file(s) in this session.'**
  String sessionUiVerifiedFiles(int count);

  /// No description provided for @sessionUiOrderedBlocks.
  ///
  /// In en, this message translates to:
  /// **'{count} ordered timeline blocks'**
  String sessionUiOrderedBlocks(int count);

  /// No description provided for @sessionUiImportedCover.
  ///
  /// In en, this message translates to:
  /// **'Imported session cover'**
  String get sessionUiImportedCover;

  /// No description provided for @sessionUiRelinkSources.
  ///
  /// In en, this message translates to:
  /// **'Missing sources. Add matching files in Library to relink them:'**
  String get sessionUiRelinkSources;

  /// No description provided for @sessionUiNoAutoPlay.
  ///
  /// In en, this message translates to:
  /// **'This will open the session without starting playback.'**
  String get sessionUiNoAutoPlay;

  /// No description provided for @sessionUiImport.
  ///
  /// In en, this message translates to:
  /// **'Import session'**
  String get sessionUiImport;

  /// No description provided for @sessionUiImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import this session. Nothing in your library was replaced.'**
  String get sessionUiImportFailed;

  /// No description provided for @sessionUiMixRecipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe stores your mix settings. A session ZIP carries the cover and only the audio you choose below.'**
  String get sessionUiMixRecipe;

  /// No description provided for @sessionUiTimelineRecipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe stores the play order. Include all audio below to play the ZIP offline without the original files.'**
  String get sessionUiTimelineRecipe;

  /// No description provided for @sessionUiSelectedCover.
  ///
  /// In en, this message translates to:
  /// **'Selected session cover'**
  String get sessionUiSelectedCover;

  /// No description provided for @sessionUiGeneratedCover.
  ///
  /// In en, this message translates to:
  /// **'Cover: generated from this session'**
  String get sessionUiGeneratedCover;

  /// No description provided for @sessionUiChooseCover.
  ///
  /// In en, this message translates to:
  /// **'Choose cover image'**
  String get sessionUiChooseCover;

  /// No description provided for @sessionUiWillGenerateCover.
  ///
  /// In en, this message translates to:
  /// **'This session will use a generated cover.'**
  String get sessionUiWillGenerateCover;

  /// No description provided for @sessionUiUseGeneratedCover.
  ///
  /// In en, this message translates to:
  /// **'Use generated cover'**
  String get sessionUiUseGeneratedCover;

  /// No description provided for @sessionUiApply.
  ///
  /// In en, this message translates to:
  /// **'Apply to current session'**
  String get sessionUiApply;

  /// No description provided for @sessionUiInclude.
  ///
  /// In en, this message translates to:
  /// **'Include this audio in ZIP'**
  String get sessionUiInclude;

  /// No description provided for @sessionUiPreferCompact.
  ///
  /// In en, this message translates to:
  /// **'Prefer a smaller session ZIP'**
  String get sessionUiPreferCompact;

  /// No description provided for @sessionUiCompactHelp.
  ///
  /// In en, this message translates to:
  /// **'Copy only used bed ranges when it preserves playback and saves space. Voice clips and beds that need a full loop stay intact. Leave off to include the full files.'**
  String get sessionUiCompactHelp;

  /// No description provided for @sessionUiNeedFullAudio.
  ///
  /// In en, this message translates to:
  /// **'Include all session audio to use this option.'**
  String get sessionUiNeedFullAudio;

  /// No description provided for @sessionUiExportJson.
  ///
  /// In en, this message translates to:
  /// **'Export recipe JSON'**
  String get sessionUiExportJson;

  /// No description provided for @sessionUiExportZip.
  ///
  /// In en, this message translates to:
  /// **'Export session ZIP'**
  String get sessionUiExportZip;

  /// No description provided for @sessionUiExportFlac.
  ///
  /// In en, this message translates to:
  /// **'Export combined audio (FLAC)'**
  String get sessionUiExportFlac;

  /// No description provided for @sessionUiFlacHelp.
  ///
  /// In en, this message translates to:
  /// **'One audio file with the session cover. Use a ZIP to keep the session editable.'**
  String get sessionUiFlacHelp;

  /// No description provided for @sessionUiAudioCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling audio export…'**
  String get sessionUiAudioCancelling;

  /// No description provided for @sessionUiCancelAudio.
  ///
  /// In en, this message translates to:
  /// **'Cancel audio export'**
  String get sessionUiCancelAudio;

  /// No description provided for @sessionUiOpenPack.
  ///
  /// In en, this message translates to:
  /// **'Open recipe JSON or session ZIP'**
  String get sessionUiOpenPack;

  /// No description provided for @sessionUiWorking.
  ///
  /// In en, this message translates to:
  /// **'Working on session file'**
  String get sessionUiWorking;

  /// No description provided for @sessionUiRendering.
  ///
  /// In en, this message translates to:
  /// **'Rendering combined audio'**
  String get sessionUiRendering;

  /// No description provided for @sessionUiSaveSession.
  ///
  /// In en, this message translates to:
  /// **'Save session'**
  String get sessionUiSaveSession;

  /// No description provided for @sessionUiNamedMixFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the named mix. Your draft was kept.'**
  String get sessionUiNamedMixFailed;

  /// No description provided for @sessionUiMissingToPlay.
  ///
  /// In en, this message translates to:
  /// **'Restore the missing audio to play this session.'**
  String get sessionUiMissingToPlay;

  /// No description provided for @sessionUiSavedMissing.
  ///
  /// In en, this message translates to:
  /// **'This saved session is missing.'**
  String get sessionUiSavedMissing;

  /// No description provided for @sessionUiPlayerNotReady.
  ///
  /// In en, this message translates to:
  /// **'The player is not ready. Try again in a moment.'**
  String get sessionUiPlayerNotReady;

  /// No description provided for @sessionUiNeedMixSource.
  ///
  /// In en, this message translates to:
  /// **'Add a source before saving this mix.'**
  String get sessionUiNeedMixSource;

  /// No description provided for @sessionUiProtectedImport.
  ///
  /// In en, this message translates to:
  /// **'This session has protected imported files.'**
  String get sessionUiProtectedImport;

  /// No description provided for @sessionUiUnsafeRemoval.
  ///
  /// In en, this message translates to:
  /// **'This session contains files that could not be safely removed.'**
  String get sessionUiUnsafeRemoval;

  /// No description provided for @sessionUiStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Saved session storage is unavailable.'**
  String get sessionUiStorageUnavailable;

  /// No description provided for @sessionUiRecipeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Saved session recipe is unavailable.'**
  String get sessionUiRecipeUnavailable;

  /// No description provided for @sessionUiUnsupportedRecipe.
  ///
  /// In en, this message translates to:
  /// **'Unsupported OCF session recipe.'**
  String get sessionUiUnsupportedRecipe;

  /// No description provided for @sessionUiInvalidRecipe.
  ///
  /// In en, this message translates to:
  /// **'Invalid OCF session recipe.'**
  String get sessionUiInvalidRecipe;

  /// No description provided for @sessionUiInvalidZip.
  ///
  /// In en, this message translates to:
  /// **'Invalid or unsupported OCF session ZIP.'**
  String get sessionUiInvalidZip;

  /// No description provided for @sessionUiArtworkSize.
  ///
  /// In en, this message translates to:
  /// **'Choose an image smaller than 8 MB.'**
  String get sessionUiArtworkSize;

  /// No description provided for @sessionUiArtworkType.
  ///
  /// In en, this message translates to:
  /// **'Choose a PNG or JPEG image under 8 MB.'**
  String get sessionUiArtworkType;

  /// No description provided for @sessionUiSavedMixDuplicate.
  ///
  /// In en, this message translates to:
  /// **'An identical saved mix already exists. Change the name or mix settings.'**
  String get sessionUiSavedMixDuplicate;

  /// No description provided for @mixUiRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded bed or complete recording'**
  String get mixUiRecorded;

  /// No description provided for @mixUiSpoken.
  ///
  /// In en, this message translates to:
  /// **'Spoken clip'**
  String get mixUiSpoken;

  /// No description provided for @mixUiGenerated.
  ///
  /// In en, this message translates to:
  /// **'Background sound'**
  String get mixUiGenerated;

  /// No description provided for @mixUiSource.
  ///
  /// In en, this message translates to:
  /// **'Audio source'**
  String get mixUiSource;

  /// No description provided for @mixUiLevel.
  ///
  /// In en, this message translates to:
  /// **'Layer level: {amount}'**
  String mixUiLevel(String amount);

  /// No description provided for @mixUiLevelMuted.
  ///
  /// In en, this message translates to:
  /// **'Layer level: {amount} (muted)'**
  String mixUiLevelMuted(String amount);

  /// No description provided for @mixUiLayerLevel.
  ///
  /// In en, this message translates to:
  /// **'{layer} level'**
  String mixUiLayerLevel(String layer);

  /// No description provided for @mixUiMute.
  ///
  /// In en, this message translates to:
  /// **'Mute {layer}'**
  String mixUiMute(String layer);

  /// No description provided for @mixUiUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute {layer}'**
  String mixUiUnmute(String layer);

  /// No description provided for @mixUiOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get mixUiOff;

  /// No description provided for @mixUiMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing source'**
  String get mixUiMissing;

  /// No description provided for @mixUiRepeatGap.
  ///
  /// In en, this message translates to:
  /// **'Repeat after gap'**
  String get mixUiRepeatGap;

  /// No description provided for @mixUiLoopWhole.
  ///
  /// In en, this message translates to:
  /// **'Loop whole file'**
  String get mixUiLoopWhole;

  /// No description provided for @mixUiCrossfade.
  ///
  /// In en, this message translates to:
  /// **'Crossfade ambience loop'**
  String get mixUiCrossfade;

  /// No description provided for @mixUiCrossfadeHelp.
  ///
  /// In en, this message translates to:
  /// **'Blend up to 0.2 seconds at each wrap.'**
  String get mixUiCrossfadeHelp;

  /// No description provided for @mixUiFirstClip.
  ///
  /// In en, this message translates to:
  /// **'First spoken clip after (seconds)'**
  String get mixUiFirstClip;

  /// No description provided for @mixUiGap.
  ///
  /// In en, this message translates to:
  /// **'Gap after the clip ends (seconds)'**
  String get mixUiGap;

  /// No description provided for @mixUiSecondsRange.
  ///
  /// In en, this message translates to:
  /// **'0 to 86,400 seconds'**
  String get mixUiSecondsRange;

  /// No description provided for @mixUiInvalidSeconds.
  ///
  /// In en, this message translates to:
  /// **'Enter valid seconds.'**
  String get mixUiInvalidSeconds;

  /// No description provided for @mixUiInstructions.
  ///
  /// In en, this message translates to:
  /// **'Add files above and choose a source for each layer. The background sound layer can play noise, rain or ocean surf without replacing your other layers. Complete recordings are not split into stems.'**
  String get mixUiInstructions;

  /// No description provided for @mixUiNextMix.
  ///
  /// In en, this message translates to:
  /// **'Layer levels apply to the next custom mix you play.'**
  String get mixUiNextMix;

  /// No description provided for @mixUiLiveMix.
  ///
  /// In en, this message translates to:
  /// **'Layer levels update the playing mix and your draft.'**
  String get mixUiLiveMix;

  /// No description provided for @mixUiSaveDevice.
  ///
  /// In en, this message translates to:
  /// **'Save mix on this device'**
  String get mixUiSaveDevice;

  /// No description provided for @mixUiWhite.
  ///
  /// In en, this message translates to:
  /// **'white'**
  String get mixUiWhite;

  /// No description provided for @mixUiPink.
  ///
  /// In en, this message translates to:
  /// **'pink'**
  String get mixUiPink;

  /// No description provided for @mixUiBrown.
  ///
  /// In en, this message translates to:
  /// **'brown'**
  String get mixUiBrown;

  /// No description provided for @mixUiPercent.
  ///
  /// In en, this message translates to:
  /// **'{number}%'**
  String mixUiPercent(int number);

  /// No description provided for @mixUiPercentSpoken.
  ///
  /// In en, this message translates to:
  /// **'{number} percent'**
  String mixUiPercentSpoken(int number);

  /// No description provided for @sessionUiTrimPreview.
  ///
  /// In en, this message translates to:
  /// **'Trim preview'**
  String get sessionUiTrimPreview;

  /// No description provided for @sessionUiBedChanged.
  ///
  /// In en, this message translates to:
  /// **'The selected bed or saved session changed.'**
  String get sessionUiBedChanged;

  /// No description provided for @officialEnglishRecording.
  ///
  /// In en, this message translates to:
  /// **'Official recording in English'**
  String get officialEnglishRecording;

  /// No description provided for @projectLinksSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'App source code'**
  String get projectLinksSourceLabel;

  /// No description provided for @projectLinksSourceDetails.
  ///
  /// In en, this message translates to:
  /// **'Read the code or contribute a change on GitHub.'**
  String get projectLinksSourceDetails;

  /// No description provided for @projectLinksIssuesLabel.
  ///
  /// In en, this message translates to:
  /// **'Issues and feature requests'**
  String get projectLinksIssuesLabel;

  /// No description provided for @projectLinksIssuesDetails.
  ///
  /// In en, this message translates to:
  /// **'Report a bug or discuss an improvement for the app.'**
  String get projectLinksIssuesDetails;

  /// No description provided for @projectLinksDiscordDetails.
  ///
  /// In en, this message translates to:
  /// **'Meet other listeners, ask questions, and share ideas.'**
  String get projectLinksDiscordDetails;

  /// No description provided for @projectLinksBrowserFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open a browser. Copy the link to open it yourself.'**
  String get projectLinksBrowserFailed;

  /// No description provided for @projectLinksCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied.'**
  String get projectLinksCopied;

  /// No description provided for @projectLinksCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the link. The address is shown above.'**
  String get projectLinksCopyFailed;

  /// No description provided for @projectLinksReport.
  ///
  /// In en, this message translates to:
  /// **'For a bug report, include the app version, what you expected, and what happened. Leave out private recordings and other personal information.'**
  String get projectLinksReport;

  /// No description provided for @projectLinksOpen.
  ///
  /// In en, this message translates to:
  /// **'Open {label}'**
  String projectLinksOpen(String label);

  /// No description provided for @projectLinksCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy {label} link'**
  String projectLinksCopy(String label);

  /// No description provided for @tourTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick tour'**
  String get tourTitle;

  /// No description provided for @tourGreeting.
  ///
  /// In en, this message translates to:
  /// **'Welcome to {appName}'**
  String tourGreeting(String appName);

  /// No description provided for @tourIntroduction.
  ///
  /// In en, this message translates to:
  /// **'Start with an official recording or make a session of your own. There’s no account to create.'**
  String get tourIntroduction;

  /// No description provided for @tourPlayBody.
  ///
  /// In en, this message translates to:
  /// **'Browse official recordings, open Favorites for saved recording, timeline and Quick Play shortcuts, or use Quick Play for Focus beds and your own audio, with optional looping and background sounds. Where available, open Visualizer from Now Playing. Keep offline saves a copy for later. Adjust the source and background levels independently. Choose a custom background file or one of the built-in sounds.'**
  String get tourPlayBody;

  /// No description provided for @tourLibraryBody.
  ///
  /// In en, this message translates to:
  /// **'Add WAV, FLAC, MP3 or M4A files from your device. Android and Linux also accept compatible OGG files. M4A and OGG are decoded locally into WAV and can use more storage. Reuse recordings in custom sessions or affirmations. Your imported audio and recordings stay on this device.'**
  String get tourLibraryBody;

  /// No description provided for @tourCreateBody.
  ///
  /// In en, this message translates to:
  /// **'Build a timeline with reusable blocks, optional background sounds, transition sounds, bed fades, an optional end fade, and timed silent blocks. New bed-backed blocks loop by default. Build an editable Focus journey with guided preparation, or create and share your own custom OCF function. A Personal Function template lets you record shared parts once to reuse them.'**
  String get tourCreateBody;

  /// No description provided for @tourSettingsBody.
  ///
  /// In en, this message translates to:
  /// **'Choose appearance or app language if available. Manage audio downloads, practice reminders, backups and session exports. GitHub previews can check for updates from About OCF; store installations update through their store.'**
  String get tourSettingsBody;

  /// No description provided for @diagAndroidExitInfo.
  ///
  /// In en, this message translates to:
  /// **'On Android 11 or later, report review can include recent system-reported OCF exits only since the latest opt-in. No raw traces are included.'**
  String get diagAndroidExitInfo;

  /// No description provided for @diagAndroidExitHeading.
  ///
  /// In en, this message translates to:
  /// **'Android-reported recent app exits since opt-in:'**
  String get diagAndroidExitHeading;

  /// No description provided for @diagAndroidExitNone.
  ///
  /// In en, this message translates to:
  /// **'No matching recent app exits recorded.'**
  String get diagAndroidExitNone;

  /// No description provided for @diagEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable diagnostics'**
  String get diagEnable;

  /// No description provided for @diagConsentFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the diagnostics preference. Collection is off in this session; check storage and try again.'**
  String get diagConsentFailed;

  /// No description provided for @diagConsentRevoked.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics were turned off. This report is no longer available.'**
  String get diagConsentRevoked;

  /// No description provided for @timelineEndFadeLabel.
  ///
  /// In en, this message translates to:
  /// **'End-of-timeline fade'**
  String get timelineEndFadeLabel;

  /// No description provided for @timelineEndFadeOff.
  ///
  /// In en, this message translates to:
  /// **'Off (existing ending)'**
  String get timelineEndFadeOff;

  /// No description provided for @timelineEndFadeHelp.
  ///
  /// In en, this message translates to:
  /// **'Fades the full mix at its natural end. Early time limits keep their existing fade. Leave room after waking signals, Focus sweeps and transition sounds.'**
  String get timelineEndFadeHelp;

  /// No description provided for @timelineEndFadeRange.
  ///
  /// In en, this message translates to:
  /// **'End fade must be between 1 and 300 seconds.'**
  String get timelineEndFadeRange;

  /// No description provided for @timelineEndFadeLong.
  ///
  /// In en, this message translates to:
  /// **'End fade is longer than the timeline.'**
  String get timelineEndFadeLong;

  /// No description provided for @timelineEndFadeSignalOverlap.
  ///
  /// In en, this message translates to:
  /// **'End fade overlaps a waking signal or Focus sweep. Shorten the fade or add a later block.'**
  String get timelineEndFadeSignalOverlap;

  /// No description provided for @timelineEndFadeTransitionOverlap.
  ///
  /// In en, this message translates to:
  /// **'End fade overlaps a transition sound. Shorten the fade or add a later block.'**
  String get timelineEndFadeTransitionOverlap;

  /// No description provided for @segBedMeasuredLength.
  ///
  /// In en, this message translates to:
  /// **'Included bed duration: {duration}'**
  String segBedMeasuredLength(String duration);

  /// No description provided for @segBedRemainingLength.
  ///
  /// In en, this message translates to:
  /// **'Available from the selected start: {duration}'**
  String segBedRemainingLength(String duration);

  /// No description provided for @segBedHoldLoops.
  ///
  /// In en, this message translates to:
  /// **'The hold exceeds the bed. It will loop.'**
  String get segBedHoldLoops;

  /// No description provided for @segBedHoldEnds.
  ///
  /// In en, this message translates to:
  /// **'The hold exceeds the bed. The bed will end early.'**
  String get segBedHoldEnds;

  /// No description provided for @segBedCompactExceeds.
  ///
  /// In en, this message translates to:
  /// **'This hold exceeds the included compact audio. Restore the full bed or shorten the hold as needed.'**
  String get segBedCompactExceeds;

  /// No description provided for @helpPlayFavorites.
  ///
  /// In en, this message translates to:
  /// **'On Play, open Favorites to see official recordings, saved custom timelines and Quick Play favorites together. Use a heart on the official recording or under Create → Saved sessions to add or remove a favorite. Opening a favorite reviews its details; it never starts playback or changes your working timeline. Favorites stay on this device and travel with the relevant backup categories.'**
  String get helpPlayFavorites;

  /// No description provided for @helpTelevisionTitle.
  ///
  /// In en, this message translates to:
  /// **'Android TV and Google TV'**
  String get helpTelevisionTitle;

  /// No description provided for @helpTelevisionNavigation.
  ///
  /// In en, this message translates to:
  /// **'On a compatible Android TV or Google TV device, use your remote’s arrow buttons to highlight controls and the center/select button to activate them. Up and Down move between controls; Left and Right adjust a focused volume or playback-position slider. Back returns to the previous screen. If the optional fullscreen Visualizer hides its controls, press an arrow or Select to show them.'**
  String get helpTelevisionNavigation;

  /// No description provided for @helpTelevisionStorage.
  ///
  /// In en, this message translates to:
  /// **'Use Play for official recordings and Quick Play, and Library for saved items. Download the recordings or Focus beds you want while connected, then use the saved audio offline. Some TVs have no system file picker or microphone. File import, backup file selection and recording depend on those device capabilities; saved or downloaded audio remains available for playback. Use stereo headphones or earbuds if supported by your TV, and run Stereo check before practice. An iPhone/iPad installation is not an Apple TV app.'**
  String get helpTelevisionStorage;

  /// No description provided for @helpTimelineEndFade.
  ///
  /// In en, this message translates to:
  /// **'End-of-timeline fade gently fades the full mix at natural completion. Early time limits keep their existing fade. Leave room after waking signals, Focus sweeps and transition sounds. New bed-backed blocks loop by default; the editor shows the included and available duration from the selected start, so you can decide whether to loop or let the bed end. Saved choices remain unchanged.'**
  String get helpTimelineEndFade;

  /// No description provided for @timelineLinkedEditor.
  ///
  /// In en, this message translates to:
  /// **'Linked block editor'**
  String get timelineLinkedEditor;

  /// No description provided for @timelineLinkedConvertHelp.
  ///
  /// In en, this message translates to:
  /// **'Convert this timeline to linked definitions and placements? Existing blocks stay independent; add linked uses deliberately. Nothing is saved until you save the timeline.'**
  String get timelineLinkedConvertHelp;

  /// No description provided for @timelineLinkedContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get timelineLinkedContinue;

  /// No description provided for @timelineLinkedActive.
  ///
  /// In en, this message translates to:
  /// **'Linked mode is active. Edit content, occurrence timing and joins in the linked block editor.'**
  String get timelineLinkedActive;

  /// No description provided for @timelineLinkedEditContent.
  ///
  /// In en, this message translates to:
  /// **'Edit shared content'**
  String get timelineLinkedEditContent;

  /// No description provided for @timelineLinkedSharedEdit.
  ///
  /// In en, this message translates to:
  /// **'This definition has {count} linked uses. Editing its content changes all of them; make an independent copy to edit only one.'**
  String timelineLinkedSharedEdit(int count);

  /// No description provided for @timelineLinkedCopyPreset.
  ///
  /// In en, this message translates to:
  /// **'Copy saved block definition'**
  String get timelineLinkedCopyPreset;

  /// No description provided for @timelineLinkedOrderChange.
  ///
  /// In en, this message translates to:
  /// **'Changing the play order'**
  String get timelineLinkedOrderChange;

  /// No description provided for @timelineLinkedRemoveJoins.
  ///
  /// In en, this message translates to:
  /// **'This change removes {count} joins whose placements are no longer adjacent. They will not move to another pair automatically.'**
  String timelineLinkedRemoveJoins(int count);

  /// No description provided for @timelineLinkedKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep linked arrangement'**
  String get timelineLinkedKeep;

  /// No description provided for @timelineLinkedHelp.
  ///
  /// In en, this message translates to:
  /// **'Definitions hold content. Each linked occurrence has its own length and exit signal; each adjacent pair has its own transition, fade and Focus sweep.'**
  String get timelineLinkedHelp;

  /// No description provided for @timelineLinkedDefinitions.
  ///
  /// In en, this message translates to:
  /// **'Block definitions'**
  String get timelineLinkedDefinitions;

  /// No description provided for @timelineLinkedNewDefinition.
  ///
  /// In en, this message translates to:
  /// **'New reusable definition'**
  String get timelineLinkedNewDefinition;

  /// No description provided for @timelineLinkedUses.
  ///
  /// In en, this message translates to:
  /// **'Linked uses: {count}'**
  String timelineLinkedUses(int count);

  /// No description provided for @timelineLinkedAddOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Add linked occurrence'**
  String get timelineLinkedAddOccurrence;

  /// No description provided for @timelineLinkedDeleteDefinition.
  ///
  /// In en, this message translates to:
  /// **'Delete unused definition'**
  String get timelineLinkedDeleteDefinition;

  /// No description provided for @timelineLinkedEditTiming.
  ///
  /// In en, this message translates to:
  /// **'Edit occurrence timing'**
  String get timelineLinkedEditTiming;

  /// No description provided for @timelineLinkedClone.
  ///
  /// In en, this message translates to:
  /// **'Make independent copy'**
  String get timelineLinkedClone;

  /// No description provided for @timelineLinkedJoinTo.
  ///
  /// In en, this message translates to:
  /// **'Join to {title}'**
  String timelineLinkedJoinTo(String title);

  /// No description provided for @timelineLinkedEditJoin.
  ///
  /// In en, this message translates to:
  /// **'Edit join'**
  String get timelineLinkedEditJoin;

  /// No description provided for @timelineLinkedInherit.
  ///
  /// In en, this message translates to:
  /// **'Use timeline default'**
  String get timelineLinkedInherit;

  /// No description provided for @timelineLinkedExplicitFade.
  ///
  /// In en, this message translates to:
  /// **'Specific fade length'**
  String get timelineLinkedExplicitFade;

  /// No description provided for @timelineLinkedFadeRange.
  ///
  /// In en, this message translates to:
  /// **'0.25 to 10 seconds. Auto uses the existing join behavior.'**
  String get timelineLinkedFadeRange;

  /// No description provided for @helpLinkedTimeline.
  ///
  /// In en, this message translates to:
  /// **'Open Linked block editor in Create → Timeline. Existing blocks remain independent when converted. Add linked occurrences to reuse content with different lengths, and make an independent copy before changing just one use. Joins apply only to their ordered adjacent pair; reordering may remove a join after confirmation. New bed-backed blocks loop by default; existing choices stay unchanged. Save the timeline to keep the arrangement, or export a portable session; older apps cannot read linked arrangements.'**
  String get helpLinkedTimeline;

  /// No description provided for @timelineLinkedKeepTiming.
  ///
  /// In en, this message translates to:
  /// **'Keep timing'**
  String get timelineLinkedKeepTiming;

  /// No description provided for @timelineLinkedKeepJoin.
  ///
  /// In en, this message translates to:
  /// **'Keep join'**
  String get timelineLinkedKeepJoin;

  /// No description provided for @fjFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get fjFocus;

  /// No description provided for @fjInvalidFields.
  ///
  /// In en, this message translates to:
  /// **'Correct the highlighted fields first.'**
  String get fjInvalidFields;

  /// No description provided for @fjLocalBed.
  ///
  /// In en, this message translates to:
  /// **'User-owned bed'**
  String get fjLocalBed;

  /// No description provided for @fjOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete this journey operation.'**
  String get fjOperationFailed;

  /// No description provided for @fjPreparationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare this component. Select or record local narration.'**
  String get fjPreparationFailed;

  /// No description provided for @fjInvalidTime.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid duration in seconds.'**
  String get fjInvalidTime;

  /// No description provided for @fjChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get fjChoose;

  /// No description provided for @fjPreparationChoice.
  ///
  /// In en, this message translates to:
  /// **'Preparation choice'**
  String get fjPreparationChoice;

  /// No description provided for @fjPreparationMode.
  ///
  /// In en, this message translates to:
  /// **'Preparation mode'**
  String get fjPreparationMode;

  /// No description provided for @fjGuided.
  ///
  /// In en, this message translates to:
  /// **'Guided narration'**
  String get fjGuided;

  /// No description provided for @fjSilent.
  ///
  /// In en, this message translates to:
  /// **'Silent interval'**
  String get fjSilent;

  /// No description provided for @fjResolveShared.
  ///
  /// In en, this message translates to:
  /// **'Set up exact shared narration'**
  String get fjResolveShared;

  /// No description provided for @fjSharedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No admitted shared source for this option and language. Select or record local narration.'**
  String get fjSharedUnavailable;

  /// No description provided for @fjRecordLocal.
  ///
  /// In en, this message translates to:
  /// **'Record local narration'**
  String get fjRecordLocal;

  /// No description provided for @fjNeedsNarration.
  ///
  /// In en, this message translates to:
  /// **'Choose or record narration for this component.'**
  String get fjNeedsNarration;

  /// No description provided for @fjMissingNarration.
  ///
  /// In en, this message translates to:
  /// **'Selected narration is missing'**
  String get fjMissingNarration;

  /// No description provided for @fjLocalNarration.
  ///
  /// In en, this message translates to:
  /// **'Select or replace local narration'**
  String get fjLocalNarration;

  /// No description provided for @fjGuidedDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration in seconds (blank follows narration)'**
  String get fjGuidedDuration;

  /// No description provided for @fjDurationSeconds.
  ///
  /// In en, this message translates to:
  /// **'Duration in seconds'**
  String get fjDurationSeconds;

  /// No description provided for @fjNotSaved.
  ///
  /// In en, this message translates to:
  /// **'not saved locally'**
  String get fjNotSaved;

  /// No description provided for @fjUnavailableBed.
  ///
  /// In en, this message translates to:
  /// **'Selected bed is unavailable'**
  String get fjUnavailableBed;

  /// No description provided for @fjMoveEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get fjMoveEarlier;

  /// No description provided for @fjMoveLater.
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get fjMoveLater;

  /// No description provided for @fjRemoveHold.
  ///
  /// In en, this message translates to:
  /// **'Remove hold'**
  String get fjRemoveHold;

  /// No description provided for @fjLevel.
  ///
  /// In en, this message translates to:
  /// **'Focus level'**
  String get fjLevel;

  /// No description provided for @fjSleep20.
  ///
  /// In en, this message translates to:
  /// **'Explicit Focus 20 sleep hold; no Focus bed.'**
  String get fjSleep20;

  /// No description provided for @fjNoCatalogBed.
  ///
  /// In en, this message translates to:
  /// **'No pinned bed for this level. Select a user-owned bed or change the level.'**
  String get fjNoCatalogBed;

  /// No description provided for @fjBed.
  ///
  /// In en, this message translates to:
  /// **'Exact bed or variant'**
  String get fjBed;

  /// No description provided for @fjExperimentalAccept.
  ///
  /// In en, this message translates to:
  /// **'I choose this experimental profile.'**
  String get fjExperimentalAccept;

  /// No description provided for @fjBedGain.
  ///
  /// In en, this message translates to:
  /// **'Bed volume'**
  String get fjBedGain;

  /// No description provided for @fjSweep.
  ///
  /// In en, this message translates to:
  /// **'Stereo motion to next hold'**
  String get fjSweep;

  /// No description provided for @fjSweepEligibility.
  ///
  /// In en, this message translates to:
  /// **'Optional directional stereo motion, independent of the bed. Requires sufficient transition time.'**
  String get fjSweepEligibility;

  /// No description provided for @fjHoldSeconds.
  ///
  /// In en, this message translates to:
  /// **'Hold duration in seconds'**
  String get fjHoldSeconds;

  /// No description provided for @fjLimit.
  ///
  /// In en, this message translates to:
  /// **'Overall limit in seconds (zero uses full journey)'**
  String get fjLimit;

  /// No description provided for @fjFade.
  ///
  /// In en, this message translates to:
  /// **'Bed transition seconds (blank uses Auto)'**
  String get fjFade;

  /// No description provided for @fjBackground.
  ///
  /// In en, this message translates to:
  /// **'Background ambience'**
  String get fjBackground;

  /// No description provided for @fjNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get fjNone;

  /// No description provided for @fjTransitionCue.
  ///
  /// In en, this message translates to:
  /// **'Transition onset cue'**
  String get fjTransitionCue;

  /// No description provided for @fjEnding.
  ///
  /// In en, this message translates to:
  /// **'Ending'**
  String get fjEnding;

  /// No description provided for @fjEndingUnchanged.
  ///
  /// In en, this message translates to:
  /// **'No added waking signal'**
  String get fjEndingUnchanged;

  /// No description provided for @fjLeaveAsleep.
  ///
  /// In en, this message translates to:
  /// **'Leave asleep'**
  String get fjLeaveAsleep;

  /// No description provided for @fjWakeC1.
  ///
  /// In en, this message translates to:
  /// **'Wake with C1'**
  String get fjWakeC1;

  /// No description provided for @fjWakingSeconds.
  ///
  /// In en, this message translates to:
  /// **'Waking signal duration in seconds'**
  String get fjWakingSeconds;

  /// No description provided for @fjTitle.
  ///
  /// In en, this message translates to:
  /// **'Build a Focus journey'**
  String get fjTitle;

  /// No description provided for @fjName.
  ///
  /// In en, this message translates to:
  /// **'Journey name'**
  String get fjName;

  /// No description provided for @fjNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a journey name.'**
  String get fjNameRequired;

  /// No description provided for @fjPreparation.
  ///
  /// In en, this message translates to:
  /// **'Preparation'**
  String get fjPreparation;

  /// No description provided for @fjPreparationHelp.
  ///
  /// In en, this message translates to:
  /// **'Full guided preparation is the starting choice. Select actual narration or explicitly customize each component.'**
  String get fjPreparationHelp;

  /// No description provided for @fjProgression.
  ///
  /// In en, this message translates to:
  /// **'Unguided Focus progression'**
  String get fjProgression;

  /// No description provided for @fjTarget.
  ///
  /// In en, this message translates to:
  /// **'Target Focus level'**
  String get fjTarget;

  /// No description provided for @fjUseProgression.
  ///
  /// In en, this message translates to:
  /// **'Use suggested progression'**
  String get fjUseProgression;

  /// No description provided for @fjAddHold.
  ///
  /// In en, this message translates to:
  /// **'Add hold'**
  String get fjAddHold;

  /// No description provided for @fjCustomLevel.
  ///
  /// In en, this message translates to:
  /// **'User-defined hold level (1–99)'**
  String get fjCustomLevel;

  /// No description provided for @fjAddCustomHold.
  ///
  /// In en, this message translates to:
  /// **'Add user-defined hold'**
  String get fjAddCustomHold;

  /// No description provided for @fjSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save editable draft'**
  String get fjSaveDraft;

  /// No description provided for @fjReview.
  ///
  /// In en, this message translates to:
  /// **'Review journey'**
  String get fjReview;

  /// No description provided for @fjReviewReady.
  ///
  /// In en, this message translates to:
  /// **'Reviewed timeline is ready.'**
  String get fjReviewReady;

  /// No description provided for @fjSecondsUnit.
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get fjSecondsUnit;

  /// No description provided for @fjTotal.
  ///
  /// In en, this message translates to:
  /// **'Playable duration'**
  String get fjTotal;

  /// No description provided for @fjContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue with reviewed timeline'**
  String get fjContinue;

  /// No description provided for @fjPartBodyComfort.
  ///
  /// In en, this message translates to:
  /// **'Settle in'**
  String get fjPartBodyComfort;

  /// No description provided for @fjPartPreparation.
  ///
  /// In en, this message translates to:
  /// **'Transmutation Box'**
  String get fjPartPreparation;

  /// No description provided for @fjPartRelaxation.
  ///
  /// In en, this message translates to:
  /// **'Relaxation'**
  String get fjPartRelaxation;

  /// No description provided for @fjPartResonantTuning.
  ///
  /// In en, this message translates to:
  /// **'Resonant Tuning'**
  String get fjPartResonantTuning;

  /// No description provided for @fjPartEnergyBall.
  ///
  /// In en, this message translates to:
  /// **'Energy Ball'**
  String get fjPartEnergyBall;

  /// No description provided for @fjPartFocusTen.
  ///
  /// In en, this message translates to:
  /// **'Focus 10 entry'**
  String get fjPartFocusTen;

  /// No description provided for @fjOptionFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get fjOptionFull;

  /// No description provided for @fjOptionShort.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get fjOptionShort;

  /// No description provided for @fjOptionReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get fjOptionReminder;

  /// No description provided for @fjOptionOff.
  ///
  /// In en, this message translates to:
  /// **'Omit'**
  String get fjOptionOff;

  /// No description provided for @fjBackgroundWhite.
  ///
  /// In en, this message translates to:
  /// **'White noise'**
  String get fjBackgroundWhite;

  /// No description provided for @fjBackgroundPink.
  ///
  /// In en, this message translates to:
  /// **'Pink noise'**
  String get fjBackgroundPink;

  /// No description provided for @fjBackgroundBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown noise'**
  String get fjBackgroundBrown;

  /// No description provided for @fjBackgroundRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get fjBackgroundRain;

  /// No description provided for @fjBackgroundOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get fjBackgroundOcean;

  /// No description provided for @fjCueChime.
  ///
  /// In en, this message translates to:
  /// **'Chime'**
  String get fjCueChime;

  /// No description provided for @fjCueGong.
  ///
  /// In en, this message translates to:
  /// **'Gong'**
  String get fjCueGong;

  /// No description provided for @fjJourneysTitle.
  ///
  /// In en, this message translates to:
  /// **'Focus journeys'**
  String get fjJourneysTitle;

  /// No description provided for @fjNewJourney.
  ///
  /// In en, this message translates to:
  /// **'New Focus journey'**
  String get fjNewJourney;

  /// No description provided for @fjImportJourney.
  ///
  /// In en, this message translates to:
  /// **'Import editable journey'**
  String get fjImportJourney;

  /// No description provided for @fjExportJourney.
  ///
  /// In en, this message translates to:
  /// **'Export editable recipe'**
  String get fjExportJourney;

  /// No description provided for @fjRemoveJourney.
  ///
  /// In en, this message translates to:
  /// **'Delete saved journey'**
  String get fjRemoveJourney;

  /// No description provided for @fjConfirmRemove.
  ///
  /// In en, this message translates to:
  /// **'Delete only this editable draft? Its audio and saved timelines will remain.'**
  String get fjConfirmRemove;

  /// No description provided for @fjEmptyJourneys.
  ///
  /// In en, this message translates to:
  /// **'No editable Focus journeys saved yet.'**
  String get fjEmptyJourneys;

  /// No description provided for @fjSaveImported.
  ///
  /// In en, this message translates to:
  /// **'Save imported draft'**
  String get fjSaveImported;

  /// No description provided for @fjImportReview.
  ///
  /// In en, this message translates to:
  /// **'Review the imported preparation and Focus order. Local audio must be available and verified before review or playback.'**
  String get fjImportReview;

  /// No description provided for @fjLocalReferencesOnly.
  ///
  /// In en, this message translates to:
  /// **'The editable JSON contains choices and audio references only. It does not include audio or start playback.'**
  String get fjLocalReferencesOnly;

  /// No description provided for @fjSaved.
  ///
  /// In en, this message translates to:
  /// **'Editable journey saved.'**
  String get fjSaved;

  /// No description provided for @fjExported.
  ///
  /// In en, this message translates to:
  /// **'Editable recipe exported.'**
  String get fjExported;

  /// No description provided for @fjCancelled.
  ///
  /// In en, this message translates to:
  /// **'Operation cancelled.'**
  String get fjCancelled;

  /// No description provided for @fjInvalidRecipe.
  ///
  /// In en, this message translates to:
  /// **'Could not read or save this editable journey recipe.'**
  String get fjInvalidRecipe;

  /// No description provided for @fjSourceVerificationFailed.
  ///
  /// In en, this message translates to:
  /// **'An audio source is missing or has changed. Restore the exact local source before continuing.'**
  String get fjSourceVerificationFailed;

  /// No description provided for @fjSharedChoiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The exact shared takes are not ready. Record the missing prompts or select local narration.'**
  String get fjSharedChoiceUnavailable;

  /// No description provided for @fjReviewInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the selected local audio, exact shared takes, hold durations, transitions and ending before reviewing.'**
  String get fjReviewInvalid;

  /// No description provided for @fjMissingBed.
  ///
  /// In en, this message translates to:
  /// **'Choose the exact Focus {level} bed before playing. No fallback bed is substituted.'**
  String fjMissingBed(int level);

  /// No description provided for @fjMissingNarrationFor.
  ///
  /// In en, this message translates to:
  /// **'Choose or record actual narration for {part}, or explicitly select silence or omit it.'**
  String fjMissingNarrationFor(String part);

  /// No description provided for @fjFileType.
  ///
  /// In en, this message translates to:
  /// **'OCF Focus journey recipe'**
  String get fjFileType;

  /// No description provided for @fjCueAllJoins.
  ///
  /// In en, this message translates to:
  /// **'The selected cue sounds at timeline block joins, including preparation.'**
  String get fjCueAllJoins;

  /// No description provided for @cfTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a custom OCF function'**
  String get cfTitle;

  /// No description provided for @cfShelf.
  ///
  /// In en, this message translates to:
  /// **'Custom OCF functions'**
  String get cfShelf;

  /// No description provided for @cfNew.
  ///
  /// In en, this message translates to:
  /// **'New custom function'**
  String get cfNew;

  /// No description provided for @cfImport.
  ///
  /// In en, this message translates to:
  /// **'Import function recipe'**
  String get cfImport;

  /// No description provided for @cfExport.
  ///
  /// In en, this message translates to:
  /// **'Export function recipe'**
  String get cfExport;

  /// No description provided for @cfEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved custom functions yet.'**
  String get cfEmpty;

  /// No description provided for @cfCommunity.
  ///
  /// In en, this message translates to:
  /// **'Custom/community function, not official OCF.'**
  String get cfCommunity;

  /// No description provided for @cfTextOnly.
  ///
  /// In en, this message translates to:
  /// **'A recipe contains your exact wording and cues, not recordings, local paths, or official learning status. Review before sharing.'**
  String get cfTextOnly;

  /// No description provided for @cfSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The exact starter for this script language or revision is not available. You can review or export the text recipe; recording remains unavailable.'**
  String get cfSourceUnavailable;

  /// No description provided for @cfSaveRevision.
  ///
  /// In en, this message translates to:
  /// **'Save this new revision separately'**
  String get cfSaveRevision;

  /// No description provided for @cfAlreadySaved.
  ///
  /// In en, this message translates to:
  /// **'This exact revision is already saved.'**
  String get cfAlreadySaved;

  /// No description provided for @cfRevisionNotice.
  ///
  /// In en, this message translates to:
  /// **'This function has another saved revision. Saving this one keeps the existing revisions.'**
  String get cfRevisionNotice;

  /// No description provided for @cfRecipeSaved.
  ///
  /// In en, this message translates to:
  /// **'Function recipe saved.'**
  String get cfRecipeSaved;

  /// No description provided for @cfRecipeExported.
  ///
  /// In en, this message translates to:
  /// **'Function recipe exported.'**
  String get cfRecipeExported;

  /// No description provided for @cfFileType.
  ///
  /// In en, this message translates to:
  /// **'OCF custom function JSON recipe'**
  String get cfFileType;

  /// No description provided for @cfEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit function wording'**
  String get cfEdit;

  /// No description provided for @cfPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare custom function recordings'**
  String get cfPrepare;

  /// No description provided for @cfReview.
  ///
  /// In en, this message translates to:
  /// **'Review function'**
  String get cfReview;

  /// No description provided for @cfName.
  ///
  /// In en, this message translates to:
  /// **'Function name'**
  String get cfName;

  /// No description provided for @cfDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get cfDescription;

  /// No description provided for @cfCues.
  ///
  /// In en, this message translates to:
  /// **'Function cues'**
  String get cfCues;

  /// No description provided for @cfAddCue.
  ///
  /// In en, this message translates to:
  /// **'Add cue'**
  String get cfAddCue;

  /// No description provided for @cfRemoveCue.
  ///
  /// In en, this message translates to:
  /// **'Remove cue'**
  String get cfRemoveCue;

  /// No description provided for @cfCueRole.
  ///
  /// In en, this message translates to:
  /// **'Cue purpose or role'**
  String get cfCueRole;

  /// No description provided for @cfDisplayCue.
  ///
  /// In en, this message translates to:
  /// **'Displayed cue'**
  String get cfDisplayCue;

  /// No description provided for @cfSpokenCue.
  ///
  /// In en, this message translates to:
  /// **'Spoken cue'**
  String get cfSpokenCue;

  /// No description provided for @cfPronunciation.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation (optional)'**
  String get cfPronunciation;

  /// No description provided for @cfUsedIn.
  ///
  /// In en, this message translates to:
  /// **'Used in these sections'**
  String get cfUsedIn;

  /// No description provided for @cfOrderedSections.
  ///
  /// In en, this message translates to:
  /// **'Default ordered session blocks'**
  String get cfOrderedSections;

  /// No description provided for @cfSave.
  ///
  /// In en, this message translates to:
  /// **'Save function recipe'**
  String get cfSave;

  /// No description provided for @cfInvalidDraft.
  ///
  /// In en, this message translates to:
  /// **'Check the name, all three scripts and the cue fields and references.'**
  String get cfInvalidDraft;

  /// No description provided for @cfFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open, verify or export this function recipe. Saved recipes were not changed.'**
  String get cfFileFailed;

  /// No description provided for @cfSaveBeforeRecording.
  ///
  /// In en, this message translates to:
  /// **'Save the reviewed function recipe before recording any parts.'**
  String get cfSaveBeforeRecording;

  /// No description provided for @cfInvalidTake.
  ///
  /// In en, this message translates to:
  /// **'Recording missing or could not be verified'**
  String get cfInvalidTake;

  /// No description provided for @cfRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh recordings'**
  String get cfRefresh;

  /// No description provided for @cfSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the function revision.'**
  String get cfSaveFailed;

  /// No description provided for @cfReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Review recipe text'**
  String get cfReadOnly;

  /// No description provided for @cfScriptLanguage.
  ///
  /// In en, this message translates to:
  /// **'Script language'**
  String get cfScriptLanguage;

  /// No description provided for @cfImportReview.
  ///
  /// In en, this message translates to:
  /// **'Review the exact script, source revision and cues before saving. Import never starts playback.'**
  String get cfImportReview;

  /// No description provided for @cfPreparationDefault.
  ///
  /// In en, this message translates to:
  /// **'Use the standard guided preparation'**
  String get cfPreparationDefault;

  /// No description provided for @cfPreparationCustom.
  ///
  /// In en, this message translates to:
  /// **'Customize preparation for this assembled session'**
  String get cfPreparationCustom;

  /// No description provided for @cfPreparationHelp.
  ///
  /// In en, this message translates to:
  /// **'Changes replace, rather than repeat, the default preparation. The opener, body and closer remain unchanged.'**
  String get cfPreparationHelp;

  /// No description provided for @cfPrepReview.
  ///
  /// In en, this message translates to:
  /// **'Review preparation'**
  String get cfPrepReview;

  /// No description provided for @cfPrepReady.
  ///
  /// In en, this message translates to:
  /// **'Verified preparation is ready.'**
  String get cfPrepReady;

  /// No description provided for @cfPrepUse.
  ///
  /// In en, this message translates to:
  /// **'Use reviewed preparation'**
  String get cfPrepUse;

  /// No description provided for @cfPrepSessionOnly.
  ///
  /// In en, this message translates to:
  /// **'This choice affects the assembled session only; the shared text recipe retains the standard starter. Keep the Focus 10 entry guided.'**
  String get cfPrepSessionOnly;

  /// No description provided for @cfHelpTemplates.
  ///
  /// In en, this message translates to:
  /// **'In Create, choose Create a custom OCF function to supply a name, opener, body, closer and cues. Review the default blocks, save the text recipe, and record the required words. Shared wording may reuse exact accepted takes. Prepare the standard guidance or explicitly customize it for the assembled session, choose local Focus 10 and 11 beds and an ending, then review in Timeline. Custom functions are independent of official learning. Export or import the reviewed text recipe from the custom function shelf; audio and the compiled session use separate existing export options.'**
  String get cfHelpTemplates;

  /// No description provided for @fjHelpTemplates.
  ///
  /// In en, this message translates to:
  /// **'In Create, choose Build a Focus journey. Start with full guided preparation, adjust each component, then choose an ordered succession of unguided Focus holds and durations. Exact local narration and beds must be available before review. Unsupported levels require an explicit user-owned bed; another level is never substituted. Save editable journeys, review and import or export recipe JSON from their shelf. Continue from a reviewed journey to the ordinary Timeline editor. User-directed stereo motion works with any selected bed; it is not a verified frequency transition. Matching downloaded catalog beds can be selected as catalog presets after exact identity review. Guided preparation follows the selected narration length by default; choose a fixed duration deliberately or use Fit duration to voice to return to automatic timing. An ascending hold can include optional count-up narration and quiet counting time before its transition or stereo sweep. Record or select the narration; the editable prompt does not generate audio. A hold cannot use both the count-up prompt and an interval reminder. New guided preparation blocks preselect the exact Focus 10 bed: the numbered source or the sole exact variant already available locally; remove or replace it as desired. Record local narration with the actual words and separate pacing guidance. Energy Ball is the OCF heart-centered preparation, distinct from REBAL. Journey recordings are narration, not affirmations.'**
  String get fjHelpTemplates;

  /// No description provided for @fjPreparationBed.
  ///
  /// In en, this message translates to:
  /// **'Preparation sound bed'**
  String get fjPreparationBed;

  /// No description provided for @fjPreparationBedHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional: a pinned Focus bed sets its verified level. A user-owned bed has no verified Focus level. The bed loops beneath narration.'**
  String get fjPreparationBedHelp;

  /// No description provided for @fjPickNarrationFile.
  ///
  /// In en, this message translates to:
  /// **'Choose narration audio file'**
  String get fjPickNarrationFile;

  /// No description provided for @fjPickBedFile.
  ///
  /// In en, this message translates to:
  /// **'Choose sound bed audio file'**
  String get fjPickBedFile;

  /// No description provided for @fjPreparationFileHelp.
  ///
  /// In en, this message translates to:
  /// **'Selected audio files are copied into the Library so saved sessions can reopen and export.'**
  String get fjPreparationFileHelp;

  /// No description provided for @fjBedSources.
  ///
  /// In en, this message translates to:
  /// **'Library / Focus presets'**
  String get fjBedSources;

  /// No description provided for @fjNarrationLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose narration from Library'**
  String get fjNarrationLibrary;

  /// No description provided for @fjSweepNoAwakeJoin.
  ///
  /// In en, this message translates to:
  /// **'A sweep needs a next hold.'**
  String get fjSweepNoAwakeJoin;

  /// No description provided for @fjSweepShortJoin.
  ///
  /// In en, this message translates to:
  /// **'A sweep needs 30 seconds before the join and 4 seconds in the next hold.'**
  String get fjSweepShortJoin;

  /// No description provided for @fjSweepOverlap.
  ///
  /// In en, this message translates to:
  /// **'This sweep overlaps the previous sweep. Extend the hold or use a regular transition.'**
  String get fjSweepOverlap;

  /// No description provided for @fjSweepReviewBlocked.
  ///
  /// In en, this message translates to:
  /// **'Review paused: fix the highlighted stereo sweep choices or use regular transitions.'**
  String get fjSweepReviewBlocked;

  /// No description provided for @fjUseRegularTransition.
  ///
  /// In en, this message translates to:
  /// **'Use regular transition'**
  String get fjUseRegularTransition;

  /// No description provided for @fjUseRegularTransitions.
  ///
  /// In en, this message translates to:
  /// **'Use regular transitions for incompatible sweeps'**
  String get fjUseRegularTransitions;

  /// No description provided for @fjUseVerifiedPreset.
  ///
  /// In en, this message translates to:
  /// **'Use matching catalog preset (verified on review)'**
  String get fjUseVerifiedPreset;

  /// No description provided for @fjPrepDurationFit.
  ///
  /// In en, this message translates to:
  /// **'Increase this preparation duration or leave it blank to follow narration.'**
  String get fjPrepDurationFit;

  /// No description provided for @fjHoldReviewSource.
  ///
  /// In en, this message translates to:
  /// **'Check this hold’s selected bed, level, duration and sweep.'**
  String get fjHoldReviewSource;

  /// No description provided for @segUserSweep.
  ///
  /// In en, this message translates to:
  /// **'User stereo motion'**
  String get segUserSweep;

  /// No description provided for @segUserSweepOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get segUserSweepOff;

  /// No description provided for @segUserSweepUp.
  ///
  /// In en, this message translates to:
  /// **'Upward motion'**
  String get segUserSweepUp;

  /// No description provided for @segUserSweepDown.
  ///
  /// In en, this message translates to:
  /// **'Downward motion'**
  String get segUserSweepDown;

  /// No description provided for @segUserSweepHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional directional stereo texture, independent of selected audio. Not a verified frequency transition. Starts 30 seconds before the join and fades out in the first 4 seconds of the next block.'**
  String get segUserSweepHelp;

  /// No description provided for @fjMatchingCatalogAudio.
  ///
  /// In en, this message translates to:
  /// **'Matching catalog audio'**
  String get fjMatchingCatalogAudio;

  /// No description provided for @fjLegacySelected.
  ///
  /// In en, this message translates to:
  /// **'Previously selected'**
  String get fjLegacySelected;

  /// No description provided for @fjLegacySourceHelp.
  ///
  /// In en, this message translates to:
  /// **'This existing selection is kept, but is not offered for new choices in this field. Replace it or remove it if it is not intended.'**
  String get fjLegacySourceHelp;

  /// No description provided for @fjClearNarration.
  ///
  /// In en, this message translates to:
  /// **'Remove selected narration'**
  String get fjClearNarration;

  /// No description provided for @fjClearBed.
  ///
  /// In en, this message translates to:
  /// **'Remove selected bed'**
  String get fjClearBed;

  /// No description provided for @audioSourceLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get audioSourceLibrary;

  /// No description provided for @audioSourcePresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get audioSourcePresets;

  /// No description provided for @audioSourceFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get audioSourceFile;

  /// No description provided for @audioSourceChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get audioSourceChooseFile;

  /// No description provided for @audioSourceNone.
  ///
  /// In en, this message translates to:
  /// **'None (no audio)'**
  String get audioSourceNone;

  /// No description provided for @audioSourceNotSelected.
  ///
  /// In en, this message translates to:
  /// **'No audio selected'**
  String get audioSourceNotSelected;

  /// No description provided for @audioSourceLoading.
  ///
  /// In en, this message translates to:
  /// **'Opening audio…'**
  String get audioSourceLoading;

  /// No description provided for @audioImportValidating.
  ///
  /// In en, this message translates to:
  /// **'Validating source…'**
  String get audioImportValidating;

  /// No description provided for @audioImportDecoding.
  ///
  /// In en, this message translates to:
  /// **'Decoding audio locally…'**
  String get audioImportDecoding;

  /// No description provided for @audioImportVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying decoded audio…'**
  String get audioImportVerifying;

  /// No description provided for @audioImportSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving to Library…'**
  String get audioImportSaving;

  /// No description provided for @audioImportStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage for the decoded audio. Free some space and try again. Your previous selection was kept.'**
  String get audioImportStorage;

  /// No description provided for @audioImportRoleMismatch.
  ///
  /// In en, this message translates to:
  /// **'This audio already exists in Library with a different role. Choose audio for the requested role; the existing copy was kept.'**
  String get audioImportRoleMismatch;

  /// No description provided for @audioImportCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling audio import…'**
  String get audioImportCancelling;

  /// No description provided for @audioImportBytes.
  ///
  /// In en, this message translates to:
  /// **'Processed {amount} MiB'**
  String audioImportBytes(int amount);

  /// No description provided for @audioSourceFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the audio. The previous selection was kept.'**
  String get audioSourceFailed;

  /// No description provided for @audioSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No compatible audio source is available.'**
  String get audioSourceUnavailable;

  /// No description provided for @audioSourceReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace audio'**
  String get audioSourceReplace;

  /// No description provided for @audioSourceRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove audio'**
  String get audioSourceRemove;

  /// No description provided for @managedSourceImportHelp.
  ///
  /// In en, this message translates to:
  /// **'Choosing a file or recorded preset here keeps a local copy in Library, even if you cancel editing afterward. Long compressed files show local processing progress and can be cancelled. The same original audio and role reuse the verified managed copy; no need to decode it again.'**
  String get managedSourceImportHelp;

  /// No description provided for @localSourceTemporaryHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose file plays audio temporarily without adding it to Library. The file selection is cleared when playback starts.'**
  String get localSourceTemporaryHelp;

  /// No description provided for @segUserSweepNextInvalid.
  ///
  /// In en, this message translates to:
  /// **'For the stereo motion after “{block}”, add a following block or turn off its stereo motion.'**
  String segUserSweepNextInvalid(String block);

  /// No description provided for @reminderAppleInstruction.
  ///
  /// In en, this message translates to:
  /// **'On Apple devices, notifications show only a general practice reminder. Tap one to open your selected checks in OCF.'**
  String get reminderAppleInstruction;

  /// No description provided for @reminderAppleBedtimeHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional short tones in your chosen clock window. OCF does not detect sleep. Focus, notification settings and system volume still apply. The operating system may delay or skip a cue.'**
  String get reminderAppleBedtimeHelp;

  /// No description provided for @reminderApplePreviewPolicy.
  ///
  /// In en, this message translates to:
  /// **'Samples use the current audio output. Scheduled cues use Apple notification and sound settings.'**
  String get reminderApplePreviewPolicy;

  /// No description provided for @reminderAppleDreamHelp.
  ///
  /// In en, this message translates to:
  /// **'One scheduled notification with a short tone. Focus and notification settings still apply; exact timing and sound are not guaranteed.'**
  String get reminderAppleDreamHelp;

  /// No description provided for @reminderAppleSchedule.
  ///
  /// In en, this message translates to:
  /// **'Daily, hourly and bedtime schedules repeat on the device clock. Random checks use a limited queue (up to 60 total requests); open OCF regularly to refill it. Notifications can arrive while OCF is closed, subject to system settings.'**
  String get reminderAppleSchedule;

  /// No description provided for @reminderAppleCustomUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Custom bedtime audio cannot yet be scheduled on Apple. This imported setup has not been applied; the backup and your saved reminders are unchanged.'**
  String get reminderAppleCustomUnsupported;

  /// No description provided for @reminderLinuxInstruction.
  ///
  /// In en, this message translates to:
  /// **'Linux notifications show a general practice reminder. When the desktop supports actions, tap it to open your selected checks in OCF.'**
  String get reminderLinuxInstruction;

  /// No description provided for @reminderLinuxBedtimeHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional short reminders in your chosen clock window. OCF does not detect sleep. The desktop may ignore the selected sound or delay or skip a reminder.'**
  String get reminderLinuxBedtimeHelp;

  /// No description provided for @reminderLinuxPreviewPolicy.
  ///
  /// In en, this message translates to:
  /// **'Tone samples use your current audio output if the local sound utility is available. The desktop notification service decides whether scheduled reminders play a sound.'**
  String get reminderLinuxPreviewPolicy;

  /// No description provided for @reminderLinuxDreamHelp.
  ///
  /// In en, this message translates to:
  /// **'One scheduled notification at the chosen time. Timing and sound are controlled by the desktop, and alerts may be missed while logged out, asleep or powered off.'**
  String get reminderLinuxDreamHelp;

  /// No description provided for @reminderLinuxSchedule.
  ///
  /// In en, this message translates to:
  /// **'Daily, hourly and bedtime schedules repeat using the local clock. Random checks use a limited queue (up to 60 total requests); open OCF regularly to refill it. Delivery requires a running user session with a notification service.'**
  String get reminderLinuxSchedule;

  /// No description provided for @reminderLinuxCustomUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Custom bedtime audio cannot yet be scheduled on Linux. This imported setup has not been applied; the backup and saved reminders are unchanged.'**
  String get reminderLinuxCustomUnsupported;

  /// No description provided for @reminderLinuxOptIn.
  ///
  /// In en, this message translates to:
  /// **'Saving enabled reminders creates local systemd user timers. OCF does not need to stay open. Disable all reminders and save to remove its timers, including before uninstalling. No administrator access or network is used.'**
  String get reminderLinuxOptIn;

  /// No description provided for @reminderChecksOnOpen.
  ///
  /// In en, this message translates to:
  /// **'Checks when opening a reminder'**
  String get reminderChecksOnOpen;

  /// No description provided for @reminderWindowsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Practice reminders need the installed, notification-registered Windows Setup build and an available Windows notification service. Portable copies do not register reminders.'**
  String get reminderWindowsUnavailable;

  /// No description provided for @reminderWindowsInstruction.
  ///
  /// In en, this message translates to:
  /// **'Windows notifications show a general practice reminder. Tap it to open the corresponding practice page and your chosen checks.'**
  String get reminderWindowsInstruction;

  /// No description provided for @reminderWindowsBedtimeHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional short reminders in the selected clock window. OCF does not detect sleep. Windows may delay or skip an alert according to power, Focus and notification settings.'**
  String get reminderWindowsBedtimeHelp;

  /// No description provided for @reminderWindowsTone.
  ///
  /// In en, this message translates to:
  /// **'Windows determines notification sound. OCF’s bundled and custom tones are not used for Windows delivery; the saved tone choice is retained for portable settings.'**
  String get reminderWindowsTone;

  /// No description provided for @reminderWindowsDreamHelp.
  ///
  /// In en, this message translates to:
  /// **'One scheduled Windows notification at the chosen time. Sound and delivery are controlled by the system, and may be missed while the computer is off.'**
  String get reminderWindowsDreamHelp;

  /// No description provided for @reminderWindowsSchedule.
  ///
  /// In en, this message translates to:
  /// **'Windows schedules a finite queue of up to 18 days, plus a one-time dream reminder up to 30 days. Open OCF regularly to refresh it. Notifications may arrive while OCF is closed; Windows can discard alerts if the computer was off beyond its delivery window. If notifications are blocked, enable OCF in Windows notification settings, then save again.'**
  String get reminderWindowsSchedule;

  /// No description provided for @reminderWindowsCustomUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Custom bedtime audio cannot yet be scheduled on Windows. This imported setup has not been applied; the backup and saved reminders are unchanged.'**
  String get reminderWindowsCustomUnsupported;

  /// No description provided for @reminderWindowsSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving Windows reminders. A large schedule can take a minute or longer. Wait for the result before saving again.'**
  String get reminderWindowsSaving;

  /// No description provided for @reminderLibraryToneHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a short standalone Library ambience or complete recording (0.05–8 seconds, up to 2 MiB), a bundled tone, or a compatible WAV, MP3, FLAC, M4A or OGG file. Accepted narration takes, Focus beds and packed media are not eligible Library sources. OCF prepares a gentle local copy for the cue; Library audio stays unchanged. Preview does not enable reminders; save to apply.'**
  String get reminderLibraryToneHelp;

  /// No description provided for @reminderLibraryToneEmpty.
  ///
  /// In en, this message translates to:
  /// **'No compatible short clip in Library. You can use a preset or choose a file instead.'**
  String get reminderLibraryToneEmpty;

  /// No description provided for @reminderBedtimePresetOnly.
  ///
  /// In en, this message translates to:
  /// **'This platform supports the bundled bedtime tones only. Custom Library sounds and files cannot be scheduled here.'**
  String get reminderBedtimePresetOnly;

  /// No description provided for @reminderLinuxSessionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The standard user-session notification bus is unavailable. New schedules cannot be saved. If the user manager is running, disable all reminders and save to remove existing OCF timers.'**
  String get reminderLinuxSessionUnavailable;

  /// No description provided for @fjCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Count-up narration before the transition'**
  String get fjCountTitle;

  /// No description provided for @fjCountHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional personal narration and quiet counting time add to this hold. The bed continues; the transition follows the counting time.'**
  String get fjCountHelp;

  /// No description provided for @fjCountWording.
  ///
  /// In en, this message translates to:
  /// **'Reading prompt (editable; no generated audio)'**
  String get fjCountWording;

  /// No description provided for @fjCountWait.
  ///
  /// In en, this message translates to:
  /// **'Quiet counting time (seconds)'**
  String get fjCountWait;

  /// No description provided for @fjCountPairChanged.
  ///
  /// In en, this message translates to:
  /// **'This count prompt no longer matches the transition. Turn it off and set it up again.'**
  String get fjCountPairChanged;

  /// No description provided for @fjCountIntervalConflict.
  ///
  /// In en, this message translates to:
  /// **'Turn off the interval reminder or the count prompt for this hold.'**
  String get fjCountIntervalConflict;

  /// No description provided for @fjCountMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose or record ordinary local narration for this count prompt.'**
  String get fjCountMissing;

  /// No description provided for @fjCountTooShort.
  ///
  /// In en, this message translates to:
  /// **'Extend this hold so the count prompt fits between transitions.'**
  String get fjCountTooShort;

  /// No description provided for @fjCountAdded.
  ///
  /// In en, this message translates to:
  /// **'Added time'**
  String get fjCountAdded;

  /// No description provided for @fjCountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Please count slowly from {from} to {to}.'**
  String fjCountPrompt(int from, int to);

  /// No description provided for @fjRecordPreparationPacing.
  ///
  /// In en, this message translates to:
  /// **'Recording guidance (do not read): Read at your own comfortable pace and pause between paragraphs. The words below are for your own local recording, not an official audio track.'**
  String get fjRecordPreparationPacing;

  /// No description provided for @fjRecordCountPacing.
  ///
  /// In en, this message translates to:
  /// **'Recording guidance (do not read): Say each number slowly with a comfortable pause.'**
  String get fjRecordCountPacing;

  /// No description provided for @fjRecordTuningPacing.
  ///
  /// In en, this message translates to:
  /// **'Recording guidance (do not read): Leave time for comfortable breathing or humming between the opening and closing paragraphs.'**
  String get fjRecordTuningPacing;

  /// No description provided for @fjRecordNoSource.
  ///
  /// In en, this message translates to:
  /// **'No authored reading is available for this language and option. Record your own narration instead; no source wording is implied.'**
  String get fjRecordNoSource;

  /// No description provided for @fjRecordRoleConflict.
  ///
  /// In en, this message translates to:
  /// **'This exact audio already has another role in your Library. Your draft is kept. Record a new take rather than changing the existing clip.'**
  String get fjRecordRoleConflict;

  /// No description provided for @directUpdateHistoryIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Complete update history is unavailable; showing available release notes only.'**
  String get directUpdateHistoryIncomplete;

  /// No description provided for @directUpdateOtherNotes.
  ///
  /// In en, this message translates to:
  /// **'Maintenance and repeated release notes'**
  String get directUpdateOtherNotes;

  /// No description provided for @clRecentChanges.
  ///
  /// In en, this message translates to:
  /// **'Recent user-facing changes'**
  String get clRecentChanges;

  /// No description provided for @directUpdateChangesSince.
  ///
  /// In en, this message translates to:
  /// **'Changes since {version}'**
  String directUpdateChangesSince(String version);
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
      <String>['en', 'es', 'fr', 'pt', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hans':
            return AppLocalizationsZhHans();
        }
        break;
      }
  }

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
    case 'fr':
      return AppLocalizationsFr();
    case 'pt':
      return AppLocalizationsPt();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
