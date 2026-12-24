// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'engine.dart';
import 'official_guides.dart';
import 'official_farfield_presets.dart';

const _repository = 'ocfproject-org/open-consciousness-functions-audio';
const officialDemoFunction = 'OCF-BOD-003';
const preparationLearningId = 'preparation-learning';
const _archiveTag = 'audio-0.1.0-a6-20261111';
const _archivePublisher = 'meramsey/open-consciousness-functions-audio';
final officialCatalogUri = Uri.https('ocfproject.org', '/catalog.json');

Map<String, Object?> _map(Object? value) {
  if (value is! Map<String, Object?>)
    throw const FormatException('Invalid OCF metadata.');
  return value;
}

List<Object?> _list(Object? value) {
  if (value is! List<Object?>)
    throw const FormatException('Invalid OCF metadata.');
  return value;
}

String _string(Object? value, [int max = 512]) {
  if (value is! String || value.isEmpty || value.length > max) {
    throw const FormatException('Invalid OCF metadata.');
  }
  return value;
}

final _hex = RegExp(r'^[a-f0-9]{64}$');
final _tag = RegExp(r'^audio-[0-9]+\.[0-9]+\.[0-9]+$');
final _functionId = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
final _flacFilename = RegExp(r'^[a-zA-Z0-9_.-]{1,240}\.flac$');
final _recordingId = RegExp(r'^asset-[a-f0-9]{64}$');
final _voiceId = RegExp(r'^[A-Za-z0-9_.-]{1,100}$');
final _filename = RegExp(r'^[a-zA-Z0-9_.-]{1,240}\.mp3$');
final _artFilename = RegExp(r'^[a-zA-Z0-9_.-]{1,240}\.png$');
final _commitSha = RegExp(r'^[a-f0-9]{40}$');

typedef OfficialPlaybackStarted = void Function(
  OfficialAudio,
  String, {
  File? temporary,
  int? metadataToken,
});

/// Presentation is optional and never replaces the original catalog asset.
/// The localized title describes the function, not the recording language.
typedef OfficialPlaybackPresented = void Function(
  OfficialAudio,
  String, {
  File? temporary,
  int? metadataToken,
  String? localizedTitle,
});

enum OfficialRecordingFormat {
  flac('flac', 'audio/flac', 'FLAC'),
  mp3('mp3', 'audio/mpeg', 'MP3');

  const OfficialRecordingFormat(this.extension, this.mimeType, this.label);
  final String extension, mimeType, label;
}

class OfficialFormatUnavailable implements Exception {
  const OfficialFormatUnavailable(this.format);
  final OfficialRecordingFormat format;

  @override
  String toString() =>
      '${format.label} is not available for this original recording.';
}

/// One exact released file. The logical session remains the canonical MP3
/// [OfficialAudio], regardless of which encoding is selected for this action.
class OfficialRecordingAsset {
  const OfficialRecordingAsset._(
    this.format,
    this.tag,
    this.assetId,
    this.sha,
    this.bytes,
    this.filename,
  );

  final OfficialRecordingFormat format;
  final String tag, assetId, sha, filename;
  final int bytes;

  Uri get url =>
      Uri.https('github.com', '/$_repository/releases/download/$tag/$filename');

  static OfficialRecordingAsset? _catalogFlac(
    String tag,
    Map<String, Object?> row,
  ) {
    final result = _readFlac(
      tag,
      row['asset_id'],
      row['sha256'],
      row['size_bytes'],
      row['filename'],
    );
    return result != null && row['download_url'] == result.url.toString()
        ? result
        : null;
  }

  static OfficialRecordingAsset? _readFlac(
    String tag,
    Object? id,
    Object? digest,
    Object? size,
    Object? name,
  ) {
    if (id is! String ||
        !_recordingId.hasMatch(id) ||
        digest is! String ||
        !_hex.hasMatch(digest) ||
        size is! int ||
        size <= 0 ||
        size > 1024 * 1024 * 1024 ||
        name is! String ||
        !_flacFilename.hasMatch(name)) {
      return null;
    }
    return OfficialRecordingAsset._(
      OfficialRecordingFormat.flac,
      tag,
      id,
      digest,
      size,
      name,
    );
  }

  Map<String, Object?> _toJson() => {
    'assetId': assetId,
    'sha256': sha,
    'bytes': bytes,
    'filename': filename,
  };
}

bool _sameFileProof(OfficialRecordingAsset a, OfficialRecordingAsset b) =>
    a.format == b.format &&
    a.tag == b.tag &&
    a.assetId == b.assetId &&
    a.sha == b.sha &&
    a.bytes == b.bytes &&
    a.filename == b.filename;

class OfficialAudio {
  const OfficialAudio({
    required this.assetId,
    required this.title,
    required this.functionId,
    required this.tag,
    required this.edition,
    required this.locale,
    required this.voice,
    required this.sha,
    required this.bytes,
    required this.filename,
    required this.sourceCommit,
    required this.manifestSha,
    this.stableVoiceId,
    ({String id, String sha})? flacSibling,
    OfficialRecordingAsset? flacEncoding,
    this.durationSeconds,
  }) : _legacyFlacSibling = flacSibling,
       _flacEncoding = flacEncoding;
  final String assetId, title, functionId, tag, edition, locale, voice, sha;
  final String filename, sourceCommit, manifestSha;
  final int bytes;
  final double? durationSeconds;
  final String? stableVoiceId;
  final ({String id, String sha})? _legacyFlacSibling;
  final OfficialRecordingAsset? _flacEncoding;

