// SPDX-License-Identifier: Apache-2.0
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/apple_reminder_plan.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/reminder_platform.dart';

void main() {
  test(
    'tap shuffle draws a distinct subset without changing saved selection',
    () {
      final saved = RealitySelection([
        RealityCheckType.standard,
        RealityCheckType.readTwice,
        RealityCheckType.traceSteps,
        RealityCheckType.countFingers,
      ], RealityDelivery.shuffleTwo);
      final selected = saved.forReminderTap(Random(7));
      expect(selected.ids.length, 2);
      expect(selected.ids.toSet().length, 2);
      expect(selected.ids.every(saved.ids.contains), isTrue);
      expect(selected.delivery, RealityDelivery.together);
      expect(saved.ids.length, 4);
      expect(saved.delivery, RealityDelivery.shuffleTwo);
    },
  );
  final now = DateTime(2026, 12, 26, 8);
  test('wall repeats retain daily/hourly/night window and strict cap', () {
    final rules = [
      ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(7, 30),
        enabled: true,
      ),
      ReminderRule.hourly(
        id: 'reality',
        window: ReminderWindow.fromMinutes(9 * 60, 12 * 60),
        enabled: true,
      ),
      ReminderRule.bedtime(
        window: BedtimeWindow(
          start: 23 * 60,
          end: 2 * 60,
          interval: 60,
          maxCues: 4,
        ),
        toneId: 'soft-bell',
        enabled: true,
      ),
      ReminderRule.daily(
        id: 'affirmations',
        action: ReminderAction.affirmations,
        clock: ReminderClock(10, 0),
        enabled: false,
      ),
    ];
    final rows = buildAppleReminderRequests(
      rules,
      buildReminderQueue(rules, now),
      now,
    );
    expect(rows.map((row) => row['minute']), [450, 540, 600, 660, 0, 60]);
    expect(rows.map((row) => row['id']).toSet().length, rows.length);
    expect(
      rows.where((r) => r['action'] == 'bedtime').map((r) => r['tone']),
      everyElement('soft-bell'),
    );
    expect(
      rows.every((r) => r.length == 4 && !r.containsKey('epochMs')),
      isTrue,
    );
  });

  test(
    'random queue bounded with one-time dream reserved and no private text',
    () {
      final dream = now.add(const Duration(days: 29));
      final rules = [
        ReminderRule.daily(
          id: 'morning',
          action: ReminderAction.morning,
          clock: ReminderClock(7, 30),
          enabled: true,
        ),
        ReminderRule.random(
          id: 'reality',
          window: ReminderWindow.fromMinutes(8 * 60, 20 * 60),
          checksPerDay: 12,
          enabled: true,
        ),
        ReminderRule.once(
          id: 'dream',
          at: dream,
          toneId: 'soft-chime',
          enabled: true,
        ),
      ];
      final events = buildReminderQueue(rules, now);
      final rows = buildAppleReminderRequests(rules, events, now);
      expect(rows.length, appleReminderRequestLimit);
      expect(rows[1]['epochMs'], dream.millisecondsSinceEpoch);
      expect(rows.where((r) => r['action'] == 'reality').length, 58);
      final epochs = rows.skip(2).map((r) => r['epochMs'] as int);
      expect(epochs, orderedEquals(epochs.toList()..sort()));
      expect(rows.every((r) => r.length == 4), isTrue);
    },
  );

  test('unsupported custom sound and duplicate rule fail closed', () {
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
    expect(
      () => buildAppleReminderRequests([custom], [], now),
      throwsFormatException,
    );
    final daily = ReminderRule.daily(
      id: 'morning',
      action: ReminderAction.morning,
      clock: ReminderClock(7, 0),
      enabled: true,
    );
    expect(
      () => buildAppleReminderRequests([daily, daily], [], now),
      throwsFormatException,
    );
  });

  test(
    'no alert or expired one-time request does not produce a native request',
    () {
      final past = ReminderRule.once(
        id: 'dream',
        at: now.subtract(const Duration(minutes: 1)),
        toneId: 'device',
        enabled: true,
      );
      expect(buildAppleReminderRequests([past], [], now), isEmpty);
      expect(buildAppleReminderRequests([], [], now), isEmpty);
    },
  );
}
