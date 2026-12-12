// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_references_dialog.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

void main() {
  testWidgets(
    'stored references open the exact preset and a stale recipe does not edit another block',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-block-ref-editor-');
      addTearDown(() => root.deleteSync(recursive: true));
      final media = Directory('${root.path}/media')..createSync();
      final bytes = utf8.encode('fixture only');
      final audio = LocalAudio(
        sha256.convert(bytes).toString(),
        'wav',
        'F10 bed',
        MediaRole.signalBed,
        10,
      );
      final file = File('${media.path}/${audio.key}')..writeAsBytesSync(bytes);
      File('${file.path}.json').writeAsStringSync(jsonEncode(audio.toJson()));
      final library = ManagedLibrary(root);
      final store = TimelineStore(root);
      final second = SessionSegment(
        title: 'Saved Focus intro',
        bedKey: audio.key,
        fixedFrames: timelineRate,
        voices: [],
      );
      final first = second.rename('Working Focus intro');
      final draft = SessionTimeline(
        title: 'My actual timeline',
        blocks: [first],
      );
      final refs = (await tester.runAsync(() async {
        await store.write(draft, [second]);
        try {
          await RecordingRemoval(library).remove(audio);
        } on AudioInUse catch (error) {
          return error.blocks;
        }
        throw StateError('The referenced recording must not be deleted');
      }))!;
      expect(refs.map(timelineAudioReferenceLabel), [
        'Working timeline “My actual timeline” · Block 1: “Working Focus intro”',
        'Saved building block 1: “Saved Focus intro”',
      ]);
      Future<void> open(TimelineAudioReference ref) async {
        await tester.pumpWidget(SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            home: TimelinePage(
              library: library,
              media: [audio],
              audioReference: ref,
            ),
          ),
        );
        for (var i = 0; i < 100; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 20));
          if (find
                      .text('Saved Focus intro')
                      .hitTestable()
                      .evaluate()
                      .isNotEmpty &&
                  find.text('Block name').evaluate().isNotEmpty ||
              find.textContaining('This block changed').evaluate().isNotEmpty)
            break;
        }
        await tester.pumpAndSettle();
      }

      await open(refs.last);
      expect(
        find.widgetWithText(TextField, 'Saved Focus intro'),
        findsOneWidget,
      );
      expect(find.text('Block name'), findsOneWidget);
      await tester.pumpWidget(SizedBox.shrink());
      await tester.runAsync(
        () => store.write(draft, [second.rename('Different preset')]),
      );
      await open(refs.last);
      expect(find.text('Block name'), findsNothing);
      expect(find.textContaining('This block changed'), findsOneWidget);
      expect(file.readAsBytesSync(), bytes);
    },
  );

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
