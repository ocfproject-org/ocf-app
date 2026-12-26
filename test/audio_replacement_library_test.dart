// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup_store.dart';

import 'saved_bed_replacement_test.dart' show seedBedReplacementAudio;

void main() {
  final isolated = Platform.environment['OCF_BED_SWAP_WIDGET'];
  testWidgets(
    'Library replaces the saved and open mix, working blocks, and deletes the old source',
    (tester) async {
      expect(Platform.environment['XDG_DATA_HOME'], '$isolated/data');
      expect(Platform.environment['XDG_CONFIG_HOME'], '$isolated/config');
      await tester.binding.setSurfaceSize(const Size(420, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory('$isolated/data/ocf-preview');
      final library = ManagedLibrary(root);
      final shelf = MorningSessionStore(library);
      late LocalAudio old, fresh;
      late MorningSession original;
      await tester.runAsync(() async {
        old = await seedBedReplacementAudio(root, 'Original Focus Bed', 20);
        fresh = await seedBedReplacementAudio(
          root,
          'Replacement Focus Bed',
          24,
        );
        original = await shelf.saveTimeline(
          SessionTimeline(
            title: 'Exact Listening Session',
            blocks: [
              for (final name in ['First focus block', 'Second focus block'])
                SessionSegment(
                  title: name,
                  bedKey: old.key,
                  loopBed: true,
                  fixedFrames: 6 * timelineRate,
                  voices: [],
                ),
            ],
          ),
        );
        final draft = original.recipe!.timeline!;
        await TimelineStore(root).write(draft, [draft.blocks.first]);
        final mix = MixDraft()..files[1] = old.key;
        await mix.save(root);
        await shelf.deleteLocalSession(original.id);
        original = await shelf.saveTimeline(
          SessionTimeline(
            title: 'Unrelated named recording',
            blocks: [
              SessionSegment(
                title: 'Another intro',
                bedKey: fresh.key,
                fixedFrames: 2 * timelineRate,
                voices: [],
              ),
            ],
          ),
        );
        await shelf.pin(original.id);
        await File('${root.path}/welcome-v1-dismissed').writeAsString('1');
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const ListeningPage(
              themeMode: ThemeMode.system,
              onThemeChanged: null,
            ),
          ),
        );
        await ManagedLibrary.open();
        for (var i = 0; i < 80; i++) {
          await tester.pump(const Duration(milliseconds: 15));
          await Future<void>.delayed(const Duration(milliseconds: 8));
        }
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library').last);
      await tester.pumpAndSettle();
      Future<void> reveal(Finder target) async {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            target,
            180,
            scrollable: find.byType(Scrollable).last,
          );
        }
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
        await tester.pumpAndSettle();
        expect(target.hitTestable(), findsOneWidget);
      }

      Future<void> trigger(Finder action, Finder expected) async {
        await tester.runAsync(() async {
          await tester.tap(action);
          for (var i = 0; i < 160; i++) {
            await tester.pump(const Duration(milliseconds: 10));
            if (expected.evaluate().isNotEmpty) break;
            await Future<void>.delayed(const Duration(milliseconds: 8));
          }
        });
        await tester.pumpAndSettle();
        expect(expected, findsOneWidget);
      }

      final options = find.byTooltip('Options for Original Focus Bed');
      await reveal(options);
      await tester.tap(options);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete recording…'));
      await tester.pumpAndSettle();
      final all = find.text('Replace in all uses');
      await trigger(find.widgetWithText(TextButton, 'Delete recording'), all);
      expect(find.text('the saved mix'), findsOneWidget);
      expect(find.text('the open mix'), findsOneWidget);
      await reveal(all);
      final route = find.widgetWithText(AppBar, 'Replace in all uses');
      await trigger(all, route);
      final libraryChoice = find.widgetWithText(OutlinedButton, 'Library');
      await reveal(libraryChoice);
      final freshLabel = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Replacement Focus Bed'),
      );
      final replace = find.widgetWithText(
        FilledButton,
        'Replace and delete original',
      );
      await tester.runAsync(() async {
        await tester.tap(libraryChoice);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(freshLabel);
        for (var i = 0; i < 160; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (i > 5 &&
              find.byType(AlertDialog).evaluate().isEmpty &&
              find.byType(LinearProgressIndicator).evaluate().isEmpty)
            break;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The replacement could not be completed. Choose the recording again to review the current uses.',
        ),
        findsNothing,
      );
      await reveal(find.text('Working timeline blocks: 2'));
      await reveal(find.text('Reusable blocks: 1'));
      await reveal(replace);
      await trigger(
        replace,
        find.text('Audio replaced. The original recording was deleted.'),
      );
      await tester.runAsync(() async {
        expect(File(library.pathOf(old)).existsSync(), isFalse);
        expect(File(library.pathOf(fresh)).existsSync(), isTrue);
        final mix = (await MixDraft.load(root))!;
        expect(mix.files[1], fresh.key);
        final draft = await TimelineStore(root).read();
        expect(
          draft.timeline.blocks.every((block) => block.bedKey == fresh.key),
          isTrue,
        );
        expect(draft.presets.single.bedKey, fresh.key);
        expect(await WebBackupStore(root).morningPins(), [original.id]);
      });
      expect(tester.takeException(), isNull);
    },
    skip: isolated == null || !Platform.isLinux,
  );
}
