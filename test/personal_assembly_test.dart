// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/personal_section_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/session_zip.dart';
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
        final drafts = await Directory('${managed.root.path}/recording-drafts')
            .create(recursive: true);
        final f = File('${drafts.path}/source-$id.wav');
        final copy = bytes.sublist(0);
        copy[copy.length - 14] ^= id;
        await f.writeAsBytes(copy);
        return managed.saveRecording(
          f,
          'Synthetic take $id',
          role,
          id == 4 ? 'Synthetic share-boundary note' : null,
        );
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
      final unusedTake = await audio(12, MediaRole.narration);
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
      final sharedKeys = a.promptKeys.intersection(b.promptKeys).toList();
      expect(sharedKeys.length, greaterThanOrEqualTo(2));
      final sharedPrompts = sharedKeys.take(2).map(prompt).toList();
      const editedWording = 'This synthetic edited take is kept for reuse.';
      final edited = personalPrompt(
        resource: sharedPrompts.first.resource,
        locale: sharedPrompts.first.locale,
        sourceRevision: sharedPrompts.first.sourceRevision,
        wording: editedWording,
      );
      await index.accept(edited, unusedTake, wording: editedWording);
      final accepted = await PersonalTakeIndex(managed.root).entries();
      expect(sharedPrompts.toSet(), hasLength(2));
      for (final prompt in sharedPrompts) {
        expect(accepted[prompt]?.audio, shared.key);
      }
      expect(accepted[edited], (audio: unusedTake.key, wording: editedWording));

      final creative = catalog.functions.singleWhere(
        (p) => p.title == 'Energy Ball',
      );
      final synthetic = {for (final key in creative.promptKeys) key: shared};
      SessionTimeline assemble({String? Function(String)? labels}) =>
          assemblePersonalFunction(
            plan: creative,
            takes: synthetic,
            focus10: focus10,
            focus11: focus11,
            title: 'Owner-supplied title',
            sectionTitle: labels,
          );
      final english = assemble();
      for (final (locale, guided, waking, quiet, premixed) in const [
        (
          Locale('en'),
          'Guided practice',
          'Waking return',
          'Focus 20: quiet repetitions',
          'Premixed preparation',
        ),
        (
          Locale('es'),
          'Práctica guiada',
          'Regreso al despertar',
          'Foco 20: repeticiones suaves',
          'Preparación premezclada',
        ),
        (
          Locale('pt', 'BR'),
          'Prática guiada',
          'Retorno ao despertar',
          'Foco 20: repetições suaves',
          'Preparação pré-mixada',
        ),
      ]) {
        final copy = lookupAppLocalizations(locale);
        expect(personalSectionTitle(copy, 'focus-ten'), copy.segFocus(10));

        final seen = <String>{};
        final localized = assemble(
          labels: (id) {
            seen.add(id);
            final title = personalSectionTitle(copy, id);
            expect(title, isNotNull, reason: 'Missing section label: $id');
            return title;
          },
        );
        expect(
          seen,
          containsAll(['guided-practice', 'return', 'sleep20-body']),
        );
        expect(
          localized.blocks.map((b) => b.title),
          containsAll([guided, waking, quiet]),
        );
        expect(localized.title, 'Owner-supplied title');
        expect(localized.blocks.length, english.blocks.length);
        for (var i = 0; i < english.blocks.length; i++) {
          final before = Map.of(english.blocks[i].toJson());
          final after = Map.of(localized.blocks[i].toJson());
          if (locale.languageCode != 'en') {
            before.remove('title');
            after.remove('title');
          }
          expect(after, before);
        }
        expect(
          personalSectionTitle(copy, 'app.premixed-preparation'),
          premixed,
        );
        final reopened = SessionTimeline.fromJson(localized.toJson());
        expect(reopened.toJson(), localized.toJson());
      }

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
        // A successful session import is deliberately not proof of restoring
        // the reusable recording slots or any takes outside this timeline.
        expect(await PersonalTakeIndex(fresh.root).entries(), isEmpty);
        expect(assembled.sources, isNot(contains(unusedTake.key)));
        expect(
          (await fresh.list()).map((a) => a.key).toSet(),
          assembled.sources,
        );

        if (plan == a) {
          final duplicate = await SessionPack.preview(
            archive,
            fresh,
            zip: true,
          );
          await duplicate.install(fresh);
          expect(
            await Directory('${fresh.root.path}/session-packs').list().length,
            1,
          );
          expect((await fresh.list()).length, assembled.sources.length);
          for (final item in await fresh.list()) {
            expect(
              await File(fresh.pathOf(item)).readAsBytes(),
              await File(managed.pathOf(byKey[item.key]!)).readAsBytes(),
            );
          }

          final withoutAudio = File('${root.path}/recipe-only.zip');
          await SessionPack.export(
            withoutAudio,
            PackRecipe(
              recipe.title,
              recipe.mix,
              recipe.media,
              {},
              recipe.extensions,
              recipe.timeline,
            ),
            managed,
            zip: true,
          );
          final inspect = await root.createTemp('recipe-only-');
          expect(SessionZip.extract(withoutAudio, inspect), {'session.json'});
          final metadata = jsonDecode(
            await File('${inspect.path}/session.json').readAsString(),
          ) as Map<String, Object?>;
          expect(metadata['includedMedia'], isEmpty);
          final references = metadata['media'] as List<Object?>;
          expect(
            references.whereType<Map<String, Object?>>(),
            contains(
              allOf(
                containsPair('sha256', shared.sha256),
                containsPair('title', shared.title),
                containsPair('note', 'Synthetic share-boundary note'),
              ),
            ),
          );
          final empty = ManagedLibrary(Directory('${root.path}/no-audio'));
          final recipeOnly = await SessionPack.preview(
            withoutAudio,
            empty,
            zip: true,
          );
          expect(
            recipeOnly.missing.map((r) => r.key).toSet(),
            assembled.sources,
          );
          await recipeOnly.cancel();
        }
      }
    },
    skip: fixtures == null
        ? 'Run with the native library and synthetic fixtures.'
        : false,
  );
}
