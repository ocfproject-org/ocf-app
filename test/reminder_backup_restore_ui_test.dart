// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/reminder_backup_payload.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/reminder_settings_page.dart';

class _Platform extends NativeReminderPlatform {
  _Platform(this.fallback);
  final bool fallback;
  var replacements = 0;
  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: true,
    // Always report available to prove the result uses the actual receipt.
    exactAlarmAllowed: true,
    recurrenceSupported: true,
    scheduled: replacements,
  );

  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async {
    replacements++;
    expect(events.single['exact'], true);
    expect(rules.single.enabled, true);
    return (
      scheduled: 1,
      exactScheduled: fallback ? 0 : 1,
      inexactFallback: fallback ? 1 : 0,
    );
  }

  @override
  Future<void> requestExactAlarms() async => fail('No permission request');
}

void main() {
  for (final fallback in [false, true]) {
    testWidgets(
      'confirmed reminder restore uses scheduler receipt (fallback=$fallback)',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('ocf-restore-ui-');
        addTearDown(() => root.deleteSync(recursive: true));
        final now = DateTime(2026, 12, 16, 8);
        final payload = ReminderBackupPayload.create([
          ReminderRule.once(
            id: 'dream',
            at: now.add(const Duration(hours: 1)),
            toneId: 'soft-bell',
            enabled: true,
          ),
        ]);
        final file = File('${root.path}/${ReminderBackupPayload.archivePath}');
        file.writeAsBytesSync(payload.encode());
        final platform = _Platform(fallback);
        await tester.binding.setSurfaceSize(const Size(430, 1500));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        Future<void> flushIo() async {
          for (var turn = 0; turn < 100; turn++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 8)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ReminderSettingsPage(
              store: LocalReminderRules(root),
              platform: platform,
              now: () => now,
            ),
          ),
        );
        await flushIo();
        final review = find.text('Review imported reminders');
        await tester.ensureVisible(review);
        await tester.tap(review);
        await tester.pumpAndSettle();
        expect(platform.replacements, 0);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(platform.replacements, 0);
        expect(file.existsSync(), true);
        await tester.tap(review);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Restore these reminders'));
        await flushIo();
        expect(platform.replacements, 1);
        expect(file.existsSync(), false);
        final warning = find.textContaining('The dream tone may be delayed');
        final success = find.text('Reminders restored.');
        await tester.scrollUntilVisible(fallback ? warning : success, 420);
        expect(warning, fallback ? findsOneWidget : findsNothing);
        expect(success, fallback ? findsNothing : findsOneWidget);
      },
    );
  }
}
