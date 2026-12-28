// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_function_files.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_store.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_artwork.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/template_preparation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory scratch, root, intake;
  late ManagedLibrary library;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-document-alias-');
    root = await Directory('${scratch.path}/canonical/files')
        .create(recursive: true);
    intake = await Directory('${root.path}/intake').create();
    await Link('${scratch.path}/alias').create(root.parent.path);
    library = ManagedLibrary(Directory(await root.resolveSymbolicLinks()));
  });
  tearDown(() => scratch.delete(recursive: true));

  String alias(String name) => '${scratch.path}/alias/files/intake/$name';
  Future<File> pick(String name, String title, {bool artwork = false}) =>
      library.androidIntakeDocument({
        'path': alias(name),
        'name': title,
      }, artwork: artwork);

  test('canonical and app-data alias paths import real ZIP and JSON session recipes', () async {
    for (final zip in [true, false]) {
      final ext = zip ? 'zip' : 'json';
      final name = 'ocf-123456789.$ext';
      final source = File('${scratch.path}/original.$ext');
      await SessionPack.export(
        source,
        PackRecipe('QA portable session', MixDraft(), [], {}, {}, null),
        library,
        zip: zip,
      );
      final copied = await source.copy('${intake.path}/$name');
      final file = await pick(name, 'Original.$ext');
      expect(file.path, copied.path);
      final direct = await library.androidIntakeDocument({
        'path': copied.path,
        'name': 'Original.$ext',
      }, artwork: false);
      expect(direct.path, copied.path);
      final preview = await SessionPack.preview(file, library, zip: zip);
      expect(preview.recipe.title, 'QA portable session');
      await preview.install(library);
      await file.delete();
      expect(await copied.exists(), isFalse);
      expect(await source.exists(), isTrue);
    }
  }, skip: Platform.isWindows);

  test(
    'real Focus Journey and custom recipe decode through canonical intake',
    () async {
      final journey = FocusJourneyDraft(
        title: 'QA journey',
        preparation: PreparationPlan.full(),
        holds: [FocusJourneyHold(level: 18, durationFrames: 30 * timelineRate)],
      );
      await File('${intake.path}/ocf-101.json').writeAsString(journey.encode());
      final source = await pick('ocf-101.json', 'Journey.JSON');
      expect((await readFocusJourneyRecipe(source)).encode(), journey.encode());
      await source.delete();
      final starter = CustomFunctionStarter.fromBundledCatalog(
        File('assets/personal/en-US.json').readAsStringSync(),
      );
      final recipe = CustomFunctionRecipe.create(
        title: 'QA function',
        description: 'Original QA fixture',
        template: starter.ref,
        slots: <CustomFunctionSlot, CustomFunctionWording>{
          for (final slot in CustomFunctionSlot.values)
            slot: CustomFunctionWording('Original QA wording', const []),
        },
        cues: [],
      );
      await File('${intake.path}/ocf-102.json').writeAsString(recipe.encode());
      final custom = await pick('ocf-102.json', 'Function.json');
      expect(
        (await readCustomFunctionRecipe(custom)).encode(),
        recipe.encode(),
      );
      await custom.delete();
    },
    skip: Platform.isWindows,
  );

  test('original PNG normalizes after alias selection; supported JPEG names admitted', () async {
    final recording = ui.PictureRecorder();
    ui.Canvas(recording)
        .drawPaint(ui.Paint()..color = const ui.Color(0xff225588));
    final picture = recording.endRecording();
    final image = await picture.toImage(8, 8);
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    picture.dispose();
    await File('${intake.path}/ocf-201.png')
        .writeAsBytes(data.buffer.asUint8List());
    final source = await pick('ocf-201.png', 'Cover.PNG', artwork: true);
    expect(await normalizeLocalArtwork(source), isNotEmpty);
    await source.delete();
    for (final extension in ['jpg', 'jpeg']) {
      final file = await File('${intake.path}/ocf-202.$extension')
          .writeAsString('type check only');
      expect(
        (await pick(
          'ocf-202.$extension',
          'Cover.$extension',
          artwork: true,
        )).path,
        file.path,
      );
    }
  }, skip: Platform.isWindows);

  test('forged paths and direct/alias symlinks are rejected without deleting files', () async {
    final original = await File('${scratch.path}/ocf-301.zip')
        .writeAsString('original');
    final nested = await Directory('${intake.path}/nested').create();
    final nestedFile = await File('${nested.path}/ocf-302.zip')
        .writeAsString('nested');
    final real = await File('${intake.path}/ocf-303.zip').writeAsString('real');
    final externalLink = await Link('${intake.path}/ocf-304.zip')
        .create(original.path);
    final internalLink = await Link('${intake.path}/ocf-305.zip')
        .create(real.path);
    final fakeParent = await Link('${scratch.path}/fake-intake')
        .create(intake.path);
    final badName = await File('${intake.path}/ocf-other.zip')
        .writeAsString('keep');
    for (final path in [
      original.path,
      nestedFile.path,
      externalLink.path,
      alias('ocf-304.zip'),
      internalLink.path,
      alias('ocf-305.zip'),
      '${fakeParent.path}/ocf-303.zip',
      '${intake.path}/nested/../ocf-303.zip',
      '${intake.path}/./ocf-303.zip',
      '${intake.path}//ocf-303.zip',
      'ocf-303.zip',
      badName.path,
      alias('ocf-999.zip'),
    ]) {
      await expectLater(
        library.androidIntakeDocument({
          'path': path,
          'name': 'Original.zip',
        }, artwork: false),
        throwsFormatException,
        reason: path,
      );
    }
    await expectLater(pick('ocf-303.zip', 'Wrong.json'), throwsFormatException);
    await expectLater(
      pick('ocf-303.zip', 'Wrong.zip', artwork: true),
      throwsFormatException,
    );
    expect(await original.readAsString(), 'original');
    expect(await real.readAsString(), 'real');
    expect(await nestedFile.readAsString(), 'nested');
    expect(await badName.readAsString(), 'keep');
    expect(await externalLink.exists(), isTrue);
    expect(await internalLink.exists(), isTrue);
  }, skip: Platform.isWindows);

  test('redirected private intake itself is refused', () async {
    await intake.delete();
    final outside = await Directory('${scratch.path}/outside').create();
    final file = await File('${outside.path}/ocf-401.zip')
        .writeAsString('unowned');
    await Link(intake.path).create(outside.path);
    await expectLater(
      pick('ocf-401.zip', 'Original.zip'),
      throwsFormatException,
    );
    expect(await file.readAsString(), 'unowned');
  }, skip: Platform.isWindows);
}
