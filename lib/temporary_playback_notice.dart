// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';

import 'l10n/app_localizations.dart';

/// Refreshes the presentation of one transient playback download, not its
/// transport. Temporary Play never creates a resumable offline save.
class TemporaryPlaybackNotice {
  TemporaryPlaybackNotice(
    this.bridge,
    this._copy,
    this._status, {
    required this.active,
  });

  final MethodChannel bridge;
  final bool Function() active;
  AppLocalizations _copy;
  String Function(AppLocalizations) _status;
  int? _percent;
  String? _token;
  bool _closed = false;
  int _revision = 0;

  Future<void> start(String title) async {
    if (_closed || !active()) return;
    final startingRevision = _revision;
    try {
      final token = await bridge.invokeMethod<String>(
        'startOfficialPackDownloadService',
        {'title': title, 'status': _status(_copy)},
      );
      if (token == null) return;
      if (_closed || !active()) {
        await _stop(token);
        return;
      }
      _token = token;
      if (_revision != startingRevision) await _publish();
    } catch (_) {
      // In-app progress and verified playback do not require a notification.
    }
  }

  void setProgress(String Function(AppLocalizations) status, int? percent) {
    if (_closed || !active()) return;
    _status = status;
    _percent = percent;
    _revision++;
    unawaited(_publish());
  }

  void updateCopy(AppLocalizations copy) {
    if (_closed || !active() || _copy.localeName == copy.localeName) return;
    _copy = copy;
    _revision++;
    unawaited(_publish());
  }

  Future<void> _publish() async {
    final token = _token;
    if (_closed || !active() || token == null) return;
    try {
      await bridge.invokeMethod<void>('progressOfficialPackDownloadService', {
        'token': token,
        'status': _status(_copy),
        'percent': _percent,
      });
    } catch (_) {
      // Notification failure must not restart or cancel playback.
    }
  }

  Future<void> close() async {
    _closed = true;
    final token = _token;
    _token = null;
    if (token != null) await _stop(token);
  }

  Future<void> _stop(String token) async {
    try {
      await bridge.invokeMethod<void>('stopOfficialPackDownloadService', {
        'token': token,
      });
    } catch (_) {
      // Android can already have closed the notification.
    }
  }
}
