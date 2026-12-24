// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/reminder_platform.dart';

String action(Object? name, Object? location) =>
    'backup-complete:${jsonEncode({'name': name, 'location': location})}';

void main() {
  test('completion action carries exact duplicate name and safe provider', () {
    expect(
      NativeReminderPlatform.backupCompletionFromAction(
        action('OCF-backup (2).ocfbackup', 'Downloads'),
      ),
      (name: 'OCF-backup (2).ocfbackup', location: 'Downloads'),
    );
    expect(
      NativeReminderPlatform.backupCompletionFromAction(
        action('Sessão de manhã.OCFBACKUP', null),
      ),
      (name: 'Sessão de manhã.OCFBACKUP', location: null),
    );
  });

  for (final locale in const [Locale('en'), Locale('es'), Locale('pt', 'BR')]) {
    testWidgets('fresh backup page displays cold completion in $locale', (
      tester,
    ) async {
      final root = Directory.systemTemp.createTempSync('ocf-backup-card-');
      addTearDown(() => root.deleteSync(recursive: true));
      final receipt = NativeReminderPlatform.backupCompletionFromAction(
        action('OCF-backup (2).ocfbackup', 'Downloads'),
      );
      expect(receipt, isNotNull);
      await tester.binding.setSurfaceSize(const Size(430, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: NativeBackupPage(
            root: root,
            lastSaved: receipt,
            onRestored: () async => fail('Completion cannot restore a backup'),
            chooseDestination: (_) async =>
                fail('Completion cannot start a save'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final copy = lookupAppLocalizations(locale);
      expect(
        find.text(copy.backupSavedAt('OCF-backup (2).ocfbackup', 'Downloads')),
        findsOneWidget,
      );
      expect(root.listSync(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('restore, malformed and unbounded actions cannot seed completion', () {
    final invalid = [
      NativeReminderPlatform.restoreReviewAction,
      'backup-complete:',
      'backup-complete:{"name":"x.ocfbackup"}',
      'backup-complete:{"name":"x.ocfbackup","location":null,"uri":"content://private"}',
      action('../x.ocfbackup', 'Downloads'),
      action('folder\\x.ocfbackup', 'Downloads'),
      action('x\n.ocfbackup', 'Downloads'),
      action('x.txt', 'Downloads'),
      action(null, 'Downloads'),
      action('x.ocfbackup', 123),
      action('x.ocfbackup', ' '),
      action('x.ocfbackup', 'bad\u0085label'),
      action('${'a' * 256}.ocfbackup', null),
      action('x.ocfbackup', 'a' * 101),
      'backup-complete:${'a' * 3000}',
    ];
    for (final value in invalid) {
      expect(NativeReminderPlatform.backupCompletionFromAction(value), isNull);
    }
  });
}
