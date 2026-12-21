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
                .widget<DropdownMenu<int>>(find.byType(DropdownMenu<int>))
                .enabled,
          );
        }

        Future<void> select(String label) async {
          final menu = find.byType(DropdownMenu<int>);
          await tester.ensureVisible(menu);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          await tester.pumpAndSettle();
        }

        Future<SessionTimeline> saveAndRead() async {
          await tester.tap(find.text('Save timeline'));
          await tester.pump();
          await waitUntil(
            tester,
            () =>
                tester
                    .widget<OutlinedButton>(
                      find.widgetWithText(OutlinedButton, 'Save timeline'),
                    )
                    .onPressed !=
                null,
          );
          return (await tester.runAsync(() => store.read()))!.timeline;
        }

        await mount();
        expect(
          (tester
                      .widget<DropdownMenu<int>>(find.byType(DropdownMenu<int>))
                      .label
                  as Text)
              .data,
          copy.timelineBedTransitionLabel,
        );
        expect(
          tester
              .widget<DropdownMenu<int>>(find.byType(DropdownMenu<int>))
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
              .widget<DropdownMenu<int>>(find.byType(DropdownMenu<int>))
              .initialSelection,
          4 * timelineRate,
        );
        await select(copy.timelineBedTransitionAuto);
        expect((await saveAndRead()).toJson(), legacy.toJson());
      },
    );
  }
}
