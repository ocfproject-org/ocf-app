// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/quick_play.dart';

void main() {
  final asset = File('assets/help/listening-help.json');

  for (final (locale, label, result) in [
    (
      const Locale('en'),
      'Search listening help',
      'Choose when playback stops',
    ),
    (
      const Locale('es'),
      'Buscar en la ayuda',
      'Elige cuándo se detiene la reproducción',
    ),
    (
      const Locale('pt', 'BR'),
      'Pesquisar na ajuda',
      'Escolha quando a reprodução termina',
    ),
  ]) {
    testWidgets('Help search has one localized editable name: $locale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: ListeningHelpPage(
              load: () async => ListeningHelp.parse(asset.readAsStringSync()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        final editable = find.descendant(
          of: field,
          matching: find.byType(EditableText),
        );
        final named = find.bySemanticsLabel(label, skipOffstage: false);
        final matches = find.widgetWithText(ListTile, result);
        data() => tester.getSemantics(editable).getSemanticsData();
        expect(find.text(label), findsOneWidget);
        expect(data().label, label);
        expect(data().value, isEmpty);
        expect(data().flagsCollection.isTextField, isTrue);
        expect(named, findsOneWidget);
        await tester.tap(field);
        await tester.pumpAndSettle();
        expect(data().label, label);
        expect(data().hasAction(SemanticsAction.setText), isTrue);
        await tester.enterText(field, result);
        await tester.pumpAndSettle();
        expect(data().label, label);
        expect(data().value, result);
        expect(named, findsOneWidget);
        expect(matches, findsWidgets);
        await tester.enterText(field, '');
        await tester.pumpAndSettle();
        expect(data().label, label);
        expect(data().value, isEmpty);
        expect(named, findsOneWidget);
        expect(matches, findsNothing);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('provisional language help appears only for admitted builds', (
    tester,
  ) async {
    final help = ListeningHelp.parse(asset.readAsStringSync());
    await tester.pumpWidget(
      MaterialApp(
        home: ListeningHelpPage(load: () async => help),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('App language'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: ListeningHelpPage(
          key: const ValueKey('marked'),
          load: () async => help,
          regularLocaleAvailable: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('App language'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Official recordings remain in their original language.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('built-in playback and reminder messages'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Quick Play opens its offline guide without losing setup', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QuickPlayPage(
          media: const [],
          focusPicker: (_) => const SizedBox.shrink(),
          pickExternalAudio: () async => null,
        ),
      ),
    );
    await tester.tap(find.text('Until stopped'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Help: Quick Play'));
    await tester.pumpAndSettle();
    expect(find.text('Choose audio and a background'), findsOneWidget);
    expect(
      find.textContaining('does not create a saved session'),
      findsOneWidget,
    );
    final screenshot = find.byWidgetPredicate((w) =>
        w is Image && (w.semanticLabel?.contains('source audio level 100%') ?? false));
    await tester.scrollUntilVisible(screenshot, 180);
    expect(screenshot, findsOneWidget);
    expect(find.textContaining('clock time stays fixed'), findsOneWidget);
    final custom = find.byWidgetPredicate((w) =>
        w is Image && (w.semanticLabel?.contains('external custom background file') ?? false));
    await tester.scrollUntilVisible(custom, 180);
    expect(custom, findsOneWidget);
    await tester.tap(find.byTooltip('Back to previous help page'));
    await tester.pumpAndSettle();
    expect(find.text('Until stopped'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Hours'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('help pages name their Back buttons and retain search', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final help = ListeningHelp.parse(asset.readAsStringSync());
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => ListeningHelpPage(load: () async => help),
                  ),
                ),
                child: const Text('Open listening help'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open listening help'));
      await tester.pumpAndSettle();

      void expectBack(String label) {
        final back = find.bySemanticsLabel(label);
        expect(back, findsOneWidget);
        expect(
          tester
              .getSemantics(back)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
      }

      expectBack('Back to Settings');
      await tester.enterText(find.byType(TextField), 'invisible');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Energy Ball'));
      await tester.pumpAndSettle();
      expectBack('Back to previous help page');
      await tester.tap(find.byTooltip('Back to previous help page'));
      await tester.pumpAndSettle();
      expect(find.text('invisible'), findsOneWidget);
      expect(find.text('Energy Ball'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Open listening help'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  test(
    'exact public snapshot contains the original guide sections and sources',
    () {
      final help = ListeningHelp.parse(asset.readAsStringSync());
      expect(help.source, '5c609991662703d66c94926c52c1affa0eaee374');
      expect(help.articles.map((article) => article.id), [
        'start',
        'how-it-works',
        'glossary',
        'smart-play',
      ]);
      final results = help.search('energy invisible');
      expect(results.single.section.title, 'Energy Ball');
      expect(
        results.single.section.blocks.first.links.any(
          (l) => l.uri.host == 'www.monroeinstitute.org',
        ),
        isTrue,
      );
      final session = Uri.parse(
        'https://ocfproject.org/how-it-works/#what-a-typical-function-session-looks-like',
      );
      expect(help.localDestination(session)?.id, 'how-it-works');
      expect(
        help.localDestination(session.replace(fragment: 'missing')),
        isNull,
      );
      expect(
        help.localDestination(session.replace(host: 'other.example')),
        isNull,
      );
    },
  );

  test('the website Smart Play anchor is precise and searchable offline', () {
    final help = ListeningHelp.parse(asset.readAsStringSync());
    final original = Uri.parse('https://ocfproject.org/listening/#smart-play');
    expect(help.localDestination(original)?.id, 'smart-play');
    expect(help.localDestination(original.removeFragment()), isNull);
    expect(
      help.localDestination(original.replace(fragment: 'common-questions')),
      isNull,
    );
    expect(
      help.search('smart play bookmarks').map((x) => x.section.id),
      contains('smart-play'),
    );
    final changed = jsonDecode(asset.readAsStringSync()) as Map;
    ((changed['pages'] as List).last as Map)['href'] =
        'https://ocfproject.org/listening/#another-section';
    expect(
      () => ListeningHelp.parse(jsonEncode(changed)),
      throwsFormatException,
    );
  });

  testWidgets('Smart Play search prioritizes the native guide', (tester) async {
    final opened = <Uri>[];
    var browse = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ListeningHelpPage(
          load: () async => ListeningHelp.parse(asset.readAsStringSync()),
          open: (uri) async {
            opened.add(uri);
            return true;
          },
          openOfficial: () => browse++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Start here in the app'), findsOneWidget);
    expect(find.text('Smart Play on the website'), findsNothing);
    await tester.enterText(find.byType(TextField), 'remember these choices');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change the guidance for a session'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tap Play with these choices'), findsOneWidget);
    await tester.tap(find.text('Browse official recordings in the app'));
    expect(browse, 1);
    expect(opened, isEmpty);
    final website = find.text('Website Smart Play reference');
    await tester.scrollUntilVisible(website, 550);
    await tester.tap(website);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('This reference describes the website'),
      findsOneWidget,
    );
    expect(opened, isEmpty);
    final original = find.text('Open original on the OCF website');
    await tester.scrollUntilVisible(original, 550);
    await tester.tap(original);
    expect(opened, [Uri.parse('https://ocfproject.org/listening/#smart-play')]);
  });

  test('fails on unsafe links and unsupported document identities', () {
    final json = jsonDecode(asset.readAsStringSync()) as Map;
    final page = (json['pages'] as List).first as Map;
    page['href'] = 'https://untrusted.invalid/start/';
    expect(() => ListeningHelp.parse(jsonEncode(json)), throwsFormatException);
    page['href'] = 'https://ocfproject.org/start/';
    final section = (page['sections'] as List).first as Map;
    final block = (section['blocks'] as List).first as Map;
    block['links'] = [
      {'href': 'javascript:alert(1)', 'label': 'Invalid'},
    ];
    expect(() => ListeningHelp.parse(jsonEncode(json)), throwsFormatException);
  });

  testWidgets('offline search and internal section navigation at large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 620);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final opened = <Uri>[];
    final help = ListeningHelp.parse(asset.readAsStringSync());
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: ListeningHelpPage(
          load: () async => help,
          open: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'invisible');
    await tester.pumpAndSettle();
    final result = find.text('Energy Ball');
    await tester.ensureVisible(result);
    await tester.pumpAndSettle();
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(find.text('Energy Ball'), findsOneWidget);
    expect(opened, isEmpty);
    final reference = find.text('OCF Energy Ball guide');
    await tester.scrollUntilVisible(reference, 160);
    await tester.tap(reference);
    expect(
      opened.single,
      Uri.parse('https://ocfproject.org/functions/OCF-EXP-007/'),
    );
    expect(tester.takeException(), isNull);
  });
}