  ({String id, String sha})? get flacSibling => _flacEncoding == null
      ? _legacyFlacSibling
      : (id: _flacEncoding.assetId, sha: _flacEncoding.sha);

  /// Missing means this edition/voice cannot supply the requested encoding.
  /// Never fall back to another voice, edition, or Smart Play output.
  OfficialRecordingAsset? encoding(OfficialRecordingFormat format) =>
      switch (format) {
        OfficialRecordingFormat.mp3 => OfficialRecordingAsset._(
          format,
          tag,
          assetId,
          sha,
          bytes,
          filename,
        ),
        OfficialRecordingFormat.flac =>
          _flacEncoding?.format == format &&
                  _flacEncoding?.tag == tag &&
                  _flacEncoding?.assetId != assetId &&
                  stableVoiceId != null &&
                  _voiceId.hasMatch(stableVoiceId!)
              ? _flacEncoding
              : null,
      };

  OfficialRecordingAsset _requireEncoding(OfficialRecordingFormat format) =>
      encoding(format) ?? (throw OfficialFormatUnavailable(format));

  Uri get url =>
      Uri.https('github.com', '/$_repository/releases/download/$tag/$filename');
  Uri get manifestUrl => Uri.https(
    'github.com',
    '/$_repository/releases/download/$tag/publication.json',
  );

