// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 300 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(finder, findsOneWidget);
}

void main() {
  testWidgets(
    'named preview and bed change preserve the distinct working draft',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-named-edit-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final library = ManagedLibrary(root);
      final shelf = MorningSessionStore(library);
      final draftFile = File('${root.path}/session-timeline.json');
      Future<LocalAudio> bed(String title) async {
        final bytes = utf8.encode(title);
        final audio = LocalAudio(
          sha256.convert(bytes).toString(),
          'wav',
          title,
          MediaRole.signalBed,
          60,
        );
        final path = '${root.path}/media/${audio.key}';
        await File(path).create(recursive: true);
        await File(path).writeAsBytes(bytes);
        await File('$path.json').writeAsString(jsonEncode(audio.toJson()));
        return audio;
      }

      final beds = (await tester.runAsync(
        () async => [
          await bed('Old bed'),
          await bed('New bed'),
          await bed('Draft bed'),
        ],
      ))!;
      final old = beds[0], replacement = beds[1];
      SessionTimeline make(String title, LocalAudio bed) => SessionTimeline(
        title: title,
        blocks: [
          SessionSegment(
            title: 'Audio block',
            bedKey: bed.key,
            voices: [],
            fixedFrames: timelineRate,
          ),
        ],
      );
      final named = make('Named session', old);
      final draftBytes = (await tester.runAsync(() async {
        await TimelineStore(root)
            .write(make('Separate working draft', beds[2]), []);
        return draftFile.readAsBytes();
      }))!;
      var saved = (await tester.runAsync(() async {
        final record = await shelf.saveTimeline(named);
        await shelf.pin(record.id);
        return record;
      }))!;
      final originalId = saved.id;
      TimelinePlayback? preview;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  preview = await Navigator.of(context).push<TimelinePlayback>(
                    MaterialPageRoute(
                      builder: (_) => TimelinePage(
                        library: library,
                        media: beds,
                        starter: named,
                        editingNamedSession: true,
                        saveNamedSession: (selection) async {
                          saved = await shelf.replaceNamedTimeline(
                            saved.id,
                            selection.timeline,
                          );
                        },
                      ),
                    ),
                  );
                },
                child: const Text('Open named editor'),
              ),
            ),
          ),
        ),
      );
      Future<void> swapBed() async {
        await tester.runAsync(() async {
          await tester.tap(find.text('Open named editor'));
          await tester.pump();
        });
        await waitFor(tester, find.byTooltip('Edit block 1'));
        await tester.pumpAndSettle();
        expect(find.text('Keep as current timeline'), findsNothing);
        expect(find.text('Save timeline'), findsNothing);
        await tester.tap(find.byTooltip('Edit block 1'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('New bed').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save block'));
        await tester.tap(find.text('Save block'));
        await tester.pumpAndSettle();
      }

      await swapBed();
      await tester.ensureVisible(find.text('Play timeline'));
      await tester.runAsync(() => tester.tap(find.text('Play timeline')));
      await waitFor(tester, find.text('Open named editor'));
      await tester.pumpAndSettle();
      expect(preview!.timeline.blocks.single.bedKey, replacement.key);
      expect(
        await tester.runAsync(draftFile.readAsBytes),
        orderedEquals(draftBytes),
      );
      expect((await tester.runAsync(shelf.pinned))!.single.id, originalId);

      await swapBed();
      await tester.runAsync(() => tester.tap(find.text('Save changes')));
      await waitFor(tester, find.text('Saved session updated.'));
      expect(
        await tester.runAsync(draftFile.readAsBytes),
        orderedEquals(draftBytes),
      );
      final pin = (await tester.runAsync(shelf.pinned))!.single;
      expect(pin.id, saved.id);
      expect(pin.id, isNot(originalId));
      expect(pin.recipe!.timeline!.blocks.single.bedKey, replacement.key);
      final oldFile = File('${root.path}/media/${old.key}');
      expect(await tester.runAsync(oldFile.exists), isTrue);
      await tester.runAsync(() => RecordingRemoval(library).remove(old));
      expect(await tester.runAsync(oldFile.exists), isFalse);
      expect(
        await tester.runAsync(draftFile.readAsBytes),
        orderedEquals(draftBytes),
      );
    },
  );
}
