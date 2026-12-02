// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import 'desktop_file_selector.dart';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import 'engine.dart';

enum MediaRole {
  ambience,
  narration,
  affirmation,
  signalBed,
  completeRecording,
}

class LocalAudio {
  const LocalAudio(
    this.sha256,
    this.extension,
    this.title,
    this.role,
    this.seconds, [
    this.note,
    this.managedPath,
  ]);

  factory LocalAudio.fromJson(Map<String, Object?> json) {
    final hash = json['sha256'];
    final extension = json['format'];
    final title = json['title'];
    final role = json['role'];
    final seconds = json['seconds'];
    final note = json['note'];
    if (hash is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) ||
        extension is! String ||
        !ManagedLibrary.formats.contains(extension) ||
        title is! String ||
        title.isEmpty ||
        title.length > 256 ||
        role is! String ||
        seconds is! num ||
        !seconds.isFinite ||
        seconds <= 0 ||
        !(note == null || note is String && note.length <= 4096)) {
      throw const FormatException('Invalid local audio metadata.');
    }
    return LocalAudio(
      hash,
      extension,
      title,
      MediaRole.values.byName(role),
      seconds.toDouble(),
      note as String?,
    );
  }

  final String sha256;
  final String extension;
  final String title;
  final MediaRole role;
  final double seconds;
  final String? note;
  final String? managedPath;
  LocalAudio atPath(String p) =>
      LocalAudio(sha256, extension, title, role, seconds, note, p);
  String get key => '$sha256.$extension';
  Map<String, Object?> toJson() => {
    'sha256': sha256,
    'format': extension,
    'title': title,
    'role': role.name,
    'seconds': seconds,
    if (note != null) 'note': note,
  };
}

class ManagedStorageInUse implements Exception {
  const ManagedStorageInUse();
}

/// Desktop app instances must not edit or clear the same managed storage
/// simultaneously. Keep a single descriptor for the life of the process;
/// another descriptor close on this file could release a POSIX lock.
class ManagedStorageLease {
  static final _held = <String, Future<RandomAccessFile>>{};

  static Future<void> hold(Directory root) async {
    await root.create(recursive: true);
    final canonical = await root.resolveSymbolicLinks();
    final lease = _held.putIfAbsent(canonical, () => _lock(canonical));
    try {
      await lease;
    } catch (_) {
      if (identical(_held[canonical], lease)) _held.remove(canonical);
      rethrow;
    }
  }

  static Future<RandomAccessFile> _lock(String root) async {
    final target = File('$root/.ocf-app-in-use');
    final type = await FileSystemEntity.type(target.path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        type != FileSystemEntityType.notFound) {
      throw const FileSystemException('Storage lease is not a regular file.');
    }
    final handle = await target.open(mode: FileMode.append);
    try {
      await handle.lock(FileLock.exclusive, 0, 1);
      return handle;
    } on FileSystemException {
      await handle.close();
      throw const ManagedStorageInUse();
    }
  }
}

class ManagedLibrary {
  const ManagedLibrary(this.root);

  static const formats = {'wav', 'flac', 'mp3'};
  static const maxBytes = 4 * 1024 * 1024 * 1024;
  static const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  final Directory root;

  static Future<ManagedLibrary> open() async {
    String? base;
    if (Platform.isAndroid) {
      base = await channel.invokeMethod<String>('appData');
    } else if (Platform.isLinux) {
      final env = Platform.environment;
      base = env['XDG_DATA_HOME'];
      if (base == null || !base.startsWith('/')) {
        final home = env['HOME'];
        if (home == null || !home.startsWith('/')) {
          throw const FileSystemException(
            'Could not locate the local data folder.',
          );
        }
        base = '$home/.local/share';
      }
      base = '$base/ocf-preview';
    }
    if (Platform.isWindows) {
      final local = Platform.environment['LOCALAPPDATA'];
      if (local == null || !RegExp(r'^(?:[A-Za-z]:[\/]|\\)').hasMatch(local)) {
        throw const FileSystemException('Could not locate Local AppData.');
      }
      final root = Directory('$local/OCF Preview');
      await ManagedStorageLease.hold(root);
      return ManagedLibrary(root);
    }
    if (base == null || !base.startsWith('/')) {
      throw const FileSystemException('Local audio storage is unavailable.');
    }
    final root = Directory(base);
    if (Platform.isLinux) await ManagedStorageLease.hold(root);
    return ManagedLibrary(root);
  }

  String pathOf(LocalAudio audio) =>
      audio.managedPath ?? '${root.path}/media/${audio.key}';

