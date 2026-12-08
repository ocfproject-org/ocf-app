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
      final rows = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      );
      final fixtures = OfflineEdition.fromCatalog([
        for (final row in rows)
          if (row.edition == '0.2.0')
            OfficialAudio.fromJson(row.toJson()..remove('flacEncoding'))
          else
            row,
      ]);
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      final root = Directory.systemTemp.createTempSync('ocf-edition-chooser');
      addTearDown(() => root.deleteSync(recursive: true));
      int environmentReads = 0;
      final recent = fixtures.firstWhere((item) => item.version == '0.3.0');
      final content = offlineEditionContent(
        recent,
        guides,
        format: OfficialRecordingFormat.flac,
      );
      expect(content, isNotNull);
      expect(content!.revision, isNotNull);
      final reuse = SmartOfflineOriginals(recent.recordings);
      expect(reuse.bytes, 4853512559);
      expect(
        recent.recordingBytes(OfficialRecordingFormat.flac) + content.bytes,
        5059750355,
      );
      final row = recent.recordings.firstWhere(smartEdition);
      final data = row.toJson();
      final encoding = data['flacEncoding']! as Map<String, Object?>;
      final different = OfficialAudio.fromJson({
        ...data,
        'flacEncoding': {...encoding, 'sha256': '0' * 64},
      });
      expect(SmartOfflineOriginals([different]).bytes, 0);
      final mp3Content = offlineEditionContent(
        recent,
        guides,
        format: OfficialRecordingFormat.mp3,
      )!;
      expect(mp3Content.revision, isNull);
      expect(
        mp3Content.bytes,
        content.bytes + reuse.bytes - smartOfflineEstimate('0.3.0')!.totalBytes,
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: fixtures,
              preferredFormat: OfficialRecordingFormat.flac,
              supplementFor: (pack, format) =>
                  offlineEditionContent(pack, guides, format: format),
              smartRequired: (pack) => pack.recordings.any(smartEdition),
              environment: () async {
                environmentReads++;
                return (available: 0, validated: false, unmetered: false);
              },
            ),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      expect(
        find.textContaining('60 original recordings (FLAC)'),
        findsOneWidget,
      );
      expect(find.textContaining('Smart Play choices'), findsOneWidget);
      expect(
        find.textContaining('Smart Play and transcripts ·'),
        findsOneWidget,
      );
      expect(find.textContaining('Total package size ·'), findsOneWidget);
      expect(find.text('Download this edition'), findsOneWidget);
      expect(environmentReads, 0);
      Future<void> chooseFormat(String label) async {
        await tester.runAsync(() async {
          final format = find.byType(DropdownButton<OfficialRecordingFormat>);
          await tester.ensureVisible(format);
          await tester.tap(format);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 16));
          }
        });
        await tester.pumpAndSettle();
      }

      await chooseFormat('MP3');
      expect(
        find.textContaining('60 original recordings (MP3) · 3.68 GiB'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Total package size · 3.68 GiB'),
        findsOneWidget,
      );
      expect(
        find.textContaining('No FLAC Smart Play files will be downloaded.'),
        findsOneWidget,
      );
      expect(find.textContaining('Smart Play and transcripts ·'), findsNothing);
      await chooseFormat('FLAC');

      await tester.runAsync(() async {
        final selector = find.byType(DropdownButton<OfflineEdition>);
        await tester.ensureVisible(selector);
        await tester.tap(selector);
        await tester.pumpAndSettle();
        await tester.tap(find.text('0.2.0').last);
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      await tester.pumpAndSettle();
      expect(
        find.textContaining('FLAC is not available for every recording'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Download this edition'),
            )
            .onPressed,
        isNull,
      );
      await chooseFormat('MP3');
      expect(
        find.textContaining('59 original recordings (MP3)'),
        findsOneWidget,
      );
      expect(
        find.text('This edition has no supported Smart Play download.'),
        findsOneWidget,
      );
      expect(environmentReads, 0);
    },
  );

  testWidgets(
    'older local edition can be removed even after leaving the catalog',
    (tester) async {
      final root = Directory.systemTemp.createTempSync(
        'ocf-edition-remove-widget-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final old = OfficialTransfer.editionPath(root, 'audio-0.1.0');
      final recent = OfficialTransfer.editionPath(root, 'audio-0.3.0');
      old.createSync(recursive: true);
      recent.createSync(recursive: true);
      final custom = File('${root.path}/session-timeline.json')
        ..writeAsStringSync('keep');
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: const [],
              supplementFor: (_, _) => null,
              smartRequired: (_) => false,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      });
      expect(find.text('Downloaded editions'), findsOneWidget);
      final remove = find.widgetWithText(
        OutlinedButton,
        'Remove edition 0.1.0?',
      );
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Your custom sessions, templates, voice recordings',
        ),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Remove edition'));
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      await tester.pumpAndSettle();
      expect(remove, findsNothing);
      expect(find.text('Remove edition 0.3.0?'), findsOneWidget);
      expect(old.existsSync(), isFalse);
      expect(recent.existsSync(), isTrue);
      expect(custom.readAsStringSync(), 'keep');
    },
  );

  for (final fixture in [
    (
      locale: const Locale('es'),
      title: 'Descargar una edición sin conexión',
      download: 'Descargar esta edición',
      count: '60 grabaciones originales (MP3)',
      failed: 'Conéctate a una red con acceso a internet para continuar.',
    ),
    (
      locale: const Locale('pt', 'BR'),
      title: 'Baixar uma edição offline',
      download: 'Baixar esta edição',
      count: '60 gravações originais (MP3)',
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
        await tester.runAsync(() async {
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
                supplementFor: (_, _) => null,
                smartRequired: (_) => false,
                environment: () async {
                  checks++;
                  return (available: null, validated: false, unmetered: false);
                },
              ),
            ),
          );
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
