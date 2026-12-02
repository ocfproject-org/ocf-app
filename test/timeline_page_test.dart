// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

void main() {
  testWidgets('orders snapshots, plays the chosen assembly, then reloads it', (
    tester,
  ) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ocf-timeline-page-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    final bed = LocalAudio(
      'a' * 64,
      'flac',
      'Local bed',
      MediaRole.signalBed,
      80,
    );
    final a = SessionSegment(
      title: 'First bed',
      bedKey: bed.key,
      voices: [],
      fixedFrames: 10 * timelineRate,
    );
    final b = SessionSegment(
      title: 'Follow-up',
      bedKey: bed.key,
      voices: [],
      fixedFrames: 20 * timelineRate,
    );
    final store = TimelineStore(root);
    await tester.runAsync(
      () => store.write(SessionTimeline(title: 'Example', blocks: []), [a, b]),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SessionTimeline? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            return Scaffold(
              body: FilledButton(
                onPressed: () async {
                  final selected = await Navigator.of(ctx)
                      .push<TimelinePlayback>(
                        MaterialPageRoute(
                          builder: (_) => TimelinePage(
                            library: ManagedLibrary(root),
                            media: [bed],
                          ),
                        ),
                      );
                  chosen = selected?.timeline;
                },
                child: const Text('Open timeline'),
              ),
            );
          },
        ),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Open timeline'));
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    FilledButton playButton() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Play timeline'),
    );
    expect(playButton().onPressed, isNull);
    expect(
      find.text('Add a saved block to Play order to enable playback.'),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Save timeline'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(playButton().onPressed, isNull);
    expect(
      find.text('Building blocks saved. Add them to Play order to listen.'),
      findsOneWidget,
    );
    for (final name in ['First bed', 'Follow-up']) {
      final add = find.text('Add $name to play order');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
    }
    expect(playButton().onPressed, isNotNull);
    expect(find.text('1. First bed'), findsOneWidget);
    await tester.tap(find.byTooltip('Move block 2 up'));
    await tester.pumpAndSettle();
    expect(find.text('1. Follow-up'), findsOneWidget);
    await tester.ensureVisible(find.text('Add First bed to play order'));
    await tester.tap(find.text('Add First bed to play order'));
    await tester.pumpAndSettle();
    expect(find.text('3. First bed'), findsOneWidget);
    final create = find.text('New building block');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Direct bed');
    await tester.tap(find.text('None'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Local bed').last);
    await tester.pumpAndSettle();
    final queue = find.text('Keep block and add to play order');
    await tester.ensureVisible(queue);
    await tester.tap(queue);
    await tester.pumpAndSettle();
    expect(find.text('4. Direct bed'), findsOneWidget);
    expect(find.text('5. Direct bed'), findsNothing);
    await tester.ensureVisible(find.text('Play timeline'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Play timeline'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(chosen?.blocks.map((b) => b.title), [
      'Follow-up',
      'First bed',
      'First bed',
      'Direct bed',
    ]);
    final reopened = await tester.runAsync(store.read);
    expect(reopened!.timeline.toJson(), chosen!.toJson());
  });
}
