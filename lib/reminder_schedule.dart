// SPDX-License-Identifier: Apache-2.0
import 'dart:math';

/// Stable, non-content route IDs used by notification payloads.
enum ReminderAction { affirmations, morning, reality, dream }

enum ReminderCadence { daily, hourly, random, once }

class ReminderClock {
  ReminderClock(this.hour, this.minute) {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw const FormatException('Choose a valid 24-hour clock time.');
    }
  }

  factory ReminderClock.fromMinuteOfDay(int value) {
    if (value < 0 || value >= 1440) {
      throw const FormatException('Choose a valid minute of the day.');
    }
    return ReminderClock(value ~/ 60, value % 60);
  }

  final int hour;
  final int minute;

  int get minuteOfDay => hour * 60 + minute;
}

/// A daytime window. Outside this window, hourly/random checks are quiet.
/// End is excluded; 1440 denotes midnight at the end of the same day.
class ReminderWindow {
  ReminderWindow(ReminderClock start, ReminderClock end)
    : this.fromMinutes(start.minuteOfDay, end.minuteOfDay);

  ReminderWindow.fromMinutes(this.startMinute, this.endMinute) {
    if (startMinute < 0 ||
        endMinute > 1440 ||
        endMinute - startMinute < minimumGapMinutes) {
      throw const FormatException(
        'Choose a same-day check window at least 15 minutes long.',
      );
    }
  }

  static const minimumGapMinutes = 15;
  final int startMinute;
  final int endMinute;
  int get length => endMinute - startMinute;
}

/// One user-controlled rule. Merely creating or decoding a disabled rule does
/// not plan any alerts. IDs are persistent, non-personal local identifiers.
class ReminderRule {
  ReminderRule._({
    required this.id,
    required this.enabled,
    required this.action,
    required this.cadence,
    this.clock,
    this.window,
    this.checksPerDay,
    this.onceAt,
    this.toneId,
  }) {
    if (!_identifier.hasMatch(id) ||
        (toneId != null && !_identifier.hasMatch(toneId!))) {
      throw const FormatException('Invalid reminder or tone identifier.');
    }
  }

  factory ReminderRule.daily({
    required String id,
    required ReminderAction action,
    required ReminderClock clock,
    bool enabled = false,
    String? toneId,
  }) {
    if (action != ReminderAction.affirmations &&
        action != ReminderAction.morning) {
      throw const FormatException('Daily reminders require a practice page.');
    }
    return ReminderRule._(
      id: id,
      enabled: enabled,
      action: action,
      cadence: ReminderCadence.daily,
      clock: clock,
      toneId: toneId,
    );
  }

  factory ReminderRule.hourly({
    required String id,
    required ReminderWindow window,
    bool enabled = false,
    String? toneId,
  }) => ReminderRule._(
    id: id,
    enabled: enabled,
    action: ReminderAction.reality,
    cadence: ReminderCadence.hourly,
    window: window,
    toneId: toneId,
  );

  factory ReminderRule.random({
    required String id,
    required ReminderWindow window,
    required int checksPerDay,
    bool enabled = false,
    String? toneId,
  }) {
    if (checksPerDay < 1 ||
        checksPerDay > 12 ||
        checksPerDay > window.length ~/ ReminderWindow.minimumGapMinutes) {
      throw const FormatException(
        'Choose 1 to 12 random checks that fit the selected window.',
      );
    }
    return ReminderRule._(
      id: id,
      enabled: enabled,
      action: ReminderAction.reality,
      cadence: ReminderCadence.random,
      window: window,
      checksPerDay: checksPerDay,
      toneId: toneId,
    );
  }

  /// The date and time entered by the user resolve to one instant. A later
  /// timezone change does not shift that instant or repeat the alarm.
  factory ReminderRule.once({
    required String id,
    required DateTime at,
    required String toneId,
    bool enabled = false,
  }) => ReminderRule._(
    id: id,
    enabled: enabled,
    action: ReminderAction.dream,
    cadence: ReminderCadence.once,
    onceAt: at.toLocal(),
    toneId: toneId,
  );

