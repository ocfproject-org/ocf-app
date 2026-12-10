// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_edition_transcripts.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/offline_editions.dart';
import 'package:ocf_preview/smart.dart';

const id = 'OCF-BOD-003';
const revision = 'aa0ac3fd2dc2359f';
const _chunk = 1024 * 1024;

// The single 192-sample stereo-silence frame from a synthetic FFmpeg FLAC.
final frame = base64Decode('//gZGADtAAAAAAAAm7o=');
String digest(List<int> bytes) => sha256.convert(bytes).toString();
({int bytes, String sha}) proof(List<int> bytes) =>
    (bytes: bytes.length, sha: digest(bytes));

final _assetId = 'asset-${'a' * 64}';
final _manifest = 'b' * 64;

OfficialAudio _offer({String? manifest, String? edition}) => OfficialAudio(
  assetId: _assetId,
  title: 'Fixture',
  functionId: id,
  tag: 'audio-0.3.0',
  edition: edition ?? '0.3.0',
  locale: 'en-US',
  voice: 'Mike — Original Voice',
  sha: 'c' * 64,
  bytes: 1,
  filename: 'fixture.mp3',
  sourceCommit: 'd' * 40,
  manifestSha: manifest ?? _manifest,
);

class _Headers implements HttpHeaders {
  final values = <String, String>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      values[name] = value.toString();
  @override
  String? value(String name) => values[name];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reply extends Stream<List<int>> implements HttpClientResponse {
  _Reply(this.statusCode, this.contentLength, this.parts, {String? range}) {
    if (range != null) headers.set(HttpHeaders.contentRangeHeader, range);
  }
  @override
  final int statusCode, contentLength;
  final Stream<List<int>> parts;
  @override
  final headers = _Headers();
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => parts.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

typedef _Route = _Reply Function(Uri uri, String? range);

class _Request implements HttpClientRequest {
  _Request(this.uri, this.route);
  final Uri uri;
  final _Route route;
  @override
  final headers = _Headers();
  @override
  bool followRedirects = true;
  @override
  Future<HttpClientResponse> close() async {
    expect(followRedirects, isFalse);
    expect(headers.value(HttpHeaders.acceptEncodingHeader), 'identity');
    return route(uri, headers.value(HttpHeaders.rangeHeader));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements HttpClient {
  _Client(this.route);
  final _Route route;
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request(url, route);
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Fixture {
  _Fixture({bool compact = false})
    : original = Uint8List(compact ? 42 + frame.length : _chunk + 47) {
    final offset = compact ? 42 : 0;
    if (compact) {
      // A complete stereo FLAC sharing the exact Smart Play master hash.
      ByteData.sublistView(original)
        ..setUint32(0, 0x664c6143)
        ..setUint32(4, 0x80000022)
        ..setUint16(8, 192)
        ..setUint16(10, 192)
        ..setUint64(18, (44100 << 44) | (1 << 41) | (15 << 36) | 192);
    }
    original.setAll(offset, frame);
    final master = ['original-$id', offset, frame.length, 192, 1];
    final replacement = ['return-short', 0, frame.length, 192, 1];
    final control = {
      'control': 'return',
      'name': 'Waking Return',
      'original': 'full',
    };
    index = utf8.encode(
      jsonEncode({
        'revision': revision,
        'rate': 44100,
        'master': [master, master],
        'checks': [
          {
            ...control,
            'options': {
              'short': {
                'from': 1,
                'to': 2,
                'frames': 0,
                'packets': [replacement],
              },
              'off': {
                'from': 1,
                'to': 2,
                'frames': -192,
                'packets': <Object>[],
              },
            },
          },
        ],
      }),
    );
    Map<String, Object> item(List<int> bytes, String name) => {
      'sha256': digest(bytes),
      'bytes': bytes.length,
      'url':
          'https://ocfproject-org.github.io/ocf-smart-play-media-01/v0.3.0/$name.flac',
      'chunks': [
        for (var i = 0; i < bytes.length; i += _chunk)
          digest(
            bytes.sublist(
              i,
              i + _chunk < bytes.length ? i + _chunk : bytes.length,
            ),
          ),
      ],
    };
    registry = utf8.encode(
      jsonEncode({
        'revision': revision,
        'inventory': {
          'original-$id': item(original, 'master'),
          'return-short': item(clip, 'clip'),
        },
        'sessions': {
          id: {
            'controls': [
              {
                ...control,
                'options': {'short': true, 'off': true},
              },
            ],
          },
        },
      }),
    );
    seal = SmartOfflineSeal(
      edition: '0.3.0',
      revision: revision,
      registry: proof(registry),
      originalProofs: {id: (bytes: original.length, sha: digest(original))},
      assetCount: 2,
      mediaBytes: original.length + clip.length,
      indexes: {id: proof(index)},
    );
  }

  final Uint8List original;
  final clip = [...frame, 42];
  late final List<int> registry, index;
  late final SmartOfflineSeal seal;
  final requests = <(String, String?)>[];

  SmartTransfer transfer([_Route? route]) =>
      SmartTransfer.withOfflineSealForTesting(
        _Client((uri, range) {
          requests.add((uri.pathSegments.last, range));
          return (route ?? good)(uri, range);
        }),
        seal,
      );

  _Reply good(Uri uri, String? range) {
    final body = switch (uri.pathSegments.last) {
      'registry.json' => registry,
      '$id.json' => index,
      'master.flac' => original,
      'clip.flac' => clip,
      _ => throw StateError('Unexpected fixture request'),
    };
    if (range == null) {
      return _Reply(200, body.length, Stream.value(body));
    }
    final pieces = RegExp(r'^bytes=(\d+)-(\d+)$').firstMatch(range)!;
    final start = int.parse(pieces[1]!), end = int.parse(pieces[2]!);
    final part = body.sublist(start, end + 1);
    return _Reply(
      206,
      part.length,
      Stream.value(part),
      range: 'bytes $start-$end/${body.length}',
    );
  }

  File master(Directory stage) =>
      File('${stage.path}/smart-play/assets/${digest(original)}.flac');
  File partial(Directory stage) => File('${master(stage).path}.part');

  Future<void> ready(Directory folder) => File('${folder.path}/ready.json')
      .writeAsString(
        jsonEncode({
          'schema': 1,
          'tag': 'audio-0.3.0',
          'edition': '0.3.0',
          'manifestSha256': _manifest,
          'smartRevision': revision,
          'assets': [_assetId],
        }),
      );
}

void main() {
  late _Fixture fixture;
  late Directory root, stage;
  setUp(() async {
    fixture = _Fixture();
    root = await Directory.systemTemp.createTemp('ocf-smart-offline-');
    stage = Directory('${root.path}/official-editions/audio-0.3.0');
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'cold reopen with HTTP blocked after download and older edition removal',
    () async {
      const format = OfficialRecordingFormat.flac;
      final catalog = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      );
      final published = catalog.firstWhere(
        (r) => r.functionId == id && r.edition == '0.3.0',
      );
      fixture = _Fixture(compact: true);
      final flac = fixture.original;
      final mp3 = File('test/fixtures/official-encoding/official.mp3')
          .readAsBytesSync();
      final voice = published.stableVoiceId!;
      final encoded = {
        'assetId': 'asset-${'f' * 64}',
        'sha256': digest(flac),
        'bytes': flac.length,
        'filename': 'offline-test.flac',
      };
      final session = {
        'function_id': id,
        'kind': 'function',
        'title': published.title,
        'locale': published.locale,
        'edition': published.edition,
        'voice_id': voice,
        'voice_name': published.voice,
      };
      final provenance = {
        'master_sha256': 'a' * 64,
        'source_manifest_sha256': 'b' * 64,
      };
      final manifest = utf8.encode(
        jsonEncode({
          'schema_version': 1,
          'tag': published.tag,
          'repository': 'ocfproject-org/open-consciousness-functions-audio',
          'source_commit': published.sourceCommit,
          'edition': published.edition,
          'assets': [
            {
              'asset_id': published.assetId,
              'sha256': digest(mp3),
              'size_bytes': mp3.length,
              'remote_filename': 'offline-test.mp3',
              'format': 'mp3',
              'session': session,
              'provenance': provenance,
            },
            {
              'asset_id': encoded['assetId'],
              'sha256': encoded['sha256'],
              'size_bytes': flac.length,
              'remote_filename': encoded['filename'],
              'format': 'flac',
              'session': session,
              'provenance': provenance,
            },
          ],
        }),
      );
      final recording = OfficialAudio.fromJson({
        ...published.toJson(),
        'manifestSha256': digest(manifest),
        'filename': 'offline-test.mp3',
        'sha256': digest(mp3),
        'bytes': mp3.length,
        'flacEncoding': encoded,
      });
      final guideData = jsonDecode(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      final words = utf8.encode(
        'Synthetic transcript for offline verification.',
      );
      final entry = guideData['editions'][recording.assetId];
      entry['sha'] = recording.sha;
      final sidecar = entry['transcript'];
      sidecar['size_bytes'] = words.length;
      sidecar['sha256'] = digest(words);
      final guides = OfficialFunctionGuides.read(jsonEncode(guideData));
      final item = guides.recording(recording)!.transcript!;
      final requests = <String>[];
      final originals = OfficialTransfer(
        client: _Client((uri, range) {
          final filename = uri.pathSegments.last;
          requests.add(filename);
          final bytes = switch (filename) {
            'publication.json' => manifest,
            'offline-test.flac' => flac,
            _ => throw StateError('Unexpected download: $filename'),
          };
          return _Reply(200, bytes.length, Stream.value(bytes));
        }),
      );
      final reused = SmartOfflineOriginals([recording], seal: fixture.seal);
      expect(reused.bytes, flac.length);
      final smart = fixture.transfer();
      final plan = await smart.offlineInventory('0.3.0');
      final pack = OfflineEdition([recording]);
      final store = OfflineEditionStore(root);
      final transcriptClient = HttpClient();
      expect(
        await smart.missingOfflineBytes(stage, '0.3.0', originals: reused),
        plan.totalBytes - flac.length,
      );
      final totalBytes =
          flac.length + plan.totalBytes - reused.bytes + words.length;
      final progressValues = <int>[];
      await store.download(
        pack,
        originals: originals,
        format: format,
        checkEnvironment: (_) async {},
        checkCancelled: () {},
        progress: (current, total, _) {
          expect(total, totalBytes);
          expect(current, inInclusiveRange(0, total));
          progressValues.add(current);
        },
        supplement: OfflineEditionSupplement(
          revision: plan.revision,
          bytes: plan.totalBytes - reused.bytes + words.length,
          fetch: (folder, check, progress) async {
            await OfficialEditionTranscripts.verifyOrFetch(
              folder,
              item,
              client: transcriptClient,
              beforeFile: check,
              cancelled: () => false,
              fetchForTest: (_) async => words,
            );
            await smart.downloadOffline(
              folder,
              plan,
              originals: reused,
              beforeFile: check,
              progress: (actual, _) => progress(words.length + actual),
            );
          },
          verify: (folder) async {
            expect(
              await OfficialEditionTranscripts.checkStored(folder, item),
              isTrue,
            );
            await smart.verifyOffline(folder, plan, originals: reused);
          },
          cancel: smart.cancel,
        ),
      );
      expect(progressValues.last, totalBytes);
      expect(await fixture.master(stage).exists(), isFalse);
      expect(fixture.requests.map((r) => r.$1), isNot(contains('master.flac')));
      expect(
        await smart.missingOfflineBytes(stage, '0.3.0', originals: reused),
        0,
      );
      expect(
        await smart.hasOfflineLayout(stage, '0.3.0', originals: reused),
        isTrue,
      );
      originals.close();
      smart.close();
      transcriptClient.close();
      expect(requests, ['publication.json', 'offline-test.flac']);
      expect(await File('${stage.path}/ready.json').exists(), isFalse);

      // The new MP3 cache carries only original tracks/transcripts.
      // It must not mask the later or earlier complete FLAC Smart Play cache.
      await File('${stage.path}/ready.json').writeAsString(
        jsonEncode({
          'schema': 1,
          'tag': recording.tag,
          'edition': recording.edition,
          'manifestSha256': recording.manifestSha,
          'assets': [recording.assetId],
          'smartRevision': null,
        }),
      );
      final older = OfficialTransfer.editionPath(root, 'audio-0.2.0');
      await older.create(recursive: true);
      await store.removeDownload('audio-0.2.0');
      expect(await older.exists(), isFalse);
      await HttpOverrides.runZoned(() async {
        final saved = (await OfflineEditionStore(
          root,
        ).savedRecordings()).single;
        final audio = await OfficialTransfer.resolveVerifiedOfflineFile(
          root,
          saved,
          format: format,
        );
        expect(audio!.path, endsWith('.flac'));
        expect(await audio.readAsBytes(), flac);
        expect(
          await OfficialTransfer.resolveVerifiedOfflineFile(root, saved),
          isNull,
        );
        expect(
          await OfficialEditionTranscripts.readReady(
            root,
            saved,
            item,
            guides: guides,
          ),
          utf8.decode(words),
        );
        final local = fixture.transfer(
          (_, _) => throw StateError('Network is disabled'),
        );
        try {
          final resolver = await SmartOfflineResolver.forOffer(
            root,
            saved,
            seal: fixture.seal,
          );
          expect(resolver, isNotNull);
          final options = await local.catalog(offline: resolver);
          final output = await local.prepare(root, saved, options, {
            'return': 'short',
          }, offline: resolver);
          expect((await output.readAsBytes()).take(4), ascii.encode('fLaC'));
          final damaged = List<int>.of(flac)..[flac.length - 1] ^= 1;
          await audio.writeAsBytes(damaged);
          await expectLater(
            local.prepare(root, saved, options, {
              'return': 'short',
            }, offline: resolver),
            throwsFormatException,
          );
        } finally {
          local.close();
        }
      }, createHttpClient: (_) => throw StateError('Network is disabled'));
    },
  );

  test('MP3-only receipt never claims Smart Play is cached', () async {
    await stage.create(recursive: true);
    await File('${stage.path}/ready.json').writeAsString(
      jsonEncode({
        'schema': 1,
        'tag': 'audio-0.3.0',
        'edition': '0.3.0',
        'manifestSha256': _manifest,
        'assets': [_assetId],
        'smartRevision': null,
      }),
    );
    expect(
      await SmartOfflineResolver.forOffer(root, _offer(), seal: fixture.seal),
      isNull,
    );
  });

  test('committed sealed edition cold-reopens and renders offline; corruption never streams', () async {
    final transfer = fixture.transfer();
    final plan = await transfer.offlineInventory('0.3.0');
    expect(plan.fileCount, 4);
    var count = 0, complete = 0;
    await transfer.downloadOffline(
      stage,
      plan,
      beforeFile: () async {
        count++;
      },
      progress: (bytes, total) {
        complete = bytes;
        expect(total, plan.totalBytes);
      },
    );
    expect(count, plan.fileCount);
    expect(complete, plan.totalBytes);
    expect(await transfer.verifiedOfflineBytes(stage, plan), plan.totalBytes);
    expect(await transfer.hasOfflineLayout(stage, '0.3.0'), isTrue);
    await transfer.verifyOffline(stage, plan);
    transfer.close();
    expect(
      await SmartOfflineResolver.forOffer(root, _offer(), seal: fixture.seal),
      isNull,
    );
    await fixture.ready(stage);
    final originalsOnly = File('${stage.path}/ready-flac.json');
    final data = jsonDecode(
      await File('${stage.path}/ready.json').readAsString(),
    );
    data['smartRevision'] = null;
    await originalsOnly.writeAsString(jsonEncode(data));

    final cold = fixture.transfer(
      (_, _) => throw StateError('Network must not be used'),
    );
    final resolver = await SmartOfflineResolver.forOffer(
      root,
      _offer(),
      seal: fixture.seal,
    );
    expect(resolver, isNotNull);
    final catalog = await cold.catalog(offline: resolver);
    expect(catalog.controls(id).single.options, ['short', 'off']);
    final flac = await cold.prepare(root, _offer(), catalog, {
      'return': 'short',
    }, offline: resolver);
    expect((await flac.readAsBytes()).take(4), ascii.encode('fLaC'));
    expect(await flac.length(), 42 + 2 * frame.length + 1);
    await expectLater(
      SmartOfflineResolver.forOffer(
        root,
        _offer(manifest: 'e' * 64),
        seal: fixture.seal,
      ),
      throwsFormatException,
    );
    final master = fixture.master(stage);
    final damaged = await master.readAsBytes()
      ..[0] = 0;
    await master.writeAsBytes(damaged);
    expect(
      await cold.hasOfflineLayout(stage, '0.3.0'),
      isTrue,
    ); // A fast layout check is not a hash check.
    await expectLater(cold.verifyOffline(stage, plan), throwsFormatException);
    await expectLater(
      cold.prepare(root, _offer(), catalog, {
        'return': 'short',
      }, offline: resolver),
      throwsFormatException,
    );
    await master.delete();
    expect(await cold.hasOfflineLayout(stage, '0.3.0'), isFalse);
    cold.close();
  });

  test('range resume discards a corrupt tail and rejects incorrect Content-Range', () async {
    final first = fixture.transfer((uri, range) {
      if (uri.pathSegments.last != 'master.flac')
        return fixture.good(uri, range);
      final badTail = List<int>.filled(47, 5);
      return _Reply(
        206,
        fixture.original.length,
        Stream.fromIterable([fixture.original.sublist(0, _chunk), badTail]),
        range:
            'bytes 0-${fixture.original.length - 1}/${fixture.original.length}',
      );
    });
    final plan = await first.offlineInventory('0.3.0');
    await expectLater(
      first.downloadOffline(stage, plan),
      throwsFormatException,
    );
    first.close();
    expect(await fixture.partial(stage).length(), _chunk);
    await fixture.partial(stage).writeAsBytes([7, 9], mode: FileMode.append);
    final wrong = fixture.transfer((uri, range) {
      if (uri.pathSegments.last != 'master.flac')
        return fixture.good(uri, range);
      expect(range, 'bytes=$_chunk-${fixture.original.length - 1}');
      return _Reply(
        206,
        47,
        Stream.value(fixture.original.sublist(_chunk)),
        range: 'bytes 0-46/${fixture.original.length}',
      );
    });
    await expectLater(
      wrong.downloadOffline(stage, plan),
      throwsFormatException,
    );
    wrong.close();
    expect(await fixture.partial(stage).length(), _chunk);
    final resumed = fixture.transfer();
    await resumed.downloadOffline(stage, plan);
    expect(
      fixture.requests,
      contains(('master.flac', 'bytes=$_chunk-${fixture.original.length - 1}')),
    );
    await resumed.verifyOffline(stage, plan);
    resumed.close();
  });

  test('unexpected full range response is discarded, then that asset safely restarts', () async {
    final first = fixture.transfer();
    final plan = await first.offlineInventory('0.3.0');
    await expectLater(
      first.downloadOffline(
        stage,
        plan,
        progress: (bytes, _) {
          if (bytes >= fixture.registry.length + fixture.index.length + _chunk)
            first.cancel();
        },
      ),
      throwsA(isA<TransferCancelled>()),
    );
    expect(await fixture.partial(stage).length(), _chunk);
    fixture.requests.clear();
    final restarted = fixture.transfer((uri, range) {
      if (uri.pathSegments.last == 'master.flac' && range != null) {
        return _Reply(200, 47, Stream.value(List<int>.filled(47, 9)));
      }
      return fixture.good(uri, range);
    });
    await restarted.downloadOffline(stage, plan);
    expect(fixture.requests.take(2), [
      ('master.flac', 'bytes=$_chunk-${fixture.original.length - 1}'),
      ('master.flac', null),
    ]);
    await restarted.verifyOffline(stage, plan);
    restarted.close();
  });

  test(
    'different edition fails before HTTP and wrong pinned index is rejected',
    () async {
      final transfer = fixture.transfer((uri, range) {
        if (uri.pathSegments.last == '$id.json') {
          final other = [...fixture.index]..[1] = 0;
          return _Reply(200, other.length, Stream.value(other));
        }
        return fixture.good(uri, range);
      });
      await expectLater(
        transfer.offlineInventory('older'),
        throwsUnsupportedError,
      );
      expect(fixture.requests, isEmpty);
      final plan = await transfer.offlineInventory('0.3.0');
      await expectLater(
        transfer.downloadOffline(stage, plan),
        throwsFormatException,
      );
      expect(await transfer.hasOfflineLayout(stage, '0.3.0'), isFalse);
      expect(fixture.requests.map((pair) => pair.$1), [
        'registry.json',
        '$id.json',
      ]);
      transfer.close();
    },
  );

  final deployedMetadata = Platform.environment['OCF_SMART_METADATA_FIXTURE'];
  test(
    'all published pinned packet indexes and reachable assets match',
    () async {
      final client = _Client((uri, range) {
        expect(uri.host, 'ocfproject.org');
        expect(range, isNull);
        final source = File('$deployedMetadata/${uri.pathSegments.last}');
        return _Reply(200, source.lengthSync(), source.openRead());
      });
      final transfer = SmartTransfer.withOfflineSealForTesting(client);
      final plan = await transfer.offlineInventory('0.3.0');
      expect(plan.fileCount, 127);
      expect(plan.totalBytes, 4964240730);
      expect(smartOfflineEstimate('0.3.0'), (
        totalBytes: plan.totalBytes,
        fileCount: plan.fileCount,
      ));
      expect(smartOfflineEstimate('older'), isNull);
      var files = 0;
      await expectLater(
        transfer.downloadOffline(
          stage,
          plan,
          beforeFile: () async {
            // Stop before media. Reaching this gate also proves exact equality
            // between the validated reachable set and all declared media sources.
            if (++files == 61) transfer.cancel();
          },
        ),
        throwsA(isA<TransferCancelled>()),
      );
      expect(files, 61);
      expect(Directory('${stage.path}/smart-play/assets').listSync(), isEmpty);
    },
    skip: deployedMetadata == null
        ? 'Requires hash-pinned public metadata only'
        : false,
  );
}
