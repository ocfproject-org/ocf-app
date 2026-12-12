// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_references_dialog.dart';
import 'package:ocf_preview/recording_removal.dart';

void main() {
  testWidgets(
    'working and saved blocks show actual names with distinct Edit actions',
    (tester) async {
      const working = (
        timelineTitle: 'Morning working copy',
        index: 1,
        blockTitle: 'Focus warmup',
        recipe: 'a',
      );
      const preset = (
        timelineTitle: null,
        index: 2,
        blockTitle: 'Focus warmup',
        recipe: 'b',
      );
      TimelineAudioReference? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AudioReferencesDialog(
                    title: 'Old bed',
                    references: AudioInUse({}, [], blocks: [working, preset]),
                    editBlock: (reference) async {
                      picked = reference;
                    },
                  ),
                ),
                child: const Text('Open'),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Working timeline “Morning working copy” · Block 2: “Focus warmup”',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Saved building block 3: “Focus warmup”'),
        findsOneWidget,
      );
      expect(find.text('Edit block'), findsNWidgets(2));
      await tester.tap(find.text('Edit block').last);
      await tester.pumpAndSettle();
      expect(picked, preset);
    },
  );

  testWidgets(
    'names every blocking session and sends Edit to the selected ID',
    (tester) async {
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AudioReferencesDialog(
                    title: 'Large bed',
                    references: AudioInUse(
                      {'the open mix'},
                      [
                        (id: 'one', title: 'Evening plan', imported: false),
                        (id: 'two', title: 'Morning plan', imported: false),
                        (id: 'legacy', title: 'Saved mix', imported: false),
                        (
                          id: 'imported',
                          title: 'Imported pack',
                          imported: true,
                        ),
                      ],
                    ),
                    editableIds: {'one', 'two'},
                    editSession: (id) async {
                      picked = id;
                    },
                  ),
                ),
                child: const Text('Open'),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Evening plan'), findsOneWidget);
      expect(find.text('Morning plan'), findsOneWidget);
      expect(find.text('the open mix'), findsOneWidget);
      expect(find.textContaining('was not deleted'), findsOneWidget);
      expect(find.text('Edit'), findsNWidgets(2));
      expect(find.text('Saved mix'), findsOneWidget);
      expect(find.text('Cannot be edited here'), findsOneWidget);
      expect(find.text('Imported pack'), findsOneWidget);
      expect(find.text('Protected imported session'), findsOneWidget);
      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();
      expect(picked, 'two');
    },
  );
}
