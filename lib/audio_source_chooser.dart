// SPDX-License-Identifier: Apache-2.0
import 'l10n/playback_copy.dart';
import 'tv_presentation.dart';
import 'media.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'audio_import_operation.dart';
import 'bed_audition.dart';
import 'library_action_issue.dart';
import 'l10n/library_copy.dart';

/// Selection presentation, not a portable source reference or media role.
enum AudioSourceKind { library, preset, file, live }

class AudioSourceChoice<T> {
  const AudioSourceChoice(this.value, this.title, this.kind, {this.subtitle});
  final T value;
  final String title;
  final AudioSourceKind kind;
  final String? subtitle;
}

/// Role-appropriate choices and verified IO are supplied by the caller.
/// Cancel/failure keeps the previous selection. Legacy selections may remain
/// visible without being offered as eligible new choices.
class AudioSourceChooser<T> extends StatefulWidget {
  const AudioSourceChooser({
    super.key,
    required this.label,
    this.selection,
    this.libraryChoices = const [],
    this.presetChoices = const [],
    this.presetPicker,
    this.choosePreset,
    this.liveValue,
    this.chooseFile,
    this.discardChoice,
    required this.onChanged,
    this.allowNone = false,
    this.enabled = true,
    this.disabledReason,
    this.emptyLabel,
    this.auditionSettings,
    this.canAudition,
    this.resolveAudition,
  }) : assert(choosePreset == null || presetPicker == null);
  /// Opt in only for lanes that accept synthesized beds. Adapt the selected
  /// plan to the existing per-screen source type after the picker closes.
  final T Function(RealtimeFocusAudio)? liveValue;
  final String label;
  final AudioSourceChoice<T>? selection;
  final List<AudioSourceChoice<T>> libraryChoices;
  final List<AudioSourceChoice<T>> presetChoices;
  final Widget Function(ValueChanged<AudioSourceChoice<T>>)? presetPicker;
  /// A sole catalog destination: push that actual route directly, not a
  /// one-button intermediary. Mixed preset rows still use presetPicker.
  final Future<AudioSourceChoice<T>?> Function(BuildContext)? choosePreset;
  final Future<AudioSourceChoice<T>?> Function()? chooseFile;

  /// Retire a transient result if the initiating screen closes or disables
  /// selection before its async adapter completes.
  final Future<void> Function(AudioSourceChoice<T>)? discardChoice;
  final ValueChanged<AudioSourceChoice<T>?> onChanged;
  final bool allowNone;
  final bool enabled;
  final String? disabledReason;
  final String? emptyLabel;
  final BedAuditionSettings? auditionSettings;
  final bool Function(AudioSourceChoice<T>)? canAudition;
  final Future<String> Function(AudioSourceChoice<T>)? resolveAudition;
  @override
  State<AudioSourceChooser<T>> createState() => _AudioSourceChooserState<T>();
}

class _AudioSourceChooserState<T> extends State<AudioSourceChooser<T>> {
  bool _busy = false;
  bool _fileBusy = false;
  bool _error = false;
  LibraryActionException? _sourceError;
  AudioImportOperation? _operation;
  final _presetFocus = FocusNode(debugLabel: 'Audio source presets');
  @override void dispose() {
    _operation?.cancel();
    _presetFocus.dispose();
    super.dispose();
  }
  bool get _editable => widget.enabled && !_busy;

  String _sourceLabel(AudioSourceKind kind) {
    final copy = ocfStrings(context);
    return switch (kind) {
      AudioSourceKind.library => copy.audioSourceLibrary,
      AudioSourceKind.preset => copy.audioSourcePresets,
      AudioSourceKind.file => copy.audioSourceFile,
      AudioSourceKind.live => copy.quickRealtimeBed,
    };
  }

