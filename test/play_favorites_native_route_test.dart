// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/play_favorites_page.dart';
import 'package:ocf_preview/quick_play_ambience.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup_store.dart';
import 'package:ocf_preview/welcome.dart';

class _DismissedWelcome implements WelcomeStore {
  const _DismissedWelcome();
  @override
  Future<bool> isDismissed() async => true;
  @override
  Future<void> dismiss() async {}
}

void main() {
  final env = Platform.environment;
  final isolated =
      Platform.isLinux &&
      env['OCF_VERIFY_FAVORITES_ROUTE'] == '1' &&
      (env['XDG_DATA_HOME'] ?? '').startsWith('/tmp/ocf-favorites-native.') &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith('/tmp/ocf-favorites-native.');
  testWidgets(
    'actual Play home opens both real favorite routes with no auto-play',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = [const Locale('en')];
      addTearDown(dispatcher.clearLocalesTestValue);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 1100);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final semantics = tester.ensureSemantics();
      try {
        late MorningSessionStore shelf;
        late MorningSession saved;
        late NativeEngine engine;
        late OfficialAudio record;
        late String subject;
        late WebBackupStore records;
        late File workingDraft;
        late List<int> workingBytes;
        await tester.runAsync(() async {
          final library = await ManagedLibrary.open();
          expect(library.root.path, startsWith(env['XDG_DATA_HOME']!));
          shelf = MorningSessionStore(library);
          saved = await shelf.saveTimeline(
            SessionTimeline(
              title: 'Favorite fixture journey',
              blocks: [
                SessionSegment(
                  title: 'Fixture hold',
                  voices: const [],
                  fixedFrames: timelineRate,
                ),
              ],
            ),
          );
          record = OfficialAudio.browse(
            File('assets/catalog/catalog.json').readAsBytesSync(),
          ).firstWhere((row) => row.functionId == 'OCF-FND-002');
          subject = record.functionId;
          records = WebBackupStore(library.root);
          await records.setBrowseFlag(subject, 'favorite', true);
          final block = SessionSegment(
            title: 'Existing draft',
            voices: const [],
            fixedFrames: timelineRate * 2,
          );
          await TimelineStore(library.root).write(
            SessionTimeline(title: 'Keep my unsaved draft', blocks: [block]),
            [block],
          );
          workingDraft = File('${library.root.path}/session-timeline.json');
          workingBytes = await workingDraft.readAsBytes();
        });
        Future<void> waitFor(bool Function() done, String step) async {
          for (var i = 0; i < 150 && !done(); i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(done(), isTrue, reason: step);
        }

        Future<void> tap(Finder finder) async {
          await waitFor(() => finder.evaluate().length == 1, '$finder');
          await tester.ensureVisible(finder);
          await tester.pump();
          await waitFor(
            () => finder.hitTestable().evaluate().length == 1,
            'hit-testable $finder',
          );
          await tester.tap(finder.hitTestable());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
        }

        await tester.pumpWidget(
          OcfPreview(
            welcome: const _DismissedWelcome(),
            createEngine: () => engine = NativeEngine(),
          ),
        );
        Finder destination(String label) => find.byWidgetPredicate(
          (w) => w is NavigationDestination && w.label == label,
        );
        final createTab = destination('Create');
        await tap(createTab);
        final savedButton = find.widgetWithText(
          OutlinedButton,
          'Saved sessions',
        );
        await waitFor(
          () =>
              savedButton.evaluate().length == 1 &&
              tester.widget<OutlinedButton>(savedButton).onPressed != null,
          'saved sessions route ready',
        );
        await tap(savedButton);
        await waitFor(
          () =>
              find.byType(SavedSessionsPage).evaluate().length == 1 &&
              find.byTooltip('Add to favorites').evaluate().length == 1,
          'actual saved favorite toggle',
        );
        await tap(find.byTooltip('Add to favorites'));
        await waitFor(
          () => find.byTooltip('Remove from favorites').evaluate().length == 1,
          'favorite persisted',
        );
        expect(await tester.runAsync(shelf.favoriteIds), {saved.id});
        await tester.pageBack();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tap(destination('Play'));
        final homeFavorite = find.widgetWithText(OutlinedButton, 'Favorites');
        await waitFor(
          () =>
              homeFavorite.evaluate().length == 1 &&
              tester.widget<OutlinedButton>(homeFavorite).onPressed != null,
          'main Play favorites button',
        );
        await tap(homeFavorite);
        final officialRow = find.byKey(ValueKey('favorite-official-$subject'));
        final timelineRow = find.byKey(
          ValueKey('favorite-timeline-${saved.id}'),
        );
        await waitFor(
          () =>
              officialRow.evaluate().length == 1 &&
              timelineRow.evaluate().length == 1,
          'both favorite source types',
        );
        await tap(officialRow);
        await waitFor(
          () =>
              find.byType(OfficialPage).evaluate().length == 1 &&
              find.byTooltip('Back to sessions').evaluate().length == 1,
          'actual official recording detail',
        );
        expect(engine.state, PlaybackState.stopped);
        final flag = find.widgetWithText(FilterChip, 'Favorite');
        await waitFor(
          () =>
              flag.evaluate().length == 1 &&
              tester.widget<FilterChip>(flag).selected,
          'existing official favorite flag',
        );
        await tap(flag);
        await waitFor(
          () => !tester.widget<FilterChip>(flag).selected,
          'official unfavorite persisted',
        );
        expect((await tester.runAsync(records.load))!['flags'], isEmpty);
        await tap(flag);
        await waitFor(
          () => tester.widget<FilterChip>(flag).selected,
          'official favorite restored',
        );
        await tap(find.byTooltip('Back to sessions'));
        await tap(find.byTooltip('Back to Favorites'));
        await waitFor(
          () => timelineRow.evaluate().length == 1,
          'favorites reload',
        );
        await tap(timelineRow);
        await waitFor(
          () =>
              find.byType(FavoriteTimelineReviewPage).evaluate().length == 1 &&
              find.text('Fixture hold').evaluate().length == 1,
          'actual saved timeline review',
        );
        expect(engine.state, PlaybackState.stopped);
        await tap(
          find.descendant(
            of: find.byType(FavoriteTimelineReviewPage),
            matching: find.byTooltip('Back'),
          ),
        );
        await tap(
          find.descendant(
            of: timelineRow,
            matching: find.byTooltip('Remove from favorites'),
          ),
        );
        await waitFor(
          () =>
              timelineRow.evaluate().isEmpty &&
              officialRow.evaluate().length == 1,
          'remove one favorite only',
        );
        expect(await tester.runAsync(shelf.favoriteIds), isEmpty);
        expect((await tester.runAsync(shelf.list))!.single.id, saved.id);
        await tap(
          find.descendant(
            of: officialRow,
            matching: find.byTooltip('Remove from favorites'),
          ),
        );
        await waitFor(
          () => officialRow.evaluate().isEmpty,
          'official favorite removed from unified page',
        );
        expect((await tester.runAsync(records.load))!['flags'], isEmpty);
        expect(await tester.runAsync(workingDraft.readAsBytes), workingBytes);
        expect(engine.state, PlaybackState.stopped);
        // Actual Settings route displays the same bundled notice registered
        // by production main(), including all three named CC0 creators.
        LicenseRegistry.addLicense(fieldRecordingCredits);
        await tester.pageBack();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tap(destination('Settings'));
        final licenses = find.text('Open-source licenses');
        if (licenses.evaluate().isEmpty) {
          await tester.scrollUntilVisible(licenses, 250,
            scrollable: find.byType(Scrollable).first);
        }
        await tap(licenses);
        final credits = find.text('Field recordings / CC0');
        await waitFor(() => find.byType(ListView).evaluate().isNotEmpty,
          'actual licenses list');
        if (credits.evaluate().isEmpty) {
          await tester.scrollUntilVisible(credits, 200,
             scrollable: find.byType(Scrollable).first);
        }
        await tap(credits);
        for (final creator in ['richwise', 'Nox_Sound', 'PospecStudio']) {
          final text = find.textContaining(creator);
          if (text.evaluate().isEmpty) {
            await tester.scrollUntilVisible(text, 180,
              scrollable: find.byType(Scrollable).first);
          }
          expect(text, findsAtLeastNWidgets(1));
        }
        expect(find.textContaining('CC0 1.0 Universal'), findsAtLeastNWidgets(1));
        expect(engine.state, PlaybackState.stopped);

        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
      } finally {
        semantics.dispose();
      }
    },
    skip: !isolated,
  );
}
