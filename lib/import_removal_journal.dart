// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'portable_store_access.dart';
import 'session_pack.dart';
import 'session_zip.dart';
import 'web_backup.dart';
import 'web_backup_store.dart';

/// One deliberately named transaction per store. Do not scan legacy temporary
/// folders: they have no receipt to identify an owned copy or its commit state.
final class ImportRemovalJournal {
  ImportRemovalJournal(this.root)
    : packs = Directory('${root.path}/session-packs'),
      work = Directory('${root.path}/session-packs/.import-removal-v1');

  final Directory root, packs, work;

  static final _id = RegExp(r'^[a-f0-9]{64}$');
  static const _prepared = 'prepared.json';
  static const _committed = 'committed.json';
  static const _temporary = 'prepare.tmp';
  static const _retired = 'copy';
  static const _maxReceipt = 2 * SessionZip.maxMetadata;
  static const _blocked = FormatException(
    'An interrupted imported-copy removal could not be recovered safely. No unverified files were removed.',
  );

  static Future<void> recoverAtStartup(Directory root) =>
      PortableStoreAccess.exclusive(
        root,
        () => ImportRemovalJournal(root).recover(),
      );

  /// Call only while holding the store's exclusive lease. The copy remains
  /// recoverable until the prepared receipt is atomically renamed.
  Future<void> remove(String id) =>
      PortableStoreAccess.writeWithExclusiveLease(root, () => _remove(id));

  Future<void> _remove(String id) async {
    if (!_id.hasMatch(id)) throw _blocked;
    final installed = Directory('${packs.path}/$id');
    await _recover();
    // Refuse corrupt settings before moving the copy at all.
    nativeMorningPins(await WebBackupStore(root).load());
    final manifest = await _bytes(
      File('${installed.path}/session.json'),
      SessionZip.maxMetadata,
    );
    final receipt = _ImportRemovalReceipt.decode(
      jsonEncode({
        'format': 'ocf-import-removal-v1',
        'id': id,
        'manifest': base64Encode(manifest),
      }),
    );
    await _verifyCopy(installed, receipt, partial: false);
    await work.create();
    final ready = File('${work.path}/$_prepared');
    final pending = File('${work.path}/$_temporary');
    try {
      await pending.writeAsString(receipt.encode(), flush: true);
      await pending.rename(ready.path);
      await installed.rename('${work.path}/$_retired');
      // Commit before changing pins or deleting files. This distinguishes a
      // committed removal even if the original copy was never pinned.
      await ready.rename('${work.path}/$_committed');
    } catch (_) {
      await _recover();
      rethrow;
    }
    await _recover();
  }

  /// Recovery runs only inside the exclusive lease of this exact root.
  Future<void> recover() =>
      PortableStoreAccess.writeWithExclusiveLease(root, _recover);

  Future<void> _recover() async {
    final packType = await _kind(packs.path);
    if (packType == FileSystemEntityType.notFound) return;
    if (packType != FileSystemEntityType.directory) throw _blocked;
    final workType = await _kind(work.path);
    if (workType == FileSystemEntityType.notFound) return;
    if (workType != FileSystemEntityType.directory) throw _blocked;
    final entries = <String, FileSystemEntity>{
      await for (final item in work.list(followLinks: false)) _name(item): item,
    };
    final staged = entries.remove(_retired);
    final prepared = entries.remove(_prepared);
    final committed = entries.remove(_committed);
    final temporary = entries.remove(_temporary);
    if (entries.isNotEmpty ||
        (prepared != null && committed != null) ||
        (staged != null && staged is! Directory) ||
        (temporary != null && temporary is! File))
      throw _blocked;

    final entry = committed ?? prepared;
    if (entry == null) {
      // Before a receipt is written there can be no staged or purged copy.
      if (staged != null) throw _blocked;
      await temporary?.delete();
      await work.delete();
      return;
    }
    if (entry is! File || temporary != null) throw _blocked;
    final receipt = _ImportRemovalReceipt.decode(
      utf8.decode(await _bytes(entry, _maxReceipt)),
    );
    final installed = Directory('${packs.path}/${receipt.id}');
    final installedKind = await _kind(installed.path);
    if (committed == null) {
      if (staged != null) {
        if (installedKind != FileSystemEntityType.notFound) throw _blocked;
        await _verifyCopy(staged as Directory, receipt, partial: false);
        await staged.rename(installed.path);
      } else {
        if (installedKind != FileSystemEntityType.directory) throw _blocked;
        await _verifyCopy(installed, receipt, partial: false);
      }
    } else {
      // Never remove a live replacement or change a shortcut to one that
      // appeared while the old transaction was interrupted.
      if (installedKind != FileSystemEntityType.notFound) throw _blocked;
      if (staged != null) {
        await _verifyCopy(staged as Directory, receipt, partial: true);
      }
      await WebBackupStore(root).removeSavedSessionReferences(receipt.id, exclusive: true);
      if (staged != null) {
        for (final relative in receipt.files) {
          final file = File('${staged.path}/$relative');
          if (await _kind(file.path) == FileSystemEntityType.file)
            await file.delete();
        }
        for (final relative in receipt.directories) {
          final dir = Directory('${staged.path}/$relative');
          if (await _kind(dir.path) == FileSystemEntityType.directory)
            await dir.delete();
        }
        await staged.delete();
      }
    }
    // Receipt is last: a restart after partial deletion may still need its
    // sealed manifest to validate every path that's left.
    await entry.delete();
    await work.delete();
  }

