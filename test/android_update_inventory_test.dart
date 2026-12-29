// SPDX-License-Identifier: Apache-2.0

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/android_update_inventory.dart';
import 'package:ocf_preview/direct_release_selection.dart';

const _tag = 'v0.1.0-alpha.222';
const _file = 'ocf-preview_0.1.0-alpha.222_android_arm64.apk';
const _project = 'https://github.com/ocfproject-org/ocf-app/releases/download';
final _signer = 'a' * 64;
final _digest = 'b' * 64;

InstalledDirectChannel installed({
  bool direct = true,
  bool preview = true,
  String identity = 'org.ocfproject.ocf.preview',
  String abi = 'arm64-v8a',
  int sdk = 35,
  int build = 2221,
}) => (
  directDistribution: direct,
  includePrereleases: preview,
  platform: 'android',
  architecture: abi,
  identity: identity,
  signerSha256: _signer,
  build: build,
  system: sdk,
);

Map<String, Object?> receiptEntry() => {
  'file': _file,
  'package': installed().identity,
  'abi': 'arm64-v8a',
  'build': 2222,
  'minimumSdk': 24,
  'signerSha256': _signer,
  'bytes': 1234,
  'sha256': _digest,
};

List<int> receipt(List<Map<String, Object?>> entries) =>
    utf8.encode(jsonEncode({'schema': 1, 'tag': _tag, 'assets': entries}));

Map<String, Object?> asset(String tag, String file, String digest, int bytes) =>
    {
      'name': file,
      'browser_download_url': '$_project/$tag/$file',
      'digest': 'sha256:$digest',
      'state': 'uploaded',
      'size': bytes,
    };

Map<String, Object?> release(String tag, List<Object?> assets) => {
  'tag_name': tag,
  'draft': false,
  'prerelease': false,
  'published_at': '2026-12-18T20:00:00Z',
  'assets': assets,
};

List<int> api(List<Object?> releases) => utf8.encode(jsonEncode(releases));

List<Map<String, Object?>> assets(List<int> body) => [
  asset(_tag, _file, _digest, 1234),
  asset(
    _tag,
    androidUpdateReceiptName,
    sha256.convert(body).toString(),
    body.length,
  ),
];