  factory OfficialAudio.fromJson(
    Map<String, Object?> data, {
    String? stableVoiceId,
    ({String id, String sha})? flacSibling,
    OfficialRecordingAsset? flacEncoding,
  }) {
    final seconds = data['durationSeconds'];
    final tag = _string(data['tag']);
    final cachedVoice = data['stableVoiceId'];
    final voiceId =
        stableVoiceId ?? (cachedVoice is String ? cachedVoice : null);
    if ((cachedVoice != null &&
            (cachedVoice is! String ||
                !_voiceId.hasMatch(cachedVoice) ||
                (stableVoiceId != null && cachedVoice != stableVoiceId))) ||
        (voiceId != null && !_voiceId.hasMatch(voiceId))) {
      throw const FormatException('Invalid OCF voice identity.');
    }
    final storedFlac = data['flacEncoding'];
    if (storedFlac != null) {
      final row = _map(storedFlac);
      final parsed = OfficialRecordingAsset._readFlac(
        tag,
        row['assetId'],
        row['sha256'],
        row['bytes'],
        row['filename'],
      );
      if (parsed == null ||
          (flacEncoding != null && !_sameFileProof(parsed, flacEncoding))) {
        throw const FormatException('Invalid saved OCF FLAC identity.');
      }
      flacEncoding = parsed;
    }
    final item = OfficialAudio(
      assetId: _string(data['assetId']),
      title: _string(data['title']),
      functionId: _string(data['functionId']),
      tag: tag,
      edition: _string(data['edition']),
      locale: _string(data['locale']),
      voice: _string(data['voice']),
      sha: _string(data['sha256']),
      bytes: data['bytes'] is int ? data['bytes']! as int : 0,
      filename: _string(data['filename']),
      sourceCommit: _string(data['sourceCommit']),
      manifestSha: _string(data['manifestSha256']),
      stableVoiceId: voiceId,
      flacSibling: flacSibling,
      flacEncoding: flacEncoding,
      durationSeconds:
          seconds is num && seconds.isFinite && seconds > 0 && seconds <= 86400
          ? seconds.toDouble()
          : null,
    );
    if ((!_tag.hasMatch(item.tag) && item.tag != _archiveTag) ||
        !_filename.hasMatch(item.filename) ||
        !_hex.hasMatch(item.sha) ||
        !_hex.hasMatch(item.manifestSha) ||
        !item.assetId.startsWith('asset-') ||
        !_hex.hasMatch(item.assetId.substring(6)) ||
        !_commitSha.hasMatch(item.sourceCommit) ||
        (!_functionId.hasMatch(item.functionId) &&
            item.functionId != preparationLearningId) ||
        item.bytes <= 0 ||
        item.bytes > 1024 * 1024 * 1024 ||
        (flacEncoding != null &&
            (voiceId == null ||
                flacEncoding.format != OfficialRecordingFormat.flac ||
                flacEncoding.assetId == item.assetId ||
                flacEncoding.tag != item.tag ||
                (flacSibling != null &&
                    (flacEncoding.assetId != flacSibling.id ||
                        flacEncoding.sha != flacSibling.sha))))) {
      throw const FormatException('Invalid OCF release or audio identity.');
    }
    return item;
  }

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'title': title,
    'functionId': functionId,
    'tag': tag,
    'edition': edition,
    'locale': locale,
    'voice': voice,
    'sha256': sha,
    'bytes': bytes,
    if (durationSeconds != null) 'durationSeconds': durationSeconds,
    'filename': filename,
    'sourceCommit': sourceCommit,
    'manifestSha256': manifestSha,
    if (stableVoiceId != null) 'stableVoiceId': stableVoiceId,
    if (_flacEncoding != null) 'flacEncoding': _flacEncoding._toJson(),
  };

  bool get isPreparation => functionId == preparationLearningId;

  /// Preparation Learning is a release companion, not a catalog function.
  String? get catalogFunctionId =>
      _functionId.hasMatch(functionId) ? functionId : null;

  /// Catalog validation can process several megabytes. Never run it on
  /// the UI isolate while opening or refreshing the browser.
  static Future<List<OfficialAudio>> browseInBackground(List<int> body) =>
      Isolate.run(() => browse(body));

  static List<OfficialAudio> browse(List<int> body) {
    final root = _map(jsonDecode(utf8.decode(body)));
    if (root['schema_version'] != 3 ||
        root['distribution_repository'] != 'https://github.com/$_repository') {
      throw const FormatException(
        'The OCF catalog version or publisher was not recognized.',
      );
    }
    final result = <OfficialAudio>[];
    final seen = <String>{};
    for (final release in _list(root['releases']).map(_map)) {
      final tag = _string(release['tag']);
      if (release['channel'] != 'stable' ||
          (!_tag.hasMatch(tag) && tag != _archiveTag))
        continue;
      if (tag == _archiveTag &&
          (release['manifest_repository'] != _archivePublisher ||
              release['download_repository'] != _repository ||
              release['migration_mode'] != 'historical-receipt-v2' ||
              !_hex.hasMatch(
                _string(release['migration_attestation_sha256']),
              ))) {
        throw const FormatException(
          'The OCF archive migration identity did not match.',
        );
      }
      void add(Map<String, Object?> entry, Object? id) {
        for (final session in _list(entry['sessions']).map(_map)) {
          final assets = _list(session['assets']).map(_map).toList();
          final voice = session['voice_id'];
          final stableVoice = voice is String && _voiceId.hasMatch(voice)
              ? voice
              : null;
          final flacs = assets.where((asset) => asset['format'] == 'flac');
          final mp3s = assets.where((asset) => asset['format'] == 'mp3');
          final sibling =
              stableVoice != null && flacs.length == 1 && mp3s.length == 1
              ? OfficialRecordingAsset._catalogFlac(tag, flacs.single)
              : null;
          for (final source in mp3s) {
            final item = OfficialAudio.fromJson(
              {
                'assetId': source['asset_id'],
                'title': session['title'] ?? entry['title'],
                'functionId': id,
                'tag': tag,
                'edition': session['edition'],
                'locale': session['locale'],
                'voice': session['voice_name'],
                'sha256': source['sha256'],
                'bytes': source['size_bytes'],
                'durationSeconds': source['duration_seconds'],
                'filename': source['filename'],
                'sourceCommit': release['source_ocf_commit'],
                'manifestSha256': release['publication_manifest_sha256'],
              },
              stableVoiceId: stableVoice,
              flacEncoding: sibling,
            );
            if (source['download_url'] != item.url.toString() ||
                item.edition != release['version'] ||
                !seen.add(item.assetId)) {
              throw const FormatException(
                'OCF asset identity does not match the release.',
              );
            }
            result.add(item);
          }
        }
      }

      for (final entry in _list(release['preparations']).map(_map)) {
        if (entry['session_kind'] == preparationLearningId)
          add(entry, preparationLearningId);
      }
      for (final entry in _list(release['functions']).map(_map)) {
        add(entry, entry['function_id']);
      }
    }
    if (result.isEmpty)
      throw const FormatException(
        'No supported published OCF recordings were listed.',
      );
    result.sort((a, b) {
      final x = a.edition.split('.').map(int.tryParse).toList();
      final y = b.edition.split('.').map(int.tryParse).toList();
      for (var i = 0; i < 3; i++) {
        final order = (i < y.length ? y[i] ?? 0 : 0).compareTo(
          i < x.length ? x[i] ?? 0 : 0,
        );
        if (order != 0) return order;
      }
      return a.assetId.compareTo(b.assetId);
    });
    return List.unmodifiable(result);
  }

  static OfficialAudio select(List<int> data) => browse(data).firstWhere(
    (item) => item.functionId == officialDemoFunction && item.locale == 'en-US',
  );

  void verifyManifest(
    List<int> data, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) {
    final (rows, original) = _verifiedRecording(data);
    if (format == OfficialRecordingFormat.mp3) return;
    final proof = _requireEncoding(format);
    final stableVoice = stableVoiceId;
    final originalSession = _map(original['session']);
    final originalProvenance = original['provenance'];
    if (stableVoice == null ||
        originalSession['voice_id'] != stableVoice ||
        originalProvenance is! Map<String, Object?>) {
      throw const FormatException(
        'The FLAC recording does not share a verified OCF source.',
      );
    }
    final master = originalProvenance['master_sha256'];
    final receipt = originalProvenance['source_manifest_sha256'];
    if (master is! String ||
        !_hex.hasMatch(master) ||
        receipt is! String ||
        !_hex.hasMatch(receipt)) {
      throw const FormatException(
        'The FLAC recording does not share a verified OCF source.',
      );
    }
    final candidates = rows.where((row) {
      final session = row['session'];
      final provenance = row['provenance'];
      if (row['format'] != 'flac' ||
          session is! Map<String, Object?> ||
          provenance is! Map<String, Object?> ||
          provenance['master_sha256'] != master ||
          provenance['source_manifest_sha256'] != receipt) {
        return false;
      }
      return const [
        'function_id',
        'kind',
        'title',
        'locale',
        'edition',
        'voice_id',
        'voice_name',
      ].every((key) => session[key] == originalSession[key]);
    }).toList();
    if (candidates.length != 1 ||
        rows
                .where((candidate) => candidate['asset_id'] == proof.assetId)
                .length !=
            1 ||
        candidates.single['asset_id'] != proof.assetId ||
        candidates.single['sha256'] != proof.sha ||
        candidates.single['size_bytes'] != proof.bytes ||
        candidates.single['remote_filename'] != proof.filename) {
      throw const FormatException(
        'The selected FLAC is not verified by the release manifest.',
      );
    }
  }

  (List<Map<String, Object?>>, Map<String, Object?>) _verifiedRecording(
    List<int> data,
  ) {
    if (sha256.convert(data).toString() != manifestSha) {
      throw const FormatException(
        'The release manifest checksum did not match the catalog.',
      );
    }
    final manifest = _map(jsonDecode(utf8.decode(data)));
    if (manifest['schema_version'] != 1 ||
        manifest['repository'] !=
            (tag == _archiveTag ? _archivePublisher : _repository) ||
        manifest['tag'] != tag ||
        manifest['source_commit'] != sourceCommit ||
        manifest['edition'] != edition) {
      throw const FormatException(
        'The release manifest describes a different release.',
      );
    }
    final rows = _list(manifest['assets']).map(_map).toList();
    final matches = rows.where((row) => row['asset_id'] == assetId).toList();
    if (matches.length != 1 ||
        matches.single['sha256'] != sha ||
        matches.single['size_bytes'] != bytes ||
        matches.single['remote_filename'] != filename ||
        matches.single['format'] != 'mp3') {
      throw const FormatException(
        'The selected recording is not verified by the release manifest.',
      );
    }
    final session = _map(matches.single['session']);
    if (session['function_id'] != (isPreparation ? null : functionId) ||
        session['title'] != title ||
        session['locale'] != locale ||
        session['edition'] != edition ||
        session['voice_name'] != voice ||
        session['kind'] !=
            (isPreparation ? preparationLearningId : 'function')) {
      throw const FormatException(
        'The release session identity does not match.',
      );
    }
    return (rows, matches.single);
  }

  /// Look up artwork by source identity, not by title or remote filename.
  /// An ambiguous or missing companion is equivalent to no artwork.
  OfficialArtwork? artworkFromManifest(List<int> data) {
    final (rows, recording) = _verifiedRecording(data);
    final source = recording['provenance'];
    if (source is! Map<String, Object?>) return null;
    final master = source['master_sha256'];
    final receipt = source['source_manifest_sha256'];
    if (master is! String ||
        !_hex.hasMatch(master) ||
        receipt is! String ||
        !_hex.hasMatch(receipt)) {
      return null;
    }
    final matches = rows.where((row) {
      final provenance = row['provenance'];
      return row['format'] == 'png' &&
          provenance is Map<String, Object?> &&
          provenance['master_sha256'] == master &&
          provenance['source_manifest_sha256'] == receipt;
    }).toList();
    if (matches.length != 1) return null;
    final row = matches.single;
    final file = row['remote_filename'];
    final checksum = row['sha256'];
    final size = row['size_bytes'];
    if (file is! String ||
        !_artFilename.hasMatch(file) ||
        checksum is! String ||
        !_hex.hasMatch(checksum) ||
        size is! int ||
        size < 33 ||
        size > 2 * 1024 * 1024) {
      return null;
    }
    return OfficialArtwork._(
      url: Uri.https(
        'github.com',
        '/$_repository/releases/download/$tag/$file',
      ),
      sha: checksum,
      bytes: size,
    );
  }
}

