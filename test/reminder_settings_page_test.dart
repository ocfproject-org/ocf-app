// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/reminder_schedule.dart';
import 'package:ocf_preview/reminder_settings_page.dart';

class _FakePlatform implements ReminderPlatform {
  bool enabled = false;
  bool grant = true;
  bool failSchedule = false;
  int requests = 0, canceled = 0;
  List<Map<String, Object?>> events = [];

  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: enabled,
    exactAlarmAllowed: false,
    recurrenceSupported: true,
    scheduled: events.length,
  );

  @override
  Future<bool> requestNotifications() async {
    requests++;
    return enabled = grant;
  }

  @override
  Future<void> requestExactAlarms() async {}

  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async {
    if (failSchedule) throw StateError('Synthetic scheduling failure.');
    this.events = events;
    return (scheduled: events.length, exactScheduled: 0, inexactFallback: 0);
  }

  @override
  Future<void> cancelAll() async {
    events = [];
    canceled++;
  }
}

class _MemoryRules implements ReminderRulesStore {
  List<ReminderRule> rules = [];
  @override
  Future<List<ReminderRule>> load() async => rules.toList();
  @override
  Future<void> save(List<ReminderRule> rules) async =>
      this.rules = rules.toList();
}

void main() {
  var now = DateTime(2026, 12, 5, 6);
  test('bounded queue preserves one-shot tone and exact request', () {
    final rules = [
      ReminderRule.daily(
        id: 'affirmations',
        action: ReminderAction.affirmations,
        clock: ReminderClock(9, 0),
        enabled: true,
      ),
      ReminderRule.daily(
        id: 'morning',
        action: ReminderAction.morning,
        clock: ReminderClock(7, 0),
        enabled: true,
      ),
      ReminderRule.hourly(
        id: 'reality',
        window: ReminderWindow.fromMinutes(0, 1440),
        enabled: true,
      ),
      ReminderRule.once(
        id: 'dream',
        at: now.add(const Duration(days: 26)),
        toneId: 'soft-bell',
        enabled: true,
      ),
    ];
    final events = buildReminderQueue(rules, now);
    expect(events.length, lessThan(512));
    expect(events.map((e) => e['id']).toSet(), hasLength(events.length));
    expect(
      events.where((e) => e['action'] == 'dream').single,
      containsPair('toneId', 'soft-bell'),
    );
    expect(
      events.where((e) => e['exact'] == true).single,
      containsPair('action', 'dream'),
    );
    expect(events.where((e) => e['action'] == 'affirmations'), isNotEmpty);
    expect(events.where((e) => e['action'] == 'morning'), isNotEmpty);
    expect(
      buildReminderQueue(
        rules,
        now.add(const Duration(days: 27)),
      ).where((e) => e['action'] == 'dream'),
      isEmpty,
    );
  });

  test('local store writes bounded opt-in rule data and reopens', () async {
    final folder = await Directory.systemTemp.createTemp(
      'ocf-reminders-storage-',
    );
    addTearDown(() => folder.delete(recursive: true));
    final store = LocalReminderRules(folder);
    expect(await store.load(), isEmpty);
    final original = ReminderRule.daily(
      id: 'morning',
      action: ReminderAction.morning,
      clock: ReminderClock(7, 10),
      enabled: true,
    );
    await store.save([original]);
    expect(
      (await LocalReminderRules(folder).load()).single.toJson(),
      original.toJson(),
    );
    final bad = ReminderRule.daily(
      id: 'affirmations',
      action: ReminderAction.morning,
      clock: ReminderClock(2, 0),
      enabled: true,
    );
    await expectLater(store.save([bad]), throwsFormatException);
    expect((await store.load()).single.toJson(), original.toJson());
  });

  testWidgets('opt-in, denied permission, exact action and disable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = _MemoryRules();
    final bridge = _FakePlatform()..grant = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ReminderSettingsPage(
          store: store,
          platform: bridge,
          now: () => now,
        ),
      ),
    );
    Future<void> settleIo() async {
      await tester.pumpAndSettle();
    }

    await settleIo();
    expect(bridge.requests, 0);
    expect(bridge.events, isEmpty);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Daily My Morning reminder'),
          )
          .value,
      isFalse,
    );

    await tester.tap(find.text('Daily My Morning reminder'));
    await tester.pumpAndSettle();
    Future<void> save() async {
      await tester.scrollUntilVisible(find.text('Save reminders'), 220);
      await tester.tap(find.text('Save reminders'));
      await settleIo();
    }

    await save();
    expect(bridge.requests, 1);
    expect(bridge.events, isEmpty);
    expect(await store.load(), isEmpty);
    bridge.grant = true;
    await save();
    expect(bridge.requests, 2);
    expect(bridge.events.map((e) => e['action']).toSet(), {'morning'});
    expect(
      (await store.load()).where((rule) => rule.enabled).single.action,
      ReminderAction.morning,
    );
    await tester.scrollUntilVisible(
      find.text('Daily My Morning reminder'),
      -220,
    );
    await tester.tap(find.text('Daily My Morning reminder'));
    await tester.pumpAndSettle();
    await save();
    expect(bridge.canceled, 1);
    expect(bridge.events, isEmpty);
    expect((await store.load()).where((rule) => rule.enabled), isEmpty);
  });
}
