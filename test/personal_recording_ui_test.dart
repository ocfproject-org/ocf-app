// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/recording.dart';

void main() {
  testWidgets('search by title or ID and return a non-starter function', (
    tester,
  ) async {
    final catalog = PersonalFunctionCatalog.decode(
      File('assets/personal/en-US.json').readAsStringSync(),
    );
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  final plan = await Navigator.of(context)
                      .push<PersonalFunctionPlan>(
                        MaterialPageRoute(
                          builder: (_) => PersonalFunctionPicker(
                            functions: catalog.functions,
                            selectedId: 'OCF-BOD-003',
                          ),
                        ),
                      );
                  selected = plan?.id;
                },
                child: const Text('Open picker'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' not a function ');
    await tester.pumpAndSettle();
    expect(find.text('No matching functions'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Energy Ball');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Energy Ball'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' ocf-exp-007 ');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Energy Ball'));
    await tester.pumpAndSettle();
    expect(selected, 'OCF-EXP-007');
  });

  testWidgets('a long script scrolls without moving the recording controls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var played = false;
    final text = List.generate(
      200,
      (i) => 'Recording prompt line $i.',
    ).join('\n');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuidedRecordingLayout(
            wording: text,
            controls: [
              OutlinedButton(
                onPressed: () => played = true,
                child: const Text('Audition recording'),
              ),
              const FilledButton(
                onPressed: null,
                child: Text('Accept this take'),
              ),
              OutlinedButton(
                onPressed: () {},
                child: const Text('Discard this draft'),
              ),
            ],
          ),
        ),
      ),
    );
    final button = find.text('Audition recording');
    final before = tester.getCenter(button);
    await tester.drag(
      find.byKey(const Key('guided-recording-script')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(button), before);
    await tester.tap(button);
    expect(played, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('every action can fully enter the viewport at 200% text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final tapped = <String>[];
    const actions = [
      'Audition recording',
      'Accept this take',
      'Discard this draft',
    ];
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          appBar: AppBar(title: const Text('Function body')),
          body: GuidedRecordingLayout(
            wording: List.filled(90, 'This is a long prompt.').join(' '),
            controls: [
              for (final action in actions)
                FilledButton(
                  onPressed: () => tapped.add(action),
                  child: Text(action),
                ),
              const Text('Playback completion unlocks acceptance.'),
            ],
          ),
        ),
      ),
    );
    final controls = find.byKey(const Key('guided-recording-controls'));
    for (final name in actions) {
      final action = find.widgetWithText(FilledButton, name);
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      final viewport = tester.getRect(controls);
      final button = tester.getRect(action);
      expect(button.top, greaterThanOrEqualTo(viewport.top - .01));
      expect(button.bottom, lessThanOrEqualTo(viewport.bottom + .01));
      await tester.tap(action);
    }
    expect(tapped, actions);
    expect(tester.takeException(), isNull);
  });
}
