// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'audio_source_roles.dart';
import 'audio_source_chooser.dart';
import 'bed_audition.dart';
import 'l10n/strings.dart';
import 'focus_journey.dart';
import 'editor_return_position.dart';
import 'journey_narration.dart';
import 'media.dart';
import 'interval_cue_settings.dart';
import 'settings_dropdown.dart';
import 'template_preparation.dart';
import 'timeline.dart';

typedef JourneyCopy = String Function(String key, String fallback);
typedef JourneyPreparationUpdate = ({
  PreparationStep step,
  Map<String, LocalAudio> library,
  SharedPreparationBindings? shared,
});
typedef JourneyAudioUpdate = ({
  LocalAudio audio,
  Map<String, LocalAudio> library,
  SharedPreparationBindings? shared,
});
typedef PickJourneyAudio = Future<JourneyAudioUpdate?> Function(MediaRole role);
typedef ResolveJourneyPreparation = Future<JourneyPreparationUpdate?> Function(
  PreparationStep step,
);

/// Standalone creation/review surface. The parent supplies the actual local
/// media, localized copy and save/continue handlers. No download, playback,
/// global Smart Play settings or working timeline is modified by this page.
class FocusJourneySetupPage extends StatefulWidget {
  const FocusJourneySetupPage({
    super.key,
    required this.initial,
    required this.catalog,
    required this.library,
    this.shared,
    this.acceptedTakeKeys = const {},
    this.copy,
    this.validationCopy,
    this.onSaveDraft,
    this.onContinue,
    this.verifyReview,
    this.supportsShared,
    this.onResolveShared,
    this.onRecordLocal,
    this.onRecordCount,
    this.countPromptText,
    this.onPickAudio,
    this.onPickSourceAudio,
    this.preparationOnly = false,
    this.requiredGuided = const {},
    this.verifyPreparation,
    this.onContinuePreparation,
    this.bedAudition,
    this.resolveBedAudition,
    this.canAuditionBed,
  });

  final FocusJourneyDraft initial;
  final FocusJourneyBedCatalog catalog;
  final Map<String, LocalAudio> library;
  final SharedPreparationBindings? shared;
  final Set<String> acceptedTakeKeys;
  final JourneyCopy? copy;
  final String Function(String message)? validationCopy;
  final FutureOr<void> Function(FocusJourneyDraft)? onSaveDraft;
  final Future<void> Function(FocusJourneyCompilation)? verifyReview;
  final bool Function(PreparationSelection)? supportsShared;
  final ResolveJourneyPreparation? onResolveShared;
  final ResolveJourneyPreparation? onRecordLocal;
  final Future<JourneyAudioUpdate?> Function(JourneyCountPrompt)? onRecordCount;
  final String Function(int, int)? countPromptText;
  final PickJourneyAudio? onPickAudio;
  final PickJourneyAudio? onPickSourceAudio;
  final ValueChanged<FocusJourneyCompilation>? onContinue;
  // The same editor can review only preparation for an independent custom
  // function. Its dummy journey seed is never used to compile any hold.
  final bool preparationOnly;
  final Set<PreparationPart> requiredGuided;
  final Future<List<SessionSegment>> Function(PreparationPlan)?
  verifyPreparation;
  final ValueChanged<PreparationPlan>? onContinuePreparation;
  final BedAuditionSettings? bedAudition;
  final bool Function(LocalAudio)? canAuditionBed;
  final Future<String> Function(String key, JourneyBedOrigin origin, {required bool signalOnly})? resolveBedAudition;

  @override
  State<FocusJourneySetupPage> createState() => _FocusJourneySetupPageState();
}

class _HoldRow {
  _HoldRow(this.id, this.hold);
  final int id;
  FocusJourneyHold hold;
}

