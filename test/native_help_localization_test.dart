// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_fr.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/l10n/app_localizations_zh.dart';
import 'package:ocf_preview/l10n/native_help_copy.dart';
import 'package:ocf_preview/listening_help.dart';

void main() {
  final bundled = File('assets/help/listening-help.json').readAsStringSync();
  final english = appHelpGuides(AppLocalizationsEn());
  test('English help explains saved work and personal learned credit', () {
    List<String> paragraphs(String articleId, String sectionId) => english
        .singleWhere((article) => article.id == articleId)
        .sections.singleWhere((section) => section.id == sectionId)
        .blocks.map((block) => block.text).toList();
    expect(paragraphs('app-create', 'timeline').reversed.skip(1).first,
        'Leave a new timeline block unnamed to give it the next available Block number, or enter your own name. From Library, replace a background bed across the working timeline in one step. Reset only the working timeline to start again without deleting saved sessions, reusable blocks, or recordings.');
    expect(paragraphs('app-create', 'timeline').last, contains('Enable Interval reminder'));
    expect(paragraphs('app-voices', 'voice-takes').last,
        'Completing an eligible Personal Function built from a recording template can mark the underlying function learned. This also works for a complete saved Personal Function; it does not count an official recording as played.');
  });
  test('Current tour and guide copy explains journeys, favorites and permission before download in five languages', () {
    for (final (copy, journey, favorite, timing, automatic) in [
      (AppLocalizationsEn(), 'Focus journey', 'Quick Play shortcuts', 'Fit duration to voice', 'Nothing starts automatically'),
      (AppLocalizationsEs(), 'recorrido Focus', 'Reproducción rápida guardadas', 'duración a la voz', 'Nada se inicia automáticamente'),
      (AppLocalizationsPtBr(), 'jornada Focus', 'Reprodução rápida salvas', 'duração à voz', 'Nada começa automaticamente'),
      (AppLocalizationsFr(), 'parcours Focus', 'Lecture rapide enregistrés', 'durée à la voix', 'Rien ne démarre automatiquement'),
      (AppLocalizationsZhHans(), 'Focus 旅程', '快速播放配置', '适应语音', '不会自动开始下载或安装'),
    ]) {
      expect(copy.tourCreateBody, contains(journey));
      expect(copy.tourPlayBody, contains(favorite));
      final articles = appHelpGuides(copy);
      final create = articles.singleWhere((a) => a.id == 'app-create');
      final journeyHelp = create.sections.singleWhere((s) => s.id == 'focus-journey-templates').blocks.first.text;
      expect(journeyHelp, contains(timing));
      expect(journeyHelp, contains(copy.fjHelpTemplates));
      final updates = articles.singleWhere((a) => a.id == 'app-preview-updates');
      expect(updates.sections.singleWhere((s) => s.id == 'read-and-update').blocks.first.text, contains(automatic));
      expect(copy.createDescription, contains(journey));
    }
  });
  test('Bedtime and duration guidance matches the current controls in five languages', () {
    for (final (copy, exclusion, duration, units, keyboard) in [
      (
        AppLocalizationsEn(),
        'Accepted narration takes, Focus beds and packed media',
        '0.05–8',
        '2 MiB',
        'keyboard focus and the cursor',
      ),
      (
        AppLocalizationsEs(),
        'Las tomas de narración aceptadas, las bases Focus y el audio incluido en paquetes',
        '0,05–8',
        '2 MiB',
        'foco del teclado y el cursor',
      ),
      (
        AppLocalizationsPtBr(),
        'Gravações de narração aceitas, bases Focus e áudio de pacotes',
        '0,05–8',
        '2 MiB',
        'foco do teclado e o cursor',
      ),
      (
        AppLocalizationsFr(),
        'Les prises de narration acceptées, les fonds Focus et les fichiers audio de paquets',
        '0,05–8',
        '2 Mio',
        'focus clavier et le curseur',
      ),
      (
        AppLocalizationsZhHans(),
        '已接受的旁白录音、Focus 声底和打包媒体',
        '0.05–8',
        '2 MiB',
        '键盘焦点和光标',
      ),
    ]) {
      final guides = appHelpGuides(copy);
      List<String> paragraphs(String articleId, String sectionId) => guides
          .singleWhere((article) => article.id == articleId)
          .sections
          .singleWhere((section) => section.id == sectionId)
          .blocks
          .map((block) => block.text)
          .toList();
      final bedtime = paragraphs('app-reminders', 'bedtime-cues');
      expect(bedtime.first, contains(copy.reminderBedtime));
      expect(bedtime.first, contains(copy.reminderPreviewTone));
      expect(bedtime.first, isNot(contains(copy.reminderChime)));
      expect(bedtime.first, isNot(contains(copy.reminderBell)));
      final chooserHelp = bedtime[1];
      for (final required in [
        duration,
        units,
        exclusion,
        if (copy.localeName == 'zh_Hans') 'WAV、MP3、FLAC、M4A' else 'WAV, MP3, FLAC, M4A',
        'OGG',
      ]) {
        expect(chooserHelp, contains(required));
        expect(copy.reminderLibraryToneHelp, contains(required));
      }
      expect(chooserHelp, contains('Apple'));
      expect(chooserHelp, contains('Linux'));
      expect(chooserHelp, contains('Windows'));
      expect(
        paragraphs('app-create', 'timeline'),
        anyElement(contains(keyboard)),
      );
    }
  });
  test('Native language help describes localized Android notifications', () {
    expect(AppLocalizationsEn().regularLanguageHelp,
        contains('Your own text stays unchanged.'));
    expect(AppLocalizationsEs().regularLanguageHelp,
        contains('Tus propios textos no cambian.'));
    expect(AppLocalizationsPtBr().regularLanguageHelp,
        contains('Seus próprios textos não mudam.'));
  });
  const dynamicGuides = {'app-quick-play', 'app-preview-updates', 'app-windows-setup-updates'};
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
              .where((article) => !dynamicGuides.contains(article.id))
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
        if (dynamicGuides.contains(en.id)) {
          continue;
        }
        expect(localized.title, isNot(en.title), reason: en.id);
        expect(
          registry[en.id]!.sections.keys,
          unorderedEquals(en.sections.where((section) => !const {
            'timeline-sounds', 'play-favorites', 'linked-timeline', 'tv-navigation',
            'custom-function-templates', 'focus-journey-templates', 'quick-play-levels', 'audio-source-choices',
          }.contains(section.id)).map((section) => section.id)),
        );
        for (var i = 0; i < en.sections.length; i++) {
          final original = en.sections[i];
          final section = localized.sections[i];
          if (original.id == 'quick-play-levels') {
            expect(section.title, variant.copy.quickPlay);
            expect(section.blocks.single.text, variant.copy.helpQuickPlayLevels);
            expect(section.blocks.single.text, isNot(original.blocks.single.text));
            continue;
          }
          if (original.id == 'audio-source-choices') {
            expect(section.title, variant.copy.mixUiSource);
            expect(section.blocks.map((b) => b.text), [
              variant.copy.managedSourceImportHelp,
              variant.copy.localSourceTemporaryHelp,
              variant.copy.timelineBackgroundHelp,
            ]);
            for (var i = 0; i < 3; i++) {
              expect(section.blocks[i].text, isNot(original.blocks[i].text));
            }
            continue;
          }
          if (original.id == 'timeline-sounds') {
            expect(section.title, variant.copy.timelineOptionalSounds);
            expect(section.blocks.map((block) => block.text), [variant.copy.helpTimelineSounds, variant.copy.helpTimelineClock, variant.copy.helpTimelineEndFade]);
            continue;
          }
          if (original.id == 'linked-timeline') {
            expect(section.title, variant.copy.timelineLinkedEditor);
            expect(section.blocks.map((block) => block.text), [variant.copy.helpLinkedTimeline, variant.copy.timelineLinkedHelp, variant.copy.timelineEndFadeHelp]);
            continue;
          }
          if (original.id == 'tv-navigation') {
            expect(section.title, variant.copy.helpTelevisionTitle);
            expect(section.blocks.map((block) => block.text), [
              variant.copy.helpTelevisionNavigation,
              variant.copy.helpTelevisionStorage,
            ]);
            for (var i = 0; i < original.blocks.length; i++) {
              expect(section.blocks[i].text, isNot(original.blocks[i].text));
            }
            continue;
          }
          if (original.id == 'play-favorites') {
            expect(section.title, variant.copy.browseFavorites);
            expect(section.blocks.map((block) => block.text), [variant.copy.helpPlayFavorites, variant.copy.helpQuickPlayFavorites]);
            continue;
          }
          if (original.id == 'custom-function-templates') {
            expect(section.id, original.id);
            expect(section.title, variant.copy.cfShelf);
            expect(section.blocks.single.text, variant.copy.cfHelpTemplates);
            expect(section.blocks.single.text, isNot(original.blocks.single.text));
            continue;
          }
          if (original.id == 'focus-journey-templates') {
            expect(section.id, original.id);
            expect(section.title, variant.copy.fjJourneysTitle);
            expect(section.blocks.map((b) => b.text), [
              variant.copy.fjHelpTemplates,
              variant.copy.fjPreparationBedHelp,
              variant.copy.fjPreparationFileHelp,
              variant.copy.timelineBackgroundHelp,
              variant.copy.helpTimelineSounds,
              '${variant.copy.fjBackground}: ${variant.copy.quickSweepingPinkNoise}, ${variant.copy.quickRainField}, ${variant.copy.quickOceanField}, ${variant.copy.quickSeaField}.',
              variant.copy.timelineEndFadeHelp,
            ]);
            for (var i = 0; i < 5; i++) {
              expect(section.blocks[i].text, isNot(original.blocks[i].text));
              expect(section.blocks[i].text, isNot(contains('{{')));
            }
            continue;
          }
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
        expect(visualizer.blocks.length, 3);
        expect(visualizer.blocks[1].text, contains('Original MilkDrop'));
        expect(visualizer.blocks.last.text, contains(
          variant.copy.labsVisualSourceFlow.split(' (').first,
        ));
        expect(visualizer.blocks.last.text, contains(
          variant.copy.labsVisualSourceMeasured.split(' (').first,
        ));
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


    test('saved work and Personal Function help is paired in ${variant.locale}', () {
      final guides = appHelpGuides(variant.copy);
      List<String> paragraphs(String articleId, String sectionId) => guides
          .singleWhere((article) => article.id == articleId)
          .sections.singleWhere((section) => section.id == sectionId)
          .blocks.map((block) => block.text).toList();
      final expected = tag == 'es'
          ? (
              timeline: 'Deja sin nombre un bloque nuevo de la línea de tiempo para asignarle el siguiente número de bloque disponible, o escribe tu propio nombre. Desde la Biblioteca, reemplaza una base de fondo en toda la línea de tiempo de trabajo de una sola vez. Restablece solo la línea de tiempo de trabajo para empezar de nuevo sin borrar sesiones guardadas, bloques reutilizables ni grabaciones.',
              voice: 'Al completar una Función personal compatible creada a partir de una plantilla de grabación, la app puede marcar como aprendida la función en la que se basa. Esto también funciona con una Función personal guardada completa; no cuenta como una reproducción de la grabación oficial.',
            )
          : (
              timeline: 'Deixe um novo bloco da linha do tempo sem nome para receber o próximo número de bloco disponível, ou digite um nome próprio. Na Biblioteca, substitua uma base de fundo em toda a linha do tempo de trabalho de uma só vez. Redefina apenas a linha do tempo de trabalho para recomeçar sem apagar sessões salvas, blocos reutilizáveis ou gravações.',
              voice: 'Ao concluir uma Função pessoal compatível criada a partir de um modelo de gravação, o app pode marcar como aprendida a função na qual ela se baseia. Isso também funciona com uma Função pessoal salva completa; não conta como reprodução da gravação oficial.',
            );
      expect(paragraphs('app-create', 'timeline').reversed.skip(1).first, expected.timeline);
      expect(paragraphs('app-create', 'timeline').last, contains(tag == 'es' ? 'Activa Recordatorio' : 'Ative Lembrete'));
      expect(paragraphs('app-voices', 'voice-takes').last, expected.voice);
    });

    test('backup guide mirrors destination-first labels in ${variant.locale}', () {
      final backup = appHelpGuides(variant.copy).singleWhere((article) => article.id == AppHelpTopic.appBackup.id);
      final text = backup.sections.single.blocks.map((block) => block.text).join(' ');
      for (final label in [variant.copy.backupPrepare, variant.copy.backupChooseDestination, variant.copy.backupAllPortable, variant.copy.myMorning, variant.copy.recAffirmations]) {
        expect(text, contains(label));
      }
    });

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
  testWidgets('switching Help locale hides the previous document until ready', (tester) async {
    final pendingPortuguese = Completer<String>();
    Future<void> open(Locale locale) async {
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: ListeningHelpPage(
          load: () async => ListeningHelp.parse(bundled),
          loadReference: (tag) => tag == 'pt-BR'
              ? pendingPortuguese.future
              : Future.value(referenceFiles[tag]!),
        ),
      ));
      await tester.pump();
    }
    await open(const Locale('es'));
    await tester.pumpAndSettle();
    expect(find.text('Empieza aquí en la app'), findsOneWidget);
    await open(const Locale('pt', 'BR'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Empieza aquí en la app'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pendingPortuguese.complete(referenceFiles['pt-BR']!);
    await tester.pumpAndSettle();
    expect(find.text('Empieza aquí en la app'), findsNothing);
    expect(find.text('Comece aqui no app'), findsOneWidget);
  });

}
