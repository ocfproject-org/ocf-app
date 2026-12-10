// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'official.dart';

sealed class EditionStage {
  const EditionStage();
}

final class EditionTrack extends EditionStage {
  const EditionTrack(this.current, this.total, this.title);
  final int current, total;
  final String title;
}

final class EditionSmartPlay extends EditionStage {
  const EditionSmartPlay();
}

final class EditionVerified extends EditionStage {
  const EditionVerified();
}

typedef EditionProgress = void Function(
  int done,
  int total,
  EditionStage phase,
);

class OfflineEdition {
  OfflineEdition(List<OfficialAudio> recordings)
    : recordings = List.unmodifiable(recordings) {
    if (recordings.isEmpty ||
        recordings.length > 512 ||
        recordings.map((a) => a.assetId).toSet().length != recordings.length ||
        recordings.any(
          (a) =>
              a.tag != tag ||
              a.edition != version ||
              a.sourceCommit != recordings.first.sourceCommit ||
              a.manifestSha != manifest,
        )) {
      throw const FormatException(
        'The recording catalog mixed edition identities.',
      );
    }
  }
  final List<OfficialAudio> recordings;
  String get tag => recordings.first.tag;
  String get version => recordings.first.edition;
  String get manifest => recordings.first.manifestSha;
  int get originalBytes => recordings.fold(0, (total, a) => total + a.bytes);
  List<String> get assetIds =>
      recordings.map((a) => a.assetId).toList()..sort();

  static List<OfflineEdition> fromCatalog(List<OfficialAudio> catalog) {
    final grouped = <String, List<OfficialAudio>>{};
    for (final recording in catalog) {
      grouped.putIfAbsent(recording.tag, () => []).add(recording);
    }
    return grouped.values.map(OfflineEdition.new).toList();
  }
}

/// Additional edition family. The pack receipt is not installed until this
/// family and the exact release set of original recordings have finished.
class OfflineEditionSupplement {
  const OfflineEditionSupplement({
    required this.revision,
    required this.bytes,
    required this.fetch,
    required this.verify,
    required this.cancel,
    this.remaining,
    this.quickVerify,
  });
  final String? revision;
  final int bytes;
  final Future<void> Function(
    Directory,
    Future<void> Function(),
    void Function(int),
  )
  fetch;
  final Future<void> Function(Directory) verify;
  final Future<int> Function(Directory)? remaining;
  final Future<bool> Function(Directory)? quickVerify;
  final void Function() cancel;
}

class OfflineEditionStore {
  const OfflineEditionStore(this.root);
  final Directory root;
  Directory directory(OfflineEdition pack) =>
      OfficialTransfer.editionPath(root, pack.tag);

  Map<String, Object?> _receipt(OfflineEdition pack, String? smartRevision) => {
    'schema': 1,
    'tag': pack.tag,
    'edition': pack.version,
    'manifestSha256': pack.manifest,
    'smartRevision': smartRevision,
    'assets': pack.assetIds,
  };

  /// Cheap reopened status. The full hashes are checked at commit and each
  /// asset is rechecked at play/export. Missing files never look complete.
  Future<bool> isReady(OfflineEdition pack, {String? smartRevision}) async {
    final folder = directory(pack);
    final receipt = File('${folder.path}/ready.json');
    try {
      if (await FileSystemEntity.type(receipt.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await receipt.length() > 49152)
        return false;
      final row = jsonDecode(await receipt.readAsString());
      if (row is! Map<String, Object?> ||
          jsonEncode(row) != jsonEncode(_receipt(pack, smartRevision)))
        return false;
      for (final recording in pack.recordings) {
        final file = OfficialTransfer.editionAudioPath(folder, recording);
        if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await file.length() != recording.bytes)
          return false;
      }
      return true;
    } on FileSystemException {
      return false;
    } on FormatException {
      return false;
    }
  }

