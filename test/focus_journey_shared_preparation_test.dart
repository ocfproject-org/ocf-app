// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/focus_journey_shared_preparation.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

int f(int seconds) => seconds * timelineRate;
PreparationSelection full(PreparationPart part) =>
    (part: part, option: PreparationOption.full);

class _ExactBundle extends CachingAssetBundle {
  _ExactBundle(this.path, this.bytes);
  final String path;
  final Uint8List bytes;
  @override
  Future<ByteData> load(String key) async {
    if (key != path) throw const FormatException('Unexpected path.');
    return ByteData.sublistView(bytes);
  }
}

void main() {
  final timing = File('assets/personal/en-US.json').readAsStringSync();
  final catalog = PersonalFunctionCatalog.decode(timing);
  final parts = [
    PreparationPart.comfort,
    PreparationPart.box,
    PreparationPart.relaxation,
    PreparationPart.tuning,
    PreparationPart.focusTen,
  ];
  FocusJourneySharedPreparation resolver(
    PersonalFunctionCatalog active,
    String locale,
  ) => FocusJourneySharedPreparation(
    timingSource: timing,
    active: active,
    locale: locale,
  );

  ({Map<TakePrompt, AcceptedTake> takes, Map<String, LocalAudio> media})
  accepted(FocusJourneySharedPreparation shared) {
    final takes = <TakePrompt, AcceptedTake>{};
    final media = <String, LocalAudio>{};
    for (final part in parts) {
      for (final prompt
          in shared.prompts(full(part)) ?? <PersonalPromptRow>[]) {
        // Synthetic accepted identities with measured 1-second durations,
        // not audio generation or a claim about these recordings.
        final key = sha256
            .convert(utf8.encode(prompt.identity().toString()))
            .toString();
        final item = LocalAudio(
          key,
          'wav',
          'Synthetic take',
          MediaRole.narration,
          1,
        );
        takes[prompt.identity()] = (audio: item.key, wording: null);
        media[item.key] = item;
      }
    }
    return (takes: takes, media: media);
  }

  test(
    'neutral full options resolve only exact bundled non-function prompts',
    () {
      expect(
        sha256.convert(utf8.encode(timing)).toString(),
        regularEnglishAssets['assets/personal/en-US.json'],
      );
      final shared = resolver(catalog, 'en-US');
      for (final part in parts) {
        final prompts = shared.prompts(full(part))!;
        expect(prompts, isNotEmpty);
        expect(
          prompts.every(
            (p) =>
                p.locale == 'en-US' &&
                (p.key.startsWith('hplus.shared.') ||
                    p.key.startsWith('hplus.optional.')),
          ),
          true,
        );
      }
      for (final part in PreparationPart.values) {
        for (final option in part.options.where(
          (o) => o != PreparationOption.full,
        )) {
          expect(shared.supports((part: part, option: option)), false);
        }
      }
      expect(shared.supports(full(PreparationPart.energyBall)), false);
      expect(
        resolver(catalog, 'fr').supports(full(PreparationPart.comfort)),
        false,
      );
    },
  );

  test('honors exact authored pauses and splits full relaxation and Focus 10 with no drift', () {
    final shared = resolver(catalog, 'en-US');
    final inputs = accepted(shared);
    final bindings = shared.bindings(inputs.takes, inputs.media);
    final comfort = shared.readyStep(
      full(PreparationPart.comfort),
      inputs.takes,
      inputs.media,
    )!;
    final box = shared.readyStep(
      full(PreparationPart.box),
      inputs.takes,
      inputs.media,
    )!;
    final relaxation = shared.readyStep(
      full(PreparationPart.relaxation),
      inputs.takes,
      inputs.media,
    )!;
    final tuning = shared.readyStep(
      full(PreparationPart.tuning),
      inputs.takes,
      inputs.media,
    )!;
    final focus = shared.readyStep(
      full(PreparationPart.focusTen),
      inputs.takes,
      inputs.media,
    )!;
    expect(comfort.durationFrames, isNull);
    expect(comfort.fittedDurationFrames(inputs.media, shared: bindings), f(21));
    expect(box.clips.map((c) => c.startFrame), [0, f(6), f(27)]);
    expect(box.durationFrames, isNull);
    expect(box.fittedDurationFrames(inputs.media, shared: bindings), f(36));
    expect(relaxation.clips, hasLength(11));
    expect(relaxation.durationFrames, isNull);
    expect(
      relaxation.fittedDurationFrames(inputs.media, shared: bindings),
      f(76),
    );
    expect(tuning.clips.map((c) => c.startFrame), [0, f(121)]);
    expect(tuning.durationFrames, isNull);
    expect(tuning.fittedDurationFrames(inputs.media, shared: bindings), f(125));
    expect(focus.clips, hasLength(12));
    expect(focus.durationFrames, isNull);
    expect(focus.fittedDurationFrames(inputs.media, shared: bindings), f(96));
    for (final step in [relaxation, focus]) {
      final blocks = step.compileBlocks(inputs.media, shared: bindings);
      expect(blocks, hasLength(2));
      expect(blocks.first.voices, hasLength(8));
      var cursor = 0;
      final starts = <int>[];
      final keys = <String>[];
      for (final block in blocks) {
        for (final clip in block.voices) {
          starts.add(cursor + clip.startFrame);
          keys.add(clip.audioKey);
        }
        cursor += block.resolveFrames(inputs.media);
      }
      expect(starts, step.clips.map((c) => c.startFrame));
      expect(keys, step.clips.map((c) => c.audioKey));
      expect(cursor, step.fittedDurationFrames(inputs.media, shared: bindings));
      expect(
        PreparationStep.fromJson(step.toJson()).clips.length,
        step.clips.length,
      );
    }
    final modified = PreparationStep(
      part: box.part,
      option: box.option,
      mode: box.mode,
      durationFrames: box.durationFrames,
      clips: [
        box.clips.first,
        PreparationClip(
          audioKey: box.clips[1].audioKey,
          startFrame: box.clips[1].startFrame + 10,
          sharedPrompt: box.clips[1].sharedPrompt,
        ),
        box.clips.last,
      ],
    );
    expect(
      () => modified.compileBlocks(inputs.media, shared: bindings),
      throwsFormatException,
    );
    final shortened = PreparationStep(
      part: box.part,
      option: box.option,
      mode: box.mode,
      durationFrames: f(35),
      clips: box.clips,
    );
    expect(
      () => shortened.compileBlocks(inputs.media, shared: bindings),
      throwsFormatException,
    );
    final without = {...inputs.takes}..remove(box.clips.last.sharedPrompt);
    expect(
      shared.readyStep(full(PreparationPart.box), without, inputs.media),
      isNull,
    );
    expect(
      () => box.compileBlocks(
        inputs.media,
        shared: shared.bindings(without, inputs.media),
      ),
      throwsFormatException,
    );
  });

  final fixtures = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'];
  test('exact staged ES/PT-BR/FR recording projections authorize only matching localized takes', () async {
    for (final locale in regularLocaleTags) {
      final path = 'assets/personal/provisional/$locale.json';
      final bytes = File('$fixtures/$path').readAsBytesSync();
      expect(sha256.convert(bytes).toString(), regularLocalizedAssets[path]);
      final loader = PersonalDraftLoader(
        receipts: {
          locale: (
            sha256: regularLocalizedAssets[path]!,
            coreRevision: regularLocaleCoreRevision(locale),
          ),
        },
        bundle: _ExactBundle(path, bytes),
      );
      final active = await loadPersonalRecordingCatalog(
        catalog,
        locale: locale,
        loader: loader,
      );
      final shared = resolver(active, locale);
      for (final part in parts) {
        expect(shared.prompts(full(part)), isNotEmpty, reason: '$locale $part');
        expect(
          shared
              .prompts(full(part))!
              .every((prompt) => prompt.locale == locale),
          true,
        );
      }
      final inputs = accepted(shared);
      expect(
        shared.readyStep(
          full(PreparationPart.focusTen),
          inputs.takes,
          inputs.media,
        ),
        isNotNull,
      );
      final english = accepted(resolver(catalog, 'en-US'));
      expect(
        shared.readyStep(
          full(PreparationPart.focusTen),
          english.takes,
          english.media,
        ),
        isNull,
      );
      expect(shared.supports(full(PreparationPart.energyBall)), false);
    }
  }, skip: fixtures == null);
}
