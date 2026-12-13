// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/native_backup_preparation.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

Future<void> _finish(WidgetTester tester) async {
  for (var i = 0; i < 300; i++) {
    await tester.pump(const Duration(milliseconds: 15));
    if (tester.widget<PopScope>(find.byType(PopScope).first).canPop) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  fail('Backup operation did not finish');
}

Future<void> _press(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  expect(find.text(text).hitTestable(), findsOneWidget);
  await tester.tap(find.text(text));
  await _finish(tester);
}

Future<void> _show(WidgetTester tester, NativeBackupPage page) async {
  await tester.binding.setSurfaceSize(const Size(320, 620));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: page,
    ),
  );
}

void main() {
  testWidgets(
    'backup reuses existing heading and cancel labels without changing the English flow',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-backup-labels-');
      addTearDown(() => root.deleteSync(recursive: true));
      for (final (locale, title, cancel) in const [
        (Locale('en'), 'App backup and restore', 'Cancel'),
        (
          Locale('es'),
          'Copia de seguridad y restauración de la aplicación',
          'Cancelar',
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('es')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: NativeBackupPage(
              root: root,
              onRestored: () async => fail('Cancel never restores'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, title), findsOneWidget);
        await tester.tap(find.text('Choose what to back up'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, cancel));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(root.listSync(), isEmpty);
      }
    },
  );

  testWidgets(
    'choose backup categories and review before saving at 200% text',
    (tester) async {
      final root = Directory.systemTemp.createTempSync(
        'ocf-selective-export-ui-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final themeFile = File('${root.path}/appearance-v1.txt')
        ..writeAsStringSync('light\n');
      final store = WebBackupStore(root);
      await tester.runAsync(
        () => store.saveCustomAffirmation(
          text: 'Shared words',
          category: 'letting-go',
        ),
      );
      var saved = 0;
      var entries = <String>[];
      await _show(
        tester,
        NativeBackupPage(
          root: root,
          save: (backup) async {
            saved++;
            final read = await NativeBackupArchive.read(
              archive: backup.file,
              workParent: root,
            );
            entries = read.inventory.entries.keys.toList();
            await read.stage.delete(recursive: true);
            return 'small.ocfbackup';
          },
          onRestored: () async => fail('Export must not change the library'),
        ),
      );
      await _press(tester, 'Choose what to back up');
      await tester.pumpAndSettle();
      final choose = find.widgetWithText(
        FilledButton,
        'Prepare selected backup',
      );
      expect(tester.widget<FilledButton>(choose).onPressed, isNull);
      final label = find.text('Affirmations and favorites');
      final scroll = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(label, 75, scrollable: scroll.first);
      await tester.tap(label);
      await tester.pumpAndSettle();
      await tester.tap(choose);
      await _finish(tester);
      await tester.pumpAndSettle();
      expect(saved, 0);
      final summary = find.text(
        'Included categories: Affirmations and favorites.',
      );
      await tester.scrollUntilVisible(
        summary,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(summary, findsOneWidget);
      await _press(tester, 'Save backup as…');
      expect(saved, 1);
      expect(entries, ['website-library.json']);
      expect(themeFile.readAsStringSync(), 'light\n');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'choose affirmations, review without changes, then apply only them at 200% text',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-selective-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = Directory('${root.path}/source')..createSync();
      final target = Directory('${root.path}/target')..createSync();
      final sourceStore = WebBackupStore(source);
      final targetStore = WebBackupStore(target);
      final targetTheme = File('${target.path}/appearance-v1.txt')
        ..writeAsStringSync('light\n');
      File('${source.path}/appearance-v1.txt').writeAsStringSync('dark\n');
      late String transferred;
      late String existing;
      final backup = (await tester.runAsync(() async {
        transferred = await sourceStore.saveCustomAffirmation(
          text: 'Shared words',
          category: 'letting-go',
        );
        existing = await targetStore.saveCustomAffirmation(
          text: 'Keep my words',
          category: 'letting-go',
        );
        await sourceStore.setMorningPin('a' * 64, true);
        await targetStore.setMorningPin('b' * 64, true);
        await sourceStore.completePersonalFunction('OCF-BOD-001');
        await targetStore.completePersonalFunction('OCF-BOD-002');
        return prepareNativeBackup(source: source, workParent: root);
      }))!;
      final before = await tester.runAsync(targetStore.load);
      var picks = 0;
      var applies = 0;
      await _show(
        tester,
        NativeBackupPage(
          root: target,
          pick: () async {
            picks++;
            return (
              file: backup.file,
              name: 'chosen.ocfbackup',
              disposable: false,
            );
          },
          onRestored: () async {
            applies++;
          },
        ),
      );
      await _press(tester, 'Choose what to restore');
      await tester.pumpAndSettle();
      final choose = find.widgetWithText(FilledButton, 'Choose backup file');
      expect(tester.widget<FilledButton>(choose).onPressed, isNull);
      expect(picks, 0);
      final affirmations = find.text('Affirmations and favorites');
      final modalScroll = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        affirmations,
        75,
        scrollable: modalScroll.first,
      );
      await tester.tap(affirmations);
      await tester.pumpAndSettle();
      await tester.tap(choose);
      await _finish(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(picks, 1);
      expect(applies, 0);
      expect(await tester.runAsync(targetStore.load), before);
      final review = find.text('Review: chosen.ocfbackup');
      await tester.scrollUntilVisible(
        review,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(review, findsOneWidget);
      await _press(tester, 'Restore reviewed data');
      expect(applies, 1);
      final summary = find.text('Restore finished. Added 1 library record.');
      await tester.scrollUntilVisible(
        summary,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(summary, findsOneWidget);
      final after = (await tester.runAsync(targetStore.load))!;
      expect(
        (after['custom'] as List).map((row) => row['id']),
        unorderedEquals([existing, transferred]),
      );
      expect(nativeMorningPins(after), ['b' * 64]);
      expect(nativePersonalLearnedIds(after), {'OCF-BOD-002'});
      expect(targetTheme.readAsStringSync(), 'light\n');
      expect(backup.file.existsSync(), isTrue);
    },
  );

  testWidgets('leaving and reopening backup retains the same pending review', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('ocf-shared-review-ui-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = Directory('${root.path}/source')..createSync();
    final target = Directory('${root.path}/target')..createSync();
    final work = Directory('${root.path}/work')..createSync();
    File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
    final backup = (await tester.runAsync(
      () => prepareNativeBackup(source: source, workParent: root),
    ))!;
    final job = NativeBackupPreparation(target: target);
    addTearDown(job.close);
    late Completer<Directory> workReady;
    late Future<void> operation;
    final page = NativeBackupPage(
      root: target,
      preparation: job,
      onRestored: () async => fail('Review must not apply automatically'),
    );
    await tester.runAsync(() async {
      workReady = Completer<Directory>();
      operation = job.prepare(
        archive: backup.file,
        name: 'same-backup.ocfbackup',
        workParent: () => workReady.future,
      );
    });
    await _show(tester, page);
    expect(tester.widget<PopScope>(find.byType(PopScope).first).canPop, isTrue);
    final checking = find.text('Checking backup and reviewing changes');
    await tester.scrollUntilVisible(checking, 120);
    expect(checking, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(job.running, isTrue);

    await tester.runAsync(() async {
      workReady.complete(work);
      await operation;
    });
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
    final reviewing = find.text('Review: same-backup.ocfbackup');
    await tester.scrollUntilVisible(reviewing, 120);
    expect(reviewing, findsOneWidget);
    expect(File('${target.path}/appearance-v1.txt').existsSync(), isFalse);
    await _press(tester, 'Discard backup review');
    expect(job.review, isNull);
    expect(work.listSync(), isEmpty);
    expect(backup.file.existsSync(), isTrue);
  });

  testWidgets('cold backup screen resumes review without saving changes', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('ocf-cold-review-ui-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = Directory('${root.path}/source')..createSync();
    final target = Directory('${root.path}/target')..createSync();
    final work = Directory('${target.path}/native-backup/work')
      ..createSync(recursive: true);
    final original = File('${source.path}/appearance-v1.txt')
      ..writeAsStringSync('light');
    final installed = File('${target.path}/appearance-v1.txt');
    final marker = File('${work.path}/restore-review-ready-v1.json');
    await tester.runAsync(() async {
      final backup = await prepareNativeBackup(
        source: source,
        workParent: root,
      );
      final first = NativeBackupPreparation(target: target, retainReady: true);
      await first.prepare(
        archive: backup.file,
        name: 'private-filename.ocfbackup',
        workParent: () async => work,
      );
      await first.close();
      await backup.dispose();
    });
    expect(marker.existsSync(), isTrue);
    expect(marker.readAsStringSync(), isNot(contains('private-filename')));
    expect(installed.existsSync(), isFalse);

    final reopened = NativeBackupPreparation(target: target, retainReady: true);
    addTearDown(reopened.close);
    var applied = 0;
    await _show(
      tester,
      NativeBackupPage(
        root: target,
        preparation: reopened,
        onRestored: () async {
          applied++;
        },
      ),
    );
    for (var i = 0; reopened.review == null && i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 15));
    }
    expect(reopened.review, isNotNull);
    expect(installed.existsSync(), isFalse);
    expect(applied, 0);
    await tester.scrollUntilVisible(find.text('Review: Saved backup'), 120);
    expect(find.text('Review: Saved backup'), findsOneWidget);
    await _press(tester, 'Restore reviewed data');
    expect(applied, 1);
    expect(installed.readAsStringSync(), 'light');
    expect(marker.existsSync(), isFalse);
    expect(original.readAsStringSync(), 'light');
  });

  testWidgets('recovery advice stays readable at 200% and offers no reset', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const BackupRecoveryBlockedPage(),
      ),
    );
    expect(find.text('Interrupted backup restore'), findsOneWidget);
    final guidance = find.textContaining('Do not uninstall OCF');
    await tester.scrollUntilVisible(guidance, 100);
    expect(guidance, findsOneWidget);
    expect(find.text('Restore reviewed data'), findsNothing);
    expect(find.text('Clear app data'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'prepare, cancel Save As, retry and verify success at 200% text',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-native-export-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final original = File('${root.path}/appearance-v1.txt')
        ..writeAsStringSync('light\n');
      var saves = 0;
      File? prepared;
      await _show(
        tester,
        NativeBackupPage(
          root: root,
          onRestored: () async => fail('Export may not restore'),
          save: (backup) async {
            expect(backup.file.lengthSync(), backup.bytes);
            prepared = backup.file;
            return ++saves == 1 ? null : 'OCF-backup (1).ocfbackup';
          },
        ),
      );
      await _press(tester, 'Prepare an app backup');
      await _press(tester, 'Save backup as…');
      expect(prepared?.existsSync(), isTrue);
      expect(find.textContaining('Save cancelled'), findsOneWidget);
      await _press(tester, 'Save backup as…');
      expect(saves, 2);
      expect(prepared?.existsSync(), isFalse);
      expect(find.textContaining('Saved and verified'), findsOneWidget);
      expect(original.readAsStringSync(), 'light\n');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'restore is explicit, preserves conflicts and never deletes input',
    (tester) async {
      final source = Directory.systemTemp.createTempSync(
        'ocf-native-source-ui-',
      );
      final target = Directory.systemTemp.createTempSync(
        'ocf-native-target-ui-',
      );
      addTearDown(() => source.deleteSync(recursive: true));
      addTearDown(() => target.deleteSync(recursive: true));
      File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
      File('${source.path}/welcome-v1-dismissed').writeAsStringSync('1\n');
      final existing = File('${target.path}/appearance-v1.txt')
        ..writeAsStringSync('dark\n');
      final backup = (await tester.runAsync(
        () => prepareNativeBackup(source: source, workParent: source),
      ))!;
      var select = false;
      var playing = true;
      var refresh = 0;
      await _show(
        tester,
        NativeBackupPage(
          root: target,
          playbackBusy: () => playing,
          onRestored: () async => refresh++,
          pick: () async => select
              ? (file: backup.file, name: 'test.ocfbackup', disposable: false)
              : null,
        ),
      );
      await _press(tester, 'Open an app backup');
      expect(find.text('Open cancelled.'), findsOneWidget);
      select = true;
      await _press(tester, 'Open an app backup');
      final added = File('${target.path}/welcome-v1-dismissed');
      expect(added.existsSync(), isFalse);
      expect(refresh, 0);
      await _press(tester, 'Restore reviewed data');
      await tester.scrollUntilVisible(
        find.textContaining('Stop playback'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Stop playback'), findsOneWidget);
      expect(refresh, 0);
      playing = false;
      await _press(tester, 'Restore reviewed data');
      expect(refresh, 1);
      expect(find.textContaining('Restore finished'), findsOneWidget);
      expect(existing.readAsStringSync(), 'dark\n');
      expect(added.readAsStringSync(), '1\n');
      expect(backup.file.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
