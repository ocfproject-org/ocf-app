// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'apple_reminder_plan.dart';
import 'audio_source_roles.dart';
import 'personal_takes.dart';
import 'linux_reminder_scheduler.dart';
import 'media.dart';
import 'portable_store_access.dart';
import 'reminder_schedule.dart';
import 'windows_reminder_plan.dart';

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

enum TonePreviewResult { played, mediaMuted, interrupted }

enum NativeReminderDelivery { android, apple, linux, windows, unsupported }

abstract interface class ReminderPlatform {
  Future<TonePreviewResult> previewGentleTone(String tone);
  Future<ReminderCapabilities> status();
  Future<bool> requestNotifications();
  Future<void> requestExactAlarms();
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  });
  Future<void> cancelAll();
}

abstract interface class BedtimeSoundPlatform {
  Future<String?> pickBedtimeSound(String? keep);
  Future<bool> bedtimeSoundAvailable(String id);
  Future<void> discardBedtimeSound(String id);
}

/// A Library cue is a source for a short, normalized native draft, not a
/// path or dependency persisted in scheduled reminders.
abstract interface class BedtimeLibrarySoundPlatform {
  Future<List<LocalAudio>> bedtimeLibrarySounds();
  Future<String> stageBedtimeLibrarySound(String key, String? keep);
}

bool eligibleBedtimeLibrarySound(
  ManagedLibrary library,
  LocalAudio audio, {
  Set<String> acceptedTakeKeys = const {},
}) =>
    library.isStandalone(audio) &&
    const {
      MediaRole.ambience,
      MediaRole.completeRecording,
    }.contains(audio.role) &&
    !isScriptedTake(audio, acceptedTakeKeys: acceptedTakeKeys) &&
    audio.seconds.isFinite &&
    audio.seconds >= 0.05 &&
    audio.seconds <= 8;

