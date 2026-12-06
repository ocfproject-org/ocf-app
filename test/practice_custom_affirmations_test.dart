// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';

const _catalog = (
  categories: {'calm': 'Calm & steadiness', 'gratitude': 'Gratitude'},
  lines: <JsonObject>[
    {'id': 'public:z', 'category': 'calm', 'text': 'Zebra calm'},
    {'id': 'public:b', 'category': 'gratitude', 'text': 'Bright gratitude'},
    {'id': 'public:a', 'category': 'calm', 'text': 'Apple calm'},
  ],
);

Future<void> _tapDropdown(
  WidgetTester tester,
  Finder field,
  String value,
) async {
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('category, search and sorting apply to the same list', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(820, 980));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeReader(
          destination: PracticeReaderDestination.affirmations,
          loadLibrary: () async => {},
          loadCatalog: () async => _catalog,
          importBackup: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zebra calm')).dy,
      lessThan(tester.getTopLeft(find.text('Apple calm')).dy),
    );
    final category = find.byType(DropdownButtonFormField<String>);
    await _tapDropdown(tester, category, 'Calm & steadiness');
    expect(find.text('Bright gratitude'), findsNothing);
    final sort = find.widgetWithText(InputDecorator, 'Sort by');
    await _tapDropdown(tester, sort, 'A–Z');
    expect(
      tester.getTopLeft(find.text('Apple calm')).dy,
      lessThan(tester.getTopLeft(find.text('Zebra calm')).dy),
    );
    await _tapDropdown(tester, sort, 'Z–A');
    expect(
      tester.getTopLeft(find.text('Zebra calm')).dy,
      lessThan(tester.getTopLeft(find.text('Apple calm')).dy),
    );
    await tester.enterText(find.byType(TextField), 'apple');
    await tester.pumpAndSettle();
    expect(find.text('Apple calm'), findsOneWidget);
    expect(find.text('Zebra calm'), findsNothing);
    await _tapDropdown(tester, category, 'Gratitude');
    expect(find.text('No matching affirmations.'), findsOneWidget);
  });

  testWidgets('add, edit and confirm removal from My affirmations', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const id = 'custom:20000000-0000-4000-8000-000000000001';
    final saved = <JsonObject>[];
    var requestedDelete = false;
    var savedCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: PracticeReader(
          destination: PracticeReaderDestination.affirmations,
          loadLibrary: () async => {'custom': saved.toList()},
          loadCatalog: () async => _catalog,
          importBackup: () async {},
          saveAffirmation:
              ({
                String? id,
                required String text,
                required String category,
              }) async {
                savedCalls++;
                final row = {
                  'id': 'custom:20000000-0000-4000-8000-000000000001',
                  'text': text,
                  'category': category,
                };
                if (id == null) {
                  saved.add(row);
                } else {
                  saved[saved.indexWhere((item) => item['id'] == id)] = row;
                }
                return row['id']!;
              },
          removeAffirmation: (value) async {
            expect(value, id);
            requestedDelete = true;
            saved.removeWhere((row) => row['id'] == value);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.text('Add affirmation');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    final save = find.text('Save affirmation');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(savedCalls, 0);
    expect(find.text('Enter your affirmation.'), findsOneWidget);
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      '  I can try again.  ',
    );
    final dialogCategory = find.descendant(
      of: dialog,
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await _tapDropdown(tester, dialogCategory, 'Gratitude');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved.single['text'], 'I can try again.');
    expect(saved.single['category'], 'gratitude');
    final list = find.byType(Scrollable).first;
    final line = find.text('I can try again.');
    await tester.scrollUntilVisible(line, 220, scrollable: list);
    expect(line, findsOneWidget);
    final menu = find.byTooltip('Personal affirmation options');
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit affirmation'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      'I can start again.',
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved.single['id'], id);
    expect(saved.single['text'], 'I can start again.');
    await tester.scrollUntilVisible(
      find.text('I can start again.'),
      220,
      scrollable: list,
    );
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete affirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(requestedDelete, isFalse);
    expect(saved, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
