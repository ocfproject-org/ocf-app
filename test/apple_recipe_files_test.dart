// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/apple_recipe_files.dart';
import 'package:ocf_preview/custom_function_files.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_files.dart';
import 'package:ocf_preview/focus_journey_store.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('actual Native custom function and journey adapters roundtrip exact JSON and do not save on import', () async {
    final root = await Directory.systemTemp.createTemp('ocf-apple-recipe-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final custom = CustomFunctionRecipe.decode(
      File('docs/schema/custom-function-v1.example.json').readAsStringSync(),
    );
    final journey = FocusJourneyDraft(
      title: 'Écouter · Caminho',
      preparation: PreparationPlan.full(),
      holds: [FocusJourneyHold(level: 18, durationFrames: 45 * timelineRate)],
    );
    final channel =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? picked;
    bool acceptExport = true;
    final calls = <MethodCall>[];
    channel.setMockMethodCallHandler(AppleRecipeFiles.channel, (call) async {
      calls.add(call);
      if (call.method == 'pickRecipeJson') {
        return picked == null ? null : Uint8List.fromList(utf8.encode(picked!));
      }
      expect(call.method, 'saveRecipeJson');
      return acceptExport;
    });
    addTearDown(
      () => channel.setMockMethodCallHandler(AppleRecipeFiles.channel, null),
    );
    const fileBus = AppleRecipeFiles();
    final customFiles = NativeCustomFunctionFiles(library, appleFiles: fileBus);
    final journeyFiles = NativeFocusJourneyFiles(library, appleFiles: fileBus);
    picked = custom.encode();
    expect((await customFiles.pick('Custom JSON'))!.encode(), custom.encode());
    expect(calls.last.arguments, {'limit': customFunctionByteLimit});
    expect(root.listSync(), isEmpty);
    expect(await customFiles.export(custom, 'Custom JSON'), isTrue);
    final customArgs = Map<Object?, Object?>.from(calls.last.arguments as Map);
    expect(utf8.decode(customArgs['bytes'] as Uint8List), custom.encode());
    expect(customArgs['name'], endsWith('.json'));
    expect(customArgs.keys.toSet(), {'name', 'bytes'});
    picked = journey.encode();
    expect(
      (await journeyFiles.pick('Journey JSON'))!.encode(),
      journey.encode(),
    );
    expect(calls.last.arguments, {'limit': focusJourneyMaxBytes});
    expect(root.listSync(), isEmpty);
    acceptExport = false;
    expect(await journeyFiles.export(journey, 'Journey JSON'), isFalse);
    final journeyArgs = Map<Object?, Object?>.from(calls.last.arguments as Map);
    expect(utf8.decode(journeyArgs['bytes'] as Uint8List), journey.encode());
    picked = null;
    expect(await customFiles.pick('Custom JSON'), isNull);
    expect(await journeyFiles.pick('Journey JSON'), isNull);
    picked = 'not JSON';
    await expectLater(customFiles.pick('Custom JSON'), throwsFormatException);
    await expectLater(journeyFiles.pick('Journey JSON'), throwsFormatException);
    expect(root.listSync(), isEmpty);
  });
  test('bounded UTF-8 and safe filename fail closed before transfer', () async {
    final channel =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var calls = 0;
    channel.setMockMethodCallHandler(AppleRecipeFiles.channel, (call) async {
      calls++;
      return Uint8List.fromList([255, 254]);
    });
    addTearDown(
      () => channel.setMockMethodCallHandler(AppleRecipeFiles.channel, null),
    );
    const api = AppleRecipeFiles();
    await expectLater(api.pick(limit: 0), throwsArgumentError);
    await expectLater(
      api.pick(limit: AppleRecipeFiles.maxBytes + 1),
      throwsArgumentError,
    );
    await expectLater(
      api.export('../escape.json', '{}', limit: 20),
      throwsFormatException,
    );
    await expectLater(
      api.export('file.json', 'x' * 21, limit: 20),
      throwsFormatException,
    );
    expect(calls, 0);
    await expectLater(api.pick(limit: 10), throwsFormatException);
    await expectLater(api.pick(limit: 1), throwsFormatException);
    expect(calls, 2);
  });
}
