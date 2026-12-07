// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/reminder_schedule.dart';

void main() {
  test('Dart and native expanded labels cover the same bundled checks', () {
    final native = File(
      'android/app/src/main/kotlin/org/ocfproject/ocf/preview/OcfReminderPlan.kt',
    ).readAsStringSync().split('realityLabels = mapOf(')[1].split('    )')[0];
    expect(
      {
        for (final match in RegExp(
          r'"([^"]+)" to "([^"]+)"',
        ).allMatches(native))
          match[1]!: match[2]!,
      },
      {for (final check in RealityCheckType.values) check.name: check.label},
    );
  });

  test('selections round-trip without changing legacy singles or timings', () {
    final window = ReminderWindow.fromMinutes(480, 1260);
    final legacy = ReminderRule.hourly(
      id: 'reality',
      window: window,
      enabled: true,
      realityType: RealityCheckType.readTwice,
    );
    final checks = [
      RealityCheckType.readTwice,
      RealityCheckType.countFingers,
      RealityCheckType.personalTotem,
    ];
    final multi = ReminderRule.hourly(
      id: 'reality',
      window: window,
      enabled: true,
      realitySelection: RealitySelection(checks, RealityDelivery.shuffleThree),
    );
    expect(legacy.toJson(), isNot(contains('realityTypes')));
    expect(
      ReminderRule.fromJson(legacy.toJson()).realityType,
      RealityCheckType.readTwice,
    );
    expect(
      ReminderRule.fromJson(multi.toJson()).realitySelection!.types,
      checks,
    );
    expect(
      ReminderRule.fromJson(multi.toJson()).realitySelection!.delivery,
      RealityDelivery.shuffleThree,
    );
    final after = DateTime(2026, 12, 6), through = DateTime(2026, 12, 7);
    expect(
      planReminders(
        [multi],
        after: after,
        through: through,
      ).map((e) => e.occurrenceId),
      planReminders(
        [legacy],
        after: after,
        through: through,
      ).map((e) => e.occurrenceId),
    );
    for (final bad in [
      {
        'realityTypes': ['readTwice', 'readTwice'],
      },
      {'realityDelivery': 'external'},
      {
        'realityTypes': ['readTwice', 'countFingers'],
      },
      {'realityType': 'standard'},
      {'action': 'bedtime'},
    ]) {
      expect(
        () => ReminderRule.fromJson({...multi.toJson(), ...bad}),
        throwsFormatException,
      );
    }
  });

  test('bedtime validates settings and never emits a Flutter alarm', () {
    final window = BedtimeWindow(
      start: 23 * 60,
      end: 7 * 60,
      interval: 60,
      maxCues: 3,
    );
    final off = ReminderRule.bedtime(window: window, toneId: 'soft-chime');
    expect(off.enabled, isFalse);
    final on = ReminderRule.bedtime(
      window: window,
      enabled: true,
      toneId: 'soft-bell',
      realityType: RealityCheckType.traceSteps,
    );
    final json = on.toJson();
    expect(ReminderRule.fromJson(json).toJson(), json);
    expect(
      planReminders(
        [on],
        after: DateTime(2026, 12, 6),
        through: DateTime(2026, 12, 8),
      ),
      isEmpty,
    );
    for (final field in [
      {'maxPerNight': 5},
      {'intervalMinutes': 15},
      {'endMinute': 23 * 60},
      {'action': 'dream'},
      {'toneId': 'device'},
    ]) {
      expect(
        () => ReminderRule.fromJson({...json, ...field}),
        throwsFormatException,
      );
    }
  });

  test(
    'all reality picker instructions match Android native notification text',
    () {
      final kotlin = File(
        'android/app/src/main/kotlin/org/ocfproject/ocf/preview/OcfReminderPlan.kt',
      ).readAsStringSync();
      final map = kotlin
          .split('realityInstructions = mapOf(')[1]
          .split('    )')[0];
      final native = {
        for (final match in RegExp(r'"([^"]+)" to "([^"]+)"').allMatches(map))
          match[1]!: match[2]!,
      };
      expect(native, {
        for (final check in RealityCheckType.values)
          check.name: check.instruction,
      });
      for (final name in [
        'fingerThroughPalm',
        'stretchFinger',
        'pinchNose',
        'mentalFlight',
        'personalTotem',
      ]) {
        expect(RealityCheckType.fromId(name).name, name);
      }
    },
  );

  final day = DateTime(2026, 12, 5);
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  test(
    'daily reminders are opt-in; enabled rules keep distinct destinations',
    () {
      final rules = [
        ReminderRule.daily(
          id: 'copy',
          action: ReminderAction.affirmations,
          clock: ReminderClock(7, 0),
        ),
        ReminderRule.daily(
          id: 'a',
          action: ReminderAction.affirmations,
          clock: ReminderClock(8, 12),
          enabled: true,
        ),
        ReminderRule.daily(
          id: 'm',
          action: ReminderAction.morning,
          clock: ReminderClock(8, 12),
          enabled: true,
        ),
      ];
      final results = planReminders(rules, after: day, through: at(8, 12));
      expect(results.map((r) => r.action.name), ['affirmations', 'morning']);
      expect(results.map((r) => r.at), everyElement(at(8, 12)));
      expect(results.map((r) => r.occurrenceId).toSet(), hasLength(2));
    },
  );

  test('hourly checks align with the start and never leave the window', () {
    final rule = ReminderRule.hourly(
      id: 'hourly',
      window: ReminderWindow(ReminderClock(10, 30), ReminderClock(14, 30)),
      enabled: true,
    );
    final results = planReminders([rule], after: at(10, 30), through: at(17));
    expect(results.map((r) => r.at), [at(11, 30), at(12, 30), at(13, 30)]);
    expect(results.map((r) => r.action), everyElement(ReminderAction.reality));
  });

  test('random checks are bounded, spaced and replan without redraw', () {
    final rule = ReminderRule.random(
      id: 'random',
      window: ReminderWindow(ReminderClock(9, 12), ReminderClock(20, 13)),
      checksPerDay: 8,
      enabled: true,
    );
    List<DateTime> plan(DateTime after, {ReminderRandomForDay? source}) =>
        planReminders(
          [rule],
          after: after,
          through: at(23),
          randomForDay: source,
        ).map((r) => r.at).toList();
    final all = plan(day);
    expect(all, hasLength(8));
    expect(all.first.isBefore(at(9, 12)), isFalse);
    expect(all.last.isBefore(at(20, 13)), isTrue);
    for (var i = 1; i < all.length; i++) {
      expect(all[i].difference(all[i - 1]).inMinutes, greaterThanOrEqualTo(15));
    }
    expect(plan(all[2]), all.skip(3));
    expect(
      plan(day, source: (_, _) => Random(42)),
      plan(day, source: (_, _) => Random(42)),
    );
    expect(plan(day, source: (_, _) => Random(42)), isNot(all));
  });

  test(
    'one-shot alarms stay one instant with a stable tone and no catch-up',
    () {
      final when = DateTime.utc(2026, 12, 5, 5, 30);
      final alarm = ReminderRule.once(
        id: 'dream-1',
        at: when,
        toneId: 'soft',
        enabled: true,
      );
      final restored = ReminderRule.fromJson(alarm.toJson());
      final result = planReminders(
        [restored],
        after: when.subtract(const Duration(minutes: 1)),
        through: when.add(const Duration(days: 4)),
      ).single;
      expect(result.at.toUtc(), when);
      expect(result.action.name, 'dream');
      expect(result.toneId, 'soft');
      expect(result.occurrenceId, 'dream-1:${when.millisecondsSinceEpoch}');
      expect(
        planReminders(
          [alarm],
          after: when,
          through: when.add(const Duration(hours: 2)),
        ),
        isEmpty,
      );
    },
  );

  test('duplicate action/time is suppressed, with a deterministic winner', () {
    ReminderRule rule(String id) => ReminderRule.daily(
      id: id,
      action: ReminderAction.morning,
      clock: ReminderClock(9, 0),
      enabled: true,
    );
    final schedule = planReminders(
      [rule('z'), rule('a')],
      after: day,
      through: at(10),
    );
    expect(schedule.single.ruleId, 'a');
    expect(
      () => planReminders([rule('a'), rule('a')], after: day, through: at(10)),
      throwsFormatException,
    );
  });

  test(
    'malformed fields, impossible counts and invalid windows are rejected',
    () {
      expect(() => ReminderClock.fromMinuteOfDay(-1), throwsFormatException);
      expect(() => ReminderClock.fromMinuteOfDay(1440), throwsFormatException);
      expect(
        () => ReminderWindow(ReminderClock(21, 0), ReminderClock(7, 0)),
        throwsFormatException,
      );
      final shortWindow = ReminderWindow(
        ReminderClock(9, 0),
        ReminderClock(9, 20),
      );
      expect(
        () =>
            ReminderRule.random(id: 'x', window: shortWindow, checksPerDay: 2),
        throwsFormatException,
      );
      final json = ReminderRule.hourly(id: 'x', window: shortWindow).toJson();
      expect(ReminderRule.fromJson(json).toJson(), json);
      expect(
        () => ReminderRule.fromJson({...json, 'injected': true}),
        throwsFormatException,
      );
      expect(
        () => ReminderRule.fromJson({...json, 'action': 'dream'}),
        throwsFormatException,
      );
      expect(
        () => ReminderRule.fromJson({...json, 'id': '../x'}),
        throwsFormatException,
      );
      expect(
        () => planReminders(
          [],
          after: day,
          through: day.add(const Duration(days: 33)),
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'America/New_York DST: skipped minute omitted, repeated minute only once',
    () {
      if (DateTime(2026, 1, 1).timeZoneOffset != const Duration(hours: -5) ||
          DateTime(2026, 7, 1).timeZoneOffset != const Duration(hours: -4)) {
        return; // This test is also run with TZ=America/New_York explicitly.
      }
      ReminderRule rule(int hour, int minute) => ReminderRule.daily(
        id: 'dst',
        action: ReminderAction.morning,
        clock: ReminderClock(hour, minute),
        enabled: true,
      );
      expect(
        planReminders(
          [rule(2, 30)],
          after: DateTime(2026, 3, 8),
          through: DateTime(2026, 3, 8, 5),
        ),
        isEmpty,
      );
      final occurrence = planReminders(
        [rule(1, 30)],
        after: DateTime(2026, 11, 1),
        through: DateTime(2026, 11, 1, 5),
      ).single;
      expect([occurrence.at.hour, occurrence.at.minute], [1, 30]);
    },
  );
}
