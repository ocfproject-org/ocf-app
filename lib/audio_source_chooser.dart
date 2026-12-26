// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'audio_import_operation.dart';
import 'library_action_issue.dart';
import 'l10n/library_copy.dart';

/// Selection presentation, not a portable source reference or media role.
enum AudioSourceKind { library, preset, file }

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
    this.chooseFile,
    this.discardChoice,
    required this.onChanged,
    this.allowNone = false,
    this.enabled = true,
    this.disabledReason,
    this.emptyLabel,
  });
  final String label;
  final AudioSourceChoice<T>? selection;
  final List<AudioSourceChoice<T>> libraryChoices;
  final List<AudioSourceChoice<T>> presetChoices;
  final Widget Function(ValueChanged<AudioSourceChoice<T>>)? presetPicker;
  final Future<AudioSourceChoice<T>?> Function()? chooseFile;

  /// Retire a transient result if the initiating screen closes or disables
  /// selection before its async adapter completes.
  final Future<void> Function(AudioSourceChoice<T>)? discardChoice;
  final ValueChanged<AudioSourceChoice<T>?> onChanged;
  final bool allowNone;
  final bool enabled;
  final String? disabledReason;
  final String? emptyLabel;
  @override
  State<AudioSourceChooser<T>> createState() => _AudioSourceChooserState<T>();
}

class _AudioSourceChooserState<T> extends State<AudioSourceChooser<T>> {
  bool _busy = false;
  bool _fileBusy = false;
  bool _error = false;
  LibraryActionException? _sourceError;
  AudioImportOperation? _operation;
  @override void dispose() {
    _operation?.cancel();
    super.dispose();
  }
  bool get _editable => widget.enabled && !_busy;

  String _sourceLabel(AudioSourceKind kind) {
    final copy = ocfStrings(context);
    return switch (kind) {
      AudioSourceKind.library => copy.audioSourceLibrary,
      AudioSourceKind.preset => copy.audioSourcePresets,
      AudioSourceKind.file => copy.audioSourceFile,
    };
  }

  Future<void> _chooseList({required bool presets}) async {
    final choices = presets ? widget.presetChoices : widget.libraryChoices;
    final extra = presets ? widget.presetPicker : null;
    if (!_editable || (choices.isEmpty && extra == null)) return;
    final copy = ocfStrings(context);
    final discard = widget.discardChoice;
    setState(() {
      _busy = true;
      _error = false;
      _sourceError = null;
    });
    try {
      final result = await showDialog<AudioSourceChoice<T>>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(
            presets ? copy.audioSourcePresets : copy.audioSourceLibrary,
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final choice in choices)
                  ListTile(
                    title: Text(choice.title),
                    subtitle: choice.subtitle == null
                        ? null
                        : Text(choice.subtitle!),
                    selected: choice.value == widget.selection?.value,
                    onTap: () => Navigator.of(dialog).pop(choice),
                  ),
                if (extra != null)
                  extra((choice) {
                    // A catalog download may have completed after dismissal.
                    if (dialog.mounted &&
                        ModalRoute.of(dialog)?.isCurrent == true) {
                      Navigator.of(dialog).pop(choice);
                    }
                  }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(copy.cancel),
            ),
          ],
        ),
      );
      if (result != null) {
        if (mounted && widget.enabled) {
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseFile() async {
    if (!_editable || widget.chooseFile == null) return;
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
    final hasLibrary = widget.libraryChoices.isNotEmpty;
    final hasPresets =
        widget.presetChoices.isNotEmpty || widget.presetPicker != null;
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
        if (!hasLibrary && !hasPresets && widget.chooseFile == null)
          Text(copy.audioSourceUnavailable),
        if (selection != null &&
            (hasLibrary || hasPresets || widget.chooseFile != null))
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
                onPressed: _editable ? () => _chooseList(presets: true) : null,
                icon: const Icon(Icons.tune),
                label: Text(copy.audioSourcePresets),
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
