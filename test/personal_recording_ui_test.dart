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

  testWidgets('read-along accessibility follows known wording locale only', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      Future<void> show(Locale? wordingLocale) => tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: Scaffold(
            body: GuidedRecordingLayout(
              wording: 'Texte à lire.',
              wordingLocale: wordingLocale,
              controls: const [Text('Recorder controls')],
            ),
          ),
        ),
      );
      await show(null);
      final controlLocale = tester
          .getSemantics(find.text('Recorder controls'))
          .getSemanticsData()
          .locale;
      final fallbackLocale = tester
          .getSemantics(find.byType(SelectableText))
          .getSemanticsData()
          .locale;
      expect(fallbackLocale, isNot(const Locale('fr')));
      for (final locale in const [
        Locale('en', 'US'),
        Locale('es'),
        Locale('pt', 'BR'),
        Locale('fr'),
      ]) {
        await show(locale);
        expect(
          tester
              .getSemantics(find.byType(SelectableText))
              .getSemanticsData()
              .locale,
          locale,
        );
        expect(
          tester
              .getSemantics(find.text('Recorder controls'))
              .getSemanticsData()
              .locale,
          controlLocale,
        );
        expect(
          tester.widget<SelectableText>(find.byType(SelectableText)).data,
          'Texte à lire.',
        );
      }
      await show(null);
      expect(
        tester
            .getSemantics(find.byType(SelectableText))
            .getSemanticsData()
            .locale,
        fallbackLocale,
      );
    } finally {
      semantics.dispose();
    }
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

  testWidgets(
    'script font can change while record/stop stays pinned and separate',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(340, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final words = List.generate(
        120,
        (i) => 'Read these words, line $i.',
      ).join('\n');
      var recording = false;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              padding: const EdgeInsets.only(bottom: 38),
            ),
            child: child!,
          ),
          home: Scaffold(
            appBar: AppBar(title: const Text('Record a take')),
            body: StatefulBuilder(
              builder: (context, update) => GuidedRecordingLayout(
                wording: words,
                controls: [
                  for (var i = 0; i < 12; i++) Text('Secondary option $i'),
                ],
                primary: FilledButton(
                  onPressed: () => update(() => recording = !recording),
                  child: Text(recording ? 'Stop recording' : 'Record'),
                ),
              ),
            ),
          ),
        ),
      );
      final script = find.byKey(const Key('guided-recording-script'));
      final controls = find.byKey(const Key('guided-recording-controls'));
      final record = find.text('Record');
      final stop = find.text('Stop recording');
      double? font() => tester
          .widget<SelectableText>(find.byType(SelectableText))
          .style
          ?.fontSize;
      expect(font(), 16);
      final buttonY = tester.getCenter(record).dy;
      await tester.tap(find.byTooltip('Larger script text'));
      await tester.pumpAndSettle();
      expect(font(), 19);
      await tester.drag(script, const Offset(0, -310));
      await tester.drag(controls, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getCenter(record).dy, buttonY);
      expect(
        tester.getRect(script).bottom,
        lessThan(tester.getRect(record).top),
      );
      expect(tester.getRect(record).bottom, lessThan(522));
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(stop, findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(760, 360));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('guided-recording-wide')), findsOneWidget);
      expect(font(), 19);
      expect(tester.getRect(script).right, lessThan(tester.getRect(stop).left));
      await tester.tap(stop);
      await tester.pumpAndSettle();
      expect(record, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
