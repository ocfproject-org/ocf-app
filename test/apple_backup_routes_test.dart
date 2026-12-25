// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/web_backup_page.dart';
import 'package:ocf_preview/welcome.dart';
import 'package:ocf_preview/stereo_prompt.dart';

void main() {
  test('portable backup route capability admits each implemented native platform and rejects Fuchsia', () {
    for (final platform in [
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.android,
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      expect(portableBackupRoutesAvailable(platform), isTrue);
    }
    expect(portableBackupRoutesAvailable(TargetPlatform.fuchsia), isFalse);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets(
      'actual Settings entry opens both Apple backup pages: $platform',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await tester.binding.setSurfaceSize(const Size(460, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-apple-backup-entry-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final copy = await AppLocalizations.delegate.load(const Locale('en'));
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: ListeningPage(
                themeMode: ThemeMode.light,
                onThemeChanged: null,
                openLibrary: () => Future.value(ManagedLibrary(root)),
                welcome: LocalWelcomeStore(root: root),
                stereoPrompt: LocalStereoPromptStore(root: root),
              ),
            ),
          );
          for (var i = 0; i < 50; ++i) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.tabSettings).last);
        await tester.pumpAndSettle();
        Future<void> open(String label, Type page) async {
          final finder = find.text(label);
          if (finder.evaluate().isEmpty)
            await tester.scrollUntilVisible(
              finder,
              100,
              scrollable: find.byType(Scrollable).first,
            );
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          expect(finder.hitTestable(), findsOneWidget);
          await tester.runAsync(() async {
            await tester.tap(finder);
            for (var i = 0; i < 150; ++i) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              await tester.pump(const Duration(milliseconds: 30));
              if (find.byType(page).evaluate().isNotEmpty &&
                  find.byType(LinearProgressIndicator).evaluate().isEmpty)
                break;
            }
            expect(find.byType(page), findsOneWidget);
          });
        }

        await open(copy.importWebsiteBackup, WebBackupPage);
        expect(find.byType(WebBackupPage), findsOneWidget);
        await tester.runAsync(() async {
          await tester.pageBack();
          for (var i = 0; i < 30; ++i) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        await open(copy.backupRestore, NativeBackupPage);
        expect(find.byType(NativeBackupPage), findsOneWidget);
        await tester.runAsync(() async {
          await tester.pageBack();
          for (var i = 0; i < 30; ++i) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    );
  }
}
