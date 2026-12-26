// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/custom_function_practice.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_setup_page.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';

Future<LocalAudio> _fixture(
  Directory root,
  String title,
  int frames,
  MediaRole role,
) async {
  final wave = ByteData(44 + frames * 2);
  for (final row in [(0, 'RIFF'), (8, 'WAVE'), (12, 'fmt '), (36, 'data')]) {
    for (var i = 0; i < row.$2.length; i++) {
      wave.setUint8(row.$1 + i, row.$2.codeUnitAt(i));
    }
  }
  wave.setUint32(4, 36 + frames * 2, Endian.little);
  wave.setUint32(16, 16, Endian.little);
  wave.setUint16(20, 1, Endian.little);
  wave.setUint16(22, 1, Endian.little);
  wave.setUint32(24, 8000, Endian.little);
  wave.setUint32(28, 16000, Endian.little);
  wave.setUint16(32, 2, Endian.little);
  wave.setUint16(34, 16, Endian.little);
  wave.setUint32(40, frames * 2, Endian.little);
  final bytes = wave.buffer.asUint8List();
  final record = LocalAudio(
    sha256.convert(bytes).toString(),
    'wav',
    title,
    role,
    frames / 8000,
  );
  final folder = await Directory('${root.path}/media').create();
  await File('${folder.path}/${record.key}').writeAsBytes(bytes);
  await File('${folder.path}/${record.key}.json')
      .writeAsString(jsonEncode(record.toJson()));
  return record;
}

Future<void> _waitIo(WidgetTester tester, bool Function() done) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    if (done()) return;
  }
  fail('Timed out waiting for custom setup I/O.');
}

void main() {
  final starter = CustomFunctionStarter.fromBundledCatalog(
    File('assets/personal/en-US.json').readAsStringSync(),
  );
  testWidgets(
    'save first, record exact missing prompt, refresh, then assemble real plain timeline',
    (tester) async {
      tester.view.physicalSize = const Size(680, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final recipe = CustomFunctionRecipe.create(
        title: 'New custom',
        template: starter.ref,
        slots: {
          for (final slot in CustomFunctionSlot.values)
            slot: CustomFunctionWording('Own ' + slot.name, []),
        },
        cues: [],
      );
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-setup-widget-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(root);
      final practice = CustomFunctionPractice(
        library: library,
        starter: starter,
        recipe: recipe,
      );
      final index = PersonalTakeIndex(root);
      final fixtures = (await tester.runAsync(
        () async => (
          await _fixture(root, 'Narration', 1000, MediaRole.narration),
          await _fixture(root, 'Bed A', 16000, MediaRole.signalBed),
          await _fixture(root, 'Bed B', 20000, MediaRole.signalBed),
          await _fixture(root, 'Unrelated ambience', 22000, MediaRole.ambience),
        ),
      ))!;
      final expected = practice.prompts(CustomFunctionEnding.waking);
      final opener = expected.entries.singleWhere(
        (entry) => entry.value.slot == CustomFunctionSlot.opener,
      );
      var recorderCalls = 0;
      CustomFunctionAssembly? assembled;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomFunctionSetupPage(
            practice: practice,
            copy: (key) => key.name,
            promptLabel: (prompt) =>
                prompt.slot?.name ?? prompt.identity.resource,
            sectionLabel: (section) => section,
            readinessLabel: (ready, total) => '$ready/$total',
            onRecord: (_, ending, resource, label) async {
              recorderCalls++;
              expect(resource, opener.key);
              expect(label, 'opener');
              await practice.requireSaved();
              final exact = practice.prompts(ending)[resource]!;
              expect(exact.wording, 'Own opener');
              await index.accept(exact.identity, fixtures.$1);
            },
            onAssembled: (result) async {
              assembled = result;
            },
          ),
        ),
      );
      final save = find.byKey(const ValueKey('custom-save-before-recording'));
      await _waitIo(
        tester,
        () => tester.widget<FilledButton>(save).onPressed != null,
      );
      final record = find.byKey(ValueKey('record.' + opener.key));
      expect(record, findsOneWidget);
      expect(tester.widget<TextButton>(record).onPressed, isNull);
      expect(recorderCalls, 0);
      await tester.runAsync(() => tester.tap(save));
      await _waitIo(
        tester,
        () => find.text('recipeSaved').evaluate().isNotEmpty,
      );
      expect(tester.widget<TextButton>(record).onPressed, isNotNull);
      await tester.runAsync(() => tester.tap(record));
      await _waitIo(
        tester,
        () => find.text('1/${expected.length}').evaluate().isNotEmpty,
      );
      expect(recorderCalls, 1);
      expect(assembled, isNull);
      // Synthetic accepted others stand in for independently accepted verified
      // recorder output; fixture does not exercise microphone or device audio.
      await tester.runAsync(() async {
        for (final prompt in expected.values) {
          await index.accept(prompt.identity, fixtures.$1);
        }
      });
      await tester.runAsync(() => tester.tap(find.text('refresh')));
      await _waitIo(
        tester,
        () => find
            .text('${expected.length}/${expected.length}')
            .evaluate()
            .isNotEmpty,
      );
      await tester.tap(
        find.byKey(
          const ValueKey<(CustomFunctionSetupText, String?)>((
            CustomFunctionSetupText.focus10,
            null,
          )),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unrelated ambience'), findsNothing);
      expect(find.text('Narration'), findsNothing);
      await tester.tap(find.text('Bed A').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey<(CustomFunctionSetupText, String?)>((
            CustomFunctionSetupText.focus11,
            null,
          )),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bed B').last);
      await tester.pumpAndSettle();
      final assemble = find.byKey(const ValueKey('custom-assemble'));
      await tester.scrollUntilVisible(assemble, 750);
      expect(tester.widget<FilledButton>(assemble).onPressed, isNotNull);
      await tester.runAsync(() => tester.tap(assemble));
      await _waitIo(tester, () => assembled != null);
      expect(assembled!.recipe.id, recipe.id);
      expect(assembled!.timeline.practicedFunctionId, isNull);
      expect(assembled!.timeline.sources, {
        fixtures.$1.key,
        fixtures.$2.key,
        fixtures.$3.key,
      });
      expect(
        await tester.runAsync(
          () => File('${root.path}/session-timeline.json').exists(),
        ),
        isFalse,
      );
    },
  );
}
