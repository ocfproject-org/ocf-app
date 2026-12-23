// SPDX-License-Identifier: Apache-2.0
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

}
