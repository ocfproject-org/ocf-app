// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/reminder_backup_payload.dart';
import 'package:ocf_preview/reminder_backup_restore.dart';
import 'package:ocf_preview/reminder_platform.dart';
import 'package:ocf_preview/reminder_schedule.dart';

Uint8List _wav() {
  final data = ByteData(44 + 1600);
  void text(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, data.lengthInBytes - 8, Endian.little);
  text(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 8000, Endian.little);
  data.setUint32(28, 16000, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, 1600, Endian.little);
  for (var frame = 0; frame < 800; frame++) {
    final edge = [80, frame, 799 - frame].reduce((a, b) => a < b ? a : b);
    final sample = (frame.isEven ? 3800 : -3800) * edge ~/ 80;
    data.setInt16(44 + 2 * frame, sample, Endian.little);
  }
  return data.buffer.asUint8List();
}

ReminderRule _daily(ReminderAction action, bool enabled, int hour) =>
    ReminderRule.daily(
      id: action.name,
      action: action,
      clock: ReminderClock(hour, 15),
      enabled: enabled,
    );

final _sound = _wav();
final _id = 'clip-${sha256.convert(_sound).toString().substring(0, 24)}';
ReminderBackupPayload _payload({bool bedtimeEnabled = false}) =>
    ReminderBackupPayload.create([
      _daily(ReminderAction.affirmations, true, 9),
      ReminderRule.bedtime(
        window: BedtimeWindow(start: 1380, end: 240, interval: 45, maxCues: 3),
        toneId: _id,
        enabled: bedtimeEnabled,
      ),
    ], sound: _sound);

class _TestPlatform implements ReminderPlatform {
  bool permission = true;
  bool fail = false;
  int inexactFallback = 0;
  int requests = 0;
  final calls = <String>[];
  List<ReminderRule> scheduled = [];
  List<Map<String, Object?>> events = [];
  @override
  Future<ReminderCapabilities> status() async => (
    supported: true,
    notificationsEnabled: permission,
    exactAlarmAllowed: false,
    recurrenceSupported: true,
    scheduled: events.length,
  );
  @override
  Future<bool> requestNotifications() async {
    requests++;
    return permission;
  }

  @override
  Future<void> requestExactAlarms() async => throw StateError('not requested');
  @override
  Future<ReminderReceipt> replaceSchedule(
    List<Map<String, Object?>> events, {
    List<ReminderRule> rules = const [],
  }) async {
    calls.add('replace');
    if (fail) throw StateError('schedule rolled back by Android');
    this.events = events;
    scheduled = rules;
    return (
      scheduled: events.length,
      exactScheduled: 0,
      inexactFallback: inexactFallback,
    );
  }

  @override
  Future<void> cancelAll() async => calls.add('cancel');
  @override
  Future<TonePreviewResult> previewGentleTone(String tone) async =>
      throw StateError('not requested');
}

