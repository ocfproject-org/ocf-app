// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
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
      var pickerFailure = false;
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
              if (pickerFailure) {
                throw PlatformException(
                  code: 'picker',
                  message: 'Synthetic picker error.',
                );
              }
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
      pickerFailure = true;
      await tester.tap(find.text(choose));
      await done();
      final pickerMessage = switch (locale.languageCode) {
        'es' => 'El selector de documentos no pudo leer la copia de seguridad.',
        'pt' => 'O seletor de documentos não conseguiu ler o backup.',
        _ => 'Synthetic picker error.',
      };
      expect(find.text(pickerMessage), findsOneWidget);
      if (locale.languageCode != 'en') {
        expect(find.text('Synthetic picker error.'), findsNothing);
      }
      expect(File('${dir.path}/website-library.json').existsSync(), isFalse);
      pickerFailure = false;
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
  for (final (locale, theme, smart, smartSection, advanced, learned, guide, flags, favorite)
      in const [
        (
          Locale('en'),
          'Theme: black · Edition: 0.2.0 · Format: flac',
          'Default: experienced',
          'Show session settings (1)',
          'advanced',
          'Show learned history (4)',
          'Guide',
          'Show favorite and to-do sessions (2)',
          'Favorite',
        ),
        (
          Locale('es'),
          'Tema: Negro · Edición: 0.2.0 · Formato: flac',
          'Predeterminado: Con experiencia',
          'Mostrar ajustes de sesión (1)',
          'Avanzado',
          'Mostrar historial de aprendizaje (4)',
          'Guía',
          'Mostrar sesiones favoritas y pendientes (2)',
          'Favorito',
        ),
        (
          Locale('pt', 'BR'),
          'Tema: Preto · Edição: 0.2.0 · Formato: flac',
          'Padrão: Experiente',
          'Mostrar configurações das sessões (1)',
          'Avançado',
          'Mostrar histórico de aprendizado (4)',
          'Guia',
          'Mostrar sessões favoritas e pendentes (2)',
          'Favorito',
        ),
      ]) {
    testWidgets('combined saved preference and guide labels retain their source data: $locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dir = Directory.systemTemp.createTempSync('ocf-localized-website-summary-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = WebBackupStore(dir);
      JsonObject fixture(String name) => jsonDecode(
        File('test/fixtures/web-migration/$name.json').readAsStringSync(),
      ) as JsonObject;
      final library = fixture('private-library-v5');
      final snapshot = <String, Object?>{
        'schema': 1,
        'fields': {'description': 'Synthetic guide snapshot'},
      };
      final fingerprint = backupDigest(snapshot);
      (library['records'] as List).add({
        'id': '00000000-0000-4000-8000-000000000006',
        'subject': 'OCF-BOD-001',
        'markedAt': '2026-01-01T00:00:00.000Z',
        'recording': null,
        'external': null,
        'guide': {
          'commit': 'a' * 40,
          'locale': 'en-US',
          'fingerprint': fingerprint,
          'snapshot': snapshot,
        },
      });
      library['flags'] = [
        {'subject': 'OCF-BOD-001', 'kind': 'favorite'},
        {'subject': 'preparation:ocf', 'kind': 'todo'},
      ];
      final backup = WebBackup.parse(jsonEncode({
        'kind': 'ocf-site-backup',
        'schema': 1,
        'sections': {
          'settings': fixture('site-preferences-v1'),
          'smartPlay': fixture('smart-play-preferences-v1'),
          'library': library,
        },
      }));
      await tester.runAsync(() async => store.apply(await store.preview(backup)));
      final before = File('${dir.path}/website-library.json').readAsBytesSync();
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('es'), Locale('pt', 'BR')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: WebBackupPage(store: store),
      ));
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 15));
        if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
      }

      Future<void> reveal(Finder finder) async {
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            finder,
            120,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
      }

      await reveal(find.text(theme));
      await reveal(find.text(smart));
      await reveal(find.text(smartSection));
      await tester.tap(find.text(smartSection));
      await tester.pumpAndSettle();
      await reveal(find.text(advanced));
      await reveal(find.text('preparation-learning-en-us-example-0-3-0'));
      await reveal(find.text(learned));
      await tester.tap(find.text(learned));
      await tester.pumpAndSettle();
      await reveal(find.textContaining('$guide · en-US · ${fingerprint.substring(0, 10)}'));
      await reveal(find.text(flags));
      await tester.tap(find.text(flags));
      await tester.pumpAndSettle();
      await reveal(find.text(favorite));
      if (locale.languageCode != 'en') {
        expect(find.text('Favorite'), findsNothing);
        expect(find.text('advanced'), findsNothing);
      }
      expect(File('${dir.path}/website-library.json').readAsBytesSync(), before);
      final saved = (await tester.runAsync(store.load))!;
      expect((saved['site'] as JsonObject)['theme'], 'black');
      expect(((saved['smart'] as JsonObject)['default'] as JsonObject)['mode'], 'experienced');
      expect((saved['flags'] as List).first['kind'], isIn(['favorite', 'todo']));
      expect(tester.takeException(), isNull);
    });
  }
}
