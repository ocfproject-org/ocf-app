// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/app_identity.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/project_links.dart';
import 'package:ocf_preview/welcome.dart';

void main() {
  final variants = [
    (
      tag: 'es',
      locale: const Locale('es'),
      strings: AppLocalizationsEs(),
      tour: 'Recorrido breve',
      greeting: 'Te damos la bienvenida a $ocfAppName',
      first: 'No necesitas crear una cuenta.',
      done: 'Listo',
      policy: 'Política de privacidad',
      section: 'Información que se usa en tu dispositivo',
      project: 'Código fuente de la app',
      discord: 'Conoce a otras personas',
      release: '0.1.0-alpha.139 — prelanzamiento público',
      note: 'Las secuencias de funciones muestran',
    ),
    (
      tag: 'pt-BR',
      locale: const Locale('pt', 'BR'),
      strings: AppLocalizationsPtBr(),
      tour: 'Tour rápido',
      greeting: 'Boas-vindas ao $ocfAppName',
      first: 'Não é preciso criar uma conta.',
      done: 'Concluir',
      policy: 'Política de privacidade',
      section: 'Informações usadas no seu dispositivo',
      project: 'Código-fonte do app',
      discord: 'Conheça outras pessoas',
      release: '0.1.0-alpha.139 — pré-lançamento público',
      note: 'As sequências de funções mostram',
    ),
  ];

  for (final variant in variants) {
    final strings = variant.strings;
    Widget app(Widget child) => MaterialApp(
      locale: variant.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    );

    testWidgets('Quick Tour uses ${variant.tag} and closes normally', (
      tester,
    ) async {
      var completed = false;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  completed =
                      await Navigator.of(context).push<bool>(
                        MaterialPageRoute(builder: (_) => const WelcomePage()),
                      ) ??
                      false;
                },
                child: const Text('Launch tour'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Launch tour'));
      await tester.pumpAndSettle();
      expect(find.text(variant.tour), findsOneWidget);
      expect(find.text(variant.greeting), findsOneWidget);
      expect(find.textContaining(variant.first), findsOneWidget);
      expect(find.text(strings.tabPlay), findsOneWidget);
      final done = find.text(variant.done);
      await tester.scrollUntilVisible(done, 150);
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'About opens ${variant.tag} offline policy, links and exact release notes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 680));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final files = <String, List<int>>{
          for (final path in [
            'CHANGELOG.md',
            'assets/legal/android-privacy-${variant.tag}.md',
            'assets/help/release-notes-${variant.tag}.json',
          ])
            path: File(path).readAsBytesSync(),
        };
        expect(
          files['assets/help/release-notes-${variant.tag}.json']!.length,
          greaterThanOrEqualTo(50 * 1024),
          reason: 'Exercise AssetBundle UTF-8 decoding on its worker isolate',
        );
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          if (message == null) return null;
          final name = utf8.decode(
            message.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          );
          final bytes = files[name];
          return bytes == null
              ? null
              : ByteData.sublistView(Uint8List.fromList(bytes));
        });
        addTearDown(
          () => messenger.setMockMessageHandler('flutter/assets', null),
        );

        await tester.pumpWidget(
          app(
            Scaffold(
              body: ListView(
                children: [
                  AppBuildInfoCard(
                    load: () async =>
                        const AppBuildInfo(version: '0.1.0-alpha.139'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> navigate(String label) async {
          final tile = find.text(label);
          await tester.ensureVisible(tile);
          await tester.tap(tile);
          if (label == strings.settingsCopyChangelog) {
            // Bundled release history can cross AssetBundle's background UTF-8
            // decode threshold. Let the real worker and asset futures finish
            // before settling the route. No sleeps in the production reader.
            await tester.runAsync(() async {
              final ready = find.text(strings.clLatest);
              for (var i = 0; i < 160 && ready.evaluate().isEmpty; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 25));
                await tester.pump(const Duration(milliseconds: 35));
              }
              expect(ready, findsOneWidget);
            });
          }
          await tester.pumpAndSettle();
        }

        await navigate(strings.settingsCopyAndroidPrivacy);
        expect(find.textContaining(variant.policy), findsWidgets);
        expect(find.text(variant.section), findsOneWidget);
        expect(find.text(strings.privacyEnglishPolicy), findsNothing);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        await navigate(strings.settingsCopySource);
        expect(find.byType(ProjectLinksPage), findsOneWidget);
        expect(find.text(variant.project), findsOneWidget);
        expect(
          find.text('https://github.com/ocfproject-org/ocf-app'),
          findsOneWidget,
        );
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        await navigate(strings.settingsCopyDiscord);
        expect(find.textContaining(variant.discord), findsOneWidget);
        expect(find.text('https://discord.gg/kxW8bKbqr'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        await navigate(strings.settingsCopyChangelog);
        expect(find.text(variant.release), findsOneWidget);
        expect(find.textContaining(variant.note), findsOneWidget);
        expect(find.text(strings.clEnglishNotes), findsNothing);

        // Same version with changed source content must not reuse stale locale text.
        final amended = utf8
            .decode(files['CHANGELOG.md']!)
            .replaceFirst('Test release.', 'Source changed after translation.');
        files['CHANGELOG.md'] = utf8.encode(amended);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await navigate(strings.settingsCopyChangelog);
        expect(
          find.text('0.1.0-alpha.139 — public prerelease'),
          findsOneWidget,
        );
        expect(find.text('Source changed after translation.'), findsOneWidget);
        expect(find.text(strings.clEnglishNotes), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
