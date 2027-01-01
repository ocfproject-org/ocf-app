// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'custom_function_recipe.dart';
import 'custom_function_starter.dart';
import 'custom_function_store.dart';
import 'engine.dart';
import 'focus_journey_shared_preparation.dart';
import 'audio_source_roles.dart';
import 'media.dart';
import 'personal_assembly.dart';
import 'personal_takes.dart';
import 'portable_store_access.dart';
import 'recording.dart';
import 'timeline.dart';
import 'template_preparation.dart';

// Top-level boundary captures only the path. A closure nested inside the
// assembly callback can inadvertently capture Flutter's unsendable context.
Future<double> _nativeDuration(String path) =>
    Isolate.run(() => NativeEngine.fileDuration(path));

enum CustomFunctionEnding {
  waking,
  wakingWithoutSleep,
  leaveAsleep;

  bool get playSleep => this != wakingWithoutSleep;
  bool get leavesAsleep => this == CustomFunctionEnding.leaveAsleep;
}

enum CustomTakeStatus { missing, invalidMedia, ready }

typedef CustomTakeReadiness = ({
  CustomFunctionRecordingPrompt prompt,
  CustomTakeStatus status,
  LocalAudio? audio,
});

/// The compiled ordinary timeline has no official provenance or learned ID.
/// The custom identity/revision remains explicit in this separate result;
/// the caller may persist the timeline as an ordinary editable session.
class CustomFunctionAssembly {
  const CustomFunctionAssembly._(this.recipe, this.timeline, this.media);

  final CustomFunctionRecipe recipe;
  final SessionTimeline timeline;
  final Map<String, LocalAudio> media;
}

/// Default canonical preparation recording/assembly lane. Later integration
/// supplies the independently tested adjustable preparation model; this
/// adapter does not invent or silently substitute preparation components.
class CustomFunctionPractice {
  CustomFunctionPractice({
    required this.library,
    required this.starter,
    required this.recipe,
    this.preparation,
    this.sharedPreparation,
  }) {
    starter.materialize(recipe);
  }

  final ManagedLibrary library;
  final CustomFunctionStarter starter;
  final CustomFunctionRecipe recipe;
  final PreparationPlan? preparation;
  final FocusJourneySharedPreparation? sharedPreparation;

  CustomFunctionPractice withPreparation(
    PreparationPlan plan,
    FocusJourneySharedPreparation? shared,
  ) => CustomFunctionPractice(
    library: library,
    starter: starter,
    recipe: recipe,
    preparation: plan,
    sharedPreparation: shared,
  );

  /// Exact local bytes, native decoded lengths and an independent locale
  /// timing/accepted index must still match when assembling.
  Future<({List<SessionSegment> blocks, Map<String, LocalAudio> media})?>
  verifyPreparation({String Function(PreparationPart)? label}) async {
    final selected = preparation;
    if (selected == null) return null;
    final media = <String, LocalAudio>{};
    for (final step in selected.steps) {
      for (final clip in step.clips) {
        if (media.containsKey(clip.audioKey)) continue;
        final record = await verifyTakeMedia(library.root, clip.audioKey);
        final path = library.pathOf(record);
        final measured = await _nativeDuration(path);
        if (!measured.isFinite || (measured - record.seconds).abs() > .005) {
          throw const FormatException('Custom preparation duration changed.');
        }
        media[record.key] = record.atPath(path);
      }
    }
    final accepted = await _index.entries();
    final shared = sharedPreparation?.bindings(accepted, media);
    final blocks = selected.compile(
      media,
      shared: shared,
      requiredGuided: const {PreparationPart.focusTen},
      label: label,
    );
    return (blocks: blocks, media: Map<String, LocalAudio>.unmodifiable(media));
  }

  CustomFunctionRecipeStore get _store =>
      CustomFunctionRecipeStore(library.root);
  PersonalTakeIndex get _index => PersonalTakeIndex(library.root);

  Future<CustomFunctionImportReview> reviewSave() =>
      _store.review(recipe.encode(), localTemplate: starter.ref);

  /// Caller must show the review and explicitly confirm another revision.
  Future<void> saveRecipe({bool allowAnotherRevision = false}) =>
      _store.save(recipe, allowAnotherRevision: allowAnotherRevision);

  Future<void> requireSaved() async {
    final persisted = await _store.reopen(recipe.id, recipe.revision);
    if (persisted.encode() != recipe.encode()) {
      throw const FormatException(
        'The exact custom function must be saved first.',
      );
    }
  }

