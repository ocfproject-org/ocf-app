// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

// Let real filesystem work in runAsync finish, then observe the rendered
// state. pumpAndSettle alone only waits for scheduled frames, not disk I/O.
Future<void> _waitForWidget(WidgetTester tester, Finder finder) async {
  final deadline = Stopwatch()..start();
  while (finder.evaluate().isEmpty &&
      deadline.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(finder, findsOneWidget);
}

class _EmptyTimelineLibrary extends ManagedLibrary {
  _EmptyTimelineLibrary(super.root);

  @override
  Future<List<LocalAudio>> list() async => [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Load the real bundled manifests outside testWidgets' fake async zone.
  // Awaiting the platform asset channel from tester.runAsync can strand its
  // reply in the suspended fake clock before the first UI assertion runs.
  late List<OfficialFocusBed> officialBeds;
  setUpAll(() async {
    officialBeds = await loadTimelineFocusBeds().timeout(
      const Duration(seconds: 10),
    );
  });

  testWidgets('return from distant edited and reordered block retains its viewport and not name focus', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('ocf-scroll-return-')))!;
    addTearDown(() => root.delete(recursive: true));
    await tester.binding.setSurfaceSize(const Size(390, 875));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final starter = SessionTimeline(title: 'From Focus journey', blocks: [
      for (var i = 1; i <= 12; i++) SessionSegment(title: 'Preparation $i', fixedFrames: 30 * timelineRate, voices: []),
    ]);
    await tester.runAsync(() => tester.pumpWidget(MaterialApp(home: TimelinePage(library: _EmptyTimelineLibrary(root), media: [], starter: starter, loadFocusBeds: () async => []))));
    final top = find.byWidgetPredicate((w) => w is TextField && w.enabled == true && w.controller?.text == starter.title);
    await _waitForWidget(tester, top);
    await tester.tap(top);
    await tester.pumpAndSettle();
    final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    final edit = find.byTooltip('Edit block 9');
    await tester.scrollUntilVisible(edit, 240, scrollable: vertical, maxScrolls: 100);
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    final parentScroll = tester.widget<ListView>(find.byType(ListView).first).controller!;
    final offset = parentScroll.offset;
    final beforeY = tester.getTopLeft(edit).dy;
    final card = find.ancestor(of: edit, matching: find.byType(Card)).first;
    final stableKey = tester.widget<Card>(card).key;
    expect(offset, greaterThan(100));
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save block');
    if (save.evaluate().isEmpty) await tester.scrollUntilVisible(save, 200, scrollable: vertical);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(edit.hitTestable(), findsOneWidget);
    expect(parentScroll.offset, closeTo(offset, 3));
    expect(tester.getTopLeft(edit).dy, closeTo(beforeY, 3));
    expect(tester.widget<Card>(find.ancestor(of: edit, matching: find.byType(Card)).first).key, stableKey);
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNot(isA<EditableText>()));
    final move = find.byTooltip('Move block 9 up');
    await tester.ensureVisible(move);
    await tester.tap(move);
    await tester.pumpAndSettle();
    final moved = find.byTooltip('Edit block 8');
    if (moved.evaluate().isEmpty) {
      parentScroll.jumpTo((parentScroll.offset - 300).clamp(0.0, parentScroll.position.maxScrollExtent).toDouble());
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(moved);
    expect(tester.widget<Card>(find.ancestor(of: moved, matching: find.byType(Card)).first).key, stableKey);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrow timeline shows logical In and Out for silent timed blocks',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-silent-clock-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 2000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final starter = SessionTimeline(
        title: 'Quiet preparation',
        bedTransitionFrames: timelineRate,
        blocks: [
          SessionSegment(
            title: 'Quiet preparation',
            fixedFrames: 2 * timelineRate,
            voices: [],
          ),
          SessionSegment(
            title: 'Quiet reflection',
            fixedFrames: 4 * timelineRate,
            voices: [],
          ),
        ],
      );
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: TimelinePage(
              library: _EmptyTimelineLibrary(root),
              media: [],
              starter: starter,
              loadFocusBeds: () async => [],
            ),
          ),
        ),
      );
      final first = find.text('In 0:00 · Out 0:02 · 0:02 long');
      await _waitForWidget(tester, first);
      expect(find.text('In 0:02 · Out 0:06 · 0:04 long'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an empty Library can add and save a looping official Focus 21 block',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-new-bed-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 1850);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final beds = OfficialFocusBed.decode(
        '{"schema":1,"beds":[{"level":21,"tag":"focus-beds-0.3.0","bytes":1000000,"sha256":"HASH","seconds":1200}]}'
            .replaceFirst('HASH', 'a' * 64),
      );
      final item = LocalAudio(
        beds.single.sha,
        'flac',
        'Focus 21 · Farfield',
        MediaRole.signalBed,
        1200,
      );
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: TimelinePage(
              library: _EmptyTimelineLibrary(root),
              media: [],
              loadFocusBeds: () async => beds,
              saveFocusBed: (bed, _, _) async {
                expect(bed.level, 21);
                return item;
              },
            ),
          ),
        ),
      );
      final create = find.text('New building block');
      await _waitForWidget(
        tester,
        find.ancestor(
          of: create,
          matching: find.byWidgetPredicate(
            (w) => w is OutlinedButton && w.onPressed != null,
          ),
        ),
      );
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'Official bed block',
      );
      await tester.tap(find.text('Presets').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose an official Focus bed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Focus 21 · Farfield'));
      await tester.pumpAndSettle();
      expect(find.text('Focus 21'), findsOneWidget);
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(
                SwitchListTile,
                'Loop the bed if it ends early',
              ),
            )
            .value,
        isTrue,
      );
      final saveBlock = find.widgetWithText(
        FilledButton,
        'Keep block and add to play order',
      );
      await tester.scrollUntilVisible(
        saveBlock,
        160,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      await tester.tap(saveBlock);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Save timeline'));
      });
      await _waitForWidget(
        tester,
        find.text('Timeline and reusable blocks saved on this device.'),
      );
      final saved = (await tester.runAsync(TimelineStore(root).read))!;
      expect(saved.timeline.blocks.single.bedKey, item.key);
      expect(saved.timeline.blocks.single.focusLevel, 21);
      expect(saved.timeline.blocks.single.loopBed, true);
    },
  );

  testWidgets('a new timeline offers all four MSS presets as beds', (tester) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ocf-timeline-mss-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1850);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const title = 'Focus 12 · MSS variant · Farfield';
    LocalAudio? used;
    await tester.runAsync(
      () => tester.pumpWidget(
        MaterialApp(
          home: TimelinePage(
            library: _EmptyTimelineLibrary(root),
            media: [],
            loadFocusBeds: () async => officialBeds,
            saveFocusBed: (bed, _, _) async {
              expect(bed.preset?.id, 'focus-12-mss');
              expect(bed.title, title);
              final item = LocalAudio(
                bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200,
              );
              used = item;
              return item;
            },
          ),
        ),
      ),
    );
    final create = find.text('New building block');
    await _waitForWidget(
      tester,
      find.ancestor(
        of: create,
        matching: find.byWidgetPredicate(
          (w) => w is OutlinedButton && w.onPressed != null,
        ),
      ),
    );
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'MSS block');
    await tester.tap(find.text('Presets').first);
    await tester.pumpAndSettle();
    final choose = find.text('Choose an official Focus bed');
    await _waitForWidget(tester, choose);
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    for (final level in [10, 12, 15, 21]) {
      expect(find.text('Focus $level · MSS variant · Farfield'), findsOneWidget);
    }
    expect(find.text('Focus 12 · Farfield'), findsOneWidget);
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    expect(used, isNotNull);
    expect(find.text(title), findsOneWidget);
    expect(find.text('Focus 12'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Stereo sweep into next block'),
          )
          .value,
      isFalse,
    );
    final add = find.widgetWithText(FilledButton, 'Keep block and add to play order');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.runAsync(() async => tester.tap(find.text('Save timeline')));
    await _waitForWidget(tester,
      find.text('Timeline and reusable blocks saved on this device.'));
    final saved = (await tester.runAsync(TimelineStore(root).read))!;
    expect(saved.timeline.blocks.single.bedKey, used!.key);
    expect(saved.timeline.blocks.single.focusLevel, 12);
    expect(saved.timeline.blocks.single.loopBed, isTrue);
    expect(saved.timeline.blocks.single.sweepToNext, isFalse);
  });

  testWidgets(
    'official MSS replacements preserve an eligible sweep and its validation',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-timeline-mss-sweep-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 1850);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final beds = officialBeds;
      OfficialFocusBed standard(int level) =>
          beds.singleWhere((bed) => bed.level == level);
      OfficialFocusBed mss(int level) =>
          beds.singleWhere((bed) => bed.preset?.id == 'focus-$level-mss');
      LocalAudio audio(OfficialFocusBed bed) => LocalAudio(
        bed.sha,
        'flac',
        bed.title,
        MediaRole.signalBed,
        bed.seconds.toDouble(),
      );
      final first = SessionSegment(
        title: 'First',
        bedKey: standard(12).key,
        focusLevel: 12,
        fixedFrames: 60 * timelineRate,
        loopBed: true,
        sweepToNext: true,
        voices: [],
      );
      final second = SessionSegment(
        title: 'Second',
        bedKey: standard(15).key,
        focusLevel: 15,
        fixedFrames: 60 * timelineRate,
        loopBed: true,
        voices: [],
      );
      final store = TimelineStore(root);
      await tester.runAsync(
        () => store.write(
          SessionTimeline(title: 'Sweep', blocks: [first, second]),
          [],
        ),
      );
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: TimelinePage(
              library: _EmptyTimelineLibrary(root),
              media: [audio(standard(12)), audio(standard(15))],
              loadFocusBeds: () async => beds,
              saveFocusBed: (bed, _, _) async => audio(bed),
            ),
          ),
        ),
      );
      final sweep = find.widgetWithText(
        SwitchListTile,
        'Stereo sweep into next block',
      );
      final saveBlock = find.widgetWithText(FilledButton, 'Save block');
      final saveTimeline = find.text('Save timeline');
      final savedMessage =
          find.text('Timeline and reusable blocks saved on this device.');

      Future<void> edit(int index) async {
        final button = find.byTooltip('Edit block $index');
        await _waitForWidget(tester, button);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      Future<void> selectMss(int level) async {
        await tester.tap(find.text('Presets').first);
    await tester.pumpAndSettle();
    final choose = find.text('Choose an official Focus bed');
        await tester.ensureVisible(choose);
        await tester.tap(choose);
        await tester.pumpAndSettle();
        await tester.tap(find.text(mss(level).title));
        await tester.pumpAndSettle();
        expect(find.text('Focus $level'), findsOneWidget);
      }

      Future<void> finishBlock() async {
        await tester.ensureVisible(saveBlock);
        await tester.tap(saveBlock);
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        await tester.ensureVisible(saveTimeline);
        await tester.runAsync(() async => tester.tap(saveTimeline));
      }

      await edit(1);
      expect(tester.widget<SwitchListTile>(sweep).value, isTrue);
      await selectMss(12);
      expect(tester.widget<SwitchListTile>(sweep).value, isTrue);
      await finishBlock();
      await edit(2);
      await selectMss(15);
      expect(tester.widget<SwitchListTile>(sweep).value, isFalse);
      await finishBlock();
      await save();
      await _waitForWidget(tester, savedMessage);
      final saved = (await tester.runAsync(store.read))!;
      expect(saved.timeline.blocks.map((b) => b.bedKey), [
        mss(12).key,
        mss(15).key,
      ]);
      expect(saved.timeline.blocks.map((b) => b.focusLevel), [12, 15]);
      expect(saved.timeline.blocks.map((b) => b.loopBed), [true, true]);
      expect(saved.timeline.blocks.map((b) => b.sweepToNext), [true, false]);
      expect(
        saved.timeline.resolveSweeps([60 * timelineRate, 60 * timelineRate]),
        [(start: 30 * timelineRate, upward: true)],
      );

      // The inferred destination cannot make a same-level sweep valid.
      await edit(2);
      await selectMss(12);
      await finishBlock();
      await save();
      await _waitForWidget(
        tester,
        find.text(
          'For the stereo sweep after “First”, choose a different Focus level '
          'for the next block: 10, 11, 12, 15, or 21.',
        ),
      );
      final unchanged = (await tester.runAsync(store.read))!;
      expect(unchanged.timeline.toJson(), saved.timeline.toJson());

      // Manually selecting an ineligible level still hides and clears sweep.
      await edit(1);
      Future<void> selectLevel(int from, String label) async {
        final field = find.byKey(ValueKey(('focus-level', from)));
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        expect(sweep, findsNothing);
      }

      await selectLevel(12, 'Unspecified');
      await selectLevel(0, 'Focus 20 (sleep)');
      await finishBlock();
      await save();
      await _waitForWidget(tester, savedMessage);
      final finalSaved = (await tester.runAsync(store.read))!;
      expect(finalSaved.timeline.blocks.first.focusLevel, 20);
      expect(finalSaved.timeline.blocks.first.sweepToNext, isFalse);
      expect(finalSaved.timeline.blocks.first.bedKey, mss(12).key);
      expect(finalSaved.timeline.blocks.first.loopBed, isTrue);
    },
  );

  testWidgets('sets bulk levels on Play order without modifying presets', (
    tester,
  ) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ocf-bulk-levels-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final bed = LocalAudio('a' * 64, 'wav', 'Bed', MediaRole.signalBed, 60);
    final clip = LocalAudio('b' * 64, 'wav', 'Voice', MediaRole.narration, 3);
    SessionSegment segment(String name, double gain, double voice) =>
        SessionSegment(
          title: name,
          bedKey: bed.key,
          bedGain: gain,
          fixedFrames: 10 * timelineRate,
          voices: [SegmentVoice(clip.key, 2 * timelineRate, voice)],
        );
    final first = segment('First', .2, .4);
    final second = segment('Second', .6, .7);
    final premixed = LocalAudio(
      'c' * 64,
      'wav',
      'Excerpt: Preparation Learning',
      MediaRole.completeRecording,
      20,
    );
    final preparation = SessionSegment(
      title: 'Premixed preparation',
      voices: [],
      bedKey: premixed.key,
      bedGain: .85,
      fixedFrames: 10 * timelineRate,
    );
    final missing = SessionSegment(
      title: 'Missing source',
      voices: [],
      bedKey: '${'d' * 64}.wav',
      bedGain: .9,
      fixedFrames: 10 * timelineRate,
    );
    final store = TimelineStore(root);
    await tester.runAsync(
      () => store.write(
        SessionTimeline(
          title: 'Levels',
          blocks: [preparation, missing, first, second],
        ),
        [first, second],
      ),
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: TimelinePage(
            library: ManagedLibrary(root),
            media: [bed, clip, premixed],
          ),
        ),
      );
    });
    final open = find.text('Set timeline levels');
    await _waitForWidget(tester, open);
    await tester.pumpAndSettle();
    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Apply levels'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Set background bed level'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply levels'));
    await tester.pumpAndSettle();
    expect(
      find.text('Play order levels updated. Save timeline to keep them.'),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Save timeline'));
    });
    await _waitForWidget(
      tester,
      find.text('Timeline and reusable blocks saved on this device.'),
    );
    await tester.pumpAndSettle();
    final saved = (await tester.runAsync(store.read))!;
    expect(saved.timeline.blocks.map((b) => b.bedGain), [.85, .9, .2, .2]);
    expect(saved.timeline.blocks.expand((b) => b.voices).map((v) => v.gain), [
      .4,
      .7,
    ]);
    expect(saved.presets.map((b) => b.bedGain), [.2, .6]);
  });

  testWidgets('block Save clears Android navigation at large text size', (
    tester,
  ) async {
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ocf-insets-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    final audio = LocalAudio(
      'a' * 64,
      'wav',
      'Sample',
      MediaRole.signalBed,
      20,
    );
    final plan = SessionTimeline(
      title: 'Navigation inset sample',
      blocks: [
        SessionSegment(
          title: 'Awake block',
          bedKey: audio.key,
          focusLevel: 10,
          exitSignalFrames: 2 * timelineRate,
          voices: [SegmentVoice(audio.key, 0, .4)],
          fixedFrames: 25 * timelineRate,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: TimelinePage(
          library: ManagedLibrary(root),
          media: [audio],
          starter: plan,
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pumpAndSettle();
    final edit = find.byTooltip('Edit block 1');
    final vertical = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    // The expanded timeline controls and wrapped 200% footer make its
    // actual body shorter. Scroll the live viewport, not a fixed number of
    // small drags calibrated to the previous screen. A lazily built action
    // still has to become physically hit-testable before we tap it.
    Future<void> reach(Finder target) async {
      bool fullyVisible() {
        if (target.hitTestable().evaluate().length != 1) return false;
        final viewport = tester.getRect(vertical);
        final control = tester.getRect(target);
        return control.top >= viewport.top && control.bottom <= viewport.bottom;
      }
      for (var i = 0; i < 64 && !fullyVisible(); i++) {
        if (target.evaluate().length == 1) {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          if (fullyVisible()) break;
        }
        final viewport = tester.getRect(vertical);
        await tester.dragFrom(
          Offset(viewport.left + 20, viewport.center.dy),
          Offset(0, -viewport.height * .65),
        );
        await tester.pumpAndSettle();
      }
      expect(target.hitTestable(), findsOneWidget);
      final viewport = tester.getRect(vertical);
      final control = tester.getRect(target);
      expect(control.top, greaterThanOrEqualTo(viewport.top));
      expect(control.bottom, lessThanOrEqualTo(viewport.bottom));
    }
    await reach(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save block');
    expect(find.text('Building block'), findsOneWidget);
    expect(tester.getRect(vertical).bottom, lessThanOrEqualTo(672));
    await reach(save);
    expect(tester.getRect(save).bottom, lessThanOrEqualTo(672));
    expect(save.hitTestable(), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Session timeline'), findsOneWidget);
  });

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
    await tester.runAsync(() => tester.tap(find.text('Save timeline')));
    await _waitForWidget(
      tester,
      find.text('Building blocks saved. Add them to Play order to listen.'),
    );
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
    await tester.tap(find.text('Library').first);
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
    await tester.runAsync(() => tester.tap(find.text('Play timeline')));
    await _waitForWidget(tester, find.text('Open timeline'));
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
  testWidgets(
    'new template starts with only its blocks and lets the user pick older blocks',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-template-test-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final media = LocalAudio(
        'b' * 64,
        'wav',
        'Synthetic bed',
        MediaRole.signalBed,
        60,
      );
      SessionSegment block(String title) => SessionSegment(
        title: title,
        bedKey: media.key,
        voices: [],
        fixedFrames: 8 * timelineRate,
      );
      final store = TimelineStore(root);
      final old = block('Older reusable block');
      final starter = SessionTimeline(
        title: 'Fresh copy',
        blocks: [block('Template block')],
        ending: TimelineEnding.wakingC1,
        wakingTailFrames: 3 * timelineRate,
      );
      await tester.runAsync(
        () => store.write(
          SessionTimeline(title: 'Saved existing draft', blocks: [old]),
          [old],
        ),
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 1650);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: TimelinePage(
              library: ManagedLibrary(root),
              media: [media],
              starter: starter,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('1. Template block'), findsOneWidget);
      expect(find.text('Older reusable block'), findsNothing);
      expect(find.text('Waking return complete'), findsNothing);
      expect(find.text('Play waking signal for the last'), findsOneWidget);
      final browse = find.text('Browse saved blocks');
      await tester.ensureVisible(browse);
      await tester.tap(browse);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Older reusable block'));
      await tester.pumpAndSettle();
      expect(find.text('2. Older reusable block'), findsOneWidget);
      final saved = (await tester.runAsync(store.read))!;
      expect(saved.timeline.title, 'Saved existing draft');
      expect(saved.presets.single.title, 'Older reusable block');
    },
  );
}
