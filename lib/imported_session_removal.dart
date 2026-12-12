// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'media.dart';
import 'morning_sessions.dart';
import 'portable_store_access.dart';
import 'recording_removal.dart';
import 'session_artwork.dart';
import 'session_pack.dart';
import 'session_zip.dart';
import 'web_backup_store.dart';

final class ImportedCopyInUse implements Exception {
  const ImportedCopyInUse(this.references);
  final AudioInUse references;
}

final class ImportedSessionRemoval {
  const ImportedSessionRemoval(this.library);
  final ManagedLibrary library;

  Directory get _packs => Directory('${library.root.path}/session-packs');

  Future<bool> canRemove(String id) async {
    try {
      await PortableStoreAccess.read(library.root, () => _inspect(id));
      return true;
    } on Exception {
      return false;
    }
  }

  Future<void> remove(String id, {required Set<String> openMix}) =>
      PortableStoreAccess.exclusive(library.root, () async {
        final (folder, recipe, files, directories) = await _inspect(id);
        final atRisk = <String>{};
        for (final item in recipe.media) {
          if (recipe.included.contains(item.key) &&
              !await _hasUsableAlias(id, item)) {
            atRisk.add(item.key);
          }
        }
        final references = await findAudioReferences(
          library.root,
          atRisk,
          openMix: openMix,
          excludePack: id,
        );
        if (references != null) throw ImportedCopyInUse(references);

        final staged = await _packs.createTemp('.removed-import-');
        Directory? moved;
        try {
          moved = await folder.rename('${staged.path}/$id');
          try {
            await WebBackupStore(library.root)
                .removeMorningPinWithExclusiveLease(id);
          } catch (_) {
            await moved.rename(folder.path);
            rethrow;
          }
          // Delete only inspected app-owned paths. Never recursively walk a
          // directory, follow a link, or touch any picker/source location.
          for (final relative in files) {
            await File('${moved.path}/$relative').delete();
          }
          for (final relative in directories) {
            await Directory('${moved.path}/$relative').delete();
          }
          await moved.delete();
        } finally {
          if (await staged.list().isEmpty) await staged.delete();
        }
      });

  Future<(Directory, PackRecipe, Set<String>, Set<String>)> _inspect(
    String id,
  ) async {
    const unverified = FormatException(
      'This copy could not be verified as an imported session. Nothing was removed.',
    );
    if (!savedSessionIdPattern.hasMatch(id) ||
        await _type(_packs.path) != FileSystemEntityType.directory) {
      throw unverified;
    }
    final folder = Directory('${_packs.path}/$id');
    final recipe = await readSavedSessionRecipe(folder);
    final manifest = File('${folder.path}/session.json');
    // Native named recipes and indistinguishable recipe-only JSON imports use
    // this same ID. Keep them on the established recipe-only delete path.
    if (sha256.convert(await manifest.readAsBytes()).toString() == id) {
      throw unverified;
    }
    final files = <String>{
      'session.json',
      for (final key in recipe.included) ...['media/$key', 'media/$key.json'],
      if (recipe.extensions.containsKey('artwork')) SessionZip.coverPath,
    };
    final directories = {
      if (recipe.included.isNotEmpty) 'media',
      if (recipe.extensions.containsKey('artwork')) 'artwork',
    };
    final remaining = {...files};
    final pendingDirs = {...directories};
    await for (final item in folder.list(followLinks: false)) {
      final name = _name(item);
      if (item is File && remaining.remove(name)) continue;
      if (item is! Directory || !pendingDirs.remove(name)) throw unverified;
      await for (final child in item.list(followLinks: false)) {
        if (child is! File || !remaining.remove('$name/${_name(child)}')) {
          throw unverified;
        }
      }
    }
    if (remaining.isNotEmpty || pendingDirs.isNotEmpty) throw unverified;
    for (final key in recipe.included) {
      if ((await _metadata('${folder.path}/media', key)) == null) {
        throw unverified;
      }
    }
    if (recipe.extensions.containsKey('artwork')) {
      final info = recipe.extensions['artwork'];
      final file = File('${folder.path}/${SessionZip.coverPath}');
      if (info is! Map<String, Object?> ||
          info['path'] != SessionZip.coverPath ||
          info['sizeBytes'] != await file.length() ||
          await file.length() > maxPortableArtwork ||
          info['sha256'] !=
              (await sha256.bind(file.openRead()).first).toString()) {
        throw unverified;
      }
    }
    return (folder, recipe, files, directories);
  }

  // Match ManagedLibrary's standalone-first, then sorted pack precedence.
  // Don't accept a later alias if a corrupt preferred copy would mask it.
  Future<bool> _hasUsableAlias(String excluded, LocalAudio source) async {
    final candidates = <String>['${library.root.path}/media'];
    final otherPacks = await _packs
        .list(followLinks: false)
        .where(
          (entry) =>
              entry is Directory &&
              _name(entry) != excluded &&
              savedSessionIdPattern.hasMatch(_name(entry)),
        )
        .map((entry) => entry.path)
        .toList();
    candidates.addAll((otherPacks..sort()).map((path) => '$path/media'));
    for (final media in candidates) {
      // The normal inventory can see files under a linked media directory;
      // do not select a later alias while that preferred path is untrusted.
      if (await _type(media) == FileSystemEntityType.link) return false;
      final row = await _metadata(media, source.key);
      if (row == null) continue;
      final audio = File('$media/${source.key}');
      return row.role == source.role &&
          (row.seconds - source.seconds).abs() <= .025 &&
          await audio.length() <= ManagedLibrary.maxBytes &&
          (await sha256.bind(audio.openRead()).first).toString() ==
              source.sha256;
    }
    return false;
  }

  static Future<LocalAudio?> _metadata(String media, String key) async {
    if (await _type(media) != FileSystemEntityType.directory) return null;
    final side = File('$media/$key.json');
    if (await _type(side.path) != FileSystemEntityType.file ||
        await _type('$media/$key') != FileSystemEntityType.file ||
        await side.length() > 16384)
      return null;
    try {
      final value = jsonDecode(await side.readAsString());
      if (value is! Map<String, Object?>) return null;
      final row = LocalAudio.fromJson(value);
      return row.key == key ? row : null;
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  static String _name(FileSystemEntity entry) =>
      entry.uri.pathSegments.where((segment) => segment.isNotEmpty).last;

  static Future<FileSystemEntityType> _type(String path) =>
      FileSystemEntity.type(path, followLinks: false);
}
