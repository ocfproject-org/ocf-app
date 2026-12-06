// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'portable_store_access.dart';
import 'reminder_schedule.dart';

typedef ReminderCapabilities = ({
  bool supported,
  bool notificationsEnabled,
  bool exactAlarmAllowed,
  bool recurrenceSupported,
  int scheduled,
});
typedef ReminderReceipt = ({
  int scheduled,
  int exactScheduled,
  int inexactFallback,
});

abstract interface class ReminderPlatform {
  Future<ReminderCapabilities> status();
  Future<bool> requestNotifications();
  Future<void> requestExactAlarms();
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  });
  Future<void> cancelAll();
}

class NativeReminderPlatform implements ReminderPlatform {
  const NativeReminderPlatform();
  static const channel = MethodChannel('org.ocfproject.ocf/reminders');

  @override
  Future<ReminderCapabilities> status() async {
    if (Platform.isAndroid) {
      final raw = await channel.invokeMapMethod<String, Object?>('status');
      if (raw != null) {
        return (
          supported: raw['supported'] == true,
          notificationsEnabled: raw['notificationsEnabled'] == true,
          exactAlarmAllowed: raw['exactAlarmAllowed'] == true,
          recurrenceSupported: raw['recurrenceSupported'] == true,
          scheduled: (raw['scheduled'] as num?)?.toInt() ?? 0,
        );
      }
    }
    return (
      supported: false,
      notificationsEnabled: false,
      exactAlarmAllowed: false,
      recurrenceSupported: false,
      scheduled: 0,
    );
  }

  @override
  Future<bool> requestNotifications() async =>
      await channel.invokeMethod<bool>('requestNotifications') ?? false;

  @override
  Future<void> requestExactAlarms() =>
      channel.invokeMethod<void>('requestExactAlarms');

  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async {
    final raw = await channel.invokeMapMethod<String, Object?>(
      'replaceSchedule',
      {
        'events': events,
        'rules': [for (final rule in rules) rule.toJson()],
      },
    );
    if (raw == null || raw['notificationsEnabled'] != true) {
      throw const FormatException('Notifications are not available.');
    }
    return (
      scheduled: (raw['scheduled'] as num?)?.toInt() ?? 0,
      exactScheduled: (raw['exactScheduled'] as num?)?.toInt() ?? 0,
      inexactFallback: (raw['inexactFallback'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<void> cancelAll() => channel.invokeMethod<void>('cancelAll');

  static const restoreReviewAction = 'restore-review';

  static Future<void> postRestoreReviewReady() =>
      channel.invokeMethod<void>('postRestoreReviewReady');

  static Future<void> clearRestoreReviewReady() async {
    try {
      await channel.invokeMethod<void>('clearRestoreReviewReady');
    } catch (_) {
      // A missing notification does not prevent reviewing a backup.
    }
  }

  static Future<String?> takeLaunchAction() =>
      channel.invokeMethod<String>('takeLaunchAction');
}

abstract interface class ReminderRulesStore {
  Future<List<ReminderRule>> load();
  Future<void> save(List<ReminderRule> rules);
}

class LocalReminderRules implements ReminderRulesStore {
  const LocalReminderRules(this.root);
  final Directory root;
  File get _file => File('${root.path}/reminders-v1.json');
  static const _maxBytes = 16384;
  static const allowedIds = {'affirmations', 'morning', 'reality', 'dream'};
  static const allowedTones = {'device', 'soft-chime', 'soft-bell'};

  List<ReminderRule> _decode(String text) {
    if (utf8.encode(text).length > _maxBytes) {
      throw const FormatException('Saved reminder settings are too large.');
    }
    final root = jsonDecode(text);
    if (root is! Map<String, Object?> ||
        root.length != 2 ||
        root['schema'] != 1 ||
        root['rules'] is! List) {
      throw const FormatException('Saved reminder settings are invalid.');
    }
    final seen = <String>{};
    final result = <ReminderRule>[];
    for (final value in root['rules'] as List) {
      if (value is! Map<String, Object?>) {
        throw const FormatException('Invalid reminder rule.');
      }
      final rule = ReminderRule.fromJson(value);
      if (!allowedIds.contains(rule.id) ||
          rule.action.name != rule.id ||
          !seen.add(rule.id) ||
          (rule.toneId != null && !allowedTones.contains(rule.toneId))) {
        throw const FormatException('Unsupported reminder setting.');
      }
      result.add(rule);
    }
    return result;
  }

  @override
  Future<List<ReminderRule>> load() => PortableStoreAccess.read(root, () async {
    final type = await FileSystemEntity.type(_file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return const [];
    if (type != FileSystemEntityType.file || await _file.length() > _maxBytes) {
      throw const FormatException('Could not read saved reminder settings.');
    }
    return _decode(await _file.readAsString());
  });

  @override
  Future<void> save(List<ReminderRule> rules) =>
      PortableStoreAccess.write(root, () async {
        final text = jsonEncode({
          'schema': 1,
          'rules': rules.map((rule) => rule.toJson()).toList(),
        });
        _decode(text);
        final temp = await root.createTemp('.ocf-reminders-');
        try {
          final staged = File('${temp.path}/reminders');
          await staged.writeAsString(text, flush: true);
          await staged.rename(_file.path);
        } finally {
          await temp.delete(recursive: true);
        }
      });
}

const reminderScheduledDays = 18;
const dreamScheduleDays = 30;

/// A bounded queue is refreshed on launch and after settings changes. No
/// permissions are requested implicitly by this scheduling helper.
List<Map<String, Object?>> buildReminderQueue(
  List<ReminderRule> rules,
  DateTime now,
) {
  final repeating = planReminders(
    rules.where((rule) => rule.cadence != ReminderCadence.once),
    after: now,
    through: now.add(const Duration(days: reminderScheduledDays)),
  );
  final once = planReminders(
    rules.where((rule) => rule.cadence == ReminderCadence.once),
    after: now,
    through: now.add(const Duration(days: dreamScheduleDays)),
  );
  final events = [...repeating, ...once]..sort((a, b) => a.at.compareTo(b.at));
  return [
    for (final item in events)
      {
        'id': item.occurrenceId,
        'action': item.action.name,
        'epochMs': item.at.millisecondsSinceEpoch,
        'toneId': item.toneId ?? 'device',
        'exact': item.action == ReminderAction.dream,
      },
  ];
}
