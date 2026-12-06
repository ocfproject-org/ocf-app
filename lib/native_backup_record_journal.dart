// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_inventory.dart';
import 'native_backup_record_patch.dart';

typedef _Record = ({
  NativeBackupRecord record,
  BackupRecordReceipt? before,
  BackupRecordReceipt after,
});

/// Record portion of a mixed restore's private, destination-local journal.
/// The outer transaction must flush and publish the descriptor in its ready
/// receipt before changing the library. Neither constructing nor opening
/// this object changes any installed record.
final class NativeBackupRecordJournal {
  NativeBackupRecordJournal._(this._work, this._rows);
  final Directory _work;
  final List<_Record> _rows;

  static Directory _folder(Directory work) =>
      Directory('${work.path}/.restore-records');

  static Future<NativeBackupRecordJournal> stage(
    Directory work,
    Iterable<NativeBackupRecordPatch> patches,
  ) async {
    final records = patches
        .where((patch) => patch.before != patch.after)
        .toList(growable: false);
    if (records.map((patch) => patch.record).toSet().length != records.length) {
      _invalid();
    }
    final folder = _folder(work);
    if (records.isNotEmpty) {
      if (await FileSystemEntity.type(folder.path, followLinks: false) !=
          FileSystemEntityType.notFound)
        _invalid();
      await folder.create();
    }
    final rows = <_Record>[];
    for (final patch in records) {
      final key = patch.record;
      await _image(
        folder,
        key,
        'after',
      ).writeAsBytes(patch.afterBytes, flush: true);
      if (patch.beforeBytes case final bytes?) {
        await _image(folder, key, 'before').writeAsBytes(bytes, flush: true);
      }
      rows.add((record: key, before: patch.before, after: patch.after));
    }
    return NativeBackupRecordJournal._(folder, List.unmodifiable(rows));
  }

  List<Map<String, Object?>> get descriptor => [
    for (final row in _rows)
      {
        'file': row.record.fileName,
        'before': _encode(row.before),
        'after': _encode(row.after),
      },
  ];

  static Map<String, Object>? _encode(BackupRecordReceipt? receipt) =>
      receipt == null ? null : {'bytes': receipt.size, 'sha256': receipt.hash};

  /// Open only the fixed record names from the outer ready receipt. Check
  /// both images even if publication never reached the corresponding record.
  static Future<NativeBackupRecordJournal> open(
    Directory work,
    Object? descriptor,
  ) async {
    if (descriptor is! List<Object?> ||
        descriptor.length > NativeBackupRecord.values.length)
      _invalid();
    final folder = _folder(work);
    if (descriptor.isNotEmpty &&
        await FileSystemEntity.type(folder.path, followLinks: false) !=
            FileSystemEntityType.directory)
      _invalid();
    final seen = <NativeBackupRecord>{};
    final rows = <_Record>[];
    for (final value in descriptor) {
      if (value is! Map<String, Object?> ||
          value.length != 3 ||
          !value.containsKey('before') ||
          !value.containsKey('after'))
        _invalid();
      final record = NativeBackupRecord.values
          .where((r) => r.fileName == value['file'])
          .firstOrNull;
      if (record == null || !seen.add(record)) _invalid();
      final before = value['before'] == null
          ? null
          : _decode(value['before'], record);
      final after = _decode(value['after'], record);
      if (before == after) _invalid();
      final row = (record: record, before: before, after: after);
      await _verifyImages(folder, row);
      rows.add(row);
    }
    return NativeBackupRecordJournal._(folder, List.unmodifiable(rows));
  }

  static final _digest = RegExp(r'^[a-f0-9]{64}$');
  static BackupRecordReceipt _decode(Object? raw, NativeBackupRecord record) {
    if (raw is! Map<String, Object?> || raw.length != 2) _invalid();
    final size = raw['bytes'];
    final hash = raw['sha256'];
    if (size is! int ||
        size < 1 ||
        size > NativeBackupInventory.maxFileSize(record.fileName)! ||
        hash is! String ||
        !_digest.hasMatch(hash))
      _invalid();
    return (size: size, hash: hash);
  }

  static File _image(Directory dir, NativeBackupRecord record, String key) =>
      File('${dir.path}/${record.fileName}.$key');

  static File _live(Directory target, NativeBackupRecord record) =>
      File('${target.path}/${record.fileName}');

  static Future<BackupRecordReceipt?> _receipt(
    File file,
    NativeBackupRecord record,
  ) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) _invalid();
    final size = await file.length();
    if (size < 1 || size > NativeBackupInventory.maxFileSize(record.fileName)!)
      _invalid();
    final hash = (await sha256.bind(file.openRead(0, size + 1)).first)
        .toString();
    return (size: size, hash: hash);
  }

  static Future<void> _verifyImages(Directory folder, _Record row) async {
    if (await _receipt(_image(folder, row.record, 'before'), row.record) !=
            row.before ||
        await _receipt(_image(folder, row.record, 'after'), row.record) !=
            row.after) {
      _invalid();
    }
  }

  /// Publish after the outer transaction authorizes it, under the same writer
  /// exclusion as file additions. The ready journal is already active.
  Future<void> publish(Directory target, {void Function()? checkpoint}) async {
    for (final row in _rows) {
      await _verifyImages(_work, row);
      if (await _receipt(_live(target, row.record), row.record) != row.before) {
        _invalid();
      }
    }
    for (final row in _rows) {
      checkpoint?.call();
      await _replace(target, row, from: 'after', expected: row.before);
    }
  }

  /// Classify all records before performing any rollback. The outer
  /// transaction must also classify all file additions before calling this
  /// returned operation, and roll back records before their referenced media.
  Future<Future<void> Function()> prepareRollback(Directory target) async {
    final rollback = <_Record>[];
    for (final row in _rows) {
      await _verifyImages(_work, row);
      final receipt = await _receipt(_live(target, row.record), row.record);
      if (receipt == row.before) continue;
      if (receipt != row.after) _invalid();
      rollback.add(row);
    }
    return () async {
      for (final row in rollback.reversed) {
        final file = _live(target, row.record);
        if (row.before == null) {
          if (await _receipt(file, row.record) != row.after) _invalid();
          await file.delete();
        } else {
          await _replace(target, row, from: 'before', expected: row.after);
        }
      }
    };
  }

  Future<void> _replace(
    Directory target,
    _Record row, {
    required String from,
    required BackupRecordReceipt? expected,
  }) async {
    final wanted = from == 'before' ? row.before : row.after;
    final bytes = await _image(_work, row.record, from).readAsBytes();
    if (wanted == null ||
        bytes.length != wanted.size ||
        sha256.convert(bytes).toString() != wanted.hash)
      _invalid();
    final temp = await _work.createTemp('.publish-');
    try {
      final staged = await File('${temp.path}/record')
          .writeAsBytes(bytes, flush: true);
      final live = _live(target, row.record);
      if (await _receipt(live, row.record) != expected) _invalid();
      await staged.rename(live.path);
    } finally {
      try {
        await temp.delete(recursive: true);
      } on FileSystemException {
        // It stays private and is not served as an installed index.
      }
    }
  }

  static Never _invalid() => throw const FileSystemException(
    'Backup record recovery could not be verified. Existing data was kept.',
  );
}
