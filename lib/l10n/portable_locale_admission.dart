// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:ffi' show Abi;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'language_store.dart';

const _receiptPath = 'assets/locale-release/portable-receipt.json';
const _maxReceipt = 16 << 10;
const _maxFile = 4 << 20;
const _maxTotal = 32 << 20;
final _sha = RegExp(r'^[a-f0-9]{64}$');
final _commit = RegExp(r'^[a-f0-9]{40}$');

const _baseline = <String>{
  'CHANGELOG.md',
  'assets/legal/android-privacy.md',
  'assets/help/listening-help.json',
  'assets/catalog/catalog.json',
  'assets/catalog/documentation-index.json',
  'assets/catalog/function-guides.json',
  'assets/personal/en-US.json',
  'assets/practice/affirmations.json',
  'assets/practice/morning-cues.json',
};
const _tags = ['es', 'pt-BR'];

Set<String> _requiredAssets() => {
  ..._baseline,
  for (final tag in _tags) ...[
    'assets/personal/provisional/$tag.json',
    'assets/practice/affirmations-$tag.json',
    'assets/practice/morning-cues-$tag.json',
    'assets/catalog/preparation-locales-draft/$tag.json',
    for (final prefix in [
      '',
      'browse-cues-',
      'cue-prose-',
      'guide-supplement-',
    ])
      'assets/catalog/function-locales-draft/$prefix$tag.json',
    'assets/help/listening-help-$tag.json',
    'assets/help/release-notes-$tag.json',
    'assets/legal/android-privacy-$tag.md',
  ],
};

typedef PortableLocaleTarget = ({
  String platform,
  String architecture,
  String channel,
});
typedef PortableLocaleAsset = Future<Uint8List> Function(String key);

String? _channel(String platform, String architecture) =>
    switch ((platform, architecture)) {
      ('linux', 'x64') => 'linux-direct',
      ('windows', 'x64') => 'windows-direct',
      ('macos', 'arm64' || 'x64') => 'macos-direct',
      ('ios', 'arm64') => 'ios-personal-signing',
      _ => null,
    };

final class PortableLocaleAdmission {
  const PortableLocaleAdmission._(this.target, this.version);
  final PortableLocaleTarget target;
  final String version;
  List<OcfLanguage> get choices => const [
    ...OcfLanguage.approvedChoices,
    OcfLanguage.spanish,
    OcfLanguage.brazilianPortuguese,
  ];
}

/// The normal launcher does not invoke this staged-only hook. A portable
/// candidate launcher calls it once before admission and combines it with the
/// same canonical draft loader as Android. No persistent preference is changed.
Future<PortableLocaleAdmission?> readPortableLocaleAdmission({
  AssetBundle? bundle,
  Future<bool> Function()? verifyIosDevice,
}) async {
  if (!kReleaseMode ||
      kIsWeb ||
      const bool.fromEnvironment('OCF_STORE_BUILD')) {
    return null;
  }
  const receiptSha = String.fromEnvironment(
    'OCF_PORTABLE_LOCALE_RECEIPT_SHA256',
  );
  const appCommit = String.fromEnvironment('OCF_PORTABLE_LOCALE_APP_COMMIT');
  const version = String.fromEnvironment('OCF_PORTABLE_LOCALE_VERSION');
  if (!_sha.hasMatch(receiptSha)) return null;
  final platform = defaultTargetPlatform.name;
  final architecture = switch ((defaultTargetPlatform, Abi.current())) {
    (TargetPlatform.linux, Abi.linuxX64) ||
    (TargetPlatform.windows, Abi.windowsX64) ||
    (TargetPlatform.macOS, Abi.macosX64) => 'x64',
    (TargetPlatform.macOS, Abi.macosArm64) ||
    (TargetPlatform.iOS, Abi.iosArm64) => 'arm64',
    _ => '',
  };
  final channel = _channel(platform.toLowerCase(), architecture);
  if (channel == null) return null;
  // An arm64 simulator can share the iOS FFI architecture. A staged native
  // device probe must independently assert iPhoneOS; absence fails closed.
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      if (verifyIosDevice == null || !await verifyIosDevice()) return null;
    } catch (_) {
      return null;
    }
  }
  return verifyPortableLocaleAdmission(
    expected: (
      platform: platform.toLowerCase(),
      architecture: architecture,
      channel: channel,
    ),
    receiptSha: receiptSha,
    appCommit: appCommit,
    version: version,
    load: (key) async {
      final data = await (bundle ?? rootBundle).load(key);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    },
  );
}

/// Effect-free admission except for reads from the application's asset bundle.
/// The pinned receipt originates in the separately frozen packaging plan.
Future<PortableLocaleAdmission?> verifyPortableLocaleAdmission({
  required PortableLocaleTarget expected,
  required String receiptSha,
  required String appCommit,
  required String version,
  required PortableLocaleAsset load,
}) async {
  if (!_sha.hasMatch(receiptSha) ||
      !_commit.hasMatch(appCommit) ||
      !RegExp(r'^0\.1\.0-alpha\.[1-9][0-9]{0,8}$').hasMatch(version) ||
      _channel(expected.platform, expected.architecture) != expected.channel) {
    return null;
  }
  try {
    final receipt = await load(_receiptPath);
    if (receipt.isEmpty ||
        receipt.length > _maxReceipt ||
        sha256.convert(receipt).toString() != receiptSha) {
      return null;
    }
    final doc = jsonDecode(utf8.decode(receipt)) as Map<String, dynamic>;
    final target = doc['target'] as Map<String, dynamic>;
    final revisions = doc['revisions'] as Map<String, dynamic>;
    final assets = doc['assets'] as Map<String, dynamic>;
    if (doc['schema'] != 1 ||
        doc['status'] != 'provisional' ||
        doc['channel'] != 'portable-locale-direct' ||
        doc['version'] != version ||
        !listEquals(doc['locales'] as List<dynamic>, _tags) ||
        target.length != 3 ||
        target['platform'] != expected.platform ||
        target['architecture'] != expected.architecture ||
        target['channel'] != expected.channel ||
        revisions['app'] != appCommit ||
        !setEquals(revisions.keys.toSet(), {
          'app',
          'core',
          'audio',
          'website',
        }) ||
        revisions.values.any(
          (value) => value is! String || !_commit.hasMatch(value),
        ) ||
        !_sha.hasMatch(doc['plan_sha256'] as String) ||
        !_sha.hasMatch(doc['registry_sha256'] as String) ||
        !_sha.hasMatch(doc['inventory_sha256'] as String) ||
        !setEquals(assets.keys.toSet(), _requiredAssets())) {
      return null;
    }
    var total = 0;
    for (final entry in assets.entries) {
      final digest = entry.value;
      if (digest is! String || !_sha.hasMatch(digest)) return null;
      final bytes = await load(entry.key);
      total += bytes.length;
      if (bytes.isEmpty ||
          bytes.length > _maxFile ||
          total > _maxTotal ||
          sha256.convert(bytes).toString() != digest) {
        return null;
      }
    }
    return PortableLocaleAdmission._(expected, version);
  } catch (_) {
    // Missing, malformed or wrong asset bytes keep existing English settings.
    return null;
  }
}