  /// Retain the exact local catalog membership after the hosted catalog
  /// changes. No derived URL or foreign path is ever imported.
  Future<List<OfficialAudio>> savedRecordings() async {
    final editions = Directory('${root.path}/official-editions');
    if (await FileSystemEntity.type(editions.path, followLinks: false) !=
        FileSystemEntityType.directory)
      return [];
    final results = <OfficialAudio>[];
    await for (final folder in editions.list(followLinks: false)) {
      if (folder is! Directory) continue;
      try {
        final meta = File('${folder.path}/catalog.json');
        if (await FileSystemEntity.type(meta.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await meta.length() > 1024 * 1024)
          continue;
        final data = jsonDecode(await meta.readAsString());
        if (data is! List || data.isEmpty || data.length > 512) continue;
        final rows = <OfficialAudio>[];
        for (final raw in data) {
          if (raw is! Map<String, Object?> ||
              raw['recording'] is! Map<String, Object?>) {
            throw const FormatException('Invalid edition catalog row.');
          }
          final voice = raw['stableVoiceId'];
          if (voice != null &&
              (voice is! String ||
                  !RegExp(r'^[A-Za-z0-9_.-]{1,100}$').hasMatch(voice))) {
            throw const FormatException('Invalid edition voice identity.');
          }
          final sibling = raw['flacSibling'];
          ({String id, String sha})? flac;
          if (sibling != null) {
            if (sibling is! Map<String, Object?> ||
                sibling['id'] is! String ||
                sibling['sha'] is! String ||
                !RegExp(r'^asset-[a-f0-9]{64}$')
                    .hasMatch(sibling['id']! as String) ||
                !RegExp(r'^[a-f0-9]{64}$')
                    .hasMatch(sibling['sha']! as String)) {
              throw const FormatException('Invalid edition sibling identity.');
            }
            flac = (
              id: sibling['id']! as String,
              sha: sibling['sha']! as String,
            );
          }
          rows.add(
            OfficialAudio.fromJson(
              raw['recording'] as Map<String, Object?>,
              stableVoiceId: voice as String?,
              flacSibling: flac,
            ),
          );
        }
        final pack = OfflineEdition(rows);
        if (directory(pack).absolute.path != folder.absolute.path) continue;
        final marker = File('${folder.path}/ready.json');
        if (await FileSystemEntity.type(marker.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await marker.length() > 49152)
          continue;
        final state = jsonDecode(await marker.readAsString());
        if (state is! Map<String, Object?>) continue;
        final revision = state['smartRevision'];
        if (revision != null && revision is! String) continue;
        if (!await isReady(pack, smartRevision: revision as String?)) continue;
        results.addAll(rows);
      } on FormatException {
        // Broken local metadata is not allowed to override the bundled catalog.
      } on FileSystemException {
        // A concurrent removal makes the edition unavailable.
      }
    }
    return results;
  }

  Future<int> remainingOriginalBytes(OfflineEdition pack) async {
    final folder = directory(pack);
    var remaining = 0;
    for (final a in pack.recordings) {
      final file = OfficialTransfer.editionAudioPath(folder, a);
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await file.length() != a.bytes) {
        remaining += a.bytes;
      }
    }
    return remaining;
  }

  Future<void> download(
    OfflineEdition pack, {
    required OfficialTransfer originals,
    OfflineEditionSupplement? supplement,
    required Future<void> Function(int neededBytes) checkEnvironment,
    required void Function() checkCancelled,
    required EditionProgress progress,
  }) async {
    final folder = directory(pack);
    final total = pack.originalBytes + (supplement?.bytes ?? 0);
    final remaining =
        await remainingOriginalBytes(pack) +
        (supplement == null
            ? 0
            : await (supplement.remaining?.call(folder) ??
                  Future<int>.value(supplement.bytes)));
    checkCancelled();
    await checkEnvironment(remaining);
    await originals.verifyEditionManifest(pack.recordings);
    checkCancelled();
    var verified = 0;
    var track = 0;
    for (final asset in pack.recordings) {
      final phase = EditionTrack(++track, pack.recordings.length, asset.title);
      // Re-use cryptographically verified files from interrupted runs.
      final target = OfficialTransfer.editionAudioPath(folder, asset);
      if (!await OfficialTransfer.verifyEditionFile(target, asset)) {
        await checkEnvironment(asset.bytes);
        checkCancelled();
        await originals.downloadVerifiedEditionRecording(
          root,
          folder,
          asset,
          progress: (done, _) => progress(verified + done, total, phase),
        );
      }
      checkCancelled();
      verified += asset.bytes;
      progress(verified, total, phase);
    }
    if (supplement != null) {
      await supplement.fetch(folder, () async {
        checkCancelled();
        await checkEnvironment(0);
      }, (done) => progress(verified + done, total, const EditionSmartPlay()));
      checkCancelled();
      await supplement.verify(folder);
    }
    checkCancelled();
    for (final asset in pack.recordings) {
      if (!await OfficialTransfer.verifyEditionFile(
        OfficialTransfer.editionAudioPath(folder, asset),
        asset,
      )) {
        throw const FormatException(
          'An edition recording changed during verification.',
        );
      }
      checkCancelled();
    }
    // A separate, atomic receipt is the only offline playback admission.
    final stage = await folder.createTemp('.receipt-');
    try {
      final catalog = await File('${stage.path}/catalog.json').writeAsString(
        jsonEncode([
          for (final audio in pack.recordings)
            {
              'recording': audio.toJson(),
              if (audio.stableVoiceId != null)
                'stableVoiceId': audio.stableVoiceId,
              if (audio.flacSibling case final sibling?)
                'flacSibling': {'id': sibling.id, 'sha': sibling.sha},
            },
        ]),
        flush: true,
      );
      await catalog.rename('${folder.path}/catalog.json');
      final tmp = await File('${stage.path}/receipt.json').writeAsString(
        jsonEncode(_receipt(pack, supplement?.revision)),
        flush: true,
      );
      checkCancelled();
      await tmp.rename('${folder.path}/ready.json');
    } finally {
      await stage.delete(recursive: true);
    }
    progress(total, total, const EditionVerified());
  }

  Future<void> remove(OfflineEdition pack) async {
    final folder = directory(pack);
    if (await FileSystemEntity.type(folder.path, followLinks: false) ==
        FileSystemEntityType.directory) {
      await folder.delete(recursive: true);
    }
  }
}
