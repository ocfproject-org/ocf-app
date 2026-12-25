// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'focus_journey.dart';
import 'morning_sessions.dart';
import 'portable_store_access.dart';

const focusJourneyMaxBytes = 256 * 1024;
final _id = RegExp(r'^[a-f0-9]{32}$');

class SavedFocusJourney {
  const SavedFocusJourney({
    required this.id,
    required this.revision,
    required this.draft,
  });

  final String id, revision;
  final FocusJourneyDraft draft;
}

Future<List<int>> _readBytes(File file) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw const FormatException('Focus journey recipe is missing.');
  }
  final input = await file.open();
  try {
    final bytes = await input.read(focusJourneyMaxBytes + 1);
    if (bytes.length > focusJourneyMaxBytes) {
      throw const FormatException('Focus journey recipe is too large.');
    }
    return bytes;
  } finally {
    await input.close();
  }
}

Future<FocusJourneyDraft> readFocusJourneyRecipe(File file) async =>
    FocusJourneyDraft.decode(utf8.decode(await _readBytes(file)));

Future<List<int>> _encoded(FocusJourneyDraft value) async {
  final bytes = utf8.encode(value.encode());
  if (bytes.length > focusJourneyMaxBytes) {
    throw const FormatException('Focus journey recipe is too large.');
  }
  return bytes;
}

/// Own collection of editable recipe snapshots, separate from compiled
/// timeline packs. Review/export never writes here; the listener explicitly
/// saves or accepts import. Updates are revision-checked and atomically
/// replaced; competing saves cannot silently rewrite another draft.
class FocusJourneyStore {
  const FocusJourneyStore(this.root);
  final Directory root;
  Directory get _folder => Directory('${root.path}/focus-journeys');

  Future<void> _directory({required bool create}) async {
    final kind = await FileSystemEntity.type(_folder.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound && create) {
      await _folder.create();
      return;
    }
    if (kind != FileSystemEntityType.directory &&
        kind != FileSystemEntityType.notFound) {
      throw const FormatException('Focus journey storage is unavailable.');
    }
  }

  File _file(String id) {
    if (!_id.hasMatch(id))
      throw const FormatException('Invalid journey identifier.');
    return File('${_folder.path}/$id.json');
  }

  Future<SavedFocusJourney> _load(String id) async {
    await _directory(create: false);
    final bytes = await _readBytes(_file(id));
    return SavedFocusJourney(
      id: id,
      revision: sha256.convert(bytes).toString(),
      draft: FocusJourneyDraft.decode(utf8.decode(bytes)),
    );
  }

  Future<SavedFocusJourney> load(String id) =>
      PortableStoreAccess.read(root, () => _load(id));

  Future<List<SavedFocusJourney>> list() =>
      PortableStoreAccess.read(root, () async {
        await _directory(create: false);
        if (!await _folder.exists()) return [];
        final records = <SavedFocusJourney>[];
        await for (final item in _folder.list(followLinks: false)) {
          final name = item.uri.pathSegments.last;
          if (!name.endsWith('.json')) continue;
          final id = name.substring(0, name.length - 5);
          if (!_id.hasMatch(id)) continue;
          if (records.length >= 256) {
            throw const FormatException('Too many saved Focus journeys.');
          }
          records.add(await _load(id));
        }
        records.sort((a, b) => a.draft.title.compareTo(b.draft.title));
        return records;
      });

  Future<SavedFocusJourney> save(
    FocusJourneyDraft draft, {
    SavedFocusJourney? previous,
  }) => SavedRecipeAccess.write(root, () async {
    final bytes = await _encoded(draft);
    await _directory(create: true);
    final random = Random.secure();
    final id =
        previous?.id ??
        List.generate(
          16,
          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
    final file = _file(id);
    if (previous != null) {
      if ((await _load(id)).revision != previous.revision) {
        throw const FormatException(
          'The saved journey changed. Reopen it before saving.',
        );
      }
    } else {
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const FormatException(
          'The saved journey identifier is already in use.',
        );
      }
      var count = 0;
      await for (final item in _folder.list(followLinks: false)) {
        if (item.uri.pathSegments.last.endsWith('.json')) count++;
      }
      if (count >= 256)
        throw const FormatException('Too many saved Focus journeys.');
    }
    final stage = await _folder.createTemp('.save-');
    try {
      final temporary = await File('${stage.path}/draft.json')
          .writeAsBytes(bytes, flush: true);
      await temporary.rename(file.path);
    } finally {
      await stage.delete(recursive: true);
    }
    return SavedFocusJourney(
      id: id,
      revision: sha256.convert(bytes).toString(),
      draft: draft,
    );
  });

  Future<void> remove(SavedFocusJourney reviewed) =>
      SavedRecipeAccess.write(root, () async {
        if ((await _load(reviewed.id)).revision != reviewed.revision) {
          throw const FormatException(
            'The saved journey changed. Reopen it before deleting.',
          );
        }
        // Local recipe only. Never remove selected audio.
        await _file(reviewed.id).delete();
      });
}

/// Explicitly chosen export destination, same plain JSON recipe. An
/// app-owned temporary file is used so partial writes are not delivered.
Future<void> writeFocusJourneyRecipe(
  File target,
  FocusJourneyDraft draft,
) async {
  final bytes = await _encoded(draft);
  final kind = await FileSystemEntity.type(target.path, followLinks: false);
  if (kind != FileSystemEntityType.notFound &&
      kind != FileSystemEntityType.file) {
    throw const FormatException('The selected export location is unavailable.');
  }
  final stage = await target.parent.createTemp('.ocf-journey-export-');
  try {
    final file = await File('${stage.path}/recipe.json')
        .writeAsBytes(bytes, flush: true);
    await file.rename(target.path);
  } finally {
    await stage.delete(recursive: true);
  }
}
