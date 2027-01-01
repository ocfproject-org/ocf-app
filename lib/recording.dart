// SPDX-License-Identifier: Apache-2.0
import 'recording_flac_copy.dart';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';
import 'tv_text_input.dart';

import 'engine.dart';
import 'audio_source_roles.dart';
import 'l10n/app_localizations.dart';
import 'l10n/library_copy.dart';
import 'l10n/narration_language.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'navigation_path.dart';
import 'personal_takes.dart';
import 'recorded_signal.dart';
import 'voice_adjustment.dart';
import 'transport_platform.dart';
import 'portable_store_access.dart';
import 'listening_help.dart';

/// The app-owned initial name is localized once. Subsequent dependency/locale
/// rebuilds must not replace a listener's edited name or a guided take name.
class RecordingTitleDraft extends TextEditingController {
  bool _initialized = false;

  void initialize(
    AppLocalizations copy, {
    String? guidedName,
    required bool affirmationTrack,
  }) {
    if (_initialized) return;
    _initialized = true;
    text = guidedName ?? (affirmationTrack ? copy.prPersonal : '');
  }
}

class RecordingPage extends StatefulWidget {
  const RecordingPage({
    super.key,
    required this.library,
    required this.engine,
    this.guided,
    this.guidedDisplayName,
    this.affirmationTrack = false,
    this.readingPrompt,
    this.localNarrationOnly = false,
    this.readingNotes,
    this.readingLocale,
    this.captureForTest,
  });
  final ({String name, String wording, TakePrompt prompt})? guided;
  final String? guidedDisplayName;
  final ManagedLibrary library;
  final NativeEngine engine;
  final bool affirmationTrack;
  final String? readingPrompt;
  final bool localNarrationOnly;
  final String? readingNotes;
  final Locale? readingLocale;
  // Widget tests can inject a synthetic PCM capture without touching a microphone.
  // Production routes never supply this callback.
  final ({void Function(String) start, void Function() finish})? captureForTest;

  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    if (Platform.isIOS || Platform.isMacOS) {
      WidgetsBinding.instance.addObserver(this);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // An Apple recording never silently resumes after an interruption.
    if (_recording && state != AppLifecycleState.resumed) _stop();
  }

  AppLocalizations get _copy => ocfStrings(context);

