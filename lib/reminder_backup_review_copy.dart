// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'reminder_schedule.dart';

/// Describe what will run, without changing the rule the backup imported.
String reminderRestoreReviewStatus(
  AppLocalizations messages,
  ReminderRule rule, {
  required DateTime now,
  required String Function(DateTime local) formatDateTime,
}) {
  if (!rule.enabled) return messages.reminderBackupDisabled;
  final instant = rule.onceAt;
  if (instant == null) return messages.reminderBackupEnabled;
  if (!instant.isAfter(now)) return messages.reminderBackupExpired;
  return messages.reminderBackupScheduledAt(formatDateTime(instant.toLocal()));
}
