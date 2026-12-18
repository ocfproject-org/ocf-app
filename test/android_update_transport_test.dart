// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/android_update_inventory.dart';
import 'package:ocf_preview/android_update_transport.dart';
import 'package:ocf_preview/installed_android_preview.dart';

const _cert =
    '768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c';
const _tag = 'v0.1.0-alpha.225';
const _file = 'ocf-preview_0.1.0-alpha.225_android_arm64.apk';
const _source = '0123456789012345678901234567890123456789';
const _releaseHost =
    'https://github.com/ocfproject-org/ocf-app/releases/download';
const _receipt = '$_releaseHost/$_tag/$androidUpdateReceiptName';
final _apkHash = 'a' * 64;
final _device = <Object?, Object?>{
  'identity': 'org.ocfproject.ocf.preview',
  'version': '0.1.0-alpha.222',
  'build': 2222,
  'abi': 'arm64-v8a',
  'minimumSdk': 24,
  'systemSdk': 35,
  'signerSha256': _cert,
};
final _installed = parseInstalledAndroidPreview(_device)!.channel;
final _notes =
    '''
# OCF App 0.1.0-alpha.225

Test release.

## Fixes
- Correctly scoped

Source: $_source

## Other history
- Not part of this version
''';
final _receiptBody = utf8.encode(
  jsonEncode({
    'schema': 1,
    'tag': _tag,
    'assets': [
      {
        'file': _file,
        'package': _installed.identity,
        'abi': _installed.architecture,
        'build': 2225,
        'minimumSdk': 24,
        'signerSha256': _cert,
        'bytes': 12345,
        'sha256': _apkHash,
      },
    ],
  }),
);

Map<String, Object?> _asset(String file, String hash, int bytes) => {
  'name': file,
  'browser_download_url': '$_releaseHost/$_tag/$file',
  'digest': 'sha256:$hash',
  'state': 'uploaded',
  'size': bytes,
};

Map<String, Object?> _release(
  String tag,
  List<Object?> assets, {
  String? body,
}) => {
  'tag_name': tag,
  'draft': false,
  'prerelease': false,
  'body': body,
  'published_at': '2026-12-18T20:00:00Z',
  'assets': assets,
};

Map<String, Object?> _android({String? notes}) => _release(_tag, [
  _asset(_file, _apkHash, 12345),
  _asset(
    androidUpdateReceiptName,
    sha256.convert(_receiptBody).toString(),
    _receiptBody.length,
  ),
], body: notes);

PublicUpdateResponse _reply({
  int status = 200,
  List<int> body = const [],
  String? location,
  bool limited = false,
}) => (status: status, body: body, location: location, rateLimited: limited);

PublicUpdateResponse _inventory(List<Object?> releases) =>
    _reply(body: utf8.encode(jsonEncode(releases)));