  Future<List<LocalAudio>> list() async {
    final found = <String, LocalAudio>{};
    Future<void> scan(Directory folder) async {
      if (!await folder.exists()) return;
      await for (final row in folder.list(followLinks: false)) {
        if (row is! File ||
            !row.path.endsWith('.json') ||
            await row.length() > 16384)
          continue;
        try {
          final decoded =
              jsonDecode(await row.readAsString()) as Map<String, Object?>;
          final item = LocalAudio.fromJson(decoded);
          final actual = '${folder.path}/${item.key}';
          if (row.path == '$actual.json' &&
              await FileSystemEntity.type(actual, followLinks: false) ==
                  FileSystemEntityType.file) {
            found.putIfAbsent(item.key, () => item.atPath(actual));
          }
        } on Object {
          // Leave inconsistent records untouched so recovery can inspect them.
        }
      }
    }

    await scan(Directory('${root.path}/media'));
    final packs = Directory('${root.path}/session-packs');
    if (await packs.exists()) {
      final folders = await packs
          .list(followLinks: false)
          .where((row) => row is Directory)
          .toList();
      folders.sort((a, b) => a.path.compareTo(b.path));
      for (final row in folders) {
        if (RegExp(r'^[a-f0-9]{64}$').hasMatch(
          row.uri.pathSegments.where((part) => part.isNotEmpty).last,
        )) {
          await scan(Directory('${row.path}/media'));
        }
      }
    }
    final audio = found.values.toList();
    audio.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return audio;
  }

  Future<LocalAudio?> pickAndImport(MediaRole role) async {
    if (Platform.isAndroid) {
      final picked = await channel.invokeMapMethod<String, String>('pickAudio');
      if (picked == null) return null;
      final path = picked['path'];
      final title = picked['name'];
      if (path == null ||
          title == null ||
          !path.startsWith('${root.path}/intake/')) {
        throw const FileSystemException(
          'The Android picker returned an unexpected file.',
        );
      }
      final staged = File(path);
      try {
        return await _commit(staged, title, role);
      } finally {
        if (await staged.exists()) await staged.delete();
      }
    }
    final picked = await desktopFileSelector().openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: 'Audio', extensions: formats.toList()),
      ],
    );
    if (picked == null) return null;
    return importFile(File(picked.path), picked.name, role);
  }

  Future<LocalAudio> importFile(
    File original,
    String name,
    MediaRole role,
  ) async {
    final extension = _extension(name);
    final intake = await Directory('${root.path}/intake')
        .create(recursive: true);
    final temp = await intake.createTemp('ocf-');
    final stage = File('${temp.path}/audio.$extension');
    try {
      final sink = stage.openWrite();
      var total = 0;
      try {
        await sink.addStream(
          original.openRead().map((data) {
            total += data.length;
            if (total > maxBytes)
              throw const FileSystemException(
                'Audio files must be at most 4 GiB.',
              );
            return data;
          }),
        );
        await sink.flush();
      } finally {
        await sink.close();
      }
      return await _commit(stage, name, role);
    } finally {
      await temp.delete(recursive: true);
    }
  }

  static String _extension(String name) {
    final extension = name.split('.').last.toLowerCase();
    if (!formats.contains(extension) || !name.contains('.')) {
      throw const FormatException('Choose a WAV, FLAC, or MP3 file.');
    }
    return extension;
  }

  Future<LocalAudio> saveRecording(
    File staged,
    String title,
    MediaRole role,
    String? note, {
    bool preserveDraft = false,
  }) {
    final draftRoot = '${root.path}/recording-drafts/';
    if (!staged.absolute.uri.toString().startsWith(
          Directory(draftRoot).absolute.uri.toString(),
        ) ||
        !staged.path.endsWith('.wav')) {
      throw const FileSystemException('The recording is not in app storage.');
    }
    return _commit(
      staged,
      '$title.wav',
      role,
      note: note,
      preserveSource: preserveDraft,
    );
  }

  Future<LocalAudio> _commit(
    File staged,
    String name,
    MediaRole role, {
    String? note,
    bool preserveSource = false,
  }) async {
    final extension = _extension(name);
    final bytes = await staged.length();
    if (bytes <= 0 || bytes > maxBytes)
      throw const FileSystemException('The audio is empty or exceeds 4 GiB.');
    final stagePath = staged.path;
    final duration = await Isolate.run(
      () => NativeEngine.fileDuration(stagePath, inspect: true),
    );
    if (!duration.isFinite || duration <= 0) {
      throw const FormatException(
        'This audio is corrupt or uses an unsupported encoding.',
      );
    }
    final hash = (await sha256.bind(staged.openRead()).first).toString();
    final title = name.length <= 256 ? name : name.substring(0, 256);
    final audio = LocalAudio(hash, extension, title, role, duration, note);
    final media = await Directory('${root.path}/media').create(recursive: true);
    final file = File(pathOf(audio));
    final record = File('${file.path}.json');
    if (await file.exists()) {
      if (await file.length() != bytes ||
          (await sha256.bind(file.openRead()).first).toString() != hash) {
        throw const FormatException(
          'The local copy has changed. It was not overwritten.',
        );
      }
    }
    if (await record.exists() && await file.exists()) {
      // An existing managed copy keeps its title and role.
      return LocalAudio.fromJson(
        jsonDecode(await record.readAsString()) as Map<String, Object?>,
      );
    }
    final staging = await media.createTemp('.record-');
    try {
      final meta = await File('${staging.path}/metadata.json')
          .writeAsString(jsonEncode(audio.toJson()), flush: true);
      if (!await file.exists()) {
        final source = preserveSource
            ? await staged.copy('${staging.path}/audio.$extension')
            : staged;
        await source.rename(file.path);
      }
      await meta.rename(record.path);
      return audio;
    } finally {
      await staging.delete(recursive: true);
    }
  }
}
