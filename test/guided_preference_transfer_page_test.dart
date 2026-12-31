// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/guided_preference_files.dart';
import 'package:ocf_preview/guided_preference_transfer.dart';
import 'package:ocf_preview/guided_preference_transfer_page.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/visual_guided_pacing.dart';

class _Files implements GuidedPreferenceFiles {
  _Files(this.bundle);
  final GuidedPreferenceBundle bundle;
  int picked = 0, exported = 0;
  @override
  Future<GuidedPreferenceBundle?> pick(String type) async {
    picked++;
    return bundle;
  }

  @override
  Future<bool> export(GuidedPreferenceBundle b, String type) async {
    exported++;
    return true;
  }
}

void main() {
  testWidgets(
    'ordinary transfer review is non-mutating until explicit add; existing choice is unselectable',
    (tester) async {
      final root = Directory.systemTemp.createTempSync(
        'ocf-guide-review-test-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      await tester.runAsync(
        () => GuidedPracticePacingStore(
          root,
          GuidedPracticeScene.energyBall,
        ).save(const GuidedPracticePacing(seconds: 600)),
      );
      final files = _Files(
        GuidedPreferenceBundle.decode(
          jsonEncode({
            'format': 'ocf-guided-preferences',
            'version': 1,
            'preferences': {
              'pacing.energyBall': jsonDecode(
                const GuidedPracticePacing(seconds: 120).encode(),
              ),
              'pacing.rebal': jsonDecode(
                const GuidedPracticePacing(seconds: 120).encode(),
              ),
            },
          }),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GuidedPreferenceTransferPage(
            library: ManagedLibrary(root),
            files: files,
          ),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Review a transfer file'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      for (
        var i = 0;
        i < 50 && find.text('New preference').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(files.picked, 1);
      expect(find.text('Existing preference kept'), findsOneWidget);
      expect(find.text('New preference'), findsOneWidget);
      final boxes = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(boxes.where((b) => b.onChanged == null).single.value, isFalse);
      expect(boxes.where((b) => b.onChanged != null).single.value, isTrue);
      expect(
        File('${root.path}/labs-paced-rebal-v1.json').existsSync(),
        isFalse,
      );
      final add = find.text('Add selected new preferences');
      await tester.ensureVisible(add);
      await tester.runAsync(() async {
        await tester.tap(add);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      for (
        var i = 0;
        i < 60 && find.text('New preferences imported: 1').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text('New preferences imported: 1'), findsOneWidget);
      expect(
        (await tester.runAsync(
          () => GuidedPracticePacingStore(
            root,
            GuidedPracticeScene.energyBall,
          ).load(),
        ))!.seconds,
        600,
      );
      expect(
        (await tester.runAsync(
          () =>
              GuidedPracticePacingStore(root, GuidedPracticeScene.rebal).load(),
        ))!.seconds,
        120,
      );
    },
  );
  testWidgets(
    'Labs transition route only exports, no ordinary import or review button',
    (tester) async {
      final root = Directory.systemTemp.createTempSync(
        'ocf-guide-export-test-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      await tester.runAsync(
        () => GuidedPracticePacingStore(
          root,
          GuidedPracticeScene.energyBall,
        ).save(const GuidedPracticePacing(seconds: 600)),
      );
      final files = _Files(
        GuidedPreferenceBundle.decode(
          '{"format":"ocf-guided-preferences","version":1,"preferences":{}}',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GuidedPreferenceTransferPage(
            library: ManagedLibrary(root),
            files: files,
            exportOnly: true,
          ),
        ),
      );
      expect(find.text('Review a transfer file'), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.text('Export visual preferences'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      for (var i = 0; i < 50 && files.exported == 0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(files.exported, 1);
      expect(files.picked, 0);
    },
  );
}
