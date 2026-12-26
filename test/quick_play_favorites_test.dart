// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/play_favorites_page.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/quick_play_favorites.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

final source = LocalAudio(
  'a' * 64,
  'flac',
  'Synthetic 1',
  MediaRole.signalBed,
  120,
);
final background = LocalAudio(
  'b' * 64,
  'wav',
  'Synthetic 2',
  MediaRole.ambience,
  60,
);
QuickPlayFavorite fixture(String name) => QuickPlayFavorite(
  name: name,
  sourceKey: source.key,
  focusSource: false,
  loop: true,
  background: QuickBackground.customFile.name,
  primaryGain: .35,
  backgroundGain: .8,
  loopBackground: false,
  backgroundKey: background.key,
  wallMinute: 45,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('strict versionless native extension and exact key dependencies', () {
    final saved = fixture('Midnight');
    expect(QuickPlayFavorite.fromJson(saved.toJson()).id, saved.id);
    expect(saved.mediaKeys, {source.key, background.key});
    for (final value in [
      {...saved.toJson(), 'sourceKey': '/private/file.wav'},
      {...saved.toJson(), 'backgroundGain': 1.1},
      {...saved.toJson(), 'wallMinute': 1440},
      {...saved.toJson(), 'backgroundKey': null},
      {...saved.toJson(), 'durationSeconds': 900},
      {...saved.toJson(), 'background': 'notKnown'},
      {...saved.toJson(), 'path': '/private/file.wav'},
    ]) {
      expect(() => QuickPlayFavorite.fromJson(value), throwsFormatException);
    }
    expect(
      () => nativeQuickPlayFavorites({
        'nativeQuickPlayFavorites': [saved.toJson(), saved.toJson()],
      }),
      throwsFormatException,
    );
    expect(nativeQuickPlayFavorites({}), isEmpty);
    for (final type in QuickBackground.values) {
      final next = {
        ...saved.toJson(),
        'background': type.name,
        'backgroundKey': type == QuickBackground.customFile
            ? background.key
            : null,
      };
      expect(QuickPlayFavorite.fromJson(next).background, type.name);
    }
  });

  test('save, cold reopen, duplicates, additive restore, category isolation and removal', () async {
    final scratch = await Directory.systemTemp.createTemp(
      'ocf-quick-favorite-store-',
    );
    addTearDown(() => scratch.delete(recursive: true));
    final root = await Directory('${scratch.path}/root').create();
    final target = await Directory('${scratch.path}/target').create();
    final store = WebBackupStore(root);
    final other = WebBackupStore(target);
    final favorite = fixture('Evening');
    await store.setBrowseFlag('OCF-FND-002', 'favorite', true);
    await store.saveQuickPlayFavorite(favorite);
    await store.saveQuickPlayFavorite(favorite);
    final reopened = WebBackupStore(root);
    expect((await reopened.quickPlayFavorites()).single.id, favorite.id);
    final state = await reopened.load();
    expect(state['flags'], [
      {'subject': 'OCF-FND-002', 'kind': 'favorite'},
    ]);
    final selected = selectBackupLibrary(state, {BackupCategory.sessions});
    expect(nativeQuickPlayFavorites(selected).single.id, favorite.id);
    expect(selected['flags'], isEmpty);
    expect(
      nativeQuickPlayFavorites(
        selectBackupLibrary(state, {BackupCategory.learned}),
      ),
      isEmpty,
    );
    expect(
      () => WebBackup.parse(
        jsonEncode({
          'schema': 2,
          'records': <Object?>[],
          'flags': <Object?>[],
          'nativeQuickPlayFavorites': [favorite.toJson()],
        }),
      ),
      throwsFormatException,
    );
    final existing = fixture('Existing');
    await other.saveQuickPlayFavorite(existing);
    await other.applyNativeRestore(await other.reviewNativeRestore(selected));
    await other.applyNativeRestore(await other.reviewNativeRestore(selected));
    expect(
      (await other.quickPlayFavorites()).map((row) => row.id),
      unorderedEquals([favorite.id, existing.id]),
    );
    await reopened.removeQuickPlayFavorite(favorite.id);
    expect(await reopened.quickPlayFavorites(), isEmpty);
    expect((await reopened.load())['flags'], state['flags']);
  });

  test('selected archive retains unavailable Quick Play references and reports both missing audio keys', () async {
    final scratch = await Directory.systemTemp.createTemp(
      'ocf-quick-favorite-archive-',
    );
    addTearDown(() => scratch.delete(recursive: true));
    final sourceRoot = await Directory('${scratch.path}/source').create();
    final target = await Directory('${scratch.path}/target').create();
    final work = await Directory('${scratch.path}/work').create();
    final favorite = fixture('Unavailable setup');
    await WebBackupStore(sourceRoot).saveQuickPlayFavorite(favorite);
    final backup = await prepareNativeBackup(
      source: sourceRoot,
      workParent: work,
      categories: {BackupCategory.sessions},
      inspectAudio: (_) async => fail('No media'),
    );
    addTearDown(backup.dispose);
    final restore = await prepareSelectedNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
      categories: {BackupCategory.sessions},
      inspectAudio: (_) async => fail('No media'),
    );
    addTearDown(restore.dispose);
    expect(restore.unresolvedMedia, 2);
    await restore.apply();
    expect(
      (await WebBackupStore(target).quickPlayFavorites()).single.id,
      favorite.id,
    );
  });

  for (final locale in [
    const Locale('en'),
    const Locale('es'),
    const Locale('pt', 'BR'),
    const Locale('fr'),
  ]) {
    testWidgets(
      'reopened Quick Play config is reviewable and saves without playback ($locale)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = lookupAppLocalizations(locale);
        final initial = QuickPlayRequest(
          source: source,
          loop: true,
          background: QuickBackground.customFile,
          backgroundGain: .8,
          primaryGain: .35,
          durationSeconds: 7200,
          endAt: null,
          backgroundFile: background,
          loopBackground: false,
        );
        final saves = <({String name, QuickPlayRequest request})>[];
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: QuickPlayPage(
              media: [source, background],
              focusPicker: (_) => const SizedBox(),
              initialSelection: initial,
              saveFavorite: (name, request) async =>
                  saves.add((name: name, request: request)),
            ),
          ),
        );
        final primary = find.byKey(const ValueKey('quick-primary-level'));
        await tester.scrollUntilVisible(
          primary,
          160,
          scrollable: find
              .descendant(
                of: find.byType(QuickPlayPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(primary);
        expect(tester.widget<LevelSlider>(primary).value, .35);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('quick-background-level')),
          160,
          scrollable: find
              .descendant(
                of: find.byType(QuickPlayPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(
          tester
              .widget<LevelSlider>(
                find.byKey(const ValueKey('quick-background-level')),
              )
              .value,
          .8,
        );
        final save = find.byKey(const ValueKey('quick-save-favorite'));
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text(copy.quickFavoriteName), findsOneWidget);
        await tester.enterText(
          find.byType(TextFormField).last,
          'Evening setup',
        );
        await tester.tap(
          find.widgetWithText(FilledButton, copy.quickSaveFavorite),
        );
        await tester.pumpAndSettle();
        expect(saves.single.name, 'Evening setup');
        final saved = saves.single.request;
        expect(saved.source.key, source.key);
        expect(saved.backgroundFile?.key, background.key);
        expect(saved.durationSeconds, 7200);
        expect(saved.primaryGain, .35);
        expect(saved.backgroundGain, .8);
        expect(saved.loopBackground, isFalse);
        expect(saved.externalFile, isNull);
        expect(find.byType(QuickPlayPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('live saving refreshes an already-open Favorites list', (
    tester,
  ) async {
    final initial = fixture('Initial');
    final live = fixture('Live adjusted');
    final changes = ValueNotifier<int>(0);
    addTearDown(changes.dispose);
    var rows = [(favorite: initial, available: true)];
    await tester.pumpWidget(
      MaterialApp(
        home: PlayFavoritesPage(
          load: () async => (
            official: <OfficialFavorite>[],
            timelines: <MorningSession>[],
            quickPlay: rows,
          ),
          changes: changes,
          openOfficial: (_) async {},
          openTimeline: (_) async {},
          removeOfficial: (_) async {},
          removeTimeline: (_) async {},
          openQuickPlay: (_) async {},
          removeQuickPlay: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('favorite-quick-${initial.id}')),
      findsOneWidget,
    );
    rows = [...rows, (favorite: live, available: true)];
    changes.value++;
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('favorite-quick-${live.id}')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'explicit save displays progress and blocks conflicting edits during the copy',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pending = Completer<void>();
      final original = QuickPlayRequest(
        source: source,
        loop: true,
        background: QuickBackground.none,
        backgroundGain: .25,
        durationSeconds: 3600,
        endAt: null,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: QuickPlayPage(
            media: [source],
            focusPicker: (_) => const SizedBox(),
            initialSelection: original,
            saveFavorite: (_, _) => pending.future,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('quick-save-favorite')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save to Favorites'));
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Saving favorite…'), findsOneWidget);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Saving favorite…'), findsNothing);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'missing favorite is visible and removable but never opens or plays',
    (tester) async {
      final favorite = fixture('Missing source');
      var list = [(favorite: favorite, available: false)];
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: PlayFavoritesPage(
            load: () async => (
              official: <OfficialFavorite>[],
              timelines: <MorningSession>[],
              quickPlay: list,
            ),
            openOfficial: (_) async {},
            openTimeline: (_) async {},
            removeOfficial: (_) async {},
            removeTimeline: (_) async {},
            openQuickPlay: (_) async {
              opened++;
            },
            removeQuickPlay: (_) async {
              list = [];
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('favorite-quick-${favorite.id}'));
      expect(row, findsOneWidget);
      expect(tester.widget<ListTile>(row).onTap, isNull);
      await tester.tap(find.byTooltip('Remove from favorites'));
      await tester.pumpAndSettle();
      expect(opened, 0);
      expect(row, findsNothing);
    },
  );
}
