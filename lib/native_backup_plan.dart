// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_inventory.dart';

enum BackupRestoreDisposition {
  add,
  identical,
  keepExisting,
  requiresRecordMerge,
}

typedef BackupRestoreGroup = ({
  String id,
  List<String> files,
  BackupRestoreDisposition disposition,
});

typedef _Receipt = ({int size, String hash});

/// A read-only ticket for a specific destination and its reviewed file data.
/// Hold the app storage writer while rechecking the ticket and applying any
/// changes. This ticket never grants permission to replace a conflicting file.
final class NativeBackupPlan {
  NativeBackupPlan._(
    this._target,
    this._baseline,
    this._packFolders,
    this.inventory,
    this.groups,
  );

  final String _target;
  final Map<String, _Receipt?> _baseline;
  final Map<String, bool> _packFolders;
  final NativeBackupInventory inventory;
  final List<BackupRestoreGroup> groups;

  /// Files added by the conservative default. Conflicting group members are
  /// never added individually, and record merges require their own review.
  Iterable<String> get newFiles => groups
      .where((group) => group.disposition == BackupRestoreDisposition.add)
      .expand((group) => group.files);

  Future<void> verifyCurrent(Directory target) async {
    final folder = await _existingRoot(target);
    if (folder.path != _target) _stale();
    final now = await _receipts(folder, _baseline.keys);
    for (final entry in _packFolders.entries) {
      if (await Directory('${folder.path}/${entry.key}').exists() !=
          entry.value)
        _stale();
    }
    for (final entry in _baseline.entries) {
      if (now[entry.key] != entry.value) _stale();
    }
  }

  static Never _stale() => throw const FormatException(
    'Saved data changed. Review the backup again before restoring.',
  );

  static Future<Directory> _existingRoot(Directory target) async {
    if (await FileSystemEntity.type(target.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException('The restore destination is unavailable.');
    }
    return Directory(await target.resolveSymbolicLinks());
  }

  static Future<NativeBackupPlan> prepare({
    required NativeBackupInventory inventory,
    required Directory target,
  }) async {
    final folder = await _existingRoot(target);
    final baseline = await _receipts(folder, inventory.entries.keys);
    final byGroup = <String, List<String>>{};
    for (final path in inventory.entries.keys) {
      final id = _groupFor(path);
      (byGroup[id] ??= []).add(path);
    }
    final groups = <BackupRestoreGroup>[];
    final packFolders = <String, bool>{};
    for (final group in byGroup.entries) {
      final paths = group.value;
      final allIdentical = paths.every(
        (path) => inventory.entries[path] == baseline[path],
      );
      var occupied = false;
      if (group.key.startsWith('session-packs/')) {
        occupied = await Directory('${folder.path}/${group.key}').exists();
        packFolders[group.key] = occupied;
      }
      final allNew = !occupied && paths.every((path) => baseline[path] == null);
      final merge =
          group.key == 'personal-accepted-takes.json' ||
          group.key == 'website-library.json';
      final disposition = allIdentical
          ? BackupRestoreDisposition.identical
          : merge
          ? BackupRestoreDisposition.requiresRecordMerge
          : allNew
          ? BackupRestoreDisposition.add
          : BackupRestoreDisposition.keepExisting;
      groups.add((
        id: group.key,
        files: List.unmodifiable(paths),
        disposition: disposition,
      ));
    }
    return NativeBackupPlan._(
      folder.path,
      baseline,
      packFolders,
      inventory,
      List.unmodifiable(groups),
    );
  }

  static String _groupFor(String path) {
    if (path.startsWith('session-packs/')) {
      return path.split('/').take(2).join('/');
    }
    if (path.startsWith('media/') && path.endsWith('.json')) {
      return path.substring(0, path.length - 5);
    }
    return path;
  }

  static Future<Map<String, _Receipt?>> _receipts(
    Directory root,
    Iterable<String> paths,
  ) async {
    final receipts = <String, _Receipt?>{};
    final folders = <String, bool>{};
    Never mislinked() => throw const FormatException(
      'A restore destination file or folder is not a regular local entry.',
    );
    for (final path in paths) {
      final parts = path.split('/');
      var folder = root.path;
      var absent = false;
      for (final part in parts.take(parts.length - 1)) {
        folder = '$folder/$part';
        var exists = folders[folder];
        if (exists == null) {
          final kind = await FileSystemEntity.type(folder, followLinks: false);
          if (kind != FileSystemEntityType.notFound &&
              kind != FileSystemEntityType.directory)
            mislinked();
          folders[folder] = exists = kind == FileSystemEntityType.directory;
        }
        if (!exists) {
          absent = true;
          break;
        }
      }
      final file = File('$folder/${parts.last}');
      final kind = absent
          ? FileSystemEntityType.notFound
          : await FileSystemEntity.type(file.path, followLinks: false);
      if (kind == FileSystemEntityType.notFound) {
        receipts[path] = null;
        continue;
      }
      if (kind != FileSystemEntityType.file) mislinked();
      final size = await file.length();
      if (size > NativeBackupInventory.maxFileSize(path)!) {
        throw const FormatException(
          'An existing file is too large to review safely.',
        );
      }
      final hash = (await sha256.bind(file.openRead()).first).toString();
      receipts[path] = (size: size, hash: hash);
    }
    return receipts;
  }
}
