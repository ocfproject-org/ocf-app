// SPDX-License-Identifier: Apache-2.0
import 'reminder_schedule.dart';

/// Windows owns individual dated notifications, not recurring calendar rules.
/// The product bounds (18 days, up to 24 hourly + 4 bedtime + 2 daily per
/// local day, and one dream) fit this cap, even across a clock change. Do not
/// silently truncate an eligible request. Notifications use the system sound;
/// the Windows UI must disclose that OCF's bundled/custom tones aren't used.
const windowsReminderRequestLimit = 600;
const windowsReminderScheduledDays = 18;
const windowsDreamScheduleDays = 30;

List<Map<String, Object?>> buildWindowsReminderRequests(
  List<ReminderRule> rules,
  DateTime now,
) {
  final ids = <String>{};
  for (final rule in rules) {
    if (rule.id != rule.action.name ||
        !ids.add(rule.id) ||
        ids.length > ReminderAction.values.length) {
      throw const FormatException('Invalid practice reminder rules.');
    }
    if (rule.enabled && isCustomBedtimeSound(rule.toneId)) {
      throw const FormatException(
        'Custom bedtime audio is not supported on Windows.',
      );
    }
  }
  final end = now.add(const Duration(days: windowsReminderScheduledDays));
  final repeated = planReminders(
    rules.where((rule) => rule.cadence != ReminderCadence.once),
    after: now,
    through: end,
  );
  final once = planReminders(
    rules.where((rule) => rule.cadence == ReminderCadence.once),
    after: now,
    through: now.add(const Duration(days: windowsDreamScheduleDays)),
  );
  final occurrences = [...repeated, ...once];

  // Include the prior local night for cues falling after midnight today.
  // DateTime constructors use local calendar arithmetic; skip nonexistent
  // spring-forward minutes, and produce each repeated fall-back minute once.
  final first = now.toLocal();
  final last = end.toLocal();
  final finalDay = DateTime(last.year, last.month, last.day);
  for (final rule in rules.where(
    (r) => r.enabled && r.cadence == ReminderCadence.bedtime,
  )) {
    final window = rule.bedtimeWindow!;
    final duration = (window.end - window.start) % 1440;
    for (
      var day = DateTime(first.year, first.month, first.day - 1);
      !day.isAfter(finalDay);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      for (var n = 1; n <= window.maxCues; n++) {
        final offset = n * window.interval;
        if (offset >= duration) break;
        final total = window.start + offset;
        final minute = total % 1440;
        final target = DateTime(day.year, day.month, day.day + total ~/ 1440);
        final at = DateTime(
          target.year,
          target.month,
          target.day,
          minute ~/ 60,
          minute % 60,
        );
        if (at.year == target.year &&
            at.month == target.month &&
            at.day == target.day &&
            at.hour * 60 + at.minute == minute &&
            at.isAfter(now) &&
            !at.isAfter(end)) {
          occurrences.add(
            ReminderOccurrence(
              ruleId: rule.id,
              action: rule.action,
              at: at,
              toneId: rule.toneId,
            ),
          );
        }
      }
    }
  }
  occurrences.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.action.name.compareTo(b.action.name);
  });
  final seen = <String>{};
  final requests = <Map<String, Object?>>[];
  for (final occurrence in occurrences) {
    final epoch = occurrence.at.millisecondsSinceEpoch;
    final action = occurrence.action.name;
    final id = 'ocf.practice.once.$action.$epoch';
    if (!seen.add(id)) {
      throw const FormatException('Duplicate practice reminder occurrence.');
    }
    requests.add({
      'id': id,
      'action': action,
      'epochMs': epoch,
      'tone': 'device',
    });
  }
  if (requests.length > windowsReminderRequestLimit) {
    throw const FormatException(
      'Too many Windows reminders for the local queue.',
    );
  }
  return requests;
}
