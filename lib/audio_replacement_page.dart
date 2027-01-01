// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'audio_replacement.dart';
import 'audio_source_chooser.dart';
import 'audio_sources/private_picker.dart';
import 'managed_source_picker.dart';
import 'official_focus_beds.dart';
import 'saved_bed_replacement.dart';
import 'l10n/strings.dart';
import 'media.dart';

enum ReplaceAudioResult { keptOriginal, deletedOriginal }

class AudioReplacementPage extends StatefulWidget {
  const AudioReplacementPage({
    super.key,
    required this.original,
    required this.choices,
    required this.review,
    required this.apply,
    this.library,
    this.focusDownloads,
  });

  final LocalAudio original;
  final List<LocalAudio> choices;
  final ManagedLibrary? library;
  final QuickPresetDownloads? focusDownloads;
  final Future<AudioSwapPlan> Function(LocalAudio) review;
  final Future<ReplaceAudioResult> Function(AudioSwapPlan) apply;

  @override
  State<AudioReplacementPage> createState() => _AudioReplacementPageState();
}

class _AudioReplacementPageState extends State<AudioReplacementPage> {
  LocalAudio? _selected;
  AudioSourceKind _kind = AudioSourceKind.library;
  late final _choices = {for (final item in widget.choices) item.key: item};
  AudioSwapPlan? _plan;
  bool _busy = false;
  bool _failed = false;

  bool _accepts(LocalAudio row) =>
      row.role == widget.original.role &&
      ReplaceAudioReferences.compatible(widget.original, row) &&
      (widget.library?.isStandalone(row) ?? true);

  Future<void> _choose(AudioSourceChoice<String>? choice) async {
    if (_busy || choice == null) return;
    final selected = _choices[choice.value];
    if (selected == null || !_accepts(selected)) return;
    _kind = choice.kind;
    setState(() {
      _selected = selected;
      _busy = true;
      _failed = false;
      _plan = null;
    });
    try {
      final next = await widget.review(selected);
      if (mounted) setState(() => _plan = next);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apply(AudioSwapPlan plan) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final result = await widget.apply(plan);
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted)
        setState(() {
          _failed = true;
          _plan = null;
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final plan = _plan;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(copy.audioReplaceAll)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(copy.audioReplaceFor(widget.original.title)),
              const SizedBox(height: 12),
              if (widget.library != null) Text(copy.managedSourceImportHelp),
              AudioSourceChooser<String>(
                label: copy.audioReplaceChoose,
                selection: _selected == null
                    ? null
                    : managedSourceChoice(_selected!, _kind),
                libraryChoices: _choices.values
                    .where(_accepts)
                    .map(managedSourceChoice)
                    .toList(),
                auditionSettings: widget.library != null && isReplacementBed(widget.original)
                    ? widget.focusDownloads?.bedAudition : null,
                canAudition: (choice) => switch (_choices[choice.value]) {
                  final item? when _accepts(item) && (widget.library?.isStandalone(item) ?? false) => true,
                  _ => false,
                },
                resolveAudition: (choice) => verifyStandaloneBedForAudition(
                    widget.library!, choice.value, signalOnly: widget.original.role == MediaRole.signalBed),
                choosePreset: widget.library != null && widget.original.role == MediaRole.signalBed
                    ? (context) async {
                        final library = widget.library!;
                        final picked = await pickOfficialFocusBed(context, library: library,
                          load: loadQuickPlayFocusBeds, quickDownloads: widget.focusDownloads, searchable: true);
                        if (!mounted || _busy || picked == null) return null;
                        final item = picked.$2;
                        requireManagedSource(library, item, _accepts);
                        _choices[item.key] = item;
                        return managedSourceChoice(item, AudioSourceKind.preset);
                      } : null,
                presetPicker:
                    widget.library != null && widget.original.role == MediaRole.ambience
                    ? (choose) => ManagedSourcePresets(
                        library: widget.library!,
                        ambience: true,
                        focusDownloads: widget.focusDownloads,
                        accepts: _accepts,
                        onSelected: (item) {
                          _choices[item.key] = item;
                          choose(
                            managedSourceChoice(item, AudioSourceKind.preset),
                          );
                        },
                      )
                    : null,
                chooseSources:widget.library!=null&&privateSourceRolesEligible({widget.original.role})?(ctx)async{
                  final item=await pickManagedPrivateSource(ctx,widget.library!,{widget.original.role},audition:widget.focusDownloads?.bedAudition,accepts:_accepts);if(item==null||!mounted)return null;_choices[item.key]=item;return managedSourceChoice(item,AudioSourceKind.library);
                }:null,
                chooseFile: widget.library == null
                    ? null
                    : () async {
                        final item = await chooseManagedAudio(
                          context,
                          widget.library!,
                          {widget.original.role},
                          accepts: _accepts,
                        );
                        if (!mounted || item == null) return null;
                        _choices[item.key] = item;
                        return managedSourceChoice(item, AudioSourceKind.file);
                      },
                enabled: !_busy,
                onChanged: _choose,
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_failed) Text(copy.audioReplaceReviewAgain),
              if (plan != null) ...[
                const SizedBox(height: 8),
                if (plan.savedMix) Text(copy.libraryUseSavedMix),
                if (plan.openMixLanes > 0) Text(copy.libraryUseOpenMix),
                if (plan.workingBackground) Text(copy.timelineBackgroundLabel),
                if (plan.workingBlocks > 0)
                  Text(copy.audioReplaceWorkingCount(plan.workingBlocks)),
                if (plan.presets > 0)
                  Text(copy.audioReplacePresetCount(plan.presets)),
                for (final title in plan.sessions) Text(title),
                if (plan.leftBehind > 0)
                  Text(copy.audioReplaceIncomplete(plan.leftBehind)),
                if (plan.hasChanges)
                  FilledButton(
                    onPressed: _busy ? null : () => _apply(plan),
                    child: Text(
                      plan.canDelete
                          ? copy.audioReplaceAndDelete
                          : copy.audioReplaceEditable,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
