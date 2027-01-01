// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'engine.dart';
import 'guided_visual_slots.dart';
import 'media.dart';
import 'mix.dart';
import 'session_zip.dart';
import 'session_artwork.dart';

import 'timeline.dart';
import 'timeline_ranges.dart';
import 'portable_store_access.dart';

const _timelineCapability = 'ocf.timeline.v1';
const _bedTransitionCapability = 'ocf.timeline.bed-transition.v1';
const _endFadeCapability = 'ocf.timeline.end-fade.v1';
const _reusablePlacementsCapability = 'ocf.timeline.reusable-placements.v1';
const _ambienceCapability = 'ocf.timeline.bundled-ambience.v1';
const _customBackgroundCapability = 'ocf.timeline.custom-background.v1';
const _mixAmbienceCapability = 'ocf.mix.bundled-ambience.v1';
const _fieldRecordingCapability = 'ocf.background.field-recordings.v1';
const _sweepingPinkCapability = 'ocf.background.stereo-sweeping-pink.v1';
const _timelineRangesCapability = 'ocf.timeline.bed-ranges.v1';
const _originCapability = 'ocf.timeline.official-template.v1';
const _blockExitCapability = 'ocf.timeline.block-exit.v1';
const _c1TailCapability = 'ocf.timeline.ending-tail.v1';
const _c1Capability = 'ocf.timeline.ending.v1';
const _sweepCapability = 'ocf.timeline.focus-sweep.v1';
const _userSweepCapability = 'ocf.timeline.user-stereo-sweep.v1';
const _intervalCueCapability = 'ocf.timeline.interval-cue.v1';
const _guidedVisualCapability = 'ocf.timeline.labs-visual-guidance.v1';
const _maxTimelineMedia = 128;

const _farfieldCapability = 'ocf.farfield.live.v1';
const _capabilities = {
  _farfieldCapability,
  'ocf.mix.v1',
  _timelineCapability,
  _bedTransitionCapability,
  _endFadeCapability,
  _reusablePlacementsCapability,
  _ambienceCapability,
  _customBackgroundCapability,
  _mixAmbienceCapability,
  _sweepingPinkCapability,
  _fieldRecordingCapability,
  _timelineRangesCapability,
  _sweepCapability,
  _userSweepCapability,
  _intervalCueCapability,
  if (persistGuidedVisualMetadata) _guidedVisualCapability,
  _c1Capability,
  _c1TailCapability,
  _blockExitCapability,
  _originCapability,
  'ocf.whole-file-repeat.v1',
  'ocf.speech-gap.v1',
  'ocf.relative-timer.v1',
  'ocf.ambience-crossfade.v1',
};

class PackRecipe {
  PackRecipe(
    this.title,
    this.mix,
    this.media,
    this.included, [
    this.extensions = const {},
    this.timeline,
  ]);
  final String title;
  final MixDraft mix;
  final List<LocalAudio> media;
  final Set<String> included;
  final Map<String, Object?> extensions;
  final SessionTimeline? timeline;

  Set<String> get liveSources => (timeline?.sources ?? mix.sourceKeys)
      .where(RealtimeFocusAudio.known).toSet();

