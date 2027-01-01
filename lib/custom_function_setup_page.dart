// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'custom_function_practice.dart';
import 'custom_function_starter.dart';
import 'custom_function_store.dart';
import 'audio_source_roles.dart';
import 'engine.dart';
import 'media.dart';
import 'personal_takes.dart';
import 'audio_source_chooser.dart';
import 'audio_sources/private_picker.dart';
import 'official_focus_beds.dart';
import 'l10n/strings.dart';
import 'template_preparation.dart';

enum CustomFunctionSetupText {
  pageTitle,
  notOfficial,
  saveRecipe,
  saveRevision,
  recipeSaved,
  saveBeforeRecording,
  ready,
  missing,
  invalidRecording,
  record,
  refresh,
  focus10,
  focus11,
  ending,
  waking,
  wakingWithoutSleep,
  leaveAsleep,
  confirmSleepCloser,
  assemble,
  loadingFailed,
  saveFailed,
  recordFailed,
  assemblyFailed,
}

typedef CustomFunctionSetupCopy = String Function(CustomFunctionSetupText);
typedef CustomFunctionPromptLabel = String Function(
  CustomFunctionRecordingPrompt,
);
typedef CustomFunctionRecordAction = Future<void> Function(
  BuildContext context,
  CustomFunctionEnding ending,
  String resource,
  String label,
);

/// Recording/assembly setup for an explicitly reviewed custom recipe.
/// Actual Create navigation is a separate integration. The native factory
/// supplies the existing guided RecordingPage route, independently verified
/// take readiness, and the existing timeline assembler.
class CustomFunctionSetupPage extends StatefulWidget {
  const CustomFunctionSetupPage({
    super.key,
    required this.practice,
    required this.copy,
    required this.promptLabel,
    required this.sectionLabel,
    required this.readinessLabel,
    required this.onRecord,
    required this.onAssembled,
    this.nativeEngine,
    this.editPreparation,
    this.preparationTitle,
    this.preparationDefaultLabel,
    this.preparationCustomLabel,
    this.preparationHelp,
    this.focusDownloads,
  });

  factory CustomFunctionSetupPage.native({
    Key? key,
    required CustomFunctionPractice practice,
    required NativeEngine engine,
    required CustomFunctionSetupCopy copy,
    required CustomFunctionPromptLabel promptLabel,
    required String Function(String) sectionLabel,
    required String Function(int ready, int total) readinessLabel,
    required Future<void> Function(CustomFunctionAssembly) onAssembled,
    Future<CustomFunctionPractice?> Function(
      BuildContext,
      CustomFunctionPractice,
    )?
    editPreparation,
    String Function(PreparationPart)? preparationTitle,
    String? preparationDefaultLabel,
    String? preparationCustomLabel,
    String? preparationHelp,
    QuickPresetDownloads? focusDownloads,
  }) => CustomFunctionSetupPage(
    key: key,
    practice: practice,
    copy: copy,
    promptLabel: promptLabel,
    sectionLabel: sectionLabel,
    readinessLabel: readinessLabel,
    onAssembled: onAssembled,
    nativeEngine: engine,
    editPreparation: editPreparation,
    preparationTitle: preparationTitle,
    preparationDefaultLabel: preparationDefaultLabel,
    preparationCustomLabel: preparationCustomLabel,
    preparationHelp: preparationHelp,
    focusDownloads: focusDownloads,
    onRecord: (context, ending, resource, label) async {
      await practice.openRecorder(
        context,
        engine: engine,
        ending: ending,
        resource: resource,
        displayLabel: label,
      );
    },
  );

  final CustomFunctionPractice practice;
  final CustomFunctionSetupCopy copy;
  final CustomFunctionPromptLabel promptLabel;
  final String Function(String sectionId) sectionLabel;
  final String Function(int ready, int total) readinessLabel;
  final CustomFunctionRecordAction onRecord;
  final Future<void> Function(CustomFunctionAssembly) onAssembled;
  final NativeEngine? nativeEngine;
  final QuickPresetDownloads? focusDownloads;
  final Future<CustomFunctionPractice?> Function(
    BuildContext,
    CustomFunctionPractice,
  )?
  editPreparation;
  final String Function(PreparationPart)? preparationTitle;
  final String? preparationDefaultLabel,
      preparationCustomLabel,
      preparationHelp;