  static Future<void> _verifyCopy(
    Directory folder,
    _ImportRemovalReceipt receipt, {
    required bool partial,
  }) async {
    if (await _kind(folder.path) != FileSystemEntityType.directory)
      throw _blocked;
    final files = {...receipt.files};
    final dirs = {...receipt.directories};
    await for (final entity in folder.list(followLinks: false)) {
      final name = _name(entity);
      if (entity is File && files.remove(name)) continue;
      if (entity is! Directory || !dirs.remove(name)) throw _blocked;
      await for (final leaf in entity.list(followLinks: false)) {
        if (leaf is! File || !files.remove('$name/${_name(leaf)}'))
          throw _blocked;
      }
    }
    if (!partial && (files.isNotEmpty || dirs.isNotEmpty)) throw _blocked;
    if (!files.contains('session.json')) {
      final present = await _bytes(
        File('${folder.path}/session.json'),
        SessionZip.maxMetadata,
      );
      if (base64Encode(present) != receipt.manifest) throw _blocked;
    }
  }

  static Future<List<int>> _bytes(File file, int limit) async {
    if (await _kind(file.path) != FileSystemEntityType.file ||
        await file.length() > limit)
      throw _blocked;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > limit) throw _blocked;
    return bytes;
  }

  static Future<FileSystemEntityType> _kind(String path) =>
      FileSystemEntity.type(path, followLinks: false);

  static String _name(FileSystemEntity entity) =>
      entity.uri.pathSegments.where((part) => part.isNotEmpty).last;
}

final class _ImportRemovalReceipt {
  _ImportRemovalReceipt(this.id, this.manifest, this.recipe);
  final String id, manifest;
  final PackRecipe recipe;

  static _ImportRemovalReceipt decode(String text) {
    final value = jsonDecode(text);
    if (value is! Map<String, Object?> ||
        value.length != 3 ||
        value['format'] != 'ocf-import-removal-v1' ||
        value['id'] is! String ||
        !ImportRemovalJournal._id.hasMatch(value['id']! as String) ||
        value['manifest'] is! String)
      throw ImportRemovalJournal._blocked;
    final id = value['id']! as String;
    final manifest = value['manifest']! as String;
    final bytes = base64Decode(manifest);
    if (bytes.isEmpty ||
        bytes.length > SessionZip.maxMetadata ||
        sha256.convert(bytes).toString() == id)
      throw ImportRemovalJournal._blocked;
    final recipe = jsonDecode(utf8.decode(bytes));
    if (recipe is! Map<String, Object?>) throw ImportRemovalJournal._blocked;
    return _ImportRemovalReceipt(id, manifest, PackRecipe.decode(recipe));
  }

  // The complete media leaves and optional cover derive from the verified
  // recipe, never from mutable relative paths in the receipt.
  Set<String> get files => {
    for (final key in recipe.included) ...['media/$key', 'media/$key.json'],
    if (recipe.extensions.containsKey('artwork')) SessionZip.coverPath,
    'session.json',
  };
  Set<String> get directories => {
    if (recipe.included.isNotEmpty) 'media',
    if (recipe.extensions.containsKey('artwork')) 'artwork',
  };

  String encode() => jsonEncode({
    'format': 'ocf-import-removal-v1',
    'id': id,
    'manifest': manifest,
  });
}