  factory ReminderRule.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final enabled = json['enabled'];
    final rawTone = json['toneId'];
    final cadence = _named(ReminderCadence.values, json['cadence']);
    final action = _named(ReminderAction.values, json['action']);
    if (json['schema'] != 1 ||
        id is! String ||
        enabled is! bool ||
        (rawTone != null && rawTone is! String)) {
      throw const FormatException('Invalid reminder.');
    }
    final tone = rawTone as String?;
    final expectedFields = <String>{
      'schema',
      'id',
      'enabled',
      'action',
      'cadence',
      if (tone != null) 'toneId',
      if (cadence == ReminderCadence.daily) 'minuteOfDay',
      if (cadence == ReminderCadence.once) 'onceEpochMs',
      if (cadence == ReminderCadence.hourly ||
          cadence == ReminderCadence.random) ...[
        'startMinute',
        'endMinute',
      ],
      if (cadence == ReminderCadence.random) 'checksPerDay',
    };
    if (json.length != expectedFields.length ||
        !json.keys.every(expectedFields.contains)) {
      throw const FormatException('Invalid reminder fields.');
    }
    int requiredInt(String key) {
      final value = json[key];
      if (value is! int) throw const FormatException('Invalid reminder time.');
      return value;
    }

    ReminderWindow readWindow() => ReminderWindow.fromMinutes(
      requiredInt('startMinute'),
      requiredInt('endMinute'),
    );
    final rule = switch (cadence) {
      ReminderCadence.daily => ReminderRule.daily(
        id: id,
        action: action,
        clock: ReminderClock.fromMinuteOfDay(requiredInt('minuteOfDay')),
        enabled: enabled,
        toneId: tone,
      ),
      ReminderCadence.hourly => ReminderRule.hourly(
        id: id,
        window: readWindow(),
        enabled: enabled,
        toneId: tone,
      ),
      ReminderCadence.random => ReminderRule.random(
        id: id,
        window: readWindow(),
        checksPerDay: requiredInt('checksPerDay'),
        enabled: enabled,
        toneId: tone,
      ),
      ReminderCadence.once when tone != null => ReminderRule.once(
        id: id,
        at: _epochTime(requiredInt('onceEpochMs')),
        enabled: enabled,
        toneId: tone,
      ),
      ReminderCadence.once => throw const FormatException(
        'Select an alarm tone.',
      ),
    };
    if (rule.action != action) {
      throw const FormatException('Invalid reminder destination.');
    }
    return rule;
  }

  static final _identifier = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  final String id;
  final bool enabled;
  final ReminderAction action;
  final ReminderCadence cadence;
  final ReminderClock? clock;
  final ReminderWindow? window;
  final int? checksPerDay;
  final DateTime? onceAt;
  final String? toneId;

  Map<String, Object?> toJson() => {
    'schema': 1,
    'id': id,
    'enabled': enabled,
    'action': action.name,
    'cadence': cadence.name,
    if (toneId != null) 'toneId': toneId,
    if (clock != null) 'minuteOfDay': clock!.minuteOfDay,
    if (window != null) ...{
      'startMinute': window!.startMinute,
      'endMinute': window!.endMinute,
    },
    if (checksPerDay != null) 'checksPerDay': checksPerDay,
    if (onceAt != null) 'onceEpochMs': onceAt!.millisecondsSinceEpoch,
  };
}

T _named<T extends Enum>(List<T> values, Object? raw) {
  for (final value in values) {
    if (raw == value.name) return value;
  }
  throw const FormatException('Unsupported reminder type or destination.');
}

DateTime _epochTime(int value) {
  if (value < -8640000000000000 || value > 8640000000000000) {
    throw const FormatException('Invalid alarm date.');
  }
  return DateTime.fromMillisecondsSinceEpoch(value);
}

class ReminderOccurrence {
  const ReminderOccurrence({
    required this.ruleId,
    required this.action,
    required this.at,
    required this.toneId,
  });

  final String ruleId;
  final ReminderAction action;
  final DateTime at;
  final String? toneId;

  /// Stable across replans and suitable for cancel/replace reconciliation.
  String get occurrenceId => '$ruleId:${at.millisecondsSinceEpoch}';
}

typedef ReminderRandomForDay = Random Function(
  String ruleId,
  DateTime localDay,
);

