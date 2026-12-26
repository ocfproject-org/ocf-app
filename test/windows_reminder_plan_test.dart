// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/windows_reminder_plan.dart';

void main() {
  test('dated queue includes prior night, future daily and one-time dream', () {
    final now = DateTime(2026, 12, 26, 0, 15);
    final dream = now.add(const Duration(days: 29));
    final rules = [
      ReminderRule.bedtime(
        window: BedtimeWindow(
          start: 23 * 60,
          end: 7 * 60,
          interval: 60,
          maxCues: 3,
        ),
        toneId: 'soft-chime',
        enabled: true,
      ),
      ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(7, 0),
        enabled: true,
      ),
      ReminderRule.once(
        id: 'dream',
        at: dream,
        toneId: 'soft-bell',
        enabled: true,
      ),
    ];
    final rows = buildWindowsReminderRequests(rules, now);
    expect(rows.first['action'], 'bedtime');
    expect(
      rows.first['epochMs'],
      DateTime(2026, 12, 26, 1).millisecondsSinceEpoch,
    );
    expect(rows.last['action'], 'dream');
    expect(rows.last['epochMs'], dream.millisecondsSinceEpoch);
    expect(
      rows.every((row) => row.length == 4 && row['tone'] == 'device'),
      isTrue,
    );
    expect(rows.map((r) => r['id']).toSet().length, rows.length);
    expect(
      rows.map((r) => r['epochMs'] as int).toList(),
      orderedEquals(rows.map((r) => r['epochMs'] as int).toList()..sort()),
    );
  });
  test(
    'bounded full planner does not silently drop repeats, preserves dates',
    () {
      final now = DateTime(2026, 12, 26, 8);
      final rules = [
        ReminderRule.hourly(
          id: 'reality',
          window: ReminderWindow.fromMinutes(0, 1440),
          enabled: true,
        ),
        ReminderRule.bedtime(
          window: BedtimeWindow(
            start: 21 * 60,
            end: 7 * 60,
            interval: 30,
            maxCues: 4,
          ),
          toneId: 'soft-bell',
          enabled: true,
        ),
        for (final action in [
          ReminderAction.morning,
          ReminderAction.affirmations,
        ])
          ReminderRule.daily(
            id: action.name,
            action: action,
            clock: ReminderClock(7, 0),
            enabled: true,
          ),
        ReminderRule.once(
          id: 'dream',
          at: now.add(const Duration(days: 29)),
          toneId: 'device',
          enabled: true,
        ),
      ];
      final rows = buildWindowsReminderRequests(rules, now);
      expect(rows.length, lessThanOrEqualTo(windowsReminderRequestLimit));
      expect(rows.where((r) => r['action'] == 'bedtime').length, 72);
      expect(rows.where((r) => r['action'] == 'reality').length, 432);
      expect(rows.where((r) => r['action'] == 'dream').length, 1);
      expect(
        rows.every((r) => (r['epochMs'] as int) > now.millisecondsSinceEpoch),
        isTrue,
      );
      final later = buildWindowsReminderRequests(
        rules,
        now.add(const Duration(minutes: 30)),
      );
      expect(later.first['id'], rows.first['id']);
    },
  );
  test('expired, disabled, custom sound and duplicate handling', () {
    final now = DateTime(2026, 12, 26, 8);
    final past = ReminderRule.once(
      id: 'dream',
      at: now.subtract(const Duration(minutes: 1)),
      toneId: 'device',
      enabled: true,
    );
    final custom = ReminderRule.bedtime(
      window: BedtimeWindow(
        start: 23 * 60,
        end: 7 * 60,
        interval: 60,
        maxCues: 2,
      ),
      toneId: 'clip-1234567890abcdef12345678',
      enabled: true,
    );
    expect(buildWindowsReminderRequests([past], now), isEmpty);
    expect(
      () => buildWindowsReminderRequests([custom], now),
      throwsFormatException,
    );
    expect(
      () => buildWindowsReminderRequests([past, past], now),
      throwsFormatException,
    );
    expect(buildWindowsReminderRequests([], now), isEmpty);
  });
}
