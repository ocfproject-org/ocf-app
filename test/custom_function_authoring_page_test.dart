// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/custom_function_authoring_page.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_starter.dart';

void main() {
  final starter = CustomFunctionStarter.fromBundledCatalog(
    File('assets/personal/en-US.json').readAsStringSync(),
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String id, String text) async {
    final finder = find.byKey(ValueKey(id));
    await tester.ensureVisible(finder);
    await tester.enterText(finder, text);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'author slots and full cue, preview exact blocks, then explicitly save/share',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 660));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      CustomFunctionRecipe? saved;
      String? shared;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomFunctionAuthoringPage(
            starter: starter,
            copy: (key) => key.name,
            sectionLabel: (id) => id,
            takeReadinessLabel: (ready, total) => 'recordings $ready/$total',
            onSave: (recipe) async {
              saved = recipe;
            },
            onShare: (json) async {
              shared = json;
              return true;
            },
          ),
        ),
      );
      await tap(tester, find.text('review'));
      expect(find.text('invalidDraft'), findsOneWidget);
      await enter(tester, 'name', 'A custom function');
      await enter(tester, 'description', 'Local community draft');
      await enter(tester, 'slot.opener', 'Begin in your own words.');
      await enter(tester, 'slot.body', 'Say Calm now.\nRest.');
      await enter(tester, 'slot.closer', 'Finish.');
      await tap(tester, find.text('addCue'));
      await enter(tester, 'cue.custom-1.role', 'activate');
      await enter(tester, 'cue.custom-1.display', 'CALM');
      await enter(tester, 'cue.custom-1.spoken', 'Calm now');
      await enter(tester, 'cue.custom-1.pronunciation', 'calm');
      // Cue must be explicitly linked to a slot.
      await tap(tester, find.text('review'));
      expect(find.text('invalidDraft'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('cue.custom-1.body')));
      await tap(tester, find.text('review'));
      expect(find.text('orderedSections'), findsOneWidget);
      expect(find.text('body-comfort'), findsOneWidget);
      expect(find.text('transmutation-box'), findsOneWidget);
      expect(find.text('focus11-body'), findsOneWidget);
      expect(find.text('function-closer'), findsOneWidget);
      expect(
        find.text(
          'recordings 0/' + (starter.sharedPromptKeys.length + 3).toString(),
        ),
        findsOneWidget,
      );
      expect(saved, isNull);
      expect(shared, isNull);
      await tap(tester, find.text('save'));
      expect(saved, isNotNull);
      expect(saved!.title, 'A custom function');
      expect(
        saved!.slots[CustomFunctionSlot.body]!.text,
        'Say Calm now.\nRest.',
      );
      expect(saved!.slots[CustomFunctionSlot.body]!.cueIds, ['cue.custom-1']);
      expect(saved!.cues.single.display, 'CALM');
      expect(saved!.cues.single.spoken, 'Calm now');
      expect(find.text('saved'), findsOneWidget);
      await tap(tester, find.text('share'));
      expect(CustomFunctionRecipe.decode(shared!).encode(), saved!.encode());
      expect(find.text('shared'), findsOneWidget);
      final firstRevision = saved!;
      await tap(tester, find.text('edit'));
      await enter(tester, 'name', 'Revised custom function');
      await tap(tester, find.text('review'));
      await tap(tester, find.text('save'));
      expect(saved!.id, firstRevision.id);
      expect(saved!.parentRevision, firstRevision.revision);
      expect(saved!.revision, isNot(firstRevision.revision));
    },
  );

  testWidgets(
    'imported recipe remains unchanged when editing creates new revision',
    (tester) async {
      final initial = CustomFunctionRecipe.decode(
        CustomFunctionRecipe.create(
          title: 'Imported',
          template: starter.ref,
          slots: {
            for (final slot in CustomFunctionSlot.values)
              slot: CustomFunctionWording('My ' + slot.name, []),
          },
          cues: [],
        ).encode(),
      );
      CustomFunctionRecipe? result;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomFunctionAuthoringPage(
            starter: starter,
            initial: initial,
            copy: (key) => key.name,
            sectionLabel: (id) => id,
            takeReadinessLabel: (ready, total) => 'recordings $ready/$total',
            verifiedTakes: starter.requiredTakePrompts(initial).values.toSet(),
            onSave: (recipe) async {
              result = recipe;
            },
          ),
        ),
      );
      await enter(tester, 'slot.body', 'Changed body');
      await tap(tester, find.text('review'));
      final total = starter.sharedPromptKeys.length + 3;
      expect(find.text('recordings ${total - 1}/$total'), findsOneWidget);
      expect(result, isNull);
      await tap(tester, find.text('save'));
      expect(result!.id, initial.id);
      expect(result!.parentRevision, initial.revision);
      expect(result!.revision, isNot(initial.revision));
      expect(initial.slots[CustomFunctionSlot.body]!.text, 'My body');
      expect(result!.slots[CustomFunctionSlot.body]!.text, 'Changed body');
    },
  );
  testWidgets('canceled share retains review and never reports success', (
    tester,
  ) async {
    final initial = CustomFunctionRecipe.create(
      title: 'Imported',
      template: starter.ref,
      slots: {
        for (final slot in CustomFunctionSlot.values)
          slot: CustomFunctionWording('My ' + slot.name, []),
      },
      cues: [],
    );
    var saveCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomFunctionAuthoringPage(
          starter: starter,
          initial: initial,
          copy: (key) => key.name,
          sectionLabel: (id) => id,
          takeReadinessLabel: (ready, total) => 'recordings $ready/$total',
          onSave: (recipe) async {
            saveCount++;
          },
          onShare: (recipe) async => false,
        ),
      ),
    );
    await tap(tester, find.text('review'));
    await tap(tester, find.text('share'));
    expect(find.text('shareCancelled'), findsOneWidget);
    expect(find.text('shared'), findsNothing);
    expect(find.text('orderedSections'), findsOneWidget);
    expect(saveCount, 0);
  });
}
