// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/timeline_options_copy.dart';
import 'package:ocf_preview/media.dart';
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
        final copy = TimelineOptionsCopy(locale.toLanguageTag());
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
        final field = find.widgetWithText(TextField, copy.timelineName);
        await waitFor(
          tester,
          find.byWidgetPredicate((widget) =>
              widget is TextField &&
              widget.controller?.text == 'My timeline' &&
              widget.enabled == true),
        );
        expect(field, findsOneWidget);
        expect(
          find.widgetWithText(TextField, copy.timelineLimit),
          findsOneWidget,
        );
        expect(find.text(copy.timelineNoSignal), findsWidgets);
        final add = find.text(copy.timelineAddSaved(blockTitle));
        final scroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(add, 130, scrollable: scroll);
        await Scrollable.ensureVisible(tester.element(add), alignment: .5);
        await tester.pumpAndSettle();
        expect(add.hitTestable(), findsOneWidget);
        await tester.tap(add.hitTestable());
        await tester.pumpAndSettle();
        expect(find.text(copy.timelineAddedNumber(blockTitle, 1)), findsOneWidget);
        expect(find.byTooltip(copy.timelineEditBlock(1)), findsOneWidget);
        expect(find.byTooltip(copy.timelineRemoveBlock(1)), findsOneWidget);
        if (locale.languageCode != 'en') {
          expect(find.widgetWithText(TextField, 'Timeline name'), findsNothing);
        }
      },
    );
  }
}
