// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

int frames(num seconds) => timelineFramesForSeconds(seconds.toDouble());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FocusJourneyBedCatalog catalog;
  late Map<String, LocalAudio> media;

  final narration = LocalAudio(
    'a' * 64,
    'wav',
    'Synthetic guide',
    MediaRole.narration,
    20,
    'Private note',
    '/private/path',
  );
  final custom = LocalAudio(
    'b' * 64,
    'flac',
    'User-owned bed',
    MediaRole.signalBed,
    60,
  );
  final mixed = LocalAudio(
    'c' * 64,
    'wav',
    'Mixed recording',
    MediaRole.completeRecording,
    60,
  );

  setUpAll(() async {
    final beds = await loadTimelineFocusBeds();
    catalog = FocusJourneyBedCatalog(beds);
    // Synthetic metadata, no actual media loading, networking or rendering.
    media = {
      for (final bed in beds)
        bed.key: LocalAudio(
          bed.sha,
          'flac',
          bed.title,
          MediaRole.signalBed,
          bed.seconds.toDouble(),
        ),
      for (final audio in [narration, custom, mixed]) audio.key: audio,
    };
  });

  PreparationPlan guided() => PreparationPlan([
    for (final part in PreparationPart.values)
      PreparationStep(
        part: part,
        option: PreparationOption.full,
        mode: PreparationMode.guided,
        clips: [PreparationClip(audioKey: narration.key)],
        durationFrames: frames(30),
      ),
  ]);

  PreparationPlan omitted() => PreparationPlan([
    for (final part in PreparationPart.values)
      PreparationStep(
        part: part,
        option: PreparationOption.off,
        mode: PreparationMode.omitted,
      ),
  ]);

  FocusJourneyHold hold(int level, {bool sweep = false, int? duration}) =>
      FocusJourneyHold(
        level: level,
        durationFrames: duration ?? frames(60),
        bed: catalog.preferred(level),
        sweepToNext: sweep,
      );

  test('actual pinned MSS catalog identities survive renamed Library entries without guessing', () {
    for (final (level, sha) in const [
      (10, '1bbb9e8576f2a7e09ddc305a77469294481c26b02a0148be75387b960911635d'),
      (12, '557c1d28abe405c31352fdf1919bf0523d7cdfe1b7d8cf269bc26f945e5a3aaf'),
      (15, 'c9e236a828b7c2fc56a7150c7ef0c35b2c20005bd5efb7075091fb4fd653af85'),
    ]) {
      final pinned = catalog.choicesFor(level).singleWhere((x) => x.sha == sha);
      final renamed = LocalAudio(
        sha,
        'flac',
        'Renamed local title',
        MediaRole.signalBed,
        pinned.seconds.toDouble(),
      );
      expect(catalog.matchingInstalledPreset(renamed), pinned);
      expect(
        catalog.matchingInstalledPreset(
          LocalAudio(
            'd' * 64,
            'flac',
            pinned.title,
            MediaRole.signalBed,
            pinned.seconds.toDouble(),
          ),
        ),
        isNull,
      );
    }
  });

  test('new preparation chooses the only exact installed Focus 10 preset if the numbered bed is not local', () {
    final mss = catalog.choicesFor(10).singleWhere((b) => b.preset != null);
    final standard = catalog.preferred(10)!;
    final variantOnly = {mss.key: media[mss.key]!};
    final variantDraft = FocusJourneyDraft.starter(title:'Variant', target:10, catalog:catalog, availableAudio:variantOnly);
    expect(variantDraft.preparationBeds.values.every((b)=>b.level==10 && b.bed.audioKey==mss.key),isTrue);
    expect(catalog.preferredPreparation({...variantOnly, standard.audioKey:media[standard.audioKey]!})!.audioKey, standard.audioKey);
    expect(catalog.preferredPreparation({})!.audioKey, standard.audioKey);
    final level12 = catalog.preferred(12)!;
    expect(catalog.preferredPreparation({level12.audioKey:media[level12.audioKey]!})!.audioKey, standard.audioKey);
  });

  test('guided preparation beds preserve level, narration, timing and portable session', () {
    final legacy = FocusJourneyDraft(
      title: 'Legacy voice only',
      preparation: guided(),
      holds: [hold(10)],
    );
    expect(
      legacy
          .compile(catalog: catalog, library: media)
          .timeline
          .blocks
          .first
          .bedKey,
      isNull,
    );
    final draft = FocusJourneyDraft(
      title: 'Explicit preparation beds',
      preparation: guided(),
      holds: [hold(10)],
      preparationBeds: {
        PreparationPart.comfort: JourneyPreparationBed(
          bed: catalog.preferred(10)!,
          level: 10,
          gain: .25,
        ),
        PreparationPart.focusTen: JourneyPreparationBed(
          bed: catalog.preferred(10)!,
          level: 10,
        ),
        PreparationPart.box: JourneyPreparationBed(
          bed: JourneyBedReference(
            audioKey: custom.key,
            origin: JourneyBedOrigin.local,
          ),
        ),
      },
    );
    final restored = FocusJourneyDraft.decode(draft.encode());
    expect(restored.encode(), draft.encode());
    expect(restored.requiredCapabilities, [
      'ocf.focus-journey.preparation-beds.v1',
    ]);
    final compiled = restored.compile(catalog: catalog, library: media);
    final legacyBlocks = legacy
        .compile(catalog: catalog, library: media)
        .timeline
        .blocks;
    final blocks = compiled.timeline.blocks;
    expect(blocks[0].bedKey, catalog.preferred(10)!.audioKey);
    expect(blocks[0].focusLevel, 10);
    expect(blocks[0].bedGain, .25);
    expect(blocks[1].bedKey, custom.key);
    expect(blocks[1].focusLevel, isNull);
    expect(blocks[2].bedKey, isNull);
    expect(blocks[5].focusLevel, 10);
    for (var i = 0; i < blocks.length; i++) {
      expect(
        blocks[i].voices.map((v) => v.toJson()),
        legacyBlocks[i].voices.map((v) => v.toJson()),
      );
      expect(blocks[i].fixedFrames, legacyBlocks[i].fixedFrames);
      expect(blocks[i].sweepToNext, isFalse);
    }
    expect(
      PackRecipe.decode(compiled.playbackRecipe().encode()).timeline!.toJson(),
      compiled.timeline.toJson(),
    );
    expect(
      () => FocusJourneyDraft(
        title: 'Silent',
        preparation: omitted(),
        holds: [hold(10)],
        preparationBeds: draft.preparationBeds,
      ),
      throwsFormatException,
    );
    expect(
      () => restored.compile(
        catalog: catalog,
        library: Map.of(media)..remove(custom.key),
      ),
      throwsFormatException,
    );
    expect(
      () => JourneyPreparationBed(
        bed: JourneyBedReference(
          audioKey: custom.key,
          origin: JourneyBedOrigin.local,
        ),
        level: 10,
      ),
      throwsFormatException,
    );
  });

  test(
    'split Focus 10 entry retains bed and exact Focus level on every block',
    () {
      final plan = guided().withStep(
        PreparationStep(
          part: PreparationPart.focusTen,
          option: PreparationOption.full,
          mode: PreparationMode.guided,
          durationFrames: frames(210),
          clips: [
            for (var i = 0; i < timelineMaxVoices + 2; i++)
              PreparationClip(
                audioKey: narration.key,
                startFrame: frames(i * 21),
              ),
          ],
        ),
      );
      final draft = FocusJourneyDraft(
        title: 'Split Focus entry',
        preparation: plan,
        preparationBeds: {
          PreparationPart.focusTen: JourneyPreparationBed(
            bed: catalog.preferred(10)!,
            level: 10,
            gain: .4,
          ),
        },
        holds: [hold(10), hold(12), hold(15)],
      );
      final compiled = FocusJourneyDraft.decode(draft.encode())
          .compile(catalog: catalog, library: media);
      final entry = compiled.timeline.blocks
          .where((b) => b.title == PreparationPart.focusTen.label)
          .toList();
      expect(entry, hasLength(2));
      expect(entry.map((b) => b.focusLevel), [10, 10]);
      expect(entry.map((b) => b.bedKey), [
        catalog.preferred(10)!.audioKey,
        catalog.preferred(10)!.audioKey,
      ]);
      expect(entry.map((b) => b.bedGain), [.4, .4]);
      expect(entry.map((b) => b.voices.length), [8, 2]);
      expect(entry.map((b) => b.fixedFrames), [frames(168), frames(42)]);
      expect(compiled.timeline.blocks.skip(7).map((b) => b.focusLevel), [
        10,
        12,
        15,
      ]);
      expect(
        PackRecipe.decode(compiled.playbackRecipe().encode()).timeline!
            .toJson(),
        compiled.timeline.toJson(),
      );
    },
  );

  test('continuous custom background is exclusive, exact, portable and fails closed', () {
    final prep = guided().withStep(
      PreparationStep(
        part: PreparationPart.box,
        option: PreparationOption.full,
        mode: PreparationMode.silent,
        durationFrames: frames(8),
      ),
    );
    final old = FocusJourneyDraft(
      title: 'Legacy',
      preparation: prep,
      holds: [hold(10)],
    );
    expect(old.toJson().containsKey('backgroundAudioKey'), isFalse);
    expect(FocusJourneyDraft.decode(old.encode()).encode(), old.encode());
    final draft = FocusJourneyDraft(
      title: 'Custom continuous',
      preparation: prep,
      preparationBeds: {
        PreparationPart.comfort: JourneyPreparationBed(
          bed: catalog.preferred(10)!,
          level: 10,
        ),
      },
      holds: [hold(10)],
      backgroundAudioKey: custom.key,
    );
    expect(draft.sources, {
      narration.key,
      custom.key,
      catalog.preferred(10)!.audioKey,
    });
    expect(draft.requiredCapabilities, [
      'ocf.focus-journey.preparation-beds.v1',
      'ocf.timeline.custom-background.v1',
    ]);
    final restored = FocusJourneyDraft.decode(draft.encode());
    expect(restored.encode(), draft.encode());
    final compiled = restored.compile(catalog: catalog, library: media);
    expect(compiled.timeline.backgroundAudioKey, custom.key);
    expect(compiled.timeline.background, isNull);
    expect(compiled.timeline.blocks[1].isSourceFree, isTrue);
    expect(compiled.timeline.blocks[1].fixedFrames, frames(8));
    expect(compiled.timeline.sources, draft.sources);
    expect(
      PackRecipe.decode(compiled.playbackRecipe().encode()).timeline!.toJson(),
      compiled.timeline.toJson(),
    );
    expect(
      () => restored.compile(
        catalog: catalog,
        library: Map.of(media)..remove(custom.key),
      ),
      throwsFormatException,
    );
    expect(
      () => FocusJourneyDraft(
        title: 'Wrong role',
        preparation: prep,
        holds: [hold(10)],
        backgroundAudioKey: mixed.key,
      ).compile(catalog: catalog, library: media),
      throwsFormatException,
    );
    expect(
      () => FocusJourneyDraft(
        title: 'Conflict',
        preparation: prep,
        holds: [hold(10)],
        backgroundAudioKey: custom.key,
        background: TimelineBackground.pink,
      ),
      throwsFormatException,
    );
    expect(
      () => FocusJourneyDraft.fromJson({
        ...draft.toJson(),
        'requiredCapabilities': ['ocf.focus-journey.preparation-beds.v1'],
      }),
      throwsFormatException,
    );
  });

  test('experimental preparation preset requires explicit acknowledgement, never a verified Focus label', () {
    final experimental = catalog
        .choicesFor(11)
        .singleWhere(FocusJourneyBedCatalog.isExperimental);
    FocusJourneyDraft draft(bool acknowledged) => FocusJourneyDraft(
      title: 'Experimental preparation',
      preparation: guided(),
      preparationBeds: {
        PreparationPart.comfort: JourneyPreparationBed(
          level: 11,
          bed: JourneyBedReference(
            audioKey: experimental.key,
            origin: JourneyBedOrigin.catalog,
            acknowledgeExperimental: acknowledged,
          ),
        ),
      },
      holds: [hold(10)],
    );
    expect(
      () => draft(false).compile(catalog: catalog, library: media),
      throwsFormatException,
    );
    final compiled = draft(true).compile(catalog: catalog, library: media);
    expect(compiled.timeline.blocks.first.bedKey, experimental.key);
    expect(compiled.timeline.blocks.first.focusLevel, isNull);
    expect(compiled.timeline.blocks.first.sweepToNext, isFalse);
  });

  test(
    'uses exact bundled numbered and derivative catalog, not assumed levels',
    () {
      expect(catalog.availableLevels, {10, 11, 12, 15, 21});
      expect(catalog.choicesFor(18), isEmpty);
      expect(catalog.preferred(18), isNull);
      expect(catalog.preferred(20), isNull);
      expect(catalog.choicesFor(11).length, 3);
      expect(catalog.choicesFor(15).map((b) => b.preset?.id), [
        null,
        'focus-15-mss',
      ]);
      expect(suggestedFocusProgression(18), [10, 12, 15, 18]);
    },
  );

  test(
    'v1 recipe stays exact and v2 gates new ambience and natural end fade',
    () {
      final base = FocusJourneyDraft(
        title: 'Legacy editable',
        preparation: omitted(),
        holds: [hold(10, duration: frames(10))],
        background: TimelineBackground.rain,
      );
      final oldJson = base.toJson();
      expect(oldJson['schemaVersion'], 1);
      expect(oldJson.containsKey('requiredCapabilities'), isFalse);
      expect(oldJson.containsKey('endFadeFrames'), isFalse);
      expect(FocusJourneyDraft.decode(base.encode()).encode(), base.encode());
      for (final background in [
        TimelineBackground.sweepingPink,
        TimelineBackground.rainFieldV1,
        TimelineBackground.oceanFieldV1,
        TimelineBackground.seaFieldV1,
      ]) {
        final cap = background == TimelineBackground.sweepingPink
            ? 'ocf.background.stereo-sweeping-pink.v1'
            : 'ocf.background.field-recordings.v1';
        expect(
          () => FocusJourneyDraft.fromJson({
            ...oldJson,
            'background': background.name,
          }),
          throwsFormatException,
        );
        final updated = FocusJourneyDraft(
          title: base.title,
          preparation: base.preparation,
          holds: base.holds,
          background: background,
          endFadeFrames: frames(2),
        );
        final json = updated.toJson();
        expect(json['schemaVersion'], 2);
        expect(json['requiredCapabilities'], ['ocf.timeline.end-fade.v1', cap]);
        expect(
          FocusJourneyDraft.decode(updated.encode()).encode(),
          updated.encode(),
        );
        expect(
          () => FocusJourneyDraft.fromJson({...json, 'schemaVersion': 1}),
          throwsFormatException,
        );
        expect(
          () => FocusJourneyDraft.fromJson({
            ...json,
            'requiredCapabilities': [cap],
          }),
          throwsFormatException,
        );
        expect(
          () => FocusJourneyDraft.fromJson({
            ...json,
            'requiredCapabilities': [...updated.requiredCapabilities, cap],
          }),
          throwsFormatException,
        );
        expect(
          () => FocusJourneyDraft.fromJson({...json, 'endFadeFrames': null}),
          throwsFormatException,
        );
        final compiled = updated.compile(catalog: catalog, library: media);
        final packed = compiled.playbackRecipe().encode();
        expect(
          packed['requiredCapabilities'],
          containsAll(['ocf.timeline.end-fade.v1', cap]),
        );
        final restored = PackRecipe.decode(packed).timeline!;
        expect(restored.background, background);
        expect(restored.endFadeFrames, frames(2));
        expect(
          restored.toJson()['schemaVersion'],
          background.isFieldRecording ? 13 : 12,
        );
      }
      final fadeOnly = FocusJourneyDraft(
        title: 'Fade',
        preparation: omitted(),
        holds: [hold(10, duration: frames(10))],
        endFadeFrames: frames(2),
      );
      expect(fadeOnly.toJson()['requiredCapabilities'], [
        'ocf.timeline.end-fade.v1',
      ]);
      expect(
        fadeOnly
            .compile(catalog: catalog, library: media)
            .timeline
            .toJson()['schemaVersion'],
        11,
      );
      expect(
        () => FocusJourneyDraft(
          title: 'Invalid',
          preparation: omitted(),
          holds: [hold(10)],
          endFadeFrames: 1,
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'full default remains guided and unresolved rather than playing silence',
    () {
      final draft = FocusJourneyDraft.starter(
        title: 'Practice',
        target: 18,
        catalog: catalog,
      );
      expect(
        draft.preparation.steps.map((s) => s.part),
        PreparationPart.values,
      );
      expect(
        draft.preparation.steps.every(
          (s) =>
              s.option == PreparationOption.full &&
              s.mode == PreparationMode.guided,
        ),
        true,
      );
      expect(draft.preparationBeds.keys, unorderedEquals(PreparationPart.values));
      expect(draft.preparationBeds.values.every((entry) => entry.level == 10 && entry.bed.audioKey == catalog.preferred(10)!.audioKey), isTrue);
      final restored = FocusJourneyDraft.decode(draft.encode());
      expect(restored.preparationBeds.values.every((entry) => entry.level == 10 && entry.bed.audioKey == catalog.preferred(10)!.audioKey), isTrue);
      final readyWithBeds = FocusJourneyDraft(title: 'Ready', preparation: guided(), preparationBeds: restored.preparationBeds, holds: [hold(10)]);
      final compiled = readyWithBeds.compile(catalog: catalog, library: media);
      for (final block in compiled.timeline.blocks.take(PreparationPart.values.length)) {
        expect(block.bedKey, catalog.preferred(10)!.audioKey);
        expect(block.focusLevel, 10);
        expect(block.loopBed, isTrue);
      }
      expect(FocusJourneyDraft(title: 'Existing', preparation: guided(), holds: [hold(10)]).preparationBeds, isEmpty);
      expect(draft.holds.map((h) => h.level), [10, 12, 15, 18]);
      expect(draft.holds.last.bed, isNull);
      expect(
        () => draft.compile(catalog: catalog, library: media),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('guided narration'),
          ),
        ),
      );
      final ready = FocusJourneyDraft(
        title: draft.title,
        preparation: guided(),
        holds: draft.holds,
      );
      expect(
        () => ready.compile(catalog: catalog, library: media),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Focus 18'),
          ),
        ),
      );
    },
  );

  test('compiles full guided prep before editable unguided holds and native transitions', () {
    final draft = FocusJourneyDraft(
      title: 'My journey',
      preparation: guided(),
      holds: [hold(10, sweep: true), hold(12), hold(15), hold(12), hold(10)],
      ending: TimelineEnding.wakingC1,
      wakingTailFrames: frames(8),
      background: TimelineBackground.rain,
      transitionCue: TimelineTransitionCue.chime,
      bedTransitionFrames: frames(2),
      limitFrames: frames(470),
    );
    final result = draft.compile(catalog: catalog, library: media);
    expect(result.timeline.blocks.length, 11);
    expect(
      result.timeline.blocks.take(6).every((b) => b.voices.length == 1),
      true,
    );
    expect(result.timeline.blocks.skip(6).map((b) => b.focusLevel), [
      10,
      12,
      15,
      12,
      10,
    ]);
    expect(
      result.timeline.blocks
          .skip(6)
          .every((b) => b.voices.isEmpty && b.loopBed),
      true,
    );
    expect(result.intervals[6].startFrame, frames(180));
    expect(result.intervals.last.endFrame, frames(480));
    expect(result.stopFrame, frames(470));
    expect(result.sweeps, [(start: frames(210), upward: true)]);
    expect(result.timeline.resolveWakingWindows(result.durations), [
      (start: frames(462), end: frames(470)),
    ]);
    expect(result.timeline.templateOrigin, isNull);
    expect(result.timeline.practicedFunctionId, isNull);
    expect(result.timeline.background, TimelineBackground.rain);
    expect(result.timeline.transitionCue, TimelineTransitionCue.chime);
    expect(result.timeline.bedTransitionFrames, frames(2));

    final restored = FocusJourneyDraft.decode(draft.encode());
    expect(restored.toJson(), draft.toJson());
    expect(
      restored.compile(catalog: catalog, library: media).timeline.toJson(),
      result.timeline.toJson(),
    );

    final pack = result.playbackRecipe();
    expect(pack.included, isEmpty);
    expect(
      pack.media.every((m) => m.note == null && m.managedPath == null),
      true,
    );
    expect(jsonEncode(pack.encode()), isNot(contains('/private/path')));
    final imported = PackRecipe.decode(pack.encode());
    expect(imported.timeline!.toJson(), result.timeline.toJson());
    expect(imported.timeline!.resolveDurations(media), result.durations);
    expect(result.playbackRecipe(includedMedia: {narration.key}).included, {
      narration.key,
    });
    expect(
      () => result.playbackRecipe(includedMedia: {mixed.key}),
      throwsFormatException,
    );
  });

  test('does not substitute missing or wrong-level pinned media', () {
    final missing = FocusJourneyDraft(
      title: 'Missing',
      preparation: omitted(),
      holds: [hold(12)],
    );
    expect(
      () => missing.compile(catalog: catalog, library: {}),
      throwsFormatException,
    );
    final wrong = FocusJourneyDraft(
      title: 'Wrong',
      preparation: omitted(),
      holds: [
        FocusJourneyHold(
          level: 18,
          durationFrames: frames(60),
          bed: catalog.preferred(15),
        ),
      ],
    );
    expect(
      () => wrong.compile(catalog: catalog, library: media),
      throwsFormatException,
    );
  });

  test('explicit local bed at an unavailable level stays separate from verified sweep metadata', () {
    final local = FocusJourneyHold(
      level: 18,
      durationFrames: frames(90),
      bed: JourneyBedReference(
        audioKey: custom.key,
        origin: JourneyBedOrigin.local,
      ),
    );
    final draft = FocusJourneyDraft(
      title: 'Local 18',
      preparation: omitted(),
      holds: [hold(10), local],
    );
    final timeline = draft.compile(catalog: catalog, library: media).timeline;
    expect(timeline.blocks.last.title, 'Focus 18 · User-selected bed');
    expect(timeline.blocks.last.bedKey, custom.key);
    expect(timeline.blocks.last.focusLevel, isNull);
    expect(timeline.blocks.last.sweepToNext, false);
    final sweep = FocusJourneyDraft(
      title: 'User sweep',
      preparation: omitted(),
      holds: [hold(10, sweep: true), local],
    );
    final user = sweep.compile(catalog: catalog, library: media);
    expect(user.timeline.blocks.first.userSweepDirection, UserStereoSweep.up);
    expect(user.timeline.blocks.first.sweepToNext, false);
    expect(user.timeline.blocks.last.focusLevel, isNull);
    expect(user.sweeps, [(start: frames(30), upward: true)]);
    final json = user.timeline.toJson();
    expect(json['schemaVersion'], 16);
    expect(
      SessionTimeline.fromJson(json).blocks.first.userSweepDirection,
      UserStereoSweep.up,
    );
    expect(
      () => SessionTimeline.fromJson({...json, 'schemaVersion': 13}),
      throwsFormatException,
    );
    final badRole = FocusJourneyDraft(
      title: 'Invalid role',
      preparation: omitted(),
      holds: [
        FocusJourneyHold(
          level: 18,
          durationFrames: frames(90),
          bed: JourneyBedReference(
            audioKey: mixed.key,
            origin: JourneyBedOrigin.local,
          ),
        ),
      ],
    );
    expect(
      () => badRole.compile(catalog: catalog, library: media),
      throwsFormatException,
    );
  });

  test('requires acknowledgement of explicit experimental variant and allows user motion', () {
    final older = catalog
        .choicesFor(11)
        .firstWhere(FocusJourneyBedCatalog.isExperimental);
    FocusJourneyDraft draft(bool acknowledge, {bool sweep = false}) =>
        FocusJourneyDraft(
          title: 'Variant',
          preparation: omitted(),
          holds: [
            FocusJourneyHold(
              level: 11,
              durationFrames: frames(60),
              sweepToNext: sweep,
              bed: JourneyBedReference(
                audioKey: older.key,
                origin: JourneyBedOrigin.catalog,
                acknowledgeExperimental: acknowledge,
              ),
            ),
            hold(12),
          ],
        );
    expect(
      () => draft(false).compile(catalog: catalog, library: media),
      throwsFormatException,
    );
    final compiled = draft(true).compile(catalog: catalog, library: media);
    expect(compiled.timeline.blocks.first.bedKey, older.key);
    expect(compiled.timeline.blocks.first.focusLevel, isNull);
    final user = draft(
      true,
      sweep: true,
    ).compile(catalog: catalog, library: media);
    expect(user.timeline.blocks.first.userSweepDirection, UserStereoSweep.up);
  });

  test('Focus 20 is an explicit sleep hold without inferred bed or sweep', () {
    final sleep = FocusJourneyHold(level: 20, durationFrames: frames(60));
    final draft = FocusJourneyDraft(
      title: 'Sleep',
      preparation: omitted(),
      holds: [hold(10), sleep],
      ending: TimelineEnding.leaveAsleep,
    );
    final timeline = draft.compile(catalog: catalog, library: media).timeline;
    expect(timeline.blocks.last.focusLevel, 20);
    expect(timeline.blocks.last.isSourceFree, true);
    expect(timeline.ending, TimelineEnding.leaveAsleep);
    expect(
      () => FocusJourneyHold(
        level: 20,
        durationFrames: frames(60),
        bed: catalog.preferred(10),
      ),
      throwsFormatException,
    );
    final user = FocusJourneyDraft(
      title: 'Sleep motion',
      preparation: omitted(),
      holds: [
        FocusJourneyHold(
          level: 20,
          durationFrames: frames(60),
          sweepToNext: true,
        ),
        hold(10),
      ],
    ).compile(catalog: catalog, library: media);
    expect(user.timeline.blocks.first.userSweepDirection, UserStereoSweep.down);
    final invalid = FocusJourneyDraft(
      title: 'Wake',
      preparation: omitted(),
      holds: [hold(10), sleep],
      ending: TimelineEnding.wakingC1,
      wakingTailFrames: frames(5),
    );
    expect(
      () => invalid.compile(catalog: catalog, library: media),
      throwsFormatException,
    );
  });

  test('respects existing timeline sweep and overall cap validation', () {
    final invalid = FocusJourneyDraft(
      title: 'Short sweep',
      preparation: omitted(),
      holds: [
        hold(10, sweep: true, duration: frames(10)),
        hold(12),
      ],
    );
    expect(
      () => invalid.compile(catalog: catalog, library: media),
      throwsFormatException,
    );
    final cap = FocusJourneyDraft(
      title: 'Short cap',
      preparation: guided(),
      holds: [hold(10), hold(12)],
      limitFrames: frames(190),
    );
    expect(
      () => cap.compile(catalog: catalog, library: media),
      throwsFormatException,
    );
  });

  test(
    'strict editable recipe rejects future format and arbitrary metadata',
    () {
      final draft = FocusJourneyDraft.starter(
        title: 'Practice',
        target: 12,
        catalog: catalog,
      );
      expect(
        () =>
            FocusJourneyDraft.fromJson({...draft.toJson(), 'schemaVersion': 99}),
        throwsFormatException,
      );
      expect(
        () => FocusJourneyDraft.fromJson({
          ...draft.toJson(),
          'script': 'untrusted',
        }),
        throwsFormatException,
      );
      final holds = (draft.toJson()['holds'] as List)
          .cast<Map<String, Object?>>();
      final bed = (holds.first['bed']! as Map<String, Object?>);
      expect(
        () => FocusJourneyDraft.fromJson({
          ...draft.toJson(),
          'holds': [
            {
              ...holds.first,
              'bed': {...bed, 'audioKey': '/some/path'},
            },
            ...holds.skip(1),
          ],
        }),
        throwsFormatException,
      );
    },
  );
}
