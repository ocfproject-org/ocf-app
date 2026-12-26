// SPDX-License-Identifier: Apache-2.0
import 'reminder_schedule.dart';

/// Conservative local OS request budget. Calendar repeats use one request per
/// wall-clock time. Random checks are finite; never promise background refill.
const appleReminderRequestLimit = 60;

/// Builds a native calendar plan from already validated local rules. The
/// payload deliberately excludes custom reality text, backup/media paths and
/// user content. The OS owns delivery after this request is committed.
List<Map<String, Object?>> buildAppleReminderRequests(
  List<ReminderRule> rules,
  List<Map<String, Object?>> events,
  DateTime now,
) {
  final recurring = <Map<String, Object?>>[];
  final once = <Map<String, Object?>>[];
  final random = <Map<String, Object?>>[];
  final ids = <String>{};
  void wall(ReminderRule rule, int minute) {
    recurring.add({
      'id': 'ocf.practice.wall.${rule.action.name}.$minute',
      'action': rule.action.name,
      'minute': minute,
      'tone': rule.toneId ?? 'device',
    });
  }

  for (final rule in rules) {
    if (!ids.add(rule.id) ||
        ids.length > ReminderAction.values.length ||
        rule.id != rule.action.name) {
      throw const FormatException('Invalid practice reminder rules.');
    }
    if (!rule.enabled) continue;
    if (isCustomBedtimeSound(rule.toneId)) {
      throw const FormatException(
        'Custom bedtime audio is not supported here.',
      );
    }
    switch (rule.cadence) {
      case ReminderCadence.daily:
        wall(rule, rule.clock!.minuteOfDay);
      case ReminderCadence.hourly:
        final window = rule.window!;
        for (
          var minute = window.startMinute;
          minute < window.endMinute;
          minute += 60
        ) {
          wall(rule, minute);
        }
      case ReminderCadence.bedtime:
        final window = rule.bedtimeWindow!;
        final duration = (window.end - window.start) % 1440;
        for (var n = 1; n <= window.maxCues; n++) {
          final offset = n * window.interval;
          if (offset >= duration) break;
          wall(rule, (window.start + offset) % 1440);
        }
      case ReminderCadence.once:
        final at = rule.onceAt!.millisecondsSinceEpoch;
        if (at > now.millisecondsSinceEpoch &&
            at <= now.add(const Duration(days: 30)).millisecondsSinceEpoch) {
          once.add({
            'id': 'ocf.practice.once.dream.$at',
            'action': 'dream',
            'epochMs': at,
            'tone': rule.toneId ?? 'device',
          });
        }
      case ReminderCadence.random:
        for (final event in events) {
          final at = event['epochMs'];
          if (event['action'] == 'reality' &&
              at is int &&
              at > now.millisecondsSinceEpoch &&
              at <= now.add(const Duration(days: 18)).millisecondsSinceEpoch) {
            random.add({
              'id': 'ocf.practice.once.reality.$at',
              'action': 'reality',
              'epochMs': at,
              'tone': rule.toneId ?? 'device',
            });
          }
        }
    }
  }
  random.sort((a, b) => (a['epochMs'] as int).compareTo(b['epochMs'] as int));
  final available = appleReminderRequestLimit - recurring.length - once.length;
  if (available < 0) {
    throw const FormatException('Too many repeating reminders.');
  }
  return [...recurring, ...once, ...random.take(available)];
}
