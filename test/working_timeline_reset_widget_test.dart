// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

import 'saved_bed_replacement_test.dart' show seedBedReplacementAudio;

void main() {
  testWidgets('Reset working timeline confirms and survives route reopening', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final root = await tester.runAsync(
      () => Directory.systemTemp.createTemp('ocf-working-reset-widget-'),
    );
    addTearDown(() => root!.delete(recursive: true));
    final library = ManagedLibrary(root!);
    final store = TimelineStore(root);
    final bed = await tester.runAsync(
      () => seedBedReplacementAudio(root, 'Reusable bed', 20),
    );
    final block = SessionSegment(
      title: 'Saved preset',
      bedKey: bed!.key,
      fixedFrames: timelineRate,
      voices: [],
    );
    await tester.runAsync(
      () => store.write(
        SessionTimeline(title: 'Old working draft', blocks: [block]),
        [block],
      ),
    );
    Future<void> open() async {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: TimelinePage(library: library, media: [bed]),
          ),
        );
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 10));
          final menu = tester.widget<PopupMenuButton<String>>(
            find.byType(PopupMenuButton<String>),
          );
          if (menu.enabled) break;
          await Future<void>.delayed(const Duration(milliseconds: 8));
        }
      });
      await tester.pumpAndSettle();
    }

    Future<void> menu() async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset working timeline'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Named sessions, saved blocks'),
        findsOneWidget,
      );
    }

    await open();
    await menu();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      (await tester.runAsync(store.read))!.timeline.title,
      'Old working draft',
    );
    await menu();
    await tester.runAsync(() async {
      await tester.tap(find.text('Reset draft'));
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        if (find.textContaining('Working timeline reset').evaluate().isNotEmpty)
          break;
        await Future<void>.delayed(const Duration(milliseconds: 8));
      }
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('Working timeline reset'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await open();
    final persisted = (await tester.runAsync(store.read))!;
    expect(persisted.timeline.title, 'My timeline');
    expect(persisted.timeline.blocks, isEmpty);
    expect(persisted.presets.single.title, 'Saved preset');
    expect(tester.takeException(), isNull);
  });
}
