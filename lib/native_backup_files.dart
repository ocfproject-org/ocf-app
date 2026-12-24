// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_archive.dart';
import 'native_backup_inventory.dart';
import 'native_backup_space.dart';
import 'native_backup_plan.dart';
import 'native_backup_record_journal.dart';
import 'native_backup_record_patch.dart';

/// File or directory group from a reviewed restore.
typedef _Addition = ({String path, bool directory, List<String> files});

/// Startup did not have enough verified evidence to finish recovery.
final class BackupRecoveryBlocked extends FileSystemException {
  const BackupRecoveryBlocked()
    : super('An interrupted restore could not be verified.');
}

/// Recover under the same exclusion, before any storage readers start.
final class NativeBackupFiles {
  static const _workPrefix = '.ocf-backup-apply-';
  static const _ready = 'restore-ready.json';

  /// Recovery uses a receipt written before the first rename. Only moved
  /// entries that still match their full receipt may be rolled back.
  /// Failed or ambiguous recovery keeps the journal and existing files.
  static Future<int> recoverInterrupted(Directory root) async {
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory)
      return 0;
    var recovered = 0;
    await for (final entity in root.list(followLinks: false)) {
      final name = entity.uri.pathSegments
          .where((part) => part.isNotEmpty)
          .last;
      if (entity is! Directory || !name.startsWith(_workPrefix)) continue;
      try {
        if (await _recoverWork(root, entity)) recovered++;
      } on BackupRecoveryBlocked {
        rethrow;
      } on FormatException {
        throw const BackupRecoveryBlocked();
      } on FileSystemException {
        throw const BackupRecoveryBlocked();
      }
    }
    return recovered;
  }

  static Future<bool> _recoverWork(Directory root, Directory entity) async {
    final journal = File('${entity.path}/$_ready');
    final kind = await FileSystemEntity.type(journal.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return false;
    if (kind != FileSystemEntityType.file ||
        await journal.length() > NativeBackupInventory.maxIndexBytes)
      _badRecovery();
    final bytes = await journal.readAsBytes();
    final header = jsonDecode(utf8.decode(bytes));
    List<int> inventoryBytes = bytes;
    Future<void> Function()? rollbackRecords;
    if (header is Map<String, Object?> &&
        header['format'] == 'ocf-restore-transaction') {
      if (header.length != 4 ||
          header['version'] != 1 ||
          header['added'] is! Map<String, Object?> ||
          header['records'] is! List<Object?>)
        _badRecovery();
      inventoryBytes = utf8.encode(jsonEncode(header['added']));
      rollbackRecords = await (await NativeBackupRecordJournal.open(
        entity,
        header['records'],
      )).prepareRollback(root);
    }
    final inventory = NativeBackupInventory.decode(inventoryBytes);
    if (inventory.entries.keys.any(
      (path) =>
          path == 'personal-accepted-takes.json' ||
          path == 'website-library.json',
    )) {
      _badRecovery(); // Record merges are never part of this additive journal.
    }
    final packs = <String, List<String>>{};
    final additions = <_Addition>[];
    for (final path in inventory.entries.keys) {
      if (path.startsWith('session-packs/')) {
        (packs[path.split('/').take(2).join('/')] ??= []).add(path);
      } else {
        additions.add((path: path, directory: false, files: [path]));
      }
    }
    for (final pack in packs.entries) {
      additions.add((path: pack.key, directory: true, files: pack.value));
    }

    final rollback = <_Addition>[];
    for (final item in additions) {
      final staged = _entryKind(entity, item.path);
      final target = _entryKind(root, item.path);
      final type = item.directory
          ? FileSystemEntityType.directory
          : FileSystemEntityType.file;
      if (staged == type) {
        // The atomic move never occurred, so the target isn't ours.
        if (target != FileSystemEntityType.notFound) _badRecovery();
        continue;
      }
      if (staged != FileSystemEntityType.notFound) _badRecovery();
      if (target == FileSystemEntityType.notFound) continue;
      if (target != type ||
          !await _isOurAddition(
            root,
            item.path,
            item.files,
            item.directory,
            inventory,
          )) {
        _badRecovery();
      }
      rollback.add(item);
    }
    // Both record and file checks have completed. Unlink indexes first.
    if (rollbackRecords != null) await rollbackRecords();
    for (final item in rollback.reversed) {
      _deleteAddition(root, item);
    }
    await _retire(entity);
    return true;
  }

  static FileSystemEntityType _entryKind(Directory root, String relative) {
    var path = root.path;
    final parts = relative.split('/');
    for (final (index, part) in parts.indexed) {
      path = '$path/$part';
      final kind = FileSystemEntity.typeSync(path, followLinks: false);
      if (kind == FileSystemEntityType.notFound || index == parts.length - 1) {
        return kind;
      }
      if (kind != FileSystemEntityType.directory) _badRecovery();
    }
    return FileSystemEntityType.notFound;
  }

  static Never _badRecovery() => throw const BackupRecoveryBlocked();

  // Terminal rename precedes cleanup so a crash during cleanup cannot cause
  // a completed restore to be interpreted as interrupted at next startup.
  static Future<void> _retire(Directory work) async {
    final name = work.uri.pathSegments.where((part) => part.isNotEmpty).last;
    final retired = await work.rename(
      '${work.parent.path}/.ocf-backup-retired-${name.substring(_workPrefix.length)}',
    );
    try {
      await retired.delete(recursive: true);
    } on FileSystemException {
      // Retired journals are inert even when cleanup is deferred.
    }
  }

  static void _deleteAddition(Directory root, _Addition item) {
    if (item.directory) {
      Directory('${root.path}/${item.path}').deleteSync(recursive: true);
    } else {
      File('${root.path}/${item.path}').deleteSync();
    }
  }

  /// Call only under writer exclusion after archive and semantic review.
  /// The caller supplies reviewed record patches and validates their new media
  /// references against the installed destination before record publication.
  static Future<int> installReviewed({
    required Directory stage,
    required Directory target,
    required NativeBackupPlan plan,
    List<NativeBackupRecordPatch> recordPatches = const [],
    Future<void> Function(Directory)? verifyInstalledRecords,
    bool Function()? cancelled,
    Future<int> Function()? availableBytes,
  }) async {
    void check() {
      if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
    }

    check();
    await plan.verifyCurrent(target);
    final paths = plan.newFiles.toList();
    final patches = List<NativeBackupRecordPatch>.of(recordPatches);
    final reviewed = plan.groups
        .where(
          (group) =>
              group.disposition == BackupRestoreDisposition.requiresRecordMerge,
        )
        .map((group) => group.id)
        .toSet();
    if (patches.isNotEmpty &&
        (verifyInstalledRecords == null ||
            patches.any(
              (patch) => !reviewed.contains(patch.record.fileName),
            ))) {
      throw const FormatException('Restore records are not ready to publish.');
    }
    if (paths.isEmpty && patches.isEmpty) return 0;
    await plan.inventory.verifyStageLayout(stage);
    final root = Directory(await target.resolveSymbolicLinks());
    if (availableBytes != null) {
      // The decoded review already exists. Only new payload, journal images,
      // and one transient publication or rollback image need more space.
      const reserve = 8 * 1024 * 1024;
      var needed = reserve + NativeBackupInventory.maxIndexBytes;
      for (final path in paths) {
        needed += plan.inventory.entries[path]!.size;
      }
      var imageHeadroom = 0;
      for (final patch in patches) {
        final before = patch.beforeBytes?.length ?? 0;
        final after = patch.afterBytes.length;
        needed += before + after;
        if (before > imageHeadroom) imageHeadroom = before;
        if (after > imageHeadroom) imageHeadroom = after;
      }
      needed += imageHeadroom;
      final available = await availableBytes();
      check();
      if (available < 0) {
        throw const NativeBackupSpaceException.reviewUnavailable();
      }
      if (available < needed) {
        const mib = 1024 * 1024;
        final extraMiB = (needed - available + mib - 1) ~/ mib;
        throw NativeBackupSpaceException.restore(extraMiB);
      }
    }
    final work = await root.createTemp(_workPrefix);
    var preserveJournal = false;
    final created = <Directory>[];
    try {
      for (final path in paths) {
        check();
        final input = File('${stage.path}/$path');
        final out = File('${work.path}/$path');
        final expected = plan.inventory.entries[path]!;
        await out.parent.create(recursive: true);
        final handle = await out.open(mode: FileMode.writeOnly);
        final digest = _Digest();
        final hash = sha256.startChunkedConversion(digest);
        var written = 0;
        try {
          await for (final chunk in input.openRead()) {
            check();
            written += chunk.length;
            if (written > expected.size) _badSource();
            hash.add(chunk);
            await handle.writeFrom(chunk);
          }
          hash.close();
          if (written != expected.size ||
              digest.value.toString() != expected.hash) {
            _badSource();
          }
          await handle.flush();
        } finally {
          await handle.close();
        }
      }

      // Re-check after the potentially long copy. No existing target should
      // be renamed or deleted, including files which were already identical.
      await plan.verifyCurrent(root);
      final records = await NativeBackupRecordJournal.stage(work, patches);
      for (final patch in patches) {
        await patch.verifyCurrent(root);
      }
      final additions = {
        'format': 'ocf-native-backup',
        'version': 1,
        'files': [
          for (final path in paths)
            {
              'path': path,
              'bytes': plan.inventory.entries[path]!.size,
              'sha256': plan.inventory.entries[path]!.hash,
            },
        ],
      };
      final descriptor = records.descriptor;
      final receipt = utf8.encode(
        jsonEncode(
          descriptor.isEmpty
              ? additions
              : {
                  'format': 'ocf-restore-transaction',
                  'version': 1,
                  'added': additions,
                  'records': descriptor,
                },
        ),
      );
      if (receipt.length > NativeBackupInventory.maxIndexBytes) _badSource();
      final journalDraft = await File('${work.path}/restore-ready.tmp')
          .writeAsBytes(receipt, flush: true);
      await journalDraft.rename('${work.path}/$_ready');
      for (final group in plan.groups) {
        if (group.disposition != BackupRestoreDisposition.add) continue;
        check();
        if (group.id.startsWith('session-packs/')) {
          _prepareDestination(root, group.id, created);
          Directory('${work.path}/${group.id}')
              .renameSync('${root.path}/${group.id}');
        } else {
          // Install content before metadata, so library discovery never
          // sees a sidecar before its corresponding audio.
          for (final path in group.files.toList()..sort()) {
            _prepareDestination(root, path, created);
            File('${work.path}/$path').renameSync('${root.path}/$path');
          }
        }
      }
      if (descriptor.isNotEmpty) {
        check();
        await verifyInstalledRecords!(root);
        await records.publish(root, checkpoint: check);
      }
      check();
      await _retire(work);
      return paths.length;
    } catch (_) {
      try {
        await _recoverWork(root, work);
      } on Exception {
        preserveJournal = true;
        throw const FileSystemException(
          'Restore stopped. Some new files could not be rolled back safely.',
        );
      }
      for (final folder in created.reversed) {
        try {
          if (await FileSystemEntity.type(folder.path, followLinks: false) ==
                  FileSystemEntityType.directory &&
              await folder.list(followLinks: false).isEmpty) {
            await folder.delete();
          }
        } on FileSystemException {
          // A left-over empty directory does not affect existing data.
        }
      }
      rethrow;
    } finally {
      if (!preserveJournal && await work.exists()) await _retire(work);
    }
  }

  static Never _badSource() =>
      throw const FormatException('Backup files changed after review.');

  static void _prepareDestination(
    Directory root,
    String relative,
    List<Directory> created,
  ) {
    final parts = relative.split('/');
    var parent = root.path;
    for (final part in parts.take(parts.length - 1)) {
      parent = '$parent/$part';
      final kind = FileSystemEntity.typeSync(parent, followLinks: false);
      if (kind == FileSystemEntityType.notFound) {
        created.add(Directory(parent)..createSync());
      } else if (kind != FileSystemEntityType.directory) {
        throw const FormatException(
          'Restore destination is no longer a local folder.',
        );
      }
    }
    if (FileSystemEntity.typeSync(
          '$parent/${parts.last}',
          followLinks: false,
        ) !=
        FileSystemEntityType.notFound) {
      throw const FormatException(
        'A restore destination appeared. Review the backup again.',
      );
    }
  }

  static Future<bool> _isOurAddition(
    Directory root,
    String path,
    List<String> files,
    bool directory,
    NativeBackupInventory inventory,
  ) async {
    String portable(String path) => Platform.isWindows
        ? path.replaceAll(String.fromCharCode(92), '/')
        : path;
    if (directory) {
      final folder = Directory('${root.path}/$path');
      if (await FileSystemEntity.type(folder.path, followLinks: false) !=
          FileSystemEntityType.directory)
        return false;
      final expectedPaths = <String>{
        for (final member in files) portable(File('${root.path}/$member').path),
      };
      final expectedDirectories = <String>{};
      for (final member in files) {
        final parts = member.split('/');
        for (var i = path.split('/').length + 1; i < parts.length; i++) {
          expectedDirectories.add(
            portable('${root.path}/${parts.take(i).join('/')}'),
          );
        }
      }
      await for (final entry in folder.list(
        recursive: true,
        followLinks: false,
      )) {
        final path = portable(entry.path);
        if (entry is Directory && expectedDirectories.remove(path)) continue;
        if (entry is! File || !expectedPaths.remove(path)) return false;
      }
      if (expectedPaths.isNotEmpty || expectedDirectories.isNotEmpty)
        return false;
    }
    for (final member in files) {
      final file = File('${root.path}/$member');
      final expected = inventory.entries[member]!;
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await file.length() != expected.size ||
          (await sha256.bind(file.openRead()).first).toString() !=
              expected.hash)
        return false;
    }
    return true;
  }
}

final class _Digest implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