  Map<String, Object?> encode() => {
    for (final entry in extensions.entries)
      if (entry.key != 'timeline') entry.key: entry.value,
    'format': 'org.ocfproject.session',
    'schemaVersion': 1,
    'requiredCapabilities': [
      if (liveSources.isNotEmpty) _farfieldCapability,
      if (timeline != null) _timelineCapability else 'ocf.mix.v1',
      if (timeline?.bedTransitionFrames != null) _bedTransitionCapability,
      if (timeline?.endFadeFrames != null) _endFadeCapability,
      if (timeline?.arrangement != null) _reusablePlacementsCapability,
      if (timeline?.background?.isNatural == true) _ambienceCapability,
      if (timeline?.backgroundAudioKey != null) _customBackgroundCapability,
      if (timeline == null && mix.noise?.isNatural == true) _mixAmbienceCapability,
      if (timeline?.background == TimelineBackground.sweepingPink ||
          (timeline == null && mix.noise == NoiseColor.sweepingPink))
        _sweepingPinkCapability,
      if (timeline?.background?.isFieldRecording == true ||
          (timeline == null && mix.noise?.isFieldRecording == true))
        _fieldRecordingCapability,
      if (timeline?.hasBedRanges == true) _timelineRangesCapability,
      if (timeline?.hasFocusSettings == true) _sweepCapability,
      if (timeline?.hasUserSweeps == true) _userSweepCapability,
      if (timeline?.hasIntervalCues == true) _intervalCueCapability,
      if (timeline?.hasGuidedVisualMetadata == true) _guidedVisualCapability,
      if (timeline?.hasEndingSettings == true) _c1Capability,
      if (timeline?.wakingTailFrames != null) _c1TailCapability,
      if (timeline?.hasExitSignals == true) _blockExitCapability,
      if (timeline?.templateOrigin != null) _originCapability,
      if (mix.repeats.any((value) => value)) 'ocf.whole-file-repeat.v1',
      if (mix.files[2] != null) 'ocf.speech-gap.v1',
      if (mix.timer > 0) 'ocf.relative-timer.v1',
      if (mix.files[0] != null && mix.repeats[0] && mix.ambienceCrossfade > 0)
        'ocf.ambience-crossfade.v1',
    ],
    'title': title,
    if (timeline case final value?)
      'timeline': value.toJson()
    else
      'mix': mix.encode(),
    'media': media.map((audio) => audio.toJson()).toList(),
    'includedMedia': included.toList()..sort(),
  };