void main() {
  test('codec preserves custom audio and both enabled values without an alarm queue', () {
    final payload = ReminderBackupPayload.decode(_payload().encode());
    expect(payload.rules.map((rule) => rule.enabled), [true, false]);
    expect(payload.rules.last.bedtimeWindow!.interval, 45);
    expect(payload.customToneId, _id);
    expect(payload.sound, _sound);
    expect(utf8.decode(payload.encode()), isNot(contains('epochMs')));
    final loud = Uint8List.fromList(_sound);
    ByteData.sublistView(loud).setInt16(44 + 400, 15000, Endian.little);
    expect(ReminderBackupPayload.isNormalizedWav(loud), isFalse);
    final malformed = Uint8List.fromList(_sound)..[44] ^= 1;
    expect(
      () => ReminderBackupPayload.create(payload.rules, sound: malformed),
      throwsFormatException,
    );
    expect(
      () => ReminderBackupPayload.create(payload.rules),
      throwsFormatException,
    );
    expect(
      () => ReminderBackupPayload.create([payload.rules.first], sound: _sound),
      throwsFormatException,
    );
  });

  late Directory root, source, target, work;
  late LocalReminderRules store;
  late _TestPlatform platform;
  late Map<String, Uint8List> clips;
  late File pendingFile;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-reminder-backup-test-');
    addTearDown(() => root.delete(recursive: true));
    source = await Directory('${root.path}/source').create();
    target = await Directory('${root.path}/target').create();
    work = await Directory('${root.path}/work').create();
    store = LocalReminderRules(target);
    platform = _TestPlatform();
    clips = {};
    pendingFile = File('${target.path}/${ReminderBackupPayload.archivePath}');
  });

  Future<ReminderReceipt?> apply(PendingReminderRestore pending) =>
      pending.apply(
        store: store,
        platform: platform,
        now: () => DateTime(2026, 12, 13, 20),
        soundAvailable: (id) async => clips.containsKey(id),
        stageSound: (id, wav) async => clips[id] = wav,
        discardSound: (id) async => clips.remove(id),
      );

  test('portable archive round-trips a selective reminder restore only after confirmation', () async {
    await File('${source.path}/appearance-v1.txt').writeAsString('dark');
    await store.save([
      _daily(ReminderAction.affirmations, false, 5),
      _daily(ReminderAction.morning, true, 8),
      ReminderRule.bedtime(
        window: BedtimeWindow(start: 1380, end: 120, interval: 30, maxCues: 2),
        toneId: 'soft-chime',
        enabled: true,
      ),
    ]);
    final backup = await prepareNativeBackup(
      source: source,
      workParent: work,
      categories: {BackupCategory.reminders},
      captureReminders: () async => _payload(),
    );
    addTearDown(backup.dispose);
    final review = await prepareSelectedNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
      categories: {BackupCategory.reminders},
    );
    addTearDown(review.dispose);
    expect(review.groups.map((group) => group.id), [
      ReminderBackupPayload.archivePath,
    ]);
    expect(await pendingFile.exists(), isFalse);
    expect(platform.calls, isEmpty);
    await review.apply();
    expect((await store.load()).last.enabled, isTrue);
    expect(platform.calls, isEmpty);
    expect(clips, isEmpty);
    // Reopen the pending setup from disk, independent of the archive review.
    await apply((await PendingReminderRestore.load(target))!);
    final current = {for (final rule in await store.load()) rule.id: rule};
    expect(current['morning']!.clock!.hour, 8);
    expect(current['affirmations']!.enabled, isTrue);
    expect(current['affirmations']!.clock!.hour, 9);
    expect(current['bedtime']!.enabled, isFalse);
    expect(current['bedtime']!.toneId, _id);
    expect(clips[_id], _sound);
    expect(
      platform.events.any((event) => event['action'] == 'bedtime'),
      isFalse,
    );
    expect(await pendingFile.exists(), isFalse);
  });

  test(
    'enabled bedtime cues are restored with the saved sound after confirmation',
    () async {
      await pendingFile.writeAsBytes(_payload(bedtimeEnabled: true).encode());
      await apply((await PendingReminderRestore.load(target))!);
      expect(platform.calls, ['replace']);
      expect(platform.scheduled.last.enabled, isTrue);
      expect(platform.scheduled.last.toneId, _id);
      expect(clips[_id], _sound);
    },
  );

  test(
    'confirmed restore returns the actual scheduler fallback receipt',
    () async {
      platform.inexactFallback = 1;
      await pendingFile.writeAsBytes(_payload().encode());
      final pending = (await PendingReminderRestore.load(target))!;
      expect(platform.calls, isEmpty);
      final receipt = await apply(pending);
      expect(receipt?.inexactFallback, 1);
      expect(platform.calls, ['replace']);
      expect(await pendingFile.exists(), isFalse);
    },
  );

  test('denied notifications or failed scheduling leave the setup available to retry', () async {
    final previous = _daily(ReminderAction.affirmations, false, 5);
    await store.save([previous]);
    await pendingFile.writeAsBytes(_payload(bedtimeEnabled: true).encode());
    final pending = (await PendingReminderRestore.load(target))!;
    platform.permission = false;
    await expectLater(
      apply(pending),
      throwsA(isA<ReminderValidationFailure>()),
    );
    expect(platform.requests, 1);
    expect(platform.calls, isEmpty);
    expect(clips, isEmpty);
    platform.permission = true;
    platform.fail = true;
    await expectLater(apply(pending), throwsStateError);
    expect((await store.load()).single.toJson(), previous.toJson());
    expect(clips, isEmpty);
    expect(await pendingFile.exists(), isTrue);
  });

  test(
    'ignores a stale review and allows discarding without touching alarms',
    () async {
      await pendingFile.writeAsBytes(_payload().encode());
      final stale = (await PendingReminderRestore.load(target))!;
      await pendingFile.writeAsBytes(_payload(bedtimeEnabled: true).encode());
      await expectLater(apply(stale), throwsFormatException);
      await (await PendingReminderRestore.load(target))!.discard(target);
      expect(await pendingFile.exists(), isFalse);
      expect(platform.calls, isEmpty);
    },
  );

  test(
    'other export categories never read or include Android reminder data',
    () async {
      await File('${source.path}/appearance-v1.txt').writeAsString('dark');
      final backup = await prepareNativeBackup(
        source: source,
        workParent: work,
        categories: {BackupCategory.settings},
        captureReminders: () async => throw StateError('privacy failure'),
      );
      addTearDown(backup.dispose);
      final review = await prepareNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
      );
      addTearDown(review.dispose);
      expect(review.groups.map((group) => group.id), ['appearance-v1.txt']);
    },
  );
}
