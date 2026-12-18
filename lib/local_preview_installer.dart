// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'direct_release_selection.dart';
import 'local_android_preview_apk.dart';
import 'preview_apk_preparation.dart';

enum PreviewInstallOutcome {
  handedOff,
  unavailable,
  sourceNotAllowed,
  invalidPackage,
  cancelled,
}

/// No caller is wired until the distribution manifests and Android confirmation
/// are verified. Calling this endpoint is reserved for an explicit user action.
final class LocalPreviewInstaller {
  const LocalPreviewInstaller(this.installed);
  final InstalledDirectChannel installed;

  static const _channel = MethodChannel('org.ocfproject.ocf.preview/files');

  static Future<bool> available() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'previewSystemInstallerAvailable',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<PreviewInstallOutcome> prepareAndHandoff(
    DirectReleaseAsset asset, {
    Future<void>? cancel,
    void Function(int received, int total)? onProgress,
  }) async {
    if (!Platform.isAndroid) return PreviewInstallOutcome.unavailable;
    PreparedPreviewApk? prepared;
    var retainedForAndroid = false;
    var cancelled = false;
    String? handingOff;
    cancel?.then((_) {
      cancelled = true;
      final stage = handingOff;
      if (stage != null) unawaited(_cancelHandoff(stage));
    });
    try {
      final initial = await _channel.invokeMethod<String>(
        'previewSystemInstallerStatus',
      );
      if (cancelled) return PreviewInstallOutcome.cancelled;
      if (initial == 'sourceNotAllowed')
        return PreviewInstallOutcome.sourceNotAllowed;
      if (initial != 'ready') return PreviewInstallOutcome.unavailable;
      prepared = await localAndroidPreviewApkPreparation(installed)
          .prepare(asset, cancel: cancel, onProgress: onProgress);
      if (cancelled) return PreviewInstallOutcome.cancelled;
      handingOff = prepared.stage;
      final status = await _channel.invokeMethod<String>(
        'handoffVerifiedPreviewApk',
        {
          'stage': prepared.stage,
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
        },
      );
      retainedForAndroid = status == 'handedOff';
      return switch (status) {
        'handedOff' => PreviewInstallOutcome.handedOff,
        'sourceNotAllowed' => PreviewInstallOutcome.sourceNotAllowed,
        'invalidPackage' => PreviewInstallOutcome.invalidPackage,
        'cancelled' => PreviewInstallOutcome.cancelled,
        _ => PreviewInstallOutcome.unavailable,
      };
    } on PreviewApkException catch (error) {
      return switch (error.failure) {
        PreviewApkFailure.cancelled => PreviewInstallOutcome.cancelled,
        PreviewApkFailure.integrity || PreviewApkFailure.rejectedPackage =>
          PreviewInstallOutcome.invalidPackage,
        _ => PreviewInstallOutcome.unavailable,
      };
    } on PlatformException {
      return PreviewInstallOutcome.unavailable;
    } on MissingPluginException {
      return PreviewInstallOutcome.unavailable;
    } finally {
      handingOff = null;
      if (!retainedForAndroid && prepared != null) {
        try {
          await prepared.discard();
        } on IOException {
          // App-private cleanup will retry when the stage expires.
        }
      }
    }
  }

  static Future<void> _cancelHandoff(String stage) async {
    try {
      await _channel.invokeMethod<void>(
        'cancelPreviewSystemInstallerHandoff',
        stage,
      );
    } on PlatformException {
      // Native foreground and identity checks still apply.
    } on MissingPluginException {
      // No installer plugin is active.
    }
  }
}
