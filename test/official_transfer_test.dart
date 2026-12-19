// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/local_storage.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/official_farfield_presets.dart';

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(
    this.stream,
    this.contentLength, {
    this.statusCode = 200,
    this.range,
  });
  final Stream<List<int>> stream;
  @override
  final int contentLength;
  @override
  final int statusCode;
  final String? range;
  @override
  HttpHeaders get headers =>
      _Headers()..values[HttpHeaders.contentRangeHeader] = range;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Headers implements HttpHeaders {
  final values = <String, Object?>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value;
  }

  @override
  String? value(String name) => values[name] as String?;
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
  _Client(this.asset, this.manifest, this.body, {this.ranged = false});
  final bool ranged;
  _Request? recordingRequest;
  final OfficialAudio asset;
  final List<int> manifest;
  final Stream<List<int>> body;

  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;
  @override
  void close({bool force = false}) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    if (url == asset.manifestUrl) {
      return _Request(_Response(Stream.value(manifest), manifest.length));
    }
    expect(url, asset.url);
    final req = _Request(_Response(
      body, ranged ? 3 : asset.bytes,
      statusCode: ranged ? HttpStatus.partialContent : HttpStatus.ok,
      range: ranged ? 'bytes 3-5/6' : null,
    ));
    return recordingRequest = req;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DirectClient implements HttpClient {
  _DirectClient(this.url, this.response);
  final Uri url;
  final _Response response;
  int requests = 0;
  late _Request lastRequest;
  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;
  @override
  void close({bool force = false}) {}
  @override
  Future<HttpClientRequest> getUrl(Uri uri) async {
    expect(uri, url);
    requests++;
    return lastRequest = _Request(response);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final expected = [1, 2, 3, 4, 5, 6];
  final hash = sha256.convert(expected).toString();
  for (final rangeSupported in [true, false]) {
    test(
      'edition retry requests only missing bytes (Range: $rangeSupported)',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'ocf-edition-partial-',
        );
        addTearDown(() => root.delete(recursive: true));
        final edition = OfficialTransfer.editionPath(root, 'audio-0.3.0');
        final audio = OfficialAudio(
          assetId: 'asset-${'1' * 64}',
          title: 'Synthetic recording',
          functionId: 'OCF-FND-001',
          tag: 'audio-0.3.0',
          edition: '0.3.0',
          locale: 'en-US',
          voice: 'Fixture',
          sha: hash,
          bytes: expected.length,
          filename: 'fixture.mp3',
          sourceCommit: 'a' * 40,
          manifestSha: 'a' * 64,
        );
        final target = OfficialTransfer.editionAudioPath(edition, audio);
        Future<File> download(_DirectClient client) async {
          final transfer = OfficialTransfer(client: client);
          try {
            return await transfer.downloadVerifiedEditionRecording(
              root,
              edition,
              audio,
            );
          } finally {
            transfer.close();
          }
        }

        final first = _DirectClient(
          audio.url,
          _Response(() async* {
            yield expected.take(3).toList();
            throw const SocketException('Synthetic drop');
          }(), expected.length),
        );
        await expectLater(download(first), throwsA(isA<SocketException>()));
        expect(
          first.lastRequest.headers.value(HttpHeaders.rangeHeader),
          isNull,
        );
        expect(await target.exists(), isFalse);
        expect(
          await OfficialTransfer.editionRecordingRemaining(edition, audio),
          3,
        );

        final bad = _DirectClient(
          audio.url,
          _Response(
            Stream.value([4, 5, 6]),
            3,
            statusCode: 206,
            range: 'bytes 2-4/6',
          ),
        );
        await expectLater(download(bad), throwsFormatException);
        expect(
          await OfficialTransfer.editionRecordingRemaining(edition, audio),
          3,
        );
        expect(await target.exists(), isFalse);

        final second = _DirectClient(
          audio.url,
          _Response(
            Stream.value(rangeSupported ? expected.skip(3).toList() : expected),
            rangeSupported ? 3 : expected.length,
            statusCode: rangeSupported ? 206 : 200,
            range: rangeSupported ? 'bytes 3-5/6' : null,
          ),
        );
        expect(await (await download(second)).readAsBytes(), expected);
        expect(
          second.lastRequest.headers.value(HttpHeaders.rangeHeader),
          'bytes=3-',
        );
        expect(await target.parent.list().toList(), hasLength(1));
        final reused = _DirectClient(
          audio.url,
          _Response(const Stream.empty(), 0),
        );
        expect(await (await download(reused)).readAsBytes(), expected);
        expect(reused.requests, 0);
      },
    );
  }
  test('Pinned Focus payload streams from exact GitHub URL and checks bytes and digest', () async {
    final root = await Directory.systemTemp.createTemp('ocf-focus-transfer-');
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/bed.flac');
    final url = Uri.parse(
      'https://github.com/ocfproject-org/open-consciousness-functions-audio/releases/download/focus-beds-0.3.0/ocf-focus-10-farfield.flac',
    );
    Future<File> fetch(List<int> body, {int? declared}) async {
      final client = _DirectClient(
        url,
        _Response(Stream.value(body), declared ?? body.length),
      );
      final transfer = OfficialTransfer(client: client);
      try {
        return await transfer.downloadPinnedAsset(
          file,
          url: url,
          bytes: expected.length,
          digest: hash,
        );
      } finally {
        transfer.close();
        expect(client.requests, 1);
      }
    }

    await expectLater(fetch([1, 2]), throwsFormatException);
    await expectLater(fetch([1, 2], declared: -1), throwsFormatException);
    await expectLater(
      fetch([...expected, 8], declared: -1),
      throwsFormatException,
    );
    await expectLater(fetch(List.filled(6, 0)), throwsFormatException);
    expect(await root.list().toList(), isEmpty);
    final valid = await fetch(expected);
    expect(await valid.readAsBytes(), expected);
    final client = _DirectClient(
      url,
      _Response(Stream.value(expected), expected.length),
    );
    final other = OfficialTransfer(client: client);
    addTearDown(other.close);
    expect(
      () => other.downloadPinnedAsset(
        file,
        url: Uri.parse('https://example.com/ocf.flac'),
        bytes: expected.length,
        digest: hash,
      ),
      throwsFormatException,
    );
    expect(client.requests, 0);
  });
  test('all 17 Quick Play picker installs reach the verified request', () async {
    final root = await Directory.systemTemp.createTemp('ocf-all-preset-pins-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final beds = await loadQuickPlayFocusBeds();
    expect(beds.length, 17);
    expect(beds.where((b) => b.preset?.id.endsWith('-mss') ?? false).length, 4);
    for (final bed in beds) {
      final client = _DirectClient(
        bed.url, _Response(const Stream.empty(), 0),
      );
      final transfer = OfficialTransfer(client: client);
      try {
        await expectLater(
          installOfficialFocusBed(library, bed, transfer, (_, _) {}),
          throwsA(isA<FormatException>().having(
            (e) => e.message, 'message', 'The audio size did not match the release.',
          )),
          reason: bed.title,
        );
        expect(client.requests, 1, reason: bed.title);
      } finally {
        transfer.close();
      }
    }
  });

  test('named preset verifies bytes and binds authorization to URL and manifest',
      () async {
    final root = await Directory.systemTemp.createTemp('ocf-preset-proof-');
    addTearDown(() => root.delete(recursive: true));
    const asset = 'ocf-preset-focus-10-mss-farfield-20m-steady-loop.flac';
    final preset = OfficialFarfieldPreset.decode(jsonEncode({
      'schema': 1, 'tag': officialPresetReleaseTag,
      'presets': [{
        'id': 'focus-10-mss', 'title': 'Focus 10 MSS', 'asset': asset,
        'bytes': expected.length, 'sha256': hash, 'seconds': 1200,
      }],
    })).single;
    final url = Uri.https('github.com',
      '/ocfproject-org/open-consciousness-functions-audio/releases/download/'
      '$officialPresetReleaseTag/$asset');
    final client = _DirectClient(url,
      _Response(Stream.value(expected), expected.length));
    final transfer = OfficialTransfer(client: client);
    addTearDown(transfer.close);
    final target = File('${root.path}/bed.flac');
    for (final (name, request, length, digest, proof) in [
      ('no preset proof', url, expected.length, hash, null),
      ('other host', url.replace(host: 'example.org'), expected.length, hash, preset),
      ('other release', url.replace(path: url.path.replaceFirst('0.1.0', '0.2.0')), expected.length, hash, preset),
      ('other asset', url.replace(path: url.path.replaceFirst('10-mss', '12-mss')), expected.length, hash, preset),
      ('extra query', url.replace(query: 'anything=1'), expected.length, hash, preset),
      ('extra fragment', url.replace(fragment: 'extra'), expected.length, hash, preset),
      ('wrong size', url, expected.length - 1, hash, preset),
      ('wrong hash', url, expected.length, '0' * 64, preset),
    ]) {
      await expectLater(
        transfer.resumePinnedFocusBed(root, target, url: request,
          bytes: length, digest: digest, preset: proof),
        throwsFormatException, reason: name,
      );
    }
    expect(client.requests, 0);
    final file = await transfer.resumePinnedFocusBed(root, target,
      url: url, bytes: expected.length, digest: hash, preset: preset);
    expect(await file.readAsBytes(), expected);
    expect(client.requests, 1);
  });

  for (final supportsRange in [true, false]) {
    test('Focus retry retains its partial (Range: $supportsRange)', () async {
      final root = await Directory.systemTemp.createTemp('ocf-focus-retry-');
      addTearDown(() => root.delete(recursive: true));
      final url = Uri.parse(
        'https://github.com/ocfproject-org/open-consciousness-functions-audio/releases/download/focus-beds-0.3.0/ocf-focus-10-farfield.flac',
      );
      final first = _DirectClient(
        url,
        _Response(Stream.fromIterable([expected.take(3).toList(),
          expected.skip(3).toList()]), expected.length),
      );
      final attempt = OfficialTransfer(client: first);
      addTearDown(attempt.close);
      final firstTarget = File(root.path + '/start/bed.flac');
      await expectLater(attempt.resumePinnedFocusBed(
        root, firstTarget,
        url: url, bytes: expected.length, digest: hash,
        progress: (done, _) { if (done == 3) attempt.cancel(); },
      ), throwsA(isA<TransferCancelled>()));
      expect(await firstTarget.exists(), isFalse);
      expect((await LocalAudioStorage(root).usage()).pausedFocus, 3);

      final storage = LocalAudioStorage(root);
      expect(await storage.clear(playbackBusy: () => false),
          (bytes: 0, skipped: 0));
      expect((await storage.usage()).pausedFocus, 3);

      Future<File> fetch(_DirectClient next) async {
        final transfer = OfficialTransfer(client: next);
        try {
          return await transfer.resumePinnedFocusBed(
            root, File(root.path + '/restart/bed.flac'),
            url: url, bytes: expected.length, digest: hash,
          );
        } finally {
          transfer.close();
        }
      }

      final invalid = _DirectClient(url, _Response(Stream.value([4, 5, 6]),
        3, statusCode: 206, range: 'bytes 2-4/6'));
      await expectLater(fetch(invalid), throwsFormatException);
      expect((await LocalAudioStorage(root).usage()).pausedFocus, 3);
      final recovery = _DirectClient(url, _Response(
        Stream.value(supportsRange ? expected.skip(3).toList() : expected),
        supportsRange ? 3 : expected.length,
        statusCode: supportsRange ? 206 : 200,
        range: supportsRange ? 'bytes 3-5/6' : null,
      ));
      expect(await (await fetch(recovery)).readAsBytes(), expected);
      expect(recovery.lastRequest.headers.value(HttpHeaders.rangeHeader), 'bytes=3-');
      expect((await LocalAudioStorage(root).usage()).temporary, 0);
    });
  }

  test(
    'Focus bed resume budget excludes retained bytes, not staging',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-focus-budget-');
      addTearDown(() => root.delete(recursive: true));
      const mib = 1024 * 1024, size = 253 * mib, free = 650 * mib;
      const retained = size * 9 ~/ 10;
      final digest = 'a' * 64;
      final folder = await Directory('${root.path}/official-focus-partials')
          .create();
      final checkpoint = File('${folder.path}/$digest-$size.part');
      Future<int> remaining() => OfficialTransfer.pinnedFocusBedRemaining(
        root,
        bytes: size,
        digest: digest,
      );
      Future<void> resize(int length) async {
        final handle = await checkpoint.open(mode: FileMode.write);
        await handle.truncate(length);
        await handle.close();
      }

      expect(await remaining(), size);
      await resize(retained);
      final rest = await remaining();
      expect(rest, size - retained);
      expect(rest + size + 300 * mib, lessThan(free));
      expect(size * 2 + 300 * mib, greaterThan(free));
      expect(
        await OfficialTransfer.pinnedFocusBedRemaining(
          root,
          bytes: size,
          digest: 'b' * 64,
        ),
        size,
      );
      await resize(size + 1);
      expect(await remaining(), size);
      await checkpoint.delete();
      await Link(checkpoint.path).create('${folder.path}/unrelated');
      expect(await remaining(), size);
    },
  );

  final focusFixture = Platform.environment['OCF_FOCUS_BED_FLAC'];
  test(
    'verified FLAC installs as durable signal audio and needs no second download',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-focus-import-');
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(root);
      final fixture = File(focusFixture!);
      final bytes = await fixture.length();
      final hash = (await sha256.bind(fixture.openRead()).first).toString();
      final bed = OfficialFocusBed.decode(
        jsonEncode({
          'schema': 1,
          'beds': [
            {
              'level': 10,
              'tag': 'focus-beds-0.3.0',
              'bytes': bytes,
              'sha256': hash,
              'seconds': 1,
            },
          ],
        }),
      ).single;
      final began = Completer<void>();
      final release = Completer<void>();
      Stream<List<int>> slowAudio() async* {
        began.complete();
        await release.future;
        yield* fixture.openRead();
      }

      final network = _DirectClient(
        bed.url,
        _Response(slowAudio(), bytes),
      );
      final transfer = OfficialTransfer(client: network);
      addTearDown(transfer.close);
      final writing = installOfficialFocusBed(
        library,
        bed,
        transfer,
        (_, _) {},
      );
      await began.future;
      final abandoned = OfficialTransfer(client: network);
      final waiter = expectLater(
        installOfficialFocusBed(library, bed, abandoned, (_, _) {}),
        throwsA(isA<TransferCancelled>()),
      );
      final second = OfficialTransfer(client: network);
      addTearDown(second.close);
      final waitingForSameBed = installOfficialFocusBed(
        library,
        bed,
        second,
        (_, _) {},
      );
      abandoned.cancel();
      await waiter;
      expect(transfer.cancelled, isFalse);
      expect(network.requests, 1);
      release.complete();
      final saved = await writing;
      expect((await waitingForSameBed).key, saved.key);
      expect(network.requests, 1);
      expect(saved.key, bed.key);
      expect(saved.role, MediaRole.signalBed);
      expect(saved.seconds, closeTo(1, .005));
      expect(library.isStandalone(saved), isTrue);
      expect(await Directory('${root.path}/intake').list().toList(), isEmpty);
      final copied = File(library.pathOf(saved));
      expect((await sha256.bind(copied.openRead()).first).toString(), hash);
      expect(
        (await installOfficialFocusBed(library, bed, transfer, (_, _) {})).key,
        bed.key,
      );
      expect(network.requests, 1);
      await copied.writeAsBytes(List.filled(bytes, 0));
      await expectLater(
        installOfficialFocusBed(library, bed, transfer, (_, _) {}),
        throwsFormatException,
      );
      expect(network.requests, 1);
    },
    skip: focusFixture == null
        ? 'Set OCF_FOCUS_BED_FLAC to a 1 second stereo FLAC and enable the native engine.'
        : false,
  );
  final id = 'asset-${'a' * 64}';
  final commit = 'b' * 40;
  final manifest = utf8.encode(
    jsonEncode({
      'schema_version': 1,
      'repository': 'ocfproject-org/open-consciousness-functions-audio',
      'tag': 'audio-0.3.0',
      'source_commit': commit,
      'edition': '0.3.0',
      'assets': [
        {
          'asset_id': id,
          'sha256': hash,
          'size_bytes': expected.length,
          'remote_filename': 'comfort.mp3',
          'format': 'mp3',
          'session': {
            'function_id': officialDemoFunction,
            'title': 'Comfort',
            'locale': 'en-US',
            'edition': '0.3.0',
            'voice_name': 'Synthetic test',
            'kind': 'function',
          },
        },
      ],
    }),
  );
  final asset = OfficialAudio.fromJson({
    'assetId': id,
    'title': 'Comfort',
    'functionId': officialDemoFunction,
    'tag': 'audio-0.3.0',
    'edition': '0.3.0',
    'locale': 'en-US',
    'voice': 'Synthetic test',
    'sha256': hash,
    'bytes': expected.length,
    'filename': 'comfort.mp3',
    'sourceCommit': commit,
    'manifestSha256': sha256.convert(manifest).toString(),
  });

  test(
    'Partial, corrupt and cancelled transfers never become pinned',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-transfer-test');
      addTearDown(() => root.delete(recursive: true));
      final target = OfficialTransfer.pinnedPath(root, asset);

      Stream<List<int>> interrupted() async* {
        yield [1, 2, 3];
        throw const SocketException('test connection interrupted');
      }

      Future<void> clean() async {
        expect(await OfficialTransfer.isPinned(root, asset), false);
        expect(await target.parent.list().toList(), isEmpty);
      }

      OfficialTransfer transfer(Stream<List<int>> response) =>
          OfficialTransfer(client: _Client(asset, manifest, response));
      final broken = transfer(interrupted());
      await expectLater(
        broken.pin(root, asset),
        throwsA(isA<SocketException>()),
      );
      broken.close();
      await clean();
      final corrupt = transfer(Stream.value([9, 9, 9, 9, 9, 9]));
      await expectLater(corrupt.pin(root, asset), throwsFormatException);
      corrupt.close();
      await clean();
      final cancelled = transfer(Stream.value(expected));
      await expectLater(
        cancelled.pin(root, asset, progress: (_, _) => cancelled.cancel()),
        throwsA(isA<TransferCancelled>()),
      );
      await clean();

      final retry = transfer(
        Stream.fromIterable([
          [1, 2, 3],
          [4, 5, 6],
        ]),
      );
      final file = await retry.pin(root, asset);
      retry.close();
      expect(await file.readAsBytes(), expected);
      expect(await OfficialTransfer.isPinned(root, asset), true);
      expect(await target.parent.list().map((e) => e.path).toList(), [
        target.path,
      ]);
    },
  );
  test('individual offline save resumes only missing bytes after reconnect', () async {
    final root = await Directory.systemTemp.createTemp('ocf-pin-resume-');
    addTearDown(() => root.delete(recursive: true));
    Stream<List<int>> interrupted() async* {
      yield expected.sublist(0, 3);
      throw const SocketException('synthetic disconnection');
    }

    final first = OfficialTransfer(client: _Client(asset, manifest, interrupted()));
    await expectLater(first.pin(root, asset), throwsA(isA<SocketException>()));
    first.close();
    expect(await OfficialTransfer.isPinned(root, asset), isFalse);
    final bytes = await LocalAudioStorage(root).usage();
    expect(bytes.pausedFocus, 3);
    expect(bytes.offline, 0);

    final client = _Client(
      asset, manifest, Stream.value(expected.sublist(3)), ranged: true,
    );
    final second = OfficialTransfer(client: client);
    addTearDown(second.close);
    final restored = await second.pin(root, asset);
    expect(client.recordingRequest!.headers.value(HttpHeaders.rangeHeader), 'bytes=3-');
    expect(await restored.readAsBytes(), expected);
    expect(await OfficialTransfer.isPinned(root, asset), isTrue);
    final usage = await LocalAudioStorage(root).usage();
    expect(usage.pausedFocus, 0);
    expect(usage.offline, expected.length);
  });

  test(
    'Temporary playback does not pin, and cancel or discard cleans it',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-preview-test');
      addTearDown(() => root.delete(recursive: true));
      final store = Directory('${root.path}/official-temporary');
      OfficialTransfer transfer() => OfficialTransfer(
        client: _Client(asset, manifest, Stream.value(expected)),
      );
      final cancelled = transfer();
      await expectLater(
        cancelled.temporary(
          root,
          asset,
          progress: (_, _) => cancelled.cancel(),
        ),
        throwsA(isA<TransferCancelled>()),
      );
      expect(await store.list().toList(), isEmpty);
      final playable = transfer();
      final file = await playable.temporary(root, asset);
      playable.close();
      expect(await file.readAsBytes(), expected);
      expect(await OfficialTransfer.isPinned(root, asset), isFalse);
      final offline = transfer();
      final pin = await offline.pin(root, asset);
      offline.close();
      await OfficialTransfer.discardTemporary(file);
      expect(await store.list().toList(), isEmpty);
      expect(await pin.readAsBytes(), expected);
      expect(await OfficialTransfer.isPinned(root, asset), isTrue);
    },
  );
}
