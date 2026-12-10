// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
}