  factory PackRecipe.decode(Map<String, Object?> data) {
    if (data['format'] != 'org.ocfproject.session' ||
        data['schemaVersion'] != 1) {
      throw const FormatException('Unsupported OCF session recipe.');
    }
    final required = data['requiredCapabilities'];
    final title = data['title'];
    final mix = data['mix'];
    final media = data['media'];
    final included = data['includedMedia'];
    if (required is! List<Object?> ||
        required.length > 32 ||
        !required.every((c) => c is String && _capabilities.contains(c))) {
      throw const FormatException(
        'This recipe requires a playback feature this app does not support.',
      );
    }
    if (title is! String ||
        title.trim().isEmpty ||
        title.length > 120 ||
        media is! List<Object?> ||
        included is! List<Object?> ||
        !included.every((v) => v is String)) {
      throw const FormatException('Invalid OCF session recipe.');
    }
    final wantsTimeline = required.contains(_timelineCapability);
    final payload = data['timeline'];
    if (wantsTimeline
        ? payload is! Map<String, Object?> ||
              data.containsKey('mix') ||
              media.length > _maxTimelineMedia
        : data.containsKey('timeline') ||
              mix is! Map<String, Object?> ||
              media.length > 3) {
      throw const FormatException('Invalid session playback definition.');
    }
    final timeline = wantsTimeline
        ? SessionTimeline.fromJson(payload as Map<String, Object?>)
        : null;
    if (timeline != null &&
        (timeline.blocks.isEmpty || timeline.title != title)) {
      throw const FormatException(
        'Timeline session is empty or has an inconsistent name.',
      );
    }
    if ((timeline?.hasGuidedVisualMetadata == true) !=
        required.contains(_guidedVisualCapability)) {
      throw const FormatException('Invalid Labs visual guidance capability.');
    }
    if ((timeline?.bedTransitionFrames != null) !=
        required.contains(_bedTransitionCapability)) {
      throw const FormatException(
        'Invalid timeline bed transition capability.',
      );
    }
    if ((timeline?.arrangement != null) !=
        required.contains(_reusablePlacementsCapability)) {
      throw const FormatException(
        'Invalid linked timeline placement capability.',
      );
    }
    if ((timeline?.endFadeFrames != null) !=
        required.contains(_endFadeCapability)) {
      throw const FormatException('Invalid timeline end fade capability.');
    }
    if ((timeline?.backgroundAudioKey != null) != required.contains(_customBackgroundCapability)) {
      throw const FormatException('Invalid custom timeline background capability.');
    }
    if ((timeline?.background?.isNatural == true) !=
        required.contains(_ambienceCapability)) {
      throw const FormatException(
        'Invalid bundled timeline ambience capability.',
      );
    }
    if ((timeline?.hasBedRanges == true) !=
        required.contains(_timelineRangesCapability)) {
      throw const FormatException('Invalid bed range playback capability.');
    }
    if ((timeline?.hasUserSweeps == true) !=
        required.contains(_userSweepCapability)) {
      throw const FormatException(
        'User stereo sweep capability does not match the timeline.',
      );
    }
    if ((timeline?.hasFocusSettings == true) !=
        required.contains(_sweepCapability)) {
      throw const FormatException('Invalid Focus sweep playback capability.');
    }
    if ((timeline?.hasEndingSettings == true) !=
        required.contains(_c1Capability)) {
      throw const FormatException(
        'Invalid timeline ending playback capability.',
      );
    }
    if ((timeline?.wakingTailFrames != null) !=
        required.contains(_c1TailCapability)) {
      throw const FormatException('Invalid end-relative C1 capability.');
    }
    if ((timeline?.hasExitSignals == true) !=
        required.contains(_blockExitCapability)) {
      throw const FormatException('Invalid block exit signal capability.');
    }
    if ((timeline?.templateOrigin != null) !=
        required.contains(_originCapability)) {
      throw const FormatException(
        'Invalid official template provenance capability.',
      );
    }
    if ((timeline?.hasIntervalCues == true) != required.contains(_intervalCueCapability)) {
      throw const FormatException('Invalid interval reminder capability.');
    }
    final draft = timeline == null
        ? MixDraft.decode(mix as Map<String, Object?>)
        : (MixDraft()..noise = null);
    if ((timeline == null && draft.noise?.isNatural == true) !=
        required.contains(_mixAmbienceCapability)) {
      throw const FormatException('Invalid bundled mix ambience capability.');
    }
    if ((timeline?.background == TimelineBackground.sweepingPink ||
            (timeline == null && draft.noise == NoiseColor.sweepingPink)) !=
        required.contains(_sweepingPinkCapability)) {
      throw const FormatException(
        'Invalid stereo-sweeping pink background capability.',
      );
    }
    if ((timeline?.background?.isFieldRecording == true ||
            (timeline == null && draft.noise?.isFieldRecording == true)) !=
        required.contains(_fieldRecordingCapability)) {
      throw const FormatException(
        'Invalid field recording background capability.',
      );
    }
    final sources = timeline?.sources ?? draft.sourceKeys;
    final live = sources.where(RealtimeFocusAudio.known).toSet();
    if (live.isNotEmpty != required.contains(_farfieldCapability)) {
      throw const FormatException('Invalid live Farfield capability.');
    }
    final wanted = sources.difference(live);
    final items = <LocalAudio>[];
    final unique = <String>{};
    for (final row in media) {
      if (row is! Map<String, Object?>)
        throw const FormatException('Invalid audio metadata.');
      final item = LocalAudio.fromJson(row);
      if (!unique.add(item.key) || !wanted.contains(item.key)) {
        throw const FormatException('Duplicate or unrelated recipe media.');
      }
      items.add(item);
    }
    if (unique.length != wanted.length)
      throw const FormatException('Recipe source metadata is missing.');
    if (timeline != null) {
      timeline.resolveDurations({
        for (final key in live) key: RealtimeFocusAudio.describe(key)!,
        for (final item in items) item.key: item,
      });
    }
    final assets = included.cast<String>().toSet();
    if (assets.length != included.length || !unique.containsAll(assets)) {
      throw const FormatException('Unexpected included media.');
    }
    final extensions = Map<String, Object?>.of(data)
      ..removeWhere(
        (name, _) => const {
          'format',
          'schemaVersion',
          'requiredCapabilities',
          'title',
          'mix',
          'timeline',
          'media',
          'includedMedia',
        }.contains(name),
      );
    return PackRecipe(title, draft, items, assets, extensions, timeline);
  }
}

