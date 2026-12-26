// SPDX-License-Identifier: Apache-2.0
import 'dart:math';

import 'custom_reality_check.dart';

/// Stable, non-content route IDs used by notification payloads.
// Stable validation codes for UI recovery while retaining FormatException.
enum ReminderValidationCode {
  unsupported,
  denied,
  dreamFuture,
  shortWindow,
  randomFit,
  windowAndCap,
}

final class ReminderValidationFailure extends FormatException {
  const ReminderValidationFailure(this.code, String message) : super(message);
  final ReminderValidationCode code;
}

enum ReminderAction { affirmations, morning, reality, dream, bedtime }

enum ReminderCadence { daily, hourly, random, once, bedtime }

/// Built-in, non-personal instructions. Stable IDs cross the Android bridge.
enum RealityCheckType {
  standard(
    'Ask and observe',
    'Am I dreaming? Pause and notice what is happening around you.',
  ),
  fingerThroughPalm(
    'Finger through palm',
    'Gently press one finger against your opposite palm. Does it pass through unexpectedly? Never force it.',
  ),
  stretchFinger(
    'Finger stretch',
    'Lightly tug a finger without bending or forcing it. Does it seem to stretch in an impossible way?',
  ),
  pinchNose(
    'Pinch nose and breathe',
    'Gently pinch your nostrils and try one light breath through your nose. Let go right away. Does air still pass?',
  ),
  readTwice(
    'Read twice',
    'Read a short line. Look away, then reread it. Did anything change?',
  ),
  countFingers(
    'Count your fingers',
    'Look at one hand and count your fingers slowly. Look again. Is anything unusual?',
  ),
  checkTime(
    'Check the time twice',
    'Look at a clock, look away, then check again. Did the time or display change unexpectedly?',
  ),
  simpleMath(
    'Do simple math',
    'Try a simple sum in your head, then check it again. Does the answer stay consistent?',
  ),
  mentalFlight(
    'Imagine floating',
    'With your feet on the ground, imagine floating or flying. Notice what happens. Never actually jump.',
  ),
  checkReflection(
    'Check a reflection',
    'If a mirror is nearby, look away and back. Does anything about the reflection seem off?',
  ),
  personalTotem(
    'Personal totem',
    'Think of your usual reality-check object. Does it look or behave the way you expect?',
  ),
  traceSteps(
    'Trace your steps',
    'Think back a few minutes. What were you doing, and how did you get here?',
  );

  const RealityCheckType(this.label, this.instruction);
  final String label;
  final String instruction;

  static RealityCheckType fromId(Object? id) =>
      values.firstWhere((type) => type.name == id, orElse: () => standard);
}

enum RealityDelivery {
  together,
  shuffleTwo,
  shuffleThree;

  int? get shuffledCount => switch (this) {
    together => null,
    shuffleTwo => 2,
    shuffleThree => 3,
  };
}

/// Selected built-in and device-local custom checks. Existing built-in
/// singles keep their original on-disk and Android wire shape.
class RealitySelection {
  RealitySelection(Iterable<RealityCheckType> types, RealityDelivery delivery)
    : this.withCustom(types.map((type) => type.name), delivery);

  RealitySelection.withCustom(
    Iterable<String> ids,
    this.delivery, {
    Iterable<CustomRealityCheck> catalog = const [],
  }) : ids = List.unmodifiable(ids),
       custom = Map.unmodifiable({
         for (final check in catalog) check.id: check,
       }) {
    if (custom.length != catalog.length ||
        custom.length > CustomRealityCheck.maxCount ||
        this.ids.length != this.ids.toSet().length ||
        this.ids.length < (delivery.shuffledCount ?? 1) ||
        this.ids.any(
          (id) => !presets.containsKey(id) && !custom.containsKey(id),
        )) {
      throw const FormatException('Choose valid, distinct reality checks.');
    }
  }

  factory RealitySelection.fromJson(
    Object? rawTypes,
    Object? rawDelivery, {
    Object? rawCustom,
    required RealityCheckType legacy,
  }) {
    if ((rawTypes == null) != (rawDelivery == null) ||
        (rawTypes != null && rawTypes is! List) ||
        (rawCustom != null && rawCustom is! List)) {
      throw const FormatException('Invalid reality check selection.');
    }
    final ids = rawTypes as List?;
    final catalog = (rawCustom as List?) ?? const [];
    if (catalog.length > CustomRealityCheck.maxCount ||
        (ids != null &&
            (ids.length > presets.length + CustomRealityCheck.maxCount ||
                ids.any((id) => id is! String)))) {
      throw const FormatException('Invalid reality check selection.');
    }
    return RealitySelection.withCustom(
      ids?.cast<String>() ?? [legacy.name],
      rawDelivery == null
          ? RealityDelivery.together
          : _named(RealityDelivery.values, rawDelivery),
      catalog: catalog.map(CustomRealityCheck.fromJson),
    );
  }