class NativeReminderPlatform
    implements
        ReminderPlatform,
        BedtimeSoundPlatform,
        BedtimeLibrarySoundPlatform {
  const NativeReminderPlatform({this.noticeLocale = 'en', this.reminderRoot});
  final Directory? reminderRoot;
  final String noticeLocale;
  static bool get apple => Platform.isIOS || Platform.isMacOS;
  static bool get linux =>
      Platform.isLinux && LinuxReminderScheduler.isInstalled;
  static bool get windows => Platform.isWindows;
  static bool get available => Platform.isAndroid || apple || linux || windows;
  NativeReminderDelivery get delivery => Platform.isAndroid
      ? NativeReminderDelivery.android
      : apple
      ? NativeReminderDelivery.apple
      : linux
      ? NativeReminderDelivery.linux
      : windows
      ? NativeReminderDelivery.windows
      : NativeReminderDelivery.unsupported;
  Future<LinuxReminderScheduler> _linux() async =>
      LinuxReminderScheduler.forApp(
        reminderRoot ?? (await ManagedLibrary.open()).root,
      );
  static const channel = MethodChannel('org.ocfproject.ocf/reminders');

  /// Separately expose delivery readiness on Linux from the reachable user
  /// manager that can still cancel owned timers when the bus is unavailable.
  Future<bool> linuxDeliveryAvailable() async =>
      delivery == NativeReminderDelivery.linux &&
      await (await _linux()).supported();

  @override
  Future<ReminderCapabilities> status() async {
    if (delivery == NativeReminderDelivery.linux) {
      final current = await (await _linux()).status();
      return (
        supported: current.supported,
        notificationsEnabled: current.enabled,
        exactAlarmAllowed: false,
        recurrenceSupported: true,
        scheduled: current.scheduled,
      );
    }
    if (delivery != NativeReminderDelivery.unsupported) {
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
      delivery == NativeReminderDelivery.linux
      ? (await _linux()).requestNotifications()
      : await channel.invokeMethod<bool>('requestNotifications') ?? false;

  @override
  Future<void> requestExactAlarms() =>
      channel.invokeMethod<void>('requestExactAlarms');

  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async {
    if (delivery == NativeReminderDelivery.linux) {
      final now = DateTime.now();
      final count = await (await _linux()).replace(
        buildAppleReminderRequests(rules, events, now),
        noticeLocale,
        now,
      );
      return (scheduled: count, exactScheduled: 0, inexactFallback: 0);
    }
    final raw = await channel.invokeMapMethod<String, Object?>(
      'replaceSchedule',
      {
        if (delivery == NativeReminderDelivery.apple) ...{
          'requests': buildAppleReminderRequests(rules, events, DateTime.now()),
          'locale': noticeLocale,
        } else if (delivery == NativeReminderDelivery.windows) ...{
          'requests': buildWindowsReminderRequests(rules, DateTime.now()),
          'locale': noticeLocale,
        } else ...{
          'events': events,
          'rules': [for (final rule in rules) rule.toJson()],
        },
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
  Future<void> cancelAll() async => delivery == NativeReminderDelivery.linux
      ? (await _linux()).cancel()
      : channel.invokeMethod<void>('cancelAll');

  Future<void> cancelBedtime() async => delivery == NativeReminderDelivery.linux
      ? (await _linux()).cancel(bedtimeOnly: true)
      : channel.invokeMethod<void>('cancelBedtime');

  @override
  Future<TonePreviewResult> previewGentleTone(String tone) async =>
      delivery == NativeReminderDelivery.linux
      ? (await (await _linux()).previewTone(tone)
            ? TonePreviewResult.played
            : TonePreviewResult.interrupted)
      : switch (await channel.invokeMethod<String>('previewGentleTone', tone)) {
          'played' => TonePreviewResult.played,
          'media-muted' => TonePreviewResult.mediaMuted,
          'interrupted' => TonePreviewResult.interrupted,
          _ => throw const FormatException('Unable to preview ringtone.'),
        };

  Future<ManagedLibrary> _bedtimeLibrary() async => reminderRoot == null
      ? ManagedLibrary.open()
      : ManagedLibrary(reminderRoot!);

  @override
  Future<List<LocalAudio>> bedtimeLibrarySounds() async {
    if (delivery != NativeReminderDelivery.android) return const [];
    final library = await _bedtimeLibrary();
    // Pre-origin accepted takes stay prompt-bound too. A corrupt/unavailable
    // index fails closed for Library, without blocking presets/direct files.
    final accepted = (await PersonalTakeIndex(
      library.root,
    ).read()).values.toSet();
    final eligible = <LocalAudio>[];
    for (final audio in await library.inspect()) {
      if (!eligibleBedtimeLibrarySound(
        library,
        audio,
        acceptedTakeKeys: accepted,
      ))
        continue;
      final file = File(library.pathOf(audio));
      try {
        if (await FileSystemEntity.type(file.path, followLinks: false) ==
                FileSystemEntityType.file &&
            await file.length() <= 2 * 1024 * 1024) {
          eligible.add(audio);
        }
      } on FileSystemException {
        // A stale or unreadable source stays untouched, not selectable.
      }
    }
    return eligible;
  }

  @override
  Future<String> stageBedtimeLibrarySound(String key, String? keep) async {
    if (delivery != NativeReminderDelivery.android ||
        !(await bedtimeLibrarySounds()).any((audio) => audio.key == key)) {
      throw const FormatException('This Library sound is not compatible.');
    }
    final selected = await channel.invokeMethod<String>(
      'stageBedtimeSoundFromLibrary',
      {'key': key, 'keep': keep},
    );
    if (selected == null || !isCustomBedtimeSound(selected)) {
      throw const FormatException('That sound could not be prepared.');
    }
    return selected;
  }

  @override
  Future<String?> pickBedtimeSound(String? keep) async {
    final chosen = await channel.invokeMethod<String>(
      'pickBedtimeSoundDraft',
      keep,
    );
    if (chosen != null && !isCustomBedtimeSound(chosen)) {
      throw const FormatException('That sound could not be prepared.');
    }
    return chosen;
  }

  @override
  Future<bool> bedtimeSoundAvailable(String id) async =>
      delivery == NativeReminderDelivery.android
      ? await channel.invokeMethod<bool>('bedtimeSoundAvailable', id) ?? false
      : false;

  @override
  Future<void> discardBedtimeSound(String id) =>
      channel.invokeMethod<void>('discardBedtimeSoundDraft', id);

  Future<Uint8List> readBedtimeSoundForBackup(String id) async =>
      await channel.invokeMethod<Uint8List>('readBedtimeSoundForBackup', {
        'id': id,
      }) ??
      (throw const FormatException('The bedtime sound was not found.'));

  Future<void> stageBedtimeSoundFromBackup(String id, Uint8List wav) async {
    if (await channel.invokeMethod<String>('stageBedtimeSoundFromBackup', {
          'id': id,
          'wav': wav,
        }) !=
        id) {
      throw const FormatException('The bedtime sound could not be restored.');
    }
  }

  static const restoreReviewAction = 'restore-review';
  static const _backupCompletePrefix = 'backup-complete:';

  /// The native bridge emits this only after validating the immutable
  /// completion PendingIntent. Its data is display-only, never a file grant.
  static ({String name, String? location})? backupCompletionFromAction(
    String action,
  ) {
    if (!action.startsWith(_backupCompletePrefix) || action.length > 2048) {
      return null;
    }
    bool hasControl(String value) => value.codeUnits.any(
      (unit) => unit < 32 || (unit >= 127 && unit <= 159),
    );
    try {
      final decoded = jsonDecode(
        action.substring(_backupCompletePrefix.length),
      );
      if (decoded is! Map<String, dynamic> ||
          decoded.length != 2 ||
          !decoded.containsKey('location')) {
        return null;
      }
      final name = decoded['name'];
      final location = decoded['location'];
      if (name is! String ||
          name.isEmpty ||
          name.length > 255 ||
          !name.toLowerCase().endsWith('.ocfbackup') ||
          name.contains('/') ||
          name.contains('\\') ||
          hasControl(name) ||
          location != null &&
              (location is! String ||
                  location.trim().isEmpty ||
                  location.length > 100 ||
                  hasControl(location))) {
        return null;
      }
      return (name: name, location: location as String?);
    } on FormatException {
      return null;
    }
  }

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
  File get _bedtimeFile => File('${root.path}/bedtime-cues-v1.json');
  static const _maxBytes = 16384;
  static const allowedIds = {'affirmations', 'morning', 'reality', 'dream'};
  static const allowedTones = {'device', 'soft-chime', 'soft-bell'};

  static List<ReminderRule> decodeRules(String text, {bool bedtime = false}) {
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
      if (!(bedtime ? rule.id == 'bedtime' : allowedIds.contains(rule.id)) ||
          rule.action.name != rule.id ||
          !seen.add(rule.id) ||
          (rule.toneId != null &&
              !allowedTones.contains(rule.toneId) &&
              !(bedtime && isCustomBedtimeSound(rule.toneId)))) {
        throw const FormatException('Unsupported reminder setting.');
      }
      result.add(rule);
    }
    return result;
  }

  Future<String?> _read(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file || await file.length() > _maxBytes) {
      throw const FormatException('Could not read saved reminder settings.');
    }
    return file.readAsString();
  }

  @override
  Future<List<ReminderRule>> load() => PortableStoreAccess.read(root, () async {
    final old = await _read(_file);
    final bedtime = await _read(_bedtimeFile);
    return [
      if (old != null) ...decodeRules(old),
      if (bedtime != null) ...decodeRules(bedtime, bedtime: true),
    ];
  });

  @override
  Future<void> save(List<ReminderRule> rules, {bool underExclusive = false}) {
    final write = underExclusive
        ? PortableStoreAccess.writeWithExclusiveLease<void>
        : PortableStoreAccess.write<void>;
    return write(root, () async {
      String encode(bool bedtime) => jsonEncode({
        'schema': 1,
        'rules': [
          for (final rule in rules)
            if ((rule.action == ReminderAction.bedtime) == bedtime)
              rule.toJson(),
        ],
      });
      final normal = encode(false);
      final bedtime = encode(true);
      decodeRules(normal);
      final hasBedtime = decodeRules(bedtime, bedtime: true).isNotEmpty;
      final oldNormal = await _read(_file);
      final oldBedtime = await _read(_bedtimeFile);
      final temp = await root.createTemp('.ocf-reminders-');
      try {
        var writes = 0;
        Future<void> replace(File dest, String? value) async {
          if (value == null) {
            if (await dest.exists()) await dest.delete();
          } else {
            final staged = File('${temp.path}/reminders-${writes++}');
            await staged.writeAsString(value, flush: true);
            await staged.rename(dest.path);
          }
        }

        final legacyChanged = oldNormal != normal;
        final bedtimeValue = hasBedtime ? bedtime : null;
        if (legacyChanged) await replace(_file, normal);
        if (oldBedtime != bedtimeValue) {
          try {
            await replace(_bedtimeFile, bedtimeValue);
          } catch (_) {
            if (legacyChanged) await replace(_file, oldNormal);
            rethrow;
          }
        }
      } finally {
        await temp.delete(recursive: true);
      }
    });
  }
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
        if (item.action == ReminderAction.reality &&
            item.realityType != RealityCheckType.standard)
          'realityType': item.realityType.name,
        if (item.realitySelection case final selection?) ...selection.wire,
      },
  ];
}

bool hasBedtimeSchedule(Iterable<ReminderRule> rules) =>
    rules.any((rule) => rule.enabled && rule.action == ReminderAction.bedtime);