  @override
  State<CustomFunctionSetupPage> createState() =>
      _CustomFunctionSetupPageState();
}

class _CustomFunctionSetupPageState extends State<CustomFunctionSetupPage> {
  late CustomFunctionPractice _practice;
  CustomFunctionEnding _ending = CustomFunctionEnding.waking;
  CustomFunctionImportReview? _saveReview;
  Map<String, CustomTakeReadiness> _takes = const {};
  List<LocalAudio> _beds = const [];
  String? _focus10, _focus11;
  final _verifiedFocusSelections = <int, String>{};
  CustomFunctionSetupText? _status;
  bool _busy = true, _sleepCloserConfirmed = false;
  int? _activeAudioPicker;
  bool get _saved =>
      _saveReview?.status == CustomFunctionImportStatus.identical;
  bool get _canAssemble =>
      _saved &&
      !_busy &&
      _takes.isNotEmpty &&
      _takes.values.every((take) => take.status == CustomTakeStatus.ready) &&
      _beds.any((bed) => bed.key == _focus10) &&
      _beds.any((bed) => bed.key == _focus11) &&
      (!_ending.leavesAsleep || _sleepCloserConfirmed);

  String _word(CustomFunctionSetupText key) => widget.copy(key);

  @override
  void initState() {
    super.initState();
    _practice = widget.practice;
    _load();
  }

