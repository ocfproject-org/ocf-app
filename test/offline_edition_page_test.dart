// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/offline_edition_content.dart';
import 'package:ocf_preview/offline_editions.dart';
import 'package:ocf_preview/offline_editions_page.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/smart.dart';

void main() {
  testWidgets(
    'whole-edition chooser shows scope without starting any transfer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixtures = OfflineEdition.fromCatalog(
        OfficialAudio.browse(
          File('assets/catalog/catalog.json').readAsBytesSync(),
        ),
      );
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      final root = Directory.systemTemp.createTempSync('ocf-edition-chooser');
      addTearDown(() => root.deleteSync(recursive: true));
      int environmentReads = 0;
      final recent = fixtures.firstWhere((item) => item.version == '0.3.0');
      final content = offlineEditionContent(recent, guides);
      expect(content, isNotNull);
      expect(content!.revision, isNotNull);
      expect(
        content.bytes,
        greaterThan(smartOfflineEstimate('0.3.0')!.totalBytes),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: OfflineEditionsPage(
            root: root,
            packs: fixtures,
            supplementFor: (pack) => offlineEditionContent(pack, guides),
            smartRequired: (pack) => pack.recordings.any(smartEdition),
            environment: () async {
              environmentReads++;
              return (available: 0, validated: false, unmetered: false);
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      expect(find.textContaining('60 original MP3s'), findsOneWidget);
      expect(find.textContaining('Smart Play choices'), findsOneWidget);
      expect(find.text('Download this edition'), findsOneWidget);
      expect(environmentReads, 0);
      final selector = find.byType(DropdownButton<OfflineEdition>);
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('0.2.0').last);
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('59 original MP3s'), findsOneWidget);
      expect(
        find.text('This edition has no supported Smart Play download.'),
        findsOneWidget,
      );
      expect(environmentReads, 0);
    },
  );

  for (final fixture in [
    (
      locale: const Locale('es'),
      title: 'Descargar una edición sin conexión',
      download: 'Descargar esta edición',
      count: '60 MP3 originales',
      failed: 'Conéctate a una red con acceso a internet para continuar.',
    ),
    (
      locale: const Locale('pt', 'BR'),
      title: 'Baixar uma edição offline',
      download: 'Baixar esta edição',
      count: '60 MP3 originais',
      failed: 'Conecte-se a uma rede com acesso à internet para continuar.',
    ),
  ]) {
    testWidgets(
      'draft locale ${fixture.locale} renders edition and network recovery',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(403, 880);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final pack = OfflineEdition.fromCatalog(
          OfficialAudio.browse(
            File('assets/catalog/catalog.json').readAsBytesSync(),
          ),
        ).firstWhere((item) => item.version == '0.3.0');
        final root = Directory.systemTemp.createTempSync('ocf-edition-draft');
        addTearDown(() => root.deleteSync(recursive: true));
        var checks = 0;
        await tester.pumpWidget(
          MaterialApp(
            locale: fixture.locale,
            supportedLocales: const [Locale('es'), Locale('pt', 'BR')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: OfflineEditionsPage(
              root: root,
              packs: [pack],
              supplementFor: (_) => null,
              smartRequired: (_) => false,
              environment: () async {
                checks++;
                return (available: null, validated: false, unmetered: false);
              },
            ),
          ),
        );
        await tester.runAsync(() async {
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
          final button = find.text(fixture.download);
          await tester.ensureVisible(button);
          expect(find.text(fixture.title), findsOneWidget);
          expect(find.text('0.3.0'), findsOneWidget);
          final inventory = tester.widget<Text>(
            find.textContaining(fixture.count),
          );
          expect(inventory.data, matches(RegExp(r'\d+,\d+ (GiB|MiB)')));
          expect(checks, 0);
          await tester.tap(button);
          for (var i = 0; i < 60 && checks == 0; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
          await tester.pump();
        });
        expect(checks, 1);
        expect(find.text(fixture.failed), findsOneWidget);
        expect(root.listSync(), isEmpty);
      },
    );
  }
}