  Map<String, CustomFunctionRecordingPrompt> prompts(
    CustomFunctionEnding ending,
  ) => starter.recordingPrompts(
    recipe,
    playSleep: ending.playSleep,
    leaveAsleep: ending.leavesAsleep,
    customPreparation: preparation != null,
  );

  /// Readiness is derived from the exact prompt identity and independently
  /// verified canonical accepted recording bytes. Index claims, stale wording,
  /// wrong locale/role and invalid hash never count as ready.
  Future<Map<String, CustomTakeReadiness>> readiness(
    CustomFunctionEnding ending,
  ) => PortableStoreAccess.read(library.root, () => _readiness(ending));

  Future<Map<String, CustomTakeReadiness>> _readiness(
    CustomFunctionEnding ending,
  ) async {
    final expected = prompts(ending);
    final accepted = await _index.entries();
    final checked = <String, LocalAudio?>{};
    final result = <String, CustomTakeReadiness>{};
    for (final entry in expected.entries) {
      final prompt = entry.value;
      final row = accepted[prompt.identity];
      if (row == null) {
        result[entry.key] = (
          prompt: prompt,
          status: CustomTakeStatus.missing,
          audio: null,
        );
        continue;
      }
      if (!checked.containsKey(row.audio)) {
        try {
          final media = await verifyTakeMedia(library.root, row.audio);
          checked[row.audio] = media.atPath(library.pathOf(media));
        } on FormatException {
          checked[row.audio] = null;
        } on FileSystemException {
          checked[row.audio] = null;
        } on ArgumentError {
          checked[row.audio] = null;
        }
      }
      final audio = checked[row.audio];
      result[entry.key] = (
        prompt: prompt,
        status: audio == null
            ? CustomTakeStatus.invalidMedia
            : CustomTakeStatus.ready,
        audio: audio,
      );
    }
    return Map.unmodifiable(result);
  }

  /// Create the real existing guided recorder route for one exact prompt.
  /// No automatic recording, save, playback or acceptance is triggered.
  /// A caller can only open a prompt that belongs to the saved recipe and
  /// selected ending, not an arbitrary imported recording identity.
  Future<LocalAudio?> openRecorder(
    BuildContext context, {
    required NativeEngine engine,
    required CustomFunctionEnding ending,
    required String resource,
    required String displayLabel,
  }) async {
    await requireSaved();
    final prompt = prompts(ending)[resource];
    if (prompt == null || displayLabel.trim().isEmpty) {
      throw const FormatException('Choose an exact custom function prompt.');
    }
    if (!context.mounted) return null;
    final name = prompt.slot == null
        ? displayLabel
        : '${recipe.title}: $displayLabel';
    return Navigator.of(context).push<LocalAudio>(
      MaterialPageRoute(
        builder: (_) => RecordingPage(
          library: library,
          engine: engine,
          guidedDisplayName: name,
          guided: (
            name: name,
            wording: prompt.wording,
            prompt: prompt.identity,
          ),
        ),
      ),
    );
  }

  Future<List<LocalAudio>> availableBeds() =>
      PortableStoreAccess.read(library.root, () async {
        // Refuse discovery through a symlinked library container before
        // inspecting managed records (individual selected files reverified).
        for (final name in ['media', 'session-packs']) {
          final kind = await FileSystemEntity.type(
            '${library.root.path}/$name',
            followLinks: false,
          );
          if (kind != FileSystemEntityType.directory &&
              kind != FileSystemEntityType.notFound) {
            throw const FormatException(
              'The local sound bed library did not verify.',
            );
          }
        }
        final acceptedKeys = (await PersonalTakeIndex(
          library.root,
        ).entries()).values.map((take) => take.audio).toSet();
        return [...RealtimeFocusAudio.available.values, ...await library.inspect()]
            .where((item) => isGenericBed(item, acceptedTakeKeys: acceptedKeys))
            .toList(growable: false);
      });

  static bool _bedRole(LocalAudio item) => isGenericBed(item);

