// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_inventory.dart';

enum NativeBackupRecord {
  acceptedTakes('personal-accepted-takes.json'),
  websiteLibrary('website-library.json');

  const NativeBackupRecord(this.fileName);
  final String fileName;
}

typedef BackupRecordReceipt = ({int size, String hash});

/// A store serializer's read-only output, not permission to publish it.
/// The transaction must hold the app writer, preserve the prior bytes if
/// present, and recheck this exact baseline before publishing.
final class NativeBackupRecordPatch {
  NativeBackupRecordPatch({
    required this.record,
    required List<int>? beforeBytes,
    required List<int> afterBytes,
  }) : beforeBytes = beforeBytes == null
           ? null
           : List.unmodifiable(beforeBytes),
       afterBytes = List.unmodifiable(afterBytes) {
    final capacity = NativeBackupInventory.maxFileSize(record.fileName)!;
    if ((beforeBytes?.length ?? 0) > capacity ||
        afterBytes.isEmpty ||
        afterBytes.length > capacity) {
      throw const FormatException(
        'Saved backup records exceed the size limit.',
      );
    }
  }

  final NativeBackupRecord record;
  final List<int>? beforeBytes;
  final List<int> afterBytes;

  static BackupRecordReceipt _receipt(List<int> bytes) =>
      (size: bytes.length, hash: sha256.convert(bytes).toString());

  late final BackupRecordReceipt? before = beforeBytes == null
      ? null
      : _receipt(beforeBytes!);
  late final BackupRecordReceipt after = _receipt(afterBytes);

  Future<void> verifyCurrent(Directory root) async {
    final live = File('${root.path}/${record.fileName}');
    final type = await FileSystemEntity.type(live.path, followLinks: false);
    final expected = before;
    if (expected == null && type == FileSystemEntityType.notFound) return;
    if (expected != null &&
        type == FileSystemEntityType.file &&
        await live.length() == expected.size &&
        (await sha256.bind(live.openRead(0, expected.size + 1)).first)
                .toString() ==
            expected.hash) {
      return;
    }
    throw const FormatException(
      'Saved backup records changed. Review the backup again.',
    );
  }
}
