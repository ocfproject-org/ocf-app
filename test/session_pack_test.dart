// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/custom_presentation.dart';
import 'package:ocf_preview/session_zip.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/session_pack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('invalid recipe gives an actionable error and cleans staging', () async {
    final root = await Directory.systemTemp.createTemp('ocf-invalid-recipe-');
    addTearDown(() => root.delete(recursive: true));
    final libraryRoot = await Directory('${root.path}/library').create();
    final draft = File('${libraryRoot.path}/session-timeline.json');
    await draft.writeAsString('fixture draft');
    final input = File('${root.path}/sample.json');
    for (final invalid in ['{broken json', '[]']) {
      await input.writeAsString(invalid);
      await expectLater(
        SessionPack.preview(input, ManagedLibrary(libraryRoot), zip: false),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('Choose a recipe JSON or session ZIP exported from OCF'),
          ),
        ),
      );
      expect(await draft.readAsString(), 'fixture draft');
      expect(await libraryRoot.list().map((file) => file.path).toList(), [
        draft.path,
      ]);
    }
  });

  test(
    'ZIP carries the same cover; JSON and legacy ZIP remain artwork-free',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-cover-pack-');
      try {
        final library = ManagedLibrary(root);
        final mix = MixDraft();
        final recipe = PackRecipe('Cover sample', mix, [], {});
        final art = (await CustomPresentation.fromMix(recipe.title, mix, [
          null,
          null,
          null,
        ], 0).makeCover())!;
        final zip = File('${root.path}/sample.zip');
        await SessionPack.export(zip, recipe, library, zip: true, artwork: art);
        final verified = await SessionPack.preview(zip, library, zip: true);
        expect(verified.artwork, art);
        await verified.cancel();

        final stage = await root.createTemp('extracted-');
        expect(SessionZip.extract(zip, stage), {
          'session.json',
          SessionZip.coverPath,
        });
        final cover = File('${stage.path}/${SessionZip.coverPath}');
        await cover.writeAsBytes([...art]..[40] ^= 1);
        final damaged = File('${root.path}/damaged.zip');
        SessionZip.write(damaged, {
          'session.json': File('${stage.path}/session.json'),
          SessionZip.coverPath: cover,
        });
        await expectLater(
          SessionPack.preview(damaged, library, zip: true),
          throwsFormatException,
        );

        final json = File('${root.path}/sample.json');
        await SessionPack.export(
          json,
          verified.recipe,
          library,
          zip: false,
          artwork: art,
        );
        expect(
          (jsonDecode(await json.readAsString()) as Map<String, Object?>)
              .containsKey('artwork'),
          isFalse,
        );
        final legacy = File('${root.path}/legacy.zip');
        await SessionPack.export(legacy, recipe, library, zip: true);
        final old = await SessionPack.preview(legacy, library, zip: true);
        expect(old.artwork, isNull);
        await old.cancel();
      } finally {
        await root.delete(recursive: true);
      }
    },
  );
  test('reviewed pack stays staged until the backup lease releases', () async {
    final root = await Directory.systemTemp.createTemp('ocf-pack-lease-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final source = File('${root.path}/fixture.json');
    await SessionPack.export(
      source,
      PackRecipe('Local fixture', MixDraft(), [], {}),
      library,
      zip: false,
    );
    final staged = await SessionPack.preview(source, library, zip: false);
    final packs = Directory('${root.path}/session-packs');
    await PortableStoreAccess.exclusive(root, () async {
      await expectLater(
        staged.install(library),
        throwsA(isA<PortableStoreBusy>()),
      );
      expect(await packs.exists(), isFalse);
    });
    await staged.install(library);
    expect(await packs.list().length, 1);
  });

  final fixtures = Platform.environment['OCF_MEDIA_FIXTURES'];
  test(
    'Pack preview verifies media; accept commits it and cancel preserves data',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-portability-test-',
      );
      try {
        final original = ManagedLibrary(Directory('${root.path}/original'));
        final target = ManagedLibrary(Directory('${root.path}/target'));
        final item = await original.importFile(
          File('$fixtures/test.wav'),
          'Synthetic stereo test.wav',
          MediaRole.ambience,
        );
        final mix = MixDraft()..timer = 300;
        mix.files[0] = item.key;
        mix.repeats[0] = true;
        final recipe = PackRecipe(
          'Synthetic stereo session',
          mix,
          [item],
          {item.key},
          {'demoNote': 'Generated sine waves only. No private audio.'},
        );
        final zip = File('${root.path}/test.zip');
        final thin = File('${root.path}/test.json');
        await SessionPack.export(zip, recipe, original, zip: true);
        await SessionPack.export(thin, recipe, original, zip: false);
        final thinPreview = await SessionPack.preview(thin, target, zip: false);
        expect(thinPreview.missing.map((m) => m.key), [item.key]);
        await thinPreview.cancel();
        expect(await target.list(), isEmpty);

        final preview = await SessionPack.preview(zip, target, zip: true);
        expect(preview.missing, isEmpty);
        expect(preview.included, 1);
        expect(preview.recipe.mix.encode(), mix.encode());
        expect(
          preview.recipe.extensions['demoNote'],
          recipe.extensions['demoNote'],
        );
        expect(await target.list(), isEmpty);
        await preview.install(target);
        final stored = (await target.list()).single;
        expect(stored.sha256, item.sha256);
        expect(
          await File(target.pathOf(stored)).readAsBytes(),
          await File(original.pathOf(item)).readAsBytes(),
        );

        final reExport = File('${root.path}/re-export.zip');
        await SessionPack.export(
          reExport,
          PackRecipe(
            preview.recipe.title,
            preview.recipe.mix,
            [stored],
            {stored.key},
            preview.recipe.extensions,
          ),
          target,
          zip: true,
        );
        final roundTrip = await SessionPack.preview(
          reExport,
          original,
          zip: true,
        );
        expect(roundTrip.included, 1);
        expect(roundTrip.recipe.encode(), preview.recipe.encode());
        await roundTrip.cancel();

        final duplicate = await SessionPack.preview(zip, target, zip: true);
        await duplicate.install(target);
        expect(await target.list(), hasLength(1));
        await File('${root.path}/bad.zip').writeAsBytes([1, 2, 3]);
        await expectLater(
          SessionPack.preview(File('${root.path}/bad.zip'), target, zip: true),
          throwsFormatException,
        );
        expect(await target.list(), hasLength(1));

        final demo = Platform.environment['OCF_DEMO_OUTPUT'];
        if (demo != null) await zip.copy(demo);
      } finally {
        await root.delete(recursive: true);
      }
    },
    skip: fixtures == null
        ? 'Run with the native library and synthetic fixtures.'
        : false,
  );
}
