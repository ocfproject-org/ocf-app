// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/semantics.dart';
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
  final referenceFiles = {
    for (final tag in ['es', 'pt-BR'])
      tag: File('assets/help/listening-help-$tag.json').readAsStringSync(),
  };
  final variants = [
    (
      locale: const Locale('es'),
      copy: AppLocalizationsEs(),
      heading: 'Elige tu primera grabación',
      title: 'Empieza aquí en la app',
      search: 'Aprendizaje de preparación',
      glossary: 'Glosario y preguntas frecuentes',
      faqQuery: 'por donde empiezo',
      faqHeading: '¿Por dónde empiezo?',
      firstCue: 'Activa la relajación',
      visualizer: 'Usa el Visualizador opcional',
      queue: 'Poner descarga en cola',
    ),
    (
      locale: const Locale('pt', 'BR'),
      copy: AppLocalizationsPtBr(),
      heading: 'Escolha sua primeira gravação',
      title: 'Comece aqui no app',
      search: 'Aprendizado de preparação',
      glossary: 'Glossário e perguntas frequentes',
      faqQuery: 'por onde comeco',
      faqHeading: 'Por onde começo?',
      firstCue: 'Ative o relaxamento',
      visualizer: 'Use o Visualizador opcional',
      queue: 'Colocar download na fila',
    ),
  ];
  for (final (locale, tag, search, name, result) in [
    (
      const Locale('en'),
      'en',
      'energy ball',
      'Search listening help',
      'Energy Ball',
    ),
    (
      const Locale('es'),
      'es',
      'temporizadores',
      'Buscar en la ayuda',
      'Reproducción y temporizadores',
    ),
    (
      const Locale('pt', 'BR'),
      'pt-BR',
      'temporizadores',
      'Pesquisar na ajuda',
      'Reprodução e temporizadores',
    ),
  ]) {
    testWidgets('Help search exposes only one localized editable name: $tag', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ListeningHelpPage(
            load: () async => ListeningHelp.parse(bundled),
            loadReference: (tag) async => referenceFiles[tag]!,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      SemanticsData data() => tester.getSemantics(editable).getSemanticsData();
      expect(find.text(name), findsOneWidget);
      expect(data().label, name);
      expect(data().value, isEmpty);
      expect(data().flagsCollection.isTextField, isTrue);
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(data().label, name);
      expect(data().hasAction(SemanticsAction.setText), isTrue);
      await tester.enterText(field, search);
      await tester.pumpAndSettle();
      expect(data().label, name);
      expect(data().value, search);
      expect(find.bySemanticsLabel(name, skipOffstage: false), findsOneWidget);
      final matches = find.widgetWithText(ListTile, result);
      expect(matches, findsWidgets);
      await tester.enterText(field, '');
      await tester.pumpAndSettle();
      expect(data().label, name);
      expect(data().value, isEmpty);
      expect(find.bySemanticsLabel(name, skipOffstage: false), findsOneWidget);
    });
  }
  for (final variant in variants) {
    final tag = variant.copy.localeName.replaceAll('_', '-');
    final raw = referenceFiles[tag]!;
    test(
      'full exact reference overlays only rendered ${variant.locale} copy',
      () {
        final englishReference = ListeningHelp.parse(bundled);
        final reference = englishReference.localized(
          raw,
          tag: tag,
          preparationTitle: variant.search,
        );
        expect(reference.locale, tag);
        expect(reference.articles.length, 4);
        for (final (index, original) in englishReference.articles.indexed) {
          final localized = reference.articles[index];
          expect(localized.id, original.id);
          expect(localized.uri, original.uri);
          expect(localized.sections.length, original.sections.length);
          for (final (i, section) in original.sections.indexed) {
            final copy = localized.sections[i];
            expect(copy.id, section.id);
            expect(copy.blocks.length, section.blocks.length);
            for (final (b, block) in section.blocks.indexed) {
              final translated = copy.blocks[b];
              expect(translated.text, isNot(block.text));
              expect(translated.text, isNot(contains('{{')));
              expect(
                translated.links.map((link) => link.uri),
                block.links.map((link) => link.uri),
              );
            }
          }
        }
        final glossary = reference.articles.singleWhere(
          (article) => article.id == 'glossary',
        );
        expect(glossary.title, variant.glossary);
        expect(
          reference.search(variant.faqQuery).single.section.title,
          variant.faqHeading,
        );
        expect(reference.search(variant.firstCue), isNotEmpty);
        expect(
          () => englishReference.localized(
            raw.replaceFirst('5c609991', '00000000'),
            tag: tag,
            preparationTitle: variant.search,
          ),
          throwsFormatException,
        );
        expect(
          () => englishReference.localized(
            raw.replaceFirst('"what-ocf-is"', '"unsafe-new-section"'),
            tag: tag,
            preparationTitle: variant.search,
          ),
          throwsFormatException,
        );
      },
    );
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

    test(
      'true-main Visualizer and whole-edition queue are fully translated in ${variant.locale}',
      () {
        final guides = appHelpGuides(variant.copy);
        final player = guides.singleWhere(
          (guide) => guide.id == AppHelpTopic.player.id,
        );
        final visualizer = player.sections.singleWhere(
          (section) => section.id == 'visualizer',
        );
        expect(visualizer.title, variant.visualizer);
        expect(visualizer.blocks.length, 2);
        expect(visualizer.blocks.last.text, contains('Original MilkDrop'));
        final offline = guides.singleWhere(
          (guide) => guide.id == AppHelpTopic.offline.id,
        );
        final edition = offline.sections.singleWhere(
          (section) => section.id == 'offline-edition',
        );
        expect(edition.blocks.length, 3);
        expect(edition.blocks.last.text, contains(variant.queue));
      },
    );

    testWidgets(
      'a rejected reference pack leaves the native ${variant.locale} guide usable',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: variant.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: ListeningHelpPage(
              load: () async => ListeningHelp.parse(bundled),
              loadReference: (_) async => '{"schema":1,"articles":{}}',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(variant.title), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'energy invisible');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Energy Ball'));
        await tester.pumpAndSettle();
        expect(find.text(variant.copy.helpEnglishGuideNotice), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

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
                        loadReference: (tag) async => referenceFiles[tag]!,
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
        await tester.tap(find.byTooltip(l10n.helpBackArticle));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), variant.faqQuery);
        await tester.pumpAndSettle();
        await tester.tap(find.text(variant.faqHeading));
        await tester.pumpAndSettle();
        expect(find.text(variant.glossary), findsOneWidget);
        expect(find.text(l10n.helpEnglishGuideNotice), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