void main() {
  test('local identity accepts only pinned Preview, supported ABI and SDK', () {
    expect(parseInstalledAndroidPreview(_device)?.version, '0.1.0-alpha.222');
    for (final edit in [
      {'identity': 'org.ocfproject.ocf'},
      {'identity': 'org.ocfproject.ocf.labs'},
      {'abi': 'armeabi-v7a'},
      {'signerSha256': 'b' * 64},
      {'build': 2222.0},
      {'minimumSdk': 36},
      {'version': 'not an alpha'},
    ]) {
      expect(parseInstalledAndroidPreview({..._device, ...edit}), isNull);
    }
  });

  test(
    'pinned list checks the ABI receipt and exact notes, not newest desktop',
    () async {
      final requests = <Uri>[];
      final checker = AndroidPreviewUpdateChecker(
        get: (uri, max, timeout) async {
          requests.add(uri);
          expect(timeout, greaterThan(Duration.zero));
          if (uri.host == 'api.github.com') {
            expect(uri.queryParameters, {'page': '1', 'per_page': '5'});
            expect(max, androidInventoryMaxBytes);
            return _inventory([
              _release('v0.1.0-alpha.226', [
                _asset('desktop.deb', _apkHash, 12345),
              ]),
              _android(notes: _notes),
            ]);
          }
          expect(uri.toString(), _receipt);
          expect(max, _receiptBody.length);
          return _reply(body: _receiptBody);
        },
      );
      final result = await checker.check(_installed);
      expect(result?.asset.build, 2225);
      expect(result?.changelog, contains('Correctly scoped'));
      expect(result?.changelog, isNot(contains('Other history')));
      expect(requests, hasLength(2));
    },
  );

  test(
    'release asset CDN is the only allowed redirect, followed only once',
    () async {
      for (final host in [
        'release-assets.githubusercontent.com',
        'example.org',
      ]) {
        final requests = <Uri>[];
        final checker = AndroidPreviewUpdateChecker(
          get: (uri, _, _) async {
            requests.add(uri);
            if (uri.host == 'api.github.com') return _inventory([_android()]);
            if (uri.host == 'github.com') {
              return _reply(status: 302, location: 'https://$host/receipt');
            }
            return _reply(body: _receiptBody);
          },
        );
        final result = await checker.check(_installed);
        expect(result != null, host == 'release-assets.githubusercontent.com');
        expect(requests, hasLength(host == 'example.org' ? 2 : 3));
      }
    },
  );

  test(
    'absent or malformed receipts and unattested notes are never offered',
    () async {
      for (final response in [
        _reply(status: 404),
        _reply(body: utf8.encode('not a receipt')),
        _reply(body: List.filled(_receiptBody.length + 1, 5)),
      ]) {
        final checker = AndroidPreviewUpdateChecker(
          get: (uri, _, _) async => uri.host == 'api.github.com'
              ? _inventory([_android()])
              : response,
        );
        expect(await checker.check(_installed), isNull);
      }
      final checker = AndroidPreviewUpdateChecker(
        get: (uri, _, _) async => uri.host == 'api.github.com'
            ? _inventory([
                _android(notes: _notes.replaceFirst('alpha.225', 'alpha.224')),
              ])
            : _reply(body: _receiptBody),
      );
      expect((await checker.check(_installed))?.changelog, isNull);
    },
  );

  test(
    'no lookup on Play; offline and limits are separate typed failures',
    () async {
      final offline = AndroidPreviewUpdateChecker(
        get: (_, _, _) async {
          throw const SocketException('No connection');
        },
      );
      expect(
        await offline.check((
          directDistribution: false,
          includePrereleases: true,
          platform: 'android',
          architecture: 'arm64-v8a',
          identity: 'org.ocfproject.ocf',
          signerSha256: _cert,
          build: 2222,
          system: 35,
        )),
        isNull,
      );
      await expectLater(
        offline.check(_installed),
        throwsA(
          isA<DirectUpdateCheckException>().having(
            (e) => e.problem,
            'problem',
            DirectUpdateCheckProblem.offline,
          ),
        ),
      );
      final limited = AndroidPreviewUpdateChecker(
        get: (_, _, _) async => _reply(status: 403, limited: true),
      );
      await expectLater(
        limited.check(_installed),
        throwsA(
          isA<DirectUpdateCheckException>().having(
            (e) => e.problem,
            'problem',
            DirectUpdateCheckProblem.rateLimited,
          ),
        ),
      );
    },
  );

  test(
    'look farther than the first five but no more than four pages',
    () async {
      var pages = 0;
      final checker = AndroidPreviewUpdateChecker(
        get: (uri, _, _) async {
          if (uri.host != 'api.github.com') return _reply(body: _receiptBody);
          pages++;
          expect(uri.queryParameters['page'], '$pages');
          return _inventory(
            List.generate(
              5,
              (i) => pages == 4 && i == 0
                  ? _android()
                  : _release('v0.1.0-alpha.${300 - pages * 5 - i}', []),
            ),
          );
        },
      );
      expect((await checker.check(_installed))?.asset.tag, _tag);
      expect(pages, 4);
    },
  );
}
