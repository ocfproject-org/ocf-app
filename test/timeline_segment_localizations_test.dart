// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/timeline_options_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

class _Library extends ManagedLibrary {
  _Library(super.root, this.items);
  final List<LocalAudio> items;
  @override
  Future<List<LocalAudio>> list() async => items;
}

Future<void> _reveal(
  WidgetTester tester,
  Finder item, {
  bool before = false,
}) async {
  final scroll = tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  if (item.hitTestable().evaluate().isEmpty) {
    scroll.jumpTo(before ? scroll.maxScrollExtent : scroll.minScrollExtent);
    await tester.pumpAndSettle();
  }
  for (var i = 0; i < 85 && item.hitTestable().evaluate().isEmpty; i++) {
    final next = (scroll.pixels + (before ? -130 : 130)).clamp(
      scroll.minScrollExtent,
      scroll.maxScrollExtent,
    );
    scroll.jumpTo(next.toDouble());
    await tester.pumpAndSettle();
  }
  expect(item.hitTestable(), findsOneWidget);
}

Future<void> _tap(
  WidgetTester tester,
  Finder item, {
  bool before = false,
}) async {
  await _reveal(tester, item, before: before);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in _locales) {
    test(
      'stereo sweep explains supported levels and timing: $locale',
      () async {
        final copy = await AppLocalizations.delegate.load(locale);
        for (final level in ['10', '11', '12', '15', '21']) {
          expect(copy.segSweepHelp, contains(level));
          expect(copy.segSweepInvalid, contains(level));
          expect(copy.segSweepNextInvalid('Example block'), contains(level));
        }
        expect(copy.segSweepHelp, contains('30'));
        expect(copy.segSweepHelp, contains('4'));
      expect(
        copy.segSweepHelp,
        endsWith(switch (locale.languageCode) {
          'es' => 'Esto es independiente del fundido entre pistas de fondo.',
          'pt' => 'Isso é separado da transição entre as faixas de fundo.',
          _ => 'This is separate from the fade between beds.',
        }),
      );
        expect(
          copy.segSweepNextInvalid('Example block'),
          contains('Example block'),
        );
      },
    );

    testWidgets(
      'real segment editor retains timing and managed audio at 200%: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(410, 820));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-segment-locale-');
        addTearDown(() => root.deleteSync(recursive: true));
        final bed = LocalAudio(
          'a' * 64,
          'wav',
          'Fixture bed Ω',
          MediaRole.signalBed,
          60,
        );
        final clip = LocalAudio(
          'b' * 64,
          'wav',
          'Fixture voice Ω',
          MediaRole.narration,
          3,
        );
        final library = _Library(root, [bed, clip]);
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: _locales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: TimelinePage(
                library: library,
                media: [bed, clip],
                loadFocusBeds: () async => [],
              ),
            ),
          );
          for (
            var i = 0;
            i < 40 && find.text(TimelineOptionsCopy(locale.toLanguageTag()).timelineNewBlock).evaluate().isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
            if (i > 10) {
              await tester.drag(
                find.byType(ListView).first,
                const Offset(0, -220),
              );
              await tester.pump();
            }
          }
        });
        await tester.pumpAndSettle();
        await _tap(tester, find.text(TimelineOptionsCopy(locale.toLanguageTag()).timelineNewBlock));
        expect(find.widgetWithText(AppBar, copy.segName), findsOneWidget);
        final title = find.widgetWithText(TextField, copy.segBlockName);
        const blockName = 'Exact block Ω';
        await tester.enterText(title, blockName);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _tap(
          tester,
          find.widgetWithText(DropdownButtonFormField<String>, copy.segBed),
        );
        await tester.tap(find.text(bed.title).last);
        await tester.pumpAndSettle();
        final offset = find.widgetWithText(TextField, copy.segBedStart);
        await _reveal(tester, offset);
        await tester.enterText(offset, '0:05');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final addVoice = find.text(copy.segAddVoice);
        await _tap(tester, addVoice);
        final removeVoice = find.text(copy.segRemoveVoice(1));
        await _tap(tester, removeVoice, before: true);
        expect(removeVoice, findsNothing);

        final duration = find.widgetWithText(TextField, copy.segLength);
        await _reveal(tester, duration);
        await tester.enterText(duration, '1:99');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final keep = find.text(copy.segKeepOrder);
        await _tap(tester, keep);
        expect(find.text(copy.segTimeInvalid), findsOneWidget);
        await _reveal(tester, duration, before: true);
        await tester.enterText(duration, '0:12');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _tap(tester, keep);
        final edit = find.byTooltip(
          TimelineOptionsCopy(locale.toLanguageTag()).timelineEditBlock(1),
        );
        await _tap(tester, edit, before: true);
        expect(find.widgetWithText(AppBar, copy.segName), findsOneWidget);
        expect(tester.widget<TextField>(title).controller!.text, blockName);
        await _reveal(tester, offset);
        expect(tester.widget<TextField>(offset).controller!.text, '5');
        final libraryFiles = root
            .listSync()
            .map((entity) => entity.path)
            .toList();
        final time = find.widgetWithText(TextField, copy.segLength);
        await _reveal(tester, time);
        expect(tester.widget<TextField>(time).controller!.text, '12');
        await tester.enterText(time, '0:14');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _tap(tester, find.text(copy.segSave));
        expect(root.listSync().map((e) => e.path).toList(), libraryFiles);

        // A blank edit preserves the stored custom name; a new blank
        // or whitespace-only name gets the next free localized number.
        await _tap(tester, edit, before: true);
        await tester.enterText(title, '   ');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _tap(tester, find.text(copy.segSave));
        for (var n = 1; n <= 2; n++) {
          await _tap(tester, find.text(TimelineOptionsCopy(locale.toLanguageTag()).timelineNewBlock));
          expect(
            tester.widget<TextField>(title).decoration?.hintText,
            copy.segDefaultBlockName(n),
          );
          if (n == 2) await tester.enterText(title, '   ');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          await _tap(
            tester,
            find.widgetWithText(DropdownButtonFormField<String>, copy.segBed),
          );
          await tester.tap(find.text(bed.title).last);
          await tester.pumpAndSettle();
          await _tap(tester, keep);
          await _reveal(
            tester,
            find.text('${n + 1}. ${copy.segDefaultBlockName(n)}'),
          );
        }

        final save = find.text('Save timeline');
        await _reveal(tester, save, before: true);
        await tester.runAsync(() async {
          await tester.tap(save);
          final ready = find.text(
            'Timeline and reusable blocks saved on this device.',
          );
          for (var i = 0; i < 250 && ready.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        final saved = (await tester.runAsync(TimelineStore(root).read))!;
        final placed = saved.timeline.blocks.first;
        expect(saved.timeline.blocks.map((block) => block.title), [
          blockName,
          copy.segDefaultBlockName(1),
          copy.segDefaultBlockName(2),
        ]);
        expect(placed.title, blockName);
        expect(placed.bedKey, bed.key);
        expect(placed.bedOffsetFrames, 5 * timelineRate);
        expect(placed.fixedFrames, 14 * timelineRate);
        expect(placed.voices, isEmpty);
        expect(saved.presets.first.fixedFrames, 12 * timelineRate);
        expect(Directory('${root.path}/media').existsSync(), isFalse);

        final options = TimelineOptionsCopy(locale.toLanguageTag());
        await _tap(tester, find.byTooltip(options.timelineRemoveBlock(1)));
        await _reveal(tester, find.text(blockName));
        await _reveal(
          tester,
          find.text(options.timelineNumberedBlock(1, copy.segDefaultBlockName(1))),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
