// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

class _TimelineLibrary extends ManagedLibrary {
  _TimelineLibrary(super.root, this.bed);
  final LocalAudio bed;
  @override
  Future<List<LocalAudio>> list() async => [bed];
}

Future<void> waitUntil(WidgetTester tester, bool Function() condition) async {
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
  ]) {
    testWidgets(
      'real Timeline fade selector restores $locale choice and Auto',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(620, 1280);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final root = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('ocf-timeline-fade-ui-'),
        ))!;
        addTearDown(() => root.delete(recursive: true));
        final bed = LocalAudio(
          'a' * 64,
          'wav',
          'Synthetic bed',
          MediaRole.signalBed,
          30,
        );
        final store = TimelineStore(root);
        final library = _TimelineLibrary(root, bed);
        final block = SessionSegment(
          title: 'Existing block',
          bedKey: bed.key,
          voices: [],
          fixedFrames: 20 * timelineRate,
        );
        final legacy = SessionTimeline(
          title: 'Existing timeline',
          blocks: [block, block],
        );
        await tester.runAsync(() => store.write(legacy, []));
        final copy = await AppLocalizations.delegate.load(locale);
        Finder menuWith(String label) => find.byWidgetPredicate(
          (widget) => widget is DropdownMenu<int> && (widget.label as Text?)?.data == label,
        );
        final bedMenu = menuWith(copy.timelineBedTransitionLabel);
        Future<void> mount() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: TimelinePage(library: library, media: [bed]),
            ),
          );
          await waitUntil(
            tester,
            () => tester
                .widget<DropdownMenu<int>>(bedMenu)
                .enabled,
          );
        }

        Future<void> select(String label, {Finder? from}) async {
          final menu = from ?? bedMenu;
          await tester.ensureVisible(menu);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).hitTestable().last);
          await tester.pumpAndSettle();
        }

        Future<SessionTimeline> saveAndRead() async {
          await tester.ensureVisible(find.text(copy.timelineSave));
          await tester.tap(find.text(copy.timelineSave));
          await tester.pump();
          await waitUntil(
            tester,
            () =>
                tester
                    .widget<OutlinedButton>(
                      find.widgetWithText(OutlinedButton, copy.timelineSave),
                    )
                    .onPressed !=
                null,
          );
          return (await tester.runAsync(() => store.read()))!.timeline;
        }

        await mount();
        expect(
          (tester
                      .widget<DropdownMenu<int>>(bedMenu)
                      .label
                  as Text)
              .data,
          copy.timelineBedTransitionLabel,
        );
        expect(
          tester
              .widget<DropdownMenu<int>>(bedMenu)
              .initialSelection,
          0,
        );
        await select(copy.timelineBedTransitionDuration(4));
        final explicit = await saveAndRead();
        expect(explicit.bedTransitionFrames, 4 * timelineRate);
        expect(
          explicit.blocks.map((b) => b.toJson()),
          legacy.blocks.map((b) => b.toJson()),
        );
        await tester.pumpWidget(const SizedBox());
        await mount();
        expect(
          tester
              .widget<DropdownMenu<int>>(bedMenu)
              .initialSelection,
          4 * timelineRate,
        );
        await select(copy.timelineBedTransitionAuto);
        expect((await saveAndRead()).toJson(), legacy.toJson());
        tester.view.physicalSize = const Size(320, 1700);
        await tester.pump();
        Future<void> expandSounds() async {
          final title = find.text(copy.timelineOptionalSounds);
          await tester.ensureVisible(title);
          await tester.tap(title);
          await tester.pumpAndSettle();
        }
        await expandSounds();
        final noise = find.widgetWithText(DropdownButtonFormField<int>, copy.timelineBackgroundLabel);
        final cue = find.widgetWithText(DropdownButtonFormField<int>, copy.timelineCueLabel);
        expect(tester.state<FormFieldState<int>>(noise).value, -1);
        expect(tester.state<FormFieldState<int>>(cue).value, -1);
        await select(copy.timelineBackgroundPink, from: noise);
        await select(copy.timelineCueGong, from: cue);
        final mixed = await saveAndRead();
        expect(mixed.background, TimelineBackground.pink);
        expect(mixed.transitionCue, TimelineTransitionCue.gong);
        await tester.pumpWidget(const SizedBox());
        await mount();
        await expandSounds();
        expect(tester.state<FormFieldState<int>>(noise).value, 1);
        expect(tester.state<FormFieldState<int>>(cue).value, 1);
        for (final (label, expected) in [
          (copy.quickRain, TimelineBackground.rain),
          (copy.quickOcean, TimelineBackground.ocean),
        ]) {
          await select(label, from: noise);
          final saved = await saveAndRead();
          expect(saved.background, expected);
          expect(saved.transitionCue, TimelineTransitionCue.gong);
          expect(saved.toJson()['schemaVersion'], 10);
          await tester.pumpWidget(const SizedBox());
          await mount();
          await expandSounds();
          expect(tester.state<FormFieldState<int>>(noise).value, expected.index);
        }
        await select(copy.timelineBackgroundOff, from: noise);
        expect((await saveAndRead()).background, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