  static final presets = {
    for (final type in RealityCheckType.values) type.name: type,
  };
  final List<String> ids;
  final Map<String, CustomRealityCheck> custom;
  final RealityDelivery delivery;

  List<RealityCheckType> get types => [
    for (final id in ids)
      if (presets[id] case final type?) type,
  ];
  RealityCheckType get legacy => types.firstOrNull ?? RealityCheckType.standard;
  String label(String id) => custom[id]?.title ?? presets[id]!.label;

  String expandedPreview(Iterable<String> shown) {
    final items = shown.toList();
    if (items.length == 1) {
      final id = items.single;
      return custom[id]?.prompt ?? presets[id]!.instruction;
    }
    return items
        .map((id) {
          final check = custom[id];
          return check == null ? label(id) : '${check.title}: ${check.prompt}';
        })
        .join(' • ');
  }

  static String expandedText(List<RealityCheckType> shown) => RealitySelection(
    shown,
    RealityDelivery.together,
  ).expandedPreview(shown.map((type) => type.name));

  /// Native desktop/Apple notifications keep personal text in the app.
  /// A tap may draw a distinct subset without modifying the saved selection.
  RealitySelection forReminderTap([Random? random]) {
    final count = delivery.shuffledCount;
    if (count == null) return this;
    final shown = [...ids]..shuffle(random ?? Random());
    return RealitySelection.withCustom(
      shown.take(count),
      RealityDelivery.together,
      catalog: custom.values,
    );
  }

  Map<String, Object?> get wire => {
    if (ids.length > 1 || custom.containsKey(ids.single)) ...{
      'realityTypes': ids,
      'realityDelivery': delivery.name,
    },
  };

