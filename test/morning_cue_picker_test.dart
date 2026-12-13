// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';

void main() {
  final bytes = File('assets/practice/morning-cues.json').readAsStringSync();
  test(
    'both reviewed catalogs are portable and overlapping Focus is one choice',
    () {
      final choices = parseMorningCues(bytes, {});
      expect(choices.where((x) => x.row['kind'] == 'hplus'), hasLength(65));
      final current = choices
          .where((x) => x.row['kind'] == 'function')
          .toList();
      expect(current.map((x) => x.row['subject']).toSet(), hasLength(59));
      final focus = choices.where(
        (x) => morningChoiceKey(x.row) == 'shared:plus-focus',
      );
      expect(focus, hasLength(2));
    },
  );

  test('same spoken words can identify distinct original cues', () {
    final choices = parseMorningCues(bytes, {});
    for (final entry in {
      'Plus Release': {'Release', 'Short Fix'},
      'Plus Recall': {'Recall', 'Imprint'},
    }.entries) {
      final matches = choices.where(
        (x) => x.row['kind'] == 'hplus' && x.text == entry.key,
      );
      expect(matches.map((x) => x.title), unorderedEquals(entry.value));
      expect(matches.map((x) => morningChoiceKey(x.row)).toSet(), hasLength(2));
      final routine = matches.map(newMorningCue).toList();
      expect(routine.map((row) => row['command']).toSet(), hasLength(2));
    }
  });

  testWidgets(
    'offline picker adds both sources and saves the routine in order',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var saved = <JsonObject>[];
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeReader(
            destination: PracticeReaderDestination.morning,
            loadCatalog: () async =>
                (categories: <String, String>{}, lines: <JsonObject>[]),
            loadLibrary: () async => {'routine': saved},
            importBackup: () async {},
            loadCueChoices: (library) async => parseMorningCues(bytes, library),
            saveRoutine: (_, draft) async => saved = draft.toList(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit morning routine'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a guide cue'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Plus Focus');
      await tester.pumpAndSettle();
      final focus = find.widgetWithText(ListTile, 'Plus Focus');
      final focusCue = find.descendant(
        of: focus,
        matching: find.text('Plus Focus'),
      );
      final cueStyle = tester.widget<Text>(focusCue).style!;
      expect(
        cueStyle.color,
        Theme.of(tester.element(focusCue)).colorScheme.primary,
      );
      expect(cueStyle.fontWeight, FontWeight.w600);
      await tester.tap(focusCue);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text('Plus Focus')).style, cueStyle);
      await tester.tap(find.text('Choose a guide cue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Original Human Plus'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Plus Focus');
      await tester.pumpAndSettle();
      final historicalFocus = find.widgetWithText(ListTile, 'Plus Focus');
      expect(historicalFocus, findsOneWidget);
      expect(tester.widget<ListTile>(historicalFocus).enabled, isFalse);
      expect(
        (tester.widget<ListTile>(historicalFocus).title as Text).style,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'Plus Recharge');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plus Recharge').last);
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      await tester.tap(find.text('Save routine'));
      await tester.pumpAndSettle();
      expect(saved.map((row) => row['kind']).toList(), ['function', 'hplus']);
      expect(find.text('Plus Focus'), findsOneWidget);
      final selectableCue = find.byWidgetPredicate(
        (widget) => widget is SelectableText && widget.data == 'Plus Focus',
      );
      expect(tester.widget<SelectableText>(selectableCue).style, cueStyle);
      expect(find.text('Plus Recharge'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
