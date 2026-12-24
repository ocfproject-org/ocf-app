// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'media.dart' show windowsAppDataDirectory;

/// Product-defined fingerprints only. Never add a user/device identifier,
/// text, URI, path, catalog item ID, or exception value to a fingerprint.
enum DiagnosticEvent {
  flutterFrameworkFailed('app / render / framework-failure'),
  dartUnhandledFailed('app / runtime / unhandled-failure'),
  officialDetailsRequested('official-detail / open / requested'),
  officialDetailsRendered('official-detail / render / ready'),
  officialEditionMissing('official-detail / edition / missing'),
  officialDetailsFailed('official-detail / render / failed'),
  officialDetailDisclosureStateFailed(
    'official-detail / disclosure / state-type-mismatch',
  ),
  officialGuideOpened('official-detail / help / opened'),
  officialPlaybackRequested('official-detail / playback / requested'),
  officialPlaybackFailed('official-detail / playback / failed'),
  offlineEditionRequested('offline-edition / download / requested'),
  offlineEditionPaused('offline-edition / download / paused'),
  offlineEditionReady('offline-edition / download / ready'),
  offlineEditionFailed('offline-edition / download / failed');

  const DiagnosticEvent(this.code);
  final String code;
}

enum _SafeFrame {
  officialPage('official_page.dart'),
  officialCatalog('official.dart'),
  appShell('main.dart'),
  framework('framework.dart');

  const _SafeFrame(this.file);
  final String file;
}

class DiagnosticEntry {
  const DiagnosticEntry._(this.event, this._frames);

  final DiagnosticEvent event;
  final List<_SafeFrame> _frames;

  String get summary => [
    event.code,
    if (_frames.isNotEmpty) 'frames: ${_frames.map((f) => f.name).join(', ')}',
  ].join(' · ');

  String get _record => [event.name, ..._frames.map((f) => f.name)].join('|');

  static DiagnosticEntry? _fromRecord(String line) {
    final parts = line.split('|');
    if (parts.length > 4) return null;
    final event = DiagnosticEvent.values
        .where((e) => e.name == parts.first)
        .firstOrNull;
    if (event == null) return null;
    final frames = <_SafeFrame>[];
    for (final name in parts.skip(1)) {
      final frame = _SafeFrame.values.where((f) => f.name == name).firstOrNull;
      if (frame == null || frames.contains(frame)) return null;
      frames.add(frame);
    }
    return DiagnosticEntry._(event, frames);
  }

  static List<_SafeFrame> _summarize(StackTrace? stack) {
    if (stack == null) return const [];
    try {
      final frames = <_SafeFrame>{};
      // Recognize only fixed package files in Dart stack-frame source
      // locations, never function names, locations, or arbitrary stack text.
      for (final line in stack.toString().split('\n').take(24)) {
        if (!line.startsWith('#')) continue;
        for (final frame in _SafeFrame.values) {
          final prefix = frame == _SafeFrame.framework
              ? 'package:flutter/src/widgets/'
              : 'package:ocf_preview/';
          if (line.contains('($prefix${frame.file}:')) frames.add(frame);
          if (frames.length == 3) return frames.toList();
        }
      }
      return frames.toList();
    } catch (_) {
      return const [];
    }
  }
}

typedef DiagnosticSnapshot = ({
  List<DiagnosticEntry> entries,
  bool diskAvailable,
});

final diagnosticsLog = DiagnosticsLog(
  _privateDirectory,
  onConsent: (enabled) async {
    if (!Platform.isLinux) return;
    const channel = MethodChannel('org.ocfproject.ocf/linux-stall');
    try {
      await channel.invokeMethod<void>(enabled ? 'consentOn' : 'consentOff')
          .timeout(const Duration(seconds: 1));
    } catch (_) {
      // The native writer independently checks the persisted marker.
    }
  },
);

class DiagnosticsLog {
  DiagnosticsLog(this._directory, {this.onConsent});

  final Future<void> Function(bool)? onConsent;

  final Future<Directory> Function() _directory;
  Future<void> _tail = Future<void>.value();
  final _memory = <DiagnosticEntry>[];
  int _pending = 0;
  int? _enabledSince;
  int _consentRevision = 0;
  Future<void>? _initialization;

  bool get enabled => _enabledSince != null;
  int? get consentSession => enabled ? _consentRevision : null;

  File _consent(Directory dir) => File('${dir.path}/consent-v1');

  // The absence of an explicit, valid consent marker is always off.
  // Reading this preference must never create a diagnostics directory.
  Future<void> initialize() => _initialization ??= _serial(() async {
    try {
      final file = _consent(await _directory());
      if (await _safeSize(file) != 13) return;
      final raw = await file.readAsString();
      if (!RegExp(r'^[0-9]{13}$').hasMatch(raw)) return;
      final epoch = int.tryParse(raw);
      if (epoch != null && epoch <= DateTime.now().millisecondsSinceEpoch) {
        _enabledSince = epoch;
      }
    } catch (_) {
      // Fail closed if persisted consent is not readable.
    }
  });

