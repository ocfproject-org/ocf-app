// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';

const _repo = 'ocfproject-org/open-consciousness-functions-audio';
const _tag = 'audio-0.3.0';
const _edition = '0.3.0';
const _id = 'OCF-BOD-003';
const _voiceId = 'mike-original';
const _voice = 'Mike — Original Voice';
const _mp3 = OfficialRecordingFormat.mp3;
const _flac = OfficialRecordingFormat.flac;
const _mp3Body = [1, 2, 3, 4];
const _flacBody = [0x66, 0x4c, 0x61, 0x43, 7, 8];
String _hash(List<int> bytes) => sha256.convert(bytes).toString();
String _idFor(OfficialRecordingFormat format) =>
    'asset-${(format == _mp3 ? 'a' : 'b') * 64}';

Map<String, Object?> _manifestSession({String voiceId = _voiceId}) => {
  'function_id': _id,
  'kind': 'function',
  'title': 'Comfort',
  'edition': _edition,
  'locale': 'en-US',
  'voice_name': _voice,
  'voice_id': voiceId,
};

Map<String, Object?> _manifestRow(
  OfficialRecordingFormat format, {
  String voiceId = _voiceId,
  String? source,
}) {
  final bytes = format == _mp3 ? _mp3Body : _flacBody;
  return {
    'format': format.extension,
    'asset_id': _idFor(format),
    'size_bytes': bytes.length,
    'sha256': _hash(bytes),
    'remote_filename': 'comfort.${format.extension}',
    'session': _manifestSession(voiceId: voiceId),
    'provenance': {
      'master_sha256': 'f' * 64,
      'source_manifest_sha256': source ?? 'e' * 64,
    },
  };
}

List<int> _manifest({
  String flacVoice = _voiceId,
  String? flacSource,
  bool duplicate = false,
  bool wrongFilename = false,
}) => utf8.encode(
  jsonEncode({
    'schema_version': 1,
    'repository': _repo,
    'tag': _tag,
    'source_commit': 'd' * 40,
    'edition': _edition,
    'assets': [
      _manifestRow(_mp3),
      {
        ..._manifestRow(_flac, voiceId: flacVoice, source: flacSource),
        if (wrongFilename) 'remote_filename': 'unexpected.flac',
      },
      if (duplicate) {..._manifestRow(_flac), 'asset_id': 'asset-${'c' * 64}'},
    ],
  }),
);

