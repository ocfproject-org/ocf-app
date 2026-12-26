// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/apple_legal_pages.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

const _locales = [
  Locale('en'),
  Locale('es'),
  Locale('pt', 'BR'),
  Locale('fr'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
];

Widget _app(Locale locale, Widget child, {double textScale = 1}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

void main() {
  test(
    'all eight bundled documents preserve the exact adopted source bytes',
    () {
      final receipt = jsonDecode(
        File('docs/milestones/APPLE_LEGAL_PUBLIC_PROJECTION.json')
            .readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(receipt['covered_apple_version'], isNull);
      expect(receipt['covered_apple_build'], isNull);
      expect(receipt['chinese_legal_translation_adopted'], isFalse);
      final assets = receipt['document_assets'] as Map<String, dynamic>;
      expect(assets.length, 8);
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final entry in assets.entries) {
        final record = entry.value as Map<String, dynamic>;
        expect(
          sha256.convert(File(entry.key).readAsBytesSync()).toString(),
          record['source_sha256'],
        );
        expect(
          record['actual_public_main_html_sha256'],
          record['expected_public_main_html_sha256'],
        );
        expect(record['status'], 200);
        expect(pubspec, contains('    - ${entry.key}'));
      }
    },
  );

  test('Apple route and adopted legal document mapping are exact', () {
    for (final platform in TargetPlatform.values) {
      expect(
        usesAppleLegalPages(platform),
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS,
      );
    }
    for (final locale in _locales) {
      final tag = locale.toLanguageTag();
      for (final support in [false, true]) {
        final asset = appleLegalAsset(tag, support: support);
        final url = appleLegalUri(tag, support: support);
        final source = File(asset).readAsStringSync();
        expect(source, contains('2026-12-26'));
        expect(source, contains('84ff10cf85db1c53a77ba1861306bf9abd634d8d'));
        expect(url.host, 'ocfproject.org');
        expect(
          url.path,
          contains(support ? '/apple-support/' : '/apple-privacy/'),
        );
        expect(asset, isNot(contains('android-')));
        expect(asset, isNot(contains('zh-Hans')));
      }
    }
    expect(
      appleLegalAsset('pt_BR', support: false),
      'assets/legal/apple-privacy-pt-BR.md',
    );
    expect(
      appleLegalUri('fr', support: true).toString(),
      'https://ocfproject.org/fr/apple-support/',
    );
    expect(
      appleLegalUri('zh_Hans', support: false).toString(),
      'https://ocfproject.org/apple-privacy/',
    );
    expect(appleLegalFallbackNotice('zh-Hans'), isNotNull);
    expect(appleLegalFallbackNotice('fr'), isNull);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    for (final locale in _locales) {
      testWidgets('actual About Apple privacy and support $platform $locale', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await tester.binding.setSurfaceSize(const Size(360, 840));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final tag = locale.toLanguageTag();
        final copy = lookupAppLocalizations(locale);
        final requested = <String>[];
        final assets = {
          for (final support in [false, true])
            appleLegalAsset(tag, support: support): File(
              appleLegalAsset(tag, support: support),
            ).readAsBytesSync(),
        };
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        for (final path in assets.keys) {
          rootBundle.evict(path);
        }
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          final name = const StringCodec().decodeMessage(message);
          if (name == null) return null;
          requested.add(name);
          final bytes = assets[name];
          return bytes == null ? null : ByteData.sublistView(bytes);
        });
        addTearDown(() {
          messenger.setMockMessageHandler('flutter/assets', null);
          for (final path in assets.keys) {
            rootBundle.evict(path);
          }
        });
        await tester.pumpWidget(
          _app(
            locale,
            Scaffold(
              body: SingleChildScrollView(
                child: AppBuildInfoCard(load: () async => const AppBuildInfo()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(copy.settingsCopyAndroidPrivacy), findsNothing);
        for (final support in [false, true]) {
          final label = support
              ? appleSupportTitle(tag)
              : applePrivacyTitle(tag);
          final route = find.text(label);
          await tester.ensureVisible(route);
          await tester.tap(route);
          await tester.pumpAndSettle();
          final asset = appleLegalAsset(tag, support: support);
          expect(requested, contains(asset));
          expect(
            requested.where((path) => path.startsWith('assets/legal/android-')),
            isEmpty,
          );
          final heading = File(asset).readAsLinesSync().first.substring(2);
          expect(find.text(heading), findsOneWidget);
          expect(find.text(copy.projectLinksOpen(label)), findsOneWidget);
          expect(
            find.text(
              copy.privacyWebsite(
                appleLegalUri(tag, support: support).toString(),
              ),
            ),
            findsOneWidget,
          );
          final notice = appleLegalFallbackNotice(tag);
          if (notice != null) expect(find.text(notice), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(AppBuildInfoCard), findsOneWidget);
        }
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }

  testWidgets('Android and desktop retain the original privacy entry', (
    tester,
  ) async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpWidget(
        _app(
          const Locale('en'),
          Scaffold(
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
      expect(find.text('Android app privacy policy'), findsOneWidget);
      expect(find.text(applePrivacyTitle('en')), findsNothing);
      expect(find.text(appleSupportTitle('en')), findsNothing);
    }
  });

  testWidgets(
    'no external launch on open; explicit browser failure preserves URL and copy',
    (tester) async {
      final requested = <Uri>[];
      final locale = const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hans',
      );
      final copy = lookupAppLocalizations(locale);
      final title = appleSupportTitle(locale.toLanguageTag());
      final expected = appleLegalUri(locale.toLanguageTag(), support: true);
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final path = appleLegalAsset(locale.toLanguageTag(), support: true);
      rootBundle.evict(path);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler(
        'flutter/assets',
        (message) async => const StringCodec().decodeMessage(message) == path
            ? ByteData.sublistView(File(path).readAsBytesSync())
            : null,
      );
      addTearDown(() {
        messenger.setMockMessageHandler('flutter/assets', null);
        rootBundle.evict(path);
      });
      await tester.pumpWidget(
        _app(
          locale,
          AppleLegalPage(
            support: true,
            open: (uri) async {
              requested.add(uri);
              return false;
            },
          ),
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(requested, isEmpty);
      final open = find.text(copy.projectLinksOpen(title));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(requested, [expected]);
      expect(find.text(copy.projectLinksBrowserFailed), findsOneWidget);
      // At narrow 200% text the Open action may scroll the URL above the
      // viewport. Scroll back to confirm the address is still available.
      final address = find.text(copy.privacyWebsite(expected.toString()));
      await tester.scrollUntilVisible(
        address,
        -240,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(address, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(copy.projectLinksCopy(title)),
        240,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(copy.projectLinksCopy(title)), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'changing locale never presents stale document with new localized URL',
    (tester) async {
      const es = 'assets/legal/apple-privacy-es.md';
      const pt = 'assets/legal/apple-privacy-pt-BR.md';
      final pending = Completer<ByteData?>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final path in [es, pt]) {
        rootBundle.evict(path);
      }
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final name = const StringCodec().decodeMessage(message);
        if (name == pt) return pending.future;
        return name == es
            ? ByteData.sublistView(File(es).readAsBytesSync())
            : null;
      });
      addTearDown(() {
        messenger.setMockMessageHandler('flutter/assets', null);
        for (final path in [es, pt]) {
          rootBundle.evict(path);
        }
      });
      final esHeading = File(es).readAsLinesSync().first.substring(2);
      final ptHeading = File(pt).readAsLinesSync().first.substring(2);
      await tester.pumpWidget(_app(const Locale('es'), const AppleLegalPage()));
      await tester.pumpAndSettle();
      expect(find.text(esHeading), findsOneWidget);
      await tester.pumpWidget(
        _app(const Locale('pt', 'BR'), const AppleLegalPage()),
      );
      await tester.pump();
      expect(find.text(esHeading), findsNothing);
      expect(find.text(ptHeading), findsNothing);
      pending.complete(ByteData.sublistView(File(pt).readAsBytesSync()));
      await tester.pumpAndSettle();
      expect(find.text(ptHeading), findsOneWidget);
      expect(find.text(esHeading), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
