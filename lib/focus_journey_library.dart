// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'bed_audition.dart';
import 'focus_journey.dart';
import 'journey_narration.dart';
import 'focus_journey_files.dart';
import 'focus_journey_setup.dart';
import 'focus_journey_shared_preparation.dart';
import 'focus_journey_store.dart';
import 'l10n/focus_journey_copy.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'audio_sources/private_picker.dart';
import 'official_focus_beds.dart';
import 'personal_draft_catalog.dart';
import 'personal_plan.dart';
import 'personal_takes.dart';
import 'recording.dart';
import 'shared_voice_setup.dart';
import 'template_preparation.dart';
import 'timeline.dart';

/// Review validates only the explicitly selected managed files, not unrelated
/// recordings. Exact hashes, lengths as measured by the native decoder, and
/// the catalog hash binding must remain valid immediately before review.
Future<void> verifyFocusJourneySources(
  ManagedLibrary library,
  FocusJourneyCompilation reviewed,
) async {
  final rows = await library.list();
  final wanted = reviewed.timeline.sources;
  final frozen = {
    for (final item in reviewed.playbackRecipe().media) item.key: item,
  };
  String normalize(String path) =>
      Platform.isWindows ? path.toLowerCase() : path;
  final canonicalRoot = normalize(await library.root.resolveSymbolicLinks());
  for (final key in wanted) {
    final candidates = rows.where((item) => item.key == key).toList();
    if (candidates.length != 1) {
      throw const FormatException('An audio source is missing or ambiguous.');
    }
    final audio = candidates.single;
    final file = File(library.pathOf(audio));
    final expected = frozen[key];
    if (expected == null ||
        expected.role != audio.role ||
        (expected.seconds - audio.seconds).abs() > .005) {
      throw const FormatException('An audio source metadata has changed.');
    }
    final pinned = reviewed.catalogBeds[key];
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        !normalize(await file.resolveSymbolicLinks())
            .startsWith('$canonicalRoot${Platform.pathSeparator}') ||
        (pinned != null && await file.length() != pinned.bytes)) {
      throw const FormatException('An audio source has changed.');
    }
    final verified = await _verifyJourneyAudioInBackground(file.path);
    if (verified.hash != audio.sha256) {
      throw const FormatException('An audio source has changed.');
    }
    final measured = verified.duration;
    if (!measured.isFinite || (measured - audio.seconds).abs() > .005 ||
        reviewed.countIntervals.any((count) => count.audioKey == key &&
            timelineFramesForSeconds(measured) != count.speechEndFrame - count.startFrame)) {
      throw const FormatException('An audio source duration has changed.');
    }
  }
  final durations = reviewed.timeline.resolveDurations({
    for (final row in rows) row.key: row,
  });
  if (durations.length != reviewed.durations.length ||
      !durations.indexed.every((row) => row.$2 == reviewed.durations[row.$1])) {
    throw const FormatException('An audio source duration has changed.');
  }
}

// A normalized hour can exceed a GiB. Keep the same digest and duration
// admission checks, but never perform the checksum on Flutter's UI isolate.
Future<({String hash,double duration})> _verifyJourneyAudioInBackground(String path) =>
    Isolate.run(() async => (hash:(await sha256.bind(File(path).openRead()).first).toString(),
      duration:NativeEngine.fileDuration(path)));

class FocusJourneyLibraryPage extends StatefulWidget {
  const FocusJourneyLibraryPage({
    super.key,
    required this.library,
    required this.engine,
    required this.locale,
    this.draftLoader,
    this.files,
    this.loadBeds,
    this.loadTiming,
    this.verifyReview,
    this.bedAudition,
  });

  final ManagedLibrary library;
  final NativeEngine engine;
  final String locale;
  final PersonalDraftLoader? draftLoader;
  final FocusJourneyFiles? files;
  final Future<List<OfficialFocusBed>> Function()? loadBeds;
  final Future<String> Function()? loadTiming;
  final Future<void> Function(FocusJourneyCompilation)? verifyReview;
  final BedAuditionSettings? bedAudition;

  @override
  State<FocusJourneyLibraryPage> createState() =>
      _FocusJourneyLibraryPageState();
}

typedef _Sources = ({
  Map<String, LocalAudio> library,
  Map<TakePrompt, AcceptedTake> accepted,
  SharedPreparationBindings? shared,
});

