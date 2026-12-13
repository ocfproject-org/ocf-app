// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/reminder_backup_payload.dart';
import 'package:ocf_preview/reminder_backup_review_copy.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/reminder_schedule.dart';

void main() {
  final copy = AppLocalizationsEn();
  final now = DateTime.utc(2026, 12, 13, 18);
  ReminderRule dream(DateTime at, {bool enabled = true}) => ReminderRule.once(
    id: 'dream',
    at: at,
    toneId: 'soft-chime',
    enabled: enabled,
  );

  test(
    'future dream review shows the local representation of the same instant',
    () {
      final instant = DateTime.parse('2026-12-13T21:30:00+02:00');
      final rule = dream(instant);
      final before = rule.toJson();
      final text = reminderRestoreReviewStatus(
        copy,
        rule,
        now: now,
        formatDateTime: (local) {
          expect(local.isUtc, isFalse);
          expect(local.millisecondsSinceEpoch, instant.millisecondsSinceEpoch);
          return local.toIso8601String();
        },
      );
      expect(
        text,
        copy.reminderBackupScheduledAt(instant.toLocal().toIso8601String()),
      );
      expect(rule.toJson(), before);
      expect(
        buildReminderQueue([rule], now).single['epochMs'],
        instant.millisecondsSinceEpoch,
      );
    },
  );

  test(
    'expired enabled dreams keep their opt-in but are never shown as scheduled',
    () {
      final rule = dream(now);
      final roundTrip = ReminderBackupPayload.decode(
        ReminderBackupPayload.create([rule]).encode(),
      ).rules.single;
      expect(roundTrip.enabled, isTrue);
      expect(
        reminderRestoreReviewStatus(
          copy,
          roundTrip,
          now: now,
          formatDateTime: (_) => throw StateError('expired'),
        ),
        copy.reminderBackupExpired,
      );
      expect(buildReminderQueue([roundTrip], now), isEmpty);
    },
  );

  test(
    'disabled one-shot stays off even when its original time is in the future',
    () {
      final rule = dream(now.add(const Duration(hours: 2)), enabled: false);
      expect(
        reminderRestoreReviewStatus(
          copy,
          rule,
          now: now,
          formatDateTime: (_) => throw StateError('off'),
        ),
        copy.reminderBackupDisabled,
      );
      expect(buildReminderQueue([rule], now), isEmpty);
    },
  );
}
