// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/journey_narration.dart';
import 'package:ocf_preview/template_preparation.dart';

void main() {
  final raw = File('assets/help/journey-narration.json').readAsStringSync();
  final data = jsonDecode(raw) as Map;
  test(
    'every supported choice has exact active-locale words and provenance',
    () {
      expect(data['sourceCommit'], '4939aaf520277b20ad0b9b5f36a42eac8dfdc59c');
      for (final locale in ['en-US', 'es', 'pt-BR', 'fr', 'zh-Hans']) {
        for (final part in PreparationPart.values) {
          for (final option in part.options) {
            final wording = preparationReading(raw, locale, (
              part: part,
              option: option,
            ));
            if (option == PreparationOption.off) {
              expect(wording, isNull);
              continue;
            }
            final keys = data['sections']['${part.id}.${option.name}'] as List;
            final entries = data['locales'][locale] as Map;
            expect(
              wording,
              keys.map((key) => entries[key]['text']).join('\n\n'),
            );
            expect(wording, isNotEmpty);
            expect(wording, isNot(contains('{{')));
            for (final key in keys) {
              expect(entries[key]['source'], startsWith('locales/$locale/'));
              if (locale == 'en-US') expect(entries[key]['status'], 'reviewed');
            }
          }
        }
      }
      expect(
        preparationReading(raw, 'unsupported', (
          part: PreparationPart.energyBall,
          option: PreparationOption.full,
        )),
        isNull,
      );
    },
  );
  test('full and reminder Energy Ball are distinct, with original heart-center text and learned cues', () {
    final full = preparationReading(raw, 'en-US', (
      part: PreparationPart.energyBall,
      option: PreparationOption.full,
    ))!;
    final short = preparationReading(raw, 'en-US', (
      part: PreparationPart.energyBall,
      option: PreparationOption.reminder,
    ))!;
    expect(
      full,
      allOf(
        contains('heart center'),
        contains('small sun'),
        contains('gentle sideways push'),
        contains('no visual appearance'),
      ),
    );
    expect(short, contains('Plus Inflate'));
    expect(short.length, lessThan(full.length));
    expect(full, isNot(contains('REBAL')));
  });
  test('Focus 10 approach and complete actual sequence are available independently', () {
    final text = preparationReading(raw, 'en-US', (
      part: PreparationPart.focusTen,
      option: PreparationOption.full,
    ))!;
    expect(
      text,
      contains(
        'One.\n\nTwo.\n\nThree.\n\nFour.\n\nFive.\n\nSix.\n\nSeven.\n\nEight.\n\nNine.\n\nTen.',
      ),
    );
  });
  test('localized numbers include every count with correct compound forms', () {
    expect(
      journeyCountWords('en-US', 12, 15),
      'Twelve. Thirteen. Fourteen. Fifteen.',
    );
    expect(
      journeyCountWords('es', 21, 23),
      'Veintiuno. Veintidós. Veintitrés.',
    );
    expect(
      journeyCountWords('pt_BR', 29, 31),
      'Vinte e nove. Trinta. Trinta e um.',
    );
    expect(
      journeyCountWords('fr', 79, 81),
      'Soixante-dix-neuf. Quatre-vingts. Quatre-vingt-un.',
    );
    expect(journeyCountWords('zh_Hans', 19, 21), '十九。 二十。 二十一。');
    expect(
      journeyCountWords('en', 15, 12),
      'Fifteen. Fourteen. Thirteen. Twelve.',
    );
    for (final lang in ['en', 'es', 'pt-BR', 'fr', 'zh-Hans']) {
      final words = journeyCountWords(lang, 1, 99);
      expect(words.length, lessThan(journeyCountWordingMaxLength));
      final cue = JourneyCountPrompt(
        from: 1,
        to: 99,
        wording: words,
        waitFrames: 0,
      );
      expect(JourneyCountPrompt.fromJson(cue.toJson()).wording, words);
      final draft = FocusJourneyDraft(
        title: 'Long count',
        preparation: PreparationPlan.full(),
        holds: [
          FocusJourneyHold(level: 1, durationFrames: 48000, countPrompt: cue),
          FocusJourneyHold(level: 99, durationFrames: 48000),
        ],
      );
      expect(
        draft.requiredCapabilities,
        contains('ocf.focus-journey.long-count-wording.v1'),
      );
      expect(
        FocusJourneyDraft.decode(draft.encode())
            .holds
            .first
            .countPrompt!
            .wording,
        words,
      );
    }
    expect(
      isLegacyCountInstruction('Please count slowly from 12 to 15.', 12, 15),
      isTrue,
    );
    expect(isLegacyCountInstruction('请从 12 慢慢数到 15。', 12, 15), isTrue);
    expect(isLegacyCountInstruction('My own wording', 12, 15), isFalse);
    final old = JourneyCountPrompt(
      from: 12,
      to: 15,
      wording: 'Please count slowly from 12 to 15.',
      waitFrames: 0,
    );
    expect(JourneyCountPrompt.fromJson(old.toJson()).wording, old.wording);
  });
}
