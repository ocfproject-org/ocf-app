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

const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR'), Locale('fr')];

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
  testWidgets(
    'Official and user stereo motion validation keeps the original block name in all four locales',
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
      for (final userSweep in [false, true]) {
        final bad = SessionTimeline(
          title: name,
          blocks: [
            SessionSegment(
              title: name,
              bedKey: bed.key,
              focusLevel: userSweep ? null : 10,
              sweepToNext: !userSweep,
              userSweepDirection: userSweep ? UserStereoSweep.up : null,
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
                  key: ValueKey((locale, userSweep)),
                  library: ManagedLibrary(root),
                  media: [bed],
                  starter: bad,
                ),
              ),
            ),
          );
          final expected = find.widgetWithText(
            OutlinedButton,
            copy.timelineSave,
          );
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
          final play = find.text(copy.timelinePlay);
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
          expect(
            find.text(
              userSweep
                  ? copy.segUserSweepNextInvalid(name)
                  : copy.segSweepNextInvalid(name),
            ),
            findsOneWidget,
          );
        }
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
        final draftFile = File('${root.path}/session-timeline.json');
        final before = draftFile.readAsBytesSync();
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
        final scroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(swap, 130, scrollable: scroll);
        await tester.ensureVisible(swap);
        await tester.tap(swap.hitTestable());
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
        await Scrollable.ensureVisible(tester.element(browse), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(browse.hitTestable());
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
                saveNamedSession: (result) async {
                  named = result.timeline;
                },
              ),
            ),
          ),
        );
        await waitFor(tester, find.text(copy.timelineCustomCopy));
        await tester.tap(find.text(copy.savedMixSave));
        await waitFor(tester, find.text(copy.timelineUpdated));
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineUpdated), findsOneWidget);
        expect(jsonEncode(named!.toJson()), jsonEncode(incoming.toJson()));
        expect(draftFile.readAsBytesSync(), orderedEquals(before));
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
