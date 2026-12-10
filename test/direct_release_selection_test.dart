// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/direct_release_selection.dart';

final sameKey = 'a' * 64;
InstalledDirectChannel installed({bool direct = true, bool preview = false}) =>
    (
      directDistribution: direct,
      includePrereleases: preview,
      platform: 'android',
      architecture: 'arm64',
      identity: 'org.ocfproject.ocf',
      signerSha256: sameKey,
      build: 95,
      system: 35,
    );
DirectReleaseAsset apk(
  int build, {
  bool pre = false,
  String arch = 'arm64',
  String? signer,
  int minimum = 24,
  String? filename,
}) => (
  tag: pre ? 'v0.2.0-alpha.$build' : 'v0.1.$build',
  file: filename ?? 'ocf-android-arm64-$build.apk',
  platform: 'android',
  architecture: arch,
  identity: 'org.ocfproject.ocf',
  signerSha256: signer ?? sameKey,
  sha256: 'b' * 64,
  bytes: 5000,
  build: build,
  minimumSystem: minimum,
  prerelease: pre,
);
void main() {
  test('store build never offers a replacement APK', () {
    expect(newerDirectRelease(installed(direct: false), [apk(100)]), isNull);
  });
  test('only the matching signer, architecture, and OS are offered', () {
    final expected = apk(99);
    expect(
      newerDirectRelease(installed(), [
        apk(120, signer: 'c' * 64),
        apk(110, arch: 'x64'),
        apk(102, minimum: 36),
        apk(101, filename: 'build.aab'),
        apk(100, filename: '../ocf.apk'),
        apk(95),
        expected,
      ]),
      expected,
    );
  });
  test('stable excludes prereleases and preview may opt in', () {
    final stable = apk(99), preview = apk(100, pre: true);
    expect(newerDirectRelease(installed(), [stable, preview]), stable);
    expect(
      newerDirectRelease(installed(preview: true), [stable, preview]),
      preview,
    );
  });
  test(
    'ambiguous builds are ignored and links use only the official repository',
    () {
      final safe = apk(99);
      expect(
        newerDirectRelease(installed(), [
          safe,
          apk(100),
          apk(100, filename: 'different.apk'),
        ]),
        safe,
      );
      expect(
        directReleasePage(safe).toString(),
        'https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.99',
      );
    },
  );
}
