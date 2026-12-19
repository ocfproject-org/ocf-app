// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'storage_action_issue.dart';

typedef StorageUsage = ({int temporary, int offline, int pausedFocus});
enum _AudioStorageKind { temporary, offline, pausedFocus }
typedef StorageCleanup = ({int bytes, int skipped});

/// This interlock lives on the UI isolate, where all app cache jobs start.
class CacheAccess {
  int _users = 0;
  bool _clearing = false;
  bool get busy => _clearing || _users != 0;

  Future<T> use<T>(Future<T> Function() task) async {
    if (_clearing)
      throw const FormatException('Wait for storage cleanup to finish.');
    _users++;
    try {
      return await task();
    } finally {
      _users--;
    }
  }

  Future<T> clear<T>(Future<T> Function() task) async {
    if (busy)
      throw const StorageActionException(
        StorageActionIssue.stopPlaybackTransfer,
        'Stop playback and wait for any transfers to finish.',
      );
    _clearing = true;
    try {
      return await task();
    } finally {
      _clearing = false;
    }
  }
}

final officialCacheAccess = CacheAccess();

/// Only enumerates files whose names and directories the app itself creates.
/// Unknown files, symbolic links and every other storage category stay put.
class LocalAudioStorage {
  const LocalAudioStorage(this.root);
  final Directory root;
  static final _digest = RegExp(r'^[a-f0-9]{64}\.flac$');
  static final _pin = RegExp(r'^asset-[a-f0-9]{64}\.(?:mp3|flac)$');
  static final _play = RegExp(r'^play-[A-Za-z0-9_-]+$');
  static final _session = RegExp(r'^session-[A-Za-z0-9_-]+$');
  static final _download = RegExp(r'^\.download-[A-Za-z0-9_-]+$');
  static final _asset = RegExp(r'^\.asset-[A-Za-z0-9_-]+$');

  static final _focusPartial = RegExp(r'^[a-f0-9]{64}-[1-9][0-9]*\.part$');

  static String _name(FileSystemEntity item) =>
      item.uri.pathSegments.where((value) => value.isNotEmpty).last;

  Stream<FileSystemEntity> _entries(String path) async* {
    if (await FileSystemEntity.type(path, followLinks: false) ==
        FileSystemEntityType.directory) {
      yield* Directory(path).list(followLinks: false);
    }
  }

  Stream<File> _stages(String parent, RegExp pattern, String leaf) async* {
    await for (final entry in _entries(parent)) {
      if (entry is! Directory || !pattern.hasMatch(_name(entry))) continue;
      await for (final file in _entries(entry.path)) {
        if (file is File && _name(file) == leaf) yield file;
      }
    }
  }

  Stream<File> _files(_AudioStorageKind kind) async* {
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory)
      return;
    if (kind == _AudioStorageKind.offline) {
      await for (final entry in _entries('${root.path}/official-offline')) {
        if (entry is File && _pin.hasMatch(_name(entry))) yield entry;
      }
      return;
    }
    if (kind == _AudioStorageKind.pausedFocus) {
      for (final folder in ['official-focus-partials', 'official-recording-partials', 'smart-play-sources']) {
        await for (final entry in _entries('${root.path}/$folder')) {
          if (entry is File && _focusPartial.hasMatch(_name(entry))) yield entry;
        }
      }
      return;
    }
    final sources = '${root.path}/smart-play-sources';
    await for (final entry in _entries(sources)) {
      if (entry is File && _digest.hasMatch(_name(entry))) yield entry;
    }
    yield* _stages(sources, _asset, 'part');
    yield* _stages('${root.path}/official-offline', _download, 'audio.part');
    yield* _stages('${root.path}/smart-play-working', _session, 'session.flac');
    await for (final folder in _entries('${root.path}/official-temporary')) {
      if (folder is! Directory || !_play.hasMatch(_name(folder))) continue;
      await for (final item in _entries(folder.path)) {
        if (item is File &&
            (_name(item) == 'recording.mp3' ||
                _name(item) == 'recording.flac')) {
          yield item;
        }
      }
      yield* _stages(folder.path, _download, 'audio.part');
    }
  }

  Future<int> _bytes(_AudioStorageKind kind) async {
    var bytes = 0;
    await for (final item in _files(kind)) {
      try {
        bytes += await item.length();
      } on FileSystemException {
        // Transfers can finish or be cancelled during a read-only inventory.
      }
    }
    return bytes;
  }

  Future<StorageUsage> usage() async => (
    temporary: await _bytes(_AudioStorageKind.temporary),
    offline: await _bytes(_AudioStorageKind.offline),
    pausedFocus: await _bytes(_AudioStorageKind.pausedFocus),
  );

  Future<StorageCleanup> clear({
    bool offline = false,
    required bool Function() playbackBusy,
    CacheAccess? access,
  }) => _clear(
    offline ? _AudioStorageKind.offline : _AudioStorageKind.temporary,
    playbackBusy: playbackBusy,
    access: access,
  );

  Future<StorageCleanup> discardPausedFocus({
    required bool Function() playbackBusy,
    CacheAccess? access,
  }) => _clear(
    _AudioStorageKind.pausedFocus,
    playbackBusy: playbackBusy,
    access: access,
  );

  Future<StorageCleanup> _clear(
    _AudioStorageKind kind, {
    required bool Function() playbackBusy,
    CacheAccess? access,
  }) => (access ?? officialCacheAccess).clear(() async {
    if (playbackBusy()) {
      throw const StorageActionException(
        StorageActionIssue.stopPlaybackBeforeClear,
        'Stop playback before clearing audio.',
      );
    }
    var bytes = 0, skipped = 0;
    await for (final item in _files(kind)) {
      if (playbackBusy()) {
        throw const StorageActionException(
          StorageActionIssue.playbackStarted,
          'Playback started; cleanup stopped.',
        );
      }
      try {
        if (await FileSystemEntity.type(item.path, followLinks: false) !=
            FileSystemEntityType.file)
          continue;
        final size = await item.length();
        await item.delete();
        bytes += size;
      } on FileSystemException {
        skipped++;
      }
    }
    return (bytes: bytes, skipped: skipped);
  });
}
