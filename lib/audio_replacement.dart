// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'audio_swap_journal.dart';
import 'media.dart';
import 'mix.dart';
import 'morning_sessions.dart';
import 'portable_store_access.dart';
import 'recording_removal.dart';
import 'saved_bed_replacement.dart';
import 'session_artwork.dart';
import 'session_pack.dart';
import 'session_zip.dart';
import 'timeline.dart';
import 'web_backup.dart';

/// Explicit reviewed scope, including any uses the change will leave alone.
final class AudioSwapPlan {
  AudioSwapPlan._({
    required this.old,
    required this.replacement,
    required this.savedMix,
    required this.openMixLanes,
    required this.workingBlocks,
    required this.workingBackground,
    required this.presets,
    required this.sessions,
    required this.leftBehind,
    required List<SwapChange> changes,
    required String openSnapshot,
  }) : _changes = changes,
       _openSnapshot = openSnapshot;

  final LocalAudio old, replacement;
  final bool savedMix, workingBackground;
  final int openMixLanes, workingBlocks, presets;
  final List<String> sessions;
  final int leftBehind;
  final List<SwapChange> _changes;
  final String _openSnapshot;

  bool get hasChanges => _changes.isNotEmpty || openMixLanes > 0;
  bool get canDelete => hasChanges && leftBehind == 0;

  String get _fingerprint => jsonEncode([
    old.key,
    replacement.key,
    replacement.role.name,
    replacement.seconds,
    _openSnapshot,
    leftBehind,
    for (final change in _changes)
      [
        change.path,
        AudioSwapJournal.digest(change.before),
        AudioSwapJournal.digest(change.after),
      ],
  ]);
}

final class AudioSwapStale implements Exception {
  const AudioSwapStale();
}

class ReplaceAudioReferences {
  const ReplaceAudioReferences(this.library);
  final ManagedLibrary library;

  static bool compatible(LocalAudio old, LocalAudio replacement) =>
      old.key != replacement.key &&
      (old.role == replacement.role ||
          isReplacementBed(old) && isReplacementBed(replacement));

  Future<AudioSwapPlan> prepare(
    LocalAudio old,
    LocalAudio replacement,
    MixDraft openMix,
  ) => PortableStoreAccess.exclusive(
    library.root,
    () => _prepare(old, replacement, openMix),
  );

  /// Only updates recipe references; it never deletes the old recording.
  /// A distinct, reviewed delete can subsequently recheck every reference.
  Future<void> apply(
    AudioSwapPlan reviewed, {
    required MixDraft Function() openMix,
    required bool Function() isIdle,
    required void Function(String oldKey, String replacementKey) updateOpenMix,
  }) => PortableStoreAccess.exclusive(library.root, () async {
    if (!isIdle()) throw const AudioSwapStale();
    final current = await _prepare(
      reviewed.old,
      reviewed.replacement,
      openMix(),
    );
    if (!isIdle() || current._fingerprint != reviewed._fingerprint) {
      throw const AudioSwapStale();
    }
    await AudioSwapJournal(library.root).commit(current._changes);
    // The page keeps the mixer locked while this operation is in progress.
    if (current.openMixLanes != 0) {
      updateOpenMix(current.old.key, current.replacement.key);
    }
  });

