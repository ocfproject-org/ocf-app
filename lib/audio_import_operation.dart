// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

enum AudioImportStage { opening, validating, decoding, verifying, saving }

class AudioImportCancelled implements Exception {
  const AudioImportCancelled();
}

/// One picker owns one cancellation token. Async adapters inherit it through
/// the zone, without changing existing picker signatures or sharing state with
/// another picker.
class AudioImportOperation extends ChangeNotifier {
  static final _key = Object();
  static AudioImportOperation? get current =>
      Zone.current[_key] as AudioImportOperation?;
  AudioImportStage stage = AudioImportStage.opening;
  int bytes = 0;
  bool cancelled = false;
  File? _marker;
  bool _closed = false;
  DateTime? _lastUpdate;

  Future<T> run<T>(Future<T> Function() action) =>
      runZoned(action, zoneValues: {_key: this});
  void check() {
    if (cancelled) throw const AudioImportCancelled();
  }

  void update(AudioImportStage next, [int amount = 0]) {
    if (_closed) return;
    final changed = stage != next;
    stage = next;
    bytes = amount;
    final now = DateTime.now();
    if (changed ||
        _lastUpdate == null ||
        now.difference(_lastUpdate!) >= const Duration(milliseconds: 250)) {
      _lastUpdate = now;
      notifyListeners();
    }
  }

  void setCancelMarker(File? marker) {
    _marker = marker;
    if (cancelled && marker != null) marker.writeAsStringSync('');
  }

  void cancel() {
    if (cancelled || _closed) return;
    cancelled = true;
    try {
      _marker?.writeAsStringSync('');
    } on FileSystemException {
      /* Error/late result is discarded. */
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
