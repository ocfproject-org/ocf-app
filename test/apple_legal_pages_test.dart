// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/apple_legal_pages.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/privacy_policy_page.dart';

void main() {
  test('Apple only; unchanged other platform route selection', () {
    for (final platform in TargetPlatform.values) {
      expect(
        usesAppleLegalPages(platform),
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS,
      );
    }
  });

  test('all four exact localized Apple assets exist; unpublished URL map', () {
    for (final locale in ['en', 'es', 'pt-BR', 'fr']) {
      for (final support in [false, true]) {
        final asset = appleLegalAsset(locale, support: support);
        final url = appleLegalUrl(locale, support: support);
        expect(File(asset).readAsStringSync(), contains('OCF'));
        expect(url, contains(support ? '/apple-support/' : '/apple-privacy/'));
        expect(url, isNot(contains('org/privacy/')));
      }
    }
    expect(
      appleLegalAsset('pt_BR', support: false),
      'assets/legal/apple-privacy-pt-BR.md',
    );
    expect(
      appleLegalUrl('pt-BR', support: true),
      'https://ocfproject.org/pt-br/apple-support/',
    );
    expect(appleLegalPagesApproved, isFalse);
  });

  testWidgets('Apple route does not load or declare unapproved legal text', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      for (final support in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: PrivacyPolicyPage(
              key: ValueKey('$platform-$support'),
              platform: platform,
              support: support,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(appleLegalPending('en')), findsOneWidget);
        expect(find.text('Android app privacy policy'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
    }
  });

  testWidgets('About on iOS and macOS links only the Apple pages', (
    tester,
  ) async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppBuildInfoCard(
                key: ValueKey(platform),
                load: () async => const AppBuildInfo(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final privacy = find.text(applePrivacyTitle('en'));
      expect(privacy, findsOneWidget);
      expect(find.text('Android app privacy policy'), findsNothing);
      await tester.ensureVisible(privacy);
      await tester.tap(privacy);
      await tester.pumpAndSettle();
      expect(find.text(appleLegalPending('en')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final support = find.text(appleSupportTitle('en'));
      await tester.ensureVisible(support);
      await tester.tap(support);
      await tester.pumpAndSettle();
      expect(find.text(appleLegalPending('en')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'review-only offline render loads exact four locales and both documents with hold notice',
    (tester) async {
      for (final locale in [
        const Locale('en'),
        const Locale('es'),
        const Locale('pt', 'BR'),
        const Locale('fr'),
      ]) {
        final language = locale.toLanguageTag();
        for (final support in [false, true]) {
          final document = File(appleLegalAsset(language, support: support))
              .readAsStringSync();
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: PrivacyPolicyPage(
                key: ValueKey('$language-$support'),
                platform: TargetPlatform.iOS,
                support: support,
                reviewDraft: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(appleLegalPending(language)), findsOneWidget);
          expect(
            find.text(document.split('\n').first.substring(2)),
            findsOneWidget,
          );
          expect(
            find.textContaining(appleLegalUrl(language, support: support)),
            findsNothing,
          );
        }
      }
    },
  );
}
