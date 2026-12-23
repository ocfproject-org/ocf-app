// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';

void main() {
  const titles = {
    AppHelpTopic.listen: 'Start here in the app',
    AppHelpTopic.player: 'Playback and timers',
    AppHelpTopic.quickPlay: 'Quick Play',
    AppHelpTopic.previewUpdates: 'App updates',
    AppHelpTopic.smartPlay: 'Use Smart Play in the app',
    AppHelpTopic.offline: 'Keep a recording for offline listening',
    AppHelpTopic.stereo: 'Check your headphones',
    AppHelpTopic.library: 'Manage your Library',
    AppHelpTopic.trim: 'Trim audio without editing the original',
    AppHelpTopic.create: 'Make a custom session',
    AppHelpTopic.voices: 'Record and reuse spoken audio',
    AppHelpTopic.practice: 'Use Affirmations and My Morning',
    AppHelpTopic.reminders: 'Set up practice reminders',
    AppHelpTopic.reality: 'Practice a reality check',
    AppHelpTopic.sessionFiles: 'Choose the right session export',
    AppHelpTopic.appBackup: 'Back up or restore app data',
    AppHelpTopic.websiteBackup: 'Bring your website settings into the app',
  };
  testWidgets('all contextual links open the matching offline article', (
    tester,
  ) async {
    expect(titles.keys.toSet(), AppHelpTopic.values.toSet());
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final semantics = tester.ensureSemantics();
    try {
      for (final entry in titles.entries) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              appBar: AppBar(
                title: const Text('App screen'),
                actions: [AppHelpButton(entry.key)],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = 'Help: ${entry.key.label(AppLocalizationsEn())}';
        expect(
          tester
              .getSemantics(find.bySemanticsLabel(label))
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
        expect(find.text('Open original on the OCF website'), findsNothing);
        await tester.tap(find.byTooltip('Back to previous help page'));
        await tester.pumpAndSettle();
        expect(find.text('App screen'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('disabled help stays on the originating screen', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: [
              AppHelpButton(
                AppHelpTopic.trim,
                enabled: false,
                beforeOpen: () => opened = true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Help: trimming audio'));
    await tester.pumpAndSettle();
    expect(opened, isFalse);
    expect(find.text(titles[AppHelpTopic.trim]!), findsNothing);
  });

  for (final draft in [
    (
      locale: const Locale('es'),
      tip: 'Ayuda: recorte de audio',
      title: 'Recorta audio sin modificar el original',
      heading: 'Elige un intervalo y escúchalo',
      back: 'Volver a la página de ayuda anterior',
      fallback:
          'Por ahora, el texto de las guías y la búsqueda están en inglés.',
    ),
    (
      locale: const Locale('pt', 'BR'),
      tip: 'Ajuda: recorte de áudio',
      title: 'Recorte áudio sem alterar o original',
      heading: 'Escolha e ouça um trecho',
      back: 'Voltar para a página de ajuda anterior',
      fallback: 'Por enquanto, o texto dos guias e a pesquisa estão em inglês.',
    ),
  ]) {
    testWidgets(
      'translated help (${draft.locale}) keeps the stable route and all-localized content',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: draft.locale,
            supportedLocales: const [Locale('es'), Locale('pt', 'BR')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              appBar: AppBar(actions: const [AppHelpButton(AppHelpTopic.trim)]),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(draft.tip));
        await tester.pumpAndSettle();
        expect(find.text(draft.title), findsOneWidget);
        expect(find.text(draft.heading), findsOneWidget);
        expect(find.text(titles[AppHelpTopic.trim]!), findsNothing);
        expect(find.text(draft.fallback), findsNothing);
        await tester.tap(find.byTooltip(draft.back));
        await tester.pumpAndSettle();
        expect(find.byTooltip(draft.tip), findsOneWidget);
      },
    );
  }
  for (final locale in const [Locale('en'), Locale('es'), Locale('pt', 'BR')]) {
    testWidgets('Timeline sounds help uses installed locale $locale', (tester) async {
      final copy = await AppLocalizations.delegate.load(locale);
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        home: Scaffold(appBar: AppBar(actions: const [AppHelpButton(AppHelpTopic.create)])),
      ));
      await tester.tap(find.byType(AppHelpButton));
      await tester.pumpAndSettle();
      final title = find.text(copy.timelineOptionalSounds);
      await tester.scrollUntilVisible(title, 220);
      expect(title, findsOneWidget);
      await tester.scrollUntilVisible(find.text(copy.helpTimelineClock), 220);
      expect(find.text(copy.helpTimelineSounds), findsOneWidget);
      expect(find.text(copy.helpTimelineClock), findsOneWidget);
    });
  }

}
