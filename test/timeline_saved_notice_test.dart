// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 120 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _until(tester, () => finder.evaluate().length == 1);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (locale, accessible, followAction) in const [
    (Locale('en'), false, false),
    (Locale('es'), true, false),
    (Locale('pt', 'BR'), false, true),
    (Locale('fr'), false, false),
    (Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'), true, true),
  ]) {
    testWidgets(
      'saved success expires or action opens saved session $locale accessible=$accessible',
      (tester) async {
        final root = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('ocf-saved-notice-'),
        ))!;
        addTearDown(() => root.delete(recursive: true));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 1000);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final library = ManagedLibrary(root);
        final shelf = MorningSessionStore(library);
        final start = SessionTimeline(
          title: 'Synthetic saved notice',
          blocks: [
            SessionSegment(
              title: 'Silent timed block',
              voices: [],
              fixedFrames: 5 * timelineRate,
            ),
          ],
        );
        final copy = lookupAppLocalizations(locale);
        TimelinePlayback? chosen;
        MorningSession? reopenedViaAction;
        const nowPlayingKey = ValueKey('saved-notice-playback-route');
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(accessibleNavigation: accessible),
              child: child!,
            ),
            home: Builder(
              builder: (context) {
                Future<void> openShelf() => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => SavedSessionsPage(
                      load: shelf.list,
                      play: (id) async {
                        reopenedViaAction = await shelf.load(id);
                      },
                      canEdit: shelf.canDeleteLocalSession,
                      canDelete: shelf.canDeleteLocalSession,
                      edit: (_) async {},
                      delete: shelf.deleteLocalSession,
                    ),
                  ),
                );
                return Scaffold(
                  body: FilledButton(
                    onPressed: () async {
                      chosen = await Navigator.of(context)
                          .push<TimelinePlayback>(
                            MaterialPageRoute(
                              builder: (_) => TimelinePage(
                                library: library,
                                media: [],
                                starter: start,
                                loadFocusBeds: () async => [],
                                saveNamedSession: (value) async {
                                  await shelf.saveTimeline(
                                    value.timeline,
                                    artwork: value.artwork,
                                  );
                                },
                                openSavedSessions: openShelf,
                              ),
                            ),
                          );
                      if (chosen != null && context.mounted) {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => const Scaffold(
                              body: Text('Playback route', key: nowPlayingKey),
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('Open editor'),
                  ),
                );
              },
            ),
          ),
        );
        await _tap(tester, find.text('Open editor'));
        final save = find.widgetWithText(
          OutlinedButton,
          copy.timelineSaveNamed,
        );
        await _until(
          tester,
          () =>
              save.evaluate().length == 1 &&
              tester.widget<OutlinedButton>(save).onPressed != null,
        );
        await _tap(tester, save);
        final notice = find.byType(SnackBar);
        await _until(tester, () => notice.evaluate().length == 1);
        await tester.pump(const Duration(milliseconds: 350));
        final snackbar = tester.widget<SnackBar>(notice);
        expect(snackbar.persist, isFalse);
        expect(snackbar.duration, Duration(seconds: accessible ? 12 : 6));
        expect(snackbar.action!.label, copy.savedSessionsTitle);
        expect(
          find.descendant(
            of: notice,
            matching: find.text(copy.savedSessionsConfirmation),
          ),
          findsOneWidget,
        );
        final named = (await tester.runAsync(shelf.list))!.single;
        final disk = (await tester.runAsync(() => shelf.load(named.id)))!;
        expect(disk.playable, isTrue);
        expect(disk.recipe!.timeline!.toJson(), start.toJson());
        await tester.pump(Duration(seconds: accessible ? 7 : 2));
        expect(notice, findsOneWidget); // Still actionable before expiry.
        if (followAction) {
          await _tap(
            tester,
            find.descendant(
              of: notice,
              matching: find.text(copy.savedSessionsTitle),
            ),
          );
          final row = find
              .descendant(
                of: find.byType(SavedSessionsPage),
                matching: find.byKey(ValueKey(named.id)),
              )
              .hitTestable();
          await _until(tester, () => row.evaluate().length == 1);
          expect(
            find.descendant(of: row, matching: find.text(start.title)),
            findsOneWidget,
          );
          await _tap(tester, row);
          await _until(tester, () => reopenedViaAction != null);
          expect(reopenedViaAction!.recipe!.timeline!.toJson(), start.toJson());
          await tester.pump(const Duration(seconds: 1));
          expect(notice, findsNothing);
        } else {
          // The actual timeline route returns the selected playback document to
          // the shell. Keep its root messenger alive as in Now Playing.
          await _tap(tester, find.text(copy.timelinePlay));
          await _until(
            tester,
            () => find.byKey(nowPlayingKey).evaluate().length == 1,
          );
          expect(chosen!.timeline.toJson(), start.toJson());
          await tester.pump(const Duration(seconds: 15));
          await tester.pump(const Duration(milliseconds: 400));
          expect(notice, findsNothing);
          expect(find.byKey(nowPlayingKey), findsOneWidget);
        }
        final stillSaved = (await tester.runAsync(() => shelf.load(named.id)))!;
        expect(stillSaved.recipe!.timeline!.toJson(), start.toJson());
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
