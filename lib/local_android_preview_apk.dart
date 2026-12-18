// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

import 'direct_release_selection.dart';
import 'preview_apk_preparation.dart';

/// Both endpoints are app-private, verify the running signed Preview again,
/// and neither downloads, returns a file URI, nor starts a system activity.
PreviewApkPreparation localAndroidPreviewApkPreparation(
  InstalledDirectChannel installed,
) {
  const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  return PreviewApkPreparation(
    installed: installed,
    stagingRoot: () async {
      if (!Platform.isAndroid) return null;
      try {
        final path = await channel.invokeMethod<String>(
          'previewApkStagingRoot',
        );
        return path == null ? null : Directory(path);
      } on PlatformException {
        return null;
      } on MissingPluginException {
        return null;
      }
    },
    verifyArchive: (stage, asset) async {
      try {
        return await channel.invokeMethod<bool>('verifyPreviewApkArchive', {
              'stage': stage,
              'receipt': {
                'tag': asset.tag,
                'filename': asset.file,
                'identity': asset.identity,
                'abi': asset.architecture,
                'build': asset.build,
                'minimumSdk': asset.minimumSystem,
                'signerSha256': asset.signerSha256,
                'sha256': asset.sha256,
                'bytes': asset.bytes,
              },
            }) ??
            false;
      } on PlatformException {
        return false;
      } on MissingPluginException {
        return false;
      }
    },
  );
}
