// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/now_playing.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/session_page.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  void narrow(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  Widget phone(Widget page) => MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: const TextScaler.linear(2),
        padding: const EdgeInsets.fromLTRB(0, 24, 0, 48),
        viewPadding: const EdgeInsets.fromLTRB(0, 24, 0, 48),
      ),
      child: child!,
    ),
    home: page,
  );

  void fullyReachable(WidgetTester tester, Finder button) {
    final bounds = tester.getRect(button);
    expect(bounds.top, greaterThanOrEqualTo(24));
    expect(bounds.bottom, lessThanOrEqualTo(432));
    expect(button.hitTestable(), findsOneWidget);
  }

  testWidgets(
    'both export buttons clear Android navigation after a long list',
    (tester) async {
      narrow(tester);
      final beds = [
        for (var i = 0; i < 20; i++)
          LocalAudio(
            i.toRadixString(16).padLeft(64, 'a'),
            'flac',
            'Focus sound bed for the custom session, long filename number $i',
            MediaRole.signalBed,
            5,
          ),
      ];
      final timeline = SessionTimeline(
        title: 'My Sleep Easy',
        blocks: [
          for (final bed in beds)
            SessionSegment(
              title: bed.title,
              bedKey: bed.key,
              voices: [],
              fixedFrames: timelineRate,
            ),
        ],
      );
      await tester.pumpWidget(
        phone(
          SessionPage(
            library: ManagedLibrary(Directory.systemTemp),
            media: beds,
            mix: MixDraft(),
            initialTitle: timeline.title,
            extensions: const {},
            timeline: timeline,
          ),
        ),
      );
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      for (final label in ['Export recipe JSON', 'Export session ZIP']) {
        final button = find.text(label);
        for (var i = 0; i < 200 && button.evaluate().isEmpty; i++) {
          scroll.jumpTo((scroll.pixels + 300).clamp(0, scroll.maxScrollExtent));
          await tester.pump();
        }
        expect(
          button,
          findsOneWidget,
          reason: 'scroll: ${scroll.pixels}/${scroll.maxScrollExtent}',
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        fullyReachable(tester, button);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Personal Function expanded checklist and prompt editor stay reachable',
    (tester) async {
      narrow(tester);
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final root = Directory.systemTemp.createTempSync('ocf-narrow-personal-');
      addTearDown(() => root.deleteSync(recursive: true));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          phone(
            PersonalFunctionPage(library: ManagedLibrary(root), engine: engine),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(ListView)).bottom, 432);
      final shared = find.textContaining('Reusable shared speech');
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(shared, 225, scrollable: scroll);
      await tester.ensureVisible(shared);
      await tester.pumpAndSettle();
      await tester.tap(shared);
      await tester.pumpAndSettle();
      final review = find.widgetWithText(FilledButton, 'Review in timeline');
      await tester.scrollUntilVisible(
        review,
        250,
        maxScrolls: 150,
        scrollable: scroll,
      );
      await tester.ensureVisible(review);
      await tester.pumpAndSettle();
      fullyReachable(tester, review);
      expect(tester.widget<FilledButton>(review).onPressed, isNull);
      final body = find.text('Function body');
      await tester.scrollUntilVisible(
        body,
        -250,
        maxScrolls: 150,
        scrollable: scroll,
      );
      await tester.ensureVisible(body);
      await tester.pumpAndSettle();
      fullyReachable(tester, body);
      await tester.tap(body);
      await tester.pumpAndSettle();
      final open = find.widgetWithText(FilledButton, 'Open recorder');
      expect(find.widgetWithText(AppBar, 'Function body'), findsOneWidget);
      expect(tester.getRect(find.byType(ListView)).bottom, 432);
      final editorScroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      for (var i = 0; i < 70 && open.evaluate().isEmpty; i++) {
        editorScroll.jumpTo(
          (editorScroll.pixels + 180).clamp(0, editorScroll.maxScrollExtent),
        );
        await tester.pump();
      }
      expect(open, findsOneWidget);
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      fullyReachable(tester, open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Record'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );

  testWidgets('long session details do not block player actions', (
    tester,
  ) async {
    narrow(tester);
    var resets = 0;
    await tester.pumpWidget(
      phone(
        Scaffold(
          appBar: AppBar(title: const Text('Now playing')),
          body: NowPlayingPanel(
            title: 'My Sleep Easy with a long session title',
            mode: 'Custom timeline',
            paused: false,
            preparing: false,
            remaining: -1,
            position: 3610,
            duration: 7200,
            volume: .96,
            onVolume: (_) {},
            onToggle: () {},
            onStop: () {},
            onNewSession: () => resets++,
            onSeek: (_) {},
            details: List.generate(25, (i) => 'Focus block number $i'),
          ),
        ),
      ),
    );
    final details = find.text('Session details');
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(details, 160, scrollable: list);
    await tester.ensureVisible(details);
    await tester.pumpAndSettle();
    expect(find.text('Focus block number 0'), findsNothing);
    await tester.tap(details);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Focus block number 24'),
      180,
      scrollable: list,
    );
    final reset = find.widgetWithText(
      TextButton,
      'Stop and set up a new session',
    );
    await tester.scrollUntilVisible(reset, -200, scrollable: list);
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    fullyReachable(tester, reset);
    await tester.tap(reset);
    expect(resets, 1);
    expect(tester.takeException(), isNull);
  });
}
