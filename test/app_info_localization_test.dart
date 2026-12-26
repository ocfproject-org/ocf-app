// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/project_links.dart';

const _version = '0.1.0-alpha.247';
const _heading = '$_version — public prerelease';
const _english = 'Maintenance release. No user-facing app changes.';

void main() {
  for (final variant in const [
    (
      locale: Locale('en'),
      privacy: 'assets/legal/android-privacy.md',
      section: 'Information used on your device',
      source: 'App source code',
      discord: 'Meet other listeners, ask questions, and share ideas.',
      release: _heading,
      note: _english,
    ),
    (
      locale: Locale('es'),
      privacy: 'assets/legal/android-privacy-es.md',
      section: 'Información que se usa en tu dispositivo',
      source: 'Código fuente de la app',
      discord: 'Conoce a otras personas, haz preguntas y comparte ideas.',
      release: '$_version — prelanzamiento público',
      note: 'Versión de mantenimiento. No hay cambios visibles para los usuarios.',
    ),
    (
      locale: Locale('pt', 'BR'),
      privacy: 'assets/legal/android-privacy-pt-BR.md',
      section: 'Informações usadas no seu dispositivo',
      source: 'Código-fonte do app',
      discord: 'Conheça outras pessoas, faça perguntas e compartilhe ideias.',
      release: '$_version — pré-lançamento público',
      note: 'Versão de manutenção. Não há mudanças visíveis para os usuários.',
    ),
    (
      locale: Locale('fr'),
      privacy: 'assets/legal/android-privacy-fr.md',
      section: 'Informations utilisées sur votre appareil',
      source: 'Code source de l’application',
      discord: 'Rencontrez d’autres auditeurs, posez des questions et partagez des idées.',
      release: '$_version — préversion publique',
      note: 'Version de maintenance. Aucun changement visible dans l’application.',
    ),
    (
      locale: Locale.fromSubtags(languageCode:'zh', scriptCode:'Hans'),
      privacy: 'assets/legal/android-privacy-zh-Hans.md',
      section: '设备上使用的信息',
      source: '项目应用源代码',
      discord: '认识其他收听者、提问并分享想法。',
      release: '$_version — 公开预发行版',
      note: '维护版本。没有面向用户的应用更改。',
    ),
  ]) {
    testWidgets('About opens all offline information routes in ${variant.locale}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final tag = variant.locale.toLanguageTag();
      final strings = lookupAppLocalizations(variant.locale);
      final files = <String, List<int>>{
        variant.privacy: File(variant.privacy).readAsBytesSync(),
        // Exact published .247 bundled entry is retained in the historical
        // 146-record archives. The source checkout itself has older notes.
        'CHANGELOG.md': utf8.encode('## $_heading\n\nTest release.\n\n- $_english\n'),
        if (tag != 'en')
          'assets/help/release-notes-$tag.json':
              File('assets/help/release-notes-$tag.json').readAsBytesSync(),
      };
      rootBundle.evict(variant.privacy);
      addTearDown(() => rootBundle.evict(variant.privacy));
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final requested = <String>[];
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        if (message == null) return null;
        final name = utf8.decode(
          message.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        requested.add(name);
        final bytes = files[name];
        return bytes == null ? null : ByteData.sublistView(Uint8List.fromList(bytes));
      });
      addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
      await tester.pumpWidget(
        MaterialApp(
          locale: variant.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: ListView(
              children: [
                AppBuildInfoCard(
                  load: () async => const AppBuildInfo(version: _version),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> ready(Finder item) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 160 && item.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 35));
          }
        });
        await tester.pumpAndSettle();
        expect(item, findsOneWidget);
      }

      Future<void> navigate(String label) async {
        final tile = find.text(label);
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pump();
      }

      Future<void> back() async {
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(AppBuildInfoCard), findsOneWidget);
      }

      await navigate(strings.settingsCopyAndroidPrivacy);
      await ready(find.text(variant.section));
      expect(requested, contains(variant.privacy));
      expect(find.text(strings.privacyEnglishPolicy), findsNothing);
      await back();

      await navigate(strings.settingsCopySource);
      await ready(find.byType(ProjectLinksPage));
      expect(find.text(variant.source), findsOneWidget);
      expect(find.text('https://github.com/ocfproject-org/ocf-app'), findsOneWidget);
      if (tag != 'en') expect(find.text('App source code'), findsNothing);
      await back();

      await navigate(strings.settingsCopyDiscord);
      await ready(find.text(variant.discord));
      expect(find.text('https://discord.gg/kxW8bKbqr'), findsOneWidget);
      expect(find.text(variant.source), findsNothing);
      await back();

      await navigate(strings.settingsCopyChangelog);
      await ready(find.text(variant.release));
      expect(find.textContaining(variant.note, findRichText: true), findsOneWidget);
      expect(find.text(strings.clEnglishNotes), findsNothing);
      await back();

      // Same version with modified English content must not reuse the old
      // translation; the runtime displays exact English with a locale warning.
      files['CHANGELOG.md'] = utf8.encode(
        '## $_heading\n\nTest release.\n\n- Source changed after translation.\n',
      );
      await navigate(strings.settingsCopyChangelog);
      await ready(find.text(_heading));
      expect(find.textContaining('Source changed after translation.', findRichText: true), findsOneWidget);
      expect(
        find.text(strings.clEnglishNotes),
        tag == 'en' ? findsNothing : findsOneWidget,
      );
      expect(find.textContaining(variant.note, findRichText: true), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
