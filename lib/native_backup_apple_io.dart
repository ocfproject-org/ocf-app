// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

import 'native_backup_android_io.dart';
import 'native_backup_export.dart';
import 'native_backup_inventory.dart';
import 'native_backup_space.dart';

/// Apple exposes the same opaque forward-stream contract as Android.
/// No provider path or permission grant enters Dart. Saving is separate: the
/// iOS system picker needs an already prepared private file, and a picker
/// callback alone is never an accepted backup receipt.
final class AppleNativeBackupDocuments {
  const AppleNativeBackupDocuments(
    this.root, {
    this.channel = const MethodChannel('org.ocfproject.ocf.preview/files'),
  });
  final Directory root;
  final MethodChannel channel;

  static bool get available => Platform.isIOS || Platform.isMacOS;

  AndroidNativeBackupDocuments get _contract =>
      AndroidNativeBackupDocuments(root, channel: channel);

  Future<AndroidBackupStream?> pickStream({bool selective = false}) async {
    try {
      return await _contract.pickStream(selective: selective);
    } on PlatformException catch (error) {
      if (error.code == 'backup_space_unavailable') {
        throw selective
            ? const NativeBackupSpaceException.selectedUnavailable()
            : const NativeBackupSpaceException.intakeUnavailable();
      }
      if (error.code == 'backup_space') {
        throw selective
            ? const NativeBackupSpaceException.selectedLimit()
            : const NativeBackupSpaceException.intake();
      }
      rethrow;
    }
  }

  Future<int> availableRestoreBytes() => _contract.availableRestoreBytes();

  Future<int> exportBudget() async {
    try {
      final budget = await channel.invokeMethod<int>(
        'nativeBackupExportBudget',
      );
      if (budget == null ||
          budget <= 0 ||
          budget > NativeBackupInventory.maxPayloadBytes) {
        throw const NativeBackupSpaceException.intakeUnavailable();
      }
      return budget;
    } on PlatformException catch (error) {
      if (error.code == 'backup_space')
        throw const NativeBackupSpaceException.intake();
      throw const NativeBackupSpaceException.intakeUnavailable();
    } on MissingPluginException {
      throw const NativeBackupSpaceException.intakeUnavailable();
    }
  }

  Future<({String name, String? location})?> save(
    PreparedNativeBackup backup,
    String name,
  ) async {
    final row = await channel.invokeMapMethod<String, Object?>(
      'saveAppleNativeBackup',
      {
        'name': name,
        'path': backup.file.path,
        'bytes': backup.bytes,
        'sha256': backup.sha256Hex,
      },
    );
    if (row == null) return null;
    final actual = row['name'];
    if (actual is! String ||
        actual.length > 255 ||
        !actual.toLowerCase().endsWith('.ocfbackup') ||
        RegExp(r'[/\\\x00-\x1f\x7f-\x9f]').hasMatch(actual) ||
        row['bytes'] != backup.bytes ||
        row['sha256'] != backup.sha256Hex) {
      throw const FormatException(
        'The saved backup could not be verified. Do not use it to migrate.',
      );
    }
    // Neither native platform returns a provider path.
    return (name: actual, location: null);
  }
}
