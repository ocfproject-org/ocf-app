// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart'
    show
        FlutterError,
        LicenseEntryWithLineBreaks,
        LicenseRegistry,
        TargetPlatform,
        defaultTargetPlatform,
        kIsWeb,
        kReleaseMode;
import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'app_identity.dart';
import 'visual_practice_labs.dart';
import 'visual_guided_pacing.dart';
import 'guided_playback.dart';
import 'visual_recording_cues.dart';
import 'visual_practice_modules.dart';
import 'energy_bar_audio.dart';
import 'app_shell_issue.dart';

import 'about.dart';
import 'android_update_transport.dart';
import 'direct_update_foreground.dart';
import 'direct_update_preferences.dart';
import 'direct_update_settings.dart';
import 'installed_android_preview.dart';
import 'local_preview_installer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'diagnostics.dart';
import 'diagnostics_page.dart';
import 'linux_stall_pulse.dart';
import 'listening_help.dart';
import 'l10n/app_localizations.dart';
import 'l10n/app_shell_issue_strings.dart';
import 'l10n/language_store.dart';
import 'l10n/library_copy.dart';
import 'library_action_issue.dart';
import 'l10n/session_ui_copy.dart';
import 'l10n/playback_copy.dart';
import 'l10n/strings.dart';
import 'affirmation_track.dart';
import 'morning_playback.dart';
import 'morning_sessions.dart';
import 'imported_session_removal.dart';
import 'saved_bed_replacement.dart';
import 'saved_bed_replacement_page.dart';
import 'saved_mix_editor.dart';
import 'saved_sessions_page.dart';
import 'play_favorites_page.dart';
import 'download_completion_notice.dart';
import 'adaptive_shell.dart';
import 'foldable_presentation.dart';
import 'appearance.dart';
import 'clip_page.dart';
import 'custom_presentation.dart';
import 'engine.dart';
import 'timeline_native_plan.dart';
import 'media.dart';
import 'audio_sources/provider.dart';
import 'audio_sources/source_copy.dart';
import 'audio_sources/personal_audio_details.dart';
import 'audio_sources/private_picker.dart';
import 'audio_sources/source_actions.dart';
import 'local_storage.dart';
import 'storage_page.dart';
import 'stereo_check.dart';
import 'stereo_check_access.dart';
import 'stereo_prompt.dart';
import 'mix.dart';
import 'mix_panel.dart';
import 'audio_source_chooser.dart';
import 'audio_import_operation.dart';
import 'managed_source_picker.dart';
import 'level_slider.dart';
import 'mini_player.dart';
import 'official_page.dart';
import 'official_save_download.dart';
import 'offline_editions_page.dart';
import 'official_audio_preference.dart';
import 'settings_dropdown.dart';
import 'smart_default_settings.dart';
import 'official.dart';
import 'official_template_index.dart';
import 'now_playing.dart';
import 'playback_intent.dart';
import 'playback_effects.dart';
import 'official_focus_beds.dart';
import 'bed_audition.dart';
import 'recording_flac_copy.dart';
import 'audio_source_roles.dart';
import 'focus_journey_library.dart';
import 'custom_function_library.dart';
import 'quick_play.dart';
import 'quick_play_favorites.dart';
import 'labs_measured_stereo.dart';
import 'labs_projectm_session.dart';
import 'quick_play_ambience.dart';
import 'practice_reader.dart';
import 'morning_cue_catalog.dart';
import 'official_function_guide.dart';
import 'regular_locale_admission.dart';
import 'personal_draft_catalog.dart';
import 'reminder_platform.dart';
import 'reminder_schedule.dart';
import 'reminder_settings_page.dart';
import 'practice_settings.dart';
import 'navigation_path.dart';
import 'native_backup_page.dart';
import 'native_backup_preparation.dart';
import 'native_backup_files.dart';
import 'recording.dart';
import 'audio_references_dialog.dart';
import 'audio_replacement.dart';
import 'audio_replacement_page.dart';
import 'recording_removal.dart';
import 'personal_function_page.dart';
import 'shared_voice_setup.dart';
import 'personal_takes.dart';
import 'session_page.dart';
import 'transport_platform.dart';
import 'tv_presentation.dart';
import 'tv_route_focus.dart';
import 'timeline.dart';
import 'timeline_page.dart';
import 'welcome.dart';
import 'web_backup_page.dart';
import 'web_backup_store.dart';
import 'windows_setup_update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    await initializeWindowsSetupUpgrade();
  }
  unawaited(diagnosticsLog.initialize());
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => const DiagnosticRenderFallback();
  }
  final frameworkHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    if (diagnosticsLog.enabled) {
      final disclosureMismatch =
          details.exception is TypeError &&
          (details.stack?.toString().contains('expansible.dart:') ?? false);
      diagnosticsLog.record(
        disclosureMismatch
            ? DiagnosticEvent.officialDetailDisclosureStateFailed
            : DiagnosticEvent.flutterFrameworkFailed,
        stack: details.stack,
      );
    }
    frameworkHandler?.call(details);
  };
  final dispatcher = PlatformDispatcher.instance;
  final runtimeHandler = dispatcher.onError;
  dispatcher.onError = (error, stack) {
    diagnosticsLog.record(DiagnosticEvent.dartUnhandledFailed, stack: stack);
    return runtimeHandler?.call(error, stack) ?? false;
  };
  LicenseRegistry.addLicense(() async* {
    final notice = await rootBundle.loadString(
      'native/third_party/libflac/COPYING.Xiph',
    );
    yield LicenseEntryWithLineBreaks(const ['libFLAC'], notice);
  });
  LicenseRegistry.addLicense(fieldRecordingCredits);
  final television = Platform.isAndroid && await detectAndroidTelevision();
  if (television) {
    // A remote uses directional, non-touch controls, with visible focus even
    // before its first key event. Phones/tablets keep the platform default.
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
  }
  final visualLabs = await installedVisualPracticeLabs();
  final appleProduction = (Platform.isMacOS || Platform.isIOS) &&
      const bool.fromEnvironment('OCF_APPLE_PRODUCTION');
  final localeChannel = Platform.isAndroid
      ? (const bool.fromEnvironment('OCF_FDROID_GUIDED_QUALIFICATION')
          ? 'fdroid'
          : (const bool.fromEnvironment('OCF_STORE_BUILD') ? 'play' : 'github-preview'))
      : Platform.isLinux
      ? 'github-linux-deb'
      : Platform.isWindows
      ? 'github-windows-preview'
      : Platform.isMacOS
      ? (appleProduction ? 'apple-macos-production' : 'apple-macos-preview')
      : Platform.isIOS
      ? (appleProduction ? 'apple-ios-production' : 'apple-ios-preview')
      : null;
  // Apple unsigned macOS previews and iOS Simulator are intentionally debug
  // builds. They still require a separately marked native package receipt.
  final applePreview = !appleProduction && (Platform.isMacOS || Platform.isIOS) &&
      const bool.fromEnvironment('OCF_APPLE_LOCALE_PREVIEW');
  if ((kReleaseMode || applePreview) && !kIsWeb && localeChannel != null &&
      const bool.fromEnvironment('OCF_REGULAR_LOCALE_PAYLOAD')) {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(resolveInstalledRegularLocales(
      enabled: true,
      platform: defaultTargetPlatform,
      isWeb: kIsWeb,
      expectedChannel: localeChannel,
    ).then((admitted) {
      runApp(admitted == null ? OcfPreview(television: television, visualPracticeLabs: visualLabs) : OcfPreview(
        television: television,
        visualPracticeLabs: visualLabs,
        languageChoices: admitted.languageChoices,
        personalDraftLoader: admitted.personal,
        regularLocales: admitted,
      ));
      startLinuxStallPulse();
    }));
    return;
  }
  runApp(OcfPreview(television: television, visualPracticeLabs: visualLabs));
  startLinuxStallPulse();
}

class OcfPreview extends StatefulWidget {
  const OcfPreview({
    super.key,
    this.createEngine,
    this.television = false,
    this.visualPracticeLabs = false,
    this.appearance = const LocalAppearanceStore(),
    this.language = const LocalLanguageStore(),
    this.languageChoices = OcfLanguage.approvedChoices,
    this.personalDraftLoader,
    this.regularLocales,
    this.welcome = const LocalWelcomeStore(),
  });

  final NativeEngine Function()? createEngine;
  final bool television;
  final bool visualPracticeLabs;
  final AppearanceStore appearance;
  final LanguageStore language;
  // The default remains English; a verified ordinary native payload or tests may inject other choices.
  final List<OcfLanguage> languageChoices;
  final PersonalDraftLoader? personalDraftLoader;
  final RegularLocaleContent? regularLocales;
  final WelcomeStore welcome;

  @override
  State<OcfPreview> createState() => _OcfPreviewState();
}

