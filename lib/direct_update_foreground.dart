// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'android_update_inventory.dart';
import 'android_update_transport.dart';
import 'direct_release_selection.dart';
import 'direct_update_preferences.dart';

typedef CheckDirectOffer = Future<DirectUpdateOffer?> Function({
  Future<void>? cancel,
});

/// Home and Settings share one foreground update state. This does not schedule
/// a platform job, install an APK, nor surface background/OS notifications.
final class ForegroundDirectUpdates extends ChangeNotifier
    implements DirectUpdatePreferenceStore {
  ForegroundDirectUpdates({
    required this.installed,
    this.installedVersion,
    required this.preferences,
    required this.history,
    required this.check,
    this.now = DateTime.now,
  });

  static const interval = Duration(hours: 24);
  final InstalledDirectChannel installed;
  final String? installedVersion;
  final DirectUpdatePreferenceStore preferences;
  final DirectUpdateHistoryStore history;
  final CheckDirectOffer check;
  final DateTime Function() now;

  DirectUpdatePreferences? _preferences;
  int _preferenceRevision = 0;
  int _preferenceWrites = 0;
  DateTime? _attemptedAt;
  int _seenBuild = 0;
  bool _hydrated = false;
  bool _foreground = false;
  bool _disposed = false;
  bool _offerFromAutomatic = false;
  DirectUpdateOffer? _offer;
  DirectUpdateOffer? _notice;
  Future<DirectUpdateOffer?>? _pending;
  Completer<void>? _automaticStop;
  Future<void>? _hydrating;
  Future<void>? _claimingNotice;

  bool get eligible => supportsAndroidPreviewUpdates(installed);
  DirectUpdateOffer? get offer => _offer;
  DirectUpdateOffer? get notice => _notice;
  bool get checking => _pending != null;

  @override
  Future<DirectUpdatePreferences> load() async {
    final revision = _preferenceRevision;
    final values = await preferences.load();
    if (_preferenceRevision == revision && _preferenceWrites == 0) {
      _preferences = values;
    }
    return _preferences ?? values;
  }

  Future<void> _hydrate() {
    if (_hydrated) return Future.value();
    return _hydrating ??= _readHistory().whenComplete(() => _hydrating = null);
  }

  Future<void> _readHistory() async {
    final saved = await history.loadHistory();
    _attemptedAt ??= saved.attemptedAt;
    if (saved.seenBuild > _seenBuild) _seenBuild = saved.seenBuild;
    _hydrated = true;
  }

  @override
  Future<void> set(DirectUpdatePreference preference, bool enabled) async {
    if (preference == DirectUpdatePreference.automaticallyCheck && !enabled) {
      _cancelAutomatic();
    }
    _preferenceWrites++;
    try {
      await preferences.set(preference, enabled);
    } finally {
      _preferenceWrites--;
      _preferenceRevision++;
    }
    if (_disposed) return;
    final old =
        _preferences ?? (automaticallyCheck: false, showNotifications: false);
    _preferences = switch (preference) {
      DirectUpdatePreference.automaticallyCheck => (
        automaticallyCheck: enabled,
        showNotifications: old.showNotifications,
      ),
      DirectUpdatePreference.showNotifications => (
        automaticallyCheck: old.automaticallyCheck,
        showNotifications: enabled,
      ),
    };
    if (preference == DirectUpdatePreference.automaticallyCheck) {
      if (enabled) {
        unawaited(_automatic());
      } else {
        _cancelAutomatic();
      }
    } else if (!enabled) {
      _notice = null;
      notifyListeners();
    } else {
      unawaited(_publishNotice());
    }
  }

  Future<void> foreground(bool foreground) async {
    _foreground = foreground;
    if (!foreground) {
      _cancelAutomatic();
    } else {
      await _publishNotice();
      await _automatic();
    }
  }

  Future<void> _automatic() async {
    if (!eligible || !_foreground || _disposed || checking) return;
    try {
      await _hydrate();
      final prefs = _preferences ?? await load();
      if (!prefs.automaticallyCheck ||
          _preferenceWrites != 0 ||
          !_foreground ||
          _disposed ||
          checking) {
        return;
      }
      final instant = now().toUtc();
      final last = _attemptedAt;
      if (last != null && instant.isBefore(last)) {
        // A clock rollback must not cause repeated checks or a permanent lock.
        _attemptedAt = instant;
        await history.recordAttempt(instant);
        return;
      }
      if (last != null && instant.difference(last) < interval) return;
      await _run(automatic: true);
    } on Exception {
      // Never interrupt app use on a failed automatic check. The persisted
      // attempt rate-limits offline and rate-limited retries; manual is allowed.
    }
  }

  Future<DirectUpdateOffer?> manual() =>
      !eligible || _disposed ? Future.value(null) : _run(automatic: false);

  Future<DirectUpdateOffer?> _run({required bool automatic}) {
    final pending = _pending;
    if (pending != null) return pending;
    final future = _perform(automatic).whenComplete(() {
      _pending = null;
      _cancelAutomatic();
      _automaticStop = null;
      if (!_disposed) notifyListeners();
    });
    _pending = future;
    if (!_disposed) notifyListeners();
    return future;
  }

  Future<DirectUpdateOffer?> _perform(bool automatic) async {
    final stop = automatic ? Completer<void>() : null;
    if (stop != null) _automaticStop = stop;
    final instant = now().toUtc();
    _attemptedAt = instant;
    try {
      await history.recordAttempt(instant);
    } on Exception {
      if (automatic) rethrow; // Do not poll without a durable interval.
    }
    if (_disposed ||
        (automatic &&
            (stop!.isCompleted ||
                !_foreground ||
                _preferences?.automaticallyCheck != true))) {
      return null;
    }
    final found = await check(cancel: stop?.future);
    if (_disposed || stop?.isCompleted == true) return null;
    _offer =
        found != null && newerDirectRelease(installed, [found.asset]) != null
        ? found
        : null;
    _offerFromAutomatic = automatic;
    if (_notice?.asset.build != _offer?.asset.build) _notice = null;
    notifyListeners();
    if (automatic) await _publishNotice();
    return _offer;
  }

  Future<void> _publishNotice() {
    return _claimingNotice ??= _recordNotice().whenComplete(
      () => _claimingNotice = null,
    );
  }

  Future<void> _recordNotice() async {
    final found = _offer;
    if (_disposed ||
        !_foreground ||
        !_offerFromAutomatic ||
        found == null ||
        _preferences?.showNotifications != true ||
        _notice != null)
      return;
    try {
      await _hydrate();
      if (found.asset.build <= _seenBuild ||
          _disposed ||
          !_foreground ||
          _offer != found ||
          _preferences?.showNotifications != true)
        return;
      await history.recordSeenBuild(found.asset.build);
      _seenBuild = found.asset.build;
      if (!_disposed &&
          _offer == found &&
          _preferences?.showNotifications == true) {
        _notice = found;
        notifyListeners();
      }
    } on Exception {
      // Fail closed rather than showing the same notice at every resume.
    }
  }

  void dismissNotice() {
    _notice = null;
    if (!_disposed) notifyListeners();
  }

  void _cancelAutomatic() {
    final stop = _automaticStop;
    if (stop != null && !stop.isCompleted) stop.complete();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelAutomatic();
    super.dispose();
  }
}
