// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/direct_release_selection.dart';
import 'package:ocf_preview/preview_apk_preparation.dart';

final _signer = 'a' * 64;
final _bytes = List<int>.generate(100, (i) => i);
final _hash = sha256.convert(_bytes).toString();
final InstalledDirectChannel _installed = (
  directDistribution: true,
  includePrereleases: true,
  platform: 'android',
  architecture: 'arm64-v8a',
  identity: 'org.ocfproject.ocf.preview',
  signerSha256: _signer,
  build: 2230,
  system: 35,
);
DirectReleaseAsset _asset({
  int bytes = 100,
  String? hash,
  String abi = 'arm64-v8a',
  String file = 'ocf-preview_0.1.0-alpha.224_android_arm64.apk',
  int build = 2240,
  String? signer,
  String? identity,
}) => (
  tag: 'v0.1.0-alpha.224',
  file: file,
  platform: 'android',
  architecture: abi,
  identity: identity ?? _installed.identity,
  signerSha256: signer ?? _signer,
  sha256: hash ?? _hash,
  bytes: bytes,
  build: build,
  minimumSystem: 24,
  prerelease: true,
);

PreviewApkResponse _reply({
  int status = 200,
  String? location,
  int length = 100,
  Stream<List<int>>? bytes,
  void Function()? closed,
}) => (
  status: status,
  location: location,
  length: length,
  bytes: bytes ?? Stream.value(_bytes),
  close: closed ?? () {},
);

void main() {
  late Directory cache;
  setUp(
    () async => cache = await Directory.systemTemp.createTemp('ocf-apk-test-'),
  );
  tearDown(() async => cache.delete(recursive: true));

  test('eligible bytes are staged privately only after explicit preparation', () async {
    final requests = <Uri>[];
    var nativeChecks = 0;
    final selected = _asset();
    final prepare = PreviewApkPreparation(
      installed: _installed,
      stagingRoot: () async => cache,
      open: (uri, _) async {
        requests.add(uri);
        if (requests.length == 1) {
          return _reply(
            status: 302,
            location: 'https://release-assets.githubusercontent.com/apk',
          );
        }
        return _reply(
          length: -1,
          bytes: Stream.fromIterable([
            _bytes.sublist(0, 41),
            _bytes.sublist(41),
          ]),
        );
      },
      verifyArchive: (stage, asset) async {
        nativeChecks++;
        expect(asset, selected);
        expect(stage, startsWith('pending-'));
        expect(
          await File('${cache.path}/$stage/payload.apk').readAsBytes(),
          _bytes,
        );
        return true;
      },
    );
    expect(requests, isEmpty);
    final staged = await prepare.prepare(selected);
    expect(
      requests.first.toString(),
      'https://github.com/ocfproject-org/ocf-app/releases/download/v0.1.0-alpha.224/${selected.file}',
    );
    expect(requests, hasLength(2));
    expect(nativeChecks, 1);
    await staged.discard();
    expect(await cache.list().isEmpty, isTrue);
  });

  test(
    'rejected channel, wrong ABI/path/build/signer/size never opens HTTP',
    () async {
      final prep = PreviewApkPreparation(
        installed: _installed,
        stagingRoot: () async => throw StateError('unexpected cache access'),
        open: (_, _) async => throw StateError('unexpected HTTPS request'),
        verifyArchive: (_, _) async =>
            throw StateError('unexpected verification'),
      );
      for (final incompatible in [
        _asset(identity: 'org.ocfproject.ocf'),
        _asset(identity: 'org.ocfproject.ocf.labs'),
        _asset(abi: 'x86_64'),
        _asset(file: 'wrong.apk'),
        _asset(build: 2230),
        _asset(signer: 'b' * 64),
        _asset(bytes: 512 * 1024 * 1024 + 1),
      ]) {
        await expectLater(
          prep.prepare(incompatible),
          throwsA(
            isA<PreviewApkException>().having(
              (e) => e.failure,
              'reason',
              PreviewApkFailure.incompatible,
            ),
          ),
        );
      }
    },
  );

  test(
    'bad redirects, overrun, truncated, and wrong-hash files leave no APK',
    () async {
      for (final response in [
        _reply(status: 302, location: 'https://example.org/apk'),
        _reply(
          status: 302,
          location: 'http://release-assets.githubusercontent.com/apk',
        ),
        _reply(bytes: Stream.value(_bytes.sublist(1))),
        _reply(bytes: Stream.value([..._bytes, 0])),
        _reply(bytes: Stream.value(_bytes.reversed.toList())),
        _reply(length: 99),
      ]) {
        var requests = 0;
        final prep = PreviewApkPreparation(
          installed: _installed,
          stagingRoot: () async => cache,
          open: (_, _) async {
            requests++;
            return response;
          },
          verifyArchive: (_, _) async =>
              throw StateError('should not parse archive'),
        );
        await expectLater(
          prep.prepare(_asset()),
          throwsA(isA<PreviewApkException>()),
        );
        expect(requests, 1);
        expect(await cache.list().isEmpty, isTrue);
      }
    },
  );

  test(
    'native package verification cannot be bypassed by a valid checksum',
    () async {
      final prep = PreviewApkPreparation(
        installed: _installed,
        stagingRoot: () async => cache,
        open: (_, _) async => _reply(),
        verifyArchive: (_, _) async => false,
      );
      await expectLater(
        prep.prepare(_asset()),
        throwsA(
          isA<PreviewApkException>().having(
            (e) => e.failure,
            'reason',
            PreviewApkFailure.rejectedPackage,
          ),
        ),
      );
      expect(await cache.list().isEmpty, isTrue);
    },
  );

  test(
    'cancel closes the transfer before native check and deletes the stage',
    () async {
      final incoming = StreamController<List<int>>.broadcast();
      addTearDown(incoming.close);
      final opened = Completer<void>();
      final cancel = Completer<void>();
      var closed = false;
      final prep = PreviewApkPreparation(
        installed: _installed,
        stagingRoot: () async => cache,
        open: (_, _) async {
          opened.complete();
          return _reply(bytes: incoming.stream, closed: () => closed = true);
        },
        verifyArchive: (_, _) async => throw StateError('cancelled'),
      );
      final operation = prep.prepare(_asset(), cancel: cancel.future);
      await opened.future;
      cancel.complete();
      await expectLater(
        operation,
        throwsA(
          isA<PreviewApkException>().having(
            (e) => e.failure,
            'reason',
            PreviewApkFailure.cancelled,
          ),
        ),
      );
      expect(closed, isTrue);
      expect(await cache.list().isEmpty, isTrue);
    },
  );
}