  Map<String, Object?> get localWire => {
    ...wire,
    if (custom.isNotEmpty)
      'customRealityChecks': custom.values
          .map((item) => item.toJson())
          .toList(),
  };
}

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
      throw const ReminderValidationFailure(
        ReminderValidationCode.shortWindow,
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
bool isCustomBedtimeSound(String? id) =>
    id != null && RegExp(r'^clip-[0-9a-f]{24}$').hasMatch(id);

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
    this.bedtimeWindow,
    this.toneId,
    this.realityType = RealityCheckType.standard,
    this.realitySelection,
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
    RealityCheckType realityType = RealityCheckType.standard,
    RealitySelection? realitySelection,
  }) => ReminderRule._(
    id: id,
    enabled: enabled,
    action: ReminderAction.reality,
    cadence: ReminderCadence.hourly,
    window: window,
    toneId: toneId,
    realityType: realitySelection?.legacy ?? realityType,
    realitySelection: realitySelection,
  );

  factory ReminderRule.random({
    required String id,
    required ReminderWindow window,
    required int checksPerDay,
    bool enabled = false,
    String? toneId,
    RealityCheckType realityType = RealityCheckType.standard,
    RealitySelection? realitySelection,
  }) {
    if (checksPerDay < 1 ||
        checksPerDay > 12 ||
        checksPerDay > window.length ~/ ReminderWindow.minimumGapMinutes) {
      throw const ReminderValidationFailure(
        ReminderValidationCode.randomFit,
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
      realityType: realitySelection?.legacy ?? realityType,
      realitySelection: realitySelection,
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

  factory ReminderRule.bedtime({
    required BedtimeWindow window,
    required String toneId,
    bool enabled = false,
    RealityCheckType realityType = RealityCheckType.standard,
  }) {
    if (!const {'soft-bell', 'soft-chime'}.contains(toneId) &&
        !isCustomBedtimeSound(toneId)) {
      throw const FormatException('Choose a gentle bedtime tone.');
    }
    return ReminderRule._(
      id: 'bedtime',
      enabled: enabled,
      action: ReminderAction.bedtime,
      cadence: ReminderCadence.bedtime,
      toneId: toneId,
      bedtimeWindow: window,
      realityType: realityType,
    );
  }

  factory ReminderRule.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final enabled = json['enabled'];
    final rawTone = json['toneId'];
    final rawRealityType = json['realityType'];
    final hasSelection =
        json.containsKey('realityTypes') ||
        json.containsKey('realityDelivery') ||
        json.containsKey('customRealityChecks');
    final cadence = _named(ReminderCadence.values, json['cadence']);
    final action = _named(ReminderAction.values, json['action']);
    if (json['schema'] != 1 ||
        id is! String ||
        enabled is! bool ||
        (rawTone != null && rawTone is! String) ||
        (json.containsKey('realityType') &&
            (rawRealityType is! String ||
                (action != ReminderAction.reality &&
                    action != ReminderAction.bedtime)))) {
      throw const FormatException('Invalid reminder.');
    }
    if (hasSelection && action != ReminderAction.reality) {
      throw const FormatException(
        'Multiple checks require a daytime reality reminder.',
      );
    }
    final selection = hasSelection
        ? RealitySelection.fromJson(
            json['realityTypes'],
            json['realityDelivery'],
            rawCustom: json['customRealityChecks'],
            legacy: RealityCheckType.fromId(rawRealityType),
          )
        : null;
    if (selection != null &&
        selection.legacy != RealityCheckType.fromId(rawRealityType)) {
      throw const FormatException('Inconsistent first reality check.');
    }
    final tone = rawTone as String?;
    final expectedFields = <String>{
      'schema',
      'id',
      'enabled',
      'action',
      'cadence',
      if (tone != null) 'toneId',
      if (rawRealityType != null) 'realityType',
      if (json.containsKey('realityTypes')) 'realityTypes',
      if (json.containsKey('realityDelivery')) 'realityDelivery',
      if (json.containsKey('customRealityChecks')) 'customRealityChecks',
      if (cadence == ReminderCadence.daily) 'minuteOfDay',
      if (cadence == ReminderCadence.once) 'onceEpochMs',
      if (cadence == ReminderCadence.hourly ||
          cadence == ReminderCadence.random) ...[
        'startMinute',
        'endMinute',
      ],
      if (cadence == ReminderCadence.random) 'checksPerDay',
      if (cadence == ReminderCadence.bedtime) ...{
        'startMinute',
        'endMinute',
        'intervalMinutes',
        'maxPerNight',
      },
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
        realityType: RealityCheckType.fromId(rawRealityType),
        realitySelection: selection,
      ),
      ReminderCadence.random => ReminderRule.random(
        id: id,
        window: readWindow(),
        checksPerDay: requiredInt('checksPerDay'),
        enabled: enabled,
        toneId: tone,
        realityType: RealityCheckType.fromId(rawRealityType),
        realitySelection: selection,
      ),
      ReminderCadence.bedtime when tone != null && id == 'bedtime' =>
        ReminderRule.bedtime(
          window: BedtimeWindow(
            start: requiredInt('startMinute'),
            end: requiredInt('endMinute'),
            interval: requiredInt('intervalMinutes'),
            maxCues: requiredInt('maxPerNight'),
          ),
          enabled: enabled,
          toneId: tone,
          realityType: RealityCheckType.fromId(rawRealityType),
        ),
      ReminderCadence.bedtime => throw const FormatException(
        'Invalid bedtime cue.',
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
  final BedtimeWindow? bedtimeWindow;
  final String? toneId;
  final RealityCheckType realityType;
  final RealitySelection? realitySelection;

  Map<String, Object?> toJson() => {
    'schema': 1,
    'id': id,
    'enabled': enabled,
    'action': action.name,
    'cadence': cadence.name,
    if (toneId != null) 'toneId': toneId,
    if ((action == ReminderAction.reality ||
            action == ReminderAction.bedtime) &&
        realityType != RealityCheckType.standard)
      'realityType': realityType.name,
    if (realitySelection case final selection?) ...selection.localWire,
    if (clock != null) 'minuteOfDay': clock!.minuteOfDay,
    if (window != null) ...{
      'startMinute': window!.startMinute,
      'endMinute': window!.endMinute,
    },
    if (checksPerDay != null) 'checksPerDay': checksPerDay,
    if (onceAt != null) 'onceEpochMs': onceAt!.millisecondsSinceEpoch,
    if (bedtimeWindow case final window?) ...{
      'startMinute': window.start,
      'endMinute': window.end,
      'intervalMinutes': window.interval,
      'maxPerNight': window.maxCues,
    },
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
    this.realityType = RealityCheckType.standard,
    this.realitySelection,
  });

  final String ruleId;
  final ReminderAction action;
  final DateTime at;
  final String? toneId;
  final RealityCheckType realityType;
  final RealitySelection? realitySelection;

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
    // Android alone builds and owns this bounded queue.
    if (!rule.enabled || rule.cadence == ReminderCadence.bedtime) continue;
    void add(DateTime at) {
      if (!at.isAfter(after) || at.isAfter(through)) return;
      occurrences.add(
        ReminderOccurrence(
          ruleId: rule.id,
          action: rule.action,
          at: at,
          toneId: rule.toneId,
          realityType: rule.realityType,
          realitySelection: rule.realitySelection,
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
        ReminderCadence.once || ReminderCadence.bedtime => throw StateError(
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

/// A local clock window, not a detected sleep session.
class BedtimeWindow {
  BedtimeWindow({
    required this.start,
    required this.end,
    required this.interval,
    required this.maxCues,
  }) {
    if (start < 0 ||
        start >= 1440 ||
        end < 0 ||
        end >= 1440 ||
        !const {30, 45, 60, 90, 120, 180}.contains(interval) ||
        maxCues < 1 ||
        maxCues > 4 ||
        (end - start) % 1440 <= interval) {
      throw const ReminderValidationFailure(
        ReminderValidationCode.windowAndCap,
        'Choose a bedtime window longer than the interval, with at most four cues.',
      );
    }
  }
  final int start, end, interval, maxCues;
}
