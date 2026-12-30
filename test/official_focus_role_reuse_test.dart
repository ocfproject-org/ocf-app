// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/saved_bed_replacement_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

class _OfflineFocusClient implements HttpClient {
  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected network method: ${invocation.memberName}');
}

void main() {
  test('the installer API reuses Ambience before any transfer and refuses a voice without modifying it', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-focus-role-service-',
    );
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final media = await Directory('${root.path}/media').create();
    for (final role in [MediaRole.ambience, MediaRole.affirmation]) {
      final bytes = <int>[102, 76, 97, 67, role.index];
      final hash = sha256.convert(bytes).toString();
      final bed = OfficialFocusBed.decode(
        jsonEncode({
          'schema': 1,
          'beds': [
            {
              'level': 10,
              'tag': 'focus-beds-0.3.0',
              'bytes': bytes.length,
              'seconds': 1200,
              'sha256': hash,
            },
          ],
        }),
      ).single;
      final item = LocalAudio(hash, 'flac', 'Kept user title', role, 1200);
      final file = await File('${media.path}/${item.key}').writeAsBytes(bytes);
      final side = await File('${file.path}.json')
          .writeAsString(jsonEncode(item.toJson()));
      final before = await side.readAsBytes();
      final transfer = OfficialTransfer(client: _OfflineFocusClient());
      addTearDown(transfer.close);
      final result = installOfficialFocusBed(
        library,
        bed,
        transfer,
        (_, _) => fail('Unexpected cached-asset transfer'),
      );
      if (role == MediaRole.ambience) {
        final cached = await result;
        expect(cached.toJson(), item.toJson());
        expect(library.pathOf(cached), file.path);
      } else {
        await expectLater(
          result,
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'voice conflict',
              contains('Affirmation'),
            ),
          ),
        );
      }
      expect(await side.readAsBytes(), before);
      expect(await file.readAsBytes(), bytes);
      expect(await Directory('${root.path}/intake').exists(), isFalse);
    }
  });

  for (final bulk in [false, true]) {
    final kind = bulk ? 'bulk' : 'regular';
    testWidgets(
      'exact Ambience reuses $kind picker; Voice conflicts and same-name files do not match',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(520, 1600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-focus-role-widget-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final library = ManagedLibrary(root);
        final media = Directory('${root.path}/media')..createSync();
        LocalAudio seed(List<int> bytes, String name, MediaRole role) {
          final item = LocalAudio(
            sha256.convert(bytes).toString(),
            'flac',
            name,
            role,
            1200,
          );
          final file = File('${media.path}/${item.key}')
            ..writeAsBytesSync(bytes);
          File('${file.path}.json')
              .writeAsStringSync(jsonEncode(item.toJson()));
          return item;
        }

        List<int> source(int marker) => [102, 76, 97, 67, marker, 7, 8, 9];
        final ambience = seed(
          source(10),
          'Renamed personal ambience',
          MediaRole.ambience,
        );
        final voice = seed(
          source(11),
          'Keep my narration',
          MediaRole.narration,
        );
        final decoy = seed(
          source(98),
          'Focus 21 · Farfield',
          MediaRole.signalBed,
        );
        final old = seed(
          source(5),
          'Existing original bed',
          MediaRole.signalBed,
        );
        final catalogue = OfficialFocusBed.decode(
          jsonEncode({
            'schema': 1,
            'beds': [
              for (final level in [10, 11, 21])
                {
                  'level': level,
                  'tag': 'focus-beds-0.3.0',
                  'bytes': source(level).length,
                  'seconds': 1200,
                  'sha256': sha256.convert(source(level)).toString(),
                },
            ],
          }),
        );
        final sidecar = File('${media.path}/${ambience.key}.json');
        final metadataBefore = sidecar.readAsBytesSync();
        var transferRoutes = 0;
        Future<LocalAudio> offlineSave(
          OfficialFocusBed selected,
          Object ignored,
          void Function(int, int) progress,
        ) async {
          transferRoutes++;
          // Exercise the real cache guard but explicitly deny any retrieval.
          return await findInstalledOfficialFocusBed(library, selected) ??
              (throw StateError('Network prohibited by this regression'));
        }

        await tester.runAsync(
          () => tester.pumpWidget(
            MaterialApp(
              home: bulk
                  ? SavedBedReplacementPage(
                      library: library,
                      oldBed: old,
                      media: [old, ambience, voice, decoy],
                      timeline: SessionTimeline(
                        title: 'Saved session',
                        blocks: [
                          SessionSegment(
                            title: 'Direct block',
                            bedKey: old.key,
                            loopBed: true,
                            fixedFrames: timelineRate * 6,
                            voices: [],
                          ),
                        ],
                      ),
                      save: (_) async =>
                          fail('This test selects without committing'),
                      loadFocusBeds: () async => catalogue,
                      saveFocusBed: offlineSave,
                    )
                  : TimelinePage(
                      library: library,
                      media: [old, ambience, voice, decoy],
                      loadFocusBeds: () async => catalogue,
                      saveFocusBed: offlineSave,
                    ),
            ),
          ),
        );
        Future<void> drive(Finder target) async {
          final watch = Stopwatch()..start();
          while (target.evaluate().isEmpty &&
              watch.elapsed < const Duration(seconds: 4)) {
            await tester.pump(const Duration(milliseconds: 30));
            await Future<void>.delayed(const Duration(milliseconds: 8));
          }
        }

        if (!bulk) {
          final newBlock = find.text('New building block');
          final ready = find.ancestor(
            of: newBlock,
            matching: find.byWidgetPredicate(
              (w) => w is OutlinedButton && w.onPressed != null,
            ),
          );
          await tester.runAsync(() => drive(ready));
          expect(ready, findsOneWidget);
          await tester.pumpAndSettle();
          await tester.tap(newBlock);
          await tester.pumpAndSettle();
        }
        final ambienceTile = find.widgetWithText(
          ListTile,
          'Focus 10 · Farfield',
        );
        Future<void> openOfficialPresets() async {
          final presets = find.widgetWithText(OutlinedButton, 'Presets').first;
          await drive(presets);
          await tester.ensureVisible(presets);
          await tester.pumpAndSettle();
          await tester.tap(presets.hitTestable());
          // The direct route now begins real Library IO immediately. Pump the
          // transition, then wait for the actual row instead of settling an
          // indeterminate progress indicator while real IO is still pending.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          if (bulk) {
            // Bulk replacement has a real choice of Focus and bundled ambience.
            final chooser = find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Choose an official Focus bed'),
            );
            await drive(chooser);
            await tester.ensureVisible(chooser);
            await tester.tap(chooser.hitTestable());
          } else {
            expect(find.byType(AlertDialog), findsNothing);
          }
          await drive(ambienceTile);
        }
        await tester.runAsync(openOfficialPresets);
        await tester.pumpAndSettle();
        expect(ambienceTile, findsOneWidget);
        final labels = find.descendant(
          of: ambienceTile,
          matching: find.textContaining('Saved in Library'),
        );
        final selected = bulk
            ? find.text('Replacement: Renamed personal ambience')
            : find.text('Renamed personal ambience').hitTestable();
        await tester.runAsync(() async {
          await tester.tap(find.text('Focus 10 · Farfield'));
          await drive(selected);
        });
        await tester.pumpAndSettle();
        expect(
          transferRoutes,
          0,
          reason: 'a verified Ambience must not be routed to Download',
        );
        expect(selected, findsWidgets);
        expect(sidecar.readAsBytesSync(), metadataBefore);
        expect(
          File('${media.path}/${ambience.key}').readAsBytesSync(),
          source(10),
        );
        expect(Directory('${root.path}/intake').existsSync(), isFalse);
        await tester.runAsync(openOfficialPresets);
        await tester.pumpAndSettle();
        expect(labels, findsOneWidget);
        if (bulk) {
          final voiceTile = find.widgetWithText(
            ListTile,
            'Focus 11 · Farfield',
          );
          expect(tester.widget<ListTile>(voiceTile).onTap, isNull);
          expect(
            find.descendant(
              of: voiceTile,
              matching: find.textContaining('Narration'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: voiceTile,
              matching: find.byIcon(Icons.download_outlined),
            ),
            findsNothing,
          );
          final decoyTile = find.widgetWithText(
            ListTile,
            'Focus 21 · Farfield',
          );
          expect(
            find.descendant(
              of: decoyTile,
              matching: find.byIcon(Icons.download_outlined),
            ),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
