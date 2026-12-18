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

final class EditionFocusBed extends EditionStage {
  const EditionFocusBed(this.level);
  final int level;
}

final class EditionCheckingRecordings extends EditionStage {
  const EditionCheckingRecordings(this.current, this.total);
  final int current, total;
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

  bool supports(OfficialRecordingFormat format) {
    final ids = <String>{};
    return recordings.every((row) {
      final proof = row.encoding(format);
      return proof != null && ids.add(proof.assetId);
    });
  }

  int recordingBytes(OfficialRecordingFormat format) {
    if (!supports(format)) throw OfficialFormatUnavailable(format);
    return recordings.fold(
      0,
      (total, row) => total + row.encoding(format)!.bytes,
    );
  }

  static List<OfflineEdition> fromCatalog(List<OfficialAudio> catalog) {
    final grouped = <String, List<OfficialAudio>>{};
    for (final recording in catalog) {
      grouped.putIfAbsent(recording.tag, () => []).add(recording);
    }
    return grouped.values.map(OfflineEdition.new).toList();
  }
}

typedef EditionSupplementFetch = Future<void> Function(
  Directory folder,
  Future<void> Function() beforeFile,
  void Function(int) progress,
);

/// Optional files associated with an edition. If [fetchBeforeSmart] is set,
/// it fetches and verifies the base sidecars before the optional Smart phase.
class OfflineEditionSupplement {
  const OfflineEditionSupplement({
    required this.revision,
    required this.bytes,
    required this.fetch,
    required this.verify,
    required this.cancel,
    this.remaining,
    this.quickVerify,
    this.quickVerifySmart,
    this.fetchBeforeSmart,
  });
  final String? revision;
  final int bytes;
  final EditionSupplementFetch fetch;
  final EditionSupplementFetch? fetchBeforeSmart;
  final Future<void> Function(Directory) verify;
  final Future<int> Function(Directory)? remaining;
  final Future<bool> Function(Directory)? quickVerify;
  final Future<bool> Function(Directory)? quickVerifySmart;
  final void Function() cancel;
}

typedef PendingEditionDownload = ({
  String tag,
  String manifest,
  OfficialRecordingFormat format,
  String? smartRevision,
  bool focusBeds,
});

class OfflineEditionStore {
  const OfflineEditionStore(this.root);
  final Directory root;
  File get _pending => File('${root.path}/official-editions/pending.json');

