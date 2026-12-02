// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = Platform.environment['OCF_MEDIA_FIXTURES'];
  final catalog = PersonalFunctionCatalog.decode(
    File('assets/personal/en-US.json').readAsStringSync(),
  );

  test(
    'accepted shared and unique takes assemble and survive separate offline transfers',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-personal-transfer-',
      );
      addTearDown(() => root.delete(recursive: true));
      final managed = ManagedLibrary(Directory('${root.path}/original'));
      final bytes = await File('$fixtures/test.wav').readAsBytes();
      Future<LocalAudio> audio(int id, MediaRole role) async {
        final f = File('${root.path}/source-$id.wav');
        final copy = bytes.sublist(0);
        copy[copy.length - 14] ^= id;
        await f.writeAsBytes(copy);
        return managed.importFile(f, 'Synthetic take $id.wav', role);
      }

      final focus10 = await audio(1, MediaRole.signalBed);
      final focus11 = await audio(2, MediaRole.signalBed);
      final prep = await audio(3, MediaRole.completeRecording);
      final shared = await audio(4, MediaRole.narration);
      final imprintBody = await audio(5, MediaRole.narration);
      final recallBody = await audio(6, MediaRole.narration);
      final replacement = await audio(7, MediaRole.narration);
      final imprintOpener = await audio(8, MediaRole.narration);
      final imprintCloser = await audio(9, MediaRole.narration);
      final recallOpener = await audio(10, MediaRole.narration);
      final recallCloser = await audio(11, MediaRole.narration);
      final byKey = {
        for (final a in [
          focus10,
          focus11,
          prep,
          shared,
          imprintBody,
          recallBody,
          replacement,
          imprintOpener,
          imprintCloser,
          recallOpener,
          recallCloser,
        ])
          a.key: a,
      };
      final a = catalog.functions.singleWhere((p) => p.title == 'Imprint');
      final b = catalog.functions.singleWhere((p) => p.title == 'Recall');
      final index = PersonalTakeIndex(managed.root);
      TakePrompt prompt(String key) => catalog.prompts[key]!.identity();
      for (final key in a.promptKeys.intersection(b.promptKeys)) {
        await index.accept(prompt(key), shared);
      }
      await index.accept(prompt(a.slots['function_body']!), imprintBody);
      await index.accept(prompt(a.slots['opener']!), imprintOpener);
      await index.accept(prompt(a.slots['closer']!), imprintCloser);
      final reopened = await PersonalTakeIndex(managed.root).read();
      expect(
        b.slots.values.where((key) => reopened[prompt(key)] != null),
        isEmpty,
      );
      await index.accept(prompt(b.slots['function_body']!), recallBody);
      await index.accept(prompt(b.slots['opener']!), recallOpener);
      await index.accept(prompt(b.slots['closer']!), recallCloser);
      for (final plan in [a, b]) {
        final takes = await PersonalTakeIndex(managed.root).read();
        final map = {
          for (final key in plan.promptKeys) key: byKey[takes[prompt(key)]]!,
        };
        final assembled = assemblePersonalFunction(
          plan: plan,
          takes: map,
          focus10: focus10,
          focus11: focus11,
          title: plan.title,
        );
        final body = plan == a ? imprintBody : recallBody;
        final other = plan == a ? recallBody : imprintBody;
        expect(assembled.sources, containsAll([body.key, shared.key]));
        expect(assembled.sources, isNot(contains(other.key)));
        final awake = assembled.blocks.singleWhere(
          (e) => e.title == 'Focus 11: function practice',
        );
        final sleep = assembled.blocks.singleWhere(
          (e) => e.title == 'Focus 20: quiet repetitions',
        );
        expect(awake.voices.map((e) => e.audioKey), [body.key, body.key]);
        expect(sleep.voices.map((e) => e.audioKey), [body.key, body.key]);
        expect(
          sleep.voices.map((e) => e.gain),
          everyElement(closeTo(.063095734, 1e-8)),
        );

        if (plan == a) {
          final quiet = assemblePersonalFunction(
            plan: plan,
            takes: map,
            focus10: focus10,
            focus11: focus11,
            title: plan.title,
            premixedPreparation: prep,
            leaveAsleep: true,
          );
          final prepBlock = quiet.blocks.singleWhere(
            (e) => e.title == 'Premixed preparation',
          );
          expect(prepBlock.bedKey, prep.key);
          expect(prepBlock.voices, isEmpty);
          expect(prepBlock.loopBed, isFalse);
          expect(quiet.ending, TimelineEnding.leaveAsleep);
          expect(
            quiet.blocks.map((e) => e.title),
            isNot(contains('Waking return')),
          );
          final closer = quiet.blocks.singleWhere((e) => e.title == 'Closer');
          expect(closer.voices.single.audioKey, imprintCloser.key);
          final required = plan.requiredPrompts(
            leaveAsleep: true,
            premixed: true,
          );
          expect(required, contains(plan.slots['closer']));
          expect(required, isNot(contains('hplus.shared.waking.begin')));
          final actual = plan.place(
            {for (final e in map.entries) e.key: timelineRate},
            leaveAsleep: true,
            premixed: (key: prep.key, frames: timelineRate),
          );
          expect(
            actual
                .map((e) => e.resource)
                .whereType<String>()
                .where((key) => key != prep.key)
                .toSet(),
            required,
          );
          final wake = assemblePersonalFunction(
            plan: plan,
            takes: map,
            focus10: focus10,
            focus11: focus11,
            title: plan.title,
            playSleep: false,
          );
          expect(wake.blocks.map((e) => e.focusLevel), isNot(contains(20)));
          expect(wake.blocks.map((e) => e.title), contains('Waking return'));
          await index.accept(prompt(plan.slots['function_body']!), replacement);
          expect(assembled.sources, isNot(contains(replacement.key)));
        }

        final archive = File('${root.path}/${plan.id}.zip');
        final recipe = PackRecipe(
          assembled.title,
          MixDraft()..noise = null,
          [for (final key in assembled.sources) byKey[key]!],
          assembled.sources,
          {},
          assembled,
        );
        await SessionPack.export(archive, recipe, managed, zip: true);
        final fresh = ManagedLibrary(
          Directory('${root.path}/${plan.id}-receiving'),
        );
        final package = await SessionPack.preview(archive, fresh, zip: true);
        expect(package.recipe.timeline!.toJson(), assembled.toJson());
        expect(package.recipe.included, assembled.sources);
        expect((await PersonalTakeIndex(fresh.root).read()), isEmpty);
        await package.install(fresh);
        expect(
          (await fresh.list()).map((a) => a.key).toSet(),
          assembled.sources,
        );
      }
    },
    skip: fixtures == null
        ? 'Run with the native library and synthetic fixtures.'
        : false,
  );
}
