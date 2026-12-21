// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

Future<void> waitFor(WidgetTester tester, Finder target) async {
  for (var tries = 0; tries < 100 && target.evaluate().isEmpty; tries++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(target, findsOneWidget);
}

MaterialApp host(Locale locale, TimelinePage child) => MaterialApp(
  locale: locale,
  supportedLocales: locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

void main() {
  for (final locale in locales) {
    testWidgets(
      'timeline localizes actual form and saved-block messages: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 1330));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-timeline-copy-');
        addTearDown(() => root.deleteSync(recursive: true));
        final copy = await AppLocalizations.delegate.load(locale);
        final lib = ManagedLibrary(root);
        final bed = LocalAudio(
          'a' * 64,
          'wav',
          'Original bed Ω',
          MediaRole.signalBed,
          50,
        );
        final voice = LocalAudio(
          'b' * 64,
          'wav',
          'Original voice Ω',
          MediaRole.narration,
          3,
        );
        const blockTitle = 'Fixture authored block Ω';
        final block = SessionSegment(
          title: blockTitle,
          bedKey: bed.key,
          bedGain: .65,
          voices: [SegmentVoice(voice.key, 0, .9)],
          fixedFrames: 12 * timelineRate,
        );
        final store = TimelineStore(root);
        await tester.runAsync(
          () => store.write(SessionTimeline(title: 'My timeline', blocks: []), [
            block,
          ]),
        );
        await tester.runAsync(
          () => tester.pumpWidget(
            host(locale, TimelinePage(library: lib, media: [bed, voice])),
          ),
        );
        final title = find.widgetWithText(TextField, copy.timelineName);
        await waitFor(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.controller?.text == copy.timelineDefaultName &&
                widget.enabled == true,
          ),
        );
        final printedTitle = switch (locale.languageCode) {
          'es' => 'Línea de tiempo de la sesión',
          'pt' => 'Linha do tempo da sessão',
          _ => 'Session timeline',
        };
        expect(find.widgetWithText(AppBar, printedTitle), findsOneWidget);
        final semantics = tester.ensureSemantics();
        try {
          expect(
            find.bySemanticsLabel(
              copy.timelineLocation(copy.tabCreate, printedTitle),
            ),
            findsOneWidget,
          );
        } finally {
          semantics.dispose();
        }
        expect(
          tester.widget<TextField>(title).controller!.text,
          copy.timelineDefaultName,
        );
        expect(find.text(copy.timelineNoSignal), findsWidgets);
        expect(find.text(copy.timelineAddSavedHint), findsOneWidget);
        final add = find.text(copy.timelineAddSaved(blockTitle));
        final scroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(add, 130, scrollable: scroll);
        expect(find.text(copy.timelineVoiceCount(1)), findsOneWidget);
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(
          find.text(copy.timelineAddedNumber(blockTitle, 1)),
          findsOneWidget,
        );

        final levels = find.text(copy.timelineSetLevels);
        await tester.scrollUntilVisible(levels, -130, scrollable: scroll);
        await tester.tap(levels);
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineSetLevelsHelp), findsOneWidget);
        await tester.tap(find.text(copy.timelineSetBedLevel));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineBedLevel(65)), findsOneWidget);
        await tester.tap(find.text(copy.timelineApplyLevels));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineLevelsWorking), findsOneWidget);

        final limit = find.widgetWithText(TextField, copy.timelineLimit);
        await tester.scrollUntilVisible(limit, -130, scrollable: scroll);
        await tester.enterText(limit, '1:99');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final save = find.text(copy.timelineSave);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text(copy.segTimeInvalid), findsOneWidget);
        await tester.enterText(limit, '0:15');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.runAsync(() => tester.tap(save));
        await waitFor(tester, find.text(copy.timelineDraftSaved));
        final record = (await tester.runAsync(store.read))!;
        expect(record.timeline.title, 'My timeline');
        expect(record.timeline.limitFrames, 15 * timelineRate);
        expect(record.timeline.blocks.single.title, blockTitle);
        expect(record.timeline.blocks.single.bedKey, bed.key);
        expect(record.timeline.blocks.single.voices.single.audioKey, voice.key);
        expect(record.presets.single.title, blockTitle);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'English source, Spanish and Brazilian validation keep the original block name',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync(
        'ocf-timeline-sweep-copy-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final bed = LocalAudio(
        'c' * 64,
        'wav',
        'Bed Ω',
        MediaRole.signalBed,
        120,
      );
      const name = 'Untranslated authored name Ω';
      final bad = SessionTimeline(
        title: name,
        blocks: [
          SessionSegment(
            title: name,
            bedKey: bed.key,
            focusLevel: 10,
            sweepToNext: true,
            voices: [],
            fixedFrames: 120 * timelineRate,
          ),
        ],
      );
      for (final locale in locales) {
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                key: ValueKey(locale),
                library: ManagedLibrary(root),
                media: [bed],
                starter: bad,
              ),
            ),
          ),
        );
        final expected = find.widgetWithText(OutlinedButton, copy.timelineSave);
        final keep = find.widgetWithText(
          OutlinedButton,
          copy.timelineKeepCurrent,
        );
        await waitFor(
          tester,
          find.byWidgetPredicate(
            (w) =>
                w is OutlinedButton &&
                w.onPressed != null &&
                w.child is Text &&
                (w.child! as Text).data == copy.timelineKeepCurrent,
          ),
        );
        expect(keep, findsOneWidget);
        expect(expected, findsNothing);
        final play = find.widgetWithText(FilledButton, copy.timelinePlay);
        expect(
          tester
              .widget<TextField>(
                find.widgetWithText(TextField, copy.timelineName),
              )
              .controller!
              .text,
          name,
        );
        await tester.tap(play);
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineErrorNeedAwake(name)), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
  for (final locale in locales) {
    testWidgets(
      'imported timeline, saved block chooser and named edit: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(450, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-timeline-imported-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final library = ManagedLibrary(root);
        final store = TimelineStore(root);
        final copy = await AppLocalizations.delegate.load(locale);
        final bed = LocalAudio(
          'd' * 64,
          'wav',
          'Existing bed Ω',
          MediaRole.signalBed,
          60,
        );
        final preset = SessionSegment(
          title: 'Original saved block Ω',
          bedKey: bed.key,
          voices: [],
          fixedFrames: 50 * timelineRate,
        );
        final unrelated = SessionTimeline(
          title: 'Unrelated working draft Ω',
          blocks: [],
        );
        await tester.runAsync(() => store.write(unrelated, [preset]));
        final incoming = SessionTimeline(
          title: 'User import Ω',
          blocks: [preset],
          ending: TimelineEnding.wakingC1,
          wakingMarkers: (
            returned: timelineRate,
            closer: 2 * timelineRate,
            lastWord: 3 * timelineRate,
          ),
        );
        final recipe = PackRecipe(
          incoming.title,
          MixDraft(),
          [bed],
          {},
          {},
          incoming,
        );
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                library: library,
                media: [bed],
                imported: (recipe: recipe, artwork: null),
              ),
            ),
          ),
        );
        await waitFor(tester, find.text(copy.timelineImported));
        expect(find.text(copy.timelineLegacyHelp), findsOneWidget);
        expect(
          find.widgetWithText(TextField, copy.timelineWakingReturnComplete),
          findsOneWidget,
        );
        final swap = find.text(copy.timelineUseLastDuration);
        await tester.ensureVisible(swap);
        await tester.tap(swap);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextField, copy.timelineWakingTail),
          findsOneWidget,
        );

        final browse = find.widgetWithText(
          OutlinedButton,
          copy.timelineBrowseSaved,
        );
        final list = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(browse, 140, scrollable: list);
        await tester.tap(browse);
        await tester.pumpAndSettle();
        final dialog = find.byType(SimpleDialog);
        expect(
          find.descendant(
            of: dialog,
            matching: find.text(copy.timelineBrowseSaved),
          ),
          findsOneWidget,
        );
        final entry = find.descendant(
          of: dialog,
          matching: find.text(preset.title),
        );
        expect(entry, findsOneWidget);
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(
          find.text(copy.timelineBlockAdded(preset.title)),
          findsOneWidget,
        );

        SessionTimeline? named;
        await tester.runAsync(
          () => tester.pumpWidget(
            host(
              locale,
              TimelinePage(
                key: const ValueKey('named-test'),
                library: library,
                media: [bed],
                starter: incoming,
                editingNamedSession: true,
                saveNamedSession: (result) async => named = result.timeline,
              ),
            ),
          ),
        );
        await waitFor(tester, find.text(copy.timelineCustomCopy));
        await tester.tap(find.text(copy.savedMixSave));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineUpdated), findsOneWidget);
        expect(jsonEncode(named!.toJson()), jsonEncode(incoming.toJson()));
        final saved = (await tester.runAsync(store.read))!;
        expect(
          jsonEncode(saved.timeline.toJson()),
          jsonEncode(unrelated.toJson()),
        );
        expect(saved.presets.single.title, preset.title);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