class _FocusJourneySetupPageState extends State<FocusJourneySetupPage> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late String _title;
  late PreparationPlan _prep;
  late Map<PreparationPart, JourneyPreparationBed> _prepBeds;
  late List<_HoldRow> _holds;
  int _nextId = 0;
  int? _customLevel;
  late int _target, _limit;
  late TimelineEnding _ending;
  int? _waking, _fade, _endFade;
  TimelineBackground? _background;
  String? _backgroundAudioKey;
  String? _activeAudioPicker;
  TimelineTransitionCue? _cue;
  FocusJourneyCompilation? _review;
  List<SessionSegment>? _prepReview;
  final _holdAnchors = <int, GlobalKey>{};
  final _sweepAnchors = <int, GlobalKey>{};
  final _prepAnchors = <PreparationPart, GlobalKey>{};
  final _prepDurationReset = <PreparationPart, int>{};
  final _countWordReset = <int, int>{};
  int? _issueHold;
  PreparationPart? _issuePart;
  String? _issueText;
  String? _error;
  late Map<String, LocalAudio> _library;
  SharedPreparationBindings? _shared;
  bool _busy = false;
  bool _verifyingReview = false;
  int _generation = 0;

  String _s(String key, String fallback) =>
      widget.copy?.call(key, fallback) ?? fallback;
  String _focus(int level) => '${_s('focus', 'Focus')} $level';
  String _part(PreparationPart part) => _s('part.${part.id}', part.label);

  @override
  void initState() {
    super.initState();
    final draft = widget.initial;
    _title = draft.title;
    _prep = draft.preparation;
    _prepBeds = Map.of(draft.preparationBeds);
    _holds = [for (final hold in draft.holds) _HoldRow(_nextId++, hold)];
    _target = _holds.last.hold.level;
    _limit = draft.limitFrames;
    _ending = draft.ending;
    _waking = draft.wakingTailFrames;
    _fade = draft.bedTransitionFrames;
    _endFade = draft.endFadeFrames;
    _background = draft.background;
    _backgroundAudioKey = draft.backgroundAudioKey;
    _cue = draft.transitionCue;
    _library = widget.library;
    _shared = widget.shared;
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _generation++;
    _review = null;
    _prepReview = null;
    _error = null;
    _issueHold = null;
    _issuePart = null;
    _issueText = null;
  });

  List<FocusJourneyHold> get _holdValues => [
    for (final row in _holds) row.hold,
  ];
  JourneySweepProblem? _sweepProblem(int index) =>
      journeySweepProblem(_holdValues, index);
  List<int> get _incompatibleSweeps => [
    for (final (index, row) in _holds.indexed)
      if (row.hold.sweepToNext && _sweepProblem(index) != null) index,
  ];

  String _sweepProblemCopy(JourneySweepProblem problem) => switch (problem) {
    JourneySweepProblem.noNext => _s(
      'sweepNoAwakeJoin',
      'A sweep needs a next hold.',
    ),
    JourneySweepProblem.shortJoin => _s(
      'sweepShortJoin',
      'A sweep needs 30 seconds before the join and 4 seconds in the next hold.',
    ),
    JourneySweepProblem.overlap => _s(
      'sweepOverlap',
      'This sweep overlaps the previous sweep. Extend the hold or use a regular transition.',
    ),
  };

  void _showIssue(GlobalKey? key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || key?.currentContext == null) return;
      final context = key!.currentContext!;
      unawaited(
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 250),
          alignment: .15,
        ),
      );
      // Announce the visible inline issue to accessibility while leaving
      // keyboard input focus on the user's prior field.
    });
  }

  void _useRegularTransitions(List<int> indices) => _change(() {
    for (final index in indices) {
      final row = _holds[index];
      row.hold = _hold(row.hold, sweep: false);
    }
  });

  FocusJourneyDraft _draft() => FocusJourneyDraft(
    title: _title,
    preparation: _prep,
    preparationBeds: _prepBeds,
    holds: _holds.map((row) => row.hold).toList(),
    limitFrames: _limit,
    ending: _ending,
    wakingTailFrames: _waking,
    bedTransitionFrames: _fade,
    endFadeFrames: _endFade,
    background: _background,
    backgroundAudioKey: _backgroundAudioKey,
    transitionCue: _cue,
  );

  Future<void> _submit({required bool review}) async {
    if (_busy) return;
    if (!_form.currentState!.validate()) {
      setState(() {
        _review = null;
        _prepReview = null;
        _error = _s('invalidFields', 'Correct the highlighted fields first.');
      });
      return;
    }
    if (review && !widget.preparationOnly) {
      final blocked = _incompatibleSweeps;
      if (blocked.isNotEmpty) {
        setState(() {
          _review = null;
          _prepReview = null;
          _error = _s(
            'sweepReviewBlocked',
            'Review paused: fix the highlighted stereo sweep choices or use regular transitions.',
          );
        });
        _showIssue(_sweepAnchors[_holds[blocked.first].id]);
        return;
      }
    }
    final generation = _generation;
    setState(() {
      _busy = true;
      _verifyingReview = review;
      _error = null;
      _issueText = null;
      _issuePart = null;
      _issueHold = null;
      _review = null;
      _prepReview = null;
    });
    try {
      if (widget.preparationOnly) {
        final verified = widget.verifyPreparation;
        if (verified == null)
          throw const FormatException('Missing preparation verifier.');
        final result = await verified(_prep);
        if (mounted && generation == _generation) {
          setState(() => _prepReview = result);
        }
        return;
      }
      final draft = _draft();
      if (!review) {
        await widget.onSaveDraft?.call(draft);
        return;
      }
      final result = draft.compile(
        catalog: widget.catalog,
        library: _library,
        shared: _shared,
        acceptedTakeKeys: _scriptedKeys,
        preparationLabel: _part,
        focusLabel: _focus,
        bedLabel: (level, pinned, origin) => origin == JourneyBedOrigin.local
            ? '${_focus(level)} · ${pinned == null ? _s('localBed', 'User-owned bed') : _s('matchingCatalogAudio', 'Matching catalog audio')}'
            : pinned?.preset == null
            ? _focus(level)
            : _s('preset.${pinned!.preset!.id}', pinned.preset!.title),
      );
      await widget.verifyReview?.call(result);
      if (mounted && _generation == generation) {
        setState(() => _review = result);
      }
    } on FormatException catch (error) {
      if (mounted && _generation == generation) {
        final message = error.message.toString();
        final translated = widget.validationCopy?.call(message) ?? message;
        GlobalKey? target;
        setState(() {
          _error = translated;
          if (error is JourneyReviewFailure) {
            _issueText = translated;
            if (error.part case final part?) {
              _issuePart = part;
              target = _prepAnchors[part];
              if (message.startsWith('Increase the duration')) {
                _issueText = _s(
                  'prepDurationFit',
                  'Increase this preparation duration or leave it blank to follow narration.',
                );
              }
            } else if (error.holdIndex case final index?
                when index < _holds.length) {
              _issueHold = _holds[index].id;
              target = _holdAnchors[_issueHold];
              if (translated ==
                  _s(
                    'reviewInvalid',
                    'Check the selected local audio, exact shared takes, hold durations, transitions and ending before reviewing.',
                  )) {
                _issueText = _s(
                  'holdReviewSource',
                  'Check this hold’s selected bed, level, duration and sweep.',
                );
              }
            }
            _error = null;
          }
        });
        _showIssue(target);
      }
    } catch (_) {
      if (mounted && _generation == generation) {
        setState(
          () => _error = _s(
            'operationFailed',
            'Could not complete this journey operation.',
          ),
        );
      }
    } finally {
      if(mounted)setState((){_busy=false;_verifyingReview=false;});
    }
  }

  Future<void> _resolvePreparation(
    PreparationStep step,
    ResolveJourneyPreparation resolver,
  ) async {
    if (_busy) return;
    final position = EditorReturnPosition.capture(_scroll, _prepAnchors[step.part]);
    final generation = _generation;
    setState(() {
      _busy = true;
      _review = null;
      _error = null;
    });
    try {
      final selection = await resolver(step);
      if (!mounted || generation != _generation || selection == null) return;
      if (selection.step.selection != step.selection ||
          selection.step.mode != PreparationMode.guided) {
        throw const FormatException('Invalid preparation source.');
      }
      _change(() {
        // A source change must not silently replace the listener’s timing.
        _prep = _prep.withStep(
          selection.step.withDuration(step.durationFrames),
        );
        _library = selection.library;
        _shared = selection.shared;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _s(
            'preparationFailed',
            'Could not prepare this component. Select or record local narration.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      position.restore(() => mounted);
    }
  }

  String _seconds(int? value) => value == null
      ? ''
      : (value / timelineRate)
            .toStringAsFixed(6)
            .replaceFirst(RegExp(r'\.?0+$'), '');

  int? _parseSeconds(String raw, {bool optional = false, int min = 2}) {
    if (optional && raw.trim().isEmpty) return null;
    final seconds = double.tryParse(raw.trim());
    if (seconds == null) throw const FormatException('Invalid seconds.');
    final result = timelineFramesForSeconds(seconds);
    if (result < min) throw const FormatException('Invalid seconds.');
    return result;
  }

  Widget _duration({
    required String field,
    required String label,
    required int? frames,
    required ValueChanged<int?> changed,
    bool optional = false,
    int min = 2,
    int max = timelineMaxFrames,
    String? hint,
  }) => televisionTextFormField(
    key: ValueKey(field),
    initialValue: _seconds(frames),
    decoration: InputDecoration(labelText: label, hintText: hint),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    validator: (raw) {
      try {
        final value = _parseSeconds(raw ?? '', optional: optional, min: min);
        if (value != null && value > max)
          throw const FormatException('Invalid seconds.');
        return null;
      } on FormatException {
        return _s('invalidTime', 'Enter a valid duration in seconds.');
      }
    },
    onChanged: (raw) {
      try {
        final value = _parseSeconds(raw, optional: optional, min: min);
        if (value != null && value > max)
          throw const FormatException('Invalid seconds.');
        _change(() => changed(value));
      } on FormatException {
        // Keep the invalid draft field visible and fail the form on submit.
        _change(() {});
      }
    },
  );

  Widget _select<T>({
    required String id,
    required String label,
    required Map<T, String> choices,
    required T? value,
    required ValueChanged<T?> selected,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      SettingsDropdown<T>(
        key: ValueKey(id),
        options: choices,
        value: value != null && choices.containsKey(value) ? value : null,
        hint: Text(_s('choose', 'Choose')),
        onChanged: selected,
      ),
    ],
  );

  String _option(PreparationOption option) =>
      _s('option.${option.name}', switch (option) {
        PreparationOption.full => 'Full',
        PreparationOption.short => 'Short',
        PreparationOption.reminder => 'Reminder',
        PreparationOption.off => 'Omit',
      });

  Set<String> get _scriptedKeys => {
    ...widget.acceptedTakeKeys,
    ...?_shared?.accepted.values,
  };
  bool _ordinaryNarration(LocalAudio audio) =>
      isOrdinaryNarration(audio, acceptedTakeKeys: _scriptedKeys);
  bool _signalBed(LocalAudio audio) =>
      isSignalBed(audio, acceptedTakeKeys: _scriptedKeys);
  bool _canAuditionBed(AudioSourceChoice<String> choice, {required bool signalOnly}) {
    if (widget.resolveBedAudition == null) return false;
    final split = choice.value.indexOf(':');
    if (split < 0) return false;
    final audio = _library[choice.value.substring(split + 1)];
    if (audio == null || widget.canAuditionBed?.call(audio) == false) return false;
    return signalOnly && choice.kind == AudioSourceKind.library
        ? _signalBed(audio) : _genericBed(audio);
  }

  Future<String> _resolveAuditionBed(AudioSourceChoice<String> choice,
      {required bool signalOnly}) {
    final split = choice.value.indexOf(':');
    return widget.resolveBedAudition!(choice.value.substring(split + 1),
        JourneyBedOrigin.values.byName(choice.value.substring(0, split)),
        signalOnly: signalOnly && choice.kind == AudioSourceKind.library);
  }

  bool _genericBed(LocalAudio audio) =>
      isGenericBed(audio, acceptedTakeKeys: _scriptedKeys);

  String _legacyLabel(String title) =>
      '${_s('legacySelected', 'Previously selected')}: $title';
  String get _legacyHelp => _s(
    'legacySourceHelp',
    'This existing selection is kept, but is not offered for new choices in this field. Replace it or remove it if it is not intended.',
  );

  Widget _preparation(PreparationStep step) {
    void update(PreparationStep replacement) => _change(() {
      _prep = _prep.withStep(replacement);
      if (replacement.mode != PreparationMode.guided) {
        _prepBeds.remove(replacement.part);
      }
    });
    final id = step.part.id;
    final fitted = step.fittedDurationFrames(_library, shared: _shared);
    final localChoices = <String, String>{
      for (final audio in _library.values)
        if (_ordinaryNarration(audio)) audio.key: audio.title,
    };
    final legacy = step.clips.where((clip) {
      final audio = _library[clip.audioKey];
      if (clip.sharedPrompt != null) {
        return _shared?.accepted[clip.sharedPrompt] != clip.audioKey ||
            !(_shared?.expected[step.selection]?.contains(clip.sharedPrompt) ??
                false);
      }
      return audio == null || !_ordinaryNarration(audio);
    }).toList();
    if (step.clips.length == 1) {
      final clip = step.clips.single;
      if (!localChoices.containsKey(clip.audioKey)) {
        localChoices[clip.audioKey] =
            clip.sharedPrompt != null && legacy.isEmpty
            ? (_library[clip.audioKey]?.title ??
                  _s('missingNarration', 'Selected narration is missing'))
            : _legacyLabel(
                _library[clip.audioKey]?.title ??
                    _s('missingNarration', 'Selected narration is missing'),
              );
      }
    }
    return Card(
      key: ValueKey('prep-card-$id'),
      child: Padding(
        key: _prepAnchors.putIfAbsent(step.part, GlobalKey.new),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _part(step.part),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_issuePart == step.part && _issueText != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _issueText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            _select(
              id: 'prep-option-$id',
              label: _s('preparationChoice', 'Preparation choice'),
              choices: {
                for (final option in step.part.options)
                  if (!widget.requiredGuided.contains(step.part) ||
                      option != PreparationOption.off)
                    option: _option(option),
              },
              value: step.option,
              selected: (option) {
                if (option == null || option == step.option) return;
                update(
                  PreparationStep(
                    part: step.part,
                    option: option,
                    mode: option == PreparationOption.off
                        ? PreparationMode.omitted
                        : PreparationMode.guided,
                  ),
                );
              },
            ),
            if (step.mode != PreparationMode.omitted) ...[
              _select(
                id: 'prep-mode-$id',
                label: _s('preparationMode', 'Preparation mode'),
                choices: {
                  PreparationMode.guided: _s('guided', 'Guided narration'),
                  if (!widget.requiredGuided.contains(step.part))
                    PreparationMode.silent: _s('silent', 'Silent interval'),
                },
                value: step.mode,
                selected: (mode) {
                  if (mode == null || mode == step.mode) return;
                  update(
                    PreparationStep(
                      part: step.part,
                      option: step.option,
                      mode: mode,
                      durationFrames: mode == PreparationMode.silent
                          ? 30 * timelineRate
                          : null,
                    ),
                  );
                },
              ),
              if (step.mode == PreparationMode.guided) ...[
                if (widget.supportsShared?.call(step.selection) == true &&
                    widget.onResolveShared != null)
                  OutlinedButton(
                    key: ValueKey('prep-shared-$id'),
                    onPressed: _busy
                        ? null
                        : () => _resolvePreparation(
                            step,
                            widget.onResolveShared!,
                          ),
                    child: Text(
                      _s('resolveShared', 'Set up exact shared narration'),
                    ),
                  )
                else if (widget.supportsShared != null)
                  Text(
                    _s(
                      'sharedUnavailable',
                      'No admitted shared source for this option and language. Select or record local narration.',
                    ),
                  ),
                if (widget.onRecordLocal != null)
                  OutlinedButton(
                    key: ValueKey('prep-record-$id'),
                    onPressed: _busy
                        ? null
                        : () =>
                              _resolvePreparation(step, widget.onRecordLocal!),
                    child: Text(_s('recordLocal', 'Record local narration')),
                  ),
                if (step.clips.isEmpty)
                  Text(
                    _s(
                      'needsNarration',
                      'Choose or record narration for this component.',
                    ),
                  )
                else if (step.clips.length > 1)
                  for (final clip in step.clips)
                    Text(
                      _library[clip.audioKey]?.title ??
                          _s(
                            'missingNarration',
                            'Selected narration is missing',
                          ),
                    ),
                if (legacy.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(_legacyHelp)),
                if (step.clips.isNotEmpty)
                  TextButton(
                    key: ValueKey('prep-clear-narration-$id'),
                    onPressed: _busy
                        ? null
                        : () => update(
                            PreparationStep(
                              part: step.part,
                              option: step.option,
                              mode: step.mode,
                              durationFrames: step.durationFrames,
                            ),
                          ),
                    child: Text(
                      _s('clearNarration', 'Remove selected narration'),
                    ),
                  ),
                AudioSourceChooser<String>(
                  key: ValueKey('prep-clip-$id'),
                  label: _s(
                    'localNarration',
                    'Select or replace local narration',
                  ),
                  selection: step.clips.length == 1
                      ? AudioSourceChoice(
                          step.clips.single.audioKey,
                          localChoices[step.clips.single.audioKey] ??
                              _s(
                                'missingNarration',
                                'Selected narration is missing',
                              ),
                          AudioSourceKind.library,
                        )
                      : null,
                  libraryChoices: [
                    for (final entry in localChoices.entries)
                      if (_library[entry.key] case final audio? when _ordinaryNarration(audio))
                      AudioSourceChoice(
                        entry.key,
                        entry.value,
                        AudioSourceKind.library,
                      ),
                  ],
                  chooseFile: widget.onPickAudio == null
                      ? null
                      : () async {
                          final audio = await _pickManaged(
                            MediaRole.narration,
                            'prep-clip-$id',
                          );
                          return audio == null
                              ? null
                              : AudioSourceChoice(
                                  audio.key,
                                  audio.title,
                                  AudioSourceKind.file,localAudio:audio,
                                );
                        },
                  enabled: !_busy || _activeAudioPicker == 'prep-clip-$id',
                  onChanged: (choice) {
                    if (choice == null ||
                        (step.clips.length == 1 && choice.value == step.clips.single.audioKey)) return;
                    update(
                      PreparationStep(
                        part: step.part,
                        option: step.option,
                        mode: step.mode,
                        durationFrames: step.durationFrames,
                        clips: [PreparationClip(audioKey: choice.value)],
                      ),
                    );
                  },
                ),
                if (!widget.preparationOnly) _preparationBed(step),
              ],
              KeyedSubtree(
                key: ValueKey((
                  step.part,
                  step.option,
                  step.mode,
                  _prepDurationReset[step.part] ?? 0,
                )),
                child: _duration(
                  field:
                      'prep-duration-$id-${step.option.name}-${step.mode.name}',
                  label: step.mode == PreparationMode.guided
                      ? _s(
                          'guidedDuration',
                          'Duration in seconds (blank follows narration)',
                        )
                      : _s('durationSeconds', 'Duration in seconds'),
                  frames: step.durationFrames,
                  optional: step.mode == PreparationMode.guided,
                  hint: step.mode == PreparationMode.guided && fitted != null
                      ? _seconds(fitted)
                      : null,
                  changed: (frames) {
                    _prep = _prep.withStep(step.withDuration(frames));
                  },
                ),
              ),
              if (step.mode == PreparationMode.guided)
                if (step.durationFrames == null)
                  Text(
                    key: ValueKey('prep-fitted-duration-$id'),
                    [
                      _s('fitDuration', 'Fit duration to voice'),
                      if (fitted != null)
                        '${_seconds(fitted)} ${_s('secondsUnit', 's')}',
                    ].join(' · '),
                  )
                else
                  TextButton(
                    key: ValueKey('prep-fit-duration-$id'),
                    onPressed: _busy
                        ? null
                        : () => _change(() {
                            _prep = _prep.withStep(step.withDuration(null));
                            _prepDurationReset[step.part] =
                                (_prepDurationReset[step.part] ?? 0) + 1;
                          }),
                    child: Text(_s('fitDuration', 'Fit duration to voice')),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  GlobalKey? _pickerAnchor(String id) {
    for (final part in PreparationPart.values) {
      if (id == 'prep-bed-${part.id}' || id == 'prep-clip-${part.id}') return _prepAnchors[part];
    }
    for (final row in _holds) {
      if (id.endsWith('-${row.id}') && id.startsWith('hold-')) return _holdAnchors[row.id];
    }
    return null;
  }

  Future<LocalAudio?> _pickManaged(MediaRole role, String id,{bool fromSources=false}) async {
    final picker=fromSources?widget.onPickSourceAudio:widget.onPickAudio;
    if (_busy || picker == null) return null;
    final position = EditorReturnPosition.capture(_scroll, _pickerAnchor(id));
    final generation = _generation;
    setState(() {
      _busy = true;
      _activeAudioPicker = id;
    });
    try {
      final result = await picker(role);
      if (!mounted || generation != _generation || result == null) return null;
      final audio = result.audio;
      final scripted = {..._scriptedKeys, ...?result.shared?.accepted.values};
      final eligible = switch (role) {
        MediaRole.narration => isOrdinaryNarration(audio, acceptedTakeKeys: scripted),
        MediaRole.signalBed => isSignalBed(audio, acceptedTakeKeys: scripted),
        MediaRole.ambience => isGenericBed(audio, acceptedTakeKeys: scripted),
        _ => false,
      };
      if (!eligible || result.library[audio.key]?.role != audio.role) {
        throw const FormatException('Invalid selected audio source.');
      }
      setState(() {
        _library = result.library;
        _shared = result.shared;
      });
      return audio;
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _activeAudioPicker = null;
        });
      position.restore(() => mounted);
    }
  }

  Widget _preparationBed(PreparationStep step) {
    final id = 'prep-bed-${step.part.id}';
    final selected = _prepBeds[step.part];
    final matching = selected?.bed.origin == JourneyBedOrigin.local
        ? widget.catalog.matchingInstalledPreset(_library[selected!.bed.audioKey])
        : null;
    final libraryChoices = <AudioSourceChoice<String>>[];
    for (final audio in _library.values) {
      if (!_genericBed(audio)) continue;
      final match = widget.catalog.matchingInstalledPreset(audio);
      if (match != null && !FocusJourneyBedCatalog.isExperimental(match) &&
          (selected?.bed.origin != JourneyBedOrigin.local ||
              selected?.bed.audioKey != audio.key)) continue;
      libraryChoices.add(AudioSourceChoice(
        'local:${audio.key}', audio.title, AudioSourceKind.library,localAudio:audio,
        subtitle: match == null
            ? _s('localBed', 'User-owned bed')
            : _s('matchingCatalogAudio', 'Matching catalog audio'),
      ));
    }
    final presets = <AudioSourceChoice<String>>[];
    final levels = <String, int>{};
    for (final level in widget.catalog.availableLevels.toList()..sort()) {
      for (final bed in widget.catalog.choicesFor(level)) {
        final key = 'catalog:${bed.key}';
        levels[key] = level;
        presets.add(
          AudioSourceChoice(
            key,
            (bed.preset == null
                    ? _focus(level)
                    : _s('preset.${bed.preset!.id}', bed.preset!.title)) +
                ' · Farfield',
            AudioSourceKind.preset,
            subtitle: _library.containsKey(bed.key)
                ? null
                : _s('notSaved', 'not saved locally'),
          ),
        );
      }
    }
    final selectedKey = selected == null
        ? null
        : '${selected.bed.origin.name}:${selected.bed.audioKey}';
    final legacyBed = selected != null &&
        selected.bed.origin == JourneyBedOrigin.local &&
        !(_library[selected.bed.audioKey] != null && _genericBed(_library[selected.bed.audioKey]!));
    final selection = selectedKey == null
        ? null
        : [
                ...libraryChoices,
                ...presets,
              ].where((c) => c.value == selectedKey).firstOrNull ??
              AudioSourceChoice(
                selectedKey,
                _legacyLabel(_library[selected!.bed.audioKey]?.title ??
                    _s('unavailableBed', 'Selected bed is unavailable')),
                selected.bed.origin == JourneyBedOrigin.catalog
                    ? AudioSourceKind.preset
                    : AudioSourceKind.library,
                subtitle: _legacyHelp,localAudio:_library[selected.bed.audioKey],
              );
    final experimental =
        selected?.level != null &&
        widget.catalog
            .choicesFor(selected!.level!)
            .where((b) => b.key == selected.bed.audioKey)
            .any(FocusJourneyBedCatalog.isExperimental);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AudioSourceChooser<String>(
          key: ValueKey(id),
          label: _s('preparationBed', 'Preparation sound bed'),
          selection: selection,
          libraryChoices: libraryChoices,
          presetChoices: presets,
          auditionSettings: widget.bedAudition,
          canAudition: (choice) => _canAuditionBed(choice, signalOnly: false),
          resolveAudition: (choice) => _resolveAuditionBed(choice, signalOnly: false),
          chooseSources:widget.onPickSourceAudio==null?null:(_)async{final audio=await _pickManaged(MediaRole.signalBed,id,fromSources:true);return audio==null?null:AudioSourceChoice('local:${audio.key}',audio.title,AudioSourceKind.library,localAudio:audio);},
          chooseFile: widget.onPickAudio == null
              ? null
              : () async {
                  final audio = await _pickManaged(MediaRole.signalBed, id);
                  return audio == null
                      ? null
                      : AudioSourceChoice(
                          'local:${audio.key}',
                          audio.title,
                          AudioSourceKind.file,localAudio:audio,
                        );
                },
          allowNone: true,
          enabled: !_busy || _activeAudioPicker == id,
          onChanged: (choice) => _change(() {
            if (choice == null) {
              _prepBeds.remove(step.part);
              return;
            }
            final key = choice.value;
            if (key == selectedKey) return;
            final split = key.indexOf(':');
            final bed = JourneyBedReference(
              audioKey: key.substring(split + 1),
              origin: JourneyBedOrigin.values.byName(key.substring(0, split)),
            );
            _prepBeds[step.part] = JourneyPreparationBed(
              bed: bed,
              level: levels[key],
              gain: selected?.gain ?? .65,
            );
          }),
        ),
        if (selected != null) ...[
          Text(_s('bedGain', 'Bed volume')),
          Slider(
            key: ValueKey('prep-bed-gain-${step.part.id}'),
            value: selected.gain,
            divisions: 100,
            label: '${(selected.gain * 100).round()}%',
            onChanged: (gain) => _change(
              () => _prepBeds[step.part] = JourneyPreparationBed(
                bed: selected.bed,
                level: selected.level,
                gain: gain,
              ),
            ),
          ),
        ],
        if (legacyBed) Text(_legacyHelp),
        if (matching != null && !FocusJourneyBedCatalog.isExperimental(matching))
          OutlinedButton(
            key: ValueKey('prep-verified-${step.part.id}'),
            onPressed: _busy ? null : () => _change(
              () => _prepBeds[step.part] = JourneyPreparationBed(
                bed: JourneyBedReference(audioKey: matching.key, origin: JourneyBedOrigin.catalog),
                level: widget.catalog.catalogLevel(matching),
                gain: selected!.gain,
              ),
            ),
            child: Text(_s('useVerifiedPreset', 'Use matching catalog preset (verified on review)')),
          ),
        if (experimental)
          CheckboxListTile(
            title: Text(
              _s('experimentalAccept', 'I choose this experimental profile.'),
            ),
            value: selected.bed.acknowledgeExperimental,
            onChanged: (value) => _change(
              () => _prepBeds[step.part] = JourneyPreparationBed(
                level: selected.level,
                gain: selected.gain,
                bed: JourneyBedReference(
                  audioKey: selected.bed.audioKey,
                  origin: selected.bed.origin,
                  acknowledgeExperimental: value == true,
                ),
              ),
            ),
          ),
      ],
    );
  }

  FocusJourneyHold _hold(
    FocusJourneyHold original, {
    int? duration,
    bool? sweep,
    double? gain,
    JourneyCountPrompt? count,
    bool clearCount = false,
  }) => FocusJourneyHold(
    level: original.level,
    durationFrames: duration ?? original.durationFrames,
    bed: original.bed,
    bedGain: gain ?? original.bedGain,
    sweepToNext: sweep ?? original.sweepToNext,
    intervalCue:original.intervalCue,
    countPrompt: clearCount ? null : count ?? original.countPrompt,
  );

  Widget _holdCard(int index, _HoldRow row) {
    final hold = row.hold;
    final id = row.id;
    final sweepProblem = _sweepProblem(index);
    final matching = hold.bed?.origin == JourneyBedOrigin.local
        ? widget.catalog.matchingInstalledSweepBed(hold.level, hold.bed, _library)
        : null;
    final libraryChoices = <AudioSourceChoice<String>>[];
    for (final audio in _library.values) {
      if (!_signalBed(audio)) continue;
      if (widget.catalog.matchingInstalledSweepBed(
          hold.level, JourneyBedReference(audioKey: audio.key, origin: JourneyBedOrigin.local), _library) != null &&
          (hold.bed?.origin != JourneyBedOrigin.local || hold.bed?.audioKey != audio.key)) continue;
      libraryChoices.add(AudioSourceChoice(
        'local:${audio.key}', audio.title, AudioSourceKind.library,localAudio:audio,
        subtitle: widget.catalog.matchingInstalledPreset(audio) == null
            ? _s('localBed', 'User-owned bed')
            : _s('matchingCatalogAudio', 'Matching catalog audio'),
      ));
    }
    final presetChoices = <AudioSourceChoice<String>>[
      for (final bed in widget.catalog.choicesFor(hold.level))
        AudioSourceChoice(
          'catalog:${bed.key}',
          (bed.preset == null
                  ? _focus(bed.level)
                  : _s('preset.${bed.preset!.id}', bed.preset!.title)) +
              ' · Farfield',
          AudioSourceKind.preset,
          subtitle: _library.containsKey(bed.key)
              ? null
              : _s('notSaved', 'not saved locally'),
        ),
    ];
    final selected = hold.bed == null
        ? null
        : '${hold.bed!.origin.name}:${hold.bed!.audioKey}';
    final legacyBed = selected != null &&
        ![...libraryChoices, ...presetChoices].any((choice) => choice.value == selected);
    final selection = selected == null
        ? null
        : [
                ...libraryChoices,
                ...presetChoices,
              ].where((c) => c.value == selected).firstOrNull ??
              AudioSourceChoice(
                selected,
                _legacyLabel(_library[hold.bed!.audioKey]?.title ??
                    _s('unavailableBed', 'Selected bed is unavailable')),
                hold.bed!.origin == JourneyBedOrigin.catalog
                    ? AudioSourceKind.preset
                    : AudioSourceKind.library,
                subtitle: _legacyHelp,localAudio:_library[hold.bed!.audioKey],
              );
    final levels = <int>{
      ...widget.catalog.availableLevels,
      18,
      20,
      hold.level,
    }.toList()..sort();
    final experimental =
        widget.catalog
            .choicesFor(hold.level)
            .where((bed) => bed.key == hold.bed?.audioKey)
            .any(FocusJourneyBedCatalog.isExperimental) &&
        hold.bed?.origin == JourneyBedOrigin.catalog;
    return Card(
      key: ValueKey('hold-card-$id'),
      child: Padding(
        key: _holdAnchors.putIfAbsent(id, GlobalKey.new),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('${index + 1}. ${_focus(hold.level)}')),
                IconButton(
                  tooltip: _s('moveEarlier', 'Move earlier'),
                  onPressed: index == 0
                      ? null
                      : () => _change(() {
                          _holds.removeAt(index);
                          _holds.insert(index - 1, row);
                        }),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: _s('moveLater', 'Move later'),
                  onPressed: index == _holds.length - 1
                      ? null
                      : () => _change(() {
                          _holds.removeAt(index);
                          _holds.insert(index + 1, row);
                        }),
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: _s('removeHold', 'Remove hold'),
                  onPressed: _holds.length == 1
                      ? null
                      : () => _change(() => _holds.removeAt(index)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            if (_issueHold == id && _issueText != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _issueText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            _select(
              id: 'hold-level-$id',
              label: _s('level', 'Focus level'),
              choices: {for (final level in levels) level: _focus(level)},
              value: hold.level,
              selected: (level) {
                if (level == null || level == hold.level) return;
                _change(
                  () => row.hold = FocusJourneyHold(
                    level: level,
                    durationFrames: hold.durationFrames,
                    bed: widget.catalog.preferred(level),
                    bedGain: hold.bedGain,
                    sweepToNext: hold.sweepToNext,
                    intervalCue:widget.catalog.preferred(level)==null?null:hold.intervalCue,
                    countPrompt: hold.countPrompt,
                  ),
                );
              },
            ),
            if (hold.level == 20)
              Text(_s('sleep20', 'Explicit Focus 20 sleep hold; no Focus bed.'))
            else ...[
              if (widget.catalog.choicesFor(hold.level).isEmpty)
                Text(
                  _s(
                    'noCatalogBed',
                    'No pinned bed for this level. Select a user-owned bed or change the level.',
                  ),
                ),
              AudioSourceChooser<String>(
                key: ValueKey('hold-bed-$id'),
                label: _s('bed', 'Exact bed or variant'),
                selection: selection,
                libraryChoices: libraryChoices,
                presetChoices: presetChoices,
                auditionSettings: widget.bedAudition,
                canAudition: (choice) => _canAuditionBed(choice, signalOnly: true),
                resolveAudition: (choice) => _resolveAuditionBed(choice, signalOnly: true),
                chooseSources:widget.onPickSourceAudio==null?null:(_)async{final audio=await _pickManaged(MediaRole.signalBed,'hold-bed-$id',fromSources:true);return audio==null?null:AudioSourceChoice('local:${audio.key}',audio.title,AudioSourceKind.library,localAudio:audio);},
                chooseFile: widget.onPickAudio == null
                    ? null
                    : () async {
                        final audio = await _pickManaged(
                          MediaRole.signalBed,
                          'hold-bed-$id',
                        );
                        return audio == null
                            ? null
                            : AudioSourceChoice(
                                'local:${audio.key}',
                                audio.title,
                                AudioSourceKind.file,localAudio:audio,
                              );
                      },
                enabled: !_busy || _activeAudioPicker == 'hold-bed-$id',
                onChanged: (choice) {
                  if (choice == null || choice.value == selected) return;
                  final value = choice.value;
                  final split = value.indexOf(':');
                  _change(
                    () => row.hold = FocusJourneyHold(
                      level: hold.level,
                      durationFrames: hold.durationFrames,
                      bed: JourneyBedReference(
                        audioKey: value.substring(split + 1),
                        origin: JourneyBedOrigin.values.byName(
                          value.substring(0, split),
                        ),
                      ),
                      bedGain: hold.bedGain,
                      sweepToNext: hold.sweepToNext,
                      intervalCue:hold.intervalCue,
                      countPrompt: hold.countPrompt,
                    ),
                  );
                },
              ),
              Text(_s('bedGain', 'Bed volume')),
              Slider(
                key: ValueKey('hold-bed-gain-$id'),
                value: hold.bedGain,
                onChanged: (value) =>
                    _change(() => row.hold = _hold(hold, gain: value)),
                divisions: 100,
                label: '${(hold.bedGain * 100).round()}%',
              ),
              if(hold.bed!=null) IntervalCueSettings(key:ValueKey('hold-reminder-$id'),
                value:hold.intervalCue,media:_library.values,acceptedTakeKeys:_scriptedKeys,
                enabled:!_busy||_activeAudioPicker=='hold-reminder-$id',
                onImport:widget.onPickAudio==null?null:()=>_pickManaged(MediaRole.ambience,'hold-reminder-$id'),
                onChanged:(cue)=>_change(()=>row.hold=FocusJourneyHold(level:hold.level,
                  durationFrames:hold.durationFrames,bed:hold.bed,bedGain:hold.bedGain,
                  sweepToNext:hold.sweepToNext,intervalCue:cue,countPrompt:hold.countPrompt))),
              if (legacyBed) Text(_legacyHelp),
              if (hold.bed != null)
                TextButton(
                  key: ValueKey('hold-clear-bed-$id'),
                  onPressed: _busy
                      ? null
                      : () => _change(
                          () => row.hold = FocusJourneyHold(
                            level: hold.level,
                            durationFrames: hold.durationFrames,
                            bedGain: hold.bedGain,
                            sweepToNext: hold.sweepToNext,
                            countPrompt: hold.countPrompt,
                          ),
                        ),
                  child: Text(_s('clearBed', 'Remove selected bed')),
                ),
              if (matching != null)
                OutlinedButton(
                  key: ValueKey('hold-verified-$id'),
                  onPressed: _busy
                      ? null
                      : () => _change(
                          () => row.hold = FocusJourneyHold(
                            level: hold.level,
                            durationFrames: hold.durationFrames,
                            bed: JourneyBedReference(
                              audioKey: matching.key,
                              origin: JourneyBedOrigin.catalog,
                            ),
                            bedGain: hold.bedGain,
                            sweepToNext: hold.sweepToNext,
                            intervalCue:hold.intervalCue,
                      countPrompt: hold.countPrompt,
                          ),
                        ),
                  child: Text(
                    _s(
                      'useVerifiedPreset',
                      'Use matching catalog preset (verified on review)',
                    ),
                  ),
                ),
              if (experimental)
                CheckboxListTile(
                  title: Text(
                    _s(
                      'experimentalAccept',
                      'I choose this experimental profile.',
                    ),
                  ),
                  value: hold.bed!.acknowledgeExperimental,
                  onChanged: (value) => _change(
                    () => row.hold = FocusJourneyHold(
                      level: hold.level,
                      durationFrames: hold.durationFrames,
                      bed: JourneyBedReference(
                        audioKey: hold.bed!.audioKey,
                        origin: hold.bed!.origin,
                        acknowledgeExperimental: value == true,
                      ),
                      bedGain: hold.bedGain,
                      sweepToNext: hold.sweepToNext,
                      intervalCue:hold.intervalCue,
                      countPrompt: hold.countPrompt,
                    ),
                  ),
                ),
            ],
            CheckboxListTile(
              title: Text(_s('sweep', 'Explicit stereo sweep to next hold')),
              subtitle: Text(
                _s(
                  'sweepEligibility',
                  'Optional directional stereo motion, independent of the bed. Requires sufficient transition time.',
                ),
              ),
              key: ValueKey('hold-sweep-$id'),
              value: hold.sweepToNext,
              onChanged: _busy || (sweepProblem != null && !hold.sweepToNext)
                  ? null
                  : (value) => _change(
                      () => row.hold = _hold(hold, sweep: value == true),
                    ),
            ),
            if (sweepProblem != null)
              Semantics(
                key: _sweepAnchors.putIfAbsent(id, GlobalKey.new),
                liveRegion: hold.sweepToNext,
                child: Text(
                  _sweepProblemCopy(sweepProblem),
                  style: hold.sweepToNext
                      ? TextStyle(color: Theme.of(context).colorScheme.error)
                      : null,
                ),
              ),
            if (sweepProblem != null && hold.sweepToNext)
              OutlinedButton(
                key: ValueKey('hold-regular-$id'),
                onPressed: _busy ? null : () => _useRegularTransitions([index]),
                child: Text(
                  _s('useRegularTransition', 'Use regular transition'),
                ),
              ),
            _countCue(index, row),
            _duration(
              field: 'hold-duration-$id',
              label: _s('holdSeconds', 'Hold duration in seconds'),
              frames: hold.durationFrames,
              changed: (frames) =>
                  row.hold = _hold(row.hold, duration: frames!),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _recordCount(_HoldRow row, JourneyCountPrompt cue) async {
    if (_busy || widget.onRecordCount == null) return;
    final position = EditorReturnPosition.capture(_scroll, _holdAnchors[row.id]);
    final generation = _generation;
    setState(() => _busy = true);
    try {
      // An untouched pre-fix instruction is not speech. Convert only when
      // the listener explicitly chooses to record, never on opening a recipe.
      final words = isLegacyCountInstruction(cue.wording, cue.from, cue.to)
          ? cue.edit(wording: widget.countPromptText?.call(cue.from, cue.to) ??
              journeyCountWords('en', cue.from, cue.to))
          : cue;
      final result = await widget.onRecordCount!(words);
      if (!mounted || generation != _generation || result == null) return;
      if (!isOrdinaryNarration(result.audio, acceptedTakeKeys: {
        ..._scriptedKeys, ...?result.shared?.accepted.values,
      }) || result.library[result.audio.key]?.role != MediaRole.narration) {
        throw const FormatException('Invalid count narration.');
      }
      _change(() {
        _library = result.library;
        _shared = result.shared;
        row.hold = _hold(row.hold, count: words.edit(audioKey: result.audio.key));
        if (words.wording != cue.wording) _countWordReset[row.id] = (_countWordReset[row.id] ?? 0) + 1;
      });
    } catch (_) {
      if (mounted) setState(() => _error = _s('preparationFailed',
          'Could not prepare this component. Select or record local narration.'));
    } finally {
      if (mounted) setState(() => _busy = false);
      position.restore(() => mounted);
    }
  }

  Widget _countCue(int index, _HoldRow row) {
    final hold = row.hold;
    final cue = hold.countPrompt;
    final next = index + 1 < _holds.length ? _holds[index + 1].hold.level : null;
    final eligible = hold.level != 20 && next != null && next > hold.level;
    if (!eligible && cue == null) return const SizedBox.shrink();
    final matches = cue?.matches(hold.level, next) ?? false;
    final selected = cue == null ? null : _library[cue.audioKey];
    final source = 'hold-count-audio-${row.id}';
    final available = selected != null && _ordinaryNarration(selected);
    final speech = available ? timelineFramesForSeconds(selected.seconds) : null;
    void edit(JourneyCountPrompt changed) => _change(() =>
        row.hold = _hold(row.hold, count: changed));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          key: ValueKey('hold-count-${row.id}'),
          title: Text(_s('countTitle', 'Count-up narration before the transition')),
          subtitle: Text(_s('countHelp', 'Optional personal narration and quiet counting time add to this hold. The bed continues; the transition follows the counting time.')),
          value: cue != null,
          onChanged: _busy && _activeAudioPicker != source ? null : (enabled) {
            if (enabled != true) {
              _change(() => row.hold = _hold(row.hold, clearCount: true));
            } else if (eligible) {
              edit(JourneyCountPrompt(
                from: hold.level, to: next,
                wording: widget.countPromptText?.call(hold.level, next) ??
                    journeyCountWords('en', hold.level, next),
                // A short editable wait is a deliberate starter, not part of speech.
                waitFrames: 15 * timelineRate,
              ));
            }
          },
        ),
        if (cue != null) ...[
          if (!matches)
            Text(_s('countPairChanged', 'This count prompt no longer matches the transition. Turn it off and set it up again.')),
          if (hold.intervalCue != null)
            Text(_s('countIntervalConflict', 'Turn off the interval reminder or the count prompt for this hold.')),
          KeyedSubtree(
            key: ValueKey((row.id, _countWordReset[row.id] ?? 0)),
            child: televisionTextFormField(
            key: ValueKey('hold-count-wording-${row.id}'),
            initialValue: cue.wording,
            maxLength: journeyCountWordingMaxLength,
            minLines: 1,
            maxLines: 4,
            enabled: !_busy,
            decoration: InputDecoration(labelText: _s('countWording', 'Reading prompt (editable; no generated audio)')),
            validator: (value) {
              try { cue.edit(wording: value ?? ''); return null; }
              on FormatException { return _s('nameRequired', 'Enter a name.'); }
            },
            onChanged: (value) {
              try { edit(cue.edit(wording: value)); }
              on FormatException { _change(() {}); }
            },
            ),
          ),
          if (widget.onRecordCount != null)
            OutlinedButton(
              key: ValueKey('hold-count-record-${row.id}'),
              onPressed: _busy || !matches ? null : () => _recordCount(row, cue),
              child: Text(_s('recordLocal', 'Record local narration')),
            ),
          AudioSourceChooser<String>(
            key: ValueKey(source),
            label: _s('localNarration', 'Select or replace local narration'),
            selection: cue.audioKey == null ? null : AudioSourceChoice(
              cue.audioKey!, available ? selected.title :
                  _legacyLabel(selected?.title ?? _s('missingNarration', 'Selected narration is missing')),
              AudioSourceKind.library,
            ),
            libraryChoices: [
              for (final audio in _library.values)
                if (_ordinaryNarration(audio)) AudioSourceChoice(audio.key, audio.title, AudioSourceKind.library,localAudio:audio),
            ],
            chooseFile: widget.onPickAudio == null ? null : () async {
              final audio = await _pickManaged(MediaRole.narration, source);
              return audio == null ? null : AudioSourceChoice(audio.key, audio.title, AudioSourceKind.file,localAudio:audio);
            },
            enabled: matches && (!_busy || _activeAudioPicker == source),
            allowNone: true,
            onChanged: (choice) => edit(cue.edit(audioKey: choice?.value, clearAudio: choice == null)),
          ),
          _duration(
            field: 'hold-count-wait-${row.id}',
            label: _s('countWait', 'Quiet counting time (seconds)'),
            frames: cue.waitFrames,
            min: 0,
            changed: (frames) => row.hold = _hold(row.hold, count: cue.edit(waitFrames: frames!)),
          ),
          if (speech != null)
            Text('${_s('countAdded', 'Added time')}: ${_seconds(speech + cue.waitFrames)} ${_s('secondsUnit', 's')}'),
        ],
      ],
    );
  }

  Widget _settings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _duration(
        field: 'journey-limit',
        label: _s('limit', 'Overall limit in seconds (zero uses full journey)'),
        frames: _limit,
        min: 0,
        changed: (frames) => _limit = frames!,
      ),
      _duration(
        field: 'journey-fade',
        label: _s('fade', 'Bed transition seconds (blank uses Auto)'),
        frames: _fade,
        optional: true,
        min: timelineBedTransitionMinFrames,
        max: timelineBedTransitionMaxFrames,
        changed: (frames) => _fade = frames,
      ),
      _duration(
        field: 'journey-end-fade',
        label:
            '${_s('endFade', 'End-of-timeline fade')} (${_s('secondsUnit', 's')})',
        frames: _endFade,
        optional: true,
        min: timelineRate,
        max: timelineEndFadeMaxFrames,
        changed: (frames) => _endFade = frames,
      ),
      Text(_s('endFadeHelp', 'Fades the full mix at the natural end.')),
      AudioSourceChooser<Object>(
        key: const ValueKey('journey-background'),
        label: _s('background', 'Background ambience'),
        selection: _backgroundAudioKey != null
            ? AudioSourceChoice(
                _backgroundAudioKey!,
                _library[_backgroundAudioKey]?.title ??
                    _s('unavailableBed', 'Selected bed is unavailable'),
                AudioSourceKind.library,
              )
            : _background == null
            ? null
            : AudioSourceChoice(
                _background!,
                _s('background.${_background!.name}', _background!.name),
                AudioSourceKind.preset,
              ),
        libraryChoices: [
          for (final audio in _library.values)
            if (_genericBed(audio))
              AudioSourceChoice(
                audio.key,
                audio.title,
                AudioSourceKind.library,localAudio:audio,
              ),
        ],
        auditionSettings: widget.bedAudition,
        canAudition: (choice) => widget.resolveBedAudition != null &&
            switch (_library[choice.value]) {
              final audio? => _genericBed(audio) && widget.canAuditionBed?.call(audio) != false,
              _ => false,
            },
        resolveAudition: (choice) => widget.resolveBedAudition!(
            choice.value as String, JourneyBedOrigin.local, signalOnly: false),
        presetChoices: [
          for (final preset in TimelineBackground.values)
            AudioSourceChoice(
              preset,
              _s('background.${preset.name}', preset.name),
              AudioSourceKind.preset,
            ),
        ],
        chooseSources:widget.onPickSourceAudio==null?null:(_)async{final audio=await _pickManaged(MediaRole.ambience,'journey-background',fromSources:true);return audio==null?null:AudioSourceChoice<Object>(audio.key,audio.title,AudioSourceKind.library,localAudio:audio);},
        chooseFile: widget.onPickAudio == null
            ? null
            : () async {
                final audio = await _pickManaged(
                  MediaRole.ambience,
                  'journey-background',
                );
                return audio == null
                    ? null
                    : AudioSourceChoice(
                        audio.key,
                        audio.title,
                        AudioSourceKind.file,localAudio:audio,
                      );
              },
        allowNone: true,
        enabled: !_busy || _activeAudioPicker == 'journey-background',
        onChanged: (choice) => _change(() {
          final value = choice?.value;
          _background = value is TimelineBackground ? value : null;
          _backgroundAudioKey = value is String ? value : null;
        }),
      ),
      Text(
        _s(
          'globalBackgroundHelp',
          'Plays underneath the entire timeline, including timed blocks with no audio.',
        ),
      ),
      _select(
        id: 'journey-cue',
        label: _s('transitionCue', 'Transition onset cue'),
        choices: {
          'none': _s('none', 'None'),
          for (final value in TimelineTransitionCue.values)
            value.name: _s('cue.${value.name}', value.name),
        },
        value: _cue?.name ?? 'none',
        selected: (value) => _change(
          () => _cue = value == null || value == 'none'
              ? null
              : TimelineTransitionCue.values.byName(value),
        ),
      ),
      if (_cue != null)
        Text(
          _s(
            'cueAllJoins',
            'The selected cue sounds at timeline block joins, including preparation.',
          ),
        ),
      _select(
        id: 'journey-ending',
        label: _s('ending', 'Ending'),
        choices: {
          TimelineEnding.unchanged: _s(
            'endingUnchanged',
            'No added waking signal',
          ),
          TimelineEnding.leaveAsleep: _s('leaveAsleep', 'Leave asleep'),
          TimelineEnding.wakingC1: _s('wakeC1', 'Wake with C1'),
        },
        value: _ending,
        selected: (ending) {
          if (ending == null) return;
          _change(() {
            _ending = ending;
            _waking = ending == TimelineEnding.wakingC1
                ? 30 * timelineRate
                : null;
          });
        },
      ),
      if (_ending == TimelineEnding.wakingC1)
        _duration(
          field: 'journey-waking',
          label: _s('wakingSeconds', 'Waking signal duration in seconds'),
          frames: _waking,
          min: timelineRate,
          changed: (frames) => _waking = frames,
        ),
    ],
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetLevels = <int>{
      ...widget.catalog.availableLevels,
      18,
      20,
      _target,
    }.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: Text(_s('title', 'Build a Focus journey'))),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.preparationOnly)
                  televisionTextFormField(
                    key: const ValueKey('journey-title'),
                    initialValue: _title,
                    decoration: InputDecoration(
                      labelText: _s('name', 'Journey name'),
                    ),
                    maxLength: 120,
                    validator: (raw) => raw == null || raw.trim().isEmpty
                        ? _s('nameRequired', 'Enter a journey name.')
                        : null,
                    onChanged: (value) => _change(() => _title = value),
                  ),
                Text(
                  _s('preparation', 'Preparation'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  _s(
                    'preparationHelp',
                    'Full guided preparation is the starting choice. Select actual narration or explicitly customize each component.',
                  ),
                ),
                if (!widget.preparationOnly)
                  Text(
                    _s(
                      'preparationBedHelp',
                      'Optional: a pinned Focus bed sets its verified level. A user-owned bed has no verified Focus level. The bed loops beneath narration.',
                    ),
                  ),
                if (widget.onPickAudio != null)
                  Text(
                    _s(
                      'preparationFileHelp',
                      'Selected audio files are copied into the Library so saved sessions can reopen and export.',
                    ),
                  ),
                for (final step in _prep.steps) _preparation(step),
                if (!widget.preparationOnly) ...[
                  Text(
                    _s('progression', 'Unguided Focus progression'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  _select(
                    id: 'journey-target',
                    label: _s('target', 'Target Focus level'),
                    choices: {
                      for (final level in targetLevels) level: _focus(level),
                    },
                    value: _target,
                    selected: (value) {
                      if (value != null) _change(() => _target = value);
                    },
                  ),
                  OutlinedButton(
                    onPressed: () => _change(() {
                      final starter = FocusJourneyDraft.starter(
                        title: 'Starter',
                        target: _target,
                        catalog: widget.catalog,
                      );
                      _holds = [
                        for (final hold in starter.holds)
                          _HoldRow(_nextId++, hold),
                      ];
                      if (_target == 20) {
                        _ending = TimelineEnding.leaveAsleep;
                        _waking = null;
                      }
                    }),
                    child: Text(
                      _s('useProgression', 'Use suggested progression'),
                    ),
                  ),
                  for (final (i, row) in _holds.indexed) _holdCard(i, row),
                  OutlinedButton(
                    onPressed:
                        _holds.length >= timelineMaxBlocks - _prep.steps.length
                        ? null
                        : () => _change(
                            () => _holds.add(
                              _HoldRow(
                                _nextId++,
                                FocusJourneyHold(
                                  level: _target,
                                  durationFrames: 5 * 60 * timelineRate,
                                  bed: widget.catalog.preferred(_target),
                                ),
                              ),
                            ),
                          ),
                    child: Text(_s('addHold', 'Add hold')),
                  ),
                  televisionTextField(
                    key: const ValueKey('custom-hold-level'),
                    decoration: InputDecoration(
                      labelText: _s(
                        'customLevel',
                        'User-defined hold level (1–99)',
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (value) => _change(() {
                      final level = int.tryParse(value.trim());
                      _customLevel = level != null && level >= 1 && level <= 99
                          ? level
                          : null;
                    }),
                  ),
                  OutlinedButton(
                    onPressed:
                        _customLevel == null ||
                            _holds.length >=
                                timelineMaxBlocks - _prep.steps.length
                        ? null
                        : () => _change(
                            () => _holds.add(
                              _HoldRow(
                                _nextId++,
                                FocusJourneyHold(
                                  level: _customLevel!,
                                  durationFrames: 5 * 60 * timelineRate,
                                  bed: widget.catalog.preferred(_customLevel!),
                                ),
                              ),
                            ),
                          ),
                    child: Text(_s('addCustomHold', 'Add user-defined hold')),
                  ),
                  _settings(),
                ],
                if (!widget.preparationOnly && widget.onSaveDraft != null)
                  OutlinedButton(
                    onPressed: _busy ? null : () => _submit(review: false),
                    child: Text(_s('saveDraft', 'Save editable draft')),
                  ),
                if (!widget.preparationOnly && _incompatibleSweeps.isNotEmpty)
                  OutlinedButton(
                    key: const ValueKey('journey-regular-invalid'),
                    onPressed: _busy
                        ? null
                        : () => _useRegularTransitions(_incompatibleSweeps),
                    child: Text(
                      _s(
                        'useRegularTransitions',
                        'Use regular transitions for incompatible sweeps',
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _busy ? null : () => _submit(review: true),
                  child: Text(_s('review', 'Review journey')),
                ),
                if (_busy) const LinearProgressIndicator(),
                if(_verifyingReview) Semantics(liveRegion:true,child:Text(ocfStrings(context).audioImportVerifying)),
                if (_error case final error?)
                  Semantics(liveRegion: true, child: Text(error)),
                if (_prepReview case final ready?) ...[
                  Text(_s('reviewReady', 'Reviewed preparation is ready.')),
                  for (final block in ready)
                    Text(
                      '${block.title}: ${_seconds(block.fixedFrames)} ${_s('secondsUnit', 's')}',
                    ),
                  if (widget.onContinuePreparation != null)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => widget.onContinuePreparation!(_prep),
                      child: Text(_s('continue', 'Use reviewed preparation')),
                    ),
                ],
                if (_review case final review?) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _s('reviewReady', 'Reviewed timeline is ready.'),
                    ),
                  ),
                  for (final (index, row) in review.intervals.indexed) ...[
                    Text(
                      '${row.title}: ${_seconds(row.startFrame)} – ${_seconds(row.endFrame)} ${_s('secondsUnit', 's')}',
                    ),
                    if (row.preparation &&
                        review.timeline.blocks[index].bedKey != null)
                      Text(
                        '${_s('preparationBed', 'Preparation sound bed')}: '
                        '${_library[review.timeline.blocks[index].bedKey]?.title ?? _s('unavailableBed', 'Selected bed is unavailable')}'
                        '${review.timeline.blocks[index].focusLevel == null ? '' : ' · ${_focus(review.timeline.blocks[index].focusLevel!)}'}',
                      ),
                  ],
                  for (final count in review.countIntervals)
                    Text(
                      '${_s('countTitle', 'Count-up narration before the transition')} ${count.from} → ${count.to}: '
                      '${count.wording} · ${_seconds(count.startFrame)} – ${_seconds(count.speechEndFrame)} ${_s('secondsUnit', 's')}. '
                      '${_s('countWait', 'Quiet counting time (seconds)')}: ${_seconds(count.speechEndFrame)} – ${_seconds(count.waitEndFrame)} ${_s('secondsUnit', 's')}',
                    ),
                  if (_backgroundAudioKey != null)
                    Text(
                      '${_s('background', 'Background ambience')}: '
                      '${_library[_backgroundAudioKey]?.title ?? _s('unavailableBed', 'Selected bed is unavailable')}',
                    ),
                  Text(
                    '${_s('total', 'Playable duration')}: ${_seconds(review.stopFrame)} ${_s('secondsUnit', 's')}',
                  ),
                  if (widget.onContinue != null)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => widget.onContinue!(review),
                      child: Text(
                        _s('continue', 'Continue with reviewed timeline'),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
