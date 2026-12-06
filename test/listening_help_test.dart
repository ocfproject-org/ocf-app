// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/listening_help.dart';

void main() {
  final asset = File('assets/help/listening-help.json');

  test(
    'exact public snapshot contains the original guide sections and sources',
    () {
      final help = ListeningHelp.parse(asset.readAsStringSync());
      expect(help.source, '5c609991662703d66c94926c52c1affa0eaee374');
      expect(help.articles.map((article) => article.id), [
        'start',
        'how-it-works',
        'glossary',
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
    expect(find.text('Start here'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'invisible');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Energy Ball'));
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
