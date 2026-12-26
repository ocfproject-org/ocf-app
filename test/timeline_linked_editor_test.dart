// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/interval_cue_settings.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

class _Library extends ManagedLibrary {
  _Library(super.root, this.beds);
  final List<LocalAudio> beds;
  @override
  Future<List<LocalAudio>> list() async => beds;
}

Future<void> _wait(WidgetTester tester, bool Function() condition) async {
  final watch = Stopwatch()..start();
  while (!condition() && watch.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(condition(), isTrue);
}

void main() {
  for (final locale in [
    const Locale('en'),
    const Locale('es'),
    const Locale('pt', 'BR'),
    const Locale('fr'),
  ]) {
    testWidgets(
      'real linked editor converts, edits, saves, reopens and protects directed joins ($locale)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(650, 2100);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final dir = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('ocf-linked-ui-'),
        ))!;
        addTearDown(() => dir.delete(recursive: true));
        final f10 = LocalAudio(
          'a' * 64,
          'wav',
          'Synthetic F10',
          MediaRole.signalBed,
          120,
        );
        final f12 = LocalAudio(
          'b' * 64,
          'wav',
          'Synthetic F12',
          MediaRole.signalBed,
          120,
        );
        final beds = [f10, f12];
        final library = _Library(dir, beds);
        final store = TimelineStore(dir);
        final legacy = SessionTimeline(
          title: 'Synthetic sequence',
          background: TimelineBackground.rainFieldV1,
          endFadeFrames: timelineRate,
          transitionCue: TimelineTransitionCue.gong,
          blocks: [
            SessionSegment(
              title: 'F10',
              bedKey: f10.key,
              voices: [],
              fixedFrames: 45 * timelineRate,
              focusLevel: 10,
              loopBed: true,
            ),
            SessionSegment(
              title: 'F12',
              bedKey: f12.key,
              voices: [],
              fixedFrames: 45 * timelineRate,
              focusLevel: 12,
              loopBed: true,
            ),
          ],
        );
        await tester.runAsync(() => store.write(legacy, []));
        final copy = await AppLocalizations.delegate.load(locale);
        final captureDir = Platform.environment['OCF_LINKED_CAPTURE_DIR'];
        final capture = captureDir != null && locale.languageCode == 'en';
        final captureKey = GlobalKey();
        if (capture) {
          await tester.runAsync(() async {
            final font = File(Platform.environment['OCF_LINKED_CAPTURE_FONT']!);
            final loader = FontLoader('Roboto')
              ..addFont(font.readAsBytes().then(ByteData.sublistView));
            await loader.load();
            final icons = FontLoader('MaterialIcons')
              ..addFont(
                File('${font.parent.path}/MaterialIcons-Regular.otf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              );
            await icons.load();
            final fallback = FontLoader('CaptureFallback')
              ..addFont(
                File(Platform.environment['OCF_LINKED_CAPTURE_FALLBACK_FONT']!)
                    .readAsBytes()
                    .then(ByteData.sublistView),
              );
            await fallback.load();
          });
        }
        Future<void> screenshot(String name, Size size) async {
          if (!capture) return;
          final prior = tester.view.physicalSize;
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            final boundary =
                captureKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            await File('$captureDir/$name.png')
                .writeAsBytes(bytes, flush: true);
            image.dispose();
          });
          tester.view.physicalSize = prior;
          await tester.pumpAndSettle();
        }

        final linked = find.widgetWithText(
          OutlinedButton,
          copy.timelineLinkedEditor,
        );
        final save = find.widgetWithText(OutlinedButton, copy.timelineSave);
        Future<void> mount() async {
          await tester.pumpWidget(
            RepaintBoundary(
              key: captureKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: capture
                    ? ocfTheme(Brightness.light).copyWith(
                        textTheme: ocfTheme(Brightness.light).textTheme.apply(
                          fontFamily: 'Roboto',
                          fontFamilyFallback: ['CaptureFallback'],
                        ),
                      )
                    : null,
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                home: TimelinePage(
                  library: library,
                  media: beds,
                  loadFocusBeds: () async => [],
                ),
              ),
            ),
          );
          await _wait(
            tester,
            () =>
                linked.evaluate().isNotEmpty &&
                tester.widget<OutlinedButton>(linked).onPressed != null,
          );
        }

        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        Finder within(String key, Finder target) =>
            find.descendant(of: find.byKey(ValueKey(key)), matching: target);
        Finder field(String label) => find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == label,
        );
        Future<void> saveTiming(String seconds) async {
          await tester.enterText(field(copy.segLength), seconds);
          await tap(
            find.widgetWithText(FilledButton, copy.timelineLinkedKeepTiming),
          );
        }

        Future<void> choose(String label, Type type, String value) async {
          final menu = find.byWidgetPredicate(
            (w) =>
                ((type == PlacementCue &&
                        w is DropdownButtonFormField<PlacementCue>) ||
                    (type == PlacementFade &&
                        w is DropdownButtonFormField<PlacementFade>)) &&
                (w as dynamic).decoration.labelText == label,
          );
          await tap(menu);
          await tap(find.text(value).hitTestable().last);
        }

        Future<SessionTimeline> persist() async {
          await tap(find.widgetWithText(FilledButton, copy.timelineLinkedKeep));
          await tap(save);
          await _wait(
            tester,
            () => tester.widget<OutlinedButton>(save).onPressed != null,
          );
          return (await tester.runAsync(store.read))!.timeline;
        }

        await mount();
        await tap(linked);
        await tap(find.widgetWithText(TextButton, copy.cancel));
        expect(
          (await tester.runAsync(store.read))!.timeline.toJson(),
          legacy.toJson(),
        );
        await tap(linked);
        await tap(
          find.widgetWithText(FilledButton, copy.timelineLinkedContinue),
        );
        // Existing equal-looking snapshots are independent until a user deliberately adds a use.
        await tap(
          within(
            'definition-definition-1',
            find.widgetWithText(TextButton, copy.timelineLinkedAddOccurrence),
          ),
        );
        await saveTiming('12');
        await tap(
          within(
            'definition-definition-1',
            find.widgetWithText(TextButton, copy.timelineLinkedEditContent),
          ),
        );
        expect(find.text(copy.timelineLinkedSharedEdit(2)), findsOneWidget);
        await tap(
          find.widgetWithText(FilledButton, copy.timelineLinkedContinue),
        );
        expect(field(copy.segLength), findsNothing);
        await tester.enterText(field(copy.segBlockName), 'Shared F10');
        await tap(find.widgetWithText(FilledButton, copy.segSave));
        await tap(
          within(
            'placement-placement-1',
            find.widgetWithText(OutlinedButton, copy.timelineLinkedEditJoin),
          ),
        );
        // Exercise the join dropdowns at an ordinary compact mobile width.
        tester.view.physicalSize = const Size(360, 2100);
        await tester.pumpAndSettle();
        await tap(find.widgetWithText(SwitchListTile, copy.segSweep));
        await choose(
          copy.timelineCueLabel,
          PlacementCue,
          copy.timelineCueChime,
        );
        await choose(
          copy.timelineBedTransitionLabel,
          PlacementFade,
          copy.timelineLinkedExplicitFade,
        );
        await tester.enterText(field(copy.timelineBedTransitionLabel), '2');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        await screenshot('timeline-linked-join-widget', const Size(420, 570));
        await tap(
          find.widgetWithText(FilledButton, copy.timelineLinkedKeepJoin),
        );
        await tap(
          within(
            'placement-placement-2',
            find.widgetWithText(OutlinedButton, copy.timelineLinkedEditJoin),
          ),
        );
        await choose(copy.timelineCueLabel, PlacementCue, copy.timelineCueOff);
        await choose(
          copy.timelineBedTransitionLabel,
          PlacementFade,
          copy.timelineBedTransitionAuto,
        );
        await tap(
          find.widgetWithText(FilledButton, copy.timelineLinkedKeepJoin),
        );
        tester.view.physicalSize = const Size(650, 2100);
        await tester.pumpAndSettle();
        await screenshot(
          'timeline-linked-editor-widget',
          const Size(650, 1230),
        );
        final actual = await persist();
        final graph = actual.arrangement!;
        expect(actual.toJson()['schemaVersion'], 14);
        expect(actual.background, TimelineBackground.rainFieldV1);
        expect(actual.endFadeFrames, timelineRate);
        expect(graph.settings.toJson()['schemaVersion'], 13);
        expect(actual.blocks.map((b) => b.title), [
          'Shared F10',
          'F12',
          'Shared F10',
        ]);
        expect(
          actual.resolveDurations({for (final b in beds) b.key: b}),
          [45, 45, 12].map((s) => s * timelineRate),
        );
        expect(graph.placements.map((p) => p.definitionId), [
          'definition-1',
          'definition-2',
          'definition-1',
        ]);
        expect(graph.resolvedJoins, [
          (
            cue: TimelineTransitionCue.chime,
            bedTransitionFrames: 2 * timelineRate,
          ),
          (cue: null, bedTransitionFrames: null),
        ]);
        expect(
          graph.joins.firstWhere((j) => j.fromId == 'placement-1').sweep,
          isTrue,
        );
        final lastId = graph.placements.last.id;
        await tester.pumpWidget(const SizedBox());
        await mount();
        expect(find.text(copy.timelineLinkedActive), findsOneWidget);
        await tap(linked);
        await tap(
          within(
            'placement-$lastId',
            find.widgetWithText(TextButton, copy.timelineLinkedEditTiming),
          ),
        );
        await saveTiming('20');
        // Moving the last occurrence between the first and second removes both joins.
        await tap(
          within('placement-$lastId', find.byTooltip(copy.timelineMoveUp(3))),
        );
        expect(find.text(copy.timelineLinkedRemoveJoins(2)), findsOneWidget);
        await tap(find.widgetWithText(TextButton, copy.cancel));
        await tap(
          within(
            'placement-$lastId',
            find.widgetWithText(TextButton, copy.timelineLinkedClone),
          ),
        );
        await tap(
          within('placement-$lastId', find.byTooltip(copy.timelineMoveUp(3))),
        );
        await tap(
          find.widgetWithText(FilledButton, copy.timelineLinkedContinue),
        );
        final changed = await persist();
        final changedGraph = changed.arrangement!;
        expect(changed.background, TimelineBackground.rainFieldV1);
        expect(changed.endFadeFrames, timelineRate);
        expect(changedGraph.placements.map((p) => p.id), [
          'placement-1',
          lastId,
          'placement-2',
        ]);
        expect(changedGraph.joins, isEmpty);
        expect(
          changedGraph.placements.map((p) => p.definitionId).toSet().length,
          3,
        );
        expect(
          changed.resolveDurations({for (final b in beds) b.key: b}),
          [45, 20, 45].map((s) => s * timelineRate),
        );
        await tap(linked);
        await tap(
          within(
            'placement-placement-1',
            find.widgetWithText(TextButton, copy.timelineLinkedEditTiming),
          ),
        );
        final override = find.widgetWithText(
          SwitchListTile,
          IntervalCueWords(tester.element(find.byType(Scaffold).last)).override,
        );
        await tap(override);
        final reminder = find.byType(IntervalCueSettings);
        await tap(
          find.descendant(of: reminder, matching: find.byType(SwitchListTile)),
        );
        expect(
          tester.widget<IntervalCueSettings>(reminder).value!.kind,
          IntervalCueKind.gong,
        );
        await saveTiming('120');
        final reminderSaved = await persist();
        expect(reminderSaved.toJson()['schemaVersion'], 19);
        expect(reminderSaved.blocks.first.intervalCue!.minutes, 5);
        expect(
          reminderSaved.blocks.skip(1).every((b) => b.intervalCue == null),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox());
        await mount();
        await tap(linked);
        await tap(
          within(
            'placement-placement-1',
            find.widgetWithText(TextButton, copy.timelineLinkedEditTiming),
          ),
        );
        expect(
          tester.widget<IntervalCueSettings>(reminder).value!.kind,
          IntervalCueKind.gong,
        );
        await tap(
          find.descendant(of: reminder, matching: find.byType(SwitchListTile)),
        );
        await saveTiming('120');
        final reminderOff = await persist();
        expect(reminderOff.blocks.first.intervalCue, isNull);
        expect(
          reminderOff.arrangement!.placements.first.overrideIntervalCue,
          isTrue,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
