// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  test('edits imported routine and favorites atomically and rejects a stale routine', () async {
    final dir = await Directory.systemTemp.createTemp('ocf-edit-import-');
    addTearDown(() => dir.delete(recursive: true));
    final store = WebBackupStore(dir);
    final backup = WebBackup.parse(
      await File('test/fixtures/web-migration/site-backup-browser-v1.json')
          .readAsString(),
    );
    await store.apply(await store.preview(backup));
    final original = await store.load();
    final before = (original['routine'] as List).cast<JsonObject>();
    expect(before, isNotEmpty);
    final next = <JsonObject>[
      {'id': newPracticeUuid(), 'kind': 'custom', 'text': 'Synthetic new cue'},
      ...before,
    ];
    await store.saveRoutine(before, next);
    expect((await store.load())['routine'], next);
    await expectLater(store.saveRoutine(before, []), throwsFormatException);
    final person = (original['custom'] as List).cast<JsonObject>().first;
    final id = person['id'] as String;
    await store.setAffirmationFavorite(id, false);
    await store.saveCustomAffirmation(
      id: id,
      text: 'Edited imported personal line',
      category: person['category'] as String,
    );
    final restored = await store.load();
    expect(restored['routine'], next);
    expect(restored['records'], original['records']);
    expect(restored['smart'], original['smart']);
    expect(restored['favorites'], isNot(contains(id)));
    expect(
      (restored['custom'] as List).cast<JsonObject>().firstWhere(
        (row) => row['id'] == id,
      )['text'],
      'Edited imported personal line',
    );
    expect(() => WebBackup.fromNativeLibrary(restored), returnsNormally);
  });

  test('morning selection stays ordered through native restore and keeps favorites', () async {
    final dir = await Directory.systemTemp.createTemp('ocf-morning-order-');
    addTearDown(() => dir.delete(recursive: true));
    final from = WebBackupStore(await Directory('${dir.path}/from').create());
    final to = WebBackupStore(await Directory('${dir.path}/to').create());
    final backup = WebBackup.parse(
      await File('test/fixtures/web-migration/site-backup-browser-v1.json')
          .readAsString(),
    );
    await from.apply(await from.preview(backup));
    final initial = await from.load();
    final cues = (initial['routine'] as List).cast<JsonObject>();
    final id = (initial['favorites'] as List).single as String;
    expect(nativeMorningAffirmations(initial), isNull);
    const publicId = 'public:practice-line';
    await from.saveRoutine(cues, cues, affirmationDraft: [publicId, id]);
    expect((await from.load())['favorites'], [id]);
    await expectLater(
      from.saveRoutine(cues, cues, affirmationDraft: ['public:stale']),
      throwsFormatException,
    );
    // The receiver has a different personal affirmation with the same ID.
    await to.apply(await to.preview(backup));
    await to.saveCustomAffirmation(
      id: id,
      text: 'Local wording',
      category: 'calm',
    );
    await to.applyNativeRestore(
      await to.reviewNativeRestore(await from.load()),
    );
    final restored = await to.load();
    final selected = nativeMorningAffirmations(restored)!;
    expect(selected.first, publicId);
    expect(selected[1], isNot(id));
    expect(
      (restored['custom'] as List).cast<JsonObject>().firstWhere(
        (row) => row['id'] == selected[1],
      )['text'],
      (initial['custom'] as List).cast<JsonObject>().single['text'],
    );
    expect(selected.last, id);
    await from.saveRoutine(
      cues,
      cues,
      affirmationBaseline: [publicId, id],
      affirmationDraft: [],
    );
    final empty = WebBackupStore(await Directory('${dir.path}/empty').create());
    await empty.applyNativeRestore(
      await empty.reviewNativeRestore(await from.load()),
    );
    expect(nativeMorningAffirmations(await empty.load()), isEmpty);
    expect((await empty.load())['favorites'], [id]);
    await to.removeCustomAffirmation(selected[1]);
    expect(nativeMorningAffirmations(await to.load()), [publicId, id]);
  });

  testWidgets('choose, reorder and remove morning affirmations before saving', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var saved = <String>['public:first'];
    var saves = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeReader(
          destination: PracticeReaderDestination.morning,
          loadLibrary: () async => {
            'favorites': ['public:first'],
            'nativeMorningAffirmations': saved,
          },
          loadCatalog: () async => (
            categories: {'calm': 'Calm'},
            lines: [
              {'id': 'public:first', 'text': 'First line'},
              {'id': 'public:second', 'text': 'Second line'},
              {'id': 'public:third', 'text': 'Third line'},
            ],
          ),
          importBackup: () async {},
          saveRoutine: (_, _) async => fail('Must use the atomic save'),
          saveRoutineWithAffirmations:
              (_, _, {affirmationBaseline, affirmationDraft}) async {
                expect(affirmationBaseline, saved);
                saved = [...affirmationDraft!];
                saves++;
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit morning routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add affirmations'));
    await tester.pumpAndSettle();
    expect(find.text('First line'), findsNothing);
    await tester.tap(find.text('Second line'));
    await tester.tap(find.text('Third line'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add selected (2)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Move up: Third line'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Move up: Third line'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Options for First line'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for First line'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from routine'));
    await tester.pumpAndSettle();
    expect(saves, 0);
    await tester.tap(find.text('Save routine'));
    await tester.pumpAndSettle();
    expect(saved, ['public:third', 'public:second']);
    expect(find.text('First line'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Third line')).dy,
      lessThan(tester.getTopLeft(find.text('Second line')).dy),
    );
  });

  testWidgets(
    'My Morning reads favorite affirmations from a browser backup offline',
    (tester) async {
      final imported = await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp(
          'ocf-morning-import-',
        );
        try {
          final store = WebBackupStore(dir);
          final backup = WebBackup.parse(
            await File(
              'test/fixtures/web-migration/site-backup-browser-v1.json',
            ).readAsString(),
          );
          await store.apply(await store.preview(backup));
          return await store.load();
        } finally {
          await dir.delete(recursive: true);
        }
      });
      expect(imported, isNotNull);
      final saved = imported!['custom'] as List;
      expect(saved, hasLength(1));
      final personal = saved.single as JsonObject;
      expect(imported['favorites'], contains(personal['id']));
      var allowPersonal = true;
      var hasImported = false;
      await tester.binding.setSurfaceSize(const Size(360, 1050));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeReader(
            destination: PracticeReaderDestination.morning,
            loadLibrary: () async => {
              if (hasImported) ...{
                'custom': [
                  ...saved,
                  {
                    'id': 'custom:not-favorited',
                    'text': 'Private but not in my morning',
                    'category': 'calm',
                  },
                ],
                'favorites': [
                  if (allowPersonal) personal['id'],
                  'public:favorite',
                ],
              },
            },
            loadCatalog: () async => (
              categories: {'calm': 'Calm'},
              lines: [
                {'id': 'public:favorite', 'text': 'Public favorite'},
                {'id': 'public:other', 'text': 'Not selected'},
              ],
            ),
            importBackup: () async => hasImported = true,
            openAffirmationLibrary: () async => allowPersonal = false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(personal['text'] as String), findsNothing);
      await tester.tap(find.text('Import website backup'));
      await tester.pumpAndSettle();
      expect(find.text('Morning affirmations'), findsOneWidget);
      expect(find.text('Public favorite'), findsOneWidget);
      expect(find.text(personal['text'] as String), findsOneWidget);
      expect(find.text('Private but not in my morning'), findsNothing);
      expect(find.text('Not selected'), findsNothing);
      await tester.tap(find.text('Open Affirmations'));
      await tester.pumpAndSettle();
      expect(find.text(personal['text'] as String), findsNothing);
      expect(find.text('Public favorite'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'morning editor moves and removes imported cues only when saved',
    (tester) async {
      final initial = <JsonObject>[
        {'id': 'a', 'kind': 'hplus', 'text': 'First historical cue'},
        {'id': 'b', 'kind': 'custom', 'text': 'Second personal cue'},
        {'id': 'c', 'kind': 'custom', 'text': 'Spare personal cue'},
      ];
      var rows = initial;
      await tester.binding.setSurfaceSize(const Size(375, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeReader(
            destination: PracticeReaderDestination.morning,
            loadCatalog: () async =>
                (categories: <String, String>{}, lines: <JsonObject>[]),
            loadLibrary: () async => {'routine': rows},
            importBackup: () async {},
            saveRoutine: (baseline, draft) async {
              expect(baseline, initial);
              rows = draft.toList();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit morning routine'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Move up: Second personal cue'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Options for Spare personal cue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from routine'));
      await tester.pumpAndSettle();
      expect(rows, initial);
      await tester.tap(find.text('Save routine'));
      await tester.pumpAndSettle();
      expect(rows.map((row) => row['id']).toList(), ['b', 'a']);
      expect(
        tester.getTopLeft(find.text('Second personal cue')).dy,
        lessThan(tester.getTopLeft(find.text('First historical cue')).dy),
      );
      expect(find.text('Spare personal cue'), findsNothing);
    },
  );

  testWidgets(
    'a saved public affirmation can be copied rather than overwritten',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 930));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeReader(
            destination: PracticeReaderDestination.affirmations,
            loadLibrary: () async => {
              'favorites': ['public:line'],
            },
            loadCatalog: () async => (
              categories: {'calm': 'Calm'},
              lines: [
                {
                  'id': 'public:line',
                  'category': 'calm',
                  'text': 'Exact published wording',
                },
              ],
            ),
            importBackup: () async {},
            saveAffirmation: ({id, required text, required category}) async {
              expect(id, isNull);
              expect(text, 'Exact published wording');
              expect(category, 'calm');
              return 'custom:copy';
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Affirmation options'));
      await tester.pumpAndSettle();
      expect(find.text('Edit affirmation'), findsNothing);
      await tester.tap(find.text('Make a personal copy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save affirmation'));
      await tester.pumpAndSettle();
      expect(find.text('Affirmation added.'), findsOneWidget);
    },
  );
}
