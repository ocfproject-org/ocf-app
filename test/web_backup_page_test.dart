// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_page.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  for (final (locale, title, choose, review, counts, confirm, invalid, show, category)
      in const [
        (
          Locale('en'),
          'Website backups',
          'Choose website backup',
          'Private library',
          '6 new · 0 already saved · 0 conflicts',
          'Confirm import',
          'Saved data was not replaced.',
          'Show affirmations (1)',
          'letting-go · Favorite',
        ),
        (
          Locale('es'),
          'Copias de seguridad del sitio web',
          'Elegir copia de seguridad del sitio web',
          'Biblioteca privada',
          '6 nuevos · 0 ya guardados · 0 conflictos',
          'Confirmar importación',
          'Los datos guardados no se reemplazaron.',
          'Mostrar afirmaciones (1)',
          'Soltar y creencias · Favorito',
        ),
        (
          Locale('pt', 'BR'),
          'Backups do site',
          'Escolher backup do site',
          'Biblioteca particular',
          '6 novos · 0 já salvos · 0 conflitos',
          'Confirmar importação',
          'Os dados salvos não foram substituídos.',
          'Mostrar afirmações (1)',
          'Desapego e crenças · Favorito',
        ),
      ]) {
    testWidgets('website backup review and invalid-file feedback use $locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dir = Directory.systemTemp.createTempSync(
        'ocf-localized-website-review-',
      );
      addTearDown(() => dir.deleteSync(recursive: true));
      final backup = WebBackup.parse(
        File('test/fixtures/web-migration/private-library-v5.json')
            .readAsStringSync(),
      );
      var invalidFile = true;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: const [
            Locale('en'),
            Locale('es'),
            Locale('pt', 'BR'),
          ],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: WebBackupPage(
            store: WebBackupStore(dir),
            pick: () async {
              if (invalidFile)
                throw const FormatException('Hidden developer context');
              return backup;
            },
          ),
        ),
      );

      Future<void> done() async {
        for (var i = 0; i < 100; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 15));
          if (find.byType(LinearProgressIndicator).evaluate().isEmpty) return;
        }
        fail('Website backup review did not settle');
      }

      await done();
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
      await tester.tap(find.text(choose));
      await done();
      expect(find.textContaining(invalid), findsOneWidget);
      expect(find.textContaining('Hidden developer context'), findsNothing);
      invalidFile = false;
      await tester.tap(find.text(choose));
      await done();
      expect(find.text(review), findsOneWidget);
      expect(find.text(counts), findsOneWidget);
      expect(find.text(confirm), findsOneWidget);
      expect(File('${dir.path}/website-library.json').existsSync(), isFalse);
      await tester.ensureVisible(find.text(confirm));
      await tester.tap(find.text(confirm));
      await done();
      await tester.ensureVisible(find.text(show));
      await tester.tap(find.text(show));
      await tester.pumpAndSettle();
      expect(find.text(category), findsOneWidget);
      expect(find.text('Café 漢字 🧠 é'), findsOneWidget);
      final saved = await tester.runAsync(() => WebBackupStore(dir).load());
      final stored = (saved!['custom'] as List).single as Map;
      expect(stored['category'], 'letting-go');
      expect(stored['text'], 'Café 漢字 🧠 é');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'cancel, review, confirm and read exact learned and affirmation data',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dir = Directory.systemTemp.createTempSync('ocf-native-review-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final backup = WebBackup.parse(
        File('test/fixtures/web-migration/private-library-v5.json')
            .readAsStringSync(),
      );
      var selected = false;
      final store = WebBackupStore(dir);
      await tester.pumpWidget(
        MaterialApp(
          home: WebBackupPage(
            store: store,
            pick: () async => selected ? backup : null,
          ),
        ),
      );
      Future<void> done() async {
        for (var i = 0; i < 50; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 15));
          if (find.byType(LinearProgressIndicator).evaluate().isEmpty) return;
        }
      }

      await done();
      await tester.tap(find.text('Choose website backup'));
      await done();
      expect(find.text('Confirm import'), findsNothing);
      selected = true;
      await tester.tap(find.text('Choose website backup'));
      await done();
      expect(find.text('Private library'), findsOneWidget);
      expect(
        find.text('6 new · 0 already saved · 0 conflicts'),
        findsOneWidget,
      );
      expect(File('${dir.path}/website-library.json').existsSync(), isFalse);
      await tester.tap(find.text('Confirm import'));
      final savedStatus = find.text(
        'Website backup reviewed and saved on this device.',
      );
      for (var i = 0; i < 250 && savedStatus.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 15));
      }
      expect(savedStatus, findsOneWidget);
      expect(File('${dir.path}/website-library.json').existsSync(), isTrue);
      await tester.tap(find.text('Show learned history (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Official Human Plus preparation'), findsOneWidget);
      expect(find.text('OCF Preparation Learning'), findsNWidgets(2));
      expect(find.textContaining('0.2.0 · en-US'), findsOneWidget);
      expect(find.textContaining('0.3.0 · en-US'), findsOneWidget);
      await tester.tap(find.text('Hide learned history (3)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show affirmations (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Café 漢字 🧠 é'), findsOneWidget);
      expect(find.text('letting-go · Favorite'), findsOneWidget);
    },
  );

  testWidgets('the combined file shows every section before one confirmation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final dir = Directory.systemTemp.createTempSync('ocf-combined-review-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final initial = File('${dir.path}/website-library.json');
    Object? fixture(String name) => jsonDecode(
      File('test/fixtures/web-migration/$name.json').readAsStringSync(),
    );
    final backup = WebBackup.parse(
      jsonEncode({
        'kind': 'ocf-site-backup',
        'schema': 1,
        'sections': {
          'settings': fixture('site-preferences-v1'),
          'smartPlay': fixture('smart-play-preferences-v1'),
          'library': fixture('private-library-v5'),
        },
      }),
    );
    final store = WebBackupStore(dir);
    var appliedTheme = false;
    await tester.pumpWidget(
      MaterialApp(
        home: WebBackupPage(
          store: store,
          pick: () async => backup,
          applyTheme: (_) => appliedTheme = true,
        ),
      ),
    );

    Future<void> settled() async {
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 10));
        if (find.byType(LinearProgressIndicator).evaluate().isEmpty) return;
      }
      fail('Backup review did not settle.');
    }

    await settled();
    final pick = find.text('Choose website backup');
    await tester.tap(pick);
    await settled();
    expect(find.text('Site backup'), findsOneWidget);
    expect(find.text('8 new · 0 already saved · 0 conflicts'), findsOneWidget);
    expect(
      find.text(
        'Site and audio preferences: 1 new · 0 already saved · 0 conflicts',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Smart Play settings: 1 new · 0 already saved · 0 conflicts'),
      findsOneWidget,
    );
    expect(
      find.text('Private library: 6 new · 0 already saved · 0 conflicts'),
      findsOneWidget,
    );
    expect(initial.existsSync(), isFalse);
    final cancel = find.text('Cancel import');
    await tester.scrollUntilVisible(cancel, 120);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(initial.existsSync(), isFalse);
    await tester.scrollUntilVisible(pick, -120);
    await tester.tap(pick);
    await settled();
    final confirm = find.text('Confirm import');
    await tester.scrollUntilVisible(confirm, 120);
    await tester.tap(confirm);
    for (var i = 0; i < 250 && !initial.existsSync(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 15));
    }
    expect(initial.existsSync(), isTrue);
    final saved = (jsonDecode(initial.readAsStringSync()) as JsonObject);
    expect((saved['site'] as JsonObject)['format'], 'flac');
    expect((saved['smart'] as JsonObject)['default'], isNotNull);
    expect(saved['records'], hasLength(3));
    expect(appliedTheme, isFalse);
    expect(tester.takeException(), isNull);
  });
}
