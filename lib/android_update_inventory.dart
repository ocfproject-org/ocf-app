// SPDX-License-Identifier: Apache-2.0

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'direct_release_selection.dart';

const _identity = 'org.ocfproject.ocf.preview';
const _root = 'https://github.com/ocfproject-org/ocf-app/releases';
const androidUpdateReceiptName = 'OCF-ANDROID-PREVIEW-UPDATE.json';
const androidReleaseInventoryUrl =
    'https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=20';
const androidInventoryMaxBytes = 512 * 1024;
const androidReceiptMaxBytes = 16 * 1024;
const _apkMaxBytes = 512 * 1024 * 1024;
const androidArmv7UpdateReceiptName = 'OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json';
const _architectures = {
  'armeabi-v7a': 'armv7',
  'arm64-v8a': 'arm64',
  'x86_64': 'x64',
};
String _receiptName(String abi) => abi == 'armeabi-v7a'
    ? androidArmv7UpdateReceiptName
    : androidUpdateReceiptName;
final _tag = RegExp(r'^v\d{1,8}\.\d{1,8}\.\d{1,8}-alpha\.\d{1,8}$');
final _hash = RegExp(r'^[a-f0-9]{64}$');

typedef AndroidUpdateAsset = ({Uri uri, int bytes, String sha256});
typedef AndroidUpdateRelease = ({
  String tag,
  AndroidUpdateAsset apk,
  AndroidUpdateAsset receipt,
});

bool supportsAndroidPreviewUpdates(InstalledDirectChannel installed) =>
    installed.directDistribution &&
    installed.includePrereleases &&
    installed.platform == 'android' &&
    installed.identity == _identity &&
    _architectures.containsKey(installed.architecture) &&
    _hash.hasMatch(installed.signerSha256);

Object? _decode(List<int> bytes) {
  try {
    return jsonDecode(utf8.decode(bytes));
  } on FormatException {
    return null;
  }
}

String _name(String tag, String abi) =>
    'ocf-preview_${tag.substring(1)}_android_${_architectures[abi]}.apk';

Uri _url(String tag, String file) => Uri.parse('$_root/download/$tag/$file');

/// Exact immutable APK locator for an already verified eligible offer.
Uri? androidPreviewReleaseApkUri(
  DirectReleaseAsset selected,
  InstalledDirectChannel installed,
) {
  if (!supportsAndroidPreviewUpdates(installed) ||
      !_tag.hasMatch(selected.tag) ||
      selected.file != _name(selected.tag, installed.architecture) ||
      selected.bytes > _apkMaxBytes ||
      selected.build > 2100000000 ||
      selected.minimumSystem > 1000 ||
      newerDirectRelease(installed, [selected]) == null) {
    return null;
  }
  return _url(selected.tag, selected.file);
}

AndroidUpdateAsset? _asset(
  List<Object?> entries,
  String tag,
  String file,
  int maxBytes,
) {
  final url = _url(tag, file);
  final matches = entries.whereType<Map<String, dynamic>>().where(
    (entry) => entry['name'] == file,
  );
  if (matches.length != 1) return null;
  final entry = matches.single;
  final digest = entry['digest'];
  final bytes = entry['size'];
  if (entry['browser_download_url'] != url.toString() ||
      entry['state'] != 'uploaded' ||
      digest is! String ||
      !digest.startsWith('sha256:') ||
      !_hash.hasMatch(digest.substring(7)) ||
      bytes is! int ||
      bytes <= 0 ||
      bytes > maxBytes) {
    return null;
  }
  return (uri: url, bytes: bytes, sha256: digest.substring(7));
}

