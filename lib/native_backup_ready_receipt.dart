// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'native_backup_inventory.dart';

typedef NativeBackupReadyStage = ({
  Directory stage,
  NativeBackupInventory inventory,
});

/// A private preparation checkpoint. It records verified archive bytes,
/// never permission to apply, and never includes an external URI or filename.
final class NativeBackupReadyReceipt {
  const NativeBackupReadyReceipt(this.parent);

  final Directory parent;
  static const _receiptName = 'restore-review-ready-v1.json';
  static final _stageName = RegExp(r'^ocf-backup-read-[A-Za-z0-9]{1,32}$');
  static const _receiptLimit = NativeBackupInventory.maxIndexBytes + 128;

  static Never _bad() => throw const FormatException(
    'The saved restore review could not be verified. Open the original backup again.',
  );

  Future<void> _requireParent() async {
    if (await FileSystemEntity.type(parent.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await parent.resolveSymbolicLinks() != parent.path) {
      _bad();
    }
  }

  Directory _resolveStage(Object? name) {
    if (name is! String || !_stageName.hasMatch(name)) _bad();
    return Directory('${parent.path}/$name');
  }

  File get _intake => File('${parent.path}/restore-intake-v1.txt');

  /// Records only the job-owned directory name before its first payload.
  Future<void> beginIntake(Directory stage) async {
    await _requireParent();
    final name = stage.uri.pathSegments.where((part) => part.isNotEmpty).last;
    if (_resolveStage(name).path != stage.path ||
        await FileSystemEntity.type(stage.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(_intake.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
      _bad();
    }
    final staging = await parent.createTemp('ocf-restore-intake-marker-');
    try {
      final file = await File('${staging.path}/stage.txt')
          .writeAsString(name, flush: true);
      await file.rename(_intake.path);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  /// Forget a completed/cancelled intake; the caller owns its stage.
  Future<void> finishIntake() async {
    await _requireParent();
    if (await FileSystemEntity.type(_intake.path, followLinks: false) !=
        FileSystemEntityType.file)
      _bad();
    await _intake.delete();
  }

  /// Only call from an idle coordinator under the app's storage ownership.
  /// A review marker takes priority over an interrupted-intake marker,
  /// including the crash window between publishing and clearing intake.
  Future<bool> recoverInterruptedIntake() async {
    await _requireParent();
    final kind = await FileSystemEntity.type(_intake.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return false;
    if (kind == FileSystemEntityType.link) {
      await Link(_intake.path).delete();
      return true;
    }
    if (kind != FileSystemEntityType.file) _bad();
    if (!await hasPending()) {
      Directory? stage;
      final input = await _intake.open();
      try {
        try {
          stage = _resolveStage(utf8.decode(await input.read(65)));
        } on FormatException {
          // Do not infer ownership from a malformed marker.
        }
      } finally {
        await input.close();
      }
      if (stage != null &&
          await FileSystemEntity.type(stage.path, followLinks: false) ==
              FileSystemEntityType.directory) {
        await stage.delete(recursive: true);
      }
    }
    await finishIntake();
    return true;
  }

  /// Call after verification and semantic review, before posting any alert.
  /// Only one job owner may publish or clear receipts for this work folder.
  Future<void> publish({
    required Directory stage,
    required NativeBackupInventory inventory,
  }) async {
    await _requireParent();
    final name = stage.uri.pathSegments.where((part) => part.isNotEmpty).last;
    if (_resolveStage(name).path != stage.path ||
        await FileSystemEntity.type(stage.path, followLinks: false) !=
            FileSystemEntityType.directory) {
      _bad();
    }
    final bytes = utf8.encode(
      jsonEncode({
        'format': 'ocf-restore-ready',
        'stage': name,
        'inventory': {
          'format': 'ocf-native-backup',
          'version': 1,
          'files': [
            for (final item in inventory.entries.entries)
              {
                'path': item.key,
                'bytes': item.value.size,
                'sha256': item.value.hash,
              },
          ],
        },
      }),
    );
    if (bytes.length > _receiptLimit) _bad();
    final destination = '${parent.path}/$_receiptName';
    if (await FileSystemEntity.type(destination, followLinks: false) !=
        FileSystemEntityType.notFound) {
      _bad();
    }
    final staging = await parent.createTemp('ocf-restore-receipt-');
    try {
      final file = await File('${staging.path}/$_receiptName')
          .writeAsBytes(bytes, flush: true);
      await file.rename(destination);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  /// Clear only the marker for this exact stage; never follow linked paths.
  Future<void> retire({required Directory stage}) async {
    final saved = await read();
    if (saved == null || saved.stage.path != stage.path) _bad();
    await File('${parent.path}/$_receiptName').delete();
  }

  Future<bool> hasPending() async {
    await _requireParent();
    return await FileSystemEntity.type(
          '${parent.path}/$_receiptName',
          followLinks: false,
        ) !=
        FileSystemEntityType.notFound;
  }

  /// Explicit user action for an offer that could not be reviewed. If the
  /// marker is invalid, forget only the marker, never an unverified path.
  Future<void> discardPending() async {
    await _requireParent();
    NativeBackupReadyStage? saved;
    try {
      saved = await read();
    } on FormatException {
      // An invalid marker cannot identify any directory to remove.
    }
    final path = '${parent.path}/$_receiptName';
    switch (await FileSystemEntity.type(path, followLinks: false)) {
      case FileSystemEntityType.file:
        await File(path).delete();
      case FileSystemEntityType.link:
        await Link(path).delete();
      case FileSystemEntityType.notFound:
        return;
      default:
        _bad();
    }
    await saved?.stage.delete(recursive: true);
  }

  /// Reads bounded metadata and validates without opening the target library.
  /// The caller still needs to re-hash the stage and repeat semantic review.
  Future<NativeBackupReadyStage?> read() async {
    await _requireParent();
    final file = File('${parent.path}/$_receiptName');
    final kind = await FileSystemEntity.type(file.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return null;
    if (kind != FileSystemEntityType.file) _bad();
    final input = await file.open();
    late final List<int> bytes;
    try {
      bytes = await input.read(_receiptLimit + 1);
    } finally {
      await input.close();
    }
    if (bytes.isEmpty || bytes.length > _receiptLimit) _bad();
    final Object? data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, Object?> ||
        data.length != 3 ||
        data['format'] != 'ocf-restore-ready' ||
        data['inventory'] is! Map<String, Object?>) {
      _bad();
    }
    final stage = _resolveStage(data['stage']);
    if (await FileSystemEntity.type(stage.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      _bad();
    }
    final inventory = NativeBackupInventory.decode(
      utf8.encode(jsonEncode(data['inventory'])),
    );
    return (stage: stage, inventory: inventory);
  }
}
