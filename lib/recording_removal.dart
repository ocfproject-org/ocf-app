// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'media.dart';
import 'mix.dart';
import 'personal_takes.dart';
import 'timeline.dart';
import 'morning_sessions.dart';

/// Delete a local media item only after every app-owned live reference check.
class RecordingRemoval {
  const RecordingRemoval(this.library);

  final ManagedLibrary library;

  Future<void> remove(LocalAudio item, {Set<String> openMix = const {}}) =>
      SavedRecipeAccess.write(library.root, () => _remove(item, openMix));

  Future<void> _remove(LocalAudio item, Set<String> openMix) async {
    final root = library.root;
    final key = item.key;
    final canonicalMedia = '${root.path}/media';
    final path = '$canonicalMedia/$key';
    if (!RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$').hasMatch(key) ||
        !library.isStandalone(item) ||
        FileSystemEntity.typeSync(canonicalMedia, followLinks: false) !=
            FileSystemEntityType.directory) {
      throw const FormatException(
        'This audio belongs to an imported session. Its files were not changed.',
      );
    }

    final blockers = <String>{};
    try {
      final takeIndex = await PersonalTakeIndex(root).read();
      if (takeIndex.containsValue(key))
        blockers.add('an accepted template take');
      final timeline = await TimelineStore(root).read();
      bool uses(SessionSegment block) =>
          block.sources.contains(key) || block.bedOriginalKey == key;
      if (timeline.timeline.blocks.any(uses)) {
        blockers.add('the saved session timeline');
      }
      if (timeline.presets.any(uses)) {
        blockers.add('a saved building block');
      }
      final savedMix = await MixDraft.load(root);
      if (savedMix?.files.contains(key) == true) blockers.add('the saved mix');
      if (openMix.contains(key)) blockers.add('the open mix');

      final packs = Directory('${root.path}/session-packs');
      final packsType = await FileSystemEntity.type(
        packs.path,
        followLinks: false,
      );
      if (packsType == FileSystemEntityType.directory) {
        await for (final folder in packs.list(followLinks: false)) {
          final id = folder.uri.pathSegments.where((p) => p.isNotEmpty).last;
          if (!savedSessionIdPattern.hasMatch(id)) continue;
          if (folder is! Directory) {
            throw const FileSystemException('Unexpected session pack storage.');
          }
          if (await FileSystemEntity.type(
                '${folder.path}/media/$key',
                followLinks: false,
              ) !=
              FileSystemEntityType.notFound) {
            blockers.add('an imported session');
            break;
          }
          final recipe = await readSavedSessionRecipe(folder);
          if (recipe.media.any((audio) => audio.key == key) ||
              recipe.timeline?.blocks.any(uses) == true) {
            blockers.add('a saved session');
            break;
          }
        }
      } else if (packsType != FileSystemEntityType.notFound) {
        throw const FileSystemException('Unexpected session pack storage.');
      }
    } on Object {
      throw const FormatException(
        'Could not verify saved sessions or templates. The audio was not deleted.',
      );
    }
    if (blockers.isNotEmpty) {
      throw FormatException(
        'This audio is used by ${blockers.join(', ')}. The audio was not deleted.',
      );
    }

    // These two short operations are synchronous so a UI inventory read cannot
    // interleave with the rename/unlink. The sidecar marker allows recovery if
    // the process exits between them. Never follow an unexpected file link.
    final sidecar = File('$path.json');
    final pending = File('$path.json.pending-delete');
    final audio = File(path);
    for (final expected in [sidecar, audio]) {
      if (FileSystemEntity.typeSync(expected.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const FormatException('The selected recording is unavailable.');
      }
    }
    if (FileSystemEntity.typeSync(pending.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FormatException('Reopen Library before trying again.');
    }
    sidecar.renameSync(pending.path);
    try {
      audio.deleteSync();
    } on FileSystemException {
      pending.renameSync(sidecar.path);
      rethrow;
    }
    try {
      pending.deleteSync();
    } on FileSystemException {
      // The authorized audio deletion is complete; a later inventory scan
      // can clean up the small marker.
    }
  }
}