/// Plans an exclusive lower and inclusive upper bound, at most 32 days out.
///
/// Daily and hourly/random checks follow the device's local wall clock. A
/// nonexistent spring-forward time is skipped; a repeated fall-back minute
/// is generated once. Changing the system timezone requires replanning
/// recurring rules. Random choices for the same rule and local day do not
/// change when today's earlier times are filtered out of a later replan.
List<ReminderOccurrence> planReminders(
  Iterable<ReminderRule> rules, {
  required DateTime after,
  required DateTime through,
  ReminderRandomForDay? randomForDay,
}) {
  if (!after.isBefore(through) ||
      through.difference(after) > const Duration(days: 32)) {
    throw const FormatException(
      'Choose a forward reminder horizon of at most 32 days.',
    );
  }
  final ids = <String>{};
  final occurrences = <ReminderOccurrence>[];
  final first = after.toLocal();
  final last = through.toLocal();
  final end = DateTime(last.year, last.month, last.day);
  for (final rule in rules) {
    if (!ids.add(rule.id) || ids.length > 100) {
      throw const FormatException(
        'Use at most 100 uniquely named reminder rules.',
      );
    }
    if (!rule.enabled) continue;
    void add(DateTime at) {
      if (!at.isAfter(after) || at.isAfter(through)) return;
      occurrences.add(
        ReminderOccurrence(
          ruleId: rule.id,
          action: rule.action,
          at: at,
          toneId: rule.toneId,
        ),
      );
    }

    if (rule.cadence == ReminderCadence.once) {
      add(rule.onceAt!.toLocal());
      continue;
    }
    for (
      var day = DateTime(first.year, first.month, first.day);
      !day.isAfter(end);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final minutes = switch (rule.cadence) {
        ReminderCadence.daily => [rule.clock!.minuteOfDay],
        ReminderCadence.hourly => _hourly(rule.window!),
        ReminderCadence.random => _randomMinutes(
          rule.window!,
          rule.checksPerDay!,
          (randomForDay ?? _stableRandom)(rule.id, day),
        ),
        ReminderCadence.once => throw StateError(
          'Handled one-time reminders above.',
        ),
      };
      for (final minute in minutes) {
        final at = DateTime(
          day.year,
          day.month,
          day.day,
          minute ~/ 60,
          minute % 60,
        );
        if (at.year == day.year &&
            at.month == day.month &&
            at.day == day.day &&
            at.hour * 60 + at.minute == minute) {
          add(at);
        }
      }
    }
  }

  occurrences.sort((a, b) {
    final order = a.at.compareTo(b.at);
    return order != 0 ? order : a.ruleId.compareTo(b.ruleId);
  });
  final seen = <String>{};
  return List<ReminderOccurrence>.unmodifiable(
    occurrences.where(
      (item) =>
          seen.add('${item.action.name}:${item.at.millisecondsSinceEpoch}'),
    ),
  );
}

Iterable<int> _hourly(ReminderWindow window) sync* {
  for (var time = window.startMinute; time < window.endMinute; time += 60) {
    yield time;
  }
}

Iterable<int> _randomMinutes(
  ReminderWindow window,
  int count,
  Random random,
) sync* {
  // Before each later pick reserve all earlier 15-minute gaps; sorting
  // random positions in the compressed window then restoring those gaps
  // allows varied spacing without bunching adjacent checks.
  final gap = ReminderWindow.minimumGapMinutes - 1;
  final available = window.length - gap * (count - 1);
  final minutes = <int>{};
  for (var j = available - count; j < available; j++) {
    final pick = random.nextInt(j + 1);
    if (!minutes.add(pick)) minutes.add(j);
  }
  final ordered = minutes.toList()..sort();
  for (var i = 0; i < ordered.length; i++) {
    yield window.startMinute + ordered[i] + i * gap;
  }
}

Random _stableRandom(String id, DateTime day) {
  // Avoid String.hashCode: its contract does not promise cross-run stability.
  var seed = (day.year * 10000 + day.month * 100 + day.day) & 0x7fffffff;
  for (final unit in id.codeUnits) {
    seed = (seed * 31 + unit) & 0x7fffffff;
  }
  return _ReminderRandom(seed);
}

/// The default generator stays stable across app upgrades, independent of any
/// future change to Dart's Random(seed) implementation.
class _ReminderRandom implements Random {
  _ReminderRandom(this._state);
  int _state;

  int _next() => _state = (_state * 48271 + 1) % 2147483647;

  @override
  int nextInt(int max) => _next() % max;

  @override
  bool nextBool() => nextInt(2) == 0;

  @override
  double nextDouble() => _next() / 2147483647;
}
