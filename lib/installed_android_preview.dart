// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

import 'android_update_inventory.dart';
import 'direct_release_selection.dart';

typedef InstalledAndroidPreview = ({
  InstalledDirectChannel channel,
  String version,
  int minimumSdk,
});

final _version = RegExp(r'^\d{1,8}\.\d{1,8}\.\d{1,8}-alpha\.\d{1,8}$');

InstalledAndroidPreview? parseInstalledAndroidPreview(
  Map<Object?, Object?>? data,
) {
  if (data == null) return null;
  final identity = data['identity'];
  final signer = data['signerSha256'];
  final version = data['version'];
  final abi = data['abi'];
  final build = data['build'];
  final minimumSdk = data['minimumSdk'];
  final systemSdk = data['systemSdk'];
  if (identity is! String ||
      signer !=
          '768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c' ||
      signer is! String ||
      version is! String ||
      !_version.hasMatch(version) ||
      abi is! String ||
      build is! int ||
      build <= 0 ||
      build > 2100000000 ||
      minimumSdk is! int ||
      minimumSdk <= 0 ||
      systemSdk is! int ||
      systemSdk < minimumSdk) {
    return null;
  }
  final InstalledDirectChannel channel = (
    directDistribution: true,
    includePrereleases: true,
    platform: 'android',
    identity: identity,
    signerSha256: signer,
    architecture: abi,
    build: build,
    system: systemSdk,
  );
  return supportsAndroidPreviewUpdates(channel)
      ? (channel: channel, version: version, minimumSdk: minimumSdk)
      : null;
}

/// Returns null outside the signed Preview package. Never queries the network.
Future<InstalledAndroidPreview?> readInstalledAndroidPreview() async {
  if (!Platform.isAndroid) return null;
  const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  try {
    return parseInstalledAndroidPreview(
      await channel.invokeMapMethod<Object?, Object?>('installedDirectPreview'),
    );
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
