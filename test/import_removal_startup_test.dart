// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';

import 'import_removal_journal_test.dart'
    show InterruptedImportRemoval, keepId, removedId;

void main() {
  final phase = Platform.environment['OCF_IMPORT_REMOVAL_TEST_PHASE'];
  testWidgets(
    'app startup recovers an interrupted ${phase ?? '(isolated)'} removal',
    (tester) async {
      final data = Platform.environment['XDG_DATA_HOME']!;
      final root = Directory('$data/ocf-preview');
      final fixture = InterruptedImportRemoval(root);
      final committed = phase == 'committed';
      await tester.runAsync(() async {
        await fixture.seed(committed: committed, partial: committed);
        await tester.pumpWidget(
          const MaterialApp(
            home: ListeningPage(
              themeMode: ThemeMode.system,
              onThemeChanged: null,
            ),
          ),
        );
        final library = await ManagedLibrary.open();
        expect(library.root.path, await root.resolveSymbolicLinks());
        expect(
          await fixture.settings.morningPins(),
          committed ? [keepId] : [removedId, keepId],
        );
        expect(await fixture.work.exists(), isFalse);
        expect(
          (await library.list()).map((row) => row.title),
          committed ? isEmpty : ['Recovered imported audio'],
        );
        await tester.pump();
      });
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
    skip: phase == null || !Platform.isLinux,
  );
}