  late final NativeRecorder _recorder = NativeRecorder();
  final _title = RecordingTitleDraft();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _title.initialize(
      _copy,
      guidedName: widget.guided?.name ??
          (widget.localNarrationOnly ? widget.guidedDisplayName : null),
      affirmationTrack: widget.affirmationTrack,
    );
  }

  final _note = TextEditingController();
  Directory? _folder;
  File? _take;
  bool _busy = false, _recording = false, _audition = false;
  late bool _affirmation = !widget.localNarrationOnly && widget.affirmationTrack;
  bool _finalized = false;
  bool _auditioned = false;
  bool _auditionPaused = false;
  String? _error;
  Timer? _poll;
  VoiceAdjustment _adjustment = (reduceRumble: false, level: false);
  VoiceAdjustment? _preparedAdjustment;
  File? _adjusted;
  bool get _usesAdjustment =>
      widget.guided != null && (_adjustment.reduceRumble || _adjustment.level);

  void _changeAdjustment(VoiceAdjustment next) {
    if (_busy || _audition || next == _adjustment) return;
    setState(() {
      _adjustment = next;
      _auditioned = false;
      _error = null;
    });
  }

  Future<File> _auditionSource(File original) async {
    if (!_usesAdjustment) return original;
    final options = _adjustment;
    final target = File('${original.parent.path}/adjusted.wav');
    if (_preparedAdjustment != options ||
        _adjusted == null ||
        !await target.exists()) {
      await Isolate.run(() => prepareAdjustedVoice(original, target, options));
      _preparedAdjustment = options;
      _adjusted = target;
    }
    return target;
  }

  double _auditionElapsed = 0;
  double _auditionDuration = 0;

  String _clock(double seconds) {
    final whole = seconds.floor();
    return '${whole ~/ 60}:${(whole % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _begin() async {
    final copy = _copy;
    setState(() {
      _busy = true;
      _error = null;
    });
    Directory? folder;
    try {
      if ((Platform.isAndroid || Platform.isIOS || Platform.isMacOS) &&
          await ManagedLibrary.channel.invokeMethod<bool>(
                'requestMicrophone',
              ) !=
              true) {
        if (mounted) setState(() => _error = copy.recMicDenied);
        return;
      }
      if (!mounted) return;
      if ((Platform.isIOS || Platform.isMacOS) &&
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      final root = await Directory(
        '${widget.library.root.path}/recording-drafts',
      ).create(recursive: true);
      folder = await root.createTemp('take-');
      if (!mounted || ((Platform.isIOS || Platform.isMacOS) &&
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)) {
        await folder.delete();
        return;
      }
      final take = File('${folder.path}/original.wav');
      widget.engine.stop();
      (widget.captureForTest?.start ?? _recorder.start)(take.path);
      setState(() {
        _folder = folder;
        _take = take;
        _adjusted = null;
        _preparedAdjustment = null;
        _finalized = false;
        _auditioned = false;
        _recording = true;
      });
    } catch (_) {
      if (folder != null && await folder.exists())
        await folder.delete(recursive: true);
      if (mounted) setState(() => _error = copy.recStartFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _stop() {
    String? error;
    try {
      (widget.captureForTest?.finish ?? _recorder.finish)();
    } catch (_) {
      error = _copy.recFinishFailed;
    }
    setState(() {
      _recording = false;
      _finalized = error == null;
      _error = error;
    });
  }

  Future<void> _play() async {
    final copy = _copy;
    final take = _take;
    if (take == null || !_finalized) return;
    if (_audition) {
      _poll?.cancel();
      widget.engine.stop();
      setState(() {
        _audition = false;
        _auditionPaused = false;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final source = await _auditionSource(take);
      if (!mounted) return;
      await preparePlayback(
        title: _title.text.trim().isEmpty
            ? copy.recSpokenClip
            : _title.text.trim(),
        subtitle: _usesAdjustment ? copy.recAdjustedPreview : copy.recPreview,
      );
      if (!mounted) return;
      widget.engine.playFile(source.path, false, 0, 0);
      setState(() {
        _audition = true;
        _auditionPaused = false;
        _auditionElapsed = 0;
        _auditionDuration = 0;
        _auditioned = false;
        _error = null;
      });
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (widget.engine.state == PlaybackState.stopped ||
            widget.engine.state == PlaybackState.failed) {
          _poll?.cancel();
          if (mounted) {
            final played =
                widget.engine.state == PlaybackState.stopped &&
                widget.engine.trackCompleted;
            setState(() {
              _audition = false;
              _auditionPaused = false;
              _auditioned = played;
              if (!played) _error = copy.recDraftDidNotPlay;
            });
          }
        } else if (mounted && widget.guided != null) {
          final seconds = widget.engine.trackElapsed;
          final duration = widget.engine.trackDuration;
          if (seconds >= 0 && duration > 0) {
            setState(() {
              _auditionElapsed = seconds;
              _auditionDuration = duration;
            });
          }
        }
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _error = _usesAdjustment
              ? copy.recAdjustFailed
              : copy.recPlayFailed,
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleAuditionPause() {
    try {
      if (_auditionPaused) {
        widget.engine.resume();
      } else {
        widget.engine.pause();
      }
      setState(() => _auditionPaused = !_auditionPaused);
    } catch (_) {
      setState(() => _error = _copy.recPauseFailed);
    }
  }

  Future<void> _save() async {
    final copy = _copy;
    final take = _take;
    if (take == null || !_finalized || _audition) return;
    final guided = widget.guided;
    if (guided != null && !_auditioned) return;
    final adjusted = _usesAdjustment && _preparedAdjustment == _adjustment
        ? _adjusted
        : null;
    if (_usesAdjustment && adjusted == null) return;
    final name = _title.text.trim();
    if (name.isEmpty) {
      setState(() => _error = copy.recNameFirst);
      return;
    }
    setState(() => _busy = true);
    try {
      _poll?.cancel();
      widget.engine.stop();
      if ((guided != null || widget.affirmationTrack || widget.localNarrationOnly) &&
          !await recordingHasSignal(take)) {
        throw FormatException(copy.recNoSignal);
      }
      final item = await PortableStoreAccess.write(
        widget.library.root,
        () async {
          if (adjusted != null) {
            // Keep the raw version discoverable in Library before accepting
            // the adjusted version for this exact template slot.
            await widget.library.saveRecording(
              take,
              '$name (original)',
              MediaRole.narration,
              null,
              preserveDraft: true,
            );
          }
          final saved = await widget.library.saveRecording(
            adjusted ?? take,
            adjusted == null ? name : '$name (adjusted)',
            !widget.localNarrationOnly && _affirmation ? MediaRole.affirmation : MediaRole.narration,
            !widget.localNarrationOnly && _affirmation && _note.text.trim().isNotEmpty
                ? _note.text.trim()
                : null,
            preserveDraft: guided != null || widget.localNarrationOnly,
            origin: guided == null ? null : MediaOrigin.templateTake,
          );
          if (widget.localNarrationOnly && !isOrdinaryNarration(saved)) {
            throw FormatException(copy.fjRecordRoleConflict);
          }
          if (guided != null) {
            await PersonalTakeIndex(widget.library.root).accept(
              guided.prompt,
              saved,
              wording:
                  guided.prompt.sourceRevision == guided.prompt.wordingRevision
                  ? null
                  : guided.wording,
            );
          }
          return saved;
        },
      );
      final folder = _folder;
      // Acceptance is durable before cleaning the discarded staging copy.
      if (folder != null) {
        try {
          await folder.delete(recursive: true);
        } on FileSystemException {
          // The final library copy already exists; avoid reporting a failed save.
        }
      }
      _folder = null;
      _take = null;
      if (mounted) Navigator.of(context).pop(item);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message == copy.fjRecordRoleConflict
          ? copy.fjRecordRoleConflict : libraryActionMessage(copy, error));
    } on PortableStoreBusy {
      if (mounted) setState(() => _error = copy.recStoreBusy);
    } catch (_) {
      if (mounted) setState(() => _error = copy.recSaveFailed);
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _audition = false;
        });
    }
  }

  Future<void> _discard() async {
    final folder = _folder;
    if (folder == null) return;
    _poll?.cancel();
    widget.engine.stop();
    await folder.delete(recursive: true);
    if (mounted)
      setState(() {
        _folder = null;
        _take = null;
        _finalized = false;
        _auditioned = false;
        _audition = false;
        _adjusted = null;
        _preparedAdjustment = null;
        _error = null;
      });
  }

  @override
  void dispose() {
    if (Platform.isIOS || Platform.isMacOS) WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    if (_audition) widget.engine.stop();
    if (_recording) {
      try {
        (widget.captureForTest?.finish ?? _recorder.finish)();
      } catch (_) {
        /* The local draft remains. */
      }
    }
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guided = widget.guided;
    return PopScope(
      canPop: !_busy && !_recording && _take == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && mounted) {
          setState(() => _error = _copy.recBeforeLeaving);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          actions: [
            AppHelpButton(AppHelpTopic.voices, enabled: !_recording && !_busy),
          ],
          leading: guided != null && Navigator.canPop(context)
              ? NamedPageBack(_copy.recBackToSetup)
              : null,
          title: Text(
            widget.guidedDisplayName ??
                widget.guided?.name ??
                (widget.affirmationTrack
                    ? _copy.recAffirmations
                    : _copy.recordClip),
          ),
        ),
        body: guided != null || widget.readingPrompt != null
            ? GuidedRecordingLayout(
                wording: guided?.wording ?? widget.readingPrompt!,
                wordingLocale: narrationLanguage(guided?.prompt.locale) ?? widget.readingLocale,
                readingNotes: widget.readingNotes,
                controls: _controls(pinPrimary: true),
                primary: _guidedPrimary(),
              )
            : SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(_copy.recPrivacyHelp),
                    if (widget.readingNotes != null) Text(widget.readingNotes!),
                    const SizedBox(height: 16),
                    ..._controls(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _recordButton() => FilledButton.icon(
    onPressed: _busy
        ? null
        : _recording
        ? _stop
        : _begin,
    icon: Icon(_recording ? Icons.stop_circle_outlined : Icons.mic_none),
    label: Text(_recording ? _copy.recStop : _copy.recRecord),
  );

  Widget _auditionButton({bool primary = false}) {
    final action = _busy || !_finalized ? null : _play;
    final title = Text(_audition ? _copy.recStopAudition : _copy.recAudition);
    final icon = Icon(_audition ? Icons.stop : Icons.play_arrow);
    return primary
        ? FilledButton.icon(onPressed: action, icon: icon, label: title)
        : OutlinedButton.icon(onPressed: action, icon: icon, label: title);
  }

  Widget _saveButton() => FilledButton(
    onPressed:
        _busy ||
            !_finalized ||
            _audition ||
            (widget.guided != null && !_auditioned)
        ? null
        : _save,
    child: Text(widget.guided == null ? _copy.recSave : _copy.recAccept),
  );

  bool get _auditionIsPrimary =>
      _audition || (widget.guided != null && _finalized && !_auditioned);

  Widget _guidedPrimary() {
    if (_take == null || _recording) return _recordButton();
    if (_auditionIsPrimary) return _auditionButton(primary: true);
    return _saveButton();
  }

  List<Widget> _controls({bool pinPrimary = false}) => [
    if (!pinPrimary && (_take == null || _recording)) _recordButton(),
    if (_recording)
      Semantics(liveRegion: true, child: Text(_copy.recRecordingLive)),
    if (_take != null && !_recording) ...[
      if (!pinPrimary || !_auditionIsPrimary) _auditionButton(),
      if (widget.guided == null)
        televisionTextField(
          controller: _title,
          maxLength: 120,
          decoration: InputDecoration(labelText: _copy.recClipName),
        ),
      if (widget.guided == null && !widget.affirmationTrack && !widget.localNarrationOnly)
        SwitchListTile(
          title: Text(_copy.recIsAffirmation),
          value: _affirmation,
          onChanged: _busy ? null : (v) => setState(() => _affirmation = v),
        ),
      if (_affirmation && !widget.localNarrationOnly)
        televisionTextField(
          controller: _note,
          maxLength: 4096,
          maxLines: 3,
          decoration: InputDecoration(labelText: _copy.recAffirmationNote),
        ),
      if (widget.guided != null && _finalized)
        if (_audition) ...[
          OutlinedButton(
            onPressed: _busy ? null : _toggleAuditionPause,
            child: Text(
              _auditionPaused
                  ? _copy.recResumeAudition
                  : _copy.recPauseAudition,
            ),
          ),
          Semantics(
            hint: _auditionDuration <= 0
                ? _copy.recStarting
                : _copy.recProgressOf(
                    _clock(_auditionElapsed),
                    _clock(_auditionDuration),
                  ),
            child: LinearProgressIndicator(
              value: _auditionDuration <= 0
                  ? null
                  : (_auditionElapsed / _auditionDuration).clamp(0.0, 1.0),
              semanticsLabel: _copy.recProgress,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text(
              _auditionDuration <= 0
                  ? _copy.recStartingAudition
                  : '${_clock(_auditionElapsed)} / ${_clock(_auditionDuration)}',
            ),
          ),
        ] else
          Semantics(
            liveRegion: true,
            child: Text(
              _auditioned
                  ? _copy.recAuditionComplete
                  : _copy.recAuditionRequired,
            ),
          ),
      if (!pinPrimary || _auditionIsPrimary) _saveButton(),
      if(_finalized)Text(RecordingFlacCopy(context).defaultHint),
      if (widget.guided != null && _finalized)
        ExpansionTile(
          title: Text(_copy.recOptionalAdjustments),
          subtitle: Text(
            _usesAdjustment
                ? _copy.recAuditionAdjusted
                : _copy.recOriginalAudio,
          ),
          children: [
            SwitchListTile(
              title: Text(_copy.recReduceRumble),
              subtitle: Text(_copy.recReduceRumbleHelp),
              value: _adjustment.reduceRumble,
              onChanged: _busy || _audition
                  ? null
                  : (v) => _changeAdjustment((
                      reduceRumble: v,
                      level: _adjustment.level,
                    )),
            ),
            SwitchListTile(
              title: Text(_copy.recLevelVolume),
              subtitle: Text(_copy.recLevelVolumeHelp),
              value: _adjustment.level,
              onChanged: _busy || _audition
                  ? null
                  : (v) => _changeAdjustment((
                      reduceRumble: _adjustment.reduceRumble,
                      level: v,
                    )),
            ),
            Text(_copy.recReadjustHelp),
          ],
        ),
      OutlinedButton(
        onPressed: _busy ? null : _discard,
        child: Text(_copy.recDiscard),
      ),
    ],
    if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
  ];
}

/// The script is a separate scroll pane. The current transport action
/// stays in its own reserved space, never floating on top of the words.
class GuidedRecordingLayout extends StatefulWidget {
  const GuidedRecordingLayout({
    super.key,
    required this.wording,
    this.wordingLocale,
    this.readingNotes,
    required this.controls,
    this.primary,
  });

  final String wording;
  final Locale? wordingLocale;
  final String? readingNotes;
  final List<Widget> controls;
  final Widget? primary;

  @override
  State<GuidedRecordingLayout> createState() => _GuidedRecordingLayoutState();
}

class _GuidedRecordingLayoutState extends State<GuidedRecordingLayout> {
  static const _textSizes = [14.0, 16.0, 19.0, 22.0, 26.0];
  int _size = 1;

  Widget _script(BuildContext context) {
    final theme = Theme.of(context);
    final copy = ocfStrings(context);
    // Only the known narration wording gets its source language. Controls and
    // arbitrary user-entered readings retain the surrounding UI language.
    final wording = televisionReadingText(context, SelectableText(
      widget.wording,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontSize: _textSizes[_size],
        height: 1.45,
      ),
    ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 10, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    copy.recReadAloud,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              IconButton(
                tooltip: copy.recSmaller,
                onPressed: _size == 0 ? null : () => setState(() => _size--),
                icon: Icon(Icons.text_decrease, semanticLabel: copy.recSmaller),
              ),
              IconButton(
                tooltip: copy.recLarger,
                onPressed: _size == _textSizes.length - 1
                    ? null
                    : () => setState(() => _size++),
                icon: Icon(Icons.text_increase, semanticLabel: copy.recLarger),
              ),
            ],
          ),
        ),
        Expanded(
          child: TelevisionReaderScroll(
            label: copy.recReadAloud, autofocus: false, compactFocusCue: true,
            child: SingleChildScrollView(
            primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
            key: const Key('guided-recording-script'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.readingNotes != null) Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(widget.readingNotes!, key: const Key('guided-recording-notes')),
                ),
                DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: widget.wordingLocale == null
                    ? wording
                    : Semantics(
                        localeForSubtree: widget.wordingLocale,
                        child: wording,
                      ),
              ),
                ),
              ],
            ),
          ),
          ),
        ),
      ],
    );
  }

  Widget _secondary() => SingleChildScrollView(
    key: const Key('guided-recording-controls'),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: widget.controls,
    ),
  );

  Widget _pinned(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainer,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: SizedBox(width: double.infinity, child: widget.primary),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 640 &&
            bounds.maxHeight >= 190 &&
            bounds.maxWidth > bounds.maxHeight;
        final hasSecondary = widget.controls.isNotEmpty;
        if (wide) {
          return Row(
            key: const Key('guided-recording-wide'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: _script(context)),
              const VerticalDivider(width: 1),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Expanded(
                      child: hasSecondary ? _secondary() : const SizedBox(),
                    ),
                    if (widget.primary != null) _pinned(context),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            Expanded(child: _script(context)),
            const Divider(height: 1),
            if (hasSecondary)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      bounds.maxHeight * (widget.primary == null ? .58 : .30),
                ),
                child: _secondary(),
              ),
            if (widget.primary != null) _pinned(context),
          ],
        );
      },
    ),
  );
}
