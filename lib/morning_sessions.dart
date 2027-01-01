// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'media.dart';
import 'mix.dart';
import 'portable_store_access.dart';
import 'saved_bed_replacement.dart';
import 'session_artwork.dart';
import 'session_pack.dart';
import 'session_zip.dart';
import 'timeline.dart';
import 'web_backup_store.dart';

final savedSessionIdPattern = RegExp(r'^[a-f0-9]{64}$');

/// Serialize saving a reference and removing its source. The backup lease alone
/// does not serialize ordinary operations against each other.
final class SavedRecipeAccess {
  static final _pending = <String, Future<void>>{};

  static Future<T> write<T>(Directory root, Future<T> Function() operation) =>
      PortableStoreAccess.write(root, () async {
        final resolved = await root.resolveSymbolicLinks();
        final key = Platform.isWindows ? resolved.toLowerCase() : resolved;
        final previous = _pending[key];
        final next = Completer<void>();
        _pending[key] = next.future;
        try {
          if (previous != null) await previous;
          return await operation();
        } finally {
          next.complete();
          if (identical(_pending[key], next.future)) _pending.remove(key);
        }
      });
}

Future<PackRecipe> readSavedSessionRecipe(Directory folder) async {
  final file = File('${folder.path}/session.json');
  if (await FileSystemEntity.type(folder.path, followLinks: false) !=
          FileSystemEntityType.directory ||
      await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await file.length() > SessionZip.maxMetadata) {
    throw const FormatException('Saved session recipe is unavailable.');
  }
  final data = jsonDecode(await file.readAsString());
  if (data is! Map<String, Object?>) {
    throw const FormatException('Saved session recipe is unavailable.');
  }
  return PackRecipe.decode(data);
}

final class MorningSession {
  const MorningSession._(
    this.id,
    this.title,
    this.recipe,
    this.missingKeys,
    this.unavailableReason,
    this.artwork,
  );
  final String id;
  final String title;
  final PackRecipe? recipe;
  final Set<String> missingKeys;
  final String? unavailableReason;
  final Uint8List? artwork;
  bool get playable => unavailableReason == null;
}

/// A local shelf of existing portable sessions, with an explicitly chosen,
/// ordered subset for My Morning. Saving references never copies source audio.
final class MorningSessionStore {
  const MorningSessionStore(this.library);
  final ManagedLibrary library;

  Directory get _packs => Directory('${library.root.path}/session-packs');
  WebBackupStore get _settings => WebBackupStore(library.root);

  Future<MorningSession> saveTimeline(
    SessionTimeline timeline, {
    List<LocalAudio>? media,
    Uint8List? artwork,
  }) => _save(
    timeline.title,
    MixDraft()..noise = null,
    timeline: timeline,
    media: media,
    artwork: artwork,
  );

  Future<MorningSession> replaceNamedTimeline(
    String id,
    SessionTimeline timeline, {
    Uint8List? artwork,
  }) => _save(
    timeline.title,
    MixDraft()..noise = null,
    timeline: timeline,
    artwork: artwork,
    replaceId: id,
  );

  Future<MorningSession> replaceNamedTimelineBed(
    MorningSession reviewed, {
    required String oldKey,
    required String newKey,
  }) {
    final timeline = reviewed.recipe?.timeline;
    if (timeline == null) {
      throw const FormatException('This saved session is not an editable timeline.');
    }
    return _save(
      timeline.title,
      MixDraft()..noise = null,
      timeline: timeline,
      replaceId: reviewed.id,
      replaceBed: (oldKey: oldKey, newKey: newKey),
    );
  }

  Future<MorningSession> saveMix(
    String title,
    MixDraft draft, {
    List<LocalAudio>? media,
    Uint8List? artwork,
  }) => _save(
    title.trim(),
    MixDraft.decode(draft.encode()),
    media: media,
    artwork: artwork,
  );

  Future<MorningSession> replaceNamedMix(
    String id,
    String title,
    MixDraft draft,
  ) => _save(
    title.trim(),
    MixDraft.decode(draft.encode()),
    replaceId: id,
  );

  /// Only locally owned recipe-only sessions can be removed here. The
  /// session has no private audio of its own, and shared Library files are
  /// never modified.
  Future<void> deleteLocalSession(String id) =>
      SavedRecipeAccess.write(library.root, () async {
        await _checkPacks();
        final folder = await _localRecipeFolder(id);
        await _settings.removeSavedSessionReferences(id);
        // Retire the one validated entry atomically before clearing its
        // verified recipe and optional cover. Never follow a foreign path.
        final retired = await _packs.createTemp('.removed-session-');
        try {
          final moved = await folder.rename('${retired.path}/$id');
          await moved.delete(recursive: true);
        } finally {
          if (await retired.exists() && await retired.list().isEmpty) {
            await retired.delete();
          }
        }
      });