List<int> _catalog(
  List<int> manifest, {
  bool duplicate = false,
  bool invalidUrl = false,
  bool omitFlac = false,
}) {
  Map<String, Object?> asset(OfficialRecordingFormat format) {
    final filename = 'comfort.${format.extension}';
    final row = _manifestRow(format);
    return {
      'format': format.extension,
      'asset_id': row['asset_id'],
      'size_bytes': row['size_bytes'],
      'sha256': row['sha256'],
      'filename': filename,
      'download_url': format == _flac && invalidUrl
          ? 'https://example.invalid/$filename'
          : 'https://github.com/$_repo/releases/download/$_tag/$filename',
    };
  }

  return utf8.encode(
    jsonEncode({
      'schema_version': 3,
      'distribution_repository': 'https://github.com/$_repo',
      'releases': [
        {
          'tag': _tag,
          'channel': 'stable',
          'version': _edition,
          'source_ocf_commit': 'd' * 40,
          'publication_manifest_sha256': _hash(manifest),
          'preparations': <Object>[],
          'functions': [
            {
              'function_id': _id,
              'sessions': [
                {
                  ..._manifestSession(),
                  'assets': [
                    asset(_mp3),
                    if (!omitFlac) asset(_flac),
                    if (duplicate) asset(_flac),
                  ],
                },
              ],
            },
          ],
        },
      ],
    }),
  );
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.bytes);
  final List<int> bytes;
  @override
  int get contentLength => bytes.length;
  @override
  int get statusCode => 200;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Headers implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  _Request(this.response);
  final _Response response;
  @override
  bool followRedirects = true;
  @override
  final headers = _Headers();
  @override
  Future<HttpClientResponse> close() async {
    expect(followRedirects, isFalse);
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements HttpClient {
  _Client(this.routes);
  final Map<Uri, List<int>> routes;
  final requests = <Uri>[];
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  void close({bool force = false}) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests.add(url);
    final body = routes[url];
    if (body == null) throw StateError('Unexpected request: $url');
    return _Request(_Response(body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'canonical original MP3 identity survives choosing a verified FLAC sibling',
    () {
      final manifest = _manifest();
      final original = OfficialAudio.browse(_catalog(manifest)).single;
      final flac = original.encoding(_flac)!;
      final mp3 = original.encoding(_mp3)!;
      expect(original.assetId, mp3.assetId);
      expect(original.sha, mp3.sha);
      expect(original.url, mp3.url);
      expect(original.flacSibling, (id: flac.assetId, sha: flac.sha));
      expect(flac.assetId, isNot(mp3.assetId));
      expect(flac.bytes, _flacBody.length);
      expect(flac.filename, 'comfort.flac');
      expect(flac.url.path, endsWith('/$_tag/comfort.flac'));
      original.verifyManifest(manifest);
      original.verifyManifest(manifest, format: _flac);
      final restored = OfficialAudio.fromJson(original.toJson());
      expect(restored.assetId, original.assetId);
      expect(restored.encoding(_flac)!.filename, flac.filename);
      restored.verifyManifest(manifest, format: _flac);
      expect(
        () => OfficialAudio.fromJson(original.toJson(), flacEncoding: mp3),
        throwsFormatException,
      );
    },
  );

  test(
    'ambiguous, absent, and wrong-host FLAC choices never switch to MP3',
    () async {
      final manifest = _manifest();
      final noPromise = [
        _catalog(manifest, duplicate: true),
        _catalog(manifest, invalidUrl: true),
        _catalog(manifest, omitFlac: true),
      ];
      final root = await Directory.systemTemp.createTemp(
        'ocf-original-format-',
      );
      addTearDown(() => root.delete(recursive: true));
      final client = _Client({});
      final transfer = OfficialTransfer(client: client);
      addTearDown(transfer.close);
      for (final data in noPromise) {
        final original = OfficialAudio.browse(data).single;
        expect(original.encoding(_flac), isNull);
        expect(original.encoding(_mp3)!.assetId, original.assetId);
        await expectLater(
          transfer.pin(root, original, format: _flac),
          throwsA(isA<OfficialFormatUnavailable>()),
        );
        expect(
          await OfficialTransfer.resolveVerifiedOfflineFile(
            root,
            original,
            format: _flac,
          ),
          isNull,
        );
      }
      expect(client.requests, isEmpty);
    },
  );

  test(
    'release pin alone cannot authorize a FLAC from another source or voice',
    () {
      for (final manifest in [
        _manifest(flacVoice: 'different-voice'),
        _manifest(flacSource: 'c' * 64),
        _manifest(duplicate: true),
        _manifest(wrongFilename: true),
      ]) {
        final offer = OfficialAudio.browse(_catalog(manifest)).single;
        offer.verifyManifest(manifest);
        expect(
          () => offer.verifyManifest(manifest, format: _flac),
          throwsFormatException,
        );
      }
    },
  );

  test('manual FLAC pin and temporary listen verify exact bytes and leave existing MP3 pin', () async {
    final manifest = _manifest();
    final offer = OfficialAudio.browse(_catalog(manifest)).single;
    final flac = offer.encoding(_flac)!;
    final root = await Directory.systemTemp.createTemp('ocf-format-pins-');
    addTearDown(() => root.delete(recursive: true));
    final older = OfficialTransfer.pinnedPath(root, offer);
    await older.parent.create();
    await older.writeAsBytes(_mp3Body);
    final client = _Client({offer.manifestUrl: manifest, flac.url: _flacBody});
    final transfer = OfficialTransfer(client: client);
    addTearDown(transfer.close);
    expect(await OfficialTransfer.isPinned(root, offer), isTrue);
    expect(
      await OfficialTransfer.isPinned(root, offer, format: _flac),
      isFalse,
    );
    final target = await transfer.pin(root, offer, format: _flac);
    expect(target.path, endsWith('/official-offline/${flac.assetId}.flac'));
    expect(await target.readAsBytes(), _flacBody);
    expect(
      (await OfficialTransfer.resolveVerifiedOfflineFile(
        root,
        offer,
        format: _flac,
      ))!.path,
      target.path,
    );
    final temporary = await transfer.temporary(root, offer, format: _flac);
    expect(temporary.path, endsWith('/recording.flac'));
    expect(client.requests, [
      offer.manifestUrl,
      flac.url,
      offer.manifestUrl,
      flac.url,
    ]);
    await OfficialTransfer.discardTemporary(temporary);
    expect(await older.readAsBytes(), _mp3Body);
    expect(await target.readAsBytes(), _flacBody);
  });

  test('bad FLAC digest never installs or opens MP3 as FLAC', () async {
    final manifest = _manifest();
    final offer = OfficialAudio.browse(_catalog(manifest)).single;
    final flac = offer.encoding(_flac)!;
    final root = await Directory.systemTemp.createTemp('ocf-bad-format-pin-');
    addTearDown(() => root.delete(recursive: true));
    final older = OfficialTransfer.pinnedPath(root, offer);
    await older.parent.create();
    await older.writeAsBytes(_mp3Body);
    final bad = [..._flacBody]..[5] = 99;
    final client = _Client({offer.manifestUrl: manifest, flac.url: bad});
    final transfer = OfficialTransfer(client: client);
    addTearDown(transfer.close);
    await expectLater(
      transfer.pin(root, offer, format: _flac),
      throwsFormatException,
    );
    expect(
      await OfficialTransfer.pinnedPath(root, offer, format: _flac).exists(),
      isFalse,
    );
    expect(
      await OfficialTransfer.resolveVerifiedOfflineFile(
        root,
        offer,
        format: _flac,
      ),
      isNull,
    );
    expect(await older.readAsBytes(), _mp3Body);
    expect(client.requests, [offer.manifestUrl, flac.url]);
  });

  final receiptPath = Platform.environment['OCF_FORMAT_MANIFEST_FIXTURES'];
  test(
    'deployed stable manifest verifies all catalogued MP3 and FLAC voice pairs',
    () async {
      final catalog = OfficialAudio.browse(
        await File('assets/catalog/catalog.json').readAsBytes(),
      );
      for (final tag in [_tag, 'audio-0.1.0-a6-20261111']) {
        final manifest = await File('$receiptPath/$tag.json').readAsBytes();
        final offers = catalog.where((item) => item.tag == tag).toList();
        expect(offers.length, tag == _tag ? 60 : 59);
        for (final offer in offers) {
          expect(offer.encoding(_flac), isNotNull);
          offer.verifyManifest(manifest, format: _flac);
        }
      }
    },
    skip: receiptPath == null
        ? 'Requires public metadata-only fixture directory'
        : false,
  );
}
