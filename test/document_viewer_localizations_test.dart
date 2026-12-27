// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/app_changelog_page.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/privacy_policy_page.dart';

void main() {
  for (final locale in [
    const Locale('en'),
    const Locale('es'),
    const Locale('pt', 'BR'),
  ]) {
    testWidgets(
      'document viewer chrome follows ${locale.toLanguageTag()} with verified release notes and localized privacy policy',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(412, 915);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final copy = await AppLocalizations.delegate.load(locale);
        Future<void> open(Widget child) async {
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
              builder: (context, page) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(2)),
                child: page!,
              ),
              home: child,
            ),
          );
          await tester.runAsync(() async {
            for (var i = 0; i < 20; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 15));
              await tester.pump(const Duration(milliseconds: 20));
            }
          });
          await tester.pumpAndSettle();
        }

        await open(const AppChangelogPage(installedVersion: '0.0.0-fixture'));
        expect(find.text(copy.settingsCopyChangelog), findsOneWidget);
        expect(
          find.text(copy.clInstalledVersion('0.0.0-fixture')),
          findsOneWidget,
        );
        expect(find.text(copy.clNoInstalledNotes), findsOneWidget);
        // The newest public chapter is data, not a fixed alpha number.
        // Verify that the actual latest heading is present in the selected
        // language, and that the note isn't falling back to English.
        final latest = RegExp(
          r'^## (0\.1\.0-alpha\.\d+) — public prerelease$',
          multiLine: true,
        ).firstMatch(File('CHANGELOG.md').readAsStringSync())!.group(1)!;
        final (release, intro) = switch (locale.languageCode) {
          'es' => (
            '$latest — prelanzamiento público',
            'Versión de prueba.',
          ),
          'pt' => (
            '$latest — pré-lançamento público',
            'Versão de teste.',
          ),
          _ => ('$latest — public prerelease', 'Test release.'),
        };
        expect(find.text(release), findsOneWidget);
        expect(find.text(intro), findsOneWidget);
        expect(find.text(copy.clEnglishNotes), findsNothing);
        expect(find.text(copy.clLatest), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (final asset in ['assets/legal/android-privacy.md', 'assets/legal/android-privacy-es.md', 'assets/legal/android-privacy-pt-BR.md']) {
          rootBundle.evict(asset);
        }
        await open(const PrivacyPolicyPage());
        expect(find.text(copy.settingsCopyAndroidPrivacy), findsOneWidget);
        expect(find.text(copy.privacyEnglishPolicy), findsNothing);
        expect(
          find.text(switch (locale.languageCode) {
            'es' => 'Política de privacidad de la app de Open Consciousness Functions para Android',
            'pt' => 'Política de privacidade do app Open Consciousness Functions para Android',
            _ => 'Open Consciousness Functions Android app privacy policy',
          }),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
