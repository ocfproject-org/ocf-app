// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_references_dialog.dart';
import 'package:ocf_preview/imported_session_removal.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/saved_sessions_page.dart';

void main() {
  testWidgets(
    'Remove imported copy confirms and names the blocks when refused',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 750));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-remove-import-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final shelf = MorningSessionStore(ManagedLibrary(root));
      final session = (await tester.runAsync(
        () => shelf.saveMix('Portable mix', MixDraft()),
      ))!;
      final local = (await tester.runAsync(
        () => shelf.saveMix('Keep this session', MixDraft()),
      ))!;
      var rows = [session, local];
      var attempts = 0;
      var shouldBlock = true;
      String? edit;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => SavedSessionsPage(
              load: () async => rows,
              play: (_) async => fail('Removal must not start playback'),
              edit: (_) async => fail('Do not edit the imported copy'),
              canEdit: (id) async => id == local.id,
              canDelete: (id) async => id == local.id,
              delete: (_) async => fail('Not the local deletion route'),
              canRemoveImported: (id) async => id == session.id,
              removeImported: (id) async {
                expect(id, session.id);
                attempts++;
                if (shouldBlock) {
                  throw ImportedCopyInUse(
                    AudioInUse({}, [
                      (id: local.id, title: local.title, imported: false),
                    ]),
                  );
                }
                rows = [local];
              },
              showImportedBlockers: (title, failure) => showDialog<void>(
                context: context,
                builder: (_) => AudioReferencesDialog(
                  title: title,
                  heading: 'Imported audio is still in use',
                  references: failure.references,
                  editableIds: {local.id},
                  editSession: (id) async => edit = id,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.descendant(
        of: find.byKey(ValueKey(session.id)),
        matching: find.byTooltip('Manage saved session'),
      );
      final remove = find.text('Remove imported copy');
      Future<void> ask() async {
        await tester.tap(menu);
        await tester.pumpAndSettle();
        expect(find.text('Edit session'), findsNothing);
        await tester.tap(remove);
        await tester.pumpAndSettle();
        expect(find.textContaining('The original file'), findsOneWidget);
      }

      await ask();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(attempts, 0);
      await ask();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Remove imported copy'),
      );
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(find.text('Imported audio is still in use'), findsOneWidget);
      final editButton = find.widgetWithText(TextButton, 'Edit');
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();
      expect(edit, local.id);
      expect(find.text(session.title), findsOneWidget);
      shouldBlock = false;
      await ask();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Remove imported copy'),
      );
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text(session.title), findsNothing);
      expect(find.text(local.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