class PackPreview {
  PackPreview._(
    this.recipe,
    this.included,
    this.missing,
    this.artwork,
    this._stage,
    this._digest,
  );
  final PackRecipe recipe;
  final int included;
  final Uint8List? artwork;
  final List<LocalAudio> missing;
  final Directory _stage;
  final String _digest;

  /// Commit the prepared directory with a single rename. It already contains
  /// all verified media and the recipe. Cancel never touches existing data.
  Future<void> install(ManagedLibrary library) =>
      PortableStoreAccess.write(library.root, () => _install(library));

  Future<void> _install(ManagedLibrary library) async {
    final packs = await Directory('${library.root.path}/session-packs')
        .create(recursive: true);
    final destination = Directory('${packs.path}/$_digest');
    if (await destination.exists()) {
      await cancel();
      return;
    }
    await _stage.rename(destination.path);
  }

  Future<void> cancel() async {
    if (await _stage.exists()) await _stage.delete(recursive: true);
  }
}

class SessionPack {
  static Future<({bool compact, int bytes, int? fullBytes})> export(
    File output,
    PackRecipe recipe,
    ManagedLibrary library, {
    required bool zip,
    Uint8List? artwork,
    bool preferCompact = false,
  }) async {
    // Validate before doing any byte transfer. JSON alone never carries media.
    final media = zip ? recipe.included : const <String>{};
    final cover = zip && artwork != null ? Uint8List.fromList(artwork) : null;
    if (cover != null) await verifyPortableArtwork(cover);
    final extensions = {...recipe.extensions}..remove('artwork');
    if (cover != null) {
      extensions['artwork'] = {
        'path': SessionZip.coverPath,
        'sizeBytes': cover.length,
        'sha256': sha256.convert(cover).toString(),
      };
    }
    final full = PackRecipe(
      recipe.title,
      recipe.mix,
      recipe.media,
      media,
      extensions,
      recipe.timeline,
    );
    PackRecipe.decode(full.encode());
    final stage = await output.parent.createTemp('.ocf-export-');
    try {
      final metadata = File('${stage.path}/session.json');
      List<int> manifest(PackRecipe selection) =>
          utf8.encode(jsonEncode(selection.encode()));
      var json = manifest(full);
      var chosen = full;
      if (!zip) {
        if (json.length > SessionZip.maxMetadata) {
          throw const FormatException('Recipe metadata is too large.');
        }
        await metadata.writeAsBytes(json, flush: true);
        await metadata.rename(output.path);
        return (compact: false, bytes: json.length, fullBytes: null);
      }

      final originals = {
        for (final item in full.media)
          if (full.included.contains(item.key))
            item.key: File(library.pathOf(item)),
      };
      final originalSize = <String, int>{};
      for (final (key, source) in originals.entries.map(
        (e) => (e.key, e.value),
      )) {
        final size = await source.length();
        if (size <= 0) {
          throw const FormatException('A selected audio file is empty.');
        }
        originalSize[key] = size;
      }
      int archiveSize(Map<String, int> sizes, List<int> manifestBytes) =>
          SessionZip.storedSize({
            'session.json': manifestBytes.length,
            if (cover != null) SessionZip.coverPath: cover.length,
            for (final entry in sizes.entries)
              'media/${entry.key}': entry.value,
          });
      final fullBytes = archiveSize(originalSize, json);
      var compact = false;
      if (preferCompact &&
          full.timeline != null &&
          full.included.containsAll(full.timeline!.sources)) {
        final candidate = await _compactTimeline(
          full,
          originals,
          originalSize,
          stage,
        );
        if (candidate != null) {
          final candidateJson = manifest(candidate.recipe);
          if (candidateJson.length <= SessionZip.maxMetadata &&
              archiveSize(candidate.sizes, candidateJson) < fullBytes) {
            PackRecipe.decode(candidate.recipe.encode());
            chosen = candidate.recipe;
            json = candidateJson;
            compact = true;
          }
        }
      }

      if (json.length > SessionZip.maxMetadata) {
        throw const FormatException('Recipe metadata is too large.');
      }
      await metadata.writeAsBytes(json, flush: true);
      final files = <String, File>{'session.json': metadata};
      if (cover != null) {
        files[SessionZip.coverPath] = await File('${stage.path}/cover.png')
            .writeAsBytes(cover, flush: true);
      }
      for (final item in chosen.media) {
        if (!chosen.included.contains(item.key)) continue;
        files['media/${item.key}'] = File(library.pathOf(item));
      }
      final pack = File('${stage.path}/out.zip');
      await Isolate.run(
        () => SessionZip.write(pack, files, verifyMediaHashes: true),
      );
      final actual = await pack.length();
      if (compact && actual >= fullBytes) {
        throw const FormatException(
          'A source changed during export; try again.',
        );
      }
      await pack.rename(output.path);
      return (compact: compact, bytes: actual, fullBytes: fullBytes);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  static Future<({PackRecipe recipe, Map<String, int> sizes})?>
  _compactTimeline(
    PackRecipe full,
    Map<String, File> files,
    Map<String, int> sizes,
    Directory stage,
  ) async {
    const maxClip = 512 * 1024 * 1024;
    final timeline = full.timeline!;
    // Shared definitions may need distinct windows at different occurrences.
    // Do not flatten them into snapshots merely to make a smaller archive.
    if (timeline.arrangement != null) return null;
    final media = {for (final item in full.media) item.key: item};
    final durations = timeline.resolveDurations(media);
    final coverage = planTimelineBedCoverage(timeline, media);
    final derivatives =
        <String, List<({BedInterval span, LocalAudio audio})>>{};
    final allSizes = {...sizes};
    var serial = 0;
    for (final entry in coverage.entries) {
      // A continuous background needs the whole source, even when also used as a block bed.
      if (entry.key == timeline.backgroundAudioKey || timeline.blocks.any((b)=>b.intervalCue?.audioKey==entry.key)) continue;
      final source = media[entry.key]!;
      // Only lossless, native-rate sources with confirmed geometry are
      // eligible. A codec preroll or resampling boundary must not change audio.
      if (source.extension == 'mp3') continue;
      final file = files[entry.key]!;
      final spans = entry.value.intervals;
      final frames = spans.fold<int>(0, (sum, s) => sum + s.end - s.start);
      if (4 * frames + spans.length * 44 >= sizes[entry.key]! ||
          spans.any((s) => (s.end - s.start) * 4 > maxClip))
        continue;
      if ((await sha256.bind(file.openRead()).first).toString() !=
          source.sha256) {
        throw FormatException(
          'Could not verify selected media: ${source.title}.',
        );
      }
      final clips = <({BedInterval span, LocalAudio audio})>[];
      final measured = <String, int>{};
      final temporary = <File>[];
      var valid = true;
      for (final span in spans) {
        final clip = File('${stage.path}/window-${serial++}.wav');
        temporary.add(clip);
        if (!await NativeEngine.extractTimelineWindow(
          file.path,
          clip.path,
          span.start,
          span.end,
          entry.value.originalFrames,
        )) {
          valid = false;
          break;
        }
        final length = await clip.length();
        final path = clip.path;
        final seconds = await Isolate.run(
          () => NativeEngine.fileDuration(path, inspect: true),
        );
        if (seconds <= 0 ||
            timelineFramesForSeconds(seconds) != span.end - span.start) {
          valid = false;
          break;
        }
        final sha = (await sha256.bind(clip.openRead()).first).toString();
        final title = 'Excerpt: ${source.title}';
        final audio = LocalAudio(
          sha,
          'wav',
          title.length > 256 ? title.substring(0, 256) : title,
          source.role,
          seconds,
          null,
          clip.path,
        );
        clips.add((span: span, audio: audio));
        measured[audio.key] = length;
      }
      if (!valid ||
          measured.values.fold<int>(0, (sum, size) => sum + size) >=
              sizes[entry.key]!) {
        for (final file in temporary) {
          if (await file.exists()) await file.delete();
        }
        continue;
      }
      if ((await sha256.bind(file.openRead()).first).toString() !=
          source.sha256) {
        throw FormatException(
          'Selected media changed during export: ${source.title}.',
        );
      }
      derivatives[entry.key] = clips;
      allSizes.addAll(measured);
      for (final item in clips) {
        media.putIfAbsent(item.audio.key, () => item.audio);
      }
    }
    if (derivatives.isEmpty) return null;
    final blocks = <SessionSegment>[];
    for (final (index, block) in timeline.blocks.indexed) {
      final clips = derivatives[block.bedKey];
      if (clips == null) {
        blocks.add(block);
        continue;
      }
      final origin = coverage[block.bedKey]!.originalFrames;
      final start = block.bedOffsetFrames;
      final end = start + durations[index];
      final clip = clips.singleWhere(
        (clip) =>
            clip.span.start <= start &&
            clip.span.end >= (end > origin ? origin : end),
      );
      blocks.add(
        copyGuidedBlockIdentity(SessionSegment(
          title: block.title,
          bedKey: clip.audio.key,
          loopBed: block.loopBed,
          bedGain: block.bedGain,
          bedOffsetFrames: start - clip.span.start,
          bedWindowStart: clip.span.start,
          bedOriginalFrames: origin,
          bedOriginalKey: block.bedKey,
          voices: block.voices,
          fixedFrames: block.fixedFrames,
          tailFrames: block.tailFrames,
          focusLevel: block.focusLevel,
          sweepToNext: block.sweepToNext,
          userSweepDirection:block.userSweepDirection,
          intervalCue:block.intervalCue,
          exitSignalFrames: block.exitSignalFrames,
        ), block),
      );
    }
    final planned = SessionTimeline(
      templateOrigin: timeline.templateOrigin,
      personalFunctionId: timeline.personalFunctionId,
      title: timeline.title,
      limitFrames: timeline.limitFrames,
      ending: timeline.ending,
      wakingMarkers: timeline.wakingMarkers,
      wakingTailFrames: timeline.wakingTailFrames,
      bedTransitionFrames: timeline.bedTransitionFrames,
      endFadeFrames: timeline.endFadeFrames,
      background: timeline.background, backgroundAudioKey: timeline.backgroundAudioKey,
      transitionCue: timeline.transitionCue,
      blocks: blocks,
    );
    if (planned.sources.length > _maxTimelineMedia) return null;
    final compact = PackRecipe(
      full.title,
      full.mix,
      [for (final key in planned.sources) media[key]!],
      planned.sources,
      full.extensions,
      planned,
    );
    final finalSizes = {for (final key in planned.sources) key: allSizes[key]!};
    return (recipe: compact, sizes: finalSizes);
  }

  static Future<PackPreview> preview(
    File input,
    ManagedLibrary library, {
    required bool zip,
  }) async {
    await library.root.create(recursive: true);
    final stage = await library.root.createTemp('.pack-intake-');
    try {
      Set<String> entries = {'session.json'};
      if (zip) {
        entries = await Isolate.run(() => SessionZip.extract(input, stage));
      } else {
        final length = await input.length();
        if (length <= 0 || length > SessionZip.maxMetadata) {
          throw const FormatException('Recipe JSON is empty or too large.');
        }
        await input.copy('${stage.path}/session.json');
      }
      final manifestFile = File('${stage.path}/session.json');
      const invalidRecipe = FormatException(
        'This file does not contain a valid OCF session recipe. Choose a recipe JSON or session ZIP exported from OCF.',
      );
      final Object? data;
      try {
        data = jsonDecode(await manifestFile.readAsString());
      } on FormatException {
        throw invalidRecipe;
      }
      if (data is! Map<String, Object?>) throw invalidRecipe;
      final recipe = PackRecipe.decode(data);
      final coverMeta = data['artwork'];
      if (data.containsKey('artwork') &&
          (!zip ||
              coverMeta is! Map<String, Object?> ||
              coverMeta['path'] != SessionZip.coverPath ||
              coverMeta['sizeBytes'] is! int ||
              coverMeta['sha256'] is! String)) {
        throw const FormatException('Invalid session cover metadata.');
      }
      final expectedEntries = {
        'session.json',
        ...recipe.included.map((n) => 'media/$n'),
        if (coverMeta != null) SessionZip.coverPath,
      };
      if (entries.length != expectedEntries.length ||
          !entries.containsAll(expectedEntries)) {
        throw const FormatException(
          'Package contents do not match the recipe.',
        );
      }
      Uint8List? cover;
      if (coverMeta is Map<String, Object?>) {
        cover = await File('${stage.path}/${SessionZip.coverPath}')
            .readAsBytes();
        if (cover.length != coverMeta['sizeBytes'] ||
            sha256.convert(cover).toString() != coverMeta['sha256']) {
          throw const FormatException('The session cover failed verification.');
        }
        await verifyPortableArtwork(cover);
      }
      final local = {for (final v in await library.list()) v.key: v};
      final measured = <String, LocalAudio>{};
      for (final item in recipe.media) {
        if (!recipe.included.contains(item.key)) continue;
        final path = '${stage.path}/media/${item.key}';
        final file = File(path);
        if ((await sha256.bind(file.openRead()).first).toString() !=
            item.sha256) {
          throw const FormatException(
            'A packaged recording failed its SHA-256 check.',
          );
        }
        final actualDuration = await Isolate.run(
          () => NativeEngine.fileDuration(path, inspect: true),
        );
        if (!actualDuration.isFinite ||
            actualDuration <= 0 ||
            (actualDuration - item.seconds).abs() > .025) {
          throw const FormatException(
            'A packaged source does not match its measured audio.',
          );
        }
        final actual = recipe.timeline == null
            ? item
            : LocalAudio(
                item.sha256,
                item.extension,
                item.title,
                item.role,
                actualDuration,
                item.note,
              );
        measured[item.key] = actual;
        await File('$path.json')
            .writeAsString(jsonEncode(actual.toJson()), flush: true);
      }
      if (!RealtimeFocusAudio.available.keys.toSet().containsAll(recipe.liveSources)) {
        throw const FormatException('This device cannot generate a required Farfield preset.');
      }
      if (recipe.timeline case final timeline?) {
        // Use current managed timings where available, independent of the
        // supplied JSON. Included inputs have just been independently decoded.
        timeline.resolveDurations({
          ...RealtimeFocusAudio.available,
          for (final item in recipe.media)
            item.key: local[item.key] ?? measured[item.key] ?? item,
        });
      }
      final missing = recipe.media
          .where(
            (row) =>
                !local.containsKey(row.key) &&
                !recipe.included.contains(row.key),
          )
          .toList();
      final digest = (await sha256.bind(input.openRead()).first).toString();
      return PackPreview._(
        recipe,
        recipe.included.length,
        missing,
        cover,
        stage,
        digest,
      );
    } catch (_) {
      await stage.delete(recursive: true);
      rethrow;
    }
  }
}
