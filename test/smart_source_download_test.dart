// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/local_storage.dart';
import 'package:ocf_preview/smart.dart';

class _Headers implements HttpHeaders {
  final values = <String, Object>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value;
  }
  @override
  String? value(String name) => values[name]?.toString();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Response extends StreamView<List<int>> implements HttpClientResponse {
  _Response(super.stream, this.contentLength, this.statusCode, [String? range]) {
    if (range != null) headers.set(HttpHeaders.contentRangeHeader, range);
  }
  @override
  final int contentLength, statusCode;
  @override
  final headers = _Headers();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  _Request(this.response);
  final _Response response;
  @override
  bool followRedirects = false;
  @override
  final headers = _Headers();
  @override
  Future<HttpClientResponse> close() async => response;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements HttpClient {
  _Client(this.index, this.media);
  final List<int> index;
  final _Response media;
  _Request? audioRequest;
  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    if (url.host == 'ocfproject.org') {
      return _Request(_Response(Stream.value(index), index.length, 200));
    }
    expect(url.host, 'ocfproject-org.github.io');
    return audioRequest = _Request(media);
  }
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final acceptRange in [true, false]) {
    test('Smart Play resumes a named unfinished source (range: $acceptRange)', () async {
      const id = 'OCF-BOD-003';
      const key = 'original-$id';
      final proof = sha256.convert([1, 2, 3, 4, 5, 6]).toString();
      final offer = OfficialAudio(
        assetId: 'asset-${'a' * 64}', title: 'Synthetic original', functionId: id,
        tag: 'audio-0.3.0', edition: '0.3.0', locale: 'en-US',
        voice: 'Mike — Original Voice', sha: 'b' * 64, bytes: 6,
        filename: 'synthetic.mp3', sourceCommit: 'c' * 40, manifestSha: 'd' * 64,
      );
      final catalog = SmartCatalog('0123456789abcdef', {
        key: {
          'sha256': proof, 'bytes': 6,
          'url': 'https://ocfproject-org.github.io/ocf-smart-play-media-01/v0.3.0/synthetic.flac',
        },
      }, {
        id: {
          'controls': [
            {'control': 'return', 'name': 'Return', 'original': 'normal', 'options': {'off': <String, Object?>{}}},
          ],
        },
      });
      final index = utf8.encode(jsonEncode({
        'revision': catalog.revision, 'rate': 44100,
        'master': [[key, 0, 6, 192, 1], [key, 0, 6, 192, 1]],
        'checks': [
          {'control': 'return', 'options': {'off': {'from': 1, 'to': 2, 'frames': -192, 'packets': <List<Object>>[]}}},
        ],
      }));
      final root = await Directory.systemTemp.createTemp('ocf-smart-resume-');
      addTearDown(() => root.delete(recursive: true));
      Stream<List<int>> interrupted() async* {
        yield [1, 2, 3];
        throw const SocketException('Interrupted test download');
      }
      final first = SmartTransfer.withOfflineSealForTesting(_Client(index, _Response(interrupted(), 6, 200)));
      final events = <SmartSourceDownload>[];
      Future<File> prepare(SmartTransfer transfer) => transfer.prepare(
        root, offer, catalog, {'return': 'off'},
        downloadStarted: (event) async => events.add(event),
        downloadProgress: events.add,
      );
      await expectLater(prepare(first), throwsA(isA<SocketException>()));
      first.close();
      expect(events.first, (key: key, received: 0, total: 6));
      expect(events.last.received, 3);
      expect((await LocalAudioStorage(root).usage()).pausedFocus, 3);
      final transfer = _Client(index, acceptRange
          ? _Response(Stream.value([4, 5, 6]), 3, 206, 'bytes 3-5/6')
          : _Response(Stream.value([1, 2, 3, 4, 5, 6]), 6, 200));
      final retry = SmartTransfer.withOfflineSealForTesting(transfer);
      addTearDown(retry.close);
      events.clear();
      // The synthetic bytes are intentionally not a playable FLAC. Only the
      // transport's final byte/hash validation and cache promotion should pass.
      await expectLater(prepare(retry), throwsA(isA<FormatException>()));
      expect(transfer.audioRequest!.headers.value(HttpHeaders.rangeHeader), 'bytes=3-5');
      expect(events.first.received, 3);
      expect(events.last.received, 6);
      expect(await File('${root.path}/smart-play-sources/$proof.flac').readAsBytes(), [1, 2, 3, 4, 5, 6]);
      expect((await LocalAudioStorage(root).usage()).pausedFocus, 0);
    });
  }
}
