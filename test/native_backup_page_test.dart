// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:ocf_preview/native_backup_apple_io.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/native_backup_preparation.dart';
import 'package:ocf_preview/native_backup_selection.dart';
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
  testWidgets('actual Apple backup screen streams, keeps low-space review, verifies apply and rejects corrupt input', (tester) async {
    final root=Directory.systemTemp.createTempSync('ocf-apple-backup-page-');
    addTearDown(()=>root.deleteSync(recursive:true));
    final source=Directory('${root.path}/source')..createSync();
    final target=Directory('${root.path}/target')..createSync();
    final work=Directory('${root.path}/work')..createSync();
    File('${source.path}/appearance-v1.txt').writeAsStringSync('dark\n');
    final backup=(await tester.runAsync(()=>prepareNativeBackup(source:source,workParent:work)))!;
    final original=backup.file.readAsBytesSync();
    var selected=original;
    var offset=0,closes=0,applied=0;
    var free=0;
    const channel=MethodChannel('org.ocfproject.ocf.preview/files');
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel,(call) async {
      switch(call.method){
        case 'pickNativeBackupStream':
          offset=0;
          return {'id':'12345678-1234-1234-1234-123456789abc','name':'chosen.ocfbackup','maxStagedBytes':64*1024*1024};
        case 'readNativeBackupStream':
          final maximum=(call.arguments as Map)['maximum'] as int;
          expect(maximum,inInclusiveRange(1,65536));
          final end=min(offset+maximum,selected.length);
          final chunk=Uint8List.fromList(selected.sublist(offset,end));
          offset=end;return chunk;
        case 'closeNativeBackupStream':closes++;return null;
        case 'nativeBackupRestoreAvailableBytes':return free;
      }
      fail('Unexpected ${call.method}');
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    final job=NativeBackupPreparation(target: target);
    addTearDown(job.close);
    final copy=await AppLocalizations.delegate.load(const Locale('en'));
    await _show(tester,NativeBackupPage(root:target,preparation:job,
      appleDocuments:AppleNativeBackupDocuments(target),onRestored:()async{applied++;}));
    await _press(tester,copy.backupOpen);
    for (var i=0; i<300 && (closes<1 || job.running); ++i) {
      await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:10)));
      await tester.pump();
    }
    expect(closes,1);
    expect(job.review,isNotNull);
    expect(File('${target.path}/appearance-v1.txt').existsSync(),isFalse);
    final review=job.review;
    await _press(tester,copy.backupRestoreReviewed);
    expect(job.review,same(review));
    expect(applied,0);
    free=64*1024*1024;
    final confirm=find.text(copy.backupRestoreReviewed);
    if(confirm.evaluate().isEmpty) await tester.scrollUntilVisible(confirm,-100);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await _finish(tester);
    for(var i=0;i<300 && applied==0;++i) {
      await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:10)));
      await tester.pump();
    }
    expect(applied,1);
    expect(File('${target.path}/appearance-v1.txt').readAsStringSync(),'dark\n');
    expect(job.review,isNull);
    selected=Uint8List.fromList(original)..[0]^=1;
    final open=find.text(copy.backupOpen);
    if(open.evaluate().isEmpty) await tester.scrollUntilVisible(open,-100);
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await _finish(tester);
    for (var i=0; i<300 && (closes<2 || job.running); ++i) {
      await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:10)));
      await tester.pump();
    }
    expect(closes,2);
    expect(job.review,isNull);
    expect(job.failureKind,isNotNull);
    expect(applied,1);
    expect(File('${target.path}/appearance-v1.txt').readAsStringSync(),'dark\n');
    expect(backup.file.readAsBytesSync(),original);
    await tester.runAsync(backup.dispose);
  });

  testWidgets('actual Apple backup save never reports a cancelled or unverified provider copy as saved', (tester) async {
    final root=Directory.systemTemp.createTempSync('ocf-apple-save-page-');
    addTearDown(()=>root.deleteSync(recursive:true));
    final source=File('${root.path}/appearance-v1.txt')..writeAsStringSync('light\n');
    const channel=MethodChannel('org.ocfproject.ocf.preview/files');
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var mode=0,calls=0,saved=0;
    File? prepared;
    messenger.setMockMethodCallHandler(channel,(call) async {
      if(call.method=='nativeBackupExportBudget') return 1024*1024;
      expect(call.method,'saveAppleNativeBackup');
      calls++;
      final args=call.arguments as Map;
      prepared=File(args['path'] as String);
      expect(prepared!.lengthSync(),args['bytes']);
      expect(args['sha256'],matches(RegExp(r'^[a-f0-9]{64}$')));
      if(mode==0)return null;
      return {'name':'OCF-exported.ocfbackup','bytes':args['bytes'],
        'sha256': mode==1 ? 'bad' : args['sha256']};
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    final copy=await AppLocalizations.delegate.load(const Locale('en'));
    await _show(tester,NativeBackupPage(root:root,appleDocuments:AppleNativeBackupDocuments(root),
      onRestored:()async=>fail('Export cannot restore'),onSaved:(_)=>saved++));
    Future<void> choose() async {
      final prepare=find.text(copy.backupPrepare);
      if(prepare.evaluate().isEmpty) await tester.scrollUntilVisible(prepare,calls==0?100:-100);
      await tester.ensureVisible(prepare);
      await tester.pumpAndSettle();
      await tester.tap(prepare);
      await tester.pumpAndSettle();
      await _press(tester,copy.backupChooseDestination);
    }
    await choose();
    expect(calls,1);expect(saved,0);
    expect(find.text(copy.backupSaveCancelled),findsOneWidget);
    expect(prepared!.existsSync(),isFalse);
    mode=1;
    await choose();
    expect(calls,2);expect(saved,0);
    expect(find.text(copy.backupSaveUnverified),findsOneWidget);
    expect(prepared!.existsSync(),isFalse);
    mode=2;
    await choose();
    expect(calls,3);expect(saved,1);
    expect(prepared!.existsSync(),isFalse);
    expect(source.readAsStringSync(),'light\n');
    final savedLabel=find.widgetWithText(SelectableText,copy.backupSaved('OCF-exported.ocfbackup'));
    if(savedLabel.evaluate().isEmpty) await tester.scrollUntilVisible(savedLabel,-100);
    expect(savedLabel,findsOneWidget);
  });

  testWidgets('low restore space retains reviewed data across EN, ES and PT-BR', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('ocf-restore-space-ui-');
    addTearDown(() => root.deleteSync(recursive: true));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(460, 960));
    for (final locale in const [
      Locale('en'), Locale('es'), Locale('pt', 'BR'),
    ]) {
      final source = Directory('${root.path}/source-${locale.languageCode}')..createSync();
      final target = Directory('${root.path}/target-${locale.languageCode}')..createSync();
      final work = Directory('${root.path}/work-${locale.languageCode}')..createSync();
      File('${source.path}/appearance-v1.txt').writeAsStringSync('dark\n');
      final backup = (await tester.runAsync(
        () => prepareNativeBackup(source: source, workParent: root),
      ))!;
      final job = NativeBackupPreparation(target: target);
      addTearDown(job.close);
      await tester.runAsync(() => job.prepare(
        archive: backup.file,
        name: 'reviewed.ocfbackup',
        workParent: () async => work,
      ));
      final review = job.review;
      expect(review, isNotNull);
      await tester.runAsync(backup.dispose);
      var free = 0;
      var checks = 0;
      var applied = 0;
      final messages = await AppLocalizations.delegate.load(locale);
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(locale),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: NativeBackupPage(
          root: target,
          preparation: job,
          availableRestoreBytes: () async {
            checks++;
            return free;
          },
          pick: () async => fail('Retry must not open the picker'),
          onRestored: () async { applied++; },
        ),
      ));
      await tester.pumpAndSettle();
      final confirm = find.text(messages.backupRestoreReviewed);
      await _press(tester, messages.backupRestoreReviewed);
      final failure = find.text(messages.backupRestoreSpaceRetry(11));
      await tester.scrollUntilVisible(failure, 100);
      expect(failure, findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(job.review, same(review));
      expect(File('${target.path}/appearance-v1.txt').existsSync(), isFalse);
      expect(checks, 1);
      expect(applied, 0);

      free = 32 * 1024 * 1024;
      if (confirm.evaluate().isEmpty) {
        await tester.scrollUntilVisible(confirm, -100);
      }
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await _finish(tester);
      expect(applied, 1);
      expect(checks, 2);
      expect(File('${target.path}/appearance-v1.txt').readAsStringSync(), 'dark\n');
      expect(job.review, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(job.close);
    }
  });

  testWidgets(
    'native Backup copy covers selection, picker cancellation and recovery in both draft locales',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-backup-draft-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final data = [
        (
          locale: const Locale('es'),
          size: const Size(320, 620),
          select: 'Elegir qué restaurar',
          category: 'Afirmaciones y favoritos',
          picker: 'Elegir el archivo de copia de seguridad',
          cancelled: 'Se canceló la apertura.',
          recovery: 'Restauración de copia de seguridad interrumpida',
        ),
        (
          locale: const Locale('pt', 'BR'),
          size: const Size(1150, 780),
          select: 'Escolher o que restaurar',
          category: 'Afirmações e favoritos',
          picker: 'Escolher o arquivo de backup',
          cancelled: 'A abertura foi cancelada.',
          recovery: 'Restauração de backup interrompida',
        ),
      ];
      var picks = 0;
      for (final row in data) {
        await tester.binding.setSurfaceSize(row.size);
        Widget host(Widget page) => MaterialApp(
          locale: row.locale,
          supportedLocales: const [
            Locale('en'),
            Locale('es'),
            Locale('pt', 'BR'),
          ],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: page,
        );
        await tester.pumpWidget(
          host(
            NativeBackupPage(
              key: ValueKey(row.locale),
              root: root,
              pick: () async {
                picks++;
                return null;
              },
              onRestored: () async => fail('Cancel must not restore'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(row.select), 100);
        await tester.ensureVisible(find.text(row.select));
        await tester.pumpAndSettle();
        expect(find.text(row.select).hitTestable(), findsOneWidget);
        await tester.tap(find.text(row.select));
        await tester.pumpAndSettle();
        final choice = find.text(row.category);
        await tester.scrollUntilVisible(
          choice,
          85,
          scrollable: find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        expect(choice.hitTestable(), findsOneWidget);
        await tester.tap(choice);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, row.picker));
        await _finish(tester);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(row.cancelled), 100);
        expect(find.text(row.cancelled), findsOneWidget);
        expect(root.listSync(), isEmpty);
        await tester.pumpWidget(host(const BackupRecoveryBlockedPage()));
        await tester.pumpAndSettle();
        expect(find.text(row.recovery), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(picks, 2);
    },
  );

  test(
    'backup projection keeps English interpolation, plural and punctuation',
    () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        en.backupReadyToSave(1, 2),
        'Ready to save: 1 sessions and 2 reusable voice takes.',
      );
      expect(
        en.backupSaved('My 2026 backup.ocfbackup'),
        'Saved and verified My 2026 backup.ocfbackup.',
      );
      expect(
        en.backupReviewLibraryCounts(1, 2, 3),
        'Library records: 1 new, 2 already present, 3 conflicting.',
      );
      for (final count in [1, 2, 12345]) {
        expect(
          en.backupRestoredFiles(count),
          "$count ${count == 1 ? 'file' : 'files'}",
        );
        expect(
          en.backupRestoredRecords(count),
          "$count library ${count == 1 ? 'record' : 'records'}",
        );
        expect(
          en.backupRestoredTakes(count),
          "$count reusable voice ${count == 1 ? 'take' : 'takes'}",
        );
      }
      expect(
        en.backupRestoredAdditions(
          '2 files, 1 reusable voice take, 3 library records',
        ),
        'Restore finished. Added 2 files, 1 reusable voice take, 3 library records.',
      );
    },
  );

  testWidgets(
    'backup opens choices in the current language and cancel makes no archive',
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
        final messages = await AppLocalizations.delegate.load(locale);
        await tester.tap(find.text(messages.backupPrepare));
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
    'choose backup categories, choose destination once, then save selected data automatically at 200% text',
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
          chooseDestination: (name) async {
            expect(
              name,
              matches(RegExp(r'^OCF-selected-backup-.*_.*\.ocfbackup$')),
            );
            expect(
              Directory('${root.path}/native-backup').existsSync(),
              isFalse,
            );
            return (
              close: () async {},
              write: (PreparedNativeBackup backup) async {
                saved++;
                final read = await NativeBackupArchive.read(
                  archive: backup.file,
                  workParent: root,
                );
                entries = read.inventory.entries.keys.toList();
                await read.stage.delete(recursive: true);
                return (name: 'small.ocfbackup', location: 'Local Documents');
              },
            );
          },
          onRestored: () async => fail('Export must not change the library'),
        ),
      );
      await _press(tester, 'Prepare an app backup');
      await tester.pumpAndSettle();
      final choose = find.widgetWithText(FilledButton, 'Choose save location');
      expect(tester.widget<FilledButton>(choose).onPressed, isNotNull);
      final all = find.text('All portable data');
      await tester.ensureVisible(all);
      await tester.tap(all);
      await tester.pumpAndSettle();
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
      expect(saved, 1);
      final summary = find.text(
        'Selected categories: Affirmations and favorites.',
      );
      await tester.scrollUntilVisible(
        summary,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(summary, findsOneWidget);
      expect(find.text('Save backup as…'), findsNothing);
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
    'picker cancellation does zero work, then one selection auto-saves and shows actual location at 200%',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-native-export-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final original = File('${root.path}/appearance-v1.txt')
        ..writeAsStringSync('light\n');
      await tester.runAsync(() => MixDraft().save(root));
      var choices = 0, writes = 0, closes = 0;
      File? prepared;
      await _show(
        tester,
        NativeBackupPage(
          root: root,
          onRestored: () async => fail('Export may not restore'),
          chooseDestination: (name) async {
            expect(
              Directory('${root.path}/native-backup').existsSync(),
              isFalse,
            );
            if (++choices == 1) return null;
            return (
              close: () async {
                closes++;
              },
              write: (PreparedNativeBackup backup) async {
                writes++;
                expect(backup.file.lengthSync(), backup.bytes);
                expect(
                  name,
                  nativeBackupFilename(backup.capturedAt, selective: false),
                );
                prepared = backup.file;
                final check = await NativeBackupArchive.read(
                  archive: backup.file,
                  workParent: root,
                );
                expect(check.inventory.entries, contains('saved-mix.json'));
                await check.stage.delete(recursive: true);
                return (
                  name: 'OCF-backup (1).ocfbackup',
                  location: 'Local Documents',
                );
              },
            );
          },
        ),
      );
      await _press(tester, 'Prepare an app backup');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'All portable data'),
            )
            .value,
        isTrue,
      );
      final scope = find.text(
        'Includes saved appearance, Smart Play, and supported website preferences. App language, visualizer preferences, and Android system settings are not included.',
      );
      expect(scope, findsOneWidget);
      expect(
        find.text(
          'Selecting everything also includes your working mix, timeline, and imported audio.',
        ),
        findsOneWidget,
      );
      final dialog = find.byType(AlertDialog);
      final categories = tester.widgetList<CheckboxListTile>(
        find.descendant(of: dialog, matching: find.byType(CheckboxListTile)),
      );
      expect(categories, hasLength(BackupCategory.values.length + 1));
      expect(categories.every((category) => category.value == true), isTrue);
      expect((choices, writes, closes), (0, 0, 0));
      expect(Directory('${root.path}/native-backup').existsSync(), isFalse);
      await _press(tester, 'Choose save location');
      expect(find.textContaining('Save cancelled'), findsOneWidget);
      expect(Directory('${root.path}/native-backup').existsSync(), isFalse);
      expect((choices, writes, closes), (1, 0, 0));
      await _press(tester, 'Prepare an app backup');
      await tester.pumpAndSettle();
      await _press(tester, 'Choose save location');
      expect((choices, writes, closes), (2, 1, 1));
      expect(prepared?.existsSync(), isFalse);
      final location = find.widgetWithText(
        SelectableText,
        'Saved and verified OCF-backup (1).ocfbackup. Location: Local Documents.',
      );
      await tester.scrollUntilVisible(
        location,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(location, findsOneWidget);
      final settings = find.text('Settings included: Appearance.');
      await tester.scrollUntilVisible(
        settings,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(settings, findsOneWidget);
      expect(find.text('Save backup as…'), findsNothing);
      expect(original.readAsStringSync(), 'light\n');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'archive preparation failure closes the selected destination and never writes',
    (tester) async {
      final root = Directory.systemTemp.createTempSync(
        'ocf-export-failed-stage-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final outside = File('${root.path}/native-backup')
        ..writeAsStringSync('keep');
      var closes = 0;
      await _show(
        tester,
        NativeBackupPage(
          root: root,
          onRestored: () async => fail('Export may not restore'),
          chooseDestination: (_) async => (
            close: () async {
              closes++;
            },
            write: (_) async =>
                fail('An invalid archive must not be published'),
          ),
        ),
      );
      await _press(tester, 'Prepare an app backup');
      await tester.pumpAndSettle();
      await _press(tester, 'Choose save location');
      expect(closes, 1);
      expect(outside.readAsStringSync(), 'keep');
      expect(find.byType(SelectableText), findsNothing);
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