  Future<LocalAudio> _verifyBed(LocalAudio item) async {
    if (item is RealtimeFocusAudio && RealtimeFocusAudio.available.containsKey(item.key)) return item;
    if (!_bedRole(item) ||
        timelineFramesForSeconds(item.seconds) <= 0 ||
        !RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$').hasMatch(item.key)) {
      throw const FormatException('Choose usable local sound beds.');
    }
    final file = File(library.pathOf(item));
    // Inspect supplies the managed path; reject unexpected symlink ancestors
    // instead of following a path declared by untrusted recipe metadata.
    final root = Directory(
      library.root.absolute.uri.normalizePath().toFilePath(),
    );
    var folder = File(file.absolute.uri.normalizePath().toFilePath()).parent;
    String normalizedCase(String path) =>
        (Platform.isWindows ? path.toLowerCase() : path).replaceFirst(
          RegExp(r'[/\\]+$'),
          '',
        );
    final base = normalizedCase(await root.resolveSymbolicLinks());
    final resolvedFolder = normalizedCase(await folder.resolveSymbolicLinks());
    final pathPrefix = base.endsWith(Platform.pathSeparator)
        ? base
        : base + Platform.pathSeparator;
    if (!resolvedFolder.startsWith(pathPrefix)) {
      throw const FormatException('The selected local bed did not verify.');
    }
    while (normalizedCase(folder.path) != normalizedCase(root.path)) {
      if (await FileSystemEntity.type(folder.path, followLinks: false) !=
              FileSystemEntityType.directory ||
          folder.parent.path == folder.path) {
        throw const FormatException('The selected local bed did not verify.');
      }
      folder = folder.parent;
    }
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() <= 0 ||
        await file.length() > ManagedLibrary.maxBytes ||
        (await sha256.bind(file.openRead()).first).toString() != item.sha256) {
      throw const FormatException('The selected local bed did not verify.');
    }
    return item.atPath(file.path);
  }

  /// Compile only after re-reading the exact saved recipe, verifying all
  /// accepted takes and selected local beds, and confirming the sleep closer.
  /// Do not trust a stale review snapshot or write over an existing timeline.
  Future<CustomFunctionAssembly> assemble({
    required CustomFunctionEnding ending,
    required String focus10Key,
    required String focus11Key,
    required String Function(String sectionId) sectionTitle,
    bool confirmedSleepCloser = false,
    String Function(PreparationPart)? preparationTitle,
    bool verifyNativeDurations = false,
  }) => PortableStoreAccess.read(library.root, () async {
    await requireSaved();
    if (ending.leavesAsleep && !confirmedSleepCloser) {
      throw const FormatException(
        'Confirm the closer for a leave-asleep ending.',
      );
    }
    final readiness = await _readiness(ending);
    if (readiness.values.any((take) => take.status != CustomTakeStatus.ready)) {
      throw const FormatException(
        'Required custom function recordings are missing or invalid.',
      );
    }
    final candidates = {for (final bed in await availableBeds()) bed.key: bed};
    final selected10 = candidates[focus10Key],
        selected11 = candidates[focus11Key];
    if (selected10 == null || selected11 == null) {
      throw const FormatException('Choose usable local sound beds.');
    }
    final focus10 = await _verifyBed(selected10);
    final focus11 = focus10Key == focus11Key
        ? focus10
        : await _verifyBed(selected11);
    final takes = {
      for (final entry in readiness.entries) entry.key: entry.value.audio!,
    };
    final prepared = await verifyPreparation(label: preparationTitle);
    final allMedia = <String, LocalAudio>{
      ...?prepared?.media,
      for (final take in takes.values) take.key: take,
      focus10.key: focus10,
      focus11.key: focus11,
    };
    if (verifyNativeDurations) {
      for (final item in allMedia.values) {
        if (item is RealtimeFocusAudio) continue;
        final path = library.pathOf(item);
        final measured = await _nativeDuration(path);
        if (!measured.isFinite || (measured - item.seconds).abs() > .005) {
          throw const FormatException(
            'Custom function audio duration changed.',
          );
        }
      }
    }
    final timeline = assemblePersonalFunction(
      title: recipe.title,
      plan: starter.materialize(recipe),
      takes: takes,
      focus10: focus10,
      focus11: focus11,
      sectionTitle: sectionTitle,
      playSleep: ending.playSleep,
      leaveAsleep: ending.leavesAsleep,
      includePersonalLearning: false,
      replacementPreparation: prepared?.blocks,
      replacementMedia: prepared?.media ?? const {},
    );
    return CustomFunctionAssembly._(
      recipe,
      timeline,
      Map.unmodifiable(allMedia),
    );
  });
}
