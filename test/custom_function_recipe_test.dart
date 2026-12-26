// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/custom_function_store.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final source = File('assets/personal/en-US.json').readAsStringSync();
  final starter = CustomFunctionStarter.fromBundledCatalog(source);
  final catalog = PersonalFunctionCatalog.decode(source);
  final fixtures = (jsonDecode(
    File('test/fixtures/personal-timing.json').readAsStringSync(),
  ) as List<Object?>).cast<Map<String, Object?>>();

  final cue = CustomFunctionCue(
    id: 'cue.activate',
    role: 'activate',
    display: 'CALM',
    spoken: 'Calm now',
    pronunciation: 'calm',
  );
  CustomFunctionRecipe sample({CustomFunctionTemplateRef? template}) =>
      CustomFunctionRecipe.create(
        title: 'A custom example',
        description: 'Personal, not official.',
        template: template ?? starter.ref,
        slots: {
          CustomFunctionSlot.opener: CustomFunctionWording(
            '  Begin with your own words.\n  ',
            const [],
          ),
          CustomFunctionSlot.body: CustomFunctionWording(
            'Say Calm now.\nRest.',
            ['cue.activate'],
          ),
          CustomFunctionSlot.closer: CustomFunctionWording(
            'End with your own words.',
            const [],
          ),
        },
        cues: [cue],
      );

  test('recipe round trip preserves exact wording, cues and provenance', () {
    final a = sample();
    final b = CustomFunctionRecipe.decode(a.encode());
    expect(b.encode(), a.encode());
    expect(b.id, startsWith('ocf.custom.'));
    expect(isCustomFunctionIdentity(b.id), isTrue);
    expect(b.title, a.title);
    expect(
      b.slots[CustomFunctionSlot.opener]!.text,
      '  Begin with your own words.\n  ',
    );
    expect(b.cues.single.display, 'CALM');
    expect(b.cues.single.spoken, 'Calm now');
    expect(b.toJson()['provenance'], 'custom-community');
    expect(b.toJson().keys, isNot(contains('media')));
    // Human-readable exports with different whitespace are accepted.
    expect(
      CustomFunctionRecipe.decode(
        const JsonEncoder.withIndent('  ').convert(a.toJson()),
      ).revision,
      a.revision,
    );
  });

  test(
    'independently authored example matches actual local neutral starter',
    () {
      final example = CustomFunctionRecipe.decode(
        File('docs/schema/custom-function-v1.example.json').readAsStringSync(),
      );
      expect(example.template.matches(starter.ref), isTrue);
      expect(starter.materialize(example).id, example.id);
      expect(example.slots[CustomFunctionSlot.body]!.cueIds, ['cue.activate']);
    },
  );

  test('revisions are immutable; clone gets its own identity', () {
    final a = sample();
    expect(a.revise(title: a.title), same(a));
    final b = a.revise(title: 'Revised');
    expect(b.id, a.id);
    expect(b.revision, isNot(a.revision));
    expect(b.parentRevision, a.revision);
    expect(a.title, 'A custom example');
    final c = b.clone();
    expect(c.id, isNot(b.id));
    expect(c.parentRevision, b.revision);
    expect(CustomFunctionRecipe.decode(c.encode()).revision, c.revision);
    expect(() => a.slots.clear(), throwsUnsupportedError);
    expect(() => a.cues.clear(), throwsUnsupportedError);
    expect(() => a.slots.values.first.cueIds.add('x'), throwsUnsupportedError);
  });

  test(
    'malformed, oversized, duplicate and tampered recipe input is rejected',
    () {
      final a = sample();
      final json = a.encode();
      expect(
        () => CustomFunctionRecipe.decode(
          json.replaceFirst('A custom example', 'Tampered'),
        ),
        throwsFormatException,
      );
      expect(
        () => CustomFunctionRecipe.decode(
          json.replaceFirst('"title":', '"t\\u0069tle":"fake","title":'),
        ),
        throwsFormatException,
      );
      expect(
        () => CustomFunctionRecipe.decode('[' * 20 + '0' + ']' * 20),
        throwsFormatException,
      );
      expect(
        () => CustomFunctionRecipe.decode(' ' * (customFunctionByteLimit + 1)),
        throwsFormatException,
      );
      expect(() => CustomFunctionRecipe.decode('{'), throwsFormatException);
      String altered(Map<String, Object?> changes) {
        final data = {...a.toJson(), ...changes}..remove('revision');
        return customFunctionCanonicalJson({
          ...data,
          'revision': customFunctionDigest(customFunctionCanonicalJson(data)),
        });
      }

      for (final changes in <Map<String, Object?>>[
        {'id': 'OCF-AUT-001'},
        {'provenance': 'official'},
        {'schemaVersion': 2},
        {
          'requiredCapabilities': ['ocf.future'],
        },
        {'locale': 'es'},
        {'media': <Object?>[]},
        {
          'cues': [cue.toJson(), cue.toJson()],
        },
        {'cues': <Object?>[]},
        {'slots': <String, Object?>{}},
        {'title': '\u0000'},
      ]) {
        expect(
          () => CustomFunctionRecipe.decode(altered(changes)),
          throwsFormatException,
          reason: changes.keys.toString(),
        );
      }
      expect(
        () => CustomFunctionWording('text', ['cue.x', 'cue.x']),
        throwsFormatException,
      );
      expect(() => CustomFunctionWording('  ', []), throwsFormatException);
      expect(
        () => CustomFunctionWording(String.fromCharCode(0xd800), []),
        throwsFormatException,
      );
    },
  );

  test(
    'exact neutral starter exposes real sections, shared slots and order',
    () {
      final a = sample();
      final plan = starter.materialize(a);
      expect(plan.id, a.id);
      expect(plan.title, a.title);
      expect(plan.sections, starter.sectionIds);
      expect(plan.sections, [
        'function-opener',
        'body-comfort',
        'transmutation-box',
        'relaxation',
        'focus-ten',
        'open',
        'focus11-body',
        'close',
        'focus10-hold',
        'focus20-enter',
        'sleep20-body',
        'focus20-close',
        'return',
        'function-closer',
        'session-complete',
      ]);
      expect(
        plan.slots.values.every((key) => key.startsWith('hplus.custom.')),
        isTrue,
      );
      expect(
        plan.promptKeys.difference(plan.slots.values.toSet()),
        starter.sharedPromptKeys,
      );
      expect(
        plan.promptKeys.any((key) => key.startsWith('hplus.function.')),
        isFalse,
      );
      expect(
        plan.requiredPrompts(playSleep: false),
        contains(plan.slots['closer']),
      );
      expect(
        plan
            .requiredPrompts(playSleep: false)
            .contains('hplus.shared.focus20.enter'),
        isFalse,
      );
      expect(
        () => CustomFunctionStarter.fromBundledCatalog(source + ' '),
        throwsFormatException,
      );
      final unavailable = CustomFunctionTemplateRef(
        id: starter.ref.id,
        version: 2,
        digest: starter.ref.digest,
        canonicalSourceRevision: starter.ref.canonicalSourceRevision,
        locale: 'en-US',
      );
      expect(
        () => starter.materialize(sample(template: unavailable)),
        throwsFormatException,
      );
    },
  );

  test('existing measured frame placement matches all 58 neutral plans', () {
    final custom = starter.materialize(sample());
    var count = 0;
    for (final fixture in fixtures) {
      final official = catalog.functions.singleWhere(
        (f) => f.id == fixture['id'],
      );
      if (official.sections.contains('guided-practice')) continue;
      final measured = (fixture['measured'] as Map<String, Object?>)
          .cast<String, int>();
      final customMeasured = <String, int>{
        for (final key in starter.sharedPromptKeys) key: measured[key]!,
        for (final slot in official.slots.keys)
          custom.slots[slot]!: measured[official.slots[slot]]!,
      };
      final a = official.place(measured);
      final b = custom.place(customMeasured);
      expect(
        b.map((e) => (e.event, e.start, e.end, e.gain)),
        a.map((e) => (e.event, e.start, e.end, e.gain)),
      );
      final repetitions = b
          .where((e) => e.resource == custom.slots['function_body'])
          .toList();
      expect(repetitions.map((e) => e.section), [
        'focus11-body',
        'focus11-body',
        'sleep20-body',
        'sleep20-body',
      ]);
      expect(repetitions.last.gain, closeTo(.063095734, 1e-8));
      count++;
    }
    expect(count, 58);
    final measured = {for (final key in custom.promptKeys) key: timelineRate};
    final waking = custom.place(measured, playSleep: false);
    expect(
      waking.any((placement) => placement.section == 'sleep20-body'),
      isFalse,
    );
    expect(
      waking.any((placement) => placement.resource == custom.slots['closer']),
      isTrue,
    );
    expect(
      () => custom.place({...measured, custom.slots['opener']!: 0}),
      throwsFormatException,
    );
  });

  group('local custom recipe store', () {
    late Directory root, other;
    setUp(() async {
      root = await Directory.systemTemp.createTemp('ocf-custom-function-');
      other = await Directory.systemTemp.createTemp('ocf-custom-other-');
    });
    tearDown(() async {
      await root.delete(recursive: true);
      await other.delete(recursive: true);
    });

    test(
      'explicit save and import on another root preserve immutable revision',
      () async {
        final a = sample();
        final store = CustomFunctionRecipeStore(root);
        final imported = CustomFunctionRecipeStore(other);
        final review = await store.review(
          a.encode(),
          localTemplate: starter.ref,
        );
        expect(review.status, CustomFunctionImportStatus.newIdentity);
        expect(review.templateAvailable, isTrue);
        expect(await root.list().isEmpty, isTrue);
        await store.save(review.recipe);
        expect((await store.reopen(a.id, a.revision)).encode(), a.encode());
        expect(
          (await store.review(a.encode())).status,
          CustomFunctionImportStatus.identical,
        );
        final missing = await imported.review(a.encode());
        expect(missing.templateAvailable, isFalse);
        expect(await other.list().isEmpty, isTrue);
        await imported.save(missing.recipe);
        expect((await imported.reopen(a.id, a.revision)).encode(), a.encode());
        final b = a.revise(title: 'Second');
        expect(
          (await store.review(b.encode())).status,
          CustomFunctionImportStatus.anotherRevision,
        );
        await expectLater(store.save(b), throwsFormatException);
        await store.save(b, allowAnotherRevision: true);
        expect((await store.reopen(a.id, a.revision)).title, a.title);
        expect((await store.reopen(b.id, b.revision)).title, 'Second');
        // Same exact revision can be imported twice without a second file.
        await store.save(b);
        final listed = await store.list();
        expect(listed.map((recipe) => recipe.revision).toSet(), {
          a.revision,
          b.revision,
        });
        expect((await imported.list()).single.encode(), a.encode());
        expect(
          await Directory('${root.path}/custom-functions/${a.id}')
              .list()
              .length,
          2,
        );
      },
    );

    test(
      'tampering, symlink substitution and backup lease fail closed',
      () async {
        final a = sample();
        final store = CustomFunctionRecipeStore(root);
        await store.save(a);
        final file = File(
          '${root.path}/custom-functions/${a.id}/${a.revision}.json',
        );
        await file.writeAsString('{}');
        await expectLater(
          store.reopen(a.id, a.revision),
          throwsFormatException,
        );
        await expectLater(store.save(a), throwsFormatException);
        await expectLater(store.list(), throwsFormatException);
        await expectLater(
          store.reopen('../escape', a.revision),
          throwsFormatException,
        );
        await PortableStoreAccess.exclusive(other, () async {
          await expectLater(
            CustomFunctionRecipeStore(other).save(a),
            throwsA(isA<PortableStoreBusy>()),
          );
        });
        if (!Platform.isWindows) {
          await Link('${other.path}/custom-functions').create(root.path);
          await expectLater(
            CustomFunctionRecipeStore(other).save(a),
            throwsFormatException,
          );
        }
      },
    );
  });
}