class _FocusJourneyLibraryPageState extends State<FocusJourneyLibraryPage> {
  late final _store = FocusJourneyStore(widget.library.root);
  late final _files = widget.files ?? NativeFocusJourneyFiles(widget.library);
  late final _takes = PersonalTakeIndex(widget.library.root);
  FocusJourneyBedCatalog? _catalog;
  FocusJourneySharedPreparation? _neutral;
  List<SavedFocusJourney> _records = [];
  bool _busy = true;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load(initial: true);
  }

  Future<_Sources> _sources() async {
    final library = <String, LocalAudio>{};
    final rows = await widget.library.list();
    final repeated = <String>{};
    for (final audio in rows) {
      if (library.containsKey(audio.key)) repeated.add(audio.key);
      library[audio.key] = audio;
    }
    // The caller may re-add/select a standalone file, but cannot accidentally
    // bind an ambiguous imported duplicate by iteration order.
    for (final key in repeated) {
      library.remove(key);
    }
    final accepted = await _takes.entries();
    return (
      library: library,
      accepted: accepted,
      shared: _neutral?.bindings(accepted, library),
    );
  }

  Future<void> _load({bool initial = false}) async {
    if (mounted) setState(() => _busy = true);
    try {
      if (initial) {
        _catalog = FocusJourneyBedCatalog(
          await (widget.loadBeds ?? loadTimelineFocusBeds)(),
        );
        try {
          final text =
              await (widget.loadTiming ??
                  () => rootBundle.loadString('assets/personal/en-US.json'))();
          final active = await loadPersonalRecordingCatalog(
            PersonalFunctionCatalog.decode(text),
            locale: widget.locale,
            loader: widget.draftLoader,
          );
          _neutral = FocusJourneySharedPreparation(
            timingSource: text,
            active: active,
            locale: widget.locale,
          );
        } catch (_) {
          // The custom route remains available, but no source is admitted in
          // this language. The setup explicitly offers local narration.
          _neutral = null;
        }
      }
      _records = await _store.list();
    } catch (_) {
      if (mounted) _status = ocfStrings(context).fjInvalidRecipe;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _operate(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    final copy = ocfStrings(context);
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
      if (mounted) _records = await _store.list();
    } catch (_) {
      if (mounted) _status = copy.fjInvalidRecipe;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<JourneyPreparationUpdate?> _prepareShared(
    BuildContext pageContext,
    PreparationStep wanted,
  ) async {
    final neutral = _neutral;
    final prompts = neutral?.prompts(wanted.selection);
    if (neutral == null || prompts == null) return null;
    final copy = ocfStrings(pageContext);
    var sources = await _sources();
    if (!mounted || !pageContext.mounted) return null;
    // Reuse the existing guided voice recorder and acceptance index; only the
    // precise ordered locale-matched neutral prompt set is presented here.
    await Navigator.of(pageContext).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/focus-journey/shared'),
        builder: (_) => SharedVoiceSetupPage(
          load: () async {
            sources = await _sources();
            return (
              prompts: prompts,
              ready: {
                for (final prompt in prompts)
                  if (sources
                          .library[sources.accepted[prompt.identity()]?.audio]
                          ?.role ==
                      MediaRole.narration)
                    prompt.identity(),
              },
            );
          },
          record: (context, prompt) async {
            final title = sharedVoiceDisplayLabel(
              context,
              prompt,
              prompts.indexOf(prompt) + 1,
            );
            await Navigator.of(context).push<LocalAudio>(
              MaterialPageRoute(
                builder: (_) => RecordingPage(
                  library: widget.library,
                  engine: widget.engine,
                  guidedDisplayName: title,
                  guided: (
                    name: title,
                    wording: prompt.text,
                    prompt: prompt.identity(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    sources = await _sources();
    if (!mounted || !pageContext.mounted) return null;
    final ready = neutral.readyStep(
      wanted.selection,
      sources.accepted,
      sources.library,
    );
    if (ready == null) {
      ScaffoldMessenger.of(
        pageContext,
      ).showSnackBar(SnackBar(content: Text(copy.fjSharedChoiceUnavailable)));
      return null;
    }
    return (step: ready, library: sources.library, shared: sources.shared);
  }

  Future<JourneyPreparationUpdate?> _recordLocal(
    BuildContext pageContext,
    PreparationStep wanted,
  ) async {
    final recording = await localPreparationReading(pageContext, wanted);
    if (!mounted || !pageContext.mounted) return null;
    final item = await Navigator.of(pageContext).push<LocalAudio>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/focus-journey/record'),
        builder: (_) => RecordingPage(
          library: widget.library, engine: widget.engine,
          localNarrationOnly: true,
          guidedDisplayName: recording.name,
          readingNotes: recording.notes,
          readingPrompt: recording.wording,
          readingLocale: recording.locale,
        ),
      ),
    );
    if (item == null || !mounted) return null;
    if (item.role != MediaRole.narration) {
      throw const FormatException(
        'Choose local narration for the preparation.',
      );
    }
    final sources = await _sources();
    return (
      step: PreparationStep(
        part: wanted.part,
        option: wanted.option,
        mode: PreparationMode.guided,
        durationFrames: wanted.durationFrames,
        clips: [PreparationClip(audioKey: item.key)],
      ),
      library: sources.library,
      shared: sources.shared,
    );
  }

  Future<void> _open(SavedFocusJourney? saved) => _operate(() async {
    final catalog = _catalog;
    if (catalog == null) return;
    final sources = await _sources();
    if (!mounted) return;
    final copy = ocfStrings(context);
    final words = FocusJourneyCopy(copy);
    final base =
        saved?.draft ??
        FocusJourneyDraft.starter(
          title: copy.fjNewJourney,
          target: 10,
          catalog: catalog,
          availableAudio: sources.library,
        );
    var preparation = base.preparation;
    if (saved == null && _neutral != null) {
      for (final step in preparation.steps) {
        final ready = _neutral!.readyStep(
          step.selection,
          sources.accepted,
          sources.library,
        );
        if (ready != null) preparation = preparation.withStep(ready);
      }
    }
    final draft =
        saved?.draft ??
        FocusJourneyDraft(
          title: base.title,
          preparation: preparation,
          preparationBeds: base.preparationBeds,
          holds: base.holds,
        );
    final reviewed = await Navigator.of(context).push<SessionTimeline>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/focus-journey/setup'),
        builder: (pageContext) => FocusJourneySetupPage(
          initial: draft,
          catalog: catalog,
          library: sources.library,
          bedAudition: widget.bedAudition,
          canAuditionBed: widget.library.isStandalone,
          resolveBedAudition: (key, origin, {required signalOnly}) {
            final pinned = origin == JourneyBedOrigin.catalog
                ? catalog.availableLevels.expand(catalog.choicesFor)
                    .where((bed) => bed.key == key).firstOrNull
                : null;
            if (origin == JourneyBedOrigin.catalog && pinned == null) {
              throw const FormatException('Unknown Focus bed.');
            }
            return verifyStandaloneBedForAudition(widget.library, key,
                pinned: pinned, signalOnly: signalOnly);
          },
          shared: sources.shared,
          acceptedTakeKeys: sources.accepted.values
              .map((take) => take.audio)
              .toSet(),
          copy: words.label,
          validationCopy: words.validation,
          supportsShared: (selection) => _neutral?.supports(selection) ?? false,
          onResolveShared: (step) => _prepareShared(pageContext, step),
          onRecordLocal: (step) => _recordLocal(pageContext, step),
          countPromptText: words.countPrompt,
          onRecordCount: (cue) async {
            final item = await Navigator.of(pageContext).push<LocalAudio>(
              MaterialPageRoute(
                settings: const RouteSettings(name: 'create/focus-journey/count-record'),
                builder: (_) => RecordingPage(
                  library: widget.library, engine: widget.engine,
                  readingPrompt: cue.wording,
                  localNarrationOnly: true,
                  readingNotes: copy.fjRecordCountPacing,
                  guidedDisplayName: '${copy.fjFocus} ${cue.from} → ${cue.to}',
                ),
              ),
            );
            if (item == null || !mounted || !pageContext.mounted) return null;
            final current = await _sources();
            return (audio: item, library: current.library, shared: current.shared);
          },

          onPickSourceAudio:privateSourcePickerEnabled?(role)async{
            final audio=await pickManagedPrivateSource(pageContext,widget.library,{role},audition:widget.bedAudition);if(audio==null||!mounted||!pageContext.mounted)return null;final current=await _sources();return (audio:audio,library:current.library,shared:current.shared);
          }:null,
          onPickAudio: (role) async {
            final audio = await widget.library.pickAndImport(role);
            if (audio == null || !mounted || !pageContext.mounted) return null;
            final current = await _sources();
            return (
              audio: audio,
              library: current.library,
              shared: current.shared,
            );
          },
          verifyReview:
              widget.verifyReview ??
              (compiled) => verifyFocusJourneySources(widget.library, compiled),
          onSaveDraft: (edited) async {
            await _store.save(edited, previous: saved);
            if (mounted) _status = copy.fjSaved;
            if (pageContext.mounted) Navigator.of(pageContext).pop();
          },
          onContinue: (compiled) =>
              Navigator.of(pageContext).pop(compiled.timeline),
        ),
      ),
    );
    if (reviewed != null && mounted) Navigator.of(context).pop(reviewed);
  });

  Future<void> _import() => _operate(() async {
    final copy = ocfStrings(context);
    final words = FocusJourneyCopy(copy);
    final draft = await _files.pick(copy.fjFileType);
    if (!mounted) return;
    if (draft == null) {
      _status = copy.fjCancelled;
      return;
    }
    final sources = await _sources();
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(draft.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(copy.fjImportReview),
              Text(copy.fjLocalReferencesOnly),
              Text(
                '${copy.fjBackground}: ${draft.backgroundAudioKey != null
                    ? sources.library[draft.backgroundAudioKey]?.title ?? copy.fjUnavailableBed
                    : draft.background == null
                    ? copy.fjNone
                    : words.label('background.${draft.background!.name}', '')}',
              ),
              if (draft.endFadeFrames case final fade?)
                Text(
                  '${copy.timelineEndFadeLabel}: ${(fade / timelineRate).toStringAsFixed(1)} ${copy.fjSecondsUnit}',
                ),
              const SizedBox(height: 8),
              for (final step in draft.preparation.steps) ...[
                Text(
                  '${words.label('part.${step.part.id}', '')}: ${words.label('option.${step.option.name}', '')}'
                  ' · ${step.mode == PreparationMode.guided
                      ? copy.fjGuided
                      : step.mode == PreparationMode.silent
                      ? copy.fjSilent
                      : copy.fjOptionOff}',
                ),
                if (draft.preparationBeds[step.part] case final bed?)
                  Text(
                    '${copy.fjPreparationBed}: '
                    '${sources.library[bed.bed.audioKey]?.title ?? copy.fjUnavailableBed}'
                    '${bed.level == null ? '' : ' · ${copy.fjFocus} ${bed.level}'}',
                  ),
              ],
              for (final hold in draft.holds) ...[
                Text(
                  '${copy.fjFocus} ${hold.level} · ${(hold.durationFrames / timelineRate).toStringAsFixed(1)} ${copy.fjSecondsUnit}',
                ),
                if (hold.countPrompt case final cue?)
                  Text('${copy.fjCountTitle} ${cue.from} → ${cue.to}: ${cue.wording} · '
                      '${sources.library[cue.audioKey]?.title ?? copy.fjMissingNarration} · '
                      '${copy.fjCountWait}: ${(cue.waitFrames / timelineRate).toStringAsFixed(1)} ${copy.fjSecondsUnit}'),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(copy.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(copy.fjSaveImported),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (accepted != true) {
      _status = copy.fjCancelled;
      return;
    }
    await _store.save(draft);
    _status = copy.fjSaved;
  });

  Future<void> _export(SavedFocusJourney saved) => _operate(() async {
    final copy = ocfStrings(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(copy.fjExportJourney),
        content: Text(copy.fjLocalReferencesOnly),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(copy.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(copy.fjExportJourney),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirm != true) {
      _status = copy.fjCancelled;
      return;
    }
    _status = await _files.export(saved.draft, copy.fjFileType)
        ? copy.fjExported
        : copy.fjCancelled;
  });

  Future<void> _remove(SavedFocusJourney saved) => _operate(() async {
    final copy = ocfStrings(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(copy.fjRemoveJourney),
        content: Text(copy.fjConfirmRemove),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(copy.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(copy.fjRemoveJourney),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _store.remove(saved);
  });

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(copy.fjJourneysTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FilledButton(
              onPressed: _busy || _catalog == null ? null : () => _open(null),
              child: Text(copy.fjNewJourney),
            ),
            OutlinedButton(
              onPressed: _busy ? null : _import,
              child: Text(copy.fjImportJourney),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status)),
            if (!_busy && _records.isEmpty) Text(copy.fjEmptyJourneys),
            for (final record in _records)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      title: Text(record.draft.title),
                      subtitle: Text(
                        record.draft.holds
                            .map((hold) => '${copy.fjFocus} ${hold.level}')
                            .join(' → '),
                      ),
                      onTap: _busy || _catalog == null
                          ? null
                          : () => _open(record),
                    ),
                    Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        TextButton(
                          onPressed: _busy ? null : () => _export(record),
                          child: Text(copy.fjExportJourney),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _remove(record),
                          child: Text(copy.fjRemoveJourney),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