  /// Reload after returning from recording. Canceled/rejected recorder routes
  /// cannot report readiness unless exact accepted, verified media exists.
  Future<void> _load() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final review = await _practice.reviewSave();
      final takes = await _practice.readiness(_ending);
      final beds = await _practice.availableBeds();
      if (!mounted) return;
      setState(() {
        _saveReview = review;
        _takes = takes;
        _beds = beds;
      });
    } on Exception {
      if (mounted)
        setState(() {
          _saveReview = null;
          _takes = const {};
          _beds = const [];
          _status = CustomFunctionSetupText.loadingFailed;
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final reviewed = _saveReview;
    if (_busy || reviewed == null || _saved) return;
    setState(() => _busy = true);
    try {
      // The button explicitly labels saving a different reviewed revision.
      await _practice.saveRecipe(
        allowAnotherRevision:
            reviewed.status == CustomFunctionImportStatus.anotherRevision,
      );
      if (mounted) await _load();
    } on Exception {
      if (mounted) setState(() => _status = CustomFunctionSetupText.saveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _record(String resource, CustomTakeReadiness take) async {
    if (_busy || !_saved) return;
    setState(() => _busy = true);
    try {
      await _practice.requireSaved();
      if (!mounted) return;
      final engine = widget.nativeEngine;
      if (engine != null) {
        await _practice.openRecorder(
          context,
          engine: engine,
          ending: _ending,
          resource: resource,
          displayLabel: widget.promptLabel(take.prompt),
        );
      } else {
        await widget.onRecord(
          context,
          _ending,
          resource,
          widget.promptLabel(take.prompt),
        );
      }
      if (mounted) await _load();
    } on Exception {
      if (mounted)
        setState(() => _status = CustomFunctionSetupText.recordFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _assemble() async {
    if (!_canAssemble) return;
    setState(() => _busy = true);
    try {
      final result = await _practice.assemble(
        ending: _ending,
        focus10Key: _focus10!,
        focus11Key: _focus11!,
        sectionTitle: widget.sectionLabel,
        confirmedSleepCloser: _sleepCloserConfirmed,
        preparationTitle: widget.preparationTitle,
        verifyNativeDurations: widget.nativeEngine != null,
      );
      if (mounted) await widget.onAssembled(result);
    } on Exception {
      if (mounted) {
        await _load();
        if (mounted)
          setState(() => _status = CustomFunctionSetupText.assemblyFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  CustomFunctionSetupText _endingLabel(CustomFunctionEnding ending) =>
      switch (ending) {
        CustomFunctionEnding.waking => CustomFunctionSetupText.waking,
        CustomFunctionEnding.wakingWithoutSleep =>
          CustomFunctionSetupText.wakingWithoutSleep,
        CustomFunctionEnding.leaveAsleep => CustomFunctionSetupText.leaveAsleep,
      };

  CustomFunctionSetupText _takeLabel(CustomTakeStatus status) =>
      switch (status) {
        CustomTakeStatus.ready => CustomFunctionSetupText.ready,
        CustomTakeStatus.missing => CustomFunctionSetupText.missing,
        CustomTakeStatus.invalidMedia =>
          CustomFunctionSetupText.invalidRecording,
      };

  bool _bedEligible(LocalAudio item) => isSignalBed(item);

  Future<AudioSourceChoice<String>?> _importBed(int level) async {
    if (_busy) return null;
    setState(() {
      _busy = true;
      _activeAudioPicker = level;
    });
    try {
      final item = await _practice.library.pickAndImport(MediaRole.signalBed);
      if (item == null || !mounted) return null;
      if (!_bedEligible(item))
        throw const FormatException('Incompatible bed role.');
      final beds = await _practice.availableBeds();
      if (!mounted) return null;
      final actual = beds.where((bed) => bed.key == item.key).firstOrNull;
      if (actual == null)
        throw const FormatException('Selected bed is unavailable.');
      setState(() => _beds = beds);
      return AudioSourceChoice(actual.key, actual.title, AudioSourceKind.file);
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _activeAudioPicker = null;
        });
    }
  }

  Widget _pickBed(
    CustomFunctionSetupText label,
    int level,
    String? selected,
    ValueChanged<String?> changed,
  ) {
    final choices = _beds.where(_bedEligible).toList();
    final prior = _beds.where((bed) => bed.key == selected).firstOrNull;
    final verified = selected != null && _verifiedFocusSelections[level] == selected;
    final legacy = selected != null && !verified &&
        !choices.any((bed) => bed.key == selected);
    return AudioSourceChooser<String>(
    key: ValueKey('custom-source-$level'),
    label: _word(label),
    selection: selected == null
        ? null
        : AudioSourceChoice(
            selected,
            '${legacy ? '${ocfStrings(context).fjLegacySelected}: ' : ''}${prior?.title ?? ocfStrings(context).segMissing}',
            verified ? AudioSourceKind.preset : AudioSourceKind.library,
            subtitle: legacy ? ocfStrings(context).fjLegacySourceHelp : null,localAudio:prior,
          ),
    libraryChoices: [
      for (final bed in choices)
        AudioSourceChoice(bed.key, bed.title, AudioSourceKind.library,localAudio:bed),
    ],
    auditionSettings: widget.focusDownloads?.bedAudition,
    canAudition: (choice) => choices.any((item) => item.key == choice.value &&
        _practice.library.isStandalone(item)),
    resolveAudition: (choice) => verifyStandaloneBedForAudition(
        _practice.library, choice.value),
    choosePreset: widget.nativeEngine == null
        ? null
        : (context) async {
            if (_busy) return null;
            final picked = await pickOfficialFocusBed(context,
              library: _practice.library, level: level,
              quickDownloads: widget.focusDownloads,
            );
            if (!mounted || _busy || picked == null || !isGenericBed(picked.$2)) return null;
            final item = picked.$2;
            // The picker already verified the exact managed bytes. Refresh
            // only this record and the accepted-prompt roles, not every pack.
            final actual = await _practice.library.readStandaloneByKey(item.key);
            final accepted = (await PersonalTakeIndex(_practice.library.root).entries())
                .values.map((take) => take.audio).toSet();
            if (!mounted || _busy || actual == null ||
                !isGenericBed(actual, acceptedTakeKeys: accepted)) return null;
            setState(() {
              _beds = [..._beds.where((bed) => bed.key != actual.key), actual]
                ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
              _verifiedFocusSelections[level] = actual.key;
            });
            return AudioSourceChoice(
              actual.key, actual.title, AudioSourceKind.preset,localAudio:actual,
            );
          },
    chooseSources:widget.nativeEngine!=null&&privateSourcePickerEnabled?(ctx)async{
      final item=await pickManagedPrivateSource(ctx,_practice.library,const {MediaRole.signalBed},audition:widget.focusDownloads?.bedAudition,accepts:_bedEligible);
      if(item==null||!mounted)return null;final beds=await _practice.availableBeds();if(!mounted)return null;final actual=beds.where((bed)=>bed.key==item.key).firstOrNull;if(actual==null)throw const FormatException('Selected bed is unavailable.');setState(()=>_beds=beds);return AudioSourceChoice(actual.key,actual.title,AudioSourceKind.library,localAudio:actual);
    }:null,
    chooseFile: widget.nativeEngine == null ? null : () => _importBed(level),
    enabled: !_busy || _activeAudioPicker == level,
    allowNone: true,
    onChanged: (choice) => changed(choice?.value),
  );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_word(CustomFunctionSetupText.pageTitle))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.practice.recipe.title),
          Text(_word(CustomFunctionSetupText.notOfficial)),
          if (_saved)
            Text(_word(CustomFunctionSetupText.recipeSaved))
          else ...[
            Text(_word(CustomFunctionSetupText.saveBeforeRecording)),
            FilledButton(
              key: const ValueKey('custom-save-before-recording'),
              onPressed: _busy || _saveReview == null ? null : _save,
              child: Text(
                _word(
                  _saveReview?.status ==
                          CustomFunctionImportStatus.anotherRevision
                      ? CustomFunctionSetupText.saveRevision
                      : CustomFunctionSetupText.saveRecipe,
                ),
              ),
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_status case final status?)
            Semantics(liveRegion: true, child: Text(_word(status))),
          if (widget.editPreparation != null) ...[
            Text(widget.preparationHelp!),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      try {
                        final changed = await widget.editPreparation!(
                          context,
                          _practice,
                        );
                        if (!mounted) return;
                        if (changed != null) {
                          _practice = changed;
                          await _load();
                        }
                      } on Exception {
                        if (mounted)
                          setState(
                            () => _status =
                                CustomFunctionSetupText.assemblyFailed,
                          );
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
              child: Text(widget.preparationCustomLabel!),
            ),
            if (_practice.preparation != null)
              TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        _practice = widget.practice;
                        _load();
                      },
                child: Text(widget.preparationDefaultLabel!),
              )
            else
              Text(widget.preparationDefaultLabel!),
          ],
          if (widget.nativeEngine != null)
            Text(ocfStrings(context).managedSourceImportHelp),
          _pickBed(
            CustomFunctionSetupText.focus10,
            10,
            _focus10,
            (value) => setState(() => _focus10 = value),
          ),
          _pickBed(
            CustomFunctionSetupText.focus11,
            11,
            _focus11,
            (value) => setState(() => _focus11 = value),
          ),
          DropdownButtonFormField<CustomFunctionEnding>(
            key: ValueKey(_ending),
            isExpanded: true,
            initialValue: _ending,
            decoration: InputDecoration(
              labelText: _word(CustomFunctionSetupText.ending),
            ),
            items: [
              for (final choice in CustomFunctionEnding.values)
                DropdownMenuItem(
                  value: choice,
                  child: Text(
                    _word(_endingLabel(choice)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _busy
                ? null
                : (choice) {
                    if (choice == null) return;
                    setState(() {
                      _ending = choice;
                      _sleepCloserConfirmed = false;
                    });
                    _load();
                  },
          ),
          if (_ending.leavesAsleep)
            CheckboxListTile(
              title: Text(_word(CustomFunctionSetupText.confirmSleepCloser)),
              value: _sleepCloserConfirmed,
              onChanged: _busy
                  ? null
                  : (value) =>
                        setState(() => _sleepCloserConfirmed = value == true),
            ),
          const SizedBox(height: 12),
          Text(
            widget.readinessLabel(
              _takes.values
                  .where((take) => take.status == CustomTakeStatus.ready)
                  .length,
              _takes.length,
            ),
          ),
          OutlinedButton(
            onPressed: _busy ? null : _load,
            child: Text(_word(CustomFunctionSetupText.refresh)),
          ),
          for (final entry in _takes.entries)
            Card(
              key: ValueKey(entry.key),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(widget.promptLabel(entry.value.prompt)),
                    Text(_word(_takeLabel(entry.value.status))),
                    TextButton(
                      key: ValueKey('record.' + entry.key),
                      onPressed: _busy || !_saved
                          ? null
                          : () => _record(entry.key, entry.value),
                      child: Text(_word(CustomFunctionSetupText.record)),
                    ),
                  ],
                ),
              ),
            ),
          FilledButton(
            key: const ValueKey('custom-assemble'),
            onPressed: _canAssemble ? _assemble : null,
            child: Text(_word(CustomFunctionSetupText.assemble)),
          ),
        ],
      ),
    ),
  );
}
