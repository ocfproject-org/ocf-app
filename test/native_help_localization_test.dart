// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/l10n/native_help_copy.dart';
import 'package:ocf_preview/listening_help.dart';

void main() {
  final bundled = File('assets/help/listening-help.json').readAsStringSync();
  final english = appHelpGuides(AppLocalizationsEn());
  final variants = [
    (
      locale: const Locale('es'),
      copy: AppLocalizationsEs(),
      heading: 'Elige tu primera grabación',
      title: 'Empieza aquí en la app',
      search: 'Aprendizaje de preparación',
    ),
    (
      locale: const Locale('pt', 'BR'),
      copy: AppLocalizationsPtBr(),
      heading: 'Escolha sua primeira gravação',
      title: 'Comece aqui no app',
      search: 'Aprendizado de preparação',
    ),
  ];
  for (final variant in variants) {
    test('all native guide sections have full ${variant.locale} copy', () {
      final translated = appHelpGuides(variant.copy);
      final registry =
          nativeHelpCopy[variant.copy.localeName.replaceAll('_', '-')]!;
      expect(
        registry.keys,
        unorderedEquals(
          english
              .where((article) => article.id != AppHelpTopic.quickPlay.id)
              .map((article) => article.id),
        ),
      );
      expect(
        translated.map((article) => article.id),
        english.map((article) => article.id),
      );
      for (var index = 0; index < english.length; index++) {
        final en = english[index];
        final localized = translated[index];
        if (en.id == AppHelpTopic.quickPlay.id) {
          continue;
        }
        expect(localized.title, isNot(en.title), reason: en.id);
        expect(
          registry[en.id]!.sections.keys,
          unorderedEquals(en.sections.map((section) => section.id)),
        );
        for (var i = 0; i < en.sections.length; i++) {
          final original = en.sections[i];
          final section = localized.sections[i];
          expect(section.id, original.id, reason: en.id);
          expect(section.title, isNot(original.title), reason: section.id);
          expect(section.blocks.length, original.blocks.length);
          for (var b = 0; b < original.blocks.length; b++) {
            expect(section.blocks[b].text, isNot(original.blocks[b].text));
            expect(section.blocks[b].text, isNot(contains('{{')));
          }
        }
      }
    });

    testWidgets(
      'native guide directory and context button use ${variant.locale}',
      (tester) async {
        final l10n = variant.copy;
        await tester.pumpWidget(
          MaterialApp(
            locale: variant.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              appBar: AppBar(
                actions: const [AppHelpButton(AppHelpTopic.listen)],
              ),
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ListeningHelpPage(
                        load: () async => ListeningHelp.parse(bundled),
                      ),
                    ),
                  ),
                  child: const Text('Help directory'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byTooltip(l10n.helpTopic(l10n.helpTopicListen)));
        await tester.pumpAndSettle();
        expect(find.text(variant.title), findsOneWidget);
        expect(find.text(variant.heading), findsOneWidget);
        expect(find.textContaining(variant.search), findsWidgets);
        expect(find.text(l10n.helpEnglishGuideNotice), findsNothing);
        await tester.tap(find.byTooltip(l10n.helpBackArticle));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Help directory'));
        await tester.pumpAndSettle();
        expect(find.text(variant.title), findsOneWidget);
        await tester.enterText(find.byType(TextField), variant.search);
        await tester.pumpAndSettle();
        await tester.tap(find.text(variant.heading));
        await tester.pumpAndSettle();
        expect(find.text(variant.title), findsOneWidget);
        expect(find.text('Choose your first recording'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
