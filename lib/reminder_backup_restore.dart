// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'portable_store_access.dart';
import 'reminder_backup_payload.dart';
import 'reminder_platform.dart';
import 'reminder_schedule.dart';

final class PendingReminderRestore {
  PendingReminderRestore._(this.payload, this.digest);

  final ReminderBackupPayload payload;
  final String digest;

  static File _path(Directory root) =>
      File('${root.path}/${ReminderBackupPayload.archivePath}');

  static Future<PendingReminderRestore?> load(Directory root) =>
      PortableStoreAccess.read(root, () async {
        final file = _path(root);
        final type = await FileSystemEntity.type(file.path, followLinks: false);
        if (type == FileSystemEntityType.notFound) return null;
        if (type != FileSystemEntityType.file) throw const FormatException();
        final input = await file.open();
        try {
          final bytes = await input.read(ReminderBackupPayload.maxBytes + 1);
          return PendingReminderRestore._(
            ReminderBackupPayload.decode(bytes),
            sha256.convert(bytes).toString(),
          );
        } finally {
          await input.close();
        }
      });

  Future<void> _verify(Directory root) async {
    if ((await load(root))?.digest != digest) {
      throw const FormatException(
        'Review the current imported reminder setup.',
      );
    }
  }

  Future<void> discard(Directory root) =>
      PortableStoreAccess.exclusive(root, () async {
        await _verify(root);
        await _path(root).delete();
      });

  /// Call only after the recipient confirms the visible rule list.
  /// Imported matches replace preferences by stable ID; rules not in the
  /// backup and the scheduler's existing consumed-event history stay local.
  Future<ReminderReceipt?> apply({
    required LocalReminderRules store,
    required ReminderPlatform platform,
    required DateTime Function() now,
    required Future<bool> Function(String id) soundAvailable,
    required Future<void> Function(String id, Uint8List wav) stageSound,
    required Future<void> Function(String id) discardSound,
  }) => PortableStoreAccess.exclusive(store.root, () async {
    await _verify(store.root);
    final old = await store.load();
    final incoming = {for (final rule in payload.rules) rule.id: rule};
    final rules = <ReminderRule>[
      ...old.where((rule) => !incoming.containsKey(rule.id)),
      ...incoming.values,
    ];
    final events = buildReminderQueue(rules, now());
    final hasAlerts = events.isNotEmpty || hasBedtimeSchedule(rules);
    final capabilities = await platform.status();
    if (!capabilities.supported) {
      throw const ReminderValidationFailure(
        ReminderValidationCode.unsupported,
        'Notifications aren’t supported on this build.',
      );
    }
    if (hasAlerts &&
        !capabilities.notificationsEnabled &&
        !await platform.requestNotifications()) {
      throw const ReminderValidationFailure(
        ReminderValidationCode.denied,
        'Notifications weren’t enabled. Your previous settings are unchanged.',
      );
    }
    final id = payload.customToneId;
    final wasAvailable = id != null && await soundAvailable(id);
    var staged = false, wrote = false;
    ReminderReceipt? receipt;
    try {
      if (id != null) {
        await stageSound(id, payload.sound!);
        staged = true;
      }
      await store.save(rules, underExclusive: true);
      wrote = true;
      if (hasAlerts) {
        receipt = await platform.replaceSchedule(events, rules: rules);
      } else {
        await platform.cancelAll();
      }
    } catch (_) {
      if (wrote) await store.save(old, underExclusive: true);
      if (staged &&
          !wasAvailable &&
          id != null &&
          !old.any((rule) => rule.toneId == id)) {
        await discardSound(id);
      }
      rethrow;
    }
    // Reapplying this pending setup is idempotent if retiring its copy fails.
    try {
      await _path(store.root).delete();
    } on FileSystemException {
      // The selected rules and sound have already been applied.
    }
    return receipt;
  });
}
