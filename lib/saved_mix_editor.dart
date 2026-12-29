// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'l10n/session_ui_copy.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'mix.dart';
import 'mix_panel.dart';
import 'official_focus_beds.dart';

Future<void> openSavedMixEditor(
  BuildContext context, {
  required String title,
  required MixDraft mix,
  required List<LocalAudio> media,
  ManagedLibrary? library,
  QuickPresetDownloads? focusDownloads,
  ValueChanged<LocalAudio>? onMediaAdded,
  required Future<void> Function(String title, MixDraft mix) onSave,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    settings: const RouteSettings(name: 'create/saved-sessions/edit-mix'),
    builder: (_) => SavedMixEditor(
      title: title,
      mix: mix,
      media: media,
      library: library,
      focusDownloads: focusDownloads,
      onMediaAdded: onMediaAdded,
      onSave: onSave,
    ),
  ),
);

/// Edits an independent copy of one named mix, never the working mixer.
class SavedMixEditor extends StatefulWidget {
  const SavedMixEditor({
    super.key,
    required this.title,
    required this.mix,
    required this.media,
    required this.onSave,
    this.library,
    this.focusDownloads,
    this.onMediaAdded,
  });

  final String title;
  final MixDraft mix;
  final List<LocalAudio> media;
  final ManagedLibrary? library;
  final QuickPresetDownloads? focusDownloads;
  final ValueChanged<LocalAudio>? onMediaAdded;
  final Future<void> Function(String title, MixDraft mix) onSave;

  @override
  State<SavedMixEditor> createState() => _SavedMixEditorState();
}

class _SavedMixEditorState extends State<SavedMixEditor> {
  final _form = GlobalKey<FormState>();
  late final _draft = MixDraft.decode(widget.mix.encode());
  late String _title = widget.title;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    final l10n = ocfStrings(context);
    if (!_form.currentState!.validate()) {
      setState(() => _error = l10n.savedMixCheckFields);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_title.trim(), MixDraft.decode(_draft.encode()));
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (error) {
      if (mounted) {
        setState(
          () => _error = sessionUiError(
            l10n,
            error.message,
            l10n.savedMixSaveError,
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = l10n.savedMixSaveError);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.savedMixEditTitle)),
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.savedMixEditHelp),
                const SizedBox(height: 12),
                televisionTextFormField(
                  initialValue: _title,
                  enabled: !_saving,
                  maxLength: 120,
                  decoration: InputDecoration(labelText: l10n.savedMixName),
                  onChanged: (value) => _title = value,
                  validator: (value) =>
                      value!.trim().isEmpty ? l10n.savedMixNameRequired : null,
                ),
                MixPanel(
                  media: widget.media,
                  library: widget.library,
                  focusDownloads: widget.focusDownloads,
                  onMediaAdded: widget.onMediaAdded,
                  draft: _draft,
                  active: _saving,
                  editingNamedMix: true,
                  onSave: null,
                ),
                const SizedBox(height: 12),
                televisionTextFormField(
                  initialValue: '${_draft.timer}',
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.savedMixTimer,
                    helperText: l10n.savedMixTimerHelp,
                    helperMaxLines: 3,
                  ),
                  validator: (value) {
                    final seconds = int.tryParse(value?.trim() ?? '');
                    return seconds == null || seconds < 0 || seconds > 86400
                        ? l10n.savedMixTimerInvalid
                        : null;
                  },
                  onChanged: (value) {
                    final seconds = int.tryParse(value.trim());
                    if (seconds != null && seconds >= 0 && seconds <= 86400) {
                      setState(() => _draft.timer = seconds);
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.fadeSleep),
                  value: _draft.timer > 0 && _draft.fade,
                  onChanged: _saving || _draft.timer == 0
                      ? null
                      : (enabled) => setState(() => _draft.fade = enabled),
                ),
                if (_error case final message?)
                  Semantics(liveRegion: true, child: Text(message)),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(l10n.savedMixSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
