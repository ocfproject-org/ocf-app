// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'offline_editions.dart';
import 'official.dart';
import 'official_edition_transcripts.dart';
import 'official_function_guide.dart';
import 'smart.dart';

OfflineEditionSupplement? offlineEditionContent(
  OfflineEdition pack,
  OfficialFunctionGuides guides, {
  required OfficialRecordingFormat format,
  required bool includeSmartPlay,
}) {
  final text = OfficialEditionTranscripts.inventory(guides, pack.recordings);
  final revision =
      includeSmartPlay &&
          format == OfficialRecordingFormat.flac &&
          pack.recordings.any(smartEdition)
      ? smartOfflineRevision(pack.version)
      : null;
  final smartSize = revision == null
      ? 0
      : smartOfflineEstimate(pack.version)!.totalBytes;
  final originals = revision == null
      ? null
      : SmartOfflineOriginals(pack.recordings);
  final transcripts = text.fold<int>(0, (total, entry) => total + entry.bytes);
  if (revision == null && text.isEmpty) return null;

  SmartTransfer? transfer;
  SmartOfflineInventory? inventory;
  HttpClient? client;
  var cancelled = false;
  void check() {
    if (cancelled) throw const TransferCancelled();
  }

  Future<void> fetchTranscripts(
    Directory folder,
    Future<void> Function() beforeFile,
    void Function(int) progress,
  ) async {
    check();
    var done = 0;
    if (text.isNotEmpty) {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
      for (final item in text) {
        await OfficialEditionTranscripts.verifyOrFetch(
          folder,
          item,
          client: client!,
          beforeFile: beforeFile,
          cancelled: () => cancelled,
        );
        check();
        done += item.bytes;
        progress(done);
      }
    }
  }

  return OfflineEditionSupplement(
    revision: revision,
    bytes: smartSize - (originals?.bytes ?? 0) + transcripts,
    fetchBeforeSmart: revision == null ? null : fetchTranscripts,
    fetch: (folder, beforeFile, progress) async {
      if (revision == null) {
        await fetchTranscripts(folder, beforeFile, progress);
        return;
      }
      await beforeFile();
      check();
      transfer ??= SmartTransfer();
      inventory = await transfer!.offlineInventory(pack.version);
      if (inventory!.revision != revision ||
          inventory!.totalBytes != smartSize) {
        throw const FormatException(
          'The Smart Play inventory did not match this recording edition.',
        );
      }
      await transfer!.downloadOffline(
        folder,
        inventory!,
        originals: originals,
        beforeFile: beforeFile,
        progress: (verified, _) => progress(transcripts + verified),
      );
    },
    verify: (folder) async {
      for (final item in text) {
        check();
        if (!await OfficialEditionTranscripts.checkStored(folder, item)) {
          throw const FormatException(
            'An edition transcript changed during verification.',
          );
        }
      }
      if (revision != null)
        await transfer!.verifyOffline(folder, inventory!, originals: originals);
    },
    quickVerifySmart: revision == null
        ? null
        : (folder) async {
            final local = SmartTransfer();
            try {
              return await local.hasOfflineLayout(
                folder,
                pack.version,
                originals: originals,
              );
            } finally {
              local.close();
            }
          },
    quickVerify: (folder) async {
      for (final item in text) {
        if (!await OfficialEditionTranscripts.checkStored(folder, item))
          return false;
      }
      return true;
    },
    remaining: (folder) async {
      var missing = 0;
      for (final item in text) {
        check();
        if (!await OfficialEditionTranscripts.checkStored(folder, item))
          missing += item.bytes;
      }
      if (revision != null) {
        transfer ??= SmartTransfer();
        missing += await transfer!.missingOfflineBytes(
          folder,
          pack.version,
          originals: originals,
        );
      }
      return missing;
    },
    cancel: () {
      cancelled = true;
      transfer?.cancel();
      client?.close(force: true);
    },
  );
}