  Future<PendingEditionDownload?> pendingDownload() async {
    try {
      if (await FileSystemEntity.type(_pending.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await _pending.length() > 1024)
        return null;
      final row = jsonDecode(await _pending.readAsString());
      if (row is! Map<String, Object?> ||
          row['schema'] != 1 ||
          row['tag'] is! String ||
          row['manifest'] is! String ||
          (row['smartRevision'] != null && row['smartRevision'] is! String) ||
          (row['focusBeds'] != null && row['focusBeds'] is! bool))
        return null;
      final format = OfficialRecordingFormat.values
          .where((format) => format.name == row['format'])
          .firstOrNull;
      if (format == null) return null;
      return (
        tag: row['tag']! as String,
        manifest: row['manifest']! as String,
        format: format,
        smartRevision: row['smartRevision'] as String?,
        focusBeds: row['focusBeds'] == true,
      );
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> rememberDownload(PendingEditionDownload selection) async {
    await _pending.parent.create(recursive: true);
    final stage = await _pending.parent.createTemp('.selection-');
    try {
      final marker = await File('${stage.path}/pending.json').writeAsString(
        jsonEncode({
          'schema': 1,
          'tag': selection.tag,
          'manifest': selection.manifest,
          'format': selection.format.name,
          'smartRevision': selection.smartRevision,
          'focusBeds': selection.focusBeds,
        }),
        flush: true,
      );
      await marker.rename(_pending.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  Future<void> forgetDownload(PendingEditionDownload selection) async {
    try {
      if (await pendingDownload() == selection) await _pending.delete();
    } on FileSystemException {
      // A verified edition receipt takes precedence over a stale selection.
    }
  }

  Directory directory(OfflineEdition pack) =>
      OfficialTransfer.editionPath(root, pack.tag);

  Map<String, Object?> _receipt(
    OfflineEdition pack,
    String? smartRevision,
    OfficialRecordingFormat format,
  ) => {
    'schema': 1,
    'tag': pack.tag,
    'edition': pack.version,
    'manifestSha256': pack.manifest,
    'smartRevision': smartRevision,
    'assets': pack.assetIds,
    if (format == OfficialRecordingFormat.flac) ...{
      'recordingFormat': format.extension,
      'encodingAssets':
          pack.recordings.map((r) => r.encoding(format)!.assetId).toList()
            ..sort(),
    },
  };

  /// Cheap reopened status. The full hashes are checked at commit and each
  /// asset is rechecked at play/export. Missing files never look complete.
  Future<bool> isReady(
    OfflineEdition pack, {
    String? smartRevision,
    String? legacySmartRevision,
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    final receipt = await verifiedOriginals(pack, format: format);
    return receipt != null &&
        (receipt.smartRevision == smartRevision ||
            (smartRevision == null &&
                legacySmartRevision != null &&
                receipt.smartRevision == legacySmartRevision));
  }

  /// Read the originals independently from an optional Smart Play revision.
  /// An edition receipt is a quick check; playback still verifies the file.
  /// The rest of the receipt must still exactly match the published pack.
  Future<({String? smartRevision})?> verifiedOriginals(
    OfflineEdition pack, {
    required OfficialRecordingFormat format,
  }) async {
    if (!pack.supports(format)) return null;
    final folder = directory(pack);
    final receipt = OfficialTransfer.editionReadyPath(folder, format);
    try {
      if (await FileSystemEntity.type(receipt.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await receipt.length() > 49152)
        return null;
      final row = jsonDecode(await receipt.readAsString());
      if (row is! Map<String, Object?>) return null;
      final revision = row['smartRevision'];
      if (revision != null &&
          (revision is! String ||
              !RegExp(r'^[a-f0-9]{16}$').hasMatch(revision))) {
        return null;
      }
      if (jsonEncode(row) !=
          jsonEncode(_receipt(pack, revision as String?, format))) {
        return null;
      }
      for (final recording in pack.recordings) {
        final file = OfficialTransfer.editionAudioPath(
          folder,
          recording,
          format: format,
        );
        if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await file.length() != recording.encoding(format)!.bytes)
          return null;
      }
      return (smartRevision: revision);
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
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
        var ready = false;
        for (final format in OfficialRecordingFormat.values) {
          try {
            final marker = OfficialTransfer.editionReadyPath(folder, format);
            if (await FileSystemEntity.type(marker.path, followLinks: false) !=
                    FileSystemEntityType.file ||
                await marker.length() > 49152)
              continue;
            final state = jsonDecode(await marker.readAsString());
            if (state is! Map<String, Object?>) continue;
            final revision = state['smartRevision'];
            if (revision != null && revision is! String) continue;
            if (await isReady(
              pack,
              smartRevision: revision as String?,
              format: format,
            )) {
              ready = true;
              break;
            }
          } on FormatException {
            // An invalid receipt must not hide the other complete format.
          } on FileSystemException {
            // A concurrent removal makes this format unavailable.
          }
        }
        if (!ready) continue;
        results.addAll(rows);
      } on FormatException {
        // Broken local metadata is not allowed to override the bundled catalog.
      } on FileSystemException {
        // A concurrent removal makes the edition unavailable.
      }
    }
    return results;
  }

  Future<int> remainingOriginalBytes(
    OfflineEdition pack, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    if (!pack.supports(format)) throw OfficialFormatUnavailable(format);
    final folder = directory(pack);
    var remaining = 0;
    for (final a in pack.recordings) {
      remaining += await OfficialTransfer.editionRecordingRemaining(
        folder,
        a,
        format: format,
      );
    }
    return remaining;
  }

  Future<void> download(
    OfflineEdition pack, {
    required OfficialTransfer originals,
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    OfflineEditionSupplement? supplement,
    required Future<void> Function(int neededBytes) checkEnvironment,
    required void Function() checkCancelled,
    required EditionProgress progress,
  }) async {
    final folder = directory(pack);
    final total = pack.recordingBytes(format) + (supplement?.bytes ?? 0);
    final remaining =
        await remainingOriginalBytes(pack, format: format) +
        (supplement == null
            ? 0
            : await (supplement.remaining?.call(folder) ??
                  Future<int>.value(supplement.bytes)));
    checkCancelled();
    await checkEnvironment(remaining);
    await originals.verifyEditionManifest(pack.recordings, format: format);
    checkCancelled();
    var verified = 0;
    var track = 0;
    for (final asset in pack.recordings) {
      final bytes = asset.encoding(format)!.bytes;
      final phase = EditionTrack(++track, pack.recordings.length, asset.title);
      // Re-use cryptographically verified files from interrupted runs.
      final target = OfficialTransfer.editionAudioPath(
        folder,
        asset,
        format: format,
      );
      if (!await OfficialTransfer.verifyEditionFile(
        target,
        asset,
        format: format,
      )) {
        final remaining = await OfficialTransfer.editionRecordingRemaining(
          folder,
          asset,
          format: format,
        );
        await checkEnvironment(remaining == 0 ? bytes : remaining);
        checkCancelled();
        await originals.downloadVerifiedEditionRecording(
          root,
          folder,
          asset,
          format: format,
          progress: (done, _) => progress(verified + done, total, phase),
        );
      }
      checkCancelled();
      verified += bytes;
      progress(verified, total, phase);
    }
    var sidecarBytes = 0;
    Future<void> verifyOriginals() async {
      checkCancelled();
      var checked = 0;
      for (final asset in pack.recordings) {
        progress(
          verified + sidecarBytes,
          total,
          EditionCheckingRecordings(++checked, pack.recordings.length),
        );
        checkCancelled();
        if (!await OfficialTransfer.verifyEditionFile(
          OfficialTransfer.editionAudioPath(folder, asset, format: format),
          asset,
          format: format,
        )) {
          throw const FormatException(
            'An edition recording changed during verification.',
          );
        }
        checkCancelled();
      }
    }

    Future<void> admit(String? revision) async {
      checkCancelled();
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
          jsonEncode(_receipt(pack, revision, format)),
          flush: true,
        );
        checkCancelled();
        await tmp.rename(
          OfficialTransfer.editionReadyPath(folder, format).path,
        );
      } finally {
        await stage.delete(recursive: true);
      }
    }

    Future<void> beforeSidecar() async {
      checkCancelled();
      await checkEnvironment(0);
    }

    void sidecarProgress(int done) {
      sidecarBytes = done;
      progress(verified + done, total, const EditionSmartPlay());
    }

    // Repairing just the originals/transcripts must not revoke a prior
    // Smart Play download (its own resolver still verifies assets at use).
    final retainedRevision = (await verifiedOriginals(
      pack,
      format: format,
    ))?.smartRevision;

    // Verified recordings are independently playable. Missing or interrupted
    // transcripts and Smart Play must not block the Original receipt.
    await verifyOriginals();
    await admit(retainedRevision);
    if (supplement?.fetchBeforeSmart case final fetchBase?) {
      await fetchBase(folder, beforeSidecar, sidecarProgress);
    }
    if (supplement != null) {
      await supplement.fetch(folder, beforeSidecar, sidecarProgress);
      checkCancelled();
      await supplement.verify(folder);
      if (supplement.revision case final revision?) {
        // A Smart Play receipt also depends on the shared originals.
        await verifyOriginals();
        await admit(revision);
      }
    }
    progress(total, total, const EditionVerified());
  }

  /// Include older and unfinished packs even if the catalog no longer lists them.
  Future<List<String>> downloadedTags() async {
    final editions = Directory('${root.path}/official-editions');
    if (await FileSystemEntity.type(editions.path, followLinks: false) !=
        FileSystemEntityType.directory)
      return [];
    final tags = <String>[];
    await for (final entry in editions.list(followLinks: false)) {
      final segments = entry.uri.pathSegments.where(
        (value) => value.isNotEmpty,
      );
      if (entry is! Directory || segments.isEmpty) continue;
      final tag = segments.last;
      try {
        if (OfficialTransfer.editionPath(root, tag).absolute.path ==
            entry.absolute.path) {
          tags.add(tag);
        }
      } on FormatException {
        // Unknown names are not exposed as removable downloads.
      }
    }
    return tags..sort((a, b) => b.compareTo(a));
  }

  Future<void> remove(OfflineEdition pack) => removeDownload(pack.tag);

  Future<void> removeDownload(String tag) async {
    final folder = OfficialTransfer.editionPath(root, tag);
    final selection = await pendingDownload();
    if (selection != null && selection.tag == tag) {
      await forgetDownload(selection);
    }
    if (await FileSystemEntity.type(folder.parent.path, followLinks: false) !=
        FileSystemEntityType.directory)
      return;
    if (await FileSystemEntity.type(folder.path, followLinks: false) ==
        FileSystemEntityType.directory) {
      await folder.delete(recursive: true);
    }
  }
}