  Future<void> _chooseList({required bool presets}) async {
    final choices = presets ? widget.presetChoices : widget.libraryChoices;
    final extra = presets ? widget.presetPicker : null;
    final direct = presets ? widget.choosePreset : null;
    if (!_editable || (choices.isEmpty && extra == null && direct == null)) return;
    final restorePresetFocus = direct != null &&
        MediaQuery.of(context).navigationMode == NavigationMode.directional &&
        _presetFocus.hasFocus;
    FocusManager.instance.primaryFocus?.unfocus(disposition: UnfocusDisposition.scope);
    final copy = ocfStrings(context);
    final discard = widget.discardChoice;
    setState(() {
      _busy = true;
      _error = false;
      _sourceError = null;
    });
    try {
      final result = direct != null
          ? await direct(context)
          : await showDialog<AudioSourceChoice<T>>(
        context: context,
        builder: (dialog) => _AudioChoiceDialog<T>(
          title: presets ? copy.audioSourcePresets : copy.audioSourceLibrary,
          choices: choices,
          selection: widget.selection,
          extra: extra,
          auditionSettings: widget.auditionSettings,
          canAudition: widget.canAudition,
          resolveAudition: widget.resolveAudition,
        ),
      );
      if (result != null) {
        if (mounted && widget.enabled &&
            (direct == null || ModalRoute.of(context)?.isCurrent == true)) {
          widget.onChanged(result);
        } else {
          await discard?.call(result);
        }
      }
    } on LibraryActionException catch (error) {
      if (mounted) setState(() { _error = true; _sourceError = error; });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (restorePresetFocus) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _editable && ModalRoute.of(context)?.isCurrent == true &&
                _presetFocus.canRequestFocus) _presetFocus.requestFocus();
          });
        }
      }
    }
  }

  Future<void> _chooseLive() async {
    if (!_editable || widget.liveValue == null) return;
    final copy = ocfStrings(context);
    final words = PlaybackCopy(copy);
    widget.auditionSettings?.stopCurrent();
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final choice = await showDialog<AudioSourceChoice<RealtimeFocusAudio>>(
        context: context,
        builder: (_) => _AudioChoiceDialog<RealtimeFocusAudio>(
          title: copy.quickRealtimeBed,
          selection: null,
          searchable: true,
          choices: [
            for (final audio in RealtimeFocusAudio.available.values)
              AudioSourceChoice(
                audio,
                words.focusPreset(audio.presetId, audio.presetTitle),
                AudioSourceKind.live,
              ),
          ],
          auditionSettings: widget.auditionSettings,
          resolveAudition: (row) async => row.value.nativeSource,
        ),
      );
      if (!mounted || !widget.enabled || choice == null ||
          ModalRoute.of(context)?.isCurrent != true ||
          !RealtimeFocusAudio.available.containsKey(choice.value.key)) return;
      final adapt = widget.liveValue;
      if (adapt == null) return;
      widget.onChanged(AudioSourceChoice(
        adapt(choice.value), choice.value.title, AudioSourceKind.live,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseFile() async {
    if (!_editable || widget.chooseFile == null) return;
    FocusManager.instance.primaryFocus?.unfocus(disposition: UnfocusDisposition.scope);
    final discard = widget.discardChoice;
    final operation = AudioImportOperation();
    setState(() {
      _operation = operation;
      _busy = true;
      _fileBusy = true;
      _error = false;
      _sourceError = null;
    });
    try {
      final result = await operation.run(widget.chooseFile!);
      if (result != null) {
        if (mounted && widget.enabled && !operation.cancelled) {
          widget.onChanged(result);
        } else {
          await discard?.call(result);
        }
      }
    } on AudioImportCancelled {
      // Explicit cancel preserves the existing choice.
    } on LibraryActionException catch (error) {
      if (mounted && !operation.cancelled) setState(() { _error = true; _sourceError = error; });
    } catch (_) {
      if (mounted && !operation.cancelled) setState(() => _error = true);
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _fileBusy = false;
          _operation = null;
        });
      operation.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final selection = widget.selection;
    final hasLive = widget.liveValue != null && RealtimeFocusAudio.available.isNotEmpty;
    final hasLibrary = widget.libraryChoices.isNotEmpty;
    assert(widget.choosePreset == null || widget.presetChoices.isEmpty);
    final hasPresets =
        widget.presetChoices.isNotEmpty || widget.presetPicker != null ||
        widget.choosePreset != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.titleSmall),
        if (selection == null)
          Text(
            widget.emptyLabel ??
                (widget.allowNone
                    ? copy.audioSourceNone
                    : copy.audioSourceNotSelected),
          )
        else ...[
          Text(selection.title),
          Text(_sourceLabel(selection.kind)),
          if (selection.subtitle != null) Text(selection.subtitle!),
        ],
        if (_fileBusy) ...[
          AudioImportStatus(operation: _operation!),
        ],
        if (_error)
          Semantics(liveRegion: true, child: Text(_sourceError == null ? copy.audioSourceFailed : libraryActionMessage(copy, _sourceError!))),
        if (!widget.enabled && widget.disabledReason != null)
          Text(widget.disabledReason!),
        if (!hasLive && !hasLibrary && !hasPresets && widget.chooseFile == null)
          Text(copy.audioSourceUnavailable),
        if (selection != null &&
            (hasLive || hasLibrary || hasPresets || widget.chooseFile != null))
          Text(copy.audioSourceReplace),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (hasLibrary)
              OutlinedButton.icon(
                onPressed: _editable ? () => _chooseList(presets: false) : null,
                icon: const Icon(Icons.library_music_outlined),
                label: Text(copy.audioSourceLibrary),
              ),
            if (hasPresets)
              OutlinedButton.icon(
                focusNode: _presetFocus,
                onPressed: _editable ? () => _chooseList(presets: true) : null,
                icon: const Icon(Icons.tune),
                label: Text(copy.audioSourcePresets),
              ),
            if (hasLive)
              OutlinedButton.icon(
                key: const ValueKey('farfield-live-picker'),
                onPressed: _editable ? _chooseLive : null,
                icon: const Icon(Icons.graphic_eq),
                label: Text(copy.quickRealtimeBed),
              ),
            if (widget.chooseFile != null)
              OutlinedButton.icon(
                onPressed: _editable ? _chooseFile : null,
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(copy.audioSourceChooseFile),
              ),
            if (selection != null && widget.allowNone)
              TextButton.icon(
                onPressed: _editable
                    ? () {
                        setState(() => _error = false);
                        widget.onChanged(null);
                      }
                    : null,
                icon: const Icon(Icons.close),
                label: Text(copy.audioSourceRemove),
              ),
          ],
        ),
      ],
    );
  }
}