/// An offline edition is all published original MP3 sessions, not merely
/// an arbitrary subset of a matching catalog.
void validateCompleteEditionManifest(
  List<OfficialAudio> offers,
  List<int> body,
) {
  if (offers.isEmpty)
    throw const FormatException('The edition has no recordings.');
  final first = offers.first;
  final (rows, _) = first._verifiedRecording(body);
  final ids = {
    for (final row in rows)
      if (row['format'] == 'mp3' &&
          row['session'] is Map<String, Object?> &&
          const {
            'function',
            preparationLearningId,
          }.contains((row['session'] as Map<String, Object?>)['kind']))
        row['asset_id'],
  };
  if (ids.length != offers.length ||
      !ids.containsAll(offers.map((asset) => asset.assetId))) {
    throw const FormatException(
      'The catalog omits recordings from this release. Refresh the catalog and try again.',
    );
  }
  for (final offer in offers) {
    if (offer.tag != first.tag ||
        offer.manifestSha != first.manifestSha ||
        offer.edition != first.edition ||
        offer.sourceCommit != first.sourceCommit) {
      throw const FormatException('The catalog mixes recording releases.');
    }
    offer.verifyManifest(body);
  }
}

class OfficialArtwork {
  const OfficialArtwork._({
    required this.url,
    required this.sha,
    required this.bytes,
  });
  final Uri url;
  final String sha;
  final int bytes;

  Uint8List verifiedPng(List<int> input) {
    if (input.length != bytes || sha256.convert(input).toString() != sha) {
      throw const FormatException('The artwork did not match its release.');
    }
    final data = Uint8List.fromList(input);
    final header = ByteData.sublistView(data);
    // Bound decode size before handing a release image to the image codec.
    if (header.getUint32(0) != 0x89504e47 ||
        header.getUint32(4) != 0x0d0a1a0a ||
        header.getUint32(8) != 13 ||
        header.getUint32(12) != 0x49484452 ||
        header.getUint32(16) < 1 ||
        header.getUint32(16) > 2048 ||
        header.getUint32(20) < 1 ||
        header.getUint32(20) > 2048) {
      throw const FormatException('Invalid or oversized release artwork.');
    }
    return data;
  }
}

class TransferCancelled implements Exception {
  const TransferCancelled();
}

