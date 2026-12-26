// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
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
    'editing and explicitly deleting a bed shrinks the verified backup only as expected',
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
      Future<LocalAudio> bed(String title, int seconds) async {
        final pcmBytes = seconds * timelineRate * 2;
        final wav = ByteData(44 + pcmBytes)
          ..setUint32(0, 0x52494646)
          ..setUint32(4, 36 + pcmBytes, Endian.little)
          ..setUint32(8, 0x57415645)
          ..setUint32(12, 0x666d7420)
          ..setUint32(16, 16, Endian.little)
          ..setUint16(20, 1, Endian.little)
          ..setUint16(22, 1, Endian.little)
          ..setUint32(24, timelineRate, Endian.little)
          ..setUint32(28, timelineRate * 2, Endian.little)
          ..setUint16(32, 2, Endian.little)
          ..setUint16(34, 16, Endian.little)
          ..setUint32(36, 0x64617461)
          ..setUint32(40, pcmBytes, Endian.little);
        final bytes = wav.buffer.asUint8List();
        final audio = LocalAudio(
          sha256.convert(bytes).toString(),
          'wav',
          title,
          MediaRole.signalBed,
          seconds.toDouble(),
        );
        final path = '${root.path}/media/${audio.key}';
        await File(path).create(recursive: true);
        await File(path).writeAsBytes(bytes);
        await File('$path.json').writeAsString(jsonEncode(audio.toJson()));
        return audio;
      }

      final beds = (await tester.runAsync(
        () async => [
          await bed('Old bed', 8),
          await bed('New bed', 2),
          await bed('Draft bed', 3),
        ],
      ))!;
      final old = beds[0], replacement = beds[1];
      SessionTimeline make(String title, LocalAudio bed, {String? personalId}) => SessionTimeline(
        personalFunctionId: personalId,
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
      final named = make('Named session', old, personalId: 'OCF-BOD-003');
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
      final firstReopen = (await tester.runAsync(() => MorningSessionStore(library).load(originalId)))!;
      expect(firstReopen.recipe!.timeline!.personalFunctionId, 'OCF-BOD-003');
      expect(firstReopen.recipe!.timeline!.templateOrigin, isNull);
      final work = (await tester.runAsync(
        () => Directory('${root.path}/backup-test-work').create(),
      ))!;
      Future<Map<String, ({int size, String hash})>> exportEntries() async =>
          (await tester.runAsync(() async {
            final export = await prepareNativeBackup(
              source: root,
              workParent: work,
              // Keep the widget suite independent of a packaged native engine.
              inspectAudio: (path) async =>
                  (await File(path).length() - 44) / (timelineRate * 2),
            );
            try {
              expect(export.sessions, 1);
              expect(export.unresolvedMedia, 0);
              final checked = await NativeBackupArchive.read(
                archive: export.file,
                workParent: work,
              );
              try {
                final path = 'session-packs/${saved.id}/session.json';
                final recipe = await File('${root.path}/$path').readAsBytes();
                expect(checked.inventory.entries[path]!.hash, sha256.convert(recipe).toString());
                expect(jsonDecode(utf8.decode(recipe))['timeline']['personalFunctionId'], 'OCF-BOD-003');
                return checked.inventory.entries;
              } finally {
                await checked.stage.delete(recursive: true);
              }
            } finally {
              await export.dispose();
            }
          }))!;
      final beforeEdit = await exportEntries();
      final oldPath = 'media/${old.key}';
      final oldSidecar = '$oldPath.json';
      final originalRecipe = 'session-packs/$originalId/session.json';
      expect(
        beforeEdit.keys,
        containsAll([oldPath, oldSidecar, originalRecipe]),
      );
      final blocked = await tester.runAsync(() async {
        try {
          await RecordingRemoval(library).remove(old);
        } on AudioInUse catch (error) {
          return error;
        }
      });
      expect(blocked?.sessions.single.id, originalId);
      expect(blocked?.sessions.single.title, 'Named session');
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
        final libraryPicker = find.widgetWithText(OutlinedButton, 'Library').first;
        await tester.ensureVisible(libraryPicker);
        await tester.tap(libraryPicker.hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('New bed')).hitTestable());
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
      expect(pin.recipe!.timeline!.personalFunctionId, 'OCF-BOD-003');
      expect(pin.recipe!.timeline!.templateOrigin, isNull);
      final afterEdit = await exportEntries();
      final updatedRecipe = 'session-packs/${saved.id}/session.json';
      expect(afterEdit.keys, contains(updatedRecipe));
      expect(afterEdit.keys, isNot(contains(originalRecipe)));
      expect(afterEdit.keys.where((p) => p.startsWith('session-packs/')), [
        updatedRecipe,
      ]);
      expect(afterEdit[oldPath], beforeEdit[oldPath]);
      expect(afterEdit[oldSidecar], beforeEdit[oldSidecar]);
      final oldFile = File('${root.path}/$oldPath');
      expect(await tester.runAsync(oldFile.exists), isTrue);
      await tester.runAsync(() => RecordingRemoval(library).remove(old));
      expect(await tester.runAsync(oldFile.exists), isFalse);
      final afterDelete = await exportEntries();
      final expected = Map.of(afterEdit)
        ..remove(oldPath)
        ..remove(oldSidecar);
      expect(afterDelete, expected);
      int payloadBytes(Map<String, ({int size, String hash})> entries) =>
          entries.values.fold(0, (sum, entry) => sum + entry.size);
      expect(
        payloadBytes(afterEdit) - payloadBytes(afterDelete),
        afterEdit[oldPath]!.size + afterEdit[oldSidecar]!.size,
      );
      expect(afterDelete.keys, contains('media/${replacement.key}'));
      expect(afterDelete.keys, contains('media/${beds[2].key}'));
      expect(
        await tester.runAsync(draftFile.readAsBytes),
        orderedEquals(draftBytes),
      );
    },
  );
}
