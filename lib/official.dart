// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'engine.dart';
import 'official_guides.dart';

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
final _filename = RegExp(r'^[a-zA-Z0-9_.-]{1,240}\.mp3$');
final _artFilename = RegExp(r'^[a-zA-Z0-9_.-]{1,240}\.png$');
final _commitSha = RegExp(r'^[a-f0-9]{40}$');

typedef OfficialPlaybackStarted = void Function(
  OfficialAudio,
  String, {
  File? temporary,
  int? metadataToken,
});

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
    this.flacSibling,
    this.durationSeconds,
  });
  final String assetId, title, functionId, tag, edition, locale, voice, sha;
  final String filename, sourceCommit, manifestSha;
  final int bytes;
  final double? durationSeconds;
  final String? stableVoiceId;
  final ({String id, String sha})? flacSibling;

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
  }) {
    final seconds = data['durationSeconds'];
    final item = OfficialAudio(
      assetId: _string(data['assetId']),
      title: _string(data['title']),
      functionId: _string(data['functionId']),
      tag: _string(data['tag']),
      edition: _string(data['edition']),
      locale: _string(data['locale']),
      voice: _string(data['voice']),
      sha: _string(data['sha256']),
      bytes: data['bytes'] is int ? data['bytes']! as int : 0,
      filename: _string(data['filename']),
      sourceCommit: _string(data['sourceCommit']),
      manifestSha: _string(data['manifestSha256']),
      stableVoiceId: stableVoiceId,
      flacSibling: flacSibling,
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
        item.bytes > 1024 * 1024 * 1024) {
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
  };

  bool get isPreparation => functionId == preparationLearningId;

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
          final stableVoice =
              voice is String &&
                  RegExp(r'^[A-Za-z0-9_.-]{1,100}$').hasMatch(voice)
              ? voice
              : null;
          final flacs = assets.where((asset) => asset['format'] == 'flac');
          final mp3s = assets.where((asset) => asset['format'] == 'mp3');
          ({String id, String sha})? sibling;
          if (stableVoice != null && flacs.length == 1 && mp3s.length == 1) {
            final row = flacs.single;
            final key = row['asset_id'];
            final sha = row['sha256'];
            final name = row['filename'];
            if (key is String &&
                RegExp(r'^asset-[a-f0-9]{64}$').hasMatch(key) &&
                sha is String &&
                _hex.hasMatch(sha) &&
                name is String &&
                RegExp(r'^[A-Za-z0-9_.-]{1,240}\.flac$').hasMatch(name) &&
                row['download_url'] ==
                    Uri.https(
                      'github.com',
                      '/$_repository/releases/download/$tag/$name',
                    ).toString()) {
              sibling = (id: key, sha: sha);
            }
          }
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
              flacSibling: sibling,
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

  void verifyManifest(List<int> data) => _verifiedRecording(data);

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

  Future<HttpClientResponse> _fetch(Uri source) async {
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
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      _check();
      if (response.statusCode == 200) return response;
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

  Future<Map<String, OfficialGuide>> refreshGuides(Directory root) async {
    final raw = await _read(officialGuideIndexUri, _guideMaxBytes);
    final guides = OfficialGuide.read(raw);
    _check();
    final folder = Directory('${root.path}/catalog-cache');
    await folder.create(recursive: true);
    await _write(folder, _guideFile, utf8.decode(raw));
    return guides;
  }

  static Future<Map<String, OfficialGuide>> cachedGuides(Directory root) async {
    try {
      final file = File('${root.path}/catalog-cache/$_guideFile');
      if (await file.exists() && await file.length() <= _guideMaxBytes) {
        return OfficialGuide.read(await file.readAsBytes());
      }
    } on FormatException {
      // A damaged optional guide cache must not hide official recordings.
    } on FileSystemException {
      // Use recording metadata when local guide details cannot be read.
    }
    return const {};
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

  static File pinnedPath(Directory root, OfficialAudio asset) =>
      File('${root.path}/official-offline/${asset.assetId}.mp3');

  static Future<bool> isPinned(Directory root, OfficialAudio asset) async {
    final file = pinnedPath(root, asset);
    return await file.exists() && await file.length() == asset.bytes;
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
    void Function(int, int)? progress,
  }) async {
    final store = _temporaryStore(root);
    await store.create(recursive: true);
    final folder = await store.createTemp('play-');
    final target = File('${folder.path}/recording.mp3');
    try {
      return await _download(target, asset, progress);
    } catch (_) {
      await discardTemporary(target);
      rethrow;
    }
  }

  Future<File> pin(
    Directory root,
    OfficialAudio asset, {
    void Function(int, int)? progress,
  }) async {
    final target = pinnedPath(root, asset);
    if (await isPinned(root, asset) &&
        (await sha256.bind(target.openRead()).first).toString() == asset.sha) {
      _check();
      return target;
    }
    return _download(target, asset, progress);
  }

  Future<File> _download(
    File target,
    OfficialAudio asset,
    void Function(int, int)? progress,
  ) async {
    // Recheck the catalog-selected release manifest, never trusting imported URLs.
    asset.verifyManifest(await _read(asset.manifestUrl, 2 * 1024 * 1024));
    _check();
    return _downloadVerified(
      target,
      asset.url,
      asset.bytes,
      asset.sha,
      progress,
    );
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
    OfficialAudio asset,
  ) async {
    final file = pinnedPath(root, asset);
    if (!await isPinned(root, asset) ||
        (await sha256.bind(file.openRead()).first).toString() != asset.sha) {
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

  static Future<void> _write(Directory folder, String name, String text) async {
    final stage = await folder.createTemp('.metadata-');
    try {
      final file = await File('${stage.path}/new.json')
          .writeAsString(text, flush: true);
      await file.rename('${folder.path}/$name');
    } finally {
      await stage.delete(recursive: true);
    }
  }
}
