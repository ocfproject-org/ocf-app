// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup_store.dart';

import 'saved_bed_replacement_test.dart' show seedBedReplacementAudio;

void main() {
  final isolated = Platform.environment['OCF_BED_SWAP_WIDGET'];
  testWidgets(
    'Library opens only the working draft when its named copy was deleted',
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
        await TimelineStore(root).write(draft, []);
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
        final ready = find.widgetWithText(
          FilledButton,
          'Browse official recordings',
        );
        for (var i = 0; i < 160; i++) {
          await tester.pump(const Duration(milliseconds: 15));
          if (ready.evaluate().isNotEmpty &&
              tester.widget<FilledButton>(ready).onPressed != null)
            break;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(tester.widget<FilledButton>(ready).onPressed, isNotNull);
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

      Future<void> openSwap() async {
        final options = find.byTooltip('Options for Original Focus Bed');
        await reveal(options);
        await tester.tap(options);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete recording…'));
        await tester.pumpAndSettle();
        final blocker = find.text('Replace bed across working timeline');
        await trigger(
          find.widgetWithText(TextButton, 'Delete recording'),
          blocker,
        );
        expect(find.textContaining('separate draft'), findsOneWidget);
        await reveal(blocker);
        await trigger(blocker, find.text('Exact Listening Session'));
        await reveal(find.text('2 blocks will change'));
        await reveal(find.text('Block 1: First focus block'));
        await reveal(find.text('Block 2: Second focus block'));
      }

      await openSwap();
      final cancel = find.widgetWithText(TextButton, 'Cancel');
      await reveal(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(() => WebBackupStore(root).morningPins()), [
        original.id,
      ]);
      await openSwap();
      final picker = find.widgetWithText(
        InputDecorator,
        'Choose a replacement bed from Library',
      );
      await reveal(picker);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(fresh.title).last);
      await tester.pumpAndSettle();
      await reveal(find.text('Replacement: Replacement Focus Bed'));
      final save = find.widgetWithText(FilledButton, 'Replace and save');
      await reveal(save);
      await trigger(
        save,
        find.text(
          'Working timeline updated. The original recording remains in Library.',
        ),
      );
      final stored = await tester.runAsync(shelf.pinned);
      expect(stored!.single.id, original.id);
      expect(stored.single.recipe!.timeline!.blocks.single.bedKey, fresh.key);
      final updated = await tester.runAsync(() => TimelineStore(root).read());
      expect(updated!.timeline.blocks.map((b) => b.bedKey), [
        fresh.key,
        fresh.key,
      ]);
      expect(File('${root.path}/media/${old.key}').existsSync(), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: isolated == null || !Platform.isLinux,
  );
}
