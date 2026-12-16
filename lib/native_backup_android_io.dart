// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

import 'native_backup_export.dart';
import 'native_backup_inventory.dart';

/// Android's document picker owns the external URI. Dart only receives
/// a verified save receipt or a disposable private copy of a selected file.
final class AndroidNativeBackupDocuments {
  const AndroidNativeBackupDocuments(
    this.root, {
    this.channel = const MethodChannel('org.ocfproject.ocf.preview/files'),
  });

  final Directory root;
  final MethodChannel channel;
  static const _maxBytes =
      NativeBackupInventory.maxPayloadBytes +
      NativeBackupInventory.maxIndexBytes +
      12;

  Directory get exportWorkParent =>
      Directory('${root.path}/native-backup/exports');

  Future<int> availableRestoreBytes() async {
    final bytes = await channel.invokeMethod<int>(
      'nativeBackupRestoreAvailableBytes',
    );
    if (bytes == null || bytes < 0) {
      throw const FormatException(
        'Could not check space to restore this backup. Try this review again.',
      );
    }
    return bytes;
  }

  Future<({File file, String name})?> pick() async {
    final row = await channel.invokeMapMethod<String, Object?>(
      'pickNativeBackup',
    );
    if (row == null) return null;
    final path = row['path'];
    final bytes = row['bytes'];
    final name = row['name'];
    const failure = FormatException('The selected backup could not be copied.');
    if (path is! String) throw failure;
    final parent = '${root.path}/native-backup/intake';
    final file = File(path);
    if (file.parent.path != parent ||
        !RegExp(r'^ocf-intake-[0-9]+\.ocfbackup$')
            .hasMatch(file.uri.pathSegments.lastOrNull ?? '') ||
        await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.resolveSymbolicLinks() != path) {
      throw failure;
    }
    if (bytes is! int ||
        bytes < 13 ||
        bytes > _maxBytes ||
        await file.length() != bytes ||
        !_validDocumentName(name)) {
      await file.delete();
      throw failure;
    }
    return (file: file, name: name! as String);
  }

  Future<AndroidBackupStream?> pickStream({bool selective = false}) async {
    final row = await channel.invokeMapMethod<String, Object?>(
      'pickNativeBackupStream',
      selective ? const {'selective': true} : null,
    );
    if (row == null) return null;
    final id = row['id'];
    final name = row['name'];
    if (id is! String ||
        !RegExp(
          r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$',
        ).hasMatch(id)) {
      throw const FormatException('The backup stream could not be opened.');
    }
    if (!_validDocumentName(name)) {
      await channel.invokeMethod<void>('closeNativeBackupStream', {'id': id});
      throw const FormatException('Choose an OCF app backup (.ocfbackup).');
    }
    final budget = row['maxStagedBytes'];
    if (budget is! int || budget < 1 || budget > _maxBytes) {
      await channel.invokeMethod<void>('closeNativeBackupStream', {'id': id});
      throw FormatException(
        selective
            ? 'Could not check space to prepare the selected backup items.'
            : 'Could not check space to prepare this backup.',
      );
    }
    return AndroidBackupStream._(channel, id, name! as String, budget);
  }

  Future<String?> save(
    PreparedNativeBackup backup, {
    required String name,
  }) async {
    final row = await channel.invokeMapMethod<String, Object?>(
      'saveNativeBackup',
      {
        'path': backup.file.path,
        'name': name,
        'bytes': backup.bytes,
        'sha256': backup.sha256Hex,
      },
    );
    if (row == null) return null;
    final actualName = row['name'];
    if (!_validDocumentName(actualName) ||
        row['bytes'] != backup.bytes ||
        row['sha256'] != backup.sha256Hex) {
      throw const FormatException(
        'The saved backup could not be verified. Do not use it to migrate.',
      );
    }
    return actualName! as String;
  }

  static bool _validDocumentName(Object? name) =>
      name is String &&
      name.length <= 255 &&
      name.toLowerCase().endsWith('.ocfbackup') &&
      !RegExp(r'[/\\\x00-\x1f\x7f-\x9f]').hasMatch(name);
}

/// One selected document, read forward-only and reopenable once at EOF.
/// Never exposes a URI or retains a permission grant.
final class AndroidBackupStream {
  AndroidBackupStream._(
    this._channel,
    this._id,
    this.name,
    this.maxStagedBytes,
  );
  final MethodChannel _channel;
  final String _id;
  final String name;
  final int maxStagedBytes;
  bool _closed = false;
  bool _atEnd = false;
  bool _reopened = false;

  Future<Uint8List> read(int maximum) async {
    if (_closed || maximum < 1 || maximum > 65536) {
      throw const FormatException('Invalid backup stream read.');
    }
    final chunk = await _channel.invokeMethod<Uint8List>(
      'readNativeBackupStream',
      {'id': _id, 'maximum': maximum},
    );
    if (chunk == null || chunk.length > maximum) {
      throw const FormatException('Invalid data from the backup stream.');
    }
    if (chunk.isEmpty) _atEnd = true;
    return chunk;
  }

  Future<void> reopen() async {
    if (_closed || !_atEnd || _reopened) {
      throw const FormatException(
        'This backup cannot be reopened. Select it again.',
      );
    }
    await _channel.invokeMethod<void>('reopenNativeBackupStream', {'id': _id});
    _reopened = true;
    _atEnd = false;
  }

  Future<void> close() async {
    if (_closed) return;
    await _channel.invokeMethod<void>('closeNativeBackupStream', {'id': _id});
    _closed = true;
  }
}