/// Own independent audition only for this dialog; choosing a row, using an
/// extra picker, cancelling or leaving this route explicitly stops it.
class _AudioChoiceDialog<T> extends StatefulWidget {
  const _AudioChoiceDialog({
    required this.title, required this.choices, required this.selection,
    this.searchable = false,
    this.extra, this.auditionSettings, this.canAudition, this.resolveAudition,
  });
  final String title;
  final bool searchable;
  final List<AudioSourceChoice<T>> choices;
  final AudioSourceChoice<T>? selection;
  final Widget Function(ValueChanged<AudioSourceChoice<T>>)? extra;
  final BedAuditionSettings? auditionSettings;
  final bool Function(AudioSourceChoice<T>)? canAudition;
  final Future<String> Function(AudioSourceChoice<T>)? resolveAudition;
  @override
  State<_AudioChoiceDialog<T>> createState() => _AudioChoiceDialogState<T>();
}

class _AudioChoiceDialogState<T> extends State<_AudioChoiceDialog<T>> {
  String _query = '';
  BedAuditionController? _audition;
  @override
  void initState() {
    super.initState();
    final settings = widget.auditionSettings;
    if (settings != null && widget.resolveAudition != null) {
      _audition = BedAuditionController(settings,
          isCurrent: () => mounted && ModalRoute.of(context)?.isCurrent == true);
    }
  }
  void _finish([AudioSourceChoice<T>? choice]) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _audition?.stop();
    Navigator.of(context).pop(choice);
  }
  @override
  void dispose() {
    _audition?.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) { if (didPop) _audition?.stop(); },
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.searchable)
              TelevisionSearchField(
                decoration: InputDecoration(labelText: ocfStrings(context).quickPresetSearch),
                onChanged: (value) {
                  _audition?.stop();
                  setState(() => _query = value.trim().toLowerCase());
                },
              ),
            for (final choice in widget.choices)
              if (_query.isEmpty || choice.title.toLowerCase().contains(_query)) ...[
              ListTile(
                title: Text(choice.title),
                subtitle: choice.subtitle == null ? null : Text(choice.subtitle!),
                selected: choice.value == widget.selection?.value,
                onTap: () => _finish(choice),
              ),
              if (_audition case final audition?
                  when widget.canAudition?.call(choice) ?? true)
                BedAuditionControl(
                  controller: audition,
                  identity: choice,
                  live: choice.kind == AudioSourceKind.live,
                  verify: () => widget.resolveAudition!(choice),
                ),
            ],
            if (widget.extra case final extra?)
              extra(_finish),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _finish(),
          child: Text(ocfStrings(context).cancel),
        ),
      ],
    ),
  );
}

/// Also used by managed Library import, not just custom session pickers.
class AudioImportStatus extends StatelessWidget {
  const AudioImportStatus({super.key, required this.operation});
  final AudioImportOperation operation;
  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return ListenableBuilder(listenable: operation, builder: (context, _) {
      final label = operation.cancelled ? copy.audioImportCancelling : switch(operation.stage) {
        AudioImportStage.opening => copy.audioSourceLoading,
        AudioImportStage.validating => copy.audioImportValidating,
        AudioImportStage.decoding => copy.audioImportDecoding,
        AudioImportStage.verifying => copy.audioImportVerifying,
        AudioImportStage.saving => copy.audioImportSaving,
      };
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const LinearProgressIndicator(),
        Semantics(liveRegion:true, child:Text(label)),
        if(operation.bytes>0) Text(copy.audioImportBytes((operation.bytes / (1024*1024)).floor())),
        TextButton(onPressed:operation.cancelled?null:operation.cancel,child:Text(copy.cancel)),
      ]);
    });
  }
}