/// Parse a bounded public response. No APK/receipt pair means no candidate.
List<AndroidUpdateRelease> parseAndroidUpdateReleases(
  List<int> response,
  InstalledDirectChannel installed,
) {
  if (!supportsAndroidPreviewUpdates(installed) ||
      response.length > androidInventoryMaxBytes) {
    return const [];
  }
  final list = _decode(response);
  if (list is! List<Object?> || list.length > 20) return const [];
  final matches = <AndroidUpdateRelease>[];
  final seen = <String>{};
  final duplicates = <String>{};
  for (final release in list.whereType<Map<String, dynamic>>()) {
    final tag = release['tag_name'];
    if (tag is! String || !_tag.hasMatch(tag)) continue;
    if (!seen.add(tag)) duplicates.add(tag);
    final assets = release['assets'];
    final published = release['published_at'];
    if (release['draft'] != false ||
        release['prerelease'] is! bool ||
        published is! String ||
        DateTime.tryParse(published) == null ||
        assets is! List<Object?> ||
        assets.length > 64) {
      continue;
    }
    final apk = _asset(
      assets,
      tag,
      _name(tag, installed.architecture),
      _apkMaxBytes,
    );
    final receipt = _asset(
      assets,
      tag,
      _receiptName(installed.architecture),
      androidReceiptMaxBytes,
    );
    if (apk != null && receipt != null) {
      matches.add((tag: tag, apk: apk, receipt: receipt));
    }
  }
  return List.unmodifiable(
    matches.where((release) => !duplicates.contains(release.tag)),
  );
}

/// An inventory receipt is not an APK signature. Combine validated candidates
/// with [newerDirectRelease], and independently verify any downloaded APK
/// before a future installer handoff.
DirectReleaseAsset? verifyAndroidUpdateReceipt(
  AndroidUpdateRelease release,
  List<int> response,
  InstalledDirectChannel installed,
) {
  if (!supportsAndroidPreviewUpdates(installed) ||
      !_tag.hasMatch(release.tag) ||
      response.length > androidReceiptMaxBytes ||
      response.length != release.receipt.bytes ||
      sha256.convert(response).toString() != release.receipt.sha256 ||
      release.receipt.uri !=
          _url(release.tag, _receiptName(installed.architecture))) {
    return null;
  }
  final root = _decode(response);
  if (root is! Map<String, dynamic> ||
      root['schema'] is! int ||
      root['schema'] != 1 ||
      root['tag'] != release.tag) {
    return null;
  }
  final entries = root['assets'];
  if (entries is! List<Object?> ||
      entries.isEmpty ||
      entries.length > (installed.architecture == 'armeabi-v7a' ? 1 : 2)) {
    return null;
  }
  final byAbi = <String, Map<String, dynamic>>{};
  for (final entry in entries) {
    if (entry is! Map<String, dynamic>) return null;
    final abi = entry['abi'];
    if (abi is! String ||
        !_architectures.containsKey(abi) ||
        (abi == 'armeabi-v7a') != (installed.architecture == 'armeabi-v7a') ||
        byAbi.containsKey(abi)) {
      return null;
    }
    byAbi[abi] = entry;
  }
  final entry = byAbi[installed.architecture];
  if (entry == null) return null;
  final file = _name(release.tag, installed.architecture);
  final build = entry['build'];
  final minimum = entry['minimumSdk'];
  if (release.apk.uri != _url(release.tag, file) ||
      release.apk.bytes > _apkMaxBytes ||
      entry['file'] != file ||
      entry['package'] != _identity ||
      entry['signerSha256'] != installed.signerSha256 ||
      entry['bytes'] is! int ||
      entry['bytes'] != release.apk.bytes ||
      entry['sha256'] != release.apk.sha256 ||
      build is! int ||
      build > 2100000000 ||
      minimum is! int ||
      minimum > 1000) {
    return null;
  }
  return newerDirectRelease(installed, [
    (
      tag: release.tag,
      file: file,
      platform: 'android',
      architecture: installed.architecture,
      identity: _identity,
      signerSha256: installed.signerSha256,
      sha256: release.apk.sha256,
      bytes: release.apk.bytes,
      build: build,
      minimumSystem: minimum,
      // Alpha is opt-in even when posted as a regular GitHub Release.
      prerelease: true,
    ),
  ]);
}
