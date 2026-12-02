// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final source = File('assets/personal/en-US.json').readAsStringSync();
  final catalog = PersonalFunctionCatalog.decode(source);
  final fixtures = (jsonDecode(
    File('test/fixtures/personal-timing.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>();
  test(
    'every function matches the upstream measured-speech clock at every event',
    () {
      expect(catalog.functions, hasLength(59));
      expect(
        catalog.functions.map((f) => f.id).toSet(),
        fixtures.map((f) => f['id']).toSet(),
      );
      for (final fixture in fixtures) {
        final plan = catalog.functions.singleWhere(
          (p) => p.id == fixture['id'],
        );
        final lengths = (fixture['measured'] as Map).cast<String, int>();
        final reference = (fixture['schedule'] as Map)
            .cast<String, List<Object?>>();
        final actual = plan.place(lengths);
        expect(actual, hasLength(reference.length));
        expect(actual.map((e) => e.event).toSet(), reference.keys.toSet());
        for (final event in actual) {
          expect(
            [event.start, event.end],
            reference[event.event],
            reason: '${plan.title} ${event.event}',
          );
        }
        final body = actual
            .where((e) => e.resource == plan.slots['function_body'])
            .toList();
        expect(body.map((e) => e.section), [
          'focus11-body',
          'focus11-body',
          'sleep20-body',
          'sleep20-body',
        ]);
        expect(body[2].gain, closeTo(.063095734, 1e-8));
        if (plan.id == 'OCF-BOD-003') {
          expect(body[1].start - body[0].end, 15 * timelineRate);
          expect(body[3].start - body[2].end, 60 * timelineRate);
        }
        expect(actual.where((e) => e.event == 'focus-ten.ten'), hasLength(1));
        expect(
          () => plan.place({...lengths, plan.slots['function_body']!: 0}),
          throwsFormatException,
        );
      }
    },
  );

  test('all authored function plans assemble with representative takes', () {
    LocalAudio clip(int id, MediaRole role, double seconds) => LocalAudio(
      id.toRadixString(16).padLeft(64, '0'),
      'wav',
      'Test clip',
      role,
      seconds,
    );
    final a = clip(1, MediaRole.signalBed, 180);
    final b = clip(2, MediaRole.signalBed, 180);
    final prep = clip(3, MediaRole.completeRecording, 90);
    for (final fixture in fixtures) {
      final plan = catalog.functions.singleWhere((p) => p.id == fixture['id']);
      final lengths = (fixture['measured'] as Map).cast<String, int>();
      var id = 10;
      final takes = {
        for (final row in lengths.entries)
          row.key: clip(id++, MediaRole.narration, row.value / timelineRate),
      };
      for (final mode in [
        (sleep: true, leave: false, prep: false),
        (sleep: true, leave: true, prep: false),
        (sleep: false, leave: false, prep: false),
        if (plan.supportsPremixedPreparation)
          (sleep: true, leave: false, prep: true),
      ]) {
        final result = assemblePersonalFunction(
          title: plan.title,
          plan: plan,
          takes: takes,
          focus10: a,
          focus11: b,
          playSleep: mode.sleep,
          leaveAsleep: mode.leave,
          premixedPreparation: mode.prep ? prep : null,
        );
        expect(result.blocks, isNotEmpty, reason: plan.title);
        expect(
          result.blocks.any((b) => b.title == 'Waking return'),
          !mode.leave,
        );
        expect(result.blocks.any((b) => b.focusLevel == 20), mode.sleep);
        expect(
          result.blocks.any((b) => b.title == 'Premixed preparation'),
          mode.prep,
        );
        if (plan.id == 'OCF-EXP-007') {
          final labels = result.blocks.map((b) => b.title).toList();
          expect(
            labels.indexOf('Resonant Tuning'),
            lessThan(labels.indexOf('Guided practice')),
          );
          expect(
            labels.indexOf('Guided practice'),
            lessThan(labels.indexOf('Focus 10')),
          );
          expect(plan.supportsPremixedPreparation, isFalse);
        }
      }
    }
  });

  test('shared preparation keys match, but same-cue Imprint and Recall use distinct words and IDs', () {
    final imprint = catalog.functions.singleWhere((p) => p.title == 'Imprint');
    final recall = catalog.functions.singleWhere((p) => p.title == 'Recall');
    expect(imprint.promptKeys.intersection(recall.promptKeys).length, 37);
    final a = catalog.prompts[imprint.slots['function_body']]!;
    final b = catalog.prompts[recall.slots['function_body']]!;
    expect(a.text.toLowerCase(), contains('plus recall'));
    expect(b.text.toLowerCase(), contains('plus recall'));
    expect(a.identity(), isNot(b.identity()));
    final tamper = (jsonDecode(source) as Map).cast<String, Object?>();
    final prompts = tamper['prompts'] as Map;
    (prompts[a.key] as Map)['text'] = 'Different wording';
    expect(
      () => PersonalFunctionCatalog.decode(jsonEncode(tamper)),
      throwsFormatException,
    );
  });
}
