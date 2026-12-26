// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

class _Library extends ManagedLibrary {
  _Library(super.root, this.bed);
  final LocalAudio bed;
  @override
  Future<List<LocalAudio>> list() async => [bed];
}

Future<void> _wait(WidgetTester tester, bool Function() condition) async {
  final watch = Stopwatch()..start();
  while (!condition() && watch.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
  expect(condition(), isTrue);
}

void main() {
  for (final locale in [const Locale('en'), const Locale('es'), const Locale('pt','BR'), const Locale('fr')]) {
    testWidgets('natural end fade UI persists and is optional ($locale)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 1800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('ocf-end-fade-ui-')))!;
      addTearDown(() => dir.delete(recursive: true));
      final bed = LocalAudio('a' * 64, 'wav', 'Synthetic bed', MediaRole.signalBed, 30);
      final library = _Library(dir, bed);
      final store = TimelineStore(dir);
      final old = SessionTimeline(title: 'Sequence', blocks: [
        SessionSegment(title: 'Legacy block', bedKey: bed.key, voices: [],
          fixedFrames: 20 * timelineRate, loopBed: false),
      ]);
      await tester.runAsync(() => store.write(old, []));
      final copy = await AppLocalizations.delegate.load(locale);
      final menu = find.byWidgetPredicate((w) =>
        w is DropdownMenu<int> && (w.label as Text?)?.data == copy.timelineEndFadeLabel);
      Future<void> mount() async {
        await tester.pumpWidget(MaterialApp(locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          home: TimelinePage(library: library, media: [bed], loadFocusBeds: () async => [])));
        await _wait(tester, () => menu.evaluate().isNotEmpty && tester.widget<DropdownMenu<int>>(menu).enabled);
      }
      Future<void> select(String label) async {
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).hitTestable().last);
        await tester.pumpAndSettle();
      }
      Future<SessionTimeline> save() async {
        final button = find.widgetWithText(OutlinedButton, copy.timelineSave);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        await _wait(tester, () => tester.widget<OutlinedButton>(button).onPressed != null);
        return (await tester.runAsync(store.read))!.timeline;
      }
      await mount();
      expect(tester.widget<DropdownMenu<int>>(menu).initialSelection, 0);
      await select(copy.timelineBedTransitionDuration(5));
      final updated = await save();
      expect(updated.endFadeFrames, 5 * timelineRate);
      expect(updated.blocks.single.loopBed, false);
      await tester.pumpWidget(const SizedBox());
      await mount();
      expect(tester.widget<DropdownMenu<int>>(menu).initialSelection, 5 * timelineRate);
      await select(copy.timelineEndFadeOff);
      expect((await save()).toJson(), old.toJson());
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('new local bed repeats by default, source guidance changes with offset and choice', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1850);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('ocf-loop-ui-')))!;
    addTearDown(() => dir.delete(recursive: true));
    final bed = LocalAudio('a' * 64, 'wav', 'Synthetic bed', MediaRole.signalBed, 30);
    final library = _Library(dir, bed);
    final copy = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(MaterialApp(
      home: TimelinePage(library: library, media: [bed], loadFocusBeds: () async => [])));
    final create = find.widgetWithText(OutlinedButton, copy.timelineNewBlock);
    await _wait(tester, () => create.evaluate().isNotEmpty && tester.widget<OutlinedButton>(create).onPressed != null);
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    final picker = find.byWidgetPredicate((w) => w is DropdownButtonFormField<String> &&
      w.decoration.labelText == copy.segBed);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic bed').hitTestable().last);
    await tester.pumpAndSettle();
    final repeat = find.widgetWithText(SwitchListTile, copy.segLoop);
    expect(tester.widget<SwitchListTile>(repeat).value, isTrue);
    expect(find.text(copy.segBedMeasuredLength('0:30')), findsOneWidget);
    expect(find.text(copy.segBedRemainingLength('0:30')), findsOneWidget);
    expect(find.text(copy.segBedHoldLoops), findsOneWidget);
    final offset = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == copy.segBedStart);
    await tester.enterText(offset, '0:05');
    await tester.pumpAndSettle();
    expect(find.text(copy.segBedRemainingLength('0:25')), findsOneWidget);
    await tester.tap(repeat);
    await tester.pumpAndSettle();
    expect(find.text(copy.segBedHoldEnds), findsOneWidget);
    final saveBlock = find.widgetWithText(FilledButton, copy.segKeepOrder);
    await tester.scrollUntilVisible(saveBlock, 180,
      scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down));
    await tester.tap(saveBlock);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(OutlinedButton, copy.timelineSave);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    await _wait(tester, () => tester.widget<OutlinedButton>(save).onPressed != null);
    final block = (await tester.runAsync(TimelineStore(dir).read))!.timeline.blocks.single;
    expect(block.loopBed, false);
    expect(block.bedOffsetFrames, 5 * timelineRate);
    expect(tester.takeException(), isNull);
  });
}
