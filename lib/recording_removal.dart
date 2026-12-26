// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'library_action_issue.dart';
import 'focus_journey_store.dart';

import 'media.dart';
import 'mix.dart';
import 'personal_takes.dart';
import 'timeline.dart';
import 'morning_sessions.dart';

typedef SavedAudioReference = ({String id, String title, bool imported});

/// Timeline blocks do not have durable IDs. Match both their original
/// position and complete recipe before opening an editor.
typedef TimelineAudioReference = ({
  String? timelineTitle,
  int index,
  String blockTitle,
  String recipe,
});

String timelineAudioReferenceLabel(TimelineAudioReference reference) {
  final block = 'Block ${reference.index + 1}: “${reference.blockTitle}”';
  return switch (reference.timelineTitle) {
    final title? => 'Working timeline “$title” · $block',
    null =>
      'Saved building block ${reference.index + 1}: “${reference.blockTitle}”',
  };
}

enum AudioReferenceKind {
  acceptedTemplateTake('an accepted template take'),
  savedMix('the saved mix'),
  openMix('the open mix'),
  workingTimelineBackground('the working timeline background'),
  savedFocusJourney('a saved editable Focus journey');

  const AudioReferenceKind(this.english);
  final String english;
}

class AudioInUse implements FormatException {
  AudioInUse(
    Set<String> other,
    List<SavedAudioReference> sessions, {
    List<TimelineAudioReference> blocks = const [],
    Set<AudioReferenceKind> kinds = const {},
  }) : opaqueOther = Set.unmodifiable(other),
       kinds = Set.unmodifiable(kinds),
       other = Set.unmodifiable({
         ...other,
         ...kinds.map((item) => item.english),
       }),
       sessions = List.unmodifiable(sessions),
       blocks = List.unmodifiable(blocks);

  final Set<String> other;
  final Set<String> opaqueOther;
  final Set<AudioReferenceKind> kinds;
  final List<SavedAudioReference> sessions;
  final List<TimelineAudioReference> blocks;

  @override
  String get message {
    final details = [
      ...other,
      ...blocks.map(timelineAudioReferenceLabel),
      for (final session in sessions)
        '${session.imported ? 'an imported session' : 'a saved session'} “${session.title}”',
    ];
    return 'This audio is used by ${details.join(', ')}. The audio was not deleted.';
  }

  @override
  int? get offset => null;

  @override
  Object? get source => null;

  @override
  String toString() => message;
}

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
      throw const LibraryActionException(
        LibraryActionIssue.protectedAudio,
        'This audio belongs to an imported session. Its files were not changed.',
      );
    }

    final references = await findAudioReferences(root, {key}, openMix: openMix);
    if (references != null) throw references;

    // These two short operations are synchronous so a UI inventory read cannot
    // interleave with the rename/unlink. The sidecar marker allows recovery if
    // the process exits between them. Never follow an unexpected file link.
    final sidecar = File('$path.json');
    final pending = File('$path.json.pending-delete');
    final audio = File(path);
    for (final expected in [sidecar, audio]) {
      if (FileSystemEntity.typeSync(expected.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const LibraryActionException(
          LibraryActionIssue.recordingUnavailable,
          'The selected recording is unavailable.',
        );
      }
    }
    if (FileSystemEntity.typeSync(pending.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const LibraryActionException(
        LibraryActionIssue.reopenBeforeDelete,
        'Reopen Library before trying again.',
      );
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

/// Finds durable app references, plus the caller's current mixer selection.
/// The caller must hold the appropriate removal lease across scan and commit.
Future<AudioInUse?> findAudioReferences(
  Directory root,
  Set<String> keys, {
  required Set<String> openMix,
  String? excludePack,
}) async {
  if (keys.isEmpty) return null;
  final blockers = <AudioReferenceKind>{};
  final savedSessions = <SavedAudioReference>[];
  final referencedBlocks = <TimelineAudioReference>[];
  try {
    final takeIndex = await PersonalTakeIndex(root).read();
    if (takeIndex.values.any(keys.contains))
      blockers.add(AudioReferenceKind.acceptedTemplateTake);
    final journeys = await FocusJourneyStore(root).list();
    if (journeys.any((journey) => journey.draft.sources.any(keys.contains))) {
      blockers.add(AudioReferenceKind.savedFocusJourney);
    }
    final timeline = await TimelineStore(root).read();
    if (keys.contains(timeline.timeline.backgroundAudioKey)) {
      blockers.add(AudioReferenceKind.workingTimelineBackground);
    }
    bool uses(SessionSegment block) =>
        block.sources.any(keys.contains) || keys.contains(block.bedOriginalKey);
    for (final (items, title) in [
      (timeline.timeline.blocks, timeline.timeline.title),
      (timeline.presets, null),
    ]) {
      for (final (index, block) in items.indexed) {
        if (uses(block)) {
          referencedBlocks.add((
            timelineTitle: title,
            index: index,
            blockTitle: block.title,
            recipe: jsonEncode(block.toJson()),
          ));
        }
      }
    }
    final savedMix = await MixDraft.load(root);
    if (savedMix?.files.any(keys.contains) == true)
      blockers.add(AudioReferenceKind.savedMix);
    if (openMix.any(keys.contains)) blockers.add(AudioReferenceKind.openMix);

    final packs = Directory('${root.path}/session-packs');
    final packsType = await FileSystemEntity.type(
      packs.path,
      followLinks: false,
    );
    if (packsType == FileSystemEntityType.directory) {
      await for (final folder in packs.list(followLinks: false)) {
        final id = folder.uri.pathSegments.where((p) => p.isNotEmpty).last;
        if (!savedSessionIdPattern.hasMatch(id) || id == excludePack) {
          continue;
        }
        if (folder is! Directory) {
          throw const FileSystemException('Unexpected session pack storage.');
        }
        final recipe = await readSavedSessionRecipe(folder);
        var imported = recipe.included.any(keys.contains);
        if (!imported && excludePack == null) {
          for (final key in keys) {
            if (await FileSystemEntity.type(
                  '${folder.path}/media/$key',
                  followLinks: false,
                ) !=
                FileSystemEntityType.notFound) {
              imported = true;
              break;
            }
          }
        }
        if (imported ||
            recipe.media.any((audio) => keys.contains(audio.key)) ||
            recipe.timeline?.sources.any(keys.contains) == true ||
            recipe.timeline?.blocks.any(uses) == true) {
          savedSessions.add((id: id, title: recipe.title, imported: imported));
        }
      }
    } else if (packsType != FileSystemEntityType.notFound) {
      throw const FileSystemException('Unexpected session pack storage.');
    }
  } on Object {
    throw const LibraryActionException(
      LibraryActionIssue.referenceVerification,
      'Could not verify saved sessions or templates. The audio was not deleted.',
    );
  }
  if (blockers.isNotEmpty ||
      savedSessions.isNotEmpty ||
      referencedBlocks.isNotEmpty) {
    savedSessions.sort((a, b) {
      final title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      return title != 0 ? title : a.id.compareTo(b.id);
    });
    return AudioInUse(
      {},
      savedSessions,
      blocks: referencedBlocks,
      kinds: blockers,
    );
  }
  return null;
}
