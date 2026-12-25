// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_function_practice.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_assembly.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final source = File('assets/personal/en-US.json').readAsStringSync();
  final starter = CustomFunctionStarter.fromBundledCatalog(source);
  CustomFunctionRecipe recipe() => CustomFunctionRecipe.create(
    title: 'Custom fixture',
    template: starter.ref,
    slots: {
      for (final slot in CustomFunctionSlot.values)
        slot: CustomFunctionWording('Test wording ' + slot.name, []),
    },
    cues: [],
  );
  late Directory root;
  late ManagedLibrary library;
  late PersonalTakeIndex index;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-custom-recording-test-');
    library = ManagedLibrary(root);
    index = PersonalTakeIndex(root);
  });
  tearDown(() => root.delete(recursive: true));

  // Synthetic silent PCM only; actual physical playback/capture is not claimed.
  Future<LocalAudio> fixture(int frames, MediaRole role) async {
    const rate = 8000;
    final data = ByteData(44 + frames * 2);
    void label(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    label(0, 'RIFF');
    data.setUint32(4, 36 + frames * 2, Endian.little);
    label(8, 'WAVE');
    label(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, rate, Endian.little);
    data.setUint32(28, rate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    label(36, 'data');
    data.setUint32(40, frames * 2, Endian.little);
    final bytes = data.buffer.asUint8List();
    final audio = LocalAudio(
      sha256.convert(bytes).toString(),
      'wav',
      'Synthetic fixture',
      role,
      frames / rate,
    );
    final folder = await Directory('${root.path}/media').create();
    await File('${folder.path}/${audio.key}').writeAsBytes(bytes);
    await File('${folder.path}/${audio.key}.json')
        .writeAsString(jsonEncode(audio.toJson()));
    return audio;
  }

  test('persist first; verify actual accepted file hashes and exact prompt identity', () async {
    final custom = recipe();
    final practice = CustomFunctionPractice(
      library: library,
      starter: starter,
      recipe: custom,
    );
    final first = await practice.readiness(CustomFunctionEnding.waking);
    expect(
      first.values.every((take) => take.status == CustomTakeStatus.missing),
      isTrue,
    );
    expect(await root.list().isEmpty, isTrue);
    await expectLater(practice.requireSaved(), throwsFormatException);
    await practice.saveRecipe();
    await practice.requireSaved();
    expect(await index.read(), isEmpty);
    final opener = first.values.singleWhere(
      (take) => take.prompt.slot == CustomFunctionSlot.opener,
    );
    final audio = await fixture(1000, MediaRole.narration);
    final wrong = personalPrompt(
      resource: opener.prompt.identity.resource,
      locale: 'es',
      sourceRevision: opener.prompt.identity.sourceRevision,
      wording: opener.prompt.wording,
    );
    await index.accept(wrong, audio);
    expect(
      (await practice.readiness(
        CustomFunctionEnding.waking,
      ))[opener.prompt.identity.resource]!.status,
      CustomTakeStatus.missing,
    );
    await index.accept(opener.prompt.identity, audio);
    expect(
      (await practice.readiness(
        CustomFunctionEnding.waking,
      ))[opener.prompt.identity.resource]!.status,
      CustomTakeStatus.ready,
    );
    await File(library.pathOf(audio)).writeAsString('tampered');
    expect(
      (await practice.readiness(
        CustomFunctionEnding.waking,
      ))[opener.prompt.identity.resource]!.status,
      CustomTakeStatus.invalidMedia,
    );
  });

  test('assembly revalidates exact saved recipe, media, endings and no learned identity', () async {
    final custom = recipe();
    final practice = CustomFunctionPractice(
      library: library,
      starter: starter,
      recipe: custom,
    );
    final audio = await fixture(1000, MediaRole.narration);
    final bed10 = await fixture(16000, MediaRole.signalBed);
    final bed11 = await fixture(20000, MediaRole.ambience);
    Future<CustomFunctionAssembly> assemble(
      CustomFunctionEnding ending, {
      bool confirmed = false,
    }) => practice.assemble(
      ending: ending,
      focus10Key: bed10.key,
      focus11Key: bed11.key,
      sectionTitle: (s) => 'Local: $s',
      confirmedSleepCloser: confirmed,
    );
    await expectLater(
      assemble(CustomFunctionEnding.waking),
      throwsFormatException,
    );
    await practice.saveRecipe();
    await expectLater(
      assemble(CustomFunctionEnding.waking),
      throwsFormatException,
    );
    final full = practice.prompts(CustomFunctionEnding.waking);
    for (final prompt in full.values) {
      await index.accept(prompt.identity, audio);
    }
    final independent = await assemble(CustomFunctionEnding.waking);
    final timeline = independent.timeline;
    expect(independent.recipe.id, custom.id);
    expect(independent.recipe.revision, custom.revision);
    expect(timeline.personalFunctionId, isNull);
    expect(timeline.templateOrigin, isNull);
    expect(timeline.practicedFunctionId, isNull);
    expect(timeline.title, custom.title);
    expect(
      timeline.blocks.map((block) => block.title),
      contains('Local: function-closer'),
    );
    expect(
      timeline.blocks.map((block) => block.focusLevel),
      containsAll([10, 11, 20]),
    );
    expect(timeline.resolveDurations(independent.media), isNotEmpty);
    final reopened = SessionTimeline.fromJson(timeline.toJson());
    expect(reopened.practicedFunctionId, isNull);
    expect(reopened.sources, timeline.sources);
    expect(await File('${root.path}/session-timeline.json').exists(), isFalse);
    final short = await assemble(CustomFunctionEnding.wakingWithoutSleep);
    expect(short.timeline.blocks.any((b) => b.focusLevel == 20), isFalse);
    expect(
      short.timeline.blocks.map((b) => b.title),
      contains('Local: function-closer'),
    );
    await expectLater(
      assemble(CustomFunctionEnding.leaveAsleep),
      throwsFormatException,
    );
    final sleep = await assemble(
      CustomFunctionEnding.leaveAsleep,
      confirmed: true,
    );
    expect(sleep.timeline.ending, TimelineEnding.leaveAsleep);
    expect(
      sleep.timeline.blocks.map((b) => b.title),
      isNot(contains('Local: return')),
    );
    expect(
      sleep.timeline.blocks.map((b) => b.title),
      contains('Local: function-closer'),
    );
    // Re-recorded wording excludes only corresponding old take; a saved
    // ordinary timeline's media keys were already immutable.
    final updated = custom.revise(
      slots: {
        ...custom.slots,
        CustomFunctionSlot.body: CustomFunctionWording('Changed body', []),
      },
    );
    final edited = CustomFunctionPractice(
      library: library,
      starter: starter,
      recipe: updated,
    );
    await edited.saveRecipe(allowAnotherRevision: true);
    final review = await edited.readiness(CustomFunctionEnding.waking);
    expect(
      review.values
          .where((take) => take.status != CustomTakeStatus.ready)
          .single
          .prompt
          .slot,
      CustomFunctionSlot.body,
    );
    expect(timeline.sources, {audio.key, bed10.key, bed11.key});
    await File(library.pathOf(bed11)).writeAsString('not verified');
    await expectLater(
      assemble(CustomFunctionEnding.waking),
      throwsFormatException,
    );
  });

  test(
    'official plan cannot opt out of existing official learning behavior',
    () async {
      final catalog = PersonalFunctionCatalog.decode(source);
      final official = catalog.functions.first;
      final take = await fixture(1000, MediaRole.narration);
      final bed = await fixture(16000, MediaRole.signalBed);
      SessionTimeline assemble(bool include) => assemblePersonalFunction(
        plan: official,
        takes: {for (final key in official.promptKeys) key: take},
        focus10: bed,
        focus11: bed,
        title: official.title,
        includePersonalLearning: include,
      );
      expect(assemble(true).practicedFunctionId, official.id);
      expect(() => assemble(false), throwsFormatException);
    },
  );
  test('bed discovery rejects symlinked managed containers', () async {
    if (Platform.isWindows) return;
    final other = await Directory.systemTemp.createTemp('ocf-custom-outside-');
    addTearDown(() => other.delete(recursive: true));
    await Link('${root.path}/media').create(other.path);
    final practice = CustomFunctionPractice(
      library: library,
      starter: starter,
      recipe: recipe(),
    );
    await expectLater(practice.availableBeds(), throwsFormatException);
  });
}