  static Map<String, Object?> _object(Uint8List bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
  static Uint8List _bytes(Object? value) =>
      Uint8List.fromList(utf8.encode(jsonEncode(value)));

  Future<AudioSwapPlan> _prepare(
    LocalAudio selected,
    LocalAudio choice,
    MixDraft openMix,
  ) async {
    final inventory = {
      ...RealtimeFocusAudio.available,
      for (final item in await library.inspect()) item.key: item,
    };
    final old = inventory[selected.key], next = inventory[choice.key];
    if (old == null ||
        next == null ||
        !compatible(old, next) ||
        !library.isStandalone(old) ||
        (next is! RealtimeFocusAudio && !library.isStandalone(next))) {
      throw const AudioSwapStale();
    }
    final openSnapshot = jsonEncode(openMix.encode());
    final openLanes = openMix.files.where((key) => key == old.key).length;
    final refs = await findAudioReferences(library.root, {
      old.key,
    }, openMix: openMix.files.whereType<String>().toSet());
    final journal = AudioSwapJournal(library.root);
    final replacements = <SwapChange>[], retired = <SwapChange>[];
    final remapped = <String, String>{};
    final names = <String>[];
    var skipped =
        refs?.kinds.contains(AudioReferenceKind.acceptedTemplateTake) == true
        ? 1
        : 0;
    // Editable journey choices include verified identities and possibly shared
    // prompt timing. Never rewrite those through a global audio substitution.
    if (refs?.kinds.contains(AudioReferenceKind.savedFocusJourney) == true)
      skipped++;
    var workCount = 0, presetCount = 0;
    var mixSaved = false, workingBackground = false;
    final mixImage = await journal.read('saved-mix.json');
    if (mixImage != null) {
      final data = _object(mixImage['']!);
      final mix = MixDraft.decode(data);
      if (mix.files.contains(old.key)) {
        final updated = _swapMix(mix, old.key, next.key);
        replacements.add((
          path: 'saved-mix.json',
          before: mixImage,
          after: {
            '': _bytes({...data, 'sources': updated.files}),
          },
        ));
        mixSaved = true;
      }
    }

    final stateImage = await journal.read('session-timeline.json');
    if (stateImage != null &&
        (refs?.blocks.isNotEmpty == true ||
            refs?.kinds.contains(
                  AudioReferenceKind.workingTimelineBackground,
                ) ==
                true)) {
      final raw = _object(stateImage['']!);
      final current = await TimelineStore(library.root).read();
      final timeline = _swapTimeline(current.timeline, old, next, inventory);
      skipped += timeline.skipped;
      workingBackground =
          current.timeline.backgroundAudioKey !=
          timeline.timeline.backgroundAudioKey;
      workCount = timeline.changed - (workingBackground ? 1 : 0);
      final presets = <SessionSegment>[];
      for (final block in current.presets) {
        final swap = _swapBlock(block, old, next, inventory);
        presets.add(swap.block);
        if (swap.changed) presetCount++;
        if (swap.remaining) skipped++;
      }
      if (workCount != 0 || workingBackground || presetCount != 0) {
        replacements.add((
          path: 'session-timeline.json',
          before: stateImage,
          after: {
            '': _bytes({
              ...raw,
              'timeline': timeline.timeline.toJson(),
              'presets': presets.map((block) => block.toJson()).toList(),
            }),
          },
        ));
      }
    }

    final shelf = MorningSessionStore(library);
    for (final use in refs?.sessions ?? const <SavedAudioReference>[]) {
      if (use.imported || !await shelf.canDeleteLocalSession(use.id)) {
        skipped++;
        continue;
      }
      final path = 'session-packs/${use.id}';
      final before = await journal.read(path);
      if (before == null) throw const AudioSwapStale();
      final recipe = PackRecipe.decode(_object(before['session.json']!));
      if (recipe.included.isNotEmpty) {
        skipped++;
        continue;
      }
      final timeline = recipe.timeline;
      final edited = timeline == null
          ? null
          : _swapTimeline(timeline, old, next, inventory);
      if (timeline != null && edited!.changed == 0 ||
          timeline == null && !recipe.mix.files.contains(old.key)) {
        skipped++;
        continue;
      }
      final mix = _swapMix(recipe.mix, old.key, next.key);
      final keys =
          edited?.timeline.sources ?? mix.files.whereType<String>().toSet();
      final existingMeta = {for (final audio in recipe.media) audio.key: audio};
      final cover = before[SessionZip.coverPath];
      final coverMeta = recipe.extensions['artwork'];
      if ((coverMeta == null) != (cover == null)) {
        skipped++;
        continue;
      }
      if (cover != null) {
        if (coverMeta is! Map<String, Object?> ||
            coverMeta['path'] != SessionZip.coverPath ||
            coverMeta['sizeBytes'] != cover.length ||
            coverMeta['sha256'] != sha256.convert(cover).toString()) {
          skipped++;
          continue;
        }
        try {
          await verifyPortableArtwork(cover);
        } on FormatException {
          skipped++;
          continue;
        }
      }
      final sortedKeys = keys.where((key) => !RealtimeFocusAudio.known(key)).toList()..sort();
      final transformed = PackRecipe(
        recipe.title,
        mix,
        [
          for (final key in sortedKeys)
            if (key == next.key) next else existingMeta[key]!,
        ],
        const {},
        recipe.extensions,
        edited?.timeline,
      );
      final body = _bytes(PackRecipe.decode(transformed.encode()).encode());
      if (body.length > SessionZip.maxMetadata) {
        skipped++;
        continue;
      }
      final id = sha256.convert(body).toString();
      final nextPath = 'session-packs/$id';
      if (remapped.containsValue(id) || await journal.read(nextPath) != null) {
        // Do not silently merge two separately named/pinned recipes.
        skipped++;
        continue;
      }
      replacements.add((
        path: nextPath,
        before: null,
        after: {
          'session.json': body,
          if (cover != null) SessionZip.coverPath: cover,
        },
      ));
      retired.add((path: path, before: before, after: null));
      remapped[use.id] = id;
      names.add(use.title);
      skipped += edited?.skipped ?? 0;
    }
    if (remapped.isNotEmpty) {
      final pinsImage = await journal.read('website-library.json');
      if (pinsImage != null) {
        final raw = _object(pinsImage['']!);
        final pins = nativeMorningPins(raw);
        if (pins.any(remapped.containsKey)) {
          final nextPins = [for (final id in pins) remapped[id] ?? id];
          final replaced = {...raw, 'nativeMorningPins': nextPins};
          WebBackup.fromNativeLibrary(replaced);
          replacements.add((
            path: 'website-library.json',
            before: pinsImage,
            after: {'': _bytes(replaced)},
          ));
        }
      }
    }
    replacements.addAll(retired);
    return AudioSwapPlan._(
      old: old,
      replacement: next,
      savedMix: mixSaved,
      openMixLanes: openLanes,
      workingBlocks: workCount,
      workingBackground: workingBackground,
      presets: presetCount,
      sessions: List.unmodifiable(names),
      leftBehind: skipped,
      changes: List.unmodifiable(replacements),
      openSnapshot: openSnapshot,
    );
  }

  static MixDraft _swapMix(MixDraft source, String old, String next) {
    final copy = MixDraft.decode(source.encode());
    for (final (index, key) in copy.files.indexed) {
      if (key == old) copy.files[index] = next;
    }
    return copy;
  }

  static ({SessionSegment block, bool changed, bool remaining}) _swapBlock(
    SessionSegment block,
    LocalAudio old,
    LocalAudio next,
    Map<String, LocalAudio> inventory,
  ) {
    final voices = next is! RealtimeFocusAudio && block.voices.any((clip) => clip.audioKey == old.key);
    final bed = block.bedKey == old.key;
    final cue=block.intervalCue?.audioKey==old.key;
    final linked =
        block.bedOriginalKey == old.key || bed && block.bedOriginalKey != null;
    if (!bed && !voices)
      return (block: block, changed: false, remaining: linked || cue);
    try {
      final duration = block.resolveFrames(inventory);
      var bedOkay = bed && !linked && isReplacementBed(next);
      if (bedOkay) {
        final offset = block.bedOffsetFrames;
        final previous = timelineFramesForSeconds(old.seconds) - offset;
        final replacement = next is RealtimeFocusAudio ? timelineMaxFrames : timelineFramesForSeconds(next.seconds) - offset;
        bedOkay =
            replacement > 0 &&
            (block.loopBed || replacement >= math.min(previous, duration));
      }
      if (!bedOkay && !voices)
        return (block: block, changed: false, remaining: true);
      final updated = SessionSegment.fromJson({
        ...block.toJson(),
        if (bedOkay) 'bed': next.key,
        if (voices)
          'voices': [
            for (final clip in block.voices)
              if (clip.audioKey == old.key)
                SegmentVoice(next.key, clip.startFrame, clip.gain).toJson()
              else
                clip.toJson(),
          ],
      });
      if (updated.resolveFrames(inventory) != duration) {
        return (block: block, changed: false, remaining: true);
      }
      return (
        block: updated,
        changed: true,
        remaining: linked || cue || bed && !bedOkay,
      );
    } on FormatException {
      return (block: block, changed: false, remaining: true);
    }
  }

  static ({SessionTimeline timeline, int changed, int skipped}) _swapTimeline(
    SessionTimeline timeline,
    LocalAudio old,
    LocalAudio next,
    Map<String, LocalAudio> inventory,
  ) {
    final swaps = [
      for (final block in timeline.blocks)
        _swapBlock(block, old, next, inventory),
    ];
    final usesBackground = timeline.backgroundAudioKey == old.key;
    final swapBackground =
        usesBackground &&
        const {MediaRole.ambience, MediaRole.signalBed}.contains(next.role);
    final skippedBackground = usesBackground && !swapBackground ? 1 : 0;
    final count =
        swaps.where((row) => row.changed).length + (swapBackground ? 1 : 0);
    if (count == 0) {
      return (
        timeline: timeline,
        changed: 0,
        skipped: swaps.where((row) => row.remaining).length + skippedBackground,
      );
    }
    try {
      final replacementBlocks = [for (final row in swaps) row.block];
      final graph = timeline.arrangement;
      var updated = graph != null
          ? SessionTimeline.fromArrangement(
              graph.replaceMaterializedContent(replacementBlocks),
            )
          : SessionTimeline(
              title: timeline.title,
              blocks: replacementBlocks,
              limitFrames: timeline.limitFrames,
              ending: timeline.ending,
              wakingMarkers: timeline.wakingMarkers,
              wakingTailFrames: timeline.wakingTailFrames,
              bedTransitionFrames: timeline.bedTransitionFrames,
              endFadeFrames: timeline.endFadeFrames,
              background: timeline.background,
              backgroundAudioKey: timeline.backgroundAudioKey,
              transitionCue: timeline.transitionCue,
              templateOrigin: timeline.templateOrigin,
              personalFunctionId: timeline.personalFunctionId,
            );
      if (swapBackground) updated = updated.replaceBackgroundAudio(next.key);
      updated.resolveSweeps(updated.resolveDurations(inventory));
      return (
        timeline: updated,
        changed: count,
        skipped: swaps.where((row) => row.remaining).length + skippedBackground,
      );
    } on FormatException {
      return (
        timeline: timeline,
        changed: 0,
        skipped:
            swaps.where((row) => row.remaining || row.changed).length +
            (usesBackground ? 1 : 0),
      );
    }
  }
}