void main() {
  test(
    'ARMv7 uses its own receipt without changing legacy ARM64/x64 feeds',
    () {
      final arm = installed(abi: 'armeabi-v7a');
      const armFile = 'ocf-preview_0.1.0-alpha.222_android_armv7.apk';
      final armBody = receipt([
        {...receiptEntry(), 'abi': 'armeabi-v7a', 'file': armFile},
      ]);
      final armAssets = [
        asset(_tag, armFile, _digest, 1234),
        asset(
          _tag,
          androidArmv7UpdateReceiptName,
          sha256.convert(armBody).toString(),
          armBody.length,
        ),
      ];
      final legacyBody = receipt([receiptEntry()]);
      final both = api([
        release(_tag, [...assets(legacyBody), ...armAssets]),
      ]);
      final armOffer = parseAndroidUpdateReleases(both, arm).single;
      expect(
        verifyAndroidUpdateReceipt(armOffer, armBody, arm)?.architecture,
        'armeabi-v7a',
      );
      expect(verifyAndroidUpdateReceipt(armOffer, legacyBody, arm), isNull);
      final legacy = parseAndroidUpdateReleases(both, installed()).single;
      expect(
        verifyAndroidUpdateReceipt(
          legacy,
          legacyBody,
          installed(),
        )?.architecture,
        'arm64-v8a',
      );
      expect(
        parseAndroidUpdateReleases(
          api([release(_tag, assets(legacyBody))]),
          arm,
        ),
        isEmpty,
      );
      expect(
        parseAndroidUpdateReleases(
          api([release(_tag, armAssets)]),
          installed(),
        ),
        isEmpty,
      );
      final mixedBody = receipt([
        receiptEntry(),
        {...receiptEntry(), 'abi': 'armeabi-v7a', 'file': armFile},
      ]);
      final mixed = api([
        release(_tag, [
          asset(_tag, armFile, _digest, 1234),
          asset(
            _tag,
            androidArmv7UpdateReceiptName,
            sha256.convert(mixedBody).toString(),
            mixedBody.length,
          ),
        ]),
      ]);
      expect(
        verifyAndroidUpdateReceipt(
          parseAndroidUpdateReleases(mixed, arm).single,
          mixedBody,
          arm,
        ),
        isNull,
      );
    },
  );

  test('desktop-only .223 cannot mask or replace matching Android .222', () {
    final body = receipt([receiptEntry()]);
    final result = parseAndroidUpdateReleases(
      api([
        release('v0.1.0-alpha.223', [
          asset('v0.1.0-alpha.223', 'ocf-linux.deb', _digest, 1234),
          asset('v0.1.0-alpha.223', 'ocf-win.exe', _digest, 1234),
        ]),
        release(_tag, assets(body)),
      ]),
      installed(),
    ).single;
    expect(result.tag, _tag);
    expect(verifyAndroidUpdateReceipt(result, body, installed())?.build, 2222);
  });

  test('store, Labs, opt-out and other ABI have no inventory candidates', () {
    final body = receipt([receiptEntry()]);
    final inventory = api([release(_tag, assets(body))]);
    for (final channel in [
      installed(direct: false),
      installed(identity: 'org.ocfproject.ocf'),
      installed(identity: 'org.ocfproject.ocf.labs'),
      installed(preview: false),
      installed(abi: 'x86_64'),
    ]) {
      expect(parseAndroidUpdateReleases(inventory, channel), isEmpty);
    }
  });

  test('invalid/stale metadata and incompatible minimum SDK never qualify', () {
    for (final edit in <Map<String, Object?>>[
      {'file': 'unrelated.apk'},
      {'abi': 'x86_64'},
      {'package': 'org.ocfproject.ocf'},
      {'signerSha256': 'c' * 64},
      {'sha256': 'c' * 64},
      {'bytes': 1000},
      {'bytes': 1234.0},
      {'build': 2221},
      {'build': 2222.0},
      {'minimumSdk': 36},
      {'minimumSdk': 0},
    ]) {
      final body = receipt([
        {...receiptEntry(), ...edit},
      ]);
      final candidate = parseAndroidUpdateReleases(
        api([release(_tag, assets(body))]),
        installed(),
      ).single;
      expect(
        verifyAndroidUpdateReceipt(candidate, body, installed()),
        isNull,
        reason: '$edit',
      );
    }
  });

  test('a changed receipt or duplicate ABI cannot qualify', () {
    final body = receipt([receiptEntry()]);
    final duplicate = receipt([receiptEntry(), receiptEntry()]);
    for (final candidateBody in [body, duplicate]) {
      final candidate = parseAndroidUpdateReleases(
        api([release(_tag, assets(candidateBody))]),
        installed(),
      ).single;
      final supplied = identical(candidateBody, body)
          ? receipt([
              {...receiptEntry(), 'build': 2223},
            ])
          : duplicate;
      expect(
        verifyAndroidUpdateReceipt(candidate, supplied, installed()),
        isNull,
      );
    }
  });

  test(
    'drafts, duplicate releases/assets, redirects, missing digests are ignored',
    () {
      final body = receipt([receiptEntry()]);
      final advertised = assets(body);
      final usable = release(_tag, advertised);
      for (final inventory in <List<Object?>>[
        [
          {...usable, 'draft': true},
        ],
        [usable, usable],
        [
          release(_tag, [...advertised, advertised[0]]),
        ],
        [
          release(_tag, [
            {
              ...advertised[0],
              'browser_download_url': 'https://example.org/f.apk',
            },
            advertised[1],
          ]),
        ],
        [
          release(_tag, [
            {...advertised[0], 'digest': null},
            advertised[1],
          ]),
        ],
        [
          release(_tag, [advertised[0]]),
        ],
        List.filled(21, usable),
      ]) {
        expect(
          parseAndroidUpdateReleases(api(inventory), installed()),
          isEmpty,
        );
      }
      expect(parseAndroidUpdateReleases([255], installed()), isEmpty);
      expect(
        parseAndroidUpdateReleases(
          List.filled(androidInventoryMaxBytes + 1, 0),
          installed(),
        ),
        isEmpty,
      );
    },
  );
}
