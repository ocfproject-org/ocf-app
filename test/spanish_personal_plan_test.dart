// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/complete_text_preview.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/media.dart';

void main() {
  final original = File('assets/personal/en-US.json').readAsStringSync();
  final english = PersonalFunctionCatalog.decode(original);
  final bytes = File(nativeScriptPreviewAsset).readAsBytesSync();
  PersonalFunctionCatalog draft() =>
      PersonalFunctionCatalog.spanishNutriciaPreview(
        canonicalBytes: utf8.encode(original),
        scriptBytes: bytes,
      );

  test('40 Spanish takes cover all 43 placements with no English fallback', () {
    final catalog = draft();
    final plan = catalog.functions.single;
    expect(plan.promptKeys, hasLength(40));
    expect(plan.promptKeys.where(plan.isFunctionPrompt), hasLength(3));
    expect(
      plan.promptKeys.where((k) => !plan.isFunctionPrompt(k)),
      hasLength(37),
    );
    expect(catalog.prompts.keys.toSet(), plan.promptKeys);
    final measured = <String, int>{for (final k in plan.promptKeys) k: 96000};
    final placements = plan.place(measured).where((e) => e.resource != null);
    expect(placements, hasLength(43));
    final key = plan.slots['function_body']!;
    final body = placements.where((e) => e.resource == key);
    expect(body.map((e) => e.section), [
      'focus11-body',
      'focus11-body',
      'sleep20-body',
      'sleep20-body',
    ]);
    expect(body.map((e) => e.start).toSet(), hasLength(4));
    expect(body.map((e) => e.speechFrames).toSet(), {96000});
    final changed = plan.place({...measured, key: 144000});
    expect(
      changed
          .where((e) => e.resource == key)
          .map((e) => e.speechFrames)
          .toSet(),
      {144000},
    );
    expect(() => plan.place({...measured}..remove(key)), throwsFormatException);
    for (final entry in catalog.prompts.entries) {
      expect(entry.value.text, isNot(english.prompts[entry.key]!.text));
      expect(
        entry.value.identity(),
        isNot(english.prompts[entry.key]!.identity()),
      );
      expect(
        entry.value.identity('Wording changed'),
        isNot(entry.value.identity()),
      );
      expect(draft().prompts[entry.key]!.identity(), entry.value.identity());
    }
  });

  test('assembly places the same audio reference at all four anchors', () {
    final plan = draft().functions.single;
    var next = 0;
    LocalAudio clip(MediaRole role, double seconds) => LocalAudio(
      (++next).toRadixString(16).padLeft(64, '0'),
      'wav',
      'Test audio',
      role,
      seconds,
    );
    final takes = {
      for (final key in plan.promptKeys) key: clip(MediaRole.narration, 2),
    };
    final sameTake = takes[plan.slots['function_body']]!;
    final timeline = assemblePersonalFunction(
      plan: plan,
      takes: takes,
      focus10: clip(MediaRole.signalBed, 180),
      focus11: clip(MediaRole.signalBed, 180),
      title: 'Nutricia',
    );
    final voiceKeys = timeline.blocks.expand(
      (b) => b.voices.map((v) => v.audioKey),
    );
    expect(voiceKeys, hasLength(43));
    expect(voiceKeys.where((key) => key == sameTake.key), hasLength(4));
  });

  test('tampered draft and mismatched native bindings are rejected', () {
    expect(
      () => PersonalFunctionCatalog.spanishNutriciaPreview(
        canonicalBytes: utf8.encode(original),
        scriptBytes: [...bytes, 32],
      ),
      throwsFormatException,
    );
    final data = jsonDecode(original) as Map<String, dynamic>;
    final function = (data['functions'] as List).singleWhere(
      (f) => f['id'] == 'OCF-BOD-010',
    );
    final first = function['sections'][0]['events'][0];
    first['id'] = 'not-the-pinned-event';
    expect(
      () => PersonalFunctionCatalog.spanishNutriciaPreview(
        canonicalBytes: utf8.encode(jsonEncode(data)),
        scriptBytes: bytes,
      ),
      throwsFormatException,
    );
  });
}
