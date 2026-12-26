// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/play_favorites_page.dart';
import 'package:ocf_preview/quick_play_favorites.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

SessionTimeline timeline(String title) => SessionTimeline(
  title: title,
  blocks: [
    SessionSegment(
      title: 'Synthetic silent block',
      voices: const [],
      fixedFrames: timelineRate,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory scratch;
  late Directory source;
  late MorningSessionStore shelf;
  late WebBackupStore settings;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-favorites-test-');
    source = await Directory('${scratch.path}/source').create();
    shelf = MorningSessionStore(ManagedLibrary(source));
    settings = WebBackupStore(source);
  });
  tearDown(() async => scratch.delete(recursive: true));

  test('favorites reopen, preserve website identity, move on named timeline edit, and remove on deletion', () async {
    final a = await shelf.saveTimeline(timeline('One'));
    final b = await shelf.saveTimeline(timeline('Two'));
    await shelf.favorite(a.id, true);
    await shelf.favorite(a.id, true);
    await shelf.pin(a.id);
    final fromWebsite = WebBackup.parse(
      jsonEncode({
        'schema': 2,
        'records': <Object?>[],
        'flags': [
          {'subject': 'OCF-FND-002', 'kind': 'favorite'},
        ],
      }),
    );
    await settings.apply(await settings.preview(fromWebsite));
    final reopened = MorningSessionStore(ManagedLibrary(source));
    expect(await reopened.favoriteIds(), {a.id});
    expect((await reopened.favorites()).single.title, 'One');
    expect(await reopened.pinnedIds(), {a.id});
    final newA = await reopened.replaceNamedTimeline(
      a.id,
      timeline('Renamed One'),
    );
    expect(newA.id, isNot(a.id));
    expect(await reopened.favoriteIds(), {newA.id});
    expect(await reopened.pinnedIds(), {newA.id});
    await reopened.favorite(b.id, true);
    await reopened.favorite(newA.id, false);
    expect(await reopened.pinnedIds(), {newA.id});
    expect((await reopened.list()).map((s) => s.id), contains(newA.id));
    await reopened.deleteLocalSession(b.id);
    expect(await reopened.favoriteIds(), isEmpty);
    expect(await reopened.pinnedIds(), {newA.id});
    final catalog = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    );
    final found = resolveOfficialFavorites(await settings.load(), catalog);
    expect(found.single.subject, 'OCF-FND-002');
    expect(found.single.offer?.functionId, 'OCF-FND-002');
    expect(
      await settings.load(),
      containsPair('flags', [
        {'subject': 'OCF-FND-002', 'kind': 'favorite'},
      ]),
    );
  });

  test('stale or absent recipe remains removable without touching official flags or another session', () async {
    final saved = await shelf.saveTimeline(timeline('Available'));
    await settings.setTimelineFavorite('a' * 64, true);
    await shelf.favorite(saved.id, true);
    expect((await shelf.favorites()).first.playable, isFalse);
    await shelf.favorite('a' * 64, false);
    expect(await shelf.favoriteIds(), {saved.id});
    await expectLater(shelf.favorite('b' * 64, true), throwsFormatException);
    expect(await shelf.favoriteIds(), {saved.id});
    await expectLater(
      settings.setTimelineFavorite('../escape', true),
      throwsFormatException,
    );
    expect(
      () => WebBackup.fromNativeLibrary({
        'schema': 1,
        'records': <Object?>[],
        'flags': <Object?>[],
        'custom': [],
        'favorites': [],
        'routine': [],
        'site': null,
        'smart': null,
        'nativeTimelineFavorites': [saved.id, saved.id],
      }),
      throwsFormatException,
    );
    expect(
      () => WebBackup.parse(
        jsonEncode({
          'schema': 2,
          'records': <Object?>[],
          'flags': <Object?>[],
          'nativeTimelineFavorites': [saved.id],
        }),
      ),
      throwsFormatException,
    );
  });

  test('sessions-only real archive preserves favorite links and existing target preferences', () async {
    final saved = await shelf.saveTimeline(timeline('Shared timeline'));
    await shelf.favorite(saved.id, true);
    await shelf.pin(saved.id);
    await settings.setBrowseFlag('OCF-FND-002', 'favorite', true);
    final target = await Directory('${scratch.path}/target').create();
    final targetShelf = MorningSessionStore(ManagedLibrary(target));
    final old = await targetShelf.saveTimeline(timeline('Already here'));
    await targetShelf.favorite(old.id, true);
    final targetSettings = WebBackupStore(target);
    await targetSettings.setBrowseFlag('OCF-FND-001', 'favorite', true);
    final work = await Directory('${scratch.path}/work').create();
    final backup = await prepareNativeBackup(
      source: source,
      workParent: work,
      categories: {BackupCategory.sessions},
      inspectAudio: (_) async => fail('No media to inspect'),
    );
    addTearDown(backup.dispose);
    final restore = await prepareNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
      inspectAudio: (_) async => fail('No media to inspect'),
    );
    await restore.apply();
    await restore.dispose();
    expect(await targetShelf.favoriteIds(), {saved.id, old.id});
    expect(
      (await targetShelf.favorites()).map((row) => row.title),
      containsAll(['Shared timeline', 'Already here']),
    );
    expect(await targetShelf.pinnedIds(), isEmpty);
    expect((await targetSettings.load())['flags'], [
      {'subject': 'OCF-FND-001', 'kind': 'favorite'},
    ]);
    expect(
      nativeTimelineFavorites(
        selectBackupLibrary(await settings.load(), {BackupCategory.learned}),
      ),
      isEmpty,
    );
  });

  testWidgets(
    'a damaged favorite store does not hide the saved session or allow a guessed mutation',
    (tester) async {
      final session = (await tester.runAsync(
        () => shelf.saveTimeline(timeline('Still accessible')),
      ))!;
      final plays = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: SavedSessionsPage(
            load: () async => [session],
            favoriteIds: () async => throw const FormatException('damaged'),
            setFavorite: (_, _) async =>
                fail('Do not modify damaged preferences'),
            play: (id) async => plays.add(id),
            canEdit: (_) async => false,
            canDelete: (_) async => false,
            edit: (_) async {},
            delete: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not change the favorite.'), findsOneWidget);
      expect(find.byTooltip('Add to favorites'), findsNothing);
      await tester.tap(find.text('Still accessible'));
      await tester.pumpAndSettle();
      expect(plays, [session.id]);
    },
  );

  testWidgets(
    'Saved Sessions toggle and unified collection open review, never play implicitly',
    (tester) async {
      final session = await tester.runAsync(
        () => shelf.saveTimeline(timeline('My journey')),
      );
      final rows = await tester.runAsync(shelf.list);
      final id = session!.id;
      final selected = <String>{};
      final calls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: SavedSessionsPage(
            load: () async => rows!,
            favoriteIds: () async => selected,
            setFavorite: (value, favorite) async {
              if (favorite)
                selected.add(value);
              else
                selected.remove(value);
            },
            play: (value) async => calls.add('play:$value'),
            canEdit: (_) async => false,
            canDelete: (_) async => false,
            edit: (_) async {},
            delete: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Add to favorites'), findsOneWidget);
      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pumpAndSettle();
      expect(selected, {id});
      expect(find.byTooltip('Remove from favorites'), findsOneWidget);
      expect(calls, isEmpty);
      final record = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      ).first;
      var official = <OfficialFavorite>[
        (
          subject: record.isPreparation ? 'preparation:ocf' : record.functionId,
          offer: record,
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => PlayFavoritesPage(
              load: () async => (
                official: official,
                quickPlay: <({QuickPlayFavorite favorite, bool available})>[],
                timelines: selected.contains(id)
                    ? <MorningSession>[session]
                    : <MorningSession>[],
              ),
              openOfficial: (subject) async => calls.add('official:$subject'),
              openTimeline: (_) async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => FavoriteTimelineReviewPage(
                      load: () async => session,
                      play: () async => calls.add('play:$id'),
                    ),
                  ),
                );
              },
              openQuickPlay: (_) async {},
              removeQuickPlay: (_) async {},
              removeOfficial: (_) async {
                official = [];
              },
              removeTimeline: (value) async {
                selected.remove(value);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Favorites'), findsOneWidget);
      expect(find.text(record.title), findsOneWidget);
      await tester.tap(find.text(record.title));
      await tester.pumpAndSettle();
      expect(calls.single, startsWith('official:'));
      await tester.tap(find.text('My journey'));
      await tester.pumpAndSettle();
      expect(find.text('Synthetic silent block'), findsOneWidget);
      expect(calls, hasLength(1));
      await tester.tap(find.widgetWithText(FilledButton, 'Play'));
      await tester.pumpAndSettle();
      expect(calls.last, 'play:$id');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('favorite-timeline-$id')),
          matching: find.byTooltip('Remove from favorites'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('My journey'), findsNothing);
      expect(find.text(record.title), findsOneWidget);
    },
  );
}
