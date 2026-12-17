// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_reader.dart';

void main() {
  const catalog = (
    categories: {'calm': 'Calm & steadiness'},
    lines: [
      {'id': 'public:example', 'category': 'calm', 'text': 'Public calm'},
      {
        'id': 'starter:calm:1',
        'category': 'calm',
        'text': 'Archived starter',
        'archived': true,
      },
    ],
  );

  test('notification action IDs select only known local routes', () {
    for (final name in ['affirmations', 'morning', 'reality']) {
      expect(
        PracticeReaderDestination.fromAction(name)?.route,
        'practice/$name',
      );
    }
    expect(PracticeReaderDestination.fromAction('https://example.com'), isNull);
    expect(PracticeReaderDestination.fromAction('dream'), isNull);
  });

  testWidgets('imported and public favorites are readable and searchable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeReader(
          destination: PracticeReaderDestination.affirmations,
          loadLibrary: () async => {
            'custom': [
              {
                'id': 'custom:example',
                'category': 'calm',
                'text': 'My private line',
              },
            ],
            'favorites': [
              'custom:example',
              'starter:calm:1',
              'missing:example',
            ],
          },
          loadCatalog: () async => catalog,
          importBackup: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Public calm'), findsOneWidget);
    expect(find.text('Archived starter'), findsNothing);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('My private line'), findsOneWidget);
    expect(find.text('Archived starter'), findsOneWidget);
    expect(find.textContaining('references are still saved'), findsOneWidget);
    expect(find.text('Public calm'), findsNothing);
    await tester.enterText(find.byType(TextField), 'private');
    await tester.pumpAndSettle();
    expect(find.text('My private line'), findsOneWidget);
    expect(find.text('Archived starter'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the exact abundance affirmation is searchable from the offline catalog',
    (tester) async {
      const id = 'public:p-639146321c5e181db5f6';
      const text =
          'I am happy, healthy, wealthy, and abundant in all things in all ways!!';
      final offline = await tester.runAsync(() => loadPracticeCatalog());
      final entry = offline!.lines.singleWhere((row) => row['id'] == id);
      expect(entry['text'], text);
      expect(entry['category'], 'gratitude');
      expect(entry['archived'], isNot(true));
      expect(
        morningAffirmationScript({
          'favorites': [id],
        }, offline),
        text,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeReader(
            destination: PracticeReaderDestination.affirmations,
            loadLibrary: () async => {},
            loadCatalog: () async => offline,
            importBackup: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'wealthy, and abundant',
      );
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'all three approved health affirmations open from the offline catalog',
    (tester) async {
      const approved = {
        "public:p-35d040a72a326c071bdf": "Every cell in my body resonates in perfect harmony with my higher self. I am in perfect health and full of vitality.",
        "public:p-1fb175b49f997173b1f1":
            "My body digests all food with comfort and ease.",
        "public:p-07044c99757e54fc5ead":
            "My immune defenses are strong, and my body is well protected.",
      };
      final offline = (await tester.runAsync(() => loadPracticeCatalog()))!;
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeReader(
            destination: PracticeReaderDestination.affirmations,
            loadLibrary: () async => {},
            loadCatalog: () async => offline,
            importBackup: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final entry in approved.entries) {
        final row = offline.lines.singleWhere(
          (line) => line['id'] == entry.key,
        );
        expect(row['text'], entry.value);
        expect(row['archived'], isNot(true));
        expect(
          morningAffirmationScript({
            'favorites': [entry.key],
          }, offline),
          entry.value,
        );
        await tester.enterText(
          find.byType(TextField).first,
          entry.value.split(' ').take(5).join(' '),
        );
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('My Morning preserves order and refreshes after import', (
    tester,
  ) async {
    var hasData = false;
    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeReader(
          destination: PracticeReaderDestination.morning,
          loadCatalog: () async => catalog,
          loadLibrary: () async {
            loads++;
            return {
              'routine': [
                if (hasData) ...[
                  {'kind': 'custom', 'text': 'Breathe gently'},
                  {
                    'kind': 'function',
                    'subject': 'OCF-BOD-003',
                    'command': 'primary',
                    'guide': {
                      'snapshot': {
                        'fields': {
                          'command.primary.spoken_cue': 'PLUS COMFORT',
                        },
                      },
                    },
                  },
                  {'kind': 'hplus', 'text': 'Historical cue'},
                ],
              ],
            };
          },
          importBackup: () async => hasData = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No routine yet'), findsOneWidget);
    await tester.tap(find.text('Import website backup'));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(
      tester.getTopLeft(find.text('Breathe gently')).dy,
      lessThan(tester.getTopLeft(find.text('PLUS COMFORT')).dy),
    );
    expect(
      tester.getTopLeft(find.text('PLUS COMFORT')).dy,
      lessThan(tester.getTopLeft(find.text('Historical cue')).dy),
    );
    expect(find.textContaining('Historical Human Plus'), findsOneWidget);
  });
  testWidgets('reality reminder lands on a usable check, not playback', (
    tester,
  ) async {
    var imports = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeReader(
          destination: PracticeReaderDestination.reality,
          loadLibrary: () async =>
              throw StateError('No reading library needed.'),
          importBackup: () async => imports++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Am I dreaming?'), findsOneWidget);
    await tester.tap(find.text('Build the habit'));
    await tester.pumpAndSettle();
    for (final title in [
      'Make odd moments your cue',
      'A roof as a mental cue',
      'When a nightmare feels familiar',
      'Finger through palm',
      'Finger stretch',
      'Pinch nose and breathe',
      'Imagine floating',
    ]) {
      final row = find.text(title);
      await tester.scrollUntilVisible(row, 125);
      expect(row, findsOneWidget);
    }
    expect(find.textContaining('Never actually jump'), findsOneWidget);
    expect(imports, 0);
  });
}
