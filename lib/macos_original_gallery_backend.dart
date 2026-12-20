// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'macos_original_pack_store.dart';

const _files = MethodChannel('org.ocfproject.ocf.preview/files');
const macOSOriginalCacheDirectory = '.eyes-open-macos';

/// The app owns this backend across inline/fullscreen viewer recreation.
/// Only the existing explicit Start control may accept original motion.
class MacOSOriginalGalleryBackend {
  MacOSOriginalGalleryBackend(this.store);
  final MacOSOriginalPackStore store;

  VerifiedMacOSOriginalPack? _pack;
  Future<void>? _reopen;
  Future<void>? _acquire;
  bool _error = false;
  bool _corrupted = false;
  int _progress = 0;

  static Future<MacOSOriginalGalleryBackend> fromAppData() async {
    final root = await _files.invokeMethod<String>('appData');
    if (root == null || !root.startsWith('/')) {
      throw const FormatException('macOS app-private directory unavailable');
    }
    return MacOSOriginalGalleryBackend(
      MacOSOriginalPackStore(Directory('$root/$macOSOriginalCacheDirectory')),
    );
  }

  Future<void> _readExisting() async {
    try {
      _pack = await store.openCached();
    } on FormatException {
      _error = true;
      _corrupted = true;
    } on Object {
      _error = true;
    }
  }

  Map<String, Object> _status() {
    final state = _pack != null
        ? 'ready'
        : _acquire != null
        ? 'working'
        : _error
        ? 'error'
        : 'missing';
    return {
      'state': state,
      'names': _pack?.names ?? <String>[],
      'bytes': _progress,
      'total': originalPackDownloadBytes,
      // Cache removal while a native worker may hold references is omitted.
      'canRemove': false,
    };
  }

  Future<void> _download() async {
    try {
      if (_corrupted) await store.discardCorruptedPackForRetry();
      _corrupted = false;
      _pack = await store.acquire(progress: (bytes) => _progress = bytes);
      _progress = originalPackDownloadBytes;
    } on FormatException {
      _error = true;
      _corrupted = true;
    } on Object {
      _error = true;
    } finally {
      _acquire = null;
    }
  }

  Future<Object?> invoke(String method, [Map<String, Object?>? args]) async {
    if (method == 'accepted') return store.motionAccepted();
    if (method == 'accept') {
      await store.acceptMotion();
      _reopen = null;
      return null;
    }
    // A preexisting pack or history must not even enter the ready state
    // before durable consent, including diagnostic/direct gallery routes.
    if (!await store.motionAccepted()) {
      if (method == 'status') {
        return {'state': 'missing', 'canRemove': false};
      }
      if (method == 'downloadOriginal') {
        throw PlatformException(code: 'original_motion_not_accepted');
      }
      return null;
    }

    await (_reopen ??= _readExisting());
    switch (method) {
      case 'status':
        return _status();
      case 'downloadOriginal':
        if (_pack == null && _acquire == null) {
          _error = false;
          _progress = 0;
          _acquire = _download();
        }
        return null;
      case 'verifySelection':
        final name = args?['name'];
        return name is String && await _pack?.resolve(name) != null;
      case 'lastOriginal':
        final value = await store.readPreference('last');
        return value != null && _pack?.names.contains(value) == true
            ? value
            : null;
      case 'rememberOriginal':
        final name = args?['name'];
        if (name is String && _pack?.names.contains(name) == true) {
          await store.writePreference('last', name);
        }
        return null;
      case 'originalRotation':
        final value = int.tryParse(
          await store.readPreference('rotation') ?? '',
        );
        return const [0, 30, 60, 120].contains(value) ? value : null;
      case 'rememberOriginalRotation':
        final value = args?['seconds'];
        if (value is int && const [0, 30, 60, 120].contains(value)) {
          await store.writePreference('rotation', '$value');
        }
        return null;
      default:
        throw MissingPluginException('macOS Original catalog method: $method');
    }
  }
}
