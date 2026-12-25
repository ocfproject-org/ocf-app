// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

int frames(num s) => timelineFramesForSeconds(s.toDouble());

void main() {
  final voice = LocalAudio(
    'a' * 64,
    'wav',
    'Synthetic guide',
    MediaRole.narration,
    10,
  );
  final nextVoice = LocalAudio(
    'b' * 64,
    'wav',
    'Synthetic continuation',
    MediaRole.narration,
    5,
  );
  final mixed = LocalAudio(
    'c' * 64,
    'flac',
    'Opaque mixed recording',
    MediaRole.completeRecording,
    60,
  );
  final library = {
    for (final audio in [voice, nextVoice, mixed]) audio.key: audio,
  };

  PreparationPlan silent() => PreparationPlan([
    for (final part in PreparationPart.values)
      PreparationStep(
        part: part,
        option: PreparationOption.full,
        mode: PreparationMode.silent,
        durationFrames: frames(30),
      ),
  ]);

  test('all standard choices use explicit immutable full guided defaults', () {
    final plan = PreparationPlan.full();
    expect(plan.steps.map((s) => s.part.id), [
      'body-comfort',
      'preparation',
      'relaxation',
      'resonant-tuning',
      'energy-ball',
      'focus-ten',
    ]);
    expect(
      plan.steps.every(
        (s) =>
            s.mode == PreparationMode.guided &&
            s.option == PreparationOption.full &&
            s.clips.isEmpty,
      ),
      isTrue,
    );
    expect(() => plan.compile(library), throwsFormatException);
    expect(() => plan.steps.clear(), throwsUnsupportedError);
  });

  test('supports short or reminder and explicit silence without mutating another plan', () {
    final before = silent();
    final after = before
        .withStep(
          PreparationStep(
            part: PreparationPart.relaxation,
            option: PreparationOption.short,
            mode: PreparationMode.silent,
            durationFrames: frames(10),
          ),
        )
        .withStep(
          PreparationStep(
            part: PreparationPart.tuning,
            option: PreparationOption.reminder,
            mode: PreparationMode.guided,
            clips: [PreparationClip(audioKey: voice.key)],
          ),
        );
    expect(before.steps[2].option, PreparationOption.full);
    expect(after.steps[2].option, PreparationOption.short);
    final blocks = after.compile(library);
    expect(blocks.length, 6);
    expect(blocks[2].isSourceFree, true);
    expect(blocks[2].fixedFrames, frames(10));
    expect(blocks[3].voices.single.audioKey, voice.key);
    expect(blocks[3].fixedFrames, frames(10));

    final decoded = PreparationPlan.fromJson(
      jsonDecode(jsonEncode(after.toJson())),
    );
    expect(decoded.toJson(), after.toJson());
    final omitted = after.withStep(
      PreparationStep(
        part: PreparationPart.energyBall,
        option: PreparationOption.off,
        mode: PreparationMode.omitted,
      ),
    );
    expect(omitted.compile(library).length, 5);
    expect(
      () => omitted.compile(
        library,
        requiredGuided: {PreparationPart.energyBall},
      ),
      throwsFormatException,
    );
    expect(
      () =>
          after.compile(library, requiredGuided: {PreparationPart.relaxation}),
      throwsFormatException,
    );
  });

  test('an explicitly selected local narration is measured, never a mixed recording', () {
    PreparationStep step(List<PreparationClip> clips, {int? duration}) =>
        PreparationStep(
          part: PreparationPart.tuning,
          option: PreparationOption.full,
          mode: PreparationMode.guided,
          clips: clips,
          durationFrames: duration,
        );
    final chosen = step([
      PreparationClip(audioKey: voice.key, startFrame: frames(2)),
      PreparationClip(audioKey: nextVoice.key, startFrame: frames(13)),
    ]);
    expect(chosen.compile(library)!.fixedFrames, frames(18));
    expect(chosen.compile(library)!.voices.map((clip) => clip.startFrame), [
      frames(2),
      frames(13),
    ]);
    expect(
      step(chosen.clips, duration: frames(60)).compile(library)!.fixedFrames,
      frames(60),
    );
    expect(
      () => step(chosen.clips, duration: frames(17)).compile(library),
      throwsFormatException,
    );
    expect(
      () => step([PreparationClip(audioKey: mixed.key)]).compile(library),
      throwsFormatException,
    );
    expect(
      () => step(chosen.clips).compile({voice.key: voice}),
      throwsFormatException,
    );
    expect(
      () => step([
        PreparationClip(audioKey: voice.key),
        PreparationClip(audioKey: nextVoice.key, startFrame: frames(4)),
      ]).compile(library),
      throwsFormatException,
    );
  });

  test('shared take reuse requires exact accepted source, locale, wording, and complete order', () {
    final one = personalPrompt(
      resource: 'hplus.shared.resonant-tuning.v3.begin',
      locale: 'en-US',
      sourceRevision: 'd' * 64,
      wording: 'Synthetic beginning',
    );
    final two = personalPrompt(
      resource: 'hplus.shared.resonant-tuning.v3.complete',
      locale: 'en-US',
      sourceRevision: 'e' * 64,
      wording: 'Synthetic completion',
    );
    final changed = personalPrompt(
      resource: one.resource,
      locale: 'fr',
      sourceRevision: one.sourceRevision,
      wording: 'Synthetic beginning',
    );
    PreparationStep step(List<PreparationClip> clips) => PreparationStep(
      part: PreparationPart.tuning,
      option: PreparationOption.full,
      mode: PreparationMode.guided,
      clips: clips,
    );
    final source = step([
      PreparationClip(audioKey: voice.key, sharedPrompt: one),
      PreparationClip(
        audioKey: nextVoice.key,
        startFrame: frames(10),
        sharedPrompt: two,
      ),
    ]);
    final binding = SharedPreparationBindings(
      expected: {
        source.selection: [one, two],
      },
      accepted: {one: voice.key, two: nextVoice.key},
    );
    expect(source.compile(library, shared: binding)!.fixedFrames, frames(15));
    expect(() => source.compile(library), throwsFormatException);
    expect(
      () => step([source.clips.first]).compile(library, shared: binding),
      throwsFormatException,
    );
    expect(
      () =>
          step(source.clips.reversed.toList())
              .compile(library, shared: binding),
      throwsFormatException,
    );
    expect(
      () => source.compile(
        library,
        shared: SharedPreparationBindings(
          expected: {
            source.selection: [changed, two],
          },
          accepted: {changed: voice.key, two: nextVoice.key},
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => source.compile(
        library,
        shared: SharedPreparationBindings(
          expected: {
            source.selection: [one, two],
          },
          accepted: {one: mixed.key, two: nextVoice.key},
        ),
      ),
      throwsFormatException,
    );
    expect(
      () =>
          step([source.clips.first, PreparationClip(audioKey: nextVoice.key)]),
      throwsFormatException,
    );
    expect(PreparationStep.fromJson(source.toJson()).toJson(), source.toJson());
  });

  test(
    'rejects inconsistent component choice, omission, duration or identity',
    () {
      expect(
        () => PreparationStep(
          part: PreparationPart.box,
          option: PreparationOption.short,
          mode: PreparationMode.guided,
        ),
        throwsFormatException,
      );
      expect(
        () => PreparationStep(
          part: PreparationPart.box,
          option: PreparationOption.off,
          mode: PreparationMode.silent,
          durationFrames: frames(5),
        ),
        throwsFormatException,
      );
      expect(
        () => PreparationStep(
          part: PreparationPart.box,
          option: PreparationOption.full,
          mode: PreparationMode.silent,
        ),
        throwsFormatException,
      );
      expect(
        () => PreparationClip(audioKey: 'path/file.wav'),
        throwsFormatException,
      );
      expect(
        () => PreparationPlan(silent().steps.reversed.toList()),
        throwsFormatException,
      );
      expect(
        () => PreparationPlan.fromJson({
          ...silent().toJson(),
          'schemaVersion': 2,
        }),
        throwsFormatException,
      );
    },
  );
}