  Future<bool> canDeleteLocalSession(String id) async {
    try {
      await PortableStoreAccess.read(library.root, () => _localRecipeFolder(id));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<MorningSession> _save(
    String title,
    MixDraft mix, {
    SessionTimeline? timeline,
    List<LocalAudio>? media,
    Uint8List? artwork,
    String? replaceId,
    ({String oldKey, String newKey})? replaceBed,
  }) async {
    final requestedCover = artwork == null ? null : Uint8List.fromList(artwork);
    if (requestedCover != null) await verifyPortableArtwork(requestedCover);
    await library.root.create(recursive: true);
    return SavedRecipeAccess.write(library.root, () async {
      if (timeline?.blocks.isEmpty == true) {
        throw const FormatException('Add a block before saving this session.');
      }
      await _checkPacks();
      final original = replaceId == null
          ? null
          : await _editableFolder(replaceId, timeline: timeline != null);
      var cover = requestedCover;
      if (original != null && (timeline == null || replaceBed != null)) {
        final recipe = await readSavedSessionRecipe(original);
        if (recipe.extensions.containsKey('artwork')) {
          cover = await _cover(original, recipe);
          if (cover == null) {
            throw FormatException(
              timeline == null
                  ? 'Restore the saved cover artwork before editing this mix.'
                  : 'Restore the saved cover artwork before editing this session.',
            );
          }
        }
      }
      final actual = await _inventory();
      if (replaceBed != null) {
        final reviewedCurrent = (await readSavedSessionRecipe(original!)).timeline!;
        timeline = replaceSavedBeds(
          reviewedCurrent,
          replaceBed.oldKey,
          replaceBed.newKey,
          actual,
        );
      }
      final keys =
          (timeline?.sources ?? mix.sourceKeys).toList()
            ..sort();
      if (timeline == null && keys.isEmpty && mix.noise == null) {
        throw const FormatException('Add a source before saving this mix.');
      }
      final permitted = media?.map((audio) => audio.key).toSet();
      for (final key in keys) {
        if (!actual.containsKey(key) ||
            (permitted != null && !RealtimeFocusAudio.known(key) && !permitted.contains(key))) {
          throw const FormatException(
            'Restore the missing audio before saving this session.',
          );
        }
      }
      timeline?.resolveDurations(actual);
      final recipe = PackRecipe.decode(
        PackRecipe(
          title,
          mix,
          [for (final key in keys) if (!RealtimeFocusAudio.known(key)) actual[key]!],
          const {},
          {
            if (cover != null)
              'artwork': {
                'path': SessionZip.coverPath,
                'sizeBytes': cover.length,
                'sha256': sha256.convert(cover).toString(),
              },
          },
          timeline,
        ).encode(),
      );
      final bytes = utf8.encode(jsonEncode(recipe.encode()));
      if (bytes.length > SessionZip.maxMetadata) {
        throw const FormatException('This session recipe is too large.');
      }
      final id = sha256.convert(bytes).toString();
      await _packs.create();
      final destination = Directory('${_packs.path}/$id');
      final kind = await FileSystemEntity.type(
        destination.path,
        followLinks: false,
      );
      if (kind == FileSystemEntityType.notFound) {
        final stage = await _packs.createTemp('.named-session-');
        try {
          await File('${stage.path}/session.json')
              .writeAsBytes(bytes, flush: true);
          if (cover != null) {
            final file = File('${stage.path}/${SessionZip.coverPath}');
            await file.parent.create();
            await file.writeAsBytes(cover, flush: true);
          }
          await stage.rename(destination.path);
        } finally {
          if (await stage.exists()) await stage.delete(recursive: true);
        }
      } else {
        if (original != null && timeline == null && replaceId != id) {
          throw const FormatException(
            'An identical saved mix already exists. Change the name or mix settings.',
          );
        }
        if (replaceBed != null && replaceId != id) {
          throw const FormatException(
            'An identical saved session already exists. No sessions or shortcuts were changed.',
          );
        }
        final old = await readSavedSessionRecipe(destination);
        if (jsonEncode(old.encode()) != utf8.decode(bytes) ||
            (cover != null && await _cover(destination, old) == null)) {
          throw const FormatException('Saved session does not match its ID.');
        }
      }
      if (original != null && replaceId != id) {
        // New recipe is durable first. A failed/interrupted rename leaves both
        // recipes and never leaves My Morning pointing at a missing file.
        await _settings.replaceSavedSessionReferences(replaceId!, id);
        await _retireReplacedRecipe(original, replaceId);
      }
      return _describe(id, recipe, actual, cover);
    });
  }

  Future<Directory> _localRecipeFolder(String id) async {
    if (!savedSessionIdPattern.hasMatch(id)) {
      throw const FormatException('Invalid saved session ID.');
    }
    await _checkPacks();
    final folder = Directory('${_packs.path}/$id');
    final recipe = await readSavedSessionRecipe(folder);
    final bytes = await File('${folder.path}/session.json').readAsBytes();
    if (recipe.included.isNotEmpty ||
        sha256.convert(bytes).toString() != id) {
      throw const FormatException('This session has protected imported files.');
    }
    await for (final entry in folder.list(followLinks: false)) {
      final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (name == 'session.json' && entry is File) continue;
      if (name == 'artwork' && entry is Directory) {
        await for (final image in entry.list(followLinks: false)) {
          if (image is! File ||
              image.path.replaceAll('\\', '/').split('/').last != SessionZip.coverPath.split('/').last) {
            throw const FormatException('This session contains files that could not be safely removed.');
          }
        }
        continue;
      }
      throw const FormatException('This session contains files that could not be safely removed.');
    }
    return folder;
  }

  Future<Directory> _editableFolder(String id, {required bool timeline}) async {
    final folder = await _localRecipeFolder(id);
    final recipe = await readSavedSessionRecipe(folder);
    if ((recipe.timeline != null) != timeline) {
      throw FormatException(timeline
          ? 'This session is not an editable named timeline.'
          : 'This session is not an editable named mix.');
    }
    return folder;
  }

  Future<void> _retireReplacedRecipe(Directory original, String id) async {
    // A recipe can return to exactly the same content hash after a later
    // edit. An independent history slot must not make it read-only again.
    final history = await _packs.createTemp('.previous-$id-');
    try {
      await original.rename('${history.path}/$id');
    } catch (_) {
      await history.delete();
      rethrow;
    }
  }

  Future<bool> canEditNamedTimeline(String id) async {
    try {
      await PortableStoreAccess.read(library.root, () => _editableFolder(id, timeline: true));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<MorningSession>> list() =>
      PortableStoreAccess.read(library.root, () async {
        if (!await _checkPacks()) return const [];
        final inventory = await _inventory();
        final result = <MorningSession>[];
        await for (final entry in _packs.list(followLinks: false)) {
          final id = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
          if (!savedSessionIdPattern.hasMatch(id)) continue;
          result.add(await _lookup(id, inventory));
        }
        return result..sort((a, b) {
          final title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          return title == 0 ? a.id.compareTo(b.id) : title;
        });
      });

  Future<Set<String>> favoriteIds() async =>
      (await _settings.timelineFavorites()).toSet();

  Future<List<MorningSession>> favorites() =>
      PortableStoreAccess.read(library.root, () async {
        final ids = await _settings.timelineFavorites();
        if (ids.isEmpty) return const [];
        final exists = await _checkPacks();
        final inventory = exists ? await _inventory() : <String, LocalAudio>{};
        return [
          for (final id in ids)
            exists ? await _lookup(id, inventory) : _unavailable(id),
        ];
      });

  /// Only a reviewed saved timeline can become a favorite. A missing audio
  /// dependency does not erase the link. Unfavoriting a stale reference is safe.
  Future<void> favorite(String id, bool selected) =>
      SavedRecipeAccess.write(library.root, () async {
        if (!savedSessionIdPattern.hasMatch(id)) {
          throw const FormatException('Invalid saved session ID.');
        }
        if (selected &&
            (!await _checkPacks() ||
                (await _lookup(id, await _inventory())).recipe?.timeline ==
                    null)) {
          throw const FormatException('Restore this session before adding it.');
        }
        await _settings.setTimelineFavorite(id, selected);
      });

  Future<Set<String>> pinnedIds() async =>
      (await _settings.morningPins()).toSet();

  Future<List<MorningSession>> pinned() =>
      PortableStoreAccess.read(library.root, () async {
        final ids = await _settings.morningPins();
        if (ids.isEmpty) return const [];
        final exists = await _checkPacks();
        final inventory = exists ? await _inventory() : <String, LocalAudio>{};
        return [
          for (final id in ids)
            exists ? await _lookup(id, inventory) : _unavailable(id),
        ];
      });

  /// Reload before playback so stale UI cannot start a missing session.
  Future<MorningSession> load(String id) =>
      PortableStoreAccess.read(library.root, () async {
        if (!savedSessionIdPattern.hasMatch(id)) {
          throw const FormatException('Invalid saved session ID.');
        }
        if (!await _checkPacks()) return _unavailable(id);
        return _lookup(id, await _inventory(), includeArtwork: true);
      });

  Future<void> pin(String id) =>
      SavedRecipeAccess.write(library.root, () async {
        if (!savedSessionIdPattern.hasMatch(id)) {
          throw const FormatException('Invalid saved session ID.');
        }
        if (!await _checkPacks() ||
            !(await _lookup(id, await _inventory())).playable) {
          throw const FormatException('Restore this session before adding it.');
        }
        await _settings.setMorningPin(id, true);
      });

  Future<void> unpin(String id) => _settings.setMorningPin(id, false);

  Future<bool> _checkPacks() async {
    final kind = await FileSystemEntity.type(_packs.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return false;
    if (kind != FileSystemEntityType.directory) {
      throw const FormatException('Saved session storage is unavailable.');
    }
    return true;
  }

  Future<bool> movePin(
    List<String> displayed,
    String id, {
    required bool earlier,
  }) => _settings.moveMorningPin(displayed, id, earlier: earlier);

  Future<Map<String, LocalAudio>> _inventory() async {
    final rows = await library.list();
    final result = <String, LocalAudio>{...RealtimeFocusAudio.available};
    for (final audio in rows) {
      final path = File(library.pathOf(audio));
      if (await FileSystemEntity.type(path.parent.path, followLinks: false) ==
              FileSystemEntityType.directory &&
          await FileSystemEntity.type(path.path, followLinks: false) ==
              FileSystemEntityType.file) {
        result[audio.key] = audio;
      }
    }
    return result;
  }

  Future<MorningSession> _lookup(
    String id,
    Map<String, LocalAudio> inventory, {
    bool includeArtwork = false,
  }) async {
    try {
      final folder = Directory('${_packs.path}/$id');
      final recipe = await readSavedSessionRecipe(folder);
      return _describe(
        id,
        recipe,
        inventory,
        includeArtwork ? await _cover(folder, recipe) : null,
      );
    } on FormatException {
      return _unavailable(id);
    } on FileSystemException {
      return _unavailable(id);
    }
  }

  static Future<Uint8List?> _cover(Directory folder, PackRecipe recipe) async {
    final meta = recipe.extensions['artwork'];
    if (meta is! Map<String, Object?> || meta['path'] != SessionZip.coverPath) {
      return null;
    }
    final file = File('${folder.path}/${SessionZip.coverPath}');
    try {
      if (await FileSystemEntity.type(file.parent.path, followLinks: false) !=
              FileSystemEntityType.directory ||
          await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file) {
        return null;
      }
      final reader = await file.open();
      final Uint8List bytes;
      try {
        bytes = await reader.read(maxPortableArtwork + 1);
      } finally {
        await reader.close();
      }
      if (bytes.length != meta['sizeBytes'] ||
          sha256.convert(bytes).toString() != meta['sha256']) {
        return null;
      }
      await verifyPortableArtwork(bytes);
      return bytes;
    } on FormatException {
      // An invalid or absent cover does not prevent valid audio playback.
      return null;
    } on FileSystemException {
      return null;
    }
  }

  static MorningSession _unavailable(String id) => MorningSession._(
    id,
    'Unavailable saved session',
    null,
    const {},
    'Restore the saved session or remove it from My Morning.',
    null,
  );

  static MorningSession _describe(
    String id,
    PackRecipe recipe,
    Map<String, LocalAudio> inventory,
    Uint8List? artwork,
  ) {
    final missing = {
      ...recipe.liveSources.where((key) => !inventory.containsKey(key)),
      for (final audio in recipe.media)
        if (!inventory.containsKey(audio.key)) audio.key,
    };
    String? reason;
    if (missing.isNotEmpty) {
      reason = 'Restore the missing audio to play this session.';
    } else {
      try {
        recipe.timeline?.resolveDurations(inventory);
      } on FormatException catch (error) {
        reason = error.message;
      }
    }
    return MorningSession._(
      id,
      recipe.title,
      recipe,
      Set.unmodifiable(missing),
      reason,
      artwork,
    );
  }
}
