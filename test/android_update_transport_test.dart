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

// Exact published Alpha.247 visible notes and receipt marker (the unrelated
// compressed bundled history footer is omitted). Reconstruct the public
// 844-byte two-ABI receipt from the release metadata and verify its digest.
const _maintenance247Body = '''
# OCF App 0.1.0-alpha.247

Test release.

- Maintenance release. No user-facing app changes.

Source: 26fe7ade4106cdd4c9662d9685bcaaefaec92efe
Previous release source: c812a5412f312c127ab607e979e4b1250be20f06

## Desktop downloads
Only packages listed under Assets are available for this version. Check the corresponding SHA-256 file before installing.
- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64. Install or upgrade with `sudo apt install ./<downloaded-file>.deb`; do not uninstall first.
- **Windows:** unsigned Windows 11 x64 portable ZIP. Extract the entire archive to a new folder and launch `ocf_preview.exe`. Keep your existing app data.
- Back up from OCF Settings before switching channels. These are preview builds, not store updates.

<!-- ocf-desktop-release-source:26fe7ade4106cdd4c9662d9685bcaaefaec92efe -->
<!-- ocf-release-plan:v1 v0.1.0-alpha.247 26fe7ade4106cdd4c9662d9685bcaaefaec92efe c812a5412f312c127ab607e979e4b1250be20f06 171b6a56f8ccc010ea99b4dc5f348cccba79f8c396715f25415d8866624318e3 f4b4c1a786db97a257f622e0ed3f6f1bf31734d34804b60e4b0e4e49b36c529b -->
''';
const _maintenance247Receipt = '''
{
  "schema": 1,
  "tag": "v0.1.0-alpha.247",
  "assets": [
    {
      "file": "ocf-preview_0.1.0-alpha.247_android_arm64.apk",
      "package": "org.ocfproject.ocf.preview",
      "abi": "arm64-v8a",
      "build": 2247,
      "minimumSdk": 24,
      "signerSha256": "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c",
      "bytes": 35752035,
      "sha256": "89184146c20e5b2562756c5df3688235ba3699806163ab06efe962018d5eb9bb"
    },
    {
      "file": "ocf-preview_0.1.0-alpha.247_android_x64.apk",
      "package": "org.ocfproject.ocf.preview",
      "abi": "x86_64",
      "build": 2247,
      "minimumSdk": 24,
      "signerSha256": "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c",
      "bytes": 37279825,
      "sha256": "2b2b9cda13c1e9ba9a0b0c05f2a8f9c59f25011311a4a9243f1f0fa88d866098"
    }
  ]
}
''';
const _maintenance247ReceiptHash =
    '973a66614495f959d56a06057950623f7b700d4bfc1bcd10090beb0e91c5be81';
