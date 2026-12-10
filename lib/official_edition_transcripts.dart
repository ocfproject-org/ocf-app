// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'official.dart';
import 'official_function_guide.dart';
import 'official_transcript.dart';

/// Transcript sidecars use the same published catalog association as the
/// online reader. They never determine whether a recording may be played.
abstract final class OfficialEditionTranscripts {
  static List<OfficialTranscript> inventory(
    OfficialFunctionGuides guides,
    Iterable<OfficialAudio> recordings,
  ) {
    final entries = <String, OfficialTranscript>{};
    for (final recording in recordings) {
      final item = guides.recording(recording)?.transcript;
      if (item == null) continue;
      final existing = entries[item.id];
      if (existing != null &&
          (existing.bytes != item.bytes || existing.sha != item.sha)) {
        throw const FormatException(
          'Conflicting published transcript identity.',
        );
      }
      entries[item.id] = item;
    }
    final sorted = entries.values.toList()
      ..sort((left, right) => left.id.compareTo(right.id));
    return List.unmodifiable(sorted);
  }

  static final _tag = RegExp(
    r'^audio-[0-9]+\.[0-9]+\.[0-9]+(?:-a6-[0-9]{8})?$',
  );
  static Directory _transcripts(Directory pack) =>
      Directory('${pack.path}/transcripts');

  static Future<Uint8List> _read(File file, int max) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FileSystemException('Expected a regular file.');
    }
    final data = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(0, max + 1)) {
      if (data.length + chunk.length > max) {
        throw const FormatException(
          'Published sidecar exceeded its size limit.',
        );
      }
      data.add(chunk);
    }
    return data.takeBytes();
  }

  static Future<String?> _readStored(
    Directory pack,
    OfficialTranscript item,
  ) async {
    try {
      final folder = _transcripts(pack);
      for (final directory in [pack, folder]) {
        if (await FileSystemEntity.type(directory.path, followLinks: false) !=
            FileSystemEntityType.directory)
          return null;
      }
      return item.verify(
        await _read(File('${folder.path}/${item.id}.txt'), item.bytes),
      );
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  static Future<bool> checkStored(
    Directory pack,
    OfficialTranscript item,
  ) async => await _readStored(pack, item) != null;

  static Future<String?> readReady(
    Directory libraryRoot,
    OfficialAudio offer,
    OfficialTranscript item, {
    required OfficialFunctionGuides guides,
  }) async {
    final expected = guides.recording(offer)?.transcript;
    if (expected == null ||
        expected.id != item.id ||
        expected.sha != item.sha ||
        expected.bytes != item.bytes ||
        !_tag.hasMatch(offer.tag))
      return null;
    final editions = Directory('${libraryRoot.path}/official-editions');
    final pack = Directory('${editions.path}/${offer.tag}');
    try {
      for (final directory in [editions, pack]) {
        if (await FileSystemEntity.type(directory.path, followLinks: false) !=
            FileSystemEntityType.directory)
          return null;
      }
      final marker = await OfficialTransfer.editionSupplementReceipt(pack);
      final markerText = utf8.decode(await _read(marker, 1024 * 1024));
      final identity = jsonDecode(markerText);
      if (identity is! Map<String, dynamic> ||
          identity['schema'] != 1 ||
          identity['tag'] != offer.tag ||
          identity['edition'] != offer.edition ||
          identity['manifestSha256'] != offer.manifestSha ||
          identity['assets'] is! List ||
          !(identity['assets'] as List).contains(offer.assetId))
        return null;
      final text = await _readStored(pack, item);
      // A concurrent removal/replacement of the edition invalidates the read.
      if (text == null ||
          utf8.decode(await _read(marker, 1024 * 1024)) != markerText)
        return null;
      return text;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  static Future<void> verifyOrFetch(
    Directory pack,
    OfficialTranscript item, {
    required HttpClient client,
    required Future<void> Function() beforeFile,
    required bool Function() cancelled,
    Future<List<int>> Function(OfficialTranscript)? fetchForTest,
  }) async {
    void check() {
      if (cancelled()) {
        throw const OfficialEditionTranscriptCancelled();
      }
    }

    check();
    if (await checkStored(pack, item)) {
      check();
      return;
    }
    check();
    await beforeFile();
    check();
    final body =
        await (fetchForTest?.call(item) ??
            item.fetchBytes(client, checkCancelled: check));
    check();
    item.verify(body);
    final folder = _transcripts(pack);
    if (await FileSystemEntity.type(pack.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException(
        'Official edition folder is unavailable.',
      );
    }
    final kind = await FileSystemEntity.type(folder.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) await folder.create();
    if (await FileSystemEntity.type(folder.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException(
        'Expected an official transcript folder.',
      );
    }
    final staging = await folder.createTemp('.incoming-');
    try {
      final pending = await File('${staging.path}/transcript')
          .writeAsBytes(body, flush: true);
      check();
      final destination = '${folder.path}/${item.id}.txt';
      final destinationType = await FileSystemEntity.type(
        destination,
        followLinks: false,
      );
      if (destinationType != FileSystemEntityType.file &&
          destinationType != FileSystemEntityType.notFound) {
        throw const FileSystemException('Expected a regular transcript file.');
      }
      check();
      await pending.rename(destination);
    } finally {
      await staging.delete(recursive: true);
    }
  }
}

class OfficialEditionTranscriptCancelled implements Exception {
  const OfficialEditionTranscriptCancelled();

  @override
  String toString() => 'Edition transcript transfer cancelled.';
}