  Future<bool> setEnabled(bool value) async {
    if (!value) {
      _enabledSince = null;
      _consentRevision++;
    }
    await initialize();
    if (!value) {
      _enabledSince = null;
      await onConsent?.call(false);
    }
    return _serial(() async {
      try {
        if (value) {
          if (enabled) return true;
          final dir = await _folder();
          final marker = _consent(dir);
          final temporary = File('${marker.path}.tmp');
          if (await FileSystemEntity.type(temporary.path, followLinks: false) !=
              FileSystemEntityType.notFound) {
            if (await FileSystemEntity.type(temporary.path, followLinks: false) !=
                FileSystemEntityType.file) return false;
            await temporary.delete();
          }
          final epoch = DateTime.now().millisecondsSinceEpoch;
          await temporary.writeAsString('$epoch', flush: true);
          await temporary.rename(marker.path);
          _enabledSince = epoch;
          _consentRevision++;
          await onConsent?.call(true);
        } else {
          _memory.clear();
          final marker = _consent(await _directory());
          final type = await FileSystemEntity.type(marker.path, followLinks: false);
          if (type == FileSystemEntityType.file) {
            await marker.delete();
          } else if (type != FileSystemEntityType.notFound) {
            return false;
          }
        }
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  static const maxFileBytes = 8192;
  static const maxEntries = 80;
  static const _recordLimit = 128;
  static const _maxPending = 24;

  Future<T> _serial<T>(Future<T> Function() operation) {
    final task = _tail.then((_) => operation());
    _tail = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  /// Best effort; never delays the app or reports a diagnostics failure to
  /// the diagnostics logger. Only a reconstructed frame summary survives.
  void record(DiagnosticEvent event, {StackTrace? stack}) {
    final consent = consentSession;
    if (consent == null || _pending >= _maxPending) return;
    final entry = DiagnosticEntry._(event, DiagnosticEntry._summarize(stack));
    _pending++;
    unawaited(
      _serial(() async {
        try {
          if (consentSession != consent) return;
          if (_memory.isNotEmpty) {
            _remember(entry);
          } else {
            await _append(entry);
          }
        } catch (_) {
          if (consentSession == consent) _remember(entry);
        } finally {
          _pending--;
        }
      }),
    );
  }

  void _remember(DiagnosticEntry entry) {
    _memory.add(entry);
    if (_memory.length > maxEntries) _memory.removeAt(0);
  }

  Future<DiagnosticSnapshot> snapshot() {
    unawaited(initialize());
    return _serial(() async {
      if (!enabled) return (entries: <DiagnosticEntry>[], diskAvailable: true);
      try {
        final dir = await _folder();
        final previous = await _read(_previous(dir));
        final current = await _read(_current(dir));
        return (
          entries: [
            ..._memory.reversed,
            ...current.reversed,
            ...previous.reversed,
          ].take(maxEntries).toList(),
          diskAvailable: _memory.isEmpty,
        );
      } catch (_) {
        return (entries: _memory.reversed.toList(), diskAvailable: false);
      }
    });
  }

  Future<bool> clear() => _serial(() async {
    _memory.clear();
    try {
      final dir = await _directory();
      for (final file in [
        _current(dir), _previous(dir),
        File('${dir.path}/events-v1.log'),
        File('${dir.path}/events-v1.previous.log'),
        File('${dir.path}/linux-stall-v1.log'),
      ]) {
        final type = await FileSystemEntity.type(file.path, followLinks: false);
        if (type == FileSystemEntityType.file) await file.delete();
        if (type != FileSystemEntityType.file &&
            type != FileSystemEntityType.notFound) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  });

  Future<Directory> _folder() async {
    final dir = await _directory();
    final type = await FileSystemEntity.type(dir.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return dir.create(recursive: true);
    }
    if (type == FileSystemEntityType.directory) return dir;
    throw const FileSystemException('Diagnostics folder is unavailable.');
  }

  File _current(Directory dir) => File('${dir.path}/events-v2.log');
  File _previous(Directory dir) => File('${dir.path}/events-v2.previous.log');

  Future<int> _safeSize(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return 0;
    if (type == FileSystemEntityType.file) return file.length();
    throw const FileSystemException('Diagnostics file is unavailable.');
  }

  Future<void> _append(DiagnosticEntry entry) async {
    final dir = await _folder();
    final current = _current(dir);
    final text = '${entry._record}\n';
    if (await _safeSize(current) + text.length > maxFileBytes) {
      final previous = _previous(dir);
      await _safeSize(previous);
      if (await previous.exists()) await previous.delete();
      await current.rename(previous.path);
    }
    await current.writeAsString(text, mode: FileMode.append);
  }

  Future<List<DiagnosticEntry>> _read(File file) async {
    final size = await _safeSize(file);
    if (size <= 0 || size > maxFileBytes) return [];
    final read = await file.open();
    try {
      final bytes = await read.read(size);
      if (bytes.isEmpty) return [];
      final entries = <DiagnosticEntry>[];
      var start = 0;
      for (var i = 0; i < bytes.length; i++) {
        if (bytes[i] != 10) continue;
        if (i > start && i - start <= _recordLimit) {
          final entry = DiagnosticEntry._fromRecord(
            String.fromCharCodes(bytes.getRange(start, i)),
          );
          if (entry != null) entries.add(entry);
        }
        start = i + 1;
      }
      return entries;
    } finally {
      await read.close();
    }
  }
}

Future<Directory> _privateDirectory() async {
  final env = Platform.environment;
  String? unixPath(String? v) => v != null && v.startsWith('/') ? v : null;
  final home = unixPath(env['HOME']);
  String? root;
  if (Platform.isAndroid) {
    const channel = MethodChannel('org.ocfproject.ocf.preview/files');
    root = unixPath(await channel.invokeMethod<String>('appData'));
  } else if (Platform.isLinux) {
    final state =
        unixPath(env['XDG_STATE_HOME']) ??
        (home == null ? null : '$home/.local/state');
    if (state != null) root = '$state/ocf-preview';
  } else if (Platform.isWindows) {
    root = windowsAppDataDirectory(env['LOCALAPPDATA']);
  } else if ((Platform.isIOS || Platform.isMacOS) && home != null) {
    root = '$home/Library/Caches/org.ocfproject.ocf';
  }
  if (root == null) {
    throw const FileSystemException('Diagnostics storage is unavailable.');
  }
  return Directory('$root/diagnostics');
}