class OfficialTransfer {
  OfficialTransfer({HttpClient? client}) : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 20);
    _client.autoUncompress = false;
  }

  final HttpClient _client;
  bool _cancelled = false;
  bool get cancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _client.close(force: true);
  }

  void close() => _client.close(force: true);

  void _check() {
    if (_cancelled) throw const TransferCancelled();
  }

  static bool _allow(Uri uri) =>
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      uri.port == 443 &&
      switch (uri.host) {
        'ocfproject.org' =>
          uri == officialCatalogUri || uri == officialGuideIndexUri,
        'github.com' => uri.path.startsWith('/$_repository/releases/download/'),
        'release-assets.githubusercontent.com' ||
        'objects.githubusercontent.com' => true,
        _ => false,
      };

  Future<HttpClientResponse> _fetch(Uri source, {int offset = 0}) async {
    var uri = source;
    for (var hops = 0; hops < 6; hops++) {
      _check();
      if (!_allow(uri)) {
        throw const HttpException(
          'The download tried to leave an official OCF asset host.',
        );
      }
      final request = await _client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (offset > 0)
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      _check();
      if (response.statusCode == 200 ||
          (offset > 0 && response.statusCode == HttpStatus.partialContent)) {
        return response;
      }
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (response.statusCode >= 300 &&
          response.statusCode < 400 &&
          location != null) {
        await response.drain<void>().timeout(const Duration(seconds: 5));
        uri = uri.resolve(location);
        continue;
      }
      throw HttpException(
        'The official server returned HTTP ${response.statusCode}.',
      );
    }
    throw const HttpException('Too many redirects from the official server.');
  }

  Future<List<int>> _read(Uri url, int maxBytes) async {
    final data = <int>[];
    final response = await _fetch(url);
    if (response.contentLength > maxBytes)
      throw const FormatException('OCF metadata exceeded the size limit.');
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      _check();
      if (data.length + chunk.length > maxBytes)
        throw const FormatException('OCF metadata exceeded the size limit.');
      data.addAll(chunk);
    }
    return data;
  }

  Future<Uint8List?> fetchArtwork(OfficialAudio asset) async {
    final meta = await _read(asset.manifestUrl, 2 * 1024 * 1024);
    final artwork = asset.artworkFromManifest(meta);
    if (artwork == null) return null;
    return artwork.verifiedPng(await _read(artwork.url, artwork.bytes));
  }

  Future<List<OfficialAudio>> refreshCatalog(Directory root) async {
    final raw = await _read(officialCatalogUri, 6 * 1024 * 1024);
    final entries = await OfficialAudio.browseInBackground(raw);
    _check();
    final catalog = Directory('${root.path}/catalog-cache');
    await catalog.create(recursive: true);
    await _write(catalog, 'catalog.json', utf8.decode(raw));
    return entries;
  }

  static const _guideFile = 'documentation-index.json';
  static const _guideMaxBytes = 256 * 1024;

  Future<Map<String, OfficialGuide>> refreshGuides(Directory root) async =>
      (await refreshGuideSnapshot(root)).guides;

  Future<OfficialGuideSnapshot> refreshGuideSnapshot(Directory root) async {
    final raw = await _read(officialGuideIndexUri, _guideMaxBytes);
    final snapshot = OfficialGuideSnapshot.read(raw);
    _check();
    final folder = Directory('${root.path}/catalog-cache');
    await folder.create(recursive: true);
    await _writeBytes(folder, _guideFile, raw);
    return snapshot;
  }

  static Future<Map<String, OfficialGuide>> cachedGuides(
    Directory root,
  ) async => (await cachedGuideSnapshot(root))?.guides ?? const {};

  static Future<OfficialGuideSnapshot?> cachedGuideSnapshot(
    Directory root,
  ) async {
    try {
      final file = File('${root.path}/catalog-cache/$_guideFile');
      if (await file.exists() && await file.length() <= _guideMaxBytes) {
        return OfficialGuideSnapshot.read(await file.readAsBytes());
      }
    } on FormatException {
      // A damaged optional guide cache must not hide official recordings.
    } on FileSystemException {
      // Use recording metadata when local guide details cannot be read.
    }
    return null;
  }

  static Future<List<OfficialAudio>> cachedCatalog(Directory root) async {
    final file = File('${root.path}/catalog-cache/catalog.json');
    try {
      if (await file.exists() && await file.length() <= 6 * 1024 * 1024) {
        return await OfficialAudio.browseInBackground(await file.readAsBytes());
      }
    } on FormatException {
      // Keep the independently saved preview offer usable on update.
    }
    final legacy = await cachedOffer(root);
    return legacy == null ? [] : [legacy];
  }

  Future<OfficialAudio> check(Directory root) async {
    final raw = await _read(officialCatalogUri, 6 * 1024 * 1024);
    final asset = OfficialAudio.select(raw);
    asset.verifyManifest(await _read(asset.manifestUrl, 2 * 1024 * 1024));
    _check();
    final catalog = Directory('${root.path}/catalog-cache');
    await catalog.create(recursive: true);
    await _write(catalog, 'offer.json', jsonEncode(asset.toJson()));
    return asset;
  }

  static Future<OfficialAudio?> cachedOffer(Directory root) async {
    final file = File('${root.path}/catalog-cache/offer.json');
    if (!await file.exists()) return null;
    if (await file.length() > 16384)
      throw const FormatException('Stored OCF catalog entry is too large.');
    return OfficialAudio.fromJson(_map(jsonDecode(await file.readAsString())));
  }

  static File pinnedPath(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) {
    final proof = asset._requireEncoding(format);
    if (!_recordingId.hasMatch(proof.assetId)) {
      throw const FormatException('Invalid recording identity.');
    }
    return File(
      '${root.path}/official-offline/${proof.assetId}.${format.extension}',
    );
  }

  static Directory editionPath(Directory root, String tag) {
    if (!_tag.hasMatch(tag) && tag != _archiveTag) {
      throw const FormatException('Unknown recording edition.');
    }
    return Directory('${root.path}/official-editions/$tag');
  }

  static File editionReadyPath(
    Directory folder,
    OfficialRecordingFormat format,
  ) => File(
    '${folder.path}/${format == OfficialRecordingFormat.mp3 ? 'ready.json' : 'ready-flac.json'}',
  );

  /// Transcripts and Smart Play use the exact edition, not its recording encoding.
  static Future<File> editionSupplementReceipt(
    Directory folder, {
    bool preferFlac = false,
  }) async {
    final mp3 = editionReadyPath(folder, OfficialRecordingFormat.mp3);
    final flac = editionReadyPath(folder, OfficialRecordingFormat.flac);
    final preferred = preferFlac ? flac : mp3;
    if (await FileSystemEntity.type(preferred.path, followLinks: false) !=
        FileSystemEntityType.notFound)
      return preferred;
    return preferFlac ? mp3 : flac;
  }

  static File editionAudioPath(
    Directory edition,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) {
    final proof = asset._requireEncoding(format);
    if (!_recordingId.hasMatch(proof.assetId)) {
      throw const FormatException('Invalid recording identity.');
    }
    return File('${edition.path}/audio/${proof.assetId}.${format.extension}');
  }

  static File _editionPartial(File target, String digest) =>
      File('${target.path}.$digest.part');

  static Future<int> editionRecordingRemaining(
    Directory edition,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    final proof = asset._requireEncoding(format);
    final target = editionAudioPath(edition, asset, format: format);
    if (await _matchesLength(target, proof.bytes)) return 0;
    final partial = _editionPartial(target, proof.sha);
    if (await FileSystemEntity.type(partial.path, followLinks: false) !=
        FileSystemEntityType.file)
      return proof.bytes;
    final offset = await partial.length();
    return offset <= proof.bytes ? proof.bytes - offset : proof.bytes;
  }

  static Future<bool> _matchesLength(File file, int bytes) async =>
      await FileSystemEntity.type(file.path, followLinks: false) ==
          FileSystemEntityType.file &&
      await file.length() == bytes;

  static Future<File?> availableOfflineFile(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    final proof = asset.encoding(format);
    if (proof == null) return null;
    final manual = pinnedPath(root, asset, format: format);
    if (await _matchesLength(manual, proof.bytes)) return manual;
    final edition = editionPath(root, asset.tag);
    if (await FileSystemEntity.type(
          editionReadyPath(edition, format).path,
          followLinks: false,
        ) !=
        FileSystemEntityType.file) {
      return null;
    }
    final packed = editionAudioPath(edition, asset, format: format);
    return await _matchesLength(packed, proof.bytes) ? packed : null;
  }

  static Future<File?> resolveVerifiedOfflineFile(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    if (asset.encoding(format) == null) return null;
    final manual = pinnedPath(root, asset, format: format);
    if (await verifyEditionFile(manual, asset, format: format)) return manual;
    final edition = editionPath(root, asset.tag);
    if (await FileSystemEntity.type(
          editionReadyPath(edition, format).path,
          followLinks: false,
        ) !=
        FileSystemEntityType.file) {
      return null;
    }
    final candidate = editionAudioPath(edition, asset, format: format);
    return await verifyEditionFile(candidate, asset, format: format)
        ? candidate
        : null;
  }

  static Future<bool> isPinned(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async => await availableOfflineFile(root, asset, format: format) != null;

  static Future<bool> verifyEditionFile(
    File file,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    final proof = asset.encoding(format);
    return proof != null &&
        await _matchesLength(file, proof.bytes) &&
        (await sha256.bind(file.openRead()).first).toString() == proof.sha;
  }

  /// Reject incomplete catalog subsets regardless of how many files arrived.
  Future<void> verifyEditionManifest(
    List<OfficialAudio> offers, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    if (offers.isEmpty)
      throw const FormatException('The edition has no recordings.');
    final first = offers.first;
    final body = await _read(first.manifestUrl, 2 * 1024 * 1024);
    validateCompleteEditionManifest(offers, body);
    if (format != OfficialRecordingFormat.mp3) {
      for (final offer in offers) {
        offer.verifyManifest(body, format: format);
        _check();
      }
    }
    _check();
  }

  /// Called only after [verifyEditionManifest]; existing finished files and
  /// individually saved recordings are reused without accessing the network.
  Future<File> downloadVerifiedEditionRecording(
    Directory root,
    Directory edition,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    final proof = asset._requireEncoding(format);
    final target = editionAudioPath(edition, asset, format: format);
    if (await verifyEditionFile(target, asset, format: format)) {
      _check();
      return target;
    }
    final original = pinnedPath(root, asset, format: format);
    if (await verifyEditionFile(original, asset, format: format)) {
      await target.parent.create(recursive: true);
      final stage = await target.parent.createTemp('.download-');
      try {
        final copy = await original.copy('${stage.path}/audio.part');
        if (!await verifyEditionFile(copy, asset, format: format)) {
          throw const FormatException(
            'The saved source changed during copying.',
          );
        }
        _check();
        final installed = await copy.rename(target.path);
        final partial = _editionPartial(target, proof.sha);
        if (await FileSystemEntity.type(partial.path, followLinks: false) ==
            FileSystemEntityType.file)
          await partial.delete();
        return installed;
      } finally {
        await stage.delete(recursive: true);
      }
    }
    _check();
    return _resumeEditionRecording(target, proof, progress);
  }

  static final _activeEditionRecordings = <String>{};

  Future<File> _resumeEditionRecording(
    File target,
    OfficialRecordingAsset asset,
    void Function(int, int)? progress,
  ) => _resumePinnedDownload(
    target,
    _editionPartial(target, asset.sha),
    asset.url,
    asset.bytes,
    asset.sha,
    progress,
  );

  Future<File> _resumePinnedDownload(
    File target,
    File file,
    Uri url,
    int bytes,
    String digest,
    void Function(int, int)? progress,
  ) async {
    if (!_activeEditionRecordings.add(file.absolute.path)) {
      throw const FileSystemException(
        'An edition task is already writing this recording.',
      );
    }
    try {
      await target.parent.create(recursive: true);
      final kind = await FileSystemEntity.type(file.path, followLinks: false);
      if (kind != FileSystemEntityType.notFound &&
          kind != FileSystemEntityType.file) {
        throw const FileSystemException('Invalid recording checkpoint.');
      }
      var offset = kind == FileSystemEntityType.file ? await file.length() : 0;
      if (offset >= bytes) {
        if (offset == bytes &&
            (await sha256.bind(file.openRead()).first).toString() == digest) {
          _check();
          progress?.call(offset, bytes);
          return await file.rename(target.path);
        }
        await file.delete();
        offset = 0;
      }
      _check();
      final response = await _fetch(url, offset: offset);
      if (response.statusCode == HttpStatus.partialContent) {
        if (response.headers.value(HttpHeaders.contentRangeHeader) !=
            'bytes $offset-${bytes - 1}/${bytes}') {
          await response.listen(null).cancel();
          throw const FormatException(
            'The server returned an invalid recording range.',
          );
        }
      } else {
        // A host that ignores Range returned the complete representation.
        // Write it from zero; never append a 200 response to a partial.
        offset = 0;
      }
      if (response.contentLength >= 0 &&
          response.contentLength != bytes - offset) {
        await response.listen(null).cancel();
        throw const FormatException(
          'The audio size did not match the release.',
        );
      }
      _check();
      final writer = await file.open(
        mode: offset > 0 ? FileMode.append : FileMode.write,
      );
      var count = offset;
      progress?.call(count, bytes);
      try {
        await for (final chunk in response.timeout(
          const Duration(seconds: 35),
        )) {
          _check();
          if (count + chunk.length > bytes) {
            await writer.truncate(offset);
            throw const FormatException('The audio exceeded the release size.');
          }
          await writer.writeFrom(chunk);
          count += chunk.length;
          progress?.call(count, bytes);
        }
        await writer.flush();
      } finally {
        await writer.close();
      }
      _check();
      if (count != bytes) {
        throw const FormatException(
          'The audio transfer ended early. Resume to finish it.',
        );
      }
      if ((await sha256.bind(file.openRead()).first).toString() != digest) {
        await file.delete();
        throw const FormatException(
          'The download checksum did not match. Nothing was installed.',
        );
      }
      _check();
      return await file.rename(target.path);
    } finally {
      _activeEditionRecordings.remove(file.absolute.path);
    }
  }

  static Directory _temporaryStore(Directory root) =>
      Directory('${root.path}/official-temporary');

  static Future<void> discardTemporary(File file) async {
    // The decoder might still hold a handle briefly after natural EOF.
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        if (await file.parent.exists())
          await file.parent.delete(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  static Future<void> pruneAbandonedTemporary(Directory root) async {
    final store = _temporaryStore(root);
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    try {
      if (!await store.exists()) return;
      await for (final entry in store.list(followLinks: false)) {
        if (entry is Directory &&
            entry.uri.pathSegments.reversed.skip(1).first.startsWith('play-') &&
            (await entry.stat()).modified.isBefore(cutoff)) {
          await discardTemporary(File('${entry.path}/recording.mp3'));
        }
      }
    } on FileSystemException {
      // An unavailable cache must not stop local playback.
    }
  }

  Future<File> temporary(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    final proof = asset._requireEncoding(format);
    final store = _temporaryStore(root);
    await store.create(recursive: true);
    final folder = await store.createTemp('play-');
    final target = File('${folder.path}/recording.${format.extension}');
    try {
      return await _download(target, asset, proof, progress);
    } catch (_) {
      await discardTemporary(target);
      rethrow;
    }
  }

  Future<File> pin(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    final proof = asset._requireEncoding(format);
    final target = pinnedPath(root, asset, format: format);
    if (await verifyEditionFile(target, asset, format: format)) {
      _check();
      return target;
    }
    await _verifyDownloadManifest(asset, format);
    final folder = Directory('${root.path}/official-recording-partials');
    await folder.create(recursive: true);
    if (await FileSystemEntity.type(folder.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid recording checkpoint folder.');
    }
    return _resumePinnedDownload(
      target,
      File('${folder.path}/${proof.sha}-${proof.bytes}.part'),
      proof.url,
      proof.bytes,
      proof.sha,
      progress,
    );
  }

  Future<File> _download(
    File target,
    OfficialAudio asset,
    OfficialRecordingAsset proof,
    void Function(int, int)? progress,
  ) async {
    await _verifyDownloadManifest(asset, proof.format);
    return _downloadVerified(
      target,
      proof.url,
      proof.bytes,
      proof.sha,
      progress,
    );
  }

  Future<void> _verifyDownloadManifest(
    OfficialAudio asset,
    OfficialRecordingFormat format,
  ) async {
    // Recheck the catalog-selected release manifest, never trusting imported URLs.
    asset.verifyManifest(
      await _read(asset.manifestUrl, 2 * 1024 * 1024),
      format: format,
    );
    _check();
  }

  /// Download an immutable, already pinned release asset. The caller owns
  /// the disposable target directory and decides when the asset is installed.
  Future<File> downloadPinnedAsset(
    File target, {
    required Uri url,
    required int bytes,
    required String digest,
    void Function(int, int)? progress,
  }) {
    if (url.host != 'github.com' ||
        !_allow(url) ||
        bytes <= 0 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('Invalid pinned OCF asset.');
    }
    return _downloadVerified(target, url, bytes, digest, progress);
  }

  static Directory _focusBedCheckpointFolder(Directory root) =>
      Directory(root.path + '/official-focus-partials');

  static File _focusBedCheckpoint(Directory root, int bytes, String digest) =>
      File('${_focusBedCheckpointFolder(root).path}/$digest-$bytes.part');

  /// Estimate the remaining network bytes for this exact pinned bed.
  /// The downloader still verifies the complete digest before installation.
  static Future<int> pinnedFocusBedRemaining(
    Directory root, {
    required int bytes,
    required String digest,
  }) async {
    if (bytes <= 0 || !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('Invalid pinned OCF asset.');
    }
    try {
      final folder = _focusBedCheckpointFolder(root);
      if (await FileSystemEntity.type(folder.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        return bytes;
      }
      final partial = _focusBedCheckpoint(root, bytes, digest);
      if (await FileSystemEntity.type(partial.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return bytes;
      }
      final offset = await partial.length();
      // A full unverified checkpoint may need a complete replacement.
      return offset < bytes ? bytes - offset : bytes;
    } on FileSystemException {
      return bytes;
    }
  }

  /// Preserve only an incomplete, manifest-pinned Focus bed in private cache.
  /// The caller still owns the staged output and the verified Library import.
  Future<File> resumePinnedFocusBed(
    Directory root,
    File target, {
    required Uri url,
    required int bytes,
    required String digest,
    OfficialFarfieldPreset? preset,
    void Function(int, int)? progress,
  }) async {
    final approvedPath = preset == null
        ? RegExp(
            r'^/ocfproject-org/open-consciousness-functions-audio/releases/download/focus-beds-[0-9]+\.[0-9]+\.[0-9]+/ocf-focus-[0-9]+-farfield\.flac$',
          ).hasMatch(url.path)
        : url.path == '/$_repository/releases/download/'
              '$officialPresetReleaseTag/${preset.asset}' &&
              bytes == preset.bytes &&
              digest == preset.sha;
    if (url.host != 'github.com' ||
        !_allow(url) ||
        url.hasQuery ||
        url.hasFragment ||
        !approvedPath ||
        bytes <= 0 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('Invalid pinned OCF asset.');
    }
    final folder = _focusBedCheckpointFolder(root);
    final type = await FileSystemEntity.type(folder.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) await folder.create();
    if (await FileSystemEntity.type(folder.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid Focus bed checkpoint folder.');
    }
    return _resumePinnedDownload(
      target,
      _focusBedCheckpoint(root, bytes, digest),
      url,
      bytes,
      digest,
      progress,
    );
  }

  Future<File> _downloadVerified(
    File target,
    Uri url,
    int bytes,
    String digest,
    void Function(int, int)? progress,
  ) async {
    final store = target.parent;
    await store.create(recursive: true);
    final stage = await store.createTemp('.download-');
    try {
      final file = File('${stage.path}/audio.part');
      final response = await _fetch(url);
      if (response.contentLength >= 0 && response.contentLength != bytes) {
        throw const FormatException(
          'The audio size did not match the release.',
        );
      }
      // Write bounded chunks to a staging file. IOSink.addStream closes
      // its backing file after an input-stream error; a second close can
      // mask the network failure with a misleading local file error.
      final writer = await file.open(mode: FileMode.write);
      var count = 0;
      try {
        await for (final chunk in response.timeout(
          const Duration(seconds: 35),
        )) {
          _check();
          if (count + chunk.length > bytes) {
            throw const FormatException('The audio exceeded the release size.');
          }
          await writer.writeFrom(chunk);
          count += chunk.length;
          progress?.call(count, bytes);
        }
        await writer.flush();
      } finally {
        await writer.close();
      }
      _check();
      if (count != bytes ||
          (await sha256.bind(file.openRead()).first).toString() != digest) {
        throw const FormatException(
          'The download checksum did not match. Nothing was installed.',
        );
      }
      _check();
      return await file.rename(target.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  static Future<File> verifiedOfflineFile(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    asset._requireEncoding(format);
    final file = await resolveVerifiedOfflineFile(root, asset, format: format);
    if (file == null) {
      throw const FormatException(
        'The offline recording is missing or changed. Download a verified copy again.',
      );
    }
    final path = file.path;
    if (await Isolate.run(() => NativeEngine.fileDuration(path)) <= 0) {
      throw const FormatException(
        'This device cannot decode the downloaded recording.',
      );
    }
    return file;
  }

  static Future<void> _write(Directory folder, String name, String text) =>
      _writeBytes(folder, name, utf8.encode(text));

  static Future<void> _writeBytes(
    Directory folder,
    String name,
    List<int> raw,
  ) async {
    final stage = await folder.createTemp('.metadata-');
    try {
      final file = await File('${stage.path}/new.json')
          .writeAsBytes(raw, flush: true);
      await file.rename('${folder.path}/$name');
    } finally {
      await stage.delete(recursive: true);
    }
  }
}
