// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'android_update_inventory.dart';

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

typedef _Prepare = Future<PreparedPreviewApk> Function(
  InstalledDirectChannel installed,
  DirectReleaseAsset asset, {
  Future<void>? cancel,
  void Function(int received, int total)? onProgress,
});

/// This endpoint is reserved for an explicit user action in an opted-in build.
final class LocalPreviewInstaller {
  const LocalPreviewInstaller(this.installed)
    : _sourceStatus = _nativeSourceStatus,
      _prepare = _nativePrepare,
      _handoff = _nativeHandoff,
      _cancel = _cancelHandoff;

  @visibleForTesting
  const LocalPreviewInstaller.withOperations(
    this.installed, {
    required Future<String?> Function() sourceStatus,
    required _Prepare prepare,
    required Future<String?> Function(String stage, DirectReleaseAsset asset)
    handoff,
    required Future<void> Function(String stage) cancelHandoff,
  }) : _sourceStatus = sourceStatus,
       _prepare = prepare,
       _handoff = handoff,
       _cancel = cancelHandoff;

  final InstalledDirectChannel installed;
  final Future<String?> Function() _sourceStatus;
  final _Prepare _prepare;
  final Future<String?> Function(String stage, DirectReleaseAsset asset)
  _handoff;
  final Future<void> Function(String stage) _cancel;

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
    if (androidPreviewReleaseApkUri(asset, installed) == null) {
      return PreviewInstallOutcome.unavailable;
    }
    PreparedPreviewApk? prepared;
    var retainedForAndroid = false;
    var cancelled = false;
    String? handingOff;
    cancel?.then((_) {
      cancelled = true;
      final stage = handingOff;
      if (stage != null) unawaited(_cancel(stage));
    });
    try {
      final initial = await _sourceStatus();
      if (cancelled) return PreviewInstallOutcome.cancelled;
      if (initial == 'sourceNotAllowed')
        return PreviewInstallOutcome.sourceNotAllowed;
      if (initial != 'ready') return PreviewInstallOutcome.unavailable;
      prepared = await _prepare(
        installed,
        asset,
        cancel: cancel,
        onProgress: onProgress,
      );
      if (cancelled) return PreviewInstallOutcome.cancelled;
      handingOff = prepared.stage;
      final status = await _handoff(prepared.stage, asset);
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

  static Future<String?> _nativeSourceStatus() async {
    if (!Platform.isAndroid) return 'unavailable';
    return _channel.invokeMethod<String>('previewSystemInstallerStatus');
  }

  static Future<PreparedPreviewApk> _nativePrepare(
    InstalledDirectChannel installed,
    DirectReleaseAsset asset, {
    Future<void>? cancel,
    void Function(int received, int total)? onProgress,
  }) =>
      localAndroidPreviewApkPreparation(installed)
          .prepare(asset, cancel: cancel, onProgress: onProgress);

  static Future<String?> _nativeHandoff(
    String stage,
    DirectReleaseAsset asset,
  ) => _channel.invokeMethod<String>('handoffVerifiedPreviewApk', {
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
  });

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
