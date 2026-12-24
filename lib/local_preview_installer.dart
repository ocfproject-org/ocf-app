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
  savedForManualInstall,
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
  LocalPreviewInstaller(this.installed)
    : _sourceStatus = _nativeSourceStatus,
      _prepare = _nativePrepare,
      _handoff = _nativeHandoff,
      _save = _nativeSave,
      _cancel = _cancelHandoff;

  @visibleForTesting
  LocalPreviewInstaller.withOperations(
    this.installed, {
    required Future<String?> Function() sourceStatus,
    required _Prepare prepare,
    required Future<String?> Function(String stage, DirectReleaseAsset asset)
    handoff,
    Future<String?> Function(String stage, DirectReleaseAsset asset)? save,
    required Future<void> Function(String stage) cancelHandoff,
  }) : _sourceStatus = sourceStatus,
       _prepare = prepare,
       _handoff = handoff,
       _save = save,
       _cancel = cancelHandoff;

  final InstalledDirectChannel installed;
  final Future<String?> Function() _sourceStatus;
  final _Prepare _prepare;
  final Future<String?> Function(String stage, DirectReleaseAsset asset)
  _handoff;
  final Future<String?> Function(String stage, DirectReleaseAsset asset)? _save;
  final Future<void> Function(String stage) _cancel;

  // Only the live installer remembers a read-only stage already handed to
  // Android. It never owns cleanup of a stage the system may still be reading.
  ({DirectReleaseAsset asset, String stage})? _retained;
  bool _busy = false;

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

  static Future<bool> manualSaveAvailable() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('previewManualSaveAvailable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openDownloads() async {
    if (!Platform.isAndroid || _busy) return false;
    try {
      return await _channel.invokeMethod<bool>('openPreviewDownloads') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// A separate explicit action; prepare the exact verified bytes and export
  /// them without invoking any Android installation intent or changing permission.
  Future<PreviewInstallOutcome> prepareAndSave(
    DirectReleaseAsset asset, {
    Future<void>? cancel,
    void Function(int received, int total)? onProgress,
  }) async {
    final save = _save;
    if (save == null || _busy || androidPreviewReleaseApkUri(asset, installed) == null) {
      return PreviewInstallOutcome.unavailable;
    }
    _busy = true;
    PreparedPreviewApk? prepared;
    String? saving;
    var cancelled = false;
    cancel?.then((_) {
      cancelled = true;
      final stage = saving;
      if (stage != null) unawaited(_cancel(stage));
    });
    try {
      final status = await _sourceStatus();
      if (cancelled) return PreviewInstallOutcome.cancelled;
      if (status != 'ready' && status != 'sourceNotAllowed') return PreviewInstallOutcome.unavailable;
      prepared = await _prepare(installed, asset, cancel: cancel, onProgress: onProgress);
      if (cancelled) return PreviewInstallOutcome.cancelled;
      final stage = prepared.stage;
      saving = stage;
      return switch (await save(stage, asset)) {
        'saved' => PreviewInstallOutcome.savedForManualInstall,
        'invalidPackage' => PreviewInstallOutcome.invalidPackage,
        'cancelled' => PreviewInstallOutcome.cancelled,
        _ => PreviewInstallOutcome.unavailable,
      };
    } on PreviewApkException catch (error) {
      return switch (error.failure) {
        PreviewApkFailure.cancelled => PreviewInstallOutcome.cancelled,
        PreviewApkFailure.integrity || PreviewApkFailure.rejectedPackage => PreviewInstallOutcome.invalidPackage,
        _ => PreviewInstallOutcome.unavailable,
      };
    } on PlatformException {
      return PreviewInstallOutcome.unavailable;
    } on MissingPluginException {
      return PreviewInstallOutcome.unavailable;
    } finally {
      saving = null;
      try {
        await prepared?.discard();
      } on IOException {
        // App-private cleanup will retry when the stage expires.
      } finally {
        _busy = false;
      }
    }
  }

  /// User-triggered only. Android owns the settings screen and permission.
  Future<bool> openSourceSettings() async {
    if (!Platform.isAndroid || _busy) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'openPreviewInstallSourceSettings',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Readiness is only a status check; it never starts an installation.
  Future<bool> isSourceReady() async {
    try {
      return await _sourceStatus() == 'ready';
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
    if (_busy || androidPreviewReleaseApkUri(asset, installed) == null) {
      return PreviewInstallOutcome.unavailable;
    }
    _busy = true;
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
      final cached = _retained;
      final reused = cached != null && cached.asset == asset;
      final String stage;
      if (reused) {
        stage = cached.stage;
      } else {
        prepared = await _prepare(
          installed,
          asset,
          cancel: cancel,
          onProgress: onProgress,
        );
        if (cancelled) return PreviewInstallOutcome.cancelled;
        stage = prepared.stage;
      }
      handingOff = stage;
      // Even a reused path must pass the native verifier for this exact
      // receipt before the OS may open a fresh confirmation.
      final status = await _handoff(stage, asset);
      retainedForAndroid = status == 'handedOff';
      if (retainedForAndroid) {
        _retained = (asset: asset, stage: stage);
      } else if (reused && status == 'invalidPackage') {
        // Drop only our reference. Never delete a URI previously granted
        // to the installer. Another explicit retry may prepare a fresh APK.
        _retained = null;
      }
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
      try {
        if (!retainedForAndroid && prepared != null) {
          await prepared.discard();
        }
      } on IOException {
        // App-private cleanup will retry when the stage expires.
      } finally {
        _busy = false;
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
  ) => _nativeTransfer('handoffVerifiedPreviewApk', stage, asset);

  static Future<String?> _nativeSave(String stage, DirectReleaseAsset asset) =>
      _nativeTransfer('saveVerifiedPreviewApk', stage, asset);

  static Future<String?> _nativeTransfer(String method, String stage, DirectReleaseAsset asset) =>
      _channel.invokeMethod<String>(method, {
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