class _OcfPreviewState extends State<OcfPreview> {
  final _downloadCompletion = DownloadCompletionNotice();
  final _televisionRouteFocus = TelevisionRouteFocus();
  static const _languageStartupTimeout = Duration(seconds: 2);
  ThemeMode _themeMode = ThemeMode.system;
  bool _appearanceBusy = true;
  String? _appearanceError;
  OcfLanguage _language = OcfLanguage.device;
  bool _languageReady = false;
  bool _languageBusy = true;
  bool _languageError = false;
  bool _languageReadFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAppearance());
    unawaited(_loadLanguage());
  }

  Future<void> _loadAppearance() async {
    try {
      final mode = await widget.appearance.load();
      if (mounted) setState(() => _themeMode = mode);
    } on BackupRecoveryBlocked {
      // The home screen explains the underlying storage problem.
    } catch (_) {
      if (mounted) {
        setState(() => _appearanceError = 'Could not load the saved theme.');
      }
    } finally {
      if (mounted) setState(() => _appearanceBusy = false);
    }
  }

  Future<void> _chooseTheme(ThemeMode? value) async {
    if (value == null || _appearanceBusy || value == _themeMode) return;
    final previous = _themeMode;
    setState(() {
      _themeMode = value;
      _appearanceBusy = true;
      _appearanceError = null;
    });
    try {
      await widget.appearance.save(value);
    } catch (_) {
      if (mounted) {
        setState(() {
          _themeMode = previous;
          _appearanceError = 'Could not save the theme. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _appearanceBusy = false);
    }
  }

  Future<void> _loadLanguage() async {
    var choice = OcfLanguage.device;
    var readFailed = false;
    try {
      final saved = await widget.language.load().timeout(_languageStartupTimeout);
      if (widget.languageChoices.contains(saved)) choice = saved;
    } on BackupRecoveryBlocked {
      // The home screen handles blocked storage before editing settings.
    } catch (_) {
      readFailed = true;
    }
    if (!mounted) return;
    setState(() {
      _language = choice;
      _languageError = readFailed;
      _languageReadFailed = readFailed;
      _languageBusy = false;
      _languageReady = true;
    });
  }

  Future<void> _chooseLanguage(OcfLanguage? value) async {
    if (value == null ||
        !widget.languageChoices.contains(value) ||
        _languageBusy ||
        value == _language)
      return;
    setState(() {
      _languageBusy = true;
      _languageError = false;
    });
    try {
      await widget.language.save(value);
      if (mounted) setState(() => _language = value);
      if (Platform.isAndroid && widget.regularLocales != null && widget.languageChoices.length > 2) {
        try {
          await const MethodChannel(
            'org.ocfproject.ocf/playback-copy',
          ).invokeMethod<void>('refresh');
        } on PlatformException {
          // Playback copy can refresh on the next native notification update.
        } on MissingPluginException {
          // Retain the saved choice if this native bridge isn't present.
        }
      }
    } catch (_) {
      if (mounted)
        setState(() {
          _languageError = true;
          _languageReadFailed = false;
        });
    } finally {
      if (mounted) setState(() => _languageBusy = false);
    }
  }

  @override
  void dispose() {
    _televisionRouteFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorObservers: [
      _downloadCompletion,
      if (widget.television) _televisionRouteFocus,
    ],
    title: ocfAppName,
    locale: _language.locale,
    supportedLocales: widget.languageChoices
        .map((choice) => choice.locale)
        .whereType<Locale>()
        .toList(),
    localeListResolutionCallback: OcfLanguage.resolveLocale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: ocfTheme(Brightness.light, television: widget.television),
    darkTheme: ocfTheme(Brightness.dark, television: widget.television),
    builder: widget.television
        ? (_, child) => TelevisionPresentation(child: child!)
        : (_, child) => FoldablePresentation(child: child!),
    themeMode: _themeMode,
    // Do not expose an interactive surface in the device locale before a
    // saved override is known. Keep the initial surface language-neutral.
    home: !_languageReady
        ? const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          )
        : ListeningPage(
            downloadCompletion: _downloadCompletion,
            createEngine: widget.createEngine,
            visualPracticeLabs: widget.visualPracticeLabs,
            themeMode: _themeMode,
            onThemeChanged: _appearanceBusy ? null : _chooseTheme,
            appearanceError: _appearanceError,
            reloadAppearance: _loadAppearance,
            welcome: widget.welcome,
            language: _language,
            languageChoices: widget.languageChoices,
            personalDraftLoader: widget.personalDraftLoader,
            regularLocales: widget.regularLocales,
            onLanguageChanged: _languageBusy ? null : _chooseLanguage,
            languageError: _languageError,
            languageReadFailed: _languageReadFailed,
          ),
  );
}

// These routes are implemented on every ordinary native app target.
// Picker access and restore/save verification remain platform-specific.
bool portableBackupRoutesAvailable(TargetPlatform platform) => !kIsWeb &&
    switch (platform) {
      TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.macOS ||
      TargetPlatform.linux || TargetPlatform.windows => true,
      _ => false,
    };

class ListeningPage extends StatefulWidget {
  const ListeningPage({
    super.key,
    this.createEngine,
    this.openLibrary,
    this.pickLocalAudio,
    this.nativeReminderBridge,
    this.visualPracticeLabs = false,
    this.downloadCompletion,
    required this.themeMode,
    required this.onThemeChanged,
    this.appearanceError,
    this.reloadAppearance,
    this.welcome = const LocalWelcomeStore(),
    this.stereoPrompt = const LocalStereoPromptStore(),
    this.language = OcfLanguage.device,
    this.languageChoices = OcfLanguage.approvedChoices,
    this.personalDraftLoader,
    this.regularLocales,
    this.onLanguageChanged,
    this.languageError = false,
    this.languageReadFailed = false,
  });
  final NativeEngine Function()? createEngine;
  final Future<ManagedLibrary> Function()? openLibrary;
  // The production adapter is the same operation-scoped picker as Quick Play.
  final Future<QuickPlayFileLease?> Function()? pickLocalAudio;
  final NativeReminderPlatform? nativeReminderBridge;
  final bool visualPracticeLabs;
  final DownloadCompletionNotice? downloadCompletion;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode?>? onThemeChanged;
  final String? appearanceError;
  final Future<void> Function()? reloadAppearance;
  final WelcomeStore welcome;
  final StereoPromptStore stereoPrompt;
  final OcfLanguage language;
  final List<OcfLanguage> languageChoices;
  final PersonalDraftLoader? personalDraftLoader;
  final RegularLocaleContent? regularLocales;
  final ValueChanged<OcfLanguage?>? onLanguageChanged;
  final bool languageError, languageReadFailed;

  @override
  State<ListeningPage> createState() => _ListeningPageState();
}

class _ListeningPageState extends State<ListeningPage>
    with WidgetsBindingObserver {
  bool get _reminderAvailable => widget.nativeReminderBridge == null
      ? NativeReminderPlatform.available
      : widget.nativeReminderBridge!.delivery != NativeReminderDelivery.unsupported;
  NativeReminderPlatform _reminderBridge(String locale, Directory root) =>
      widget.nativeReminderBridge ?? NativeReminderPlatform(noticeLocale: locale, reminderRoot: root);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NativeReminderPlatform.apple || NativeReminderPlatform.linux || NativeReminderPlatform.windows || widget.nativeReminderBridge != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshRemindersIfNeeded());
      });
    }
    final copy = ocfStrings(context);
    _quickPresetDownloads.updateNotificationCopy(copy);
    _officialSaveDownload.updateNotificationCopy(copy);
    refreshOfflineEditionNotificationCopy(copy);
  }

  ForegroundDirectUpdates? _directUpdates;
  LocalPreviewInstaller? _previewInstaller;
  bool _previewManualSave = false;
  NativeEngine? _engine;
  ManagedLibrary? _library;
  bool _backupRecoveryBlocked = false;
  NativeBackupPreparation? _backupPreparation;
  List<LocalAudio> _media = [];
  Set<String> _templateKeys = const {};
  String? _selected;
  QuickPlayFileLease? _localPending;
  AudioSourceKind _localSourceKind = AudioSourceKind.library;
  bool _repeat = false;
  bool _importing = false;
  AudioImportOperation? _audioImport;
  bool _preparing = false;
  bool _useMix = false;
  int _tab = 0;
  bool _showCreateSetup = false;
  final _playerChanges = ValueNotifier<int>(0);
  final _practiceChanges = ValueNotifier<int>(0);
  final _activePlayback = ValueNotifier<bool>(false);
  final _stereoAccess = ValueNotifier<StereoCheckAccess>(StereoCheckAccess.unavailable);
  final _miniChanges = ValueNotifier<({
    String title,
    bool paused,
    bool preparing,
    QuickBackground background,
    String? backgroundTitle,
    OfficialFocusBed? focusBed,
  })?>(null);
  MaterialPageRoute<void>? _playerRoute, _officialRoute;

  bool _hasPlayback(PlaybackState? state) =>
      state == PlaybackState.playing || state == PlaybackState.paused;

  void _signalPlayer() {
    if (!mounted) return;
    final active = _hasPlayback(_state);
    _activePlayback.value = active;
    _stereoAccess.value = _currentStereoAccess;
    _miniChanges.value = active
        ? (
            title: _playingTitle,
            paused: _state == PlaybackState.paused,
            preparing: _preparing,
            background: _playingBackground,
            backgroundTitle: _playingBackgroundTitle,
            focusBed: _playingQuickFocusBed,
          )
        : null;
    _playerChanges.value++;
  }

  void _toggleActive() {
    if (_hasPlayback(_engine?.state)) unawaited(_playButton(_source));
  }

  Widget _miniPlayer() => ValueListenableBuilder(
    valueListenable: _miniChanges,
    builder: (context, playback, child) {
      if (playback == null) return const SizedBox.shrink();
      final l10n = ocfStrings(context);
      final status = playback.preparing
          ? l10n.preparingPlayback
          : playback.paused
          ? l10n.paused
          : l10n.playing;
      return MiniPlayer(
        title: playback.focusBed?.displaySelectionTitle(l10n, playback.title) ??
            playback.title,
        status: playback.background.appendTo(status, l10n, customTitle: playback.backgroundTitle),
        paused: playback.paused,
        open: _openNowPlaying,
        toggle: playback.preparing ? null : _toggleActive,
      );
    },
  );

  void _closeNowPlaying() {
    final route = _playerRoute;
    if (route == null || !route.isActive) return;
    final navigator = route.navigator;
    if (route.isCurrent) {
      navigator?.pop();
    } else {
      navigator?.removeRoute(route);
    }
    _playerRoute = null;
  }

  void _openNowPlaying() {
    if (!mounted || !_hasPlayback(_state) || _playerRoute?.isActive == true) {
      return;
    }
    final route = MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'now-playing'),
      builder: (context) => ValueListenableBuilder<int>(
        valueListenable: _playerChanges,
        builder: (_, value, child) => _buildNowPlaying(),
      ),
    );
    _playerRoute = route;
    unawaited(
      Navigator.of(context).push(route).whenComplete(() {
        if (identical(_playerRoute, route)) _playerRoute = null;
      }),
    );
  }

  int _setupParent = 2;
  static List<String> _tabLabels(BuildContext context) {
    final l10n = ocfStrings(context);
    return [l10n.tabPlay, l10n.tabLibrary, l10n.tabCreate, l10n.tabSettings];
  }

  void _upFromSetup() => setState(() {
    _releaseLocalPending();
    _tab = _setupParent;
    _showCreateSetup = false;
  });
  bool? _stereoPromptDismissed;
  bool _dismissingStereoPrompt = false;
  final Set<StereoChannel> _stereoTonesThisRun = {};
  bool _showWelcome = false;
  bool _welcomeBusy = false;
  bool _tourOpen = false;
  AppShellIssue? _welcomeError;
  String _packTitle = 'My OCF session';
  Uint8List? _packArtwork;
  Map<String, Object?> _packExtensions = {};
  MixDraft _mix = MixDraft();
  Timer? _refresh;
  Object? _error;
  NoiseColor _noise = NoiseColor.pink;
  double _volume = .4;
  int _seconds = 0;
  bool _fade = false;
  PlaybackState _state = PlaybackState.stopped;
  int _remaining = -1;
  double _elapsed = -1, _trackDuration = -1;
  int _seekStatus = 0;
  String _playingTitle = 'Session';
  String _playingMode = 'Local audio';
  bool _playingOfficial = false;
  bool _playingOfficialLocalizedTitle = false;
  DateTime? _quickPlaybackEnd;
  QuickBackground _playingBackground = QuickBackground.none;
  String? _playingBackgroundTitle;
  ({bool focus, double primary, double background})? _quickMixLevels;

  File? _temporaryOfficialAudio;
  OfficialTransfer? _artworkTransfer;
  Uint8List? _playingArtwork;
  CustomPresentation? _playingCustom;
  GuidedPlaybackPlan? _playingGuidedTimeline;
  GuidedSceneChoice _guidedSceneChoice = GuidedSceneChoice.automatic;
  Future<Uint8List?>? _generatedCover;

  OfficialFocusBed? _playingQuickFocusBed;
  QuickPlayRequest? _playingQuickFavoriteRequest;
  bool _savingPlayingQuickFavorite = false;
  final _favoriteHeldFiles = <QuickPlayFileLease>{};
  final _quickFavoriteChanges = ValueNotifier<int>(0);

  void _clearArtwork() {
    _playingQuickFocusBed = null;
    _playingQuickFavoriteRequest = null;
    _quickPlaybackEnd = null;
    _playingBackground = QuickBackground.none;
    _playingBackgroundTitle = null;
    _quickMixLevels = null;
    _artworkTransfer?.cancel();
    _artworkTransfer = null;
    _playingArtwork = null;
    _playingCustom = null;
    _playingGuidedTimeline = null;
    _guidedSceneChoice = GuidedSceneChoice.automatic;
    _generatedCover = null;
  }

  Future<void> _loadArtwork(OfficialAudio asset, int? metadataToken) async {
    final transfer = OfficialTransfer();
    _artworkTransfer = transfer;
    try {
      final art = await transfer.fetchArtwork(asset);
      if (mounted && identical(_artworkTransfer, transfer) && art != null) {
        setState(() => _playingArtwork = art);
        _signalPlayer();
        unawaited(updatePlaybackArtwork(metadataToken, art));
      }
    } on Exception {
      // Missing artwork must not alter playback or the offline experience.
    } finally {
      transfer.close();
      if (identical(_artworkTransfer, transfer)) _artworkTransfer = null;
    }
  }

  String? _pendingPersonalFunction;

  void _collectPersonalFunction(NativeEngine engine) {
    final id = _pendingPersonalFunction;
    if (id == null) return;
    final complete = engine.takeWholeTimelineReceipt();
    if (!complete && _hasPlayback(engine.state)) return;
    // Re-read the one-shot receipt if EOF raced with the state lookup.
    final verified = complete || engine.takeWholeTimelineReceipt();
    _pendingPersonalFunction = null;
    final library = _library;
    if (verified && library != null) {
      unawaited(_savePersonalFunction(WebBackupStore(library.root), id));
    }
  }

  Future<void> _savePersonalFunction(WebBackupStore store, String id) async {
    final problem = await writeAppShellLearning(
      () => store.completePersonalFunction(id),
      AppShellIssueKind.personalLearnedWriteFailed,
    );
    if (!mounted) return;
    if (problem == null) {
      _practiceChanges.value++;
    } else {
      setState(() => _error = problem);
    }
  }

  int _nextPracticePlay = 0;
  ({int id, OfficialAudio offer, String? consent, String eventId})?
  _pendingPractice;

  void _playVerifiedOfficial(
    OfficialAudio offer,
    String path,
    String? consent,
  ) {
    final engine = _engine!;
    if (_hasPlayback(engine.state)) {
      throw StateError('Stop the active session before starting another.');
    }
    _collectPractice(engine);
    _pendingPractice = null;
    final id = ++_nextPracticePlay;
    final eventId = newPracticeToken();
    engine.playPracticeFile(path, id);
    _pendingPractice = (
      id: id,
      offer: offer,
      consent: consent,
      eventId: eventId,
    );
  }

  void _collectPractice(NativeEngine engine) {
    final pending = _pendingPractice;
    if (pending == null || engine.takePracticeReceipt() != pending.id) return;
    _pendingPractice = null;
    final library = _library;
    if (library != null) {
      unawaited(
        _savePractice(
          WebBackupStore(library.root),
          pending.offer,
          pending.eventId,
          pending.consent,
        ),
      );
    }
  }

  Future<void> _savePractice(
    WebBackupStore store,
    OfficialAudio offer,
    String eventId,
    String? consent,
  ) async {
    final problem = await writeAppShellLearning(
      () async {
        await store.completeOfficialPlayback(
          offer,
          eventId: eventId,
          consent: consent,
        );
      },
      AppShellIssueKind.officialLearnedWriteFailed,
    );
    if (!mounted) return;
    if (problem == null) {
      _practiceChanges.value++;
    } else {
      setState(() => _error = problem);
    }
  }

  void _officialStarted(
    OfficialAudio asset,
    String mode, {
    File? temporary,
    int? metadataToken,
    String? localizedTitle,
    OfficialRecordingFormat? originalFormat,
  }) {
    _temporaryOfficialAudio = temporary;
    if (!mounted) return;
    setState(() {
      _clearArtwork();
      _playingOfficialLocalizedTitle =
          localizedTitle != null && asset.locale == 'en-US';
      _playingTitle = _playingOfficialLocalizedTitle
          ? localizedTitle!
          : asset.title;
      _playingMode = mode;
      _playingOfficial = true;
      if (widget.visualPracticeLabs && originalFormat != null) {
        final cues = reviewedRecordingCuesFor(asset, originalFormat);
        if (cues != null) _playingGuidedTimeline = GuidedPlaybackPlan.fromRecording(cues);
      }
    });
    _read();
    if (_state == PlaybackState.playing || _state == PlaybackState.paused) {
      unawaited(_loadArtwork(asset, metadataToken));
    }
    _openNowPlaying();
  }

  void _newSession() {
    final engine = _engine;
    if (engine == null) return;
    final browse = _playingOfficial;
    _control((engine) => engine.stop());
    if (engine.state == PlaybackState.playing ||
        engine.state == PlaybackState.paused)
      return;
    if (browse && _officialRoute?.isActive != true) _official();
  }

  @override
  void initState() {
    super.initState();
    if (_reminderAvailable) {
      WidgetsBinding.instance.addObserver(this);
      NativeReminderPlatform.channel.setMethodCallHandler((call) async {
        if (call.method == 'openAction' && call.arguments is String) {
          _receiveReminderAction(call.arguments as String);
        }
      });
      unawaited(_takeReminderAction());
    }
    if (Platform.isAndroid) {
      unawaited(_loadDirectUpdates());
    }
    unawaited(_loadLibrary());
    unawaited(_loadWelcome());
    unawaited(_loadStereoPrompt());
    try {
      _engine = (widget.createEngine?.call() ?? NativeEngine())
        ..setVolume(_volume);
      _stereoAccess.value = _currentStereoAccess;
      _refresh = Timer.periodic(
        const Duration(milliseconds: 150),
        (_) => _read(),
      );
    } catch (error) {
      _error = const AppShellIssue(AppShellIssueKind.nativeAudioUnavailable);
    }
  }

  Future<void> _loadDirectUpdates() async {
    final installed = await readInstalledAndroidPreview();
    if (!mounted || installed == null) return;
    const store = LocalDirectUpdatePreferenceStore();
    final updates = ForegroundDirectUpdates(
      installed: installed.channel,
      installedVersion: installed.version,
      preferences: store,
      history: store,
      check: ({cancel}) => const AndroidPreviewUpdateChecker()
          .check(installed.channel, cancel: cancel),
    );
    final installer = await LocalPreviewInstaller.available();
    final manualSave = installer && await LocalPreviewInstaller.manualSaveAvailable();
    if (!mounted) {
      updates.dispose();
      return;
    }
    setState(() {
      _directUpdates = updates..addListener(_onDirectUpdates);
      _previewInstaller = installer ? LocalPreviewInstaller(installed.channel) : null;
      _previewManualSave = manualSave;
    });
    await updates.foreground(
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
  }

  void _onDirectUpdates() {
    if (mounted) setState(() {});
  }

  Future<bool> _openDirectRelease(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  DirectUpdateSettings? _directUpdateSettings() {
    final updates = _directUpdates;
    return updates == null ? null : DirectUpdateSettings(
      installed: updates.installed,
      installedVersion: updates.installedVersion,
      preferences: updates,
      check: updates.manual,
      openLink: _openDirectRelease,
      availableOffer: updates.offer,
      sharedCheckBusy: updates.checking,
      install: _previewInstaller?.prepareAndHandoff,
      openSourceSettings: _previewInstaller?.openSourceSettings,
      isSourceReady: _previewInstaller?.isSourceReady,
      save: _previewManualSave ? _previewInstaller?.prepareAndSave : null,
      openDownloads: _previewManualSave ? _previewInstaller?.openDownloads : null,
    );
  }

  Widget _directUpdateNotice() {
    final updates = _directUpdates;
    final notice = updates?.notice;
    if (updates == null || notice == null) return const SizedBox.shrink();
    final copy = ocfStrings(context);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.system_update_outlined),
        title: Semantics(liveRegion: true,
          child: Text(copy.directUpdateAvailable(notice.asset.tag.substring(1))),
        ),
        trailing: IconButton(
          tooltip: copy.directUpdateClose,
          icon: const Icon(Icons.close),
          onPressed: updates.dismissNotice,
        ),
        onTap: () async {
          updates.dismissNotice();
          final opened = await showDirectUpdateOffer(context, notice, _openDirectRelease,
            installedVersion: updates.installedVersion,
            install: _previewInstaller?.prepareAndHandoff,
            openSourceSettings: _previewInstaller?.openSourceSettings,
            isSourceReady: _previewInstaller?.isSourceReady,
            save: _previewManualSave ? _previewInstaller?.prepareAndSave : null,
            openDownloads: _previewManualSave ? _previewInstaller?.openDownloads : null,
          );
          if (mounted && !opened) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(copy.directUpdateLinkFailed)),
            );
          }
        },
      ),
    );
  }

  Future<void> _loadWelcome() async {
    try {
      final dismissed = await widget.welcome.isDismissed();
      if (mounted && !dismissed) setState(() => _showWelcome = true);
    } on Exception {
      // A local storage failure must not block normal use.
    }
  }

  Future<void> _dismissWelcome() async {
    if (_welcomeBusy || !_showWelcome) return;
    setState(() {
      _welcomeBusy = true;
      _welcomeError = null;
    });
    try {
      await widget.welcome.dismiss();
      if (mounted) setState(() => _showWelcome = false);
    } on Exception {
      if (mounted) {
        setState(
          () => _welcomeError = const AppShellIssue(
            AppShellIssueKind.welcomeChoiceNotSaved,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _welcomeBusy = false);
    }
  }

  Future<void> _openWelcome() async {
    if (_tourOpen || _welcomeBusy) return;
    _tourOpen = true;
    try {
      final finished = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const WelcomePage()));
      if (mounted && finished == true) await _dismissWelcome();
    } finally {
      _tourOpen = false;
    }
  }

  Future<void> _loadLibrary() async {
    try {
      final library = await (widget.openLibrary ?? ManagedLibrary.open)();
      try {
        await WebBackupStore(library.root).initializePracticeCountingDefault();
      } on Exception {
        // Optional local counts must not make audio or the Library unavailable.
      }
      final existing = await library.list();
      final templateKeys = await _readTemplateKeys(library);
      if (_engine?.state != PlaybackState.playing &&
          _engine?.state != PlaybackState.paused) {
        unawaited(
          officialCacheAccess.use(
            () => OfficialTransfer.pruneAbandonedTemporary(library.root),
          ),
        );
      }
      MixDraft? saved;
      try {
        saved = await MixDraft.load(library.root);
      } on Object {
        /* Keep originals. */
      }
      if (mounted)
        setState(() {
          _library = library;
          _error ??= ManagedLibrary.desktopDataRoot?.startupFeedback;
          _media = existing;
          _templateKeys = templateKeys;
          if (saved != null) {
            _mix = saved;
            _releaseLocalPending();
            _useMix = true;
            _seconds = saved.timer;
            _fade = saved.fade;
            _volume = saved.master;
            _engine?.setVolume(_volume);
          }
        });
      if (mounted && _reminderAvailable) {
        final pending = _pendingReminderAction;
        if (pending != null) _receiveReminderAction(pending);
        unawaited(_refreshRemindersIfNeeded());
      }
    } on BackupRecoveryBlocked {
      if (mounted) setState(() => _backupRecoveryBlocked = true);
    } on ManagedStorageInUse {
      if (mounted)
        setState(() {
          _error = const AppShellIssue(AppShellIssueKind.storageInUse);
        });
    } on AppShellFormatException catch (error) {
      if (mounted) setState(() => _error = error.issue);
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _error = AppShellIssue(
            AppShellIssueKind.storageOpenFailed,
            originalEnglish: error.message,
          );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = const AppShellIssue(AppShellIssueKind.storageOpenFailed);
        });
      }
    }
  }

  bool get _backupPlaybackBusy =>
      _preparing ||
      _importing ||
      _engine?.state == PlaybackState.playing ||
      _engine?.state == PlaybackState.paused;

  Route<void>? _nativeBackupRoute;
  NativeBackupSaveReceipt? _lastNativeBackupSave;

  Future<void> _openNativeBackup() async {
    final library = _library;
    if (!mounted || library == null || _nativeBackupRoute?.isActive == true)
      return;
    final preparation = _backupPreparation ??= NativeBackupPreparation(
      target: library.root,
      retainReady: Platform.isAndroid,
    );
    final route = MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'backup/review'),
      builder: (_) => NativeBackupPage(
        preparation: preparation,
        root: library.root,
        lastSaved: _lastNativeBackupSave,
        onSaved: (saved) => _lastNativeBackupSave = saved,
        playbackBusy: () => _backupPlaybackBusy,
        onRestored: () async {
          final media = await library.list();
          final templateKeys = await _readTemplateKeys(library);
          final dismissed = await widget.welcome.isDismissed();
          if (!mounted) return;
          // Reload stable lists without replacing an unsaved mix draft.
          setState(() {
            _media = media;
            _templateKeys = templateKeys;
            _showWelcome = !dismissed;
          });
          _practiceChanges.value++;
          await widget.reloadAppearance?.call();
        },
      ),
    );
    _nativeBackupRoute = route;
    try {
      await Navigator.of(context).push<void>(route);
    } finally {
      if (identical(_nativeBackupRoute, route)) _nativeBackupRoute = null;
    }
  }

  String _roleName(MediaRole role) => libraryRoleName(ocfStrings(context), role);

  Future<void> _addAudio() async {
    final library = _library;
    if (library == null || _importing) return;
    final role = await showDialog<MediaRole>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(ocfStrings(context).libraryAudioKind),
        children: [
          for (final role in MediaRole.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, role),
              child: Text(_roleName(role)),
            ),
        ],
      ),
    );
    if (role == null || !mounted) return;
    final operation=AudioImportOperation();
    setState(() {
      _audioImport=operation;
      _importing = true;
      _error = null;
    });
    try {
      final imported = await operation.run(()=>library.pickAndImport(role));
      if (imported == null || operation.cancelled) return;
      final media = await library.list();
      if (mounted)
        setState(() {
          _media = media;
          _releaseLocalPending();
          _localSourceKind = AudioSourceKind.library;
          _selected = imported.key;
          _repeat = false;
        });
    } on AudioImportCancelled {
      // Existing Library and selection remain unchanged.
    } on FormatException catch (error) {
      if (mounted) {
        final copy = ocfStrings(context);
        final message = libraryActionMessage(copy, error);
        setState(() => _error = message);
        if (error is LibraryActionException &&
            error.issue == LibraryActionIssue.televisionPickerUnavailable) {
          // A TV with a long library may put the persistent inline message
          // below the viewport. Present the actual limitation where the user
          // made the selection, with a remote-focusable dismissal.
          await showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              content: Text(message),
              actions: [
                TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(copy.libraryDone),
                ),
              ],
            ),
          );
        }
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = ocfStrings(context).libraryImportFailed,
        );
    } finally {
      if (mounted) setState(() { _importing=false; _audioImport=null; });
      operation.dispose();
    }
  }

  void _releaseLocalPending() {
    final previous = _localPending;
    _localPending = null;
    if (previous != null) unawaited(previous.close());
  }

  void _rememberManagedSource(LocalAudio item) {
    if (!mounted) return;
    setState(() => _media = [
      for (final previous in _media) if (previous.key != item.key) previous,
      item,
    ]);
  }

  void _chooseLocalSource(AudioSourceChoice<Object>? choice) {
    if (!mounted || choice == null || _preparing || _importing || _hasPlayback(_state)) {
      if (choice?.value case final QuickPlayFileLease lease) unawaited(lease.close());
      return;
    }
    setState(() {
      _releaseLocalPending();
      _localSourceKind = choice.kind;
      _repeat = false;
      _selected = null;
      switch (choice.value) {
        case final QuickPlayFileLease lease: _localPending = lease;
        case final LocalAudio item: _selected = item.key;
        case final NoiseColor color: _noise = color;
      }
    });
  }

  LocalAudio? get _source {
    if (_localPending case final lease?) return lease.audio;
    for (final item in _media) {
      if (item.key == _selected) return item;
    }
    return null;
  }

  Future<Set<String>> _readTemplateKeys(ManagedLibrary library) async {
    try {
      return (await PersonalTakeIndex(library.root).read()).values.toSet();
    } on Object {
      // A damaged index must not hide recordings or block Library access.
      return const {};
    }
  }

  bool _isTemplateTake(LocalAudio audio) =>
      audio.origin == MediaOrigin.templateTake ||
      (audio.origin != MediaOrigin.excerpt &&
          _templateKeys.contains(audio.key));

  Future<void> _renameRecording(LocalAudio item) async {
    final library = _library;
    if (library == null || _importing || _preparing) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameLibraryAudio(item: item),
    );
    if (name == null || !mounted) return;
    final copy = ocfStrings(context);
    setState(() => _importing = true);
    String message;
    try {
      await library.rename(item, name);
      final media = await library.list();
      if (mounted) setState(() => _media = media);
      message = copy.libraryRenamed;
    } on FormatException catch (error) {
      message = libraryActionMessage(copy, error);
    } catch (_) {
      message = copy.libraryRenameFailed;
    } finally {
      if (mounted) setState(() => _importing = false);
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _editPersonalBed(LocalAudio item)async{
    final library=_library;if(library==null||_importing||_preparing||item.role!=MediaRole.signalBed)return;
    final details=await editPersonalAudioDetails(context,title:item.title,signalBed:true,focusLevel:item.personalFocusLevel);
    if(details==null||!mounted)return;final copy=ocfStrings(context);setState(()=>_importing=true);String message;
    try{await library.updatePersonalDetails(item,details.title,details.focusLevel);final media=await library.list();if(mounted)setState(()=>_media=media);message=copy.libraryRenamed;}
    catch(_){message=copy.libraryRenameFailed;}finally{if(mounted)setState(()=>_importing=false);}
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
  }

  Future<void> _copyRecordingFlac(LocalAudio item)async{
    final library=_library;
    if(library==null||_importing||_preparing||item.extension!='wav'||!{MediaRole.narration,MediaRole.affirmation}.contains(item.role)||!library.isStandalone(item))return;
    final copy=RecordingFlacCopy(context);
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(copy.action),content:Text(copy.explanation),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(copy.cancel)),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(copy.action)),
      ]));
    if(accepted!=true||!mounted)return;
    setState(()=>_importing=true);
    String message;
    try{
      final stem=item.title.replaceFirst(RegExp(r'\.wav$',caseSensitive:false),'');
      final suffix=' (${copy.suffix}).flac';
      final name='${stem.length+suffix.length<=256?stem:stem.substring(0,256-suffix.length)}$suffix';
      await library.saveRecordingFlacCopy(item,name);
      await _reloadQuickPresetLibrary();
      message=copy.saved;
    }catch(_){message=copy.failed;}
    finally{if(mounted)setState(()=>_importing=false);}
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
  }

  Future<void> _deleteRecording(LocalAudio item) async {
    final library = _library;
    if (library == null || _importing || _preparing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(ocfStrings(context).libraryDeleteConfirmation),
        content: Text(
          ocfStrings(context).libraryDeleteWarning(item.title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ocfStrings(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(ocfStrings(context).libraryRemoveTitle),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        _importing ||
        _preparing ||
        _state == PlaybackState.playing ||
        _state == PlaybackState.paused)
      return;
    final copy = ocfStrings(context);
    setState(() => _importing = true);
    String? message;
    AudioInUse? blocked;
    try {
      await RecordingRemoval(library)
          .remove(item, openMix: _mix.files.whereType<String>().toSet());
      final media = await library.list();
      if (mounted)
        setState(() {
          _media = media;
          if (_selected == item.key) _selected = null;
        });
      message = copy.libraryDeleted;
    } on AudioInUse catch (error) {
      blocked = error;
    } on FormatException catch (error) {
      message = libraryActionMessage(copy, error);
    } catch (_) {
      message = copy.libraryRemoveFailed;
    } finally {
      if (mounted) setState(() => _importing = false);
    }
    if (!mounted) return;
    if (blocked case final references?) {
      final shelf = MorningSessionStore(library);
      final editable = <String>{};
      final bedReplacementIds = <String>{};
      for (final session in references.sessions) {
        if (await shelf.canDeleteLocalSession(session.id)) {
          editable.add(session.id);
          final timeline = (await shelf.load(session.id)).recipe?.timeline;
          if (timeline != null) {
            final targets = savedBedUses(timeline, item.key);
            if (targets.direct.isNotEmpty || targets.linked.isNotEmpty) {
              bedReplacementIds.add(session.id);
            }
          }
        }
      }
      WorkingTimeline? working;
      if (references.blocks.any((b) => b.timelineTitle != null)) {
        try {
          final current = await TimelineStore(library.root).read();
          if (savedBedUses(current.timeline, item.key).direct.isNotEmpty) {
            working = current;
          }
        } on Exception {
          // Keep the exact blocker list available even when the draft is busy.
        }
      }
      if (!mounted) return;
      final reviewed = working;
      await showDialog<void>(
        context: context,
        builder: (_) => AudioReferencesDialog(
          title: item.title,
          references: references,
          editableIds: editable,
          replaceAll: () => _replaceAudioEverywhere(item),
          bedReplacementIds: bedReplacementIds,
          replaceBed: (id) => _replaceReferencedBed(shelf, id, item),
          replaceWorkingBed: reviewed == null
              ? null
              : () => _replaceWorkingTimelineBed(reviewed, item),
          editSession: (id) => _editReferencedSession(shelf, id),
          editBlock: (reference) => _timeline(audioReference: reference),
        ),
      );
    } else if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _replaceAudioEverywhere(LocalAudio old) async {
    final library = _library;
    if (library == null || !mounted || _importing ||
        _preparing || _hasPlayback(_state)) return;
    final copy = ocfStrings(context);
    try {
      final media = await library.inspect();
      if (!mounted) return;
      final choices = media.where((item) =>
        library.isStandalone(item) && ReplaceAudioReferences.compatible(old, item)
      ).toList();
      final replacement = ReplaceAudioReferences(library);
      final result = await Navigator.of(context).push<ReplaceAudioResult>(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'library/replace-audio-everywhere'),
          builder: (_) => AudioReplacementPage(
            original: old,
            choices: choices,
            library: library,
            focusDownloads: _quickPresetDownloads,
            review: (item) => replacement.prepare(old, item, _mix),
            apply: (plan) async {
              if (!mounted || _importing || _preparing || _hasPlayback(_state)) {
                throw const AudioSwapStale();
              }
              setState(() => _importing = true);
              try {
                await replacement.apply(
                  plan,
                  openMix: () => _mix,
                  isIdle: () => mounted && !_preparing && !_hasPlayback(_state),
                  updateOpenMix: (oldKey, newKey) {
                    if (!mounted) return;
                    setState(() {
                      for (final (index, key) in _mix.files.indexed) {
                        if (key == oldKey) _mix.files[index] = newKey;
                      }
                    });
                  },
                );
                var deleted = false;
                if (plan.canDelete && mounted &&
                    !_preparing && !_hasPlayback(_state)) {
                  try {
                    await RecordingRemoval(library).remove(
                      old, openMix: _mix.files.whereType<String>().toSet(),
                    );
                    deleted = true;
                  } catch (_) {
                    // A changed reference or unavailable file must never
                    // turn a completed swap into an unverified deletion.
                  }
                }
                if (mounted) {
                  try {
                    final updated = await library.list();
                    if (mounted) setState(() {
                      _media = updated;
                      if (_selected == old.key && deleted) _selected = null;
                    });
                  } catch (_) {
                    // A refresh failure does not undo the confirmed swap.
                  }
                }
                return deleted
                    ? ReplaceAudioResult.deletedOriginal
                    : ReplaceAudioResult.keptOriginal;
              } finally {
                if (mounted) setState(() => _importing = false);
              }
            },
          ),
        ),
      );
      if (!mounted || result == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result == ReplaceAudioResult.deletedOriginal
          ? copy.audioReplaceDeleted : copy.audioReplaceKept)),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(copy.audioReplaceReviewAgain)),
      );
    }
  }

  Future<void> _replaceWorkingTimelineBed(
    WorkingTimeline reviewed,
    LocalAudio oldBed,
  ) async {
    final library = _library;
    if (!mounted || library == null || _preparing || _hasPlayback(_state)) return;
    final copy = ocfStrings(context);
    try {
      final media = await library.list();
      if (!mounted) return;
      final result = await Navigator.of(context).push<SavedBedSwapResult>(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'library/replace-working-bed'),
          builder: (_) => SavedBedReplacementPage(
          focusDownloads: _quickPresetDownloads,
            library: library,
            timeline: reviewed.timeline,
            oldBed: oldBed,
            media: media,
            working: true,
            save: (key) async {
              try {
                await TimelineStore(library.root).updateWorking(reviewed, (current) async {
                  if (_preparing || _hasPlayback(_engine?.state)) {
                    throw FormatException(copy.savedBedSwapStopPlayback);
                  }
                  final inventory = {for (final item in await library.inspect()) item.key: item};
                  if (!inventory.containsKey(oldBed.key) || !inventory.containsKey(key)) {
                    throw FormatException(copy.workingTimelineChanged);
                  }
                  return replaceSavedBeds(current, oldBed.key, key, inventory);
                });
              } on WorkingTimelineChanged {
                throw FormatException(copy.workingTimelineChanged);
              }
            },
          ),
        ),
      );
      if (!mounted) return;
      final updatedMedia = await library.list();
      if (!mounted) return;
      setState(() => _media = updatedMedia);
      if (result?.editIndex case final index?) {
        final block = reviewed.timeline.blocks[index];
        await _timeline(audioReference: (
          timelineTitle: reviewed.timeline.title,
          index: index,
          blockTitle: block.title,
          recipe: jsonEncode(block.toJson()),
        ));
      }
      if (result?.applied == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(copy.workingBedSwapSaved)),
        );
      }
    } on Exception {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(copy.savedBedSwapFailed)),
      );
    }
  }

  Future<void> _replaceReferencedBed(
    MorningSessionStore shelf,
    String id,
    LocalAudio oldBed,
  ) async {
    final library = _library;
    if (!mounted || library == null || _preparing || _hasPlayback(_state)) return;
    final l10n = ocfStrings(context);
    try {
      final saved = await shelf.load(id);
      final timeline = saved.recipe?.timeline;
      if (timeline == null || !await shelf.canEditNamedTimeline(id)) {
        throw FormatException(l10n.libraryReferencedSessionStale);
      }
      final media = await library.list();
      if (!mounted) return;
      final result = await Navigator.of(context).push<SavedBedSwapResult>(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'library/replace-saved-bed'),
          builder: (_) => SavedBedReplacementPage(
          focusDownloads: _quickPresetDownloads,
            library: library,
            timeline: timeline,
            oldBed: oldBed,
            media: media,
            save: (key) async {
              if (_preparing || _hasPlayback(_engine?.state)) {
                throw FormatException(l10n.savedBedSwapStopPlayback);
              }
              await shelf.replaceNamedTimelineBed(
                saved, oldKey: oldBed.key, newKey: key,
              );
            },
          ),
        ),
      );
      if (!mounted) return;
      final updatedMedia = await library.list();
      if (!mounted) return;
      setState(() => _media = updatedMedia);
      if (result?.editIndex case final index?) {
        final block = timeline.blocks[index];
        await _editReferencedSession(
          shelf,
          id,
          audioReference: (
            timelineTitle: timeline.title,
            index: index,
            blockTitle: block.title,
            recipe: jsonEncode(block.toJson()),
          ),
        );
      }
      if (result?.applied == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.savedBedSwapSaved)),
        );
      }
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bedSwapMessage(l10n, error.message))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.savedBedSwapFailed)),
        );
      }
    }
  }

  Future<void> _editReferencedSession(
    MorningSessionStore shelf,
    String id, {
    TimelineAudioReference? audioReference,
  }) async {
    final library = _library;
    if (library == null || !mounted || _preparing || _hasPlayback(_state)) return;
    final l10n = ocfStrings(context);
    try {
      final saved = await shelf.load(id);
      final recipe = saved.recipe;
      if (recipe == null || !await shelf.canDeleteLocalSession(id)) {
        throw FormatException(l10n.libraryReferencedSessionStale);
      }
      if (!mounted) return;
      final timeline = recipe.timeline;
      if (timeline == null) {
        final media = await library.list();
        if (!mounted) return;
        await openSavedMixEditor(
          context,
          title: recipe.title,
          mix: recipe.mix,
          media: media,
          library: library,
          focusDownloads: _quickPresetDownloads,
          onMediaAdded: _rememberManagedSource,
          onSave: (title, mix) async {
            await shelf.replaceNamedMix(id, title, mix);
          },
        );
        return;
      }
      var currentId = id;
      final selection = await Navigator.of(context).push<TimelinePlayback>(
        MaterialPageRoute(
          builder: (_) => TimelinePage(
          focusDownloads: _quickPresetDownloads,
            library: library,
            media: _media,
            starter: timeline,
            starterArtwork: saved.artwork,
            editingNamedSession: true,
            audioReference: audioReference,
            saveNamedSession: (selection) async {
              final replacement = await shelf.replaceNamedTimeline(
                currentId, selection.timeline, artwork: selection.artwork,
              );
              currentId = replacement.id;
            },
          ),
        ),
      );
      if (selection != null && mounted) await _startCustomTimeline(selection);
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.libraryOpenSessionFailed)),
        );
      }
    }
  }

  Future<LocalAudio?> _showExcerpt(
    ManagedLibrary library,
    NativeEngine engine,
    ClipSource source, {
    bool trimCopy = false,
  }) => Navigator.of(context).push<LocalAudio>(
    MaterialPageRoute(
      builder: (_) => ClipPage(
        library: library,
        source: source,
        engine: engine,
        trimCopy: trimCopy,
      ),
    ),
  );

  Future<void> _excerpt(LocalAudio source) async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null) return;
    final saved = await _showExcerpt(library, engine, (
      path: library.pathOf(source),
      title: source.title,
      seconds: source.seconds,
      role: source.role,
    ), trimCopy: true);
    if (saved == null || !mounted) return;
    final media = await library.list();
    if (mounted) setState(() => _media = media);
  }

  void _showTrimOpenError(String message) {
    if (!mounted) return;
    setState(() => _error = message);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAudioExcerpt() async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || _importing || _preparing) return;
    final l10n = ocfStrings(context);
    final operation=AudioImportOperation();
    setState(() {
      _audioImport=operation;
      _importing = true;
      _error = null;
    });
    try {
      final saved = await operation.run(()=>library.withPickedAudio<LocalAudio>((
        file,
        name,
      ) async {
        operation.check();
        operation.update(AudioImportStage.verifying);
        final path = file.path;
        final seconds = await NativeEngine.probeExcerptInBackground(path);
        if (!seconds.isFinite || seconds <= 0 || seconds > 86400) {
          throw FormatException(l10n.libraryReadAudioFailed);
        }
        operation.check();
        if (!mounted) return null;
        return _showExcerpt(library, engine, (
          path: path,
          title: name,
          seconds: seconds,
          role: MediaRole.signalBed,
        ));
      }));
      if (saved == null || !mounted) return;
      final media = await library.list();
      if (mounted) setState(() => _media = media);
    } on AudioImportCancelled {
      // Opening/decoding the excerpt was cancelled.
    } on FormatException catch (error) {
      _showTrimOpenError(excerptOpenMessage(l10n, error));
    } on PlatformException catch (error) {
      _showTrimOpenError(excerptPickerMessage(l10n, error.message));
    } catch (_) {
      _showTrimOpenError(
        l10n.libraryOpenAudioRetry,
      );
    } finally {
      if (mounted) setState(() { _importing=false; _audioImport=null; });
      operation.dispose();
    }
  }


  void _showDownloadCompleted(String Function(AppLocalizations) message) {
    if (mounted) widget.downloadCompletion?.show(message(ocfStrings(context)));
  }

  late final _bedAudition = BedAuditionSettings(
    canPlay: () => mounted && _engine != null &&
        !_preparing && !_importing && !_hasPlayback(_engine?.state),
    volume: () => _volume,
  );
  late final _libraryAudition=BedAuditionController(_bedAudition,isCurrent:()=>mounted&&_tab==1&&ModalRoute.of(context)?.isCurrent==true);
  late final _quickPresetDownloads = QuickPresetDownloads(
    onCompleted: _showDownloadCompleted,
    bedAudition: _bedAudition,
  )..addListener(_refreshAfterQuickDownload);
  bool _quickPresetWasBusy = false;

  void _refreshAfterQuickDownload() {
    final busy = _quickPresetDownloads.busy;
    if (!busy && _quickPresetWasBusy) {
      unawaited(_reloadQuickPresetLibrary());
    }
    _quickPresetWasBusy = busy;
  }

  Future<void> _reloadQuickPresetLibrary() async {
    final library = _library;
    if (library == null) return;
    try {
      final items = await library.list();
      if (mounted) setState(() => _media = items);
    } catch (_) {
      // The user can retry opening the Library.
    }
  }

  QuickPlayFileLease? _quickPlaybackFile;
  QuickPlayFileLease? _quickPlaybackBackground;
  bool _keepingPlayingSource=false;
  final _keptPlayingSourceLeases=Set<QuickPlayFileLease>.identity();
  List<QuickPlayFileLease> get _keepablePlayingSources=>!_privateSourcesEnabled||!_hasPlayback(_state)?const []:<QuickPlayFileLease>{
    if(_quickPlaybackFile case final lease? when lease.rolePinned)lease,
    if(_quickPlaybackBackground case final lease? when lease.rolePinned)lease,
  }.where((lease)=>!_keptPlayingSourceLeases.contains(lease)).toList();
  Future<void> _keepPlayingSource(QuickPlayFileLease lease) async {
    final library=_library;if(library==null||_keepingPlayingSource||_savingPlayingQuickFavorite||!_keepablePlayingSources.contains(lease))return;
    final copy=ocfStrings(context);_favoriteHeldFiles.add(lease);_keepingPlayingSource=true;_signalPlayer();
    try {
      final saved=await library.importQuickPlayLease(lease,lease.audio.role);
      if(saved.role!=lease.audio.role)throw const SourceException(SourceFailure.roleConflict);
      await recordPrivateSourceKeep(lease,saved);
      if(identical(lease,_quickPlaybackFile)||identical(lease,_quickPlaybackBackground))_keptPlayingSourceLeases.add(lease);
      await _reloadQuickPresetLibrary();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(sourceKeptMessage(context))));
    }on SourceException catch(error){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(error.failure==SourceFailure.roleConflict?sourceRoleConflict(context):copy.audioSourceFailed)));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(copy.audioSourceFailed)));}
    finally{
      _favoriteHeldFiles.remove(lease);
      if(!mounted||(!identical(lease,_quickPlaybackFile)&&!identical(lease,_quickPlaybackBackground)))await lease.close();
      _keepingPlayingSource=false;if(mounted)_signalPlayer();
    }
  }


  void _retireQuickFile(QuickPlayFileLease? lease) {
    _keptPlayingSourceLeases.remove(lease);
    if (lease != null && !_favoriteHeldFiles.contains(lease)) {
      unawaited(lease.close());
    }
  }

  Future<void> _savePlayingQuickFavorite() async {
    final library = _library;
    final active = _playingQuickFavoriteRequest;
    if (library == null || active == null ||
        _savingPlayingQuickFavorite || _keepingPlayingSource || !_hasPlayback(_state)) return;
    final copy = ocfStrings(context);
    final levels = _quickMixLevels;
    final snapshot = levels == null ? active :
        active.withLevels(levels.primary, levels.background);
    final held = <QuickPlayFileLease>{
      if (snapshot.externalFile case final file?) file,
      if (snapshot.backgroundExternalFile case final file?) file,
    };
    // Retain app-private picker files until the dialog and any explicitly
    // requested copy complete, even if playback ends while the dialog is up.
    _favoriteHeldFiles.addAll(held);
    _savingPlayingQuickFavorite = true;
    _signalPlayer();
    var saved = false;
    try {
      final name = await askQuickPlayFavoriteName(context, snapshot);
      if (name == null || !mounted) return;
      await _saveQuickFavorite(library, name, snapshot);
      saved = true;
    } on SourceException catch(error) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(error.failure==SourceFailure.roleConflict?sourceRoleConflict(context):copy.prFavoriteFailed)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(copy.prFavoriteFailed)),
        );
      }
    } finally {
      _favoriteHeldFiles.removeAll(held);
      for (final file in held) {
        if (!mounted ||
            (!identical(file, _quickPlaybackFile) &&
             !identical(file, _quickPlaybackBackground))) {
          await file.close();
        }
      }
      _savingPlayingQuickFavorite = false;
      if (mounted) {
        _signalPlayer();
        // If the player stopped while the dialog was open, report success
        // only after its now-unneeded temporary leases are retired.
        if (saved) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(copy.quickFavoriteSaved)),
        );
      }
    }
  }

  Future<QuickPlayRequest> _resolveQuickFavorite(
    ManagedLibrary library, QuickPlayFavorite favorite,
  ) async {
    final copy = ocfStrings(context);
    final media = await library.list();
    LocalAudio? find(String? key) => media.where((item) =>
        item.key == key && !_isTemplateTake(item)).firstOrNull;
    final source = find(favorite.sourceKey);
    final background = find(favorite.backgroundKey);
    final cue=favorite.intervalCue;
    final cueAudio=find(cue?.audioKey);
    if (source == null || (favorite.backgroundKey != null && background == null) ||
        (cue?.audioKey!=null && (cueAudio==null||cueAudio.seconds>IntervalFocusCue.maxSeconds))) {
      throw FormatException(copy.quickFavoriteMissing);
    }
    OfficialFocusBed? bed;
    if (favorite.focusSource) {
      final beds = await loadQuickPlayFocusBeds();
      bed = beds.where((item) => item.key == source.key).firstOrNull;
      if (bed == null || await findInstalledOfficialFocusBed(library, bed) == null) {
        throw FormatException(copy.quickFavoriteMissing);
      }
    }
    final wall = favorite.wallMinute;
    final endAt = wall == null ? null :
        nextQuickPlayEnd(DateTime.now(), wall ~/ 60, wall % 60);
    if (wall != null && endAt == null) {
      throw FormatException(copy.quickInvalidEnd);
    }
    return QuickPlayRequest(
      source: source, focusBed: bed, loop: favorite.loop,
      background: QuickBackground.values.byName(favorite.background),
      backgroundFile: background, backgroundGain: favorite.backgroundGain,
      primaryGain: favorite.primaryGain, loopBackground: favorite.loopBackground,
      isFocusSource: favorite.focusSource, durationSeconds: favorite.durationSeconds,
      endAt: endAt,intervalCue:cue,
    );
  }

  Future<void> _saveQuickFavorite(
    ManagedLibrary library, String name, QuickPlayRequest request,
  ) async {
    // This callback is invoked only after the listener explicitly saves and
    // confirms that any temporary files will be imported into their Library.
    final source = request.externalFile == null ? request.source :
        await library.importQuickPlayLease(request.externalFile!, request.externalFile!.favoriteRole(background:false));
    final background = request.backgroundExternalFile == null ? request.backgroundFile :
        await library.importQuickPlayLease(request.backgroundExternalFile!, request.backgroundExternalFile!.favoriteRole(background:true));
    if(request.externalFile?.rolePinned==true&&source.role!=request.externalFile!.audio.role||request.backgroundExternalFile?.rolePinned==true&&background?.role!=request.backgroundExternalFile!.audio.role)throw const SourceException(SourceFailure.roleConflict);
    if(request.externalFile case final lease? when lease.rolePinned)await recordPrivateSourceKeep(lease,source);
    if(request.backgroundExternalFile case final lease? when lease.rolePinned&&background!=null)await recordPrivateSourceKeep(lease,background);
    for(final lease in [request.externalFile,request.backgroundExternalFile]){if(lease!=null&&lease.rolePinned&&(identical(lease,_quickPlaybackFile)||identical(lease,_quickPlaybackBackground)))_keptPlayingSourceLeases.add(lease);}
    final media = await library.list();
    bool exists(LocalAudio item) => media.any((row) =>
        row.key == item.key && !_isTemplateTake(row));
    final cue=request.intervalCue;
    if (!exists(source) || (background != null && !exists(background)) ||
        (cue?.audioKey!=null&&!media.any((item)=>item.key==cue!.audioKey &&
          !_isTemplateTake(item)&&item.seconds<=IntervalFocusCue.maxSeconds))) {
      throw const FormatException('Saved Quick Play audio is unavailable.');
    }
    await WebBackupStore(library.root).saveQuickPlayFavorite(QuickPlayFavorite(
      name: name, sourceKey: source.key, focusSource: request.isFocusSource,
      loop: request.loop, background: request.background.name,
      primaryGain: request.primaryGain, backgroundGain: request.backgroundGain,
      loopBackground: request.loopBackground, backgroundKey: background?.key,
      durationSeconds: request.durationSeconds,intervalCue:cue,
      wallMinute: request.endAt == null ? null :
          request.endAt!.hour * 60 + request.endAt!.minute,
    ));
    if (mounted) {
      setState(() => _media = media);
      _quickFavoriteChanges.value++;
    }
  }

  /// The Labs lesson shares the normal engine, audio-focus guard and platform
  /// metadata. It never opens a second output or starts audio implicitly.
  Future<bool> _startEnergyBarAudio(
    EnergyBarAudioPreferences settings,
    double duration,
    VisualAudioScene scene,
  ) async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || !mounted || _preparing ||
        _importing || _hasPlayback(engine.state) || !settings.hasAudio) {
      return false;
    }
    setState(() => _preparing = true);
    _signalPlayer();
    try {
      final media = await library.list();
      final resolved = await resolveVisualAudioForPlayback(
        settings, library, media, await _readTemplateKeys(library),
        await visualOfficialBeds(),
      );
      final plan = energyBarAudioBlock(
        settings: settings,
        duration: duration,
        scene: scene,
        bedPath: resolved.bed == null ? null : library.pathOf(resolved.bed!),
        narrationPath: resolved.narration == null
            ? null : library.pathOf(resolved.narration!),
      );
      if (!mounted || !await playbackEffects.allow(context) || !mounted ||
          _hasPlayback(engine.state)) return false;
      final title = switch (scene) { VisualAudioScene.stillwater => pacingCopy(context, '3D visual practice', 'Práctica visual 3D', 'Prática visual 3D', 'Pratique visuelle 3D', '3D 视觉练习'), VisualAudioScene.focusFlight => 'Focus 15 → 21', VisualAudioScene.paths => pacingCopy(context,'Paths · Guided backgrounds','Caminos · Fondos guiados','Caminhos · Fundos guiados','Chemins · Arrière-plans guidés','路径 · 引导背景'), VisualAudioScene.conversionBox3D => pacingCopy(context,'Energy Conversion Box · 3D', 'Caja de conversión de energía · 3D', 'Caixa de conversão de energia · 3D', 'Boîte de conversion d’énergie · 3D','能量转换盒 · 3D'), VisualAudioScene.energyBar => VisualPracticeCopy.of(context).t(
        'Learn Energy Bar Tool', 'Aprende la barra de energía',
        'Aprenda a barra de energia', 'Apprendre la barre d’énergie',
      ) };
      final visualMode = scene != VisualAudioScene.energyBar ? 'Visual practice' : 'Focus 10';
      await preparePlayback(title: title, subtitle: PlaybackCopy(ocfStrings(context)).playbackMode(visualMode));
      if (!mounted || _hasPlayback(engine.state)) return false;
      _collectPractice(engine);
      _collectPersonalFunction(engine);
      _pendingPractice = null;
      _pendingPersonalFunction = null;
      // Recall only an explicitly saved overall practice level at explicit
      // audio start, never on mere entry to the visual practice settings.
      if (settings.masterGain case final volume?) {
        engine.setVolume(volume);
        _volume = volume;
      }
      engine.playVisualPracticeMix(plan,
        ambiencePath: resolved.ambience == null ? null : library.pathOf(resolved.ambience!),
        ambienceGain: settings.ambienceGain,
      );
      _clearArtwork();
      _playingOfficial = false;
      _playingTitle = title;
      _playingMode = visualMode;
      setState(() => _media = media);
      _read();
      return true;
    } finally {
      if (mounted) {
        setState(() => _preparing = false);
        _signalPlayer();
      }
    }
  }

  bool get _privateSourcesEnabled=>privateSourcePickerEnabled;
  Future<Object?> _pickPrivateSources(BuildContext ctx,{required List<MediaRole> roles,bool managedOnly=false}) async {
    final library=_library;if(library==null)return null;
    return openPrivateSourcePicker(ctx,library,roles:roles,audition:_bedAudition,onSaved:_reloadQuickPresetLibrary,managedOnly:managedOnly);
  }
  Future<void> _openPrivateSourcesFromLibrary() async {
    final result=await _pickPrivateSources(context,roles:const [MediaRole.completeRecording,MediaRole.signalBed,MediaRole.ambience]);
    if(result==null)return;
    if(!mounted){if(result is QuickPlayFileLease)await result.close();return;}
    await _openQuickPlay(sourceSelection:result);
  }
  Future<void> _openQuickPlay({QuickPlayFavorite? favorite,Object? sourceSelection}) async {
    final library = _library;
    final engine = _engine;
    if (library == null ||
        engine == null ||
        _preparing ||
        _importing ||
        _hasPlayback(engine.state)) {
      if(sourceSelection is QuickPlayFileLease)await sourceSelection.close();
      return;
    }
    final l10n = ocfStrings(context);
    final sourceAudio=sourceSelection is QuickPlayFileLease?sourceSelection.audio:sourceSelection is LocalAudio?sourceSelection:null;
    final initialSelection=sourceAudio!=null?QuickPlayRequest(source:sourceAudio,externalFile:sourceSelection is QuickPlayFileLease?sourceSelection:null,loop:false,background:QuickBackground.none,backgroundGain:.25,durationSeconds:null,endAt:null):favorite==null?null:await _resolveQuickFavorite(library,favorite);
    final setupMedia = favorite == null ? _media : await library.list();
    if(!mounted){if(sourceSelection is QuickPlayFileLease)await sourceSelection.close();return;}
    final selection = await Navigator.of(context).push<QuickPlayRequest>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'play/quick'),
        builder: (_) => QuickPlayPage(
          media: setupMedia.where((item) => !_isTemplateTake(item)).toList(),
          auditionSettings: _bedAudition,
          auditionLibrary: library,
          initialSelection: initialSelection,
          initialFavoriteName: favorite?.name,
          saveFavorite: (name, request) => _saveQuickFavorite(library, name, request),
          downloadStatus: QuickPresetDownloadStatus(
            downloads: _quickPresetDownloads,
            showResult: true,
          ),
          chooseFocus: (context) async {
            if(_privateSourcesEnabled)return pickQuickPlayFocusBed(context,library:library,load:loadQuickPlayFocusBeds,quickDownloads:_quickPresetDownloads);
            final picked = await pickOfficialFocusBed(context,
              library: library, load: loadQuickPlayFocusBeds,
              quickDownloads: _quickPresetDownloads, searchable: true,
            );
            return picked == null ? null : (audio: picked.$2, bed: picked.$1);
          },
          importReminderAudio:()=>library.pickAndImport(MediaRole.ambience),
          pickSources:_privateSourcesEnabled?(ctx,{required bool background})=>_pickPrivateSources(ctx,roles:background?const [MediaRole.signalBed,MediaRole.ambience]:const [MediaRole.completeRecording,MediaRole.signalBed,MediaRole.ambience]):null,
          pickExternalAudio: ManagedLibrary.quickExternalPickerAvailable
              ? library.pickQuickPlayFile
              : null,
        ),
      ),
    );
    if (selection == null) return;
    final external = selection.externalFile;
    final backgroundExternal = selection.backgroundExternalFile;
    Future<void> closeSelectedFiles() async {
      await external?.close();
      if (!identical(external, backgroundExternal)) await backgroundExternal?.close();
    }
    if (!mounted || _preparing || _importing || _hasPlayback(engine.state)) {
      await closeSelectedFiles();
      return;
    }
    var playingSelection = false;
    setState(() {
      _preparing = true;
      _error = null;
    });
    _signalPlayer();
    try {
      final media = await library.list();
      final selected = external?.audio ?? media
          .where((item) => item.key == selection.source.key)
          .firstOrNull;
      if (selected == null) throw FormatException(l10n.quickStartFailed);
      final ambienceAsset = selection.background.asset;
      LocalAudio? selectedBackground;
      if (selection.background == QuickBackground.customFile) {
        selectedBackground = backgroundExternal?.audio ?? media
            .where((item) => item.key == selection.backgroundFile?.key)
            .firstOrNull;
        if (selectedBackground == null) throw FormatException(l10n.quickBackgroundUnavailable);
      }
      final ambience = selectedBackground != null
          ? backgroundExternal?.path ?? library.pathOf(selectedBackground)
          : ambienceAsset == null ? null
          : await quickPlayAmbiencePath(library.root, ambienceAsset);
      if (!mounted) return;
      final mode = l10n.quickPlay;
      final endAt = selection.endAt;
      if (endAt != null && !validQuickPlayEnd(DateTime.now(), endAt)) {
        throw FormatException(l10n.quickInvalidEnd);
      }
      if (!mounted || !await playbackEffects.allow(context)) return;
      if (!mounted || _hasPlayback(engine.state)) return;
      if (endAt != null && !validQuickPlayEnd(DateTime.now(), endAt)) {
        throw FormatException(l10n.quickInvalidEnd);
      }
      final token = await preparePlayback(
        title: selection.focusBed?.displaySelectionTitle(l10n, selected.title) ??
            selected.title,
        subtitle: selection.background.systemSubtitle(mode, l10n),
      );
      if (!mounted || _hasPlayback(engine.state)) return;
      if (endAt != null && !validQuickPlayEnd(DateTime.now(), endAt)) {
        throw FormatException(l10n.quickInvalidEnd);
      }
      _collectPractice(engine);
      _collectPersonalFunction(engine);
      _pendingPractice = null;
      _pendingPersonalFunction = null;
      final limit = selection.audioTimeLimit;
      NativeIntervalCue? interval;
      if(selection.intervalCue case final cue?) {
        final source=media.where((item)=>item.key==cue.audioKey&&!_isTemplateTake(item)).firstOrNull;
        if(cue.audioKey!=null&&(source==null||source.seconds>IntervalFocusCue.maxSeconds)) {
          throw FormatException(l10n.quickFavoriteMissing);
        }
        interval=(blockIndex:0,periodFrames:cue.frames,kind:cue.kind.index+1,gain:cue.gain,
          path:source==null?null:library.pathOf(source));
      }
      engine.playMix(
        files: [external?.path ?? library.pathOf(selected), ambience, null],
        gains: selection.nativeGains,
        reserveQuickPrimaryHeadroom: selection.hasBackground,
        intervalCue:interval,
        noise: selection.background.noise,
        loopMask: (selection.loop ? 1 : 0) | (selection.repeatFileBackground ? 2 : 0),
        stopAfter: limit,
        endAt: endAt,
        fade: selection.audioFadeSeconds,
        speechOffset: 0,
        speechLength: 0,
        speechGap: 0,
        ambienceCrossfade: 0,
      );
      final previousExternal = _quickPlaybackFile;
      final previousBackground = _quickPlaybackBackground;
      _quickPlaybackFile = external;
      _quickPlaybackBackground = backgroundExternal;
      playingSelection = true;
      _retireQuickFile(previousExternal);
      if (previousBackground != null && !identical(previousBackground, previousExternal)) {
        _retireQuickFile(previousBackground);
      }
      _clearArtwork();
      _playingOfficial = false;
      _playingTitle = selected.title;
      _playingMode = 'Quick Play';
      _playingBackground = selection.background;
      _playingBackgroundTitle = selectedBackground?.title;
      _quickMixLevels = selection.hasBackground
          ? (
              focus: selection.isFocusSource,
              primary: selection.primaryGain,
              background: selection.backgroundGain,
            )
          : null;
      _playingQuickFocusBed = selection.focusBed;
      _playingQuickFavoriteRequest = selection;
      _quickPlaybackEnd = endAt;
      _showSystemCover(token);
      setState(() => _media = media);
      _read();
      _openNowPlaying();
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.quickStartFailed);
    } finally {
      if (!playingSelection) await closeSelectedFiles();
      if (mounted) {
        setState(() => _preparing = false);
        _signalPlayer();
      }
    }
  }

  Future<void> _timeline({
    SessionSelection? imported,
    SessionTimeline? starter,
    TimelineAudioReference? audioReference,
  }) async {
    final library = _library;
    if (_engine == null || library == null || _preparing) return;
    final shelf = MorningSessionStore(library);
    final selection = await Navigator.of(context).push<TimelinePlayback>(
      MaterialPageRoute(
        builder: (_) => TimelinePage(
          focusDownloads: _quickPresetDownloads,
          library: library,
          media: _media,
          imported: imported,
          starter: starter,
          openSavedSessions: () => _openSavedSessions(allowRemoveImported: false),
          audioReference: audioReference,
          saveNamedSession: (selection) async {
            await shelf.saveTimeline(
              selection.timeline,
              artwork: selection.artwork,
            );
          },
        ),
      ),
    );
    if (!mounted) return;
    try {
      final media = await library.list();
      if (!mounted) return;
      setState(() => _media = media);
      if (selection != null) await _startCustomTimeline(selection);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not start this timeline.');
    }
  }

  Future<void> _startCustomTimeline(TimelinePlayback selection) async {
    final library = _library;
    final engine = _engine;
    if (engine == null || library == null || _preparing) {
      throw const FormatException(
        'The player is not ready. Try again in a moment.',
      );
    }
    final chosen = selection.timeline;
    setState(() {
      _preparing = true;
      _error = null;
    });
    _signalPlayer();
    try {
      final media = await library.list();
      final plan = await buildNativeTimelinePlan(chosen, library, media);
      if (!mounted) return;
      final mode = chosen.templateOrigin == null
          ? 'Custom timeline'
          : 'Custom · based on ${chosen.templateOrigin!.label}';
      if (!mounted || !await playbackEffects.allow(context)) return;
      if (!mounted) return;
      final copy = ocfStrings(context);
      final words = PlaybackCopy(copy);
      final background = chosen.backgroundAudioKey != null ? QuickBackground.customFile : switch (chosen.background) {
        TimelineBackground.white => QuickBackground.white,
        TimelineBackground.pink => QuickBackground.pink,
        TimelineBackground.brown => QuickBackground.brown,
        TimelineBackground.rain => QuickBackground.rain,
        TimelineBackground.ocean => QuickBackground.ocean,
        TimelineBackground.sweepingPink => QuickBackground.sweepingPink,
        TimelineBackground.rainFieldV1 => QuickBackground.rainFieldV1,
        TimelineBackground.oceanFieldV1 => QuickBackground.oceanFieldV1,
        TimelineBackground.seaFieldV1 => QuickBackground.seaFieldV1,
        null => QuickBackground.none,
      };
      final backgroundTitle = media.where((item) => item.key == chosen.backgroundAudioKey).firstOrNull?.title;
      final token = await preparePlayback(
        title: chosen.title,
        subtitle: background.appendTo(words.playbackMode(mode), copy, customTitle: backgroundTitle),
      );
      if (!mounted) return;
      _collectPersonalFunction(engine);
      engine.playTimeline(
        plan.blocks,
        plan.stop / timelineRate,
        plan.fade / timelineRate,
        sweeps: plan.sweeps,
        wakingWindows: plan.waking,
        bedTransitionFrames: plan.bedTransitionFrames,
        mixFlags: plan.mixFlags,
        ambiencePath: plan.ambiencePath,
        endFadeFrames: plan.endFadeFrames,
        joins: plan.joins,
        intervals: plan.intervals,
      );
      _pendingPersonalFunction = personalFunctionCompletionCandidate(
        chosen,
        stopFrames: plan.stop,
      );
      _clearArtwork();
      _playingOfficial = false;
      _playingTitle = chosen.title;
      _playingMode = mode;
      _playingBackground = background;
      _playingBackgroundTitle = backgroundTitle;
      final custom = CustomPresentation.fromTimeline(chosen, plan.durations);
      _playingCustom = custom;
      if (widget.visualPracticeLabs) {
        _playingGuidedTimeline = GuidedPlaybackPlan.fromTimeline(
          chosen, plan.durations, plan.stop,
        );
      }
      _playingArtwork = selection.artwork;
      if (_playingArtwork == null) {
        _generatedCover = custom
          .makeCover(copy: ocfStrings(context))
          .onError<Exception>((_, _) => null);
      }
      _showSystemCover(token);
      _read();
      if (_playerRoute?.isCurrent != true) _closeNowPlaying();
      _openNowPlaying();
    } on TimelineMixUnsupported {
      if (!mounted) rethrow;
      throw FormatException(ocfStrings(context).timelineMixEngineUnsupported);
    } finally {
      if (mounted) {
        setState(() => _preparing = false);
        _signalPlayer();
      }
    }
  }

  Future<void> _openSavedSessions({bool allowRemoveImported = true}) async {
    final library = _library;
    if (library == null || !mounted) return;
    final shelf = MorningSessionStore(library);
    final imports = ImportedSessionRemoval(library);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/saved-sessions'),
        builder: (_) => SavedSessionsPage(
          load: shelf.list,
          favoriteIds: shelf.favoriteIds,
          setFavorite: shelf.favorite,
          play: (id) => _playMorningSession(shelf, id),
          canEdit: shelf.canDeleteLocalSession,
          canDelete: shelf.canDeleteLocalSession,
          edit: (id) => _editReferencedSession(shelf, id),
          delete: shelf.deleteLocalSession,
          canRemoveImported: allowRemoveImported ? imports.canRemove : null,
          removeImported: allowRemoveImported
              ? (id) => _removeImportedSession(imports, id)
              : null,
          showImportedBlockers: (title, failure) =>
              _showImportedBlockers(shelf, title, failure),
        ),
      ),
    );
  }

  Future<void> _removeImportedSession(
    ImportedSessionRemoval imports,
    String id,
  ) async {
    final l10n = ocfStrings(context);
    if (_importing || _preparing || _hasPlayback(_engine?.state)) {
      throw FormatException(l10n.savedSessionsStopToRemoveImport);
    }
    setState(() => _importing = true);
    try {
      await imports.remove(id, openMix: _mix.files.whereType<String>().toSet());
      final media = await imports.library.list();
      if (mounted) {
        setState(() {
          _media = media;
          if (!media.any((item) => item.key == _selected)) _selected = null;
        });
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _showImportedBlockers(
    MorningSessionStore shelf,
    String title,
    ImportedCopyInUse failure,
  ) async {
    final editable = <String>{};
    for (final session in failure.references.sessions) {
      if (await shelf.canDeleteLocalSession(session.id)) {
        editable.add(session.id);
      }
    }
    if (!mounted) return;
    final l10n = ocfStrings(context);
    await showDialog<void>(
      context: context,
      builder: (_) => AudioReferencesDialog(
        title: title,
        heading: l10n.savedSessionsImportInUse,
        explanation: l10n.savedSessionsImportInUseDetails(title),
        references: failure.references,
        editableIds: editable,
        editSession: (id) => _editReferencedSession(shelf, id),
        editBlock: (reference) => _timeline(audioReference: reference),
      ),
    );
  }

  Future<void> _playMorningSession(MorningSessionStore shelf, String id) async {
    if (_importing) return;
    final saved = await shelf.load(id);
    if (_importing) return;
    final recipe = saved.recipe;
    if (recipe == null || !saved.playable) {
      throw FormatException(
        saved.unavailableReason ?? 'This saved session is missing.',
      );
    }
    if (!mounted) return;
    if (recipe.timeline case final timeline?) {
      await _startCustomTimeline((timeline: timeline, artwork: saved.artwork));
      return;
    }
    final library = _library;
    final engine = _engine;
    if (engine == null || library == null || _preparing) {
      throw const FormatException(
        'The player is not ready. Try again in a moment.',
      );
    }
    final mix = recipe.mix;
    setState(() {
      _preparing = true;
      _error = null;
    });
    _signalPlayer();
    try {
      final media = await library.list();
      final asset = mixAmbienceAsset(mix.noise);
      final ambience = asset == null ? null : await quickPlayAmbiencePath(library.root, asset);
      if (!mounted || !await playbackEffects.allow(context)) return;
      if (!mounted) return;
      final token = await preparePlayback(
        title: recipe.title,
        subtitle: ocfStrings(context).playerSavedMix,
      );
      if (!mounted) return;
      final fade = mix.fade && mix.timer > 0
          ? (mix.timer < 3 ? mix.timer.toDouble() : 3.0)
          : 0.0;
      _playMix(
        engine,
        fade,
        selection: mix,
        selectionTitle: recipe.title,
        selectionMedia: media,
        selectionArtwork: saved.artwork,
        ambiencePath: ambience,
      );
      _playingOfficial = false;
      _playingTitle = recipe.title;
      _playingMode = 'Saved custom mix';
      _showSystemCover(token);
      _read();
      if (_playerRoute?.isCurrent != true) _closeNowPlaying();
      _openNowPlaying();
    } finally {
      if (mounted) {
        setState(() => _preparing = false);
        _signalPlayer();
      }
    }
  }

  Future<void> _saveNamedMix() async {
    final library = _library;
    if (library == null || _preparing) return;
    final copy = ocfStrings(context);
    var input = _packTitle;
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(copy.timelineSaveNamed),
        content: televisionTextFormField(
          initialValue: input,
          maxLength: 120,
          decoration: InputDecoration(labelText: copy.savedMixName),
          onChanged: (value) => input = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(copy.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.trim()),
            child: Text(copy.sessionUiSaveSession),
          ),
        ],
      ),
    );
    if (title == null || !mounted) return;
    try {
      final mix = MixDraft.decode(_mix.encode())
        ..timer = _seconds
        ..fade = _fade
        ..master = _volume;
      await MorningSessionStore(library)
          .saveMix(title, mix, artwork: _packArtwork);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ocfStrings(context).timelineNamedSaved)),
        );
    } on FormatException catch (e) {
      if (mounted) setState(() {
        final copy = ocfStrings(context);
        _error = sessionUiError(copy, e.message, copy.sessionUiNamedMixFailed);
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _error = ocfStrings(context).sessionUiNamedMixFailed,
        );
    }
  }

  Future<void> _openAffirmationTrack({
    String? wording,
    bool useMorningByDefault = false,
  }) async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || !mounted) return;
    final shelf = MorningSessionStore(library);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'practice/affirmation-track'),
        builder: (routeContext) => AffirmationTrackPage(
          loadMedia: library.list,
          library: library,
          focusDownloads: _quickPresetDownloads,
          importVoice: () => library.pickAndImport(MediaRole.affirmation),
          importBed: () => library.pickAndImport(MediaRole.signalBed),
          loadMorningScript: () async => morningAffirmationScript(
            await WebBackupStore(library.root).load(),
            await (widget.regularLocales?.practice(Localizations.localeOf(routeContext)) ??
                loadPracticeCatalog(locale: Localizations.localeOf(routeContext))),
          ),
          initialScript: wording,
          useMorningByDefault: useMorningByDefault,
          recordVoice: (script) => Navigator.of(context).push<LocalAudio>(
            MaterialPageRoute(
              builder: (_) => RecordingPage(
                library: library,
                engine: engine,
                affirmationTrack: true,
                readingPrompt: script,
              ),
            ),
          ),
          preview: (timeline) =>
              _startCustomTimeline((timeline: timeline, artwork: null)),
          save: (timeline, pin) async {
            final saved = await shelf.saveTimeline(timeline);
            if (pin) {
              try {
                await shelf.pin(saved.id);
              } catch (_) {
                throw const AffirmationTrackPinFailure();
              }
            }
          },
        ),
      ),
    );
    final media = await library.list();
    if (mounted) setState(() => _media = media);
  }

  Future<void> _saveMix() async {
    final library = _library;
    if (library == null) return;
    try {
      if (!_mix.offset.isFinite || !_mix.gap.isFinite) {
        throw AppShellFormatException(
          const AppShellIssue(AppShellIssueKind.workingMixTimingInvalid),
        );
      }
      _mix.timer = _seconds;
      _mix.fade = _fade;
      _mix.master = _volume;
      await _mix.save(library.root);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ocfStrings(context).workingMixSaved)),
        );
      }
    } on AppShellFormatException catch (error) {
      if (mounted) setState(() => _error = error.issue);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = const AppShellIssue(AppShellIssueKind.workingMixSaveFailed);
        });
      }
    }
  }

  void _playMix(
    NativeEngine engine,
    double fade, {
    MixDraft? selection,
    String? selectionTitle,
    List<LocalAudio>? selectionMedia,
    Uint8List? selectionArtwork,
    String? ambiencePath,
  }) {
    final mix = selection ?? _mix;
    final seconds = selection?.timer ?? _seconds;
    final media = selectionMedia ?? _media;
    final artwork = selection == null ? _packArtwork : selectionArtwork;
    final library = _library;
    if (library == null) throw StateError('Local storage is not available.');
    final inputs = <String?>[];
    final resolved = <LocalAudio?>[];
    double spokenLength = 0;
    for (var lane = 0; lane < mix.files.length; lane++) {
      final id = mix.files[lane];
      if (id == null) {
        inputs.add(null);
        resolved.add(null);
        continue;
      }
      final matches = media.where((item) => item.key == id).toList();
      if (matches.length != 1)
        throw StateError(
          'A mix source is missing. Add it again or turn that layer off.',
        );
      resolved.add(matches.single);
      inputs.add(library.pathOf(matches.single));
      if (lane == 2) spokenLength = matches.single.seconds;
    }
    if (inputs.every((file) => file == null) && mix.noise == null) {
      throw StateError('Choose at least one layer before playing the mix.');
    }
    if (spokenLength > 0 &&
        (!mix.offset.isFinite || (mix.repeats[2] && !mix.gap.isFinite))) {
      throw StateError('Check the spoken clip timing before playing.');
    }
    engine.playMix(
      files: inputs,
      gains: List.generate(4, mix.gain),
      noise: mix.noise,
      ambiencePath: ambiencePath,
      loopMask: mix.loopMask,
      stopAfter: seconds.toDouble(),
      fade: fade,
      speechOffset: spokenLength > 0 ? mix.offset : 0,
      speechLength: spokenLength,
      speechGap: spokenLength > 0 && mix.repeats[2] ? mix.gap : 0,
      ambienceCrossfade: mix.ambienceCrossfade,
    );
    _clearArtwork();
    final custom = CustomPresentation.fromMix(
      selectionTitle ?? _playingTitle,
      mix,
      resolved,
      seconds,
    );
    _playingCustom = custom;
    _playingArtwork = artwork;
    if (artwork == null) {
      _generatedCover = custom
          .makeCover(copy: ocfStrings(context))
          .onError<Exception>((_, _) => null);
    }
  }

  Future<void> _customFunction() async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || _preparing || _hasPlayback(engine.state)) return;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final timeline = await Navigator.of(context).push<SessionTimeline>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/custom-function'),
        builder: (_) => CustomFunctionLibraryPage(
          library: library,
          engine: engine,
          locale: locale,
          draftLoader: widget.personalDraftLoader,
          focusDownloads: _quickPresetDownloads,
        ),
      ),
    );
    if (!mounted) return;
    final media = await library.list();
    final templateKeys = await _readTemplateKeys(library);
    if (!mounted) return;
    setState(() {
      _media = media;
      _templateKeys = templateKeys;
    });
    if (timeline != null) await _timeline(starter: timeline);
  }

  Future<void> _focusJourney() async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || _preparing || _hasPlayback(engine.state)) return;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final timeline = await Navigator.of(context).push<SessionTimeline>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/focus-journey'),
        builder: (_) => FocusJourneyLibraryPage(
          library: library,
          bedAudition: _bedAudition,
          engine: engine,
          locale: locale,
          draftLoader: widget.personalDraftLoader,
        ),
      ),
    );
    if (!mounted) return;
    final media = await library.list();
    final templateKeys = await _readTemplateKeys(library);
    if (!mounted) return;
    setState(() {
      _media = media;
      _templateKeys = templateKeys;
    });
    if (timeline != null) await _timeline(starter: timeline);
  }

  Future<void> _sharedVoiceSetup() async {
    final library = _library;
    final engine = _engine;
    if (library == null ||
        engine == null ||
        _preparing ||
        _hasPlayback(engine.state))
      return;
    await openSharedVoiceSetup(
      context,
      library,
      engine,
      draftLoader: widget.personalDraftLoader,
    );
    if (!mounted) return;
    final media = await library.list();
    if (mounted) setState(() => _media = media);
  }

  Future<void> _personalFunction({OfficialTemplateSelection? template}) async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || _preparing) return;
    final assembled = await Navigator.of(context).push<SessionTimeline>(
      MaterialPageRoute(
        builder: (_) => PersonalFunctionPage(
          focusDownloads: _quickPresetDownloads,
          library: library,
          engine: engine,
          template: template,
          editableDraftLoader: widget.personalDraftLoader,
        ),
      ),
    );
    if (!mounted) return;
    final media = await library.list();
    final templateKeys = await _readTemplateKeys(library);
    if (!mounted) return;
    setState(() {
      _media = media;
      _templateKeys = templateKeys;
    });
    if (assembled != null) await _timeline(starter: assembled);
  }

  Future<void> _record() async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null) return;
    final item = await Navigator.of(context).push<LocalAudio>(
      MaterialPageRoute(
        builder: (_) => RecordingPage(library: library, engine: engine),
      ),
    );
    if (item == null) return;
    final media = await library.list();
    if (mounted) setState(() => _media = media);
  }

  late final _officialSaveDownload = OfficialSaveDownload(
    onCompleted: _showDownloadCompleted,
  );
  Future<void> _openPlayFavorites() async {
    final library = _library;
    if (library == null || !mounted) return;
    final shelf = MorningSessionStore(library);
    final settings = WebBackupStore(library.root);
    final copy = ocfStrings(context);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'play/favorites'),
        builder: (_) => PlayFavoritesPage(
          load: () => loadPlayFavorites(shelf),
          openOfficial: (subject) =>
              _official(from: copy.browseFavorites, favoriteSubject: subject),
          openTimeline: (id) => _reviewFavoriteTimeline(shelf, id),
          removeOfficial: (subject) =>
              settings.setBrowseFlag(subject, 'favorite', false),
          removeTimeline: (id) => shelf.favorite(id, false),
          openQuickPlay: (favorite) async {
            if (_hasPlayback(_state) || _preparing || _importing) {
              throw FormatException(copy.detailPlaybackActive);
            }
            await _openQuickPlay(favorite: favorite);
          },
          removeQuickPlay: settings.removeQuickPlayFavorite,
          changes: _quickFavoriteChanges,
        ),
      ),
    );
  }

  Future<void> _reviewFavoriteTimeline(
    MorningSessionStore shelf,
    String id,
  ) async {
    final canEdit = await shelf.canDeleteLocalSession(id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FavoriteTimelineReviewPage(
          load: () => shelf.load(id),
          play: () async {
            if (_hasPlayback(_state) || _preparing || _importing) {
              throw FormatException(ocfStrings(context).detailPlaybackActive);
            }
            final saved = await shelf.load(id);
            final timeline = saved.recipe?.timeline;
            if (timeline == null || !saved.playable) {
              throw FormatException(
                saved.unavailableReason ?? 'This saved session is missing.',
              );
            }
            if (!mounted) return;
            if (_hasPlayback(_state) || _preparing || _importing) {
              throw FormatException(ocfStrings(context).detailPlaybackActive);
            }
            await _startCustomTimeline((
              timeline: timeline,
              artwork: saved.artwork,
            ));
          },
          edit: canEdit ? () => _editReferencedSession(shelf, id) : null,
        ),
      ),
    );
  }

  Future<void> _official({String? from, String? favoriteSubject}) async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null) return;
    final route = MaterialPageRoute<void>(
      builder: (_) => OfficialPage(
        offlineDownload: _officialSaveDownload,
        loadFunctionGuides: () => OfficialFunctionGuides.load(regularGuides: widget.regularLocales?.guides),
        localizedTranscriptLoader: widget.regularLocales?.personal,
        library: library,
        engine: engine,
        onStarted: _officialStarted,
        onPresented: _officialStarted,
        onOriginalPresented: (asset, mode, format, {temporary, metadataToken, localizedTitle}) =>
            _officialStarted(asset, mode, temporary: temporary,
                metadataToken: metadataToken, localizedTitle: localizedTitle,
                originalFormat: format),
        playVerifiedOfficial: _playVerifiedOfficial,
        practiceChanges: _practiceChanges,
        onCustomize: (template) =>
            unawaited(_personalFunction(template: template)),
        parentLabel: from ?? _tabLabels(context)[_tab],
        favoriteSubject: favoriteSubject,
        playbackActive: _activePlayback,
        transportFooter: _miniPlayer(),
      ),
    );
    _officialRoute = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      if (identical(_officialRoute, route)) _officialRoute = null;
    }
  }

  Future<void> _sessions() async {
    final library = _library;
    if (library == null) return;
    _mix.timer = _seconds;
    _mix.fade = _fade;
    _mix.master = _volume;
    final selection = await Navigator.of(context).push<SessionSelection>(
      MaterialPageRoute(
        builder: (_) => SessionPage(
          library: library,
          media: _media,
          mix: _mix,
          initialTitle: _packTitle,
          initialArtwork: _packArtwork,
          extensions: _packExtensions,
        ),
      ),
    );
    if (selection == null || !mounted) return;
    final recipe = selection.recipe;
    final media = await library.list();
    if (recipe.timeline != null) {
      if (!mounted) return;
      setState(() {
        _media = media;
        _tab = 2;
        _showCreateSetup = false;
      });
      await _timeline(imported: selection);
      return;
    }
    final draft = recipe.mix;
    if (mounted)
      setState(() {
        _media = media;
        _mix = draft;
        _packTitle = recipe.title;
        _packArtwork = selection.artwork;
        _packExtensions = recipe.extensions;
        _releaseLocalPending();
        _useMix = true;
        _setupParent = _tab;
        _tab = 2;
        _showCreateSetup = true;
        _seconds = draft.timer;
        _fade = draft.fade;
        _volume = draft.master;
        _engine?.setVolume(_volume);
      });
  }

  Future<void> _starter() async {
    final library = _library;
    if (library == null) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    Directory? temp;
    try {
      final root = await library.root.create(recursive: true);
      temp = await root.createTemp('.starter-');
      final bytes = await rootBundle.load(
        'assets/starter/stereo-reference.wav',
      );
      final source = await File('${temp.path}/reference.wav').writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
      final item = await library.importFile(
        source,
        'Synthetic stereo reference.wav',
        MediaRole.ambience,
      );
      final media = await library.list();
      if (mounted)
        setState(() {
          _media = media;
          _releaseLocalPending();
          _localSourceKind = AudioSourceKind.library;
          _selected = item.key;
          _repeat = false;
          _useMix = false;
          _setupParent = 1;
          _tab = 2;
          _showCreateSetup = true;
        });
    } catch (_) {
      if (mounted) setState(() => _error = ocfStrings(context).libraryStarterFailed);
    } finally {
      if (temp != null && await temp.exists())
        await temp.delete(recursive: true);
      if (mounted) setState(() => _importing = false);
    }
  }

  Widget _libraryRecording(LocalAudio item, bool ready) {
    final copy = ocfStrings(context);
    final theme = Theme.of(context);
    final excerpt = item.origin == MediaOrigin.excerpt;
    final matches=_media.where((other)=>other.title.toLowerCase()==item.title.toLowerCase()).toList()..sort((a,b)=>a.key.compareTo(b.key));
    final duplicateLabel=matches.length>1?' · #${matches.indexWhere((row)=>row.key==item.key)+1}':'';
    final seconds=item.seconds.round();
    final duration='${seconds~/60}:${(seconds%60).toString().padLeft(2,'0')}';
    return ListTile(
      title: Text('${item.title}$duplicateLabel'),
      subtitle: Wrap(
        spacing: 8,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              child: Text(
                _roleName(item.role),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
          Text(item.extension.toUpperCase()),
          Text(duration),
          if(item.role==MediaRole.signalBed&&item.personalFocusLevel!=null)DecoratedBox(
            decoration:BoxDecoration(color:theme.colorScheme.tertiaryContainer,borderRadius:BorderRadius.circular(8)),
            child:Padding(padding:const EdgeInsets.symmetric(horizontal:7,vertical:2),child:Text(personalFocusLabel(context,item.personalFocusLevel!),style:theme.textTheme.labelSmall?.copyWith(color:theme.colorScheme.onTertiaryContainer)))),
          if(_library?.isStandalone(item)==true)BedAuditionControl(controller:_libraryAudition,identity:item.key,libraryAudio:true,enabled:ready,verify:()=>_library!.verifyStandaloneForPreview(item.key)),
          if (excerpt) Text(copy.libraryExcerptBadge),
        ],
      ),
      trailing: PopupMenuButton<String>(
        enabled: ready,
        tooltip: copy.libraryRecordingOptions(item.title),
        icon: Icon(
          Icons.adaptive.more,
          semanticLabel: copy.libraryRecordingOptions(item.title),
        ),
        onSelected: (action) {
          _libraryAudition.stop();
          if (action == 'excerpt') unawaited(_excerpt(item));
          if(action=='copy-flac')unawaited(_copyRecordingFlac(item));
          if (action == 'rename') unawaited(_renameRecording(item));
          if (action == 'personal-details') unawaited(_editPersonalBed(item));
          if (action == 'delete') unawaited(_deleteRecording(item));
        },
        itemBuilder: (_) => [
          if (_library?.isStandalone(item) == true)
            PopupMenuItem(value: 'rename', child: Text(copy.libraryRenameMenu)),
          if(_privateSourcesEnabled&&_library?.isStandalone(item)==true&&item.role==MediaRole.signalBed&&!_isTemplateTake(item))PopupMenuItem(value:'personal-details',child:Text(personalDetailsLabel(context))),
          if(_library?.isStandalone(item)==true&&item.extension=='wav'&&{MediaRole.narration,MediaRole.affirmation}.contains(item.role))PopupMenuItem(value:'copy-flac',child:Text(RecordingFlacCopy(context).action)),
          PopupMenuItem(value: 'excerpt', child: Text(copy.libraryTrimMenu)),
          if (_library?.isStandalone(item) == true)
            PopupMenuItem(
              value: 'delete',
              child: Text(copy.libraryDeleteMenu),
            ),
        ],
      ),
      onTap: ready
          ? () => setState(() {
              _libraryAudition.stop();
              _releaseLocalPending();
              _localSourceKind = AudioSourceKind.library;
              _selected = item.key;
              _useMix = false;
              _repeat = false;
              _setupParent = 1;
              _tab = 2;
              _showCreateSetup = true;
            })
          : null,
    );
  }

  Future<void> _openWebsiteBackup() async {
    final library = _library;
    if (library == null || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'website-backup'),
        builder: (_) => WebBackupPage(
          store: WebBackupStore(library.root),
          applyTheme: widget.onThemeChanged,
        ),
      ),
    );
  }

  String? _pendingReminderAction;
  Route<void>? _practiceRoute;
  Route<void>? _reminderSettingsRoute;
  bool _refreshingReminders = false;
  String? _lastReminderRefresh;

  Future<void> _takeReminderAction() async {
    try {
      final action = await NativeReminderPlatform.takeLaunchAction();
      if (mounted && action != null) _receiveReminderAction(action);
    } catch (_) {
      // Unsupported or unavailable Android bridge is not an app startup error.
    }
  }

  void _receiveReminderAction(String action) {
    final destination = PracticeReaderDestination.fromAction(action);
    final restore = action == NativeReminderPlatform.restoreReviewAction;
    final completed = NativeReminderPlatform.backupCompletionFromAction(action);
    if (destination == null &&
        action != 'dream' &&
        !restore &&
        completed == null) {
      return;
    }
    _pendingReminderAction = action;
    if (!mounted || _library == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _pendingReminderAction != action) return;
      _pendingReminderAction = null;
      if (completed != null) {
        _lastNativeBackupSave = completed;
        unawaited(_openNativeBackup());
      } else if (restore) {
        unawaited(NativeReminderPlatform.clearRestoreReviewReady());
        unawaited(_openNativeBackup());
      } else if (destination == null) {
        unawaited(_openReminderSettings());
      } else {
        unawaited(
          _openPractice(destination, fromBedtimeCue: action == 'bedtime', fromReminder: true),
        );
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_directUpdates?.foreground(state == AppLifecycleState.resumed));
    if (state != AppLifecycleState.resumed) return;
    _read();
    unawaited(_takeReminderAction());
    unawaited(_refreshRemindersIfNeeded());
  }

  Future<void> _refreshRemindersIfNeeded() async {
    final library = _library;
    if (library == null ||
        _refreshingReminders ||
        _reminderSettingsRoute?.isActive == true) {
      return;
    }
    final now = DateTime.now();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final marker = '${now.year}-${now.month}-${now.day}-${now.timeZoneOffset}'
        '${Platform.isAndroid ? "" : "-$locale"}';
    if (_lastReminderRefresh == marker) return;
    _refreshingReminders = true;
    try {
      final platform = _reminderBridge(locale, library.root);
      final rules = await LocalReminderRules(library.root).load();
      if (!mounted || _reminderSettingsRoute?.isActive == true) return;
      if (!rules.any((rule) => rule.enabled)) return;
      final capabilities = await platform.status();
      if (!mounted ||
          _reminderSettingsRoute?.isActive == true ||
          !capabilities.supported ||
          !capabilities.notificationsEnabled) {
        return;
      }
      final events = buildReminderQueue(rules, now);
      if (events.isNotEmpty || hasBedtimeSchedule(rules)) {
        await platform.replaceSchedule(events, rules: rules);
      }
      _lastReminderRefresh = marker;
    } catch (_) {
      // The settings page still shows availability and can retry explicitly.
    } finally {
      _refreshingReminders = false;
    }
  }

  Future<void> _openReminderSettings({bool realityOnly = false}) async {
    final library = _library;
    if (library == null ||
        !mounted ||
        _reminderSettingsRoute?.isCurrent == true)
      return;
    final route = MaterialPageRoute<void>(
      settings: RouteSettings(
        name: realityOnly ? 'practice/reality/reminders' : 'practice/reminders',
      ),
      builder: (_) => ReminderSettingsPage(
        store: LocalReminderRules(library.root),
        platform: _reminderBridge(Localizations.localeOf(context).toLanguageTag(), library.root),
        realityOnly: realityOnly,
      ),
    );
    _reminderSettingsRoute = route;
    try {
      await Navigator.of(context).push<void>(route);
    } finally {
      if (identical(_reminderSettingsRoute, route))
        _reminderSettingsRoute = null;
    }
  }

  Future<void> _openPractice(
    PracticeReaderDestination destination, {
    bool fromBedtimeCue = false,
    bool fromReminder = false,
  }) async {
    final library = _library;
    if (library == null ||
        !mounted ||
        (_practiceRoute?.settings.name == destination.route &&
            _practiceRoute?.isCurrent == true)) {
      return;
    }
    final store = WebBackupStore(library.root);
    final shelf = MorningSessionStore(library);
    MorningTrackCard card(MorningSession item) => (
      id: item.id,
      title: item.title,
      kind: item.recipe?.timeline != null
          ? MorningTrackKind.timeline
          : MorningTrackKind.mix,
      unavailable: item.unavailableReason,
    );
    final route = MaterialPageRoute<void>(
      settings: RouteSettings(name: destination.route),
      builder: (routeContext) => PracticeReader(
        destination: destination,
        loadLibrary: store.load,
        loadCatalog: () => widget.regularLocales?.practice(Localizations.localeOf(routeContext)) ??
            loadPracticeCatalog(locale: Localizations.localeOf(routeContext)),
        loadCueChoices: (saved) => widget.regularLocales?.morning(saved, Localizations.localeOf(routeContext)) ??
            loadMorningCues(saved),
        loadCuePresentation: widget.regularLocales == null ? null : () =>
            widget.regularLocales!.presentation(Localizations.localeOf(routeContext)),
        importBackup: _openWebsiteBackup,
        openReminders:
            _reminderAvailable &&
                destination != PracticeReaderDestination.reality
            ? _openReminderSettings
            : null,
        loadRealityCheck: destination == PracticeReaderDestination.reality
            ? () async {
                final rules = await LocalReminderRules(library.root).load();
                if (fromBedtimeCue) {
                  for (final rule in rules) {
                    if (rule.action == ReminderAction.bedtime &&
                        rule.realityType != RealityCheckType.standard) {
                      return rule.realityType;
                    }
                  }
                }
                for (final rule in rules) {
                  if (rule.action == ReminderAction.reality)
                    return rule.realityType;
                }
                return RealityCheckType.standard;
              }
            : null,
        loadRealitySelection:
            !fromBedtimeCue && destination == PracticeReaderDestination.reality
            ? () async {
                final rules = await LocalReminderRules(library.root).load();
                final selection = rules
                    .where((rule) => rule.action == ReminderAction.reality)
                    .firstOrNull
                    ?.realitySelection;
                return fromReminder && !Platform.isAndroid
                    ? selection?.forReminderTap()
                    : selection;
              }
            : null,
        openRealitySettings:
            _reminderAvailable &&
                destination == PracticeReaderDestination.reality
            ? () => _openReminderSettings(realityOnly: true)
            : null,
        saveAffirmation: store.saveCustomAffirmation,
        removeAffirmation: store.removeCustomAffirmation,
        setFavorite: store.setAffirmationFavorite,
        saveRoutine: store.saveRoutine,
        saveRoutineWithAffirmations: store.saveRoutine,
        recordAffirmations: _openAffirmationTrack,
        openAffirmationLibrary: destination == PracticeReaderDestination.morning
            ? () => _openPractice(PracticeReaderDestination.affirmations)
            : null,
        morningPlayback: destination != PracticeReaderDestination.morning
            ? null
            : MorningPlayback(
                loadPinned: () async =>
                    (await shelf.pinned()).map(card).toList(),
                loadAvailable: () async =>
                    (await shelf.list()).map(card).toList(),
                pin: shelf.pin,
                unpin: shelf.unpin,
                movePin: shelf.movePin,
                play: (id) => _playMorningSession(shelf, id),
                createAffirmation: () =>
                    _openAffirmationTrack(useMorningByDefault: true),
              ),
      ),
    );
    final previous = _practiceRoute;
    _practiceRoute = route;
    try {
      await Navigator.of(context).push<void>(route);
    } finally {
      if (identical(_practiceRoute, route)) {
        _practiceRoute = previous?.isActive == true ? previous : null;
      }
    }
  }

  Future<void> _loadStereoPrompt() async {
    var dismissed = false;
    try {
      dismissed = await widget.stereoPrompt.isDismissed();
    } catch (_) {
      // The optional tip cannot block the listening screen.
    }
    if (mounted && _stereoPromptDismissed == null) {
      setState(() => _stereoPromptDismissed = dismissed);
    }
  }

  Future<void> _rememberStereoTone(StereoChannel channel) async {
    if (_stereoPromptDismissed == true) return;
    _stereoTonesThisRun.add(channel);
    if (_stereoTonesThisRun.length == StereoChannel.values.length) {
      setState(() => _stereoPromptDismissed = true);
    }
    try {
      if (await widget.stereoPrompt.recordPlayed(channel) &&
          mounted &&
          _stereoPromptDismissed != true) {
        setState(() => _stereoPromptDismissed = true);
      }
    } catch (_) {
      // Playback succeeded. A storage problem must not change that result.
    }
  }

  Future<void> _dismissStereoTip() async {
    if (_dismissingStereoPrompt) return;
    setState(() => _dismissingStereoPrompt = true);
    try {
      await widget.stereoPrompt.dismiss();
      if (mounted) setState(() => _stereoPromptDismissed = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ocfStrings(context).couldNotSavePreference)),
        );
      }
    } finally {
      if (mounted) setState(() => _dismissingStereoPrompt = false);
    }
  }

  StereoCheckAccess get _currentStereoAccess => stereoCheckAccessFor(
    hasEngine: _engine != null,
    preparing: _preparing,
    state: _engine?.state,
  );

  bool _canTestStereo() =>
      mounted &&
      _engine != null &&
      !_preparing &&
      !_hasPlayback(_engine?.state);

  void _openStereoCheck() {
    // Recheck the actual native state at the point of opening, even if a
    // visible button was enabled just before playback changed.
    if (!_canTestStereo()) {
      if (mounted) {
        _stereoAccess.value = _currentStereoAccess;
        final copy = ocfStrings(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          _currentStereoAccess == StereoCheckAccess.busy
              ? copy.stereoCheckBusy
              : copy.shellNativeAudioUnavailable,
        )));
      }
      return;
    }
    final audio = NativeStereoCheckAudio(volume: () => _volume);
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StereoCheckPage(
            audio: audio,
            canPlay: _canTestStereo,
            access: _stereoAccess,
            onToneStarted: (side) => unawaited(_rememberStereoTone(side)),
          ),
        ),
      ),
    );
  }

  Widget _otherTab(bool active, bool enabled) {
    final l10n = ocfStrings(context);
    final browsable = enabled && !_importing && _library != null;
    final ready = browsable && !active;
    return ListView(
      key: PageStorageKey('root-tab-$_tab'),
      padding: const EdgeInsets.all(24),
      children: [
        if (_tab == 0) ...[
          Text(
            l10n.listenHeading,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(l10n.listenDescription),
          if (_stereoPromptDismissed == false) ...[
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _canTestStereo() ? _openStereoCheck : null,
                  icon: const Icon(Icons.headphones),
                  label: Text(l10n.checkStereo),
                ),
                TextButton(
                  onPressed: _dismissingStereoPrompt ? null : _dismissStereoTip,
                  child: Text(l10n.hideStereoTip),
                ),
              ],
            ),
            StereoCheckAccessNotice(access: _currentStereoAccess),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: browsable ? _official : null,
            icon: const Icon(Icons.library_music_outlined),
            label: Text(l10n.browseOfficial),
          ),
          OutlinedButton.icon(
            onPressed: browsable ? _openPlayFavorites : null,
            icon: const Icon(Icons.favorite_border),
            label: Text(l10n.browseFavorites),
          ),
          OutlinedButton.icon(
            onPressed: ready && !active && !_preparing && !_importing
                ? _openQuickPlay
                : null,
            icon: const Icon(Icons.timer_outlined),
            label: Text(l10n.quickPlay),
          ),
          if (widget.visualPracticeLabs)
            OutlinedButton.icon(
              // Silent schematic study needs only its local preference
              // store, not an available native audio engine.
              onPressed: !active && !_importing && !_preparing && _library != null
                  ? () {
                      final library = _library;
                      if (library == null) return;
                      unawaited(
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(name: 'play/visual-practice-labs'),
                            builder: (_) => VisualPracticeModulesHome(
                              root: library.root,
                              energyBarAudio: _engine == null || !_engine!.supportsGuidedVisualMix
                                  ? null
                                  : EnergyBarAudioAccess(
                                      library: library,
                                      engine: _engine!,
                                      acceptedTakeKeys: _templateKeys,
                                      start: _startEnergyBarAudio,
                                      changed: _read,
                                      masterVolume: () => _volume,
                                      setMasterVolume: (value) {
                                        if (!mounted) return;
                                        _engine?.setVolume(value);
                                        setState(() => _volume = value);
                                        _signalPlayer();
                                      },
                                      resume: () async {
                                        await preparePlayback();
                                        _engine?.resume();
                                        _read();
                                      },
                                      chooseFocus: (context) async {
                                        final picked = await pickOfficialFocusBed(context,
                                          library: library, load: loadQuickPlayFocusBeds,
                                          quickDownloads: _quickPresetDownloads, searchable: true,
                                        );
                                        return picked?.$2;
                                      },
                                    ),
                            ),
                          ),
                        ),
                      );
                    }
                  : null,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: Text(VisualPracticeCopy.of(context).title),
            ),
          const SizedBox(height: 20),
          Text(l10n.playTabPaths),
          if (_showWelcome) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.newToOcf),
                    Text(l10n.quickTourDescription),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _welcomeBusy ? null : _openWelcome,
                          child: Text(l10n.takeQuickTour),
                        ),
                        TextButton(
                          onPressed: _welcomeBusy ? null : _dismissWelcome,
                          child: Text(l10n.dismiss),
                        ),
                      ],
                    ),
                    if (appShellFeedback(l10n, _welcomeError) case final error?)
                      Semantics(liveRegion: true, child: Text(error)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.personalPractice,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          OutlinedButton.icon(
            onPressed: browsable
                ? () => _openPractice(PracticeReaderDestination.affirmations)
                : null,
            icon: const Icon(Icons.notes_outlined),
            label: Text(l10n.affirmations),
          ),
          OutlinedButton.icon(
            onPressed: browsable
                ? () => _openPractice(PracticeReaderDestination.morning)
                : null,
            icon: const Icon(Icons.wb_sunny_outlined),
            label: Text(l10n.myMorning),
          ),
          OutlinedButton.icon(
            onPressed: _library != null
                ? () => _openPractice(PracticeReaderDestination.reality)
                : null,
            icon: const Icon(Icons.visibility_outlined),
            label: Text(l10n.realityChecks),
          ),
        ] else if (_tab == 1) ...[
          Text(
            l10n.tabLibrary,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ready ? _addAudio : null,
            child: Text(l10n.addAudio),
          ),
          if(_audioImport case final op?) AudioImportStatus(operation:op),
          if(_privateSourcesEnabled)OutlinedButton.icon(onPressed:ready?_openPrivateSourcesFromLibrary:null,icon:const Icon(Icons.cloud_download_outlined),label:Text(sourceHubLabel(context))),
          OutlinedButton.icon(
            onPressed: ready ? _openAudioExcerpt : null,
            icon: const Icon(Icons.content_cut),
            label: Text(l10n.trimAudio),
          ),
          OutlinedButton(
            onPressed: ready ? _starter : null,
            child: Text(l10n.addSyntheticReference),
          ),
          OutlinedButton(
            onPressed: browsable ? _official : null,
            child: Text(l10n.officialAudio),
          ),
          for (final item in _media.where((item) => !_isTemplateTake(item)))
            _libraryRecording(item, ready),
          if (_media.any(_isTemplateTake))
            ExpansionTile(
              key: const PageStorageKey('library-template-recordings'),
              title: Text(l10n.templateRecordings),
              subtitle: Text(
                l10n.savedTakes(_media.where(_isTemplateTake).length),
              ),
              children: [
                for (final item in _media.where(_isTemplateTake))
                  _libraryRecording(item, ready),
              ],
            ),
          if (_media.isEmpty) Text(l10n.libraryEmpty),
        ] else if (_tab == 2) ...[
          Text(
            l10n.tabCreate,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(l10n.createDescription),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: ready
                ? () => setState(() {
                    _releaseLocalPending();
                    _useMix = true;
                    _setupParent = 2;
                    _showCreateSetup = true;
                  })
                : null,
            icon: const Icon(Icons.tune),
            label: Text(l10n.buildMix),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _timeline : null,
            icon: const Icon(Icons.view_timeline_outlined),
            label: Text(l10n.buildTimeline),
          ),
          OutlinedButton(
            onPressed: ready
                ? () => setState(() {
                    _useMix = false;
                    _setupParent = 2;
                    _showCreateSetup = true;
                  })
                : null,
            child: Text(l10n.playLocal),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _focusJourney : null,
            icon: const Icon(Icons.route_outlined),
            label: Text(l10n.fjTitle),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _customFunction : null,
            icon: const Icon(Icons.edit_note),
            label: Text(l10n.cfTitle),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _personalFunction : null,
            icon: const Icon(Icons.record_voice_over_outlined),
            label: Text(l10n.buildPersonalFunction),
          ),
          OutlinedButton.icon(
            onPressed: ready ? _openSavedSessions : null,
            icon: const Icon(Icons.library_music_outlined),
            label: Text(l10n.savedSessionsTitle),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _sharedVoiceSetup : null,
            icon: const Icon(Icons.playlist_add_check),
            label: Text(l10n.sharedVoice),
          ),
          OutlinedButton(
            onPressed: ready ? _record : null,
            child: Text(l10n.recordClip),
          ),
          OutlinedButton(
            onPressed: ready ? _sessions : null,
            child: Text(l10n.importExportSession),
          ),
        ] else ...[
          Text(
            l10n.tabSettings,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _openWelcome,
              icon: const Icon(Icons.help_outline),
              label: Text(l10n.openQuickTour),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (helpContext) => ListeningHelpPage(
                    regularLocaleAvailable: widget.regularLocales != null,
                    openOfficial: browsable
                        ? () => _official(from: l10n.listeningHelp)
                        : null,
                    openStereo: _openStereoCheck,
                    stereoAccess: _stereoAccess,
                    openCreate: () {
                      Navigator.of(helpContext)
                          .popUntil((route) => route.isFirst);
                      setState(() {
                        _tab = 2;
                        _showCreateSetup = false;
                      });
                    },
                  ),
                ),
              ),
              icon: const Icon(Icons.menu_book_outlined),
              label: Text(l10n.listeningHelp),
            ),
          ),
          AppBuildInfoCard(directUpdates: _directUpdateSettings()),
          // Keep adjacent preferences mounted for narrow-window key traversal.
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.languageLabel,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Semantics(
                label: l10n.languageLabel,
                child: SettingsDropdown<OcfLanguage>(
                  value: widget.language,
                  onChanged: widget.onLanguageChanged,
                  options: {
                    for (final language in widget.languageChoices)
                      language: switch (language) {
                        OcfLanguage.device => l10n.systemLanguage,
                        OcfLanguage.english => 'English',
                        OcfLanguage.spanish => widget.regularLocales == null ? 'Español' : 'Español (provisional)',
                        OcfLanguage.brazilianPortuguese => widget.regularLocales == null ? 'Português (Brasil)' : 'Português (Brasil, provisório)',
                        OcfLanguage.french => 'Français (provisoire)',
                        OcfLanguage.simplifiedChinese => '简体中文（暂定）',
                      },
                  },
                ),
              ),
              Text(widget.regularLocales == null ? l10n.languageHelp : l10n.regularLanguageHelp),
              if (widget.languageError)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    widget.languageReadFailed
                        ? l10n.languageLoadError
                        : l10n.languageSaveError,
                  ),
                ),
              const SizedBox(height: 12),
              Text(l10n.appearance, style: TextStyle(fontWeight: FontWeight.bold)),
              Semantics(
                label: l10n.appTheme,
                child: SettingsDropdown<ThemeMode>(
                  value: widget.themeMode,
                  onChanged: widget.onThemeChanged,
                  options: {
                    ThemeMode.system: l10n.systemTheme,
                    ThemeMode.light: l10n.lightTheme,
                    ThemeMode.dark: l10n.darkTheme,
                  },
                ),
              ),
              Text(l10n.themeDescription),
              if (_library case final library?) ...[
                const SizedBox(height: 12),
                OfficialAudioPreferenceSetting(
                  key: ValueKey(library.root.path),
                  root: library.root,
                ),
              ],
            ],
          ),
          if (_library case final library?) ...[
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => SmartDefaultSettings(root: library.root),
                ),
              ),
              icon: const Icon(Icons.tune),
              label: Text(l10n.smartDefaultTitle),
            ),
          ],
          StereoCheckEntry(
            label: l10n.stereoCheck,
            access: _currentStereoAccess,
            onOpen: _openStereoCheck,
          ),
          if (_reminderAvailable)
            OutlinedButton.icon(
              onPressed: browsable ? _openReminderSettings : null,
              icon: const Icon(Icons.notifications_outlined),
              label: Text(l10n.practiceReminders),
            ),
          if (_library case final library?)
            PracticeSettings(
              store: WebBackupStore(library.root),
              changes: _practiceChanges,
            ),
          if (portableBackupRoutesAvailable(defaultTargetPlatform))
            OutlinedButton(
              onPressed: ready ? _openWebsiteBackup : null,
              child: Text(l10n.importWebsiteBackup),
            ),
          if (portableBackupRoutesAvailable(defaultTargetPlatform))
            OutlinedButton.icon(
              onPressed: _library != null && !_importing && !_preparing
                  ? _openNativeBackup
                  : null,
              icon: const Icon(Icons.save_alt),
              label: Text(l10n.backupRestore),
            ),
          if (widget.appearanceError case final error?)
            Semantics(
              liveRegion: true,
              child: Text(switch (error) {
                'Could not load the saved theme.' => l10n.settingsCopyThemeLoadFailed,
                'Could not save the theme. Try again.' => l10n.settingsCopyThemeSaveFailed,
                _ => error,
              }),
            ),
          const SizedBox(height: 16),
          Text(
            l10n.settingsCopyPrivacyTitle,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            l10n.settingsCopyPrivacy,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ready
                ? () {
                    final root = _library!.root;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StoragePage(
                          root: root,
                          playbackBusy: () =>
                              _preparing ||
                              _engine?.state == PlaybackState.playing ||
                              _engine?.state == PlaybackState.paused,
                        ),
                      ),
                    );
                  }
                : null,
            child: Text(l10n.manageStorage),
          ),
          Text(
            l10n.settingsCopyPortable,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.settingsCopyToneNotice,
          ),
          if (Platform.isLinux || Platform.isWindows)
            Text(
              l10n.settingsCopyClosingDesktop,
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ready ? _sessions : null,
            child: Text(l10n.openSessionPortability),
          ),
          TextButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: ocfAppName),
            child: Text(l10n.licenses),
          ),
        ],
        if (_importing)
          LinearProgressIndicator(
            semanticsLabel: l10n.settingsCopyCopyingAudio,
          ),
        if (appShellFeedback(l10n, _error) case final message?)
          Semantics(liveRegion: true, child: Text(message)),
      ],
    );
  }

  void _showSystemCover(int? token) {
    if (token == null) return;
    final cover = _playingArtwork;
    if (cover != null) {
      unawaited(updatePlaybackArtwork(token, cover));
    } else if (_generatedCover case final generated?) {
      unawaited(generated.then((image) => updatePlaybackArtwork(token, image)));
    }
  }

  Future<void> _playButton(LocalAudio? source) async {
    final engine = _engine;
    if (_preparing || engine == null) return;
    final requestedFrom = engine.state;
    if (requestedFrom == PlaybackState.playing) {
      _control((engine) => engine.pause());
      return;
    }
    setState(() {
      _preparing = true;
      _error = null;
    });
    _signalPlayer();
    try {
      final resuming = requestedFrom == PlaybackState.paused;
      final localFile = resuming || _useMix ? null : _localPending;
      final copy = ocfStrings(context);
      final words = PlaybackCopy(copy);
      final natural = _useMix ? _mix.noise : source == null ? _noise : null;
      final asset = resuming ? null : mixAmbienceAsset(natural);
      final ambience = asset == null ? null : await quickPlayAmbiencePath(_library!.root, asset);
      if (!mounted || engine.state != requestedFrom) return;
      final title = _useMix
          ? _packTitle
          : source?.title ?? ((_noise.isNatural || _noise == NoiseColor.sweepingPink)
              ? words.noiseSource(_noise.name) : words.generatedNoise);
      final mode = _useMix ? 'Custom mix' : 'Local audio';
      if (!resuming && (!mounted || !await playbackEffects.allow(context))) {
        return;
      }
      if (!mounted || engine.state != requestedFrom) return;
      await commitPlaybackWhenReady(
        ready: preparePlayback(
          title: resuming ? null : title,
          subtitle: resuming ? null : words.playbackMode(mode),
        ),
        requestedFrom: requestedFrom,
        isMounted: () => mounted,
        engineState: () => engine.state,
        resume: () => _control((engine) => engine.resume()),
        start: (token) => _control((engine) {
          _playingTitle = title;
          _playingMode = mode;
          _playingOfficial = false;
          _tab = 2;
          _showCreateSetup = true;
          final fade = _fade && _seconds > 0
              ? (_seconds < 3 ? _seconds.toDouble() : 3.0)
              : 0.0;
          if (_useMix) {
            _playMix(engine, fade, ambiencePath: ambience);
            _showSystemCover(token);
          } else if (source != null) {
            engine.playRecording(
              localFile?.path ?? _library!.pathOf(source),
              _repeat,
              _seconds.toDouble(),
              fade,
            );
            if (localFile != null && identical(localFile, _localPending)) {
              final previous = _quickPlaybackFile;
              _quickPlaybackFile = localFile;
              _localPending = null;
              if (previous != null && !identical(previous, localFile)) {
                unawaited(previous.close());
              }
            }
          } else if (ambience != null) {
            engine.playMix(
              files: [null, null, null],
              gains: [0, 0, 0, .85],
              noise: _noise,
              ambiencePath: ambience,
              loopMask: 0,
              stopAfter: _seconds.toDouble(),
              fade: fade,
              speechOffset: 0,
              speechLength: 0,
              speechGap: 0,
              ambienceCrossfade: 0,
            );
          } else {
            engine.playNoise(_noise, _seconds.toDouble(), fade);
          }
        }),
      );
      _read();
      if (!resuming) _openNowPlaying();
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            PlaybackCopy(ocfStrings(context)).playbackError(error.toString()));
      }
    } finally {
      if (mounted) {
        setState(() => _preparing = false);
        _signalPlayer();
      }
    }
  }

  void _read() {
    final engine = _engine;
    if (engine == null || !mounted) return;
    final state = engine.state;
    _collectPractice(engine);
    _collectPersonalFunction(engine);
    final remaining = engine.remaining.ceil();
    final trackElapsed = engine.trackElapsed;
    final nativeElapsed = trackElapsed < 0
        ? engine.timelineElapsed
        : trackElapsed;
    // Avoid flooding accessibility with sub-second slider changes. Paused
    // seeks still show the exact native position, including short clips.
    final elapsed = state == PlaybackState.playing
        ? nativeElapsed.floorToDouble()
        : nativeElapsed;
    final duration = engine.playbackDuration;
    final seekStatus = engine.seekStatus;
    if (state != PlaybackState.playing && state != PlaybackState.paused) {
      _clearArtwork();
      final quickFile = _quickPlaybackFile;
      final quickBackground = _quickPlaybackBackground;
      _quickPlaybackFile = null;
      _quickPlaybackBackground = null;
      _retireQuickFile(quickFile);
      if (quickBackground != null && !identical(quickFile, quickBackground)) {
        _retireQuickFile(quickBackground);
      }
      final temporary = _temporaryOfficialAudio;
      _temporaryOfficialAudio = null;
      if (temporary != null) {
        unawaited(OfficialTransfer.discardTemporary(temporary));
      }
    }
    if (state != _state ||
        remaining != _remaining ||
        elapsed != _elapsed ||
        duration != _trackDuration ||
        seekStatus != _seekStatus) {
      final stateChanged = state != _state;
      _state = state;
      _remaining = remaining;
      _elapsed = elapsed;
      _trackDuration = duration;
      if (seekStatus == 2 && _seekStatus != 2) {
        _error = 'Could not seek. Playback position was not changed.';
      }
      _seekStatus = seekStatus;
      // Only the transport surfaces need clock ticks, not catalog rows or
      // the navigation shell underneath them.
      if (stateChanged) setState(() {});
      _signalPlayer();
      if (!_hasPlayback(state)) _closeNowPlaying();
    }
  }

  void _control(void Function(NativeEngine) action) {
    final engine = _engine;
    if (engine == null) return;
    try {
      setState(() => _error = null);
      action(engine);
      _read();
    } catch (error) {
      setState(() => _error =
          PlaybackCopy(ocfStrings(context)).playbackError(error.toString()));
      _read();
    } finally {
      _signalPlayer();
    }
  }

  @override
  void dispose() {
    if (_reminderAvailable) {
      WidgetsBinding.instance.removeObserver(this);
      NativeReminderPlatform.channel.setMethodCallHandler(null);
    }
    _refresh?.cancel();
    widget.downloadCompletion?.dismiss();
    _directUpdates?.dispose();
    _libraryAudition.dispose();
    _quickPresetDownloads.dispose();
    _officialSaveDownload.dispose();
    _playerChanges.dispose();
    _quickFavoriteChanges.dispose();
    _practiceChanges.dispose();
    unawaited(_backupPreparation?.close().catchError((Object _) {}));
    _activePlayback.dispose();
    _stereoAccess.dispose();
    _miniChanges.dispose();
    _clearArtwork();
    _engine?.dispose();
    _releaseLocalPending();
    _retireQuickFile(_quickPlaybackFile);
    if (!identical(_quickPlaybackFile, _quickPlaybackBackground)) {
      _retireQuickFile(_quickPlaybackBackground);
    }
    super.dispose();
  }

  void _changeQuickLevel(double value, {required bool primary}) {
    final levels = _quickMixLevels;
    if (levels == null || _preparing || !_hasPlayback(_engine?.state)) return;
    _control((engine) {
      engine.setGain(
        primary ? 0 : (_playingBackground.noise != null ? 3 : 1),
        value,
      );
      _quickMixLevels = (
        focus: levels.focus,
        primary: primary ? value : levels.primary,
        background: primary ? levels.background : value,
      );
    });
  }

  Future<void> _openGuidedPlayback() async {
    final library = _library;
    final engine = _engine;
    if (!widget.visualPracticeLabs || library == null || engine == null ||
        !_hasPlayback(engine.state)) return;
    final plan = _playingGuidedTimeline ??= GuidedPlaybackPlan.withoutVerifiedCues(engine.playbackDuration);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'now-playing/guided-visualization'),
        builder: (_) => GuidedPlaybackPage(
          root: library.root,
          plan: plan,
          initialChoice: _guidedSceneChoice,
          onChoice: (choice) {
            if (identical(_playingGuidedTimeline, plan)) _guidedSceneChoice = choice;
          },
          readTransport: () {
            final same = identical(_playingGuidedTimeline, plan) && identical(_engine, engine);
            final active = same && _hasPlayback(engine.state);
            return (
              seconds: active ? (plan.recording != null ? engine.trackElapsed : plan.trackClock && engine.trackElapsed >= 0 ? engine.trackElapsed : engine.timelineElapsed) : 0.0,
              active: active,
              playing: active && engine.state == PlaybackState.playing,
            );
          },
          onToggle: () {
            if (identical(_playingGuidedTimeline, plan) &&
                identical(_engine, engine) && _hasPlayback(engine.state)) {
              _toggleActive();
            }
          },
        ),
      ),
    );
  }

  Widget _buildNowPlaying() {
    final l10n = ocfStrings(context);
    final mode = PlaybackCopy(l10n).playbackMode(_playingMode);
    final modeWithRecordingLanguage = _playingOfficial && _playingOfficialLocalizedTitle
        ? '$mode · ${l10n.officialEnglishRecording}'
        : mode;
    final custom = _playingCustom;
    final quickEnd = _quickPlaybackEnd;
    final quickLevels = _quickMixLevels;
    final local = MaterialLocalizations.of(context);
    final wallTimer = quickEnd == null
        ? null
        : l10n.quickEndsAt(
            '${local.formatMediumDate(quickEnd)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(quickEnd), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}',
          );
    final timerSeconds = custom?.timerSeconds ?? 0;
    final timer = timerSeconds <= 0
        ? null
        : '${timerSeconds ~/ 60}:${(timerSeconds % 60).toString().padLeft(2, '0')}';
    final showGuided = widget.visualPracticeLabs && _hasPlayback(_state);
    final showEyesOpen = canShowEyesOpen(
      isAndroid: Platform.isAndroid,
      hasLinuxBackend: Platform.isLinux && mainLinuxEyesOpen,
      hasAudioEngine: _engine != null,
      hasPlayback: _hasPlayback(_state),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.nowPlaying),
        actions: [
          if (_playingQuickFavoriteRequest != null)
            IconButton(
              key: const ValueKey('quick-player-save-favorite'),
              tooltip: _savingPlayingQuickFavorite
                  ? l10n.quickFavoriteSaving : l10n.quickSaveFavorite,
              onPressed: _savingPlayingQuickFavorite || _keepingPlayingSource ? null : _savePlayingQuickFavorite,
              icon: _savingPlayingQuickFavorite
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.favorite_border),
            ),
          const AppHelpButton(AppHelpTopic.player),
        ],
        leading: IconButton(
          tooltip: l10n.backToBrowsing,
          onPressed: _closeNowPlaying,
          icon: Icon(
            Icons.keyboard_arrow_down,
            semanticLabel: l10n.backToBrowsing,
          ),
        ),
      ),
      body: NowPlayingPanel(
        title: _playingQuickFocusBed
                ?.displaySelectionTitle(l10n, _playingTitle) ??
            _playingTitle,
        mode: _playingBackground.appendTo(modeWithRecordingLanguage, l10n, customTitle: _playingBackgroundTitle),
        artwork: _playingArtwork,
        generatedCover: _generatedCover,
        details: custom?.layersFor(l10n) ?? const [],
        mixControls: quickLevels != null
            ? QuickPlayLevelControls(
                isFocusSource: quickLevels.focus,
                primaryGain: quickLevels.primary,
                backgroundGain: quickLevels.background,
                onPrimary: _preparing
                    ? null
                    : (v) => _changeQuickLevel(v, primary: true),
                onBackground: _preparing
                    ? null
                    : (v) => _changeQuickLevel(v, primary: false),
              )
            : null,
        extraControls: !showGuided && !showEyesOpen && _keepablePlayingSources.isEmpty ? null : Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for(final lease in _keepablePlayingSources)
              OutlinedButton.icon(key:ObjectKey(lease),onPressed:_keepingPlayingSource||_savingPlayingQuickFavorite?null:()=>_keepPlayingSource(lease),icon:const Icon(Icons.library_add_outlined),label:Text('${sourceKeepLabel(context)} · ${lease.audio.title}')),
            if (showGuided)
              OutlinedButton.icon(
                key: const Key('now-playing-guided-visualization'),
                onPressed: _preparing ? null : _openGuidedPlayback,
                icon: const Icon(Icons.auto_awesome),
                label: Text(guidedPlaybackTitle(context)),
              ),
            if (showEyesOpen)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LabsProjectMInline(
                  audioPlaying: _state == PlaybackState.playing,
                  positionSeconds: _elapsed,
                  measuredSeeking: _seekStatus == 1,
                  openMeasured: labsMeasuredAnalysisEnabled
                      ? () => _engine?.openLabsMeasuredStereo()
                      : null,
                  readPositionSeconds: () {
                    final engine = _engine;
                    if (engine == null) return _elapsed;
                    final track = engine.trackElapsed;
                    return track < 0 ? engine.timelineElapsed : track;
                  },
                  openAudio: () {
                    final tap = _engine!.openLabsVisualAudio();
                    return (
                      enable: tap.enable,
                      read: tap.read,
                      dispose: tap.dispose,
                    );
                  },
                ),
              ),
          ],
        ),
        timerLabel: wallTimer ??
            (timer == null
                ? null
                : custom!.isTimeline
                ? l10n.playerLimit(timer)
                : l10n.playerTimer(timer)),
        timerHelp: quickEnd == null ? null : l10n.quickWallTimerHelp,
        paused: _state == PlaybackState.paused,
        preparing: _preparing,
        remaining: _remaining,
        elapsed: _elapsed.floor(),
        position: _elapsed,
        duration: _trackDuration,
        seeking: _seekStatus == 1,
        onSeek: _preparing || _trackDuration <= 0
            ? null
            : (seconds) => _control((engine) => engine.seekTo(seconds)),
        volume: _volume,
        onVolume: (value) {
          _engine?.setVolume(value);
          setState(() => _volume = value);
          _signalPlayer();
        },
        onToggle: _preparing ? null : _toggleActive,
        onStop: _preparing ? null : () => _control((engine) => engine.stop()),
        onNewSession: _preparing ? null : _newSession,
        error: _error == 'Could not seek. Playback position was not changed.'
            ? l10n.playerSeekFailed
            : appShellFeedback(l10n, _error),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    if (_backupRecoveryBlocked) return const BackupRecoveryBlockedPage();
    final active =
        _preparing ||
        _state == PlaybackState.playing ||
        _state == PlaybackState.paused;
    final status = switch (_state) {
      PlaybackState.stopped => l10n.stopped,
      PlaybackState.playing => l10n.playing,
      PlaybackState.paused => l10n.paused,
      PlaybackState.expired => l10n.timerEnded,
      PlaybackState.failed => l10n.decodeFailed,
    };
    final playbackWords = PlaybackCopy(l10n);
    final timers = <int>{0, 10, 60, 300, 900, 1800, 3600, 10800, 28800, _seconds};
    final time = _remaining < 0
        ? null
        : l10n.playerRemaining(
            '${_remaining ~/ 60}:${(_remaining % 60).toString().padLeft(2, '0')}',
          );

    final enabled = _engine != null;
    final source = _source;
    final setup = _tab == 2 && _showCreateSetup;
    widget.downloadCompletion?.pageChanged((_tab, setup, setup && _useMix));
    return PopScope(
      canPop: !setup && _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (setup) {
          _upFromSetup();
        } else if (_tab != 0) {
          setState(() => _tab = 0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            setup
                ? (_useMix ? l10n.customMix : l10n.localPlayback)
                : ocfAppName,
          ),
          actions: [
            if (_tab < 3)
              AppHelpButton(switch (_tab) {
                0 => AppHelpTopic.listen,
                1 => AppHelpTopic.library,
                _ => AppHelpTopic.create,
              }, openStereo: _tab == 0 ? _openStereoCheck : null,
                stereoAccess: _tab == 0 ? _stereoAccess : null),
          ],
          leading: setup
              ? IconButton(
                  onPressed: _upFromSetup,
                  tooltip: l10n.backToDestination(
                    _tabLabels(context)[_setupParent],
                  ),
                  icon: const Icon(Icons.arrow_back),
                )
              : null,
        ),
        body: AdaptiveShell(
          selectedIndex: _tab,
          onSelected: (value) => setState(() {
            if (value != 1) _libraryAudition.stop();
            if (value != 2) _releaseLocalPending();
            _tab = value;
          }),
          transport: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: QuickPresetDownloadStatus(
                  downloads: _quickPresetDownloads,
                  showResult: true,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: OfficialSaveDownloadStatus(download: _officialSaveDownload),
              ),
              _directUpdateNotice(),
              _miniPlayer(),
            ],
          ),
          content: _tab != 2 || !_showCreateSetup
              ? SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: _otherTab(active, enabled),
                    ),
                  ),
                )
              : SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: ListView(
                        key: const PageStorageKey('create-local-setup'),
                        padding: const EdgeInsets.all(24),
                        children: [
                          NavigationPath([
                            _tabLabels(context)[_setupParent],
                            _useMix ? l10n.customMix : l10n.localPlayback,
                          ]),
                          const SizedBox(height: 8),
                          Text(l10n.localPlaybackIntro),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed:
                                enabled &&
                                    !active &&
                                    !_importing &&
                                    _library != null
                                ? _addAudio
                                : null,
                            icon: const Icon(Icons.audio_file_outlined),
                            label: Text(
                              _importing ? l10n.importingAudio : l10n.addAudio,
                            ),
                          ),
                          if(_audioImport case final op?) AudioImportStatus(operation:op),
                          OutlinedButton.icon(
                            onPressed:
                                enabled &&
                                    !active &&
                                    !_importing &&
                                    _library != null
                                ? _record
                                : null,
                            icon: const Icon(Icons.mic_none),
                            label: Text(l10n.recordClip),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                enabled &&
                                    !active &&
                                    !_importing &&
                                    _library != null
                                ? _official
                                : null,
                            icon: const Icon(Icons.download_outlined),
                            label: Text(l10n.officialAudio),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                enabled &&
                                    !active &&
                                    !_importing &&
                                    _library != null
                                ? _sessions
                                : null,
                            icon: const Icon(Icons.folder_open),
                            label: Text(l10n.sessionsPortability),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.mixLayers),
                            value: _useMix,
                            onChanged: enabled && !active && _library != null
                                ? (value) => setState(() {
                                  if (value) _releaseLocalPending();
                                  _useMix = value;
                                })
                                : null,
                          ),
                          if (_useMix)
                            MixPanel(
                              media: _media,
                              library: _library,
                              focusDownloads: _quickPresetDownloads,
                              onMediaAdded: _rememberManagedSource,
                              draft: _mix,
                              active: active,
                              onLiveGain:
                                  _hasPlayback(_state) &&
                                      !_preparing &&
                                      _playingMode == 'Custom mix'
                                  ? (i, value) => _engine?.setGain(i, value)
                                  : null,
                              onSave: _saveMix,
                            ),
                          if (_useMix && !active)
                            OutlinedButton(
                              onPressed: enabled && !_preparing
                                  ? _saveNamedMix
                                  : null,
                              child: Text(l10n.saveMix),
                            ),
                          if (!_useMix && ManagedLibrary.quickExternalPickerAvailable)
                            Text(l10n.localSourceTemporaryHelp),
                          if (!_useMix)
                            AudioSourceChooser<Object>(
                              label: l10n.mixUiSource,
                              selection: AudioSourceChoice<Object>(
                                (_localPending as Object?) ?? source ?? _noise,
                                source?.title ?? localSourceNoiseLabel(l10n, _noise),
                                source == null ? AudioSourceKind.preset : _localSourceKind,localAudio:source,
                              ),
                              libraryChoices: [
                                for (final item in _media)
                                  AudioSourceChoice<Object>(item, item.title, AudioSourceKind.library),
                              ],
                              auditionSettings: _bedAudition,
                              canAudition: (choice) => choice.value is LocalAudio &&
                                  isGenericBed(choice.value as LocalAudio) &&
                                  (_library?.isStandalone(choice.value as LocalAudio) ?? false),
                              resolveAudition: (choice) => verifyStandaloneBedForAudition(
                                  _library!, (choice.value as LocalAudio).key),
                              presetChoices: [
                                for (final color in NoiseColor.values)
                                  AudioSourceChoice<Object>(
                                    color, localSourceNoiseLabel(l10n, color), AudioSourceKind.preset,
                                  ),
                              ],
                              presetPicker: _library == null ? null : (choose) => ManagedSourcePresets(
                                library: _library!,
                                focus: true,
                                focusDownloads: _quickPresetDownloads,
                                accepts: (item) => item.role == MediaRole.signalBed,
                                onSelected: (item) {
                                  _rememberManagedSource(item);
                                  choose(AudioSourceChoice<Object>(item, item.title, AudioSourceKind.preset));
                                },
                              ),
                              chooseSources:_library!=null&&_privateSourcesEnabled?(ctx)async{
                                final item=await _pickPrivateSources(ctx,roles:const [MediaRole.completeRecording,MediaRole.signalBed,MediaRole.ambience]);
                                if(item is QuickPlayFileLease){if(!mounted||_preparing||_importing||_hasPlayback(_state)){await item.close();return null;}return AudioSourceChoice<Object>(item,item.audio.title,AudioSourceKind.file);}
                                if(item is LocalAudio&&mounted&&!_hasPlayback(_state)){_rememberManagedSource(item);return AudioSourceChoice<Object>(item,item.title,AudioSourceKind.library);}return null;
                              }:null,
                              chooseFile: _library != null && ManagedLibrary.quickExternalPickerAvailable
                                  ? () async {
                                      final lease = await (widget.pickLocalAudio?.call() ?? _library!.pickQuickPlayFile());
                                      if (lease == null) return null;
                                      if (!mounted || _preparing || _importing || _hasPlayback(_state)) {
                                        await lease.close();
                                        return null;
                                      }
                                      return AudioSourceChoice<Object>(lease, lease.audio.title, AudioSourceKind.file);
                                    }
                                  : null,
                              discardChoice: (choice) async {
                                if (choice.value case final QuickPlayFileLease lease) await lease.close();
                              },
                              enabled: enabled && !active && !_importing,
                              onChanged: _chooseLocalSource,
                            ),
                          if (!_useMix && source != null)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.repeatRecording),
                              subtitle: Text(_roleName(source.role)),
                              value: _repeat,
                              onChanged: enabled && !active
                                  ? (v) => setState(() => _repeat = v)
                                  : null,
                            ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            isExpanded: true,
                            initialValue: _seconds,
                            decoration: InputDecoration(
                              labelText: playbackWords.localSleepTimer,
                            ),
                            items: [
                              for (final seconds in timers)
                                DropdownMenuItem(
                                  value: seconds,
                                  child: Text(playbackWords.localTimerChoice(seconds)),
                                ),
                            ],
                            onChanged: enabled && !active
                                ? (s) => setState(() => _seconds = s!)
                                : null,
                          ),
                          if (_seconds > 0) Text(l10n.playerTimerHelp),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.fadeSleep),
                            value: _fade && _seconds > 0,
                            onChanged: enabled && !active && _seconds > 0
                                ? (v) => setState(() => _fade = v)
                                : null,
                          ),
                          Text(l10n.playerLevel(levelDisplay(_volume))),
                          LevelSlider(
                            label: l10n.playerVolume,
                            semanticPercent: l10n.playerPercentSpoken,
                            value: _volume,
                            onChanged: enabled
                                ? (v) {
                                    _engine?.setVolume(v);
                                    setState(() => _volume = v);
                                    _signalPlayer();
                                  }
                                : null,
                          ),
                          Text(l10n.playerVolumeHelp),
                          if (!_hasPlayback(_state))
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                FilledButton(
                                  onPressed: enabled && !_preparing
                                      ? () => _playButton(source)
                                      : null,
                                  child: Text(switch (_state) {
                                    PlaybackState.playing => l10n.clipPause,
                                    PlaybackState.paused => l10n.playerResume,
                                    _ => playbackWords.localPlay,
                                  }),
                                ),
                                OutlinedButton(
                                  onPressed: active
                                      ? () =>
                                            _control((engine) => engine.stop())
                                      : null,
                                  child: Text(l10n.stop),
                                ),
                              ],
                            ),
                          const SizedBox(height: 12),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _preparing ? l10n.preparingPlayback : status,
                            ),
                          ),
                          if (time != null && !_hasPlayback(_state))
                            Text(time),
                          if (appShellFeedback(l10n, _error) case final message?)
                            Semantics(liveRegion: true, child: Text(message)),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _RenameLibraryAudio extends StatefulWidget {
  const _RenameLibraryAudio({required this.item});

  final LocalAudio item;

  @override
  State<_RenameLibraryAudio> createState() => _RenameLibraryAudioState();
}

class _RenameLibraryAudioState extends State<_RenameLibraryAudio> {
  late final _name = TextEditingController(text: widget.item.title);
  final _scroll = ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _name.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final valid =
        _name.text.trim().isNotEmpty && _name.text.trim().length <= 120;
    void save() {
      if (valid) Navigator.pop(context, _name.text.trim());
    }

    return AlertDialog(
      title: Text(copy.libraryRenameTitle),
      scrollable: true,
      content: televisionTextField(
        controller: _name,
        scrollController: _scroll,
        autofocus: true,
        maxLength: 120,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: copy.libraryRecordingName,
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(copy.cancel),
        ),
        FilledButton(
          onPressed: valid ? save : null,
          child: Text(copy.libraryRenameAction),
        ),
      ],
    );
  }
}