const _maintenanceLine = '- Maintenance release. No user-facing app changes.';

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
    expect(parseInstalledAndroidPreview({..._device, 'abi': 'armeabi-v7a'})?.channel.architecture, 'armeabi-v7a');
    for (final edit in [
      {'identity': 'org.ocfproject.ocf'},
      {'identity': 'org.ocfproject.ocf.labs'},
      {'abi': 'x86'},
      {'abi': 'armeabi'},
      {'abi': 'arm64'},
      {'signerSha256': 'b' * 64},
      {'build': 2222.0},
      {'minimumSdk': 36},
      {'version': 'not an alpha'},
    ]) {
      expect(parseInstalledAndroidPreview({..._device, ...edit}), isNull);
    }
  });

  test('ARMv7 transport uses only the separate receipt and pinned package', () async {
    final arm = parseInstalledAndroidPreview({..._device, 'abi': 'armeabi-v7a'})!.channel;
    const armFile = 'ocf-preview_0.1.0-alpha.225_android_armv7.apk';
    final body = utf8.encode(jsonEncode({
      'schema': 1,
      'tag': _tag,
      'assets': [{
        'file': armFile, 'package': arm.identity, 'abi': arm.architecture,
        'build': 2225, 'minimumSdk': 24, 'signerSha256': _cert,
        'bytes': 12345, 'sha256': _apkHash,
      }],
    }));
    final requests = <Uri>[];
    Future<DirectUpdateOffer?> check({required bool includeArm}) async {
      final checker = AndroidPreviewUpdateChecker(get: (uri, _, _) async {
        requests.add(uri);
        if (uri.host == 'api.github.com') {
          return _inventory([_release(_tag, [
            _asset(_file, _apkHash, 12345),
            _asset(androidUpdateReceiptName, sha256.convert(_receiptBody).toString(), _receiptBody.length),
            if (includeArm) ...[
              _asset(armFile, _apkHash, 12345),
              _asset(androidArmv7UpdateReceiptName, sha256.convert(body).toString(), body.length),
            ],
          ], body: _notes)]);
        }
        expect(uri.toString(), '$_releaseHost/$_tag/$androidArmv7UpdateReceiptName');
        return _reply(body: body);
      });
      return checker.check(arm);
    }
    expect(await check(includeArm: false), isNull, reason: 'No cross-ABI legacy fallback');
    requests.clear();
    final offer = await check(includeArm: true);
    expect(offer?.asset.architecture, 'armeabi-v7a');
    expect(offer?.asset.file, armFile);
    expect(requests, hasLength(2));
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
    'Alpha.247 maintenance update shows only its own release notes',
    () async {
      final installed = parseInstalledAndroidPreview({
        ..._device,
        'version': '0.1.0-alpha.246',
        'build': 2246,
      })!.channel;
      const tag = 'v0.1.0-alpha.247';
      final receipt = utf8.encode(_maintenance247Receipt);
      expect(receipt, hasLength(844));
      expect(sha256.convert(receipt).toString(), _maintenance247ReceiptHash);

      Map<String, Object?> asset(String file, String hash, int bytes) => {
        ..._asset(file, hash, bytes),
        'browser_download_url': '$_releaseHost/$tag/$file',
      };
      Future<DirectUpdateOffer?> check(String body) async {
        final checker = AndroidPreviewUpdateChecker(
          get: (uri, _, _) async => uri.host == 'api.github.com'
              ? _inventory([
                  {
                    ..._release(tag, [
                      asset(
                        'ocf-preview_0.1.0-alpha.247_android_arm64.apk',
                        '89184146c20e5b2562756c5df3688235ba3699806163ab06efe962018d5eb9bb',
                        35752035,
                      ),
                      asset(
                        'ocf-preview_0.1.0-alpha.247_android_x64.apk',
                        '2b2b9cda13c1e9ba9a0b0c05f2a8f9c59f25011311a4a9243f1f0fa88d866098',
                        37279825,
                      ),
                      asset(
                        androidUpdateReceiptName,
                        _maintenance247ReceiptHash,
                        receipt.length,
                      ),
                    ], body: body),
                    'prerelease': true,
                  },
                ])
              : _reply(body: receipt),
        );
        return checker.check(installed);
      }

      final grouped = _maintenance247Body.replaceFirst(
        _maintenanceLine,
        '## Installation and updates\n\n$_maintenanceLine',
      );
      for (final body in [_maintenance247Body, grouped]) {
        final offer = await check(body);
        expect(offer?.asset.tag, tag);
        expect(offer?.asset.build, 2247);
        expect(
          offer?.changelog,
          '## 0.1.0-alpha.247\n\nInstallation and updates\n\n$_maintenanceLine',
        );
      }
      // No arbitrary headerless text, mixed notes, wrong version/source, or
      // cumulative changelog is accepted. Valid receipt eligibility is unchanged.
      for (final body in [
        _maintenance247Body.replaceFirst(_maintenanceLine, '- Other content.'),
        _maintenance247Body.replaceFirst(
          _maintenanceLine,
          '$_maintenanceLine\n- Extra.',
        ),
        _maintenance247Body.replaceFirst(
          _maintenanceLine,
          '## Fixes\n$_maintenanceLine',
        ),
        _maintenance247Body.replaceFirst(
          _maintenanceLine,
          '- Extra.\n$_maintenanceLine',
        ),
        _maintenance247Body.replaceFirst(
          'OCF App 0.1.0-alpha.247',
          'OCF App 0.1.0-alpha.246',
        ),
        _maintenance247Body.replaceFirst('Source: 26fe7ade', 'Source: invalid'),
        grouped.replaceFirst(
          _maintenanceLine,
          '$_maintenanceLine\n## Fixes\n- Extra.',
        ),
        grouped.replaceFirst(
          _maintenanceLine,
          '$_maintenanceLine\n- **Full Changelog**',
        ),
        grouped.replaceFirst(_maintenanceLine, '$_maintenanceLine\n- /compare/'),
      ]) {
        final offer = await check(body);
        expect(offer?.asset.build, 2247);
        expect(offer?.changelog, isNull, reason: body.split('Source:').first);
      }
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
