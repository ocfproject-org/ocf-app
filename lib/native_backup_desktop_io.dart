// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'engine.dart';
import 'native_backup_archive.dart';
import 'native_backup_export.dart';

const _occupied = FormatException(
  'A file already has that name. Choose a new name for the backup.',
);

/// Reject an existing destination before doing potentially long preparation.
Future<File> checkNativeBackupDesktopDestination(File destination) async {
  final target = destination.path.toLowerCase().endsWith('.ocfbackup')
      ? destination
      : File('${destination.path}.ocfbackup');
  if (await FileSystemEntity.type(target.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw _occupied;
  }
  return target;
}

/// Copy to a temporary sibling, verify it, and publish atomically without
/// replacing an existing file. Then verify the actual destination. A failure
/// after publication does not delete anything at a user-selected pathname.
Future<File> saveNativeBackupDesktop({
  required PreparedNativeBackup backup,
  required File destination,
  bool Function()? cancelled,
  int Function(String, String) publish = NativeFlacExport.publishNewLocalFile,
}) async {
  void checkCancel() {
    if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
  }

  checkCancel();
  final target = await checkNativeBackupDesktopDestination(destination);
  final stage = await target.parent.createTemp('.ocf-backup-save-');
  try {
    final partial = File('${stage.path}/backup.ocfbackup');
    final output = await partial.open(mode: FileMode.writeOnly);
    var written = 0;
    try {
      await for (final chunk in backup.file.openRead()) {
        checkCancel();
        written += chunk.length;
        if (written > backup.bytes) {
          throw const FormatException('The prepared backup changed.');
        }
        await output.writeFrom(chunk);
      }
      await output.flush();
    } finally {
      await output.close();
    }
    if (written != backup.bytes ||
        !await _matches(partial, backup, checkCancel)) {
      throw const FormatException(
        'The prepared backup did not copy correctly.',
      );
    }
    checkCancel();
    final code = publish(partial.path, target.path);
    if (code == -8) throw _occupied;
    if (code != 0) {
      throw const FormatException('Could not save the backup in that folder.');
    }
    if (!await _matches(target, backup, () {})) {
      throw const FormatException(
        'The new backup could not be verified. Do not use it to migrate.',
      );
    }
    return target;
  } finally {
    await stage.delete(recursive: true);
  }
}

Future<bool> _matches(
  File file,
  PreparedNativeBackup backup,
  void Function() check,
) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await file.length() != backup.bytes) {
    return false;
  }
  final actual = await sha256
      .bind(
        file.openRead().map((chunk) {
          check();
          return chunk;
        }),
      )
      .first;
  return actual.toString() == backup.sha256Hex;
}
