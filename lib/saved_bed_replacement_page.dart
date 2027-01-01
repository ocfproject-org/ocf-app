// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'audio_source_chooser.dart';
import 'audio_sources/private_picker.dart';
import 'managed_source_picker.dart';
import 'l10n/session_ui_copy.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'official_focus_beds.dart';
import 'saved_bed_replacement.dart';
import 'timeline.dart';

typedef SavedBedSwapResult = ({bool applied, int? editIndex});

class SavedBedReplacementPage extends StatefulWidget {
  const SavedBedReplacementPage({
    this.focusDownloads,
    super.key,
    required this.library,
    required this.timeline,
    required this.oldBed,
    required this.media,
    required this.save,
    this.loadFocusBeds = loadOfficialFocusBeds,
    this.saveFocusBed,
    this.working = false,
  });

  final ManagedLibrary library;
  final SessionTimeline timeline;
  final LocalAudio oldBed;
  final bool working;
  final List<LocalAudio> media;
  final Future<void> Function(String replacementKey) save;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;

  final QuickPresetDownloads? focusDownloads;

  @override
  State<SavedBedReplacementPage> createState() =>
      _SavedBedReplacementPageState();
}

class _SavedBedReplacementPageState extends State<SavedBedReplacementPage> {
  late final _uses = savedBedUses(widget.timeline, widget.oldBed.key);
  late final _media = {for (final audio in widget.media) audio.key: audio};
  String? _newKey;
  AudioSourceKind _kind = AudioSourceKind.library;
  String? _error;
  List<SavedBedBlock> _doesNotFit = const [];
  bool _saving = false;

  String _displayError(FormatException error) => bedSwapMessage(
    ocfStrings(context),
    error.message,
    titles: widget.timeline.blocks.map((block) => block.title),
  );

  void _select(String? key) {
    setState(() {
      _newKey = key;
      _error = null;
      _doesNotFit = const [];
      if (key == null) return;
      try {
        replaceSavedBeds(widget.timeline, widget.oldBed.key, key, _media);
      } on SavedBedDoesNotFit catch (error) {
        _doesNotFit = error.blocks;
      } on FormatException catch (error) {
        _error = _displayError(error);
      }
    });
  }

  Future<void> _apply() async {
    final key = _newKey;
    if (key == null || _saving || _error != null || _doesNotFit.isNotEmpty)
      return;
    setState(() => _saving = true);
    try {
      await widget.save(key);
      if (mounted)
        Navigator.of(context)
            .pop<SavedBedSwapResult>((applied: true, editIndex: null));
    } on SavedBedDoesNotFit catch (error) {
      if (mounted) setState(() => _doesNotFit = error.blocks);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = _displayError(error));
    } on Exception {
      if (mounted)
        setState(() => _error = ocfStrings(context).savedBedSwapFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    final proposed = _newKey == null ? null : _media[_newKey];
    final voiceBlocks = [
      for (final (index, block) in widget.timeline.blocks.indexed)
        if (block.voices.any((voice) => voice.audioKey == widget.oldBed.key))
          (index: index, title: block.title),
    ];
    bool accepts(LocalAudio item) =>
        item.key != widget.oldBed.key && isReplacementBed(item);
    final choices = _media.values.where(accepts);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.working
                ? l10n.workingBedSwapAction
                : l10n.savedBedSwapAction,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              widget.timeline.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.working) Text(l10n.workingTimelineSeparate),
            Text(l10n.savedBedSwapFrom(widget.oldBed.title)),
            const SizedBox(height: 12),
            Text(l10n.savedBedSwapCount(_uses.direct.length)),
            for (final block in _uses.direct)
              Text(l10n.savedBedSwapBlock(block.index + 1, block.title)),
            if (_uses.linked.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(l10n.savedBedSwapLinked(_uses.linked.length)),
              for (final block in _uses.linked)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop<SavedBedSwapResult>((
                            applied: false,
                            editIndex: block.index,
                          )),
                    child: Text(
                      l10n.savedBedSwapEditBlock(block.index + 1, block.title),
                    ),
                  ),
                ),
            ],
            if (voiceBlocks.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(l10n.savedBedSwapVoices(voiceBlocks.length)),
              for (final block in voiceBlocks)
                Text(l10n.savedBedSwapBlock(block.index + 1, block.title)),
            ],
            if (_uses.direct.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.managedSourceImportHelp),
              AudioSourceChooser<String>(
                label: l10n.audioReplaceChoose,
                selection: proposed == null
                    ? null
                    : managedSourceChoice(proposed, _kind),
                libraryChoices: choices.map(managedSourceChoice).toList(),
                auditionSettings: widget.focusDownloads?.bedAudition,
                canAudition: (choice) => choices.any((item) => item.key == choice.value &&
                    widget.library.isStandalone(item)),
                resolveAudition: (choice) => verifyStandaloneBedForAudition(widget.library, choice.value),
                presetPicker: (choose) => ManagedSourcePresets(
                  library: widget.library,
                  focus: true,
                  ambience: true,
                  focusDownloads: widget.focusDownloads,
                  loadFocusBeds: widget.loadFocusBeds,
                  saveFocusBed: widget.saveFocusBed,
                  accepts: accepts,
                  onSelected: (item) {
                    _media[item.key] = item;
                    choose(managedSourceChoice(item, AudioSourceKind.preset));
                  },
                ),
                chooseSources:privateSourcePickerEnabled?(ctx)async{
                  final item=await pickManagedPrivateSource(ctx,widget.library,const {MediaRole.signalBed,MediaRole.ambience},audition:widget.focusDownloads?.bedAudition,accepts:accepts);if(item==null||!mounted)return null;_media[item.key]=item;return managedSourceChoice(item,AudioSourceKind.library);
                }:null,
                chooseFile: () async {
                  final item = await chooseManagedAudio(
                    context,
                    widget.library,
                    {MediaRole.signalBed, MediaRole.ambience},
                    accepts: accepts,
                  );
                  if (!mounted || item == null) return null;
                  _media[item.key] = item;
                  return managedSourceChoice(item, AudioSourceKind.file);
                },
                enabled: !_saving,
                onChanged: (choice) {
                  _kind = choice?.kind ?? AudioSourceKind.library;
                  _select(choice?.value);
                },
              ),
              if (proposed != null) Text(l10n.savedBedSwapTo(proposed.title)),
            ],
            if (_doesNotFit.isNotEmpty) ...[
              Semantics(
                liveRegion: true,
                child: Text(l10n.savedBedSwapDoesNotFit),
              ),
              for (final block in _doesNotFit)
                Text(l10n.savedBedSwapBlock(block.index + 1, block.title)),
            ],
            if (_error case final error?)
              Semantics(liveRegion: true, child: Text(error)),
            const SizedBox(height: 12),
            Text(l10n.savedBedSwapKeep),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: Text(
                    MaterialLocalizations.of(context).cancelButtonLabel,
                  ),
                ),
                FilledButton(
                  onPressed:
                      proposed == null ||
                          _saving ||
                          _doesNotFit.isNotEmpty ||
                          _error != null
                      ? null
                      : _apply,
                  child: Text(l10n.savedBedSwapApply),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
