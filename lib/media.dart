// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'library_action_issue.dart';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import 'desktop_file_selector.dart';
import 'apple_portable_files.dart';
import 'desktop_data_root.dart';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'audio_import_operation.dart';
import 'normalized_audio_receipt.dart';
import 'selected_audio_decode.dart';
import 'import_removal_journal.dart';
import 'audio_swap_journal.dart';
import 'native_backup_files.dart';
import 'portable_store_access.dart';
import 'audio_sources/provider.dart';
import 'audio_sources/private_assets.dart';

enum MediaRole {
  ambience,
  narration,
  affirmation,
  signalBed,
  completeRecording,
}

enum MediaOrigin { excerpt, templateTake }

class LocalAudio {
  const LocalAudio(
    this.sha256,
    this.extension,
    this.title,
    this.role,
    this.seconds, [
    this.note,
    this.managedPath,
    this.origin,
    this.personalFocusLevel,
  ]);

  factory LocalAudio.fromJson(Map<String, Object?> json) {
    final hash = json['sha256'];
    final extension = json['format'];
    final title = json['title'];
    final role = json['role'];
    final seconds = json['seconds'];
    final note = json['note'];
    final origin = json['origin'];
    final personalFocus = json['personalFocusLevel'];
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
        !(note == null || note is String && note.length <= 4096) ||
        !(personalFocus == null || personalFocus is int && personalFocus >= 1 && personalFocus <= 999 && role == MediaRole.signalBed.name)) {
      throw const FormatException('Invalid local audio metadata.');
    }
    return LocalAudio(
      hash,
      extension,
      title,
      MediaRole.values.byName(role),
      seconds.toDouble(),
      note as String?,
      null,
      MediaOrigin.values.where((kind) => kind.name == origin).firstOrNull,
      personalFocus as int?,
    );
  }

  final String sha256;
  final String extension;
  final String title;
  final MediaRole role;
  final double seconds;
  final String? note;
  final String? managedPath;
  final MediaOrigin? origin;
  /// Listener-assigned signal-bed tag, never official catalog identity.
  final int? personalFocusLevel;
  String get personalFocusLabel=>personalFocusLevel==null?'':'Focus $personalFocusLevel';
  LocalAudio atPath(String p) =>
      LocalAudio(sha256, extension, title, role, seconds, note, p, origin,personalFocusLevel);
  String get key => '$sha256.$extension';
  Map<String, Object?> toJson() => {
    'sha256': sha256,
    'format': extension,
    'title': title,
    'role': role.name,
    'seconds': seconds,
    if (note != null) 'note': note,
    if (origin != null) 'origin': origin!.name,
    if (personalFocusLevel != null) 'personalFocusLevel': personalFocusLevel,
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

/// AppData can be drive-rooted or a redirected UNC folder. Reject
/// drive-relative paths and Windows device namespace paths.
String? windowsAppDataDirectory(String? value) {
  if (value == null || value.isEmpty || value.contains('\x00')) return null;
  final local = value.replaceAll('/', '\\');
  final drive = RegExp(r'^[A-Za-z]:\\');
  final unc = RegExp(r'^\\\\[^.?\\][^\\]*\\[^\\]+(?:\\|$)');
  if (!drive.hasMatch(local) && !unc.hasMatch(local)) return null;
  return "${local.replaceFirst(RegExp(r'\\+$'), '')}\\OCF Preview";
}

/// A single Quick Play selection. A desktop path is read-only and not owned;
/// Android and Apple keep app-private picker copies until this lease closes.
class QuickPlayFileLease {
  QuickPlayFileLease.readOnly(LocalAudio audio, this.path) : _audio=audio,_owned = null, rolePinned=false;
  QuickPlayFileLease._ownedFile(LocalAudio audio, File owned,{this.rolePinned=false})
    : _audio=audio,path = owned.path,
      _owned = owned;

  LocalAudio _audio;
  LocalAudio get audio=>_audio;
  final String path;
  final File? _owned;
  final bool rolePinned;
  bool _privateSource = false;
  bool _personalDetailsEdited=false;
  MediaRole favoriteRole({required bool background})=>rolePinned?audio.role:
      (background?MediaRole.ambience:MediaRole.completeRecording);
  Future<void>? _cleanup;

  Future<void> close() => _cleanup ??= _discard();

  Future<void> _discard() async {
    final owned = _owned;
    if (owned == null) return;
    try {
      if (await FileSystemEntity.type(owned.path, followLinks: false) ==
          FileSystemEntityType.file) {
        await owned.delete();
      }
    } on FileSystemException {
      // Cleanup must never interrupt an otherwise unrelated playback.
    }
  }
}

class ManagedLibrary {
  const ManagedLibrary(this.root,{this.availableDecodedBytesForTest,this.availableRecordingFlacBytesForTest});
  // Deterministic capacity seam for synthetic regression; never populated by user routes.
  final int? availableDecodedBytesForTest;
  final int? availableRecordingFlacBytesForTest;

  static const formats = {'wav', 'flac', 'mp3'};
  static final pickerFormats = {...formats, ...SelectedAudioDecode.formats};
  static const maxBytes = 4 * 1024 * 1024 * 1024;
  static const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  final Directory root;
  static final desktopDataRoot = DesktopDataRoot.linux(
    ManagedStorageLease.hold,
  );
  // Appearance, onboarding and the library all await the same startup.
  // A failed recovery is not retried by another reader during this process.
  static Future<ManagedLibrary>? _startup;

  static Future<ManagedLibrary> open() => _startup ??= _openAndRecover();

  static Future<ManagedLibrary> _openAndRecover() async {
    final library = await _open();
    await library.recoverAbandonedQuickPlayFiles();
    if (Platform.isIOS) await library.recoverAbandonedIOSIntake();
    if (Platform.isAndroid) await library.recoverAbandonedAndroidCompressedIntake();
    if (ApplePortableFiles.available) await ApplePortableFiles(library.root).recoverAbandoned();
    await ImportRemovalJournal.recoverAtStartup(library.root);
    await AudioSwapJournal.recoverStartup(library.root);
    return library;
  }

  static Future<ManagedLibrary> _open() async {
    String? base;
    if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
      base = await channel.invokeMethod<String>('appData');
    } else if (Platform.isLinux) {
      final locations = desktopDataRoot;
      if (locations == null) {
        throw const FileSystemException(
          'Could not locate the local data folder.',
        );
      }
      return ManagedLibrary(await locations.open());
    }
    if (Platform.isWindows) {
      final local = windowsAppDataDirectory(
        Platform.environment['LOCALAPPDATA'],
      );
      if (local == null) {
        throw const FileSystemException('Could not locate Local AppData.');
      }
      final root = Directory(local);
      await ManagedStorageLease.hold(root);
      return _recoverRoot(root);
    }
    if (base == null || !base.startsWith('/')) {
      throw const FileSystemException('Local audio storage is unavailable.');
    }
    final root = Directory(base);
    // Multiple copies of the macOS app may refer to the same container.
    if (Platform.isMacOS) await ManagedStorageLease.hold(root);
    return _recoverRoot(root);
  }

  static Future<ManagedLibrary> _recoverRoot(Directory root) async {
    final resolved = Directory(await root.resolveSymbolicLinks());
    await NativeBackupFiles.recoverInterrupted(resolved);
    return ManagedLibrary(resolved);
  }

  String pathOf(LocalAudio audio) =>
      audio.managedPath ?? '${root.path}/media/${audio.key}';

  static bool _samePath(String a, String b) => Platform.isWindows
      ? a.replaceAll('\\', '/').toLowerCase() ==
            b.replaceAll('\\', '/').toLowerCase()
      : a == b;

  bool isStandalone(LocalAudio audio) =>
      RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$').hasMatch(audio.key) &&
      _samePath(pathOf(audio), '${root.path}/media/${audio.key}');

  /// Rename only metadata. Audio bytes and the ID held by saved sessions
  /// and template takes stay unchanged. Imported packs are immutable.
  Future<LocalAudio> rename(LocalAudio audio, String name) =>
      PortableStoreAccess.write(root, () => _rename(audio, name));
  Future<LocalAudio> updatePersonalDetails(LocalAudio audio,String name,int? focusLevel)=>
      PortableStoreAccess.write(root,()=>_rename(audio,name,focusLevel:focusLevel,editFocus:true));

  Future<LocalAudio> _rename(LocalAudio audio, String name,{int? focusLevel,bool editFocus=false}) async {
    var title = name.trim();
    if (title.isEmpty ||
        title.length > 120 ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(title)) {
      throw const LibraryActionException(LibraryActionIssue.nameLimit, 'Enter a recording name up to 120 characters.');
    }
    if (!isStandalone(audio)) {
      throw const LibraryActionException(LibraryActionIssue.protectedRename, 'Audio inside an imported session cannot be renamed.');
    }
    final path = pathOf(audio);
    final sidecar = File('$path.json');
    final directory = sidecar.parent;
    if (FileSystemEntity.typeSync(directory.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        FileSystemEntity.typeSync(path, followLinks: false) !=
            FileSystemEntityType.file ||
        FileSystemEntity.typeSync(sidecar.path, followLinks: false) !=
            FileSystemEntityType.file ||
        sidecar.lengthSync() > 16384) {
      throw const LibraryActionException(LibraryActionIssue.recordingUnavailable, 'The selected recording is unavailable.');
    }
    final current = LocalAudio.fromJson(
      jsonDecode(sidecar.readAsStringSync()) as Map<String, Object?>,
    );
    if (current.key != audio.key) {
      throw const LibraryActionException(LibraryActionIssue.metadataMismatch, 'The selected recording metadata does not match.');
    }
    if(editFocus&&focusLevel!=null&&(current.role!=MediaRole.signalBed||focusLevel<1||focusLevel>999))throw const FormatException('Invalid personal Focus level.');
    if(title!=current.title)title=await _uniqueLocalTitle(title,current.key,limit:120);
    final focus=editFocus?focusLevel:current.personalFocusLevel;
    final renamed = LocalAudio(
      current.sha256,
      current.extension,
      title,
      current.role,
      current.seconds,
      current.note,
      path,
      current.origin,
      focus,
    );
    if (current.title == title && current.personalFocusLevel==focus) return renamed;
    final temp = directory.createTempSync('.rename-');
    try {
      File('${temp.path}/metadata.json')
        ..writeAsStringSync(jsonEncode(renamed.toJson()), flush: true)
        ..renameSync(sidecar.path);
    } finally {
      temp.deleteSync(recursive: true);
    }
    return renamed;
  }

  /// Resolve a content-addressed standalone recording without traversing
  /// imported packs or parsing every unrelated Library sidecar. Only the
  /// interrupted-delete recovery path needs a full Library listing.
  Future<LocalAudio?> readStandaloneByKey(String key) =>
      PortableStoreAccess.read(root, () async {
        if (!RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$').hasMatch(key)) {
          throw const FormatException('Invalid local audio metadata.');
        }
        final folder = '${root.path}/media';
        final path = '$folder/$key';
        final folderType = await FileSystemEntity.type(folder, followLinks: false);
        if (folderType == FileSystemEntityType.notFound) return null;
        if (folderType != FileSystemEntityType.directory) {
          throw const FormatException('Invalid local audio metadata.');
        }
        final kind = await FileSystemEntity.type(path, followLinks: false);
        if (kind == FileSystemEntityType.notFound) return null;
        if (kind != FileSystemEntityType.file) {
          throw const FormatException('Invalid local audio metadata.');
        }
        final metadata = File('$path.json');
        final metadataType = await FileSystemEntity.type(metadata.path, followLinks: false);
        if (metadataType == FileSystemEntityType.notFound) {
          if (await FileSystemEntity.type('$path.json.pending-delete', followLinks: false) ==
              FileSystemEntityType.file) {
            return (await list()).where((row) => row.key == key && isStandalone(row)).firstOrNull;
          }
          return null;
        }
        if (metadataType != FileSystemEntityType.file || await metadata.length() > 16384) {
          throw const FormatException('Invalid local audio metadata.');
        }
        final decoded = jsonDecode(await metadata.readAsString());
        if (decoded is! Map<String, Object?>) {
          throw const FormatException('Invalid local audio metadata.');
        }
        final item = LocalAudio.fromJson(decoded);
        if (item.key != key) {
          throw const FormatException('Invalid local audio metadata.');
        }
        return item.atPath(path);
      });

  /// Audition any genuinely standalone managed audio role, without importing,
  /// changing metadata, or treating narration/affirmations as Focus beds.
  Future<String> verifyStandaloneForPreview(String key) =>
      PortableStoreAccess.read(root, () async {
        final audio=await readStandaloneByKey(key);
        if(audio==null||!isStandalone(audio))throw const FormatException('Recording unavailable.');
        final path=pathOf(audio);
        if(await _hashAudioInBackground(path)!=audio.sha256)throw const FormatException('Recording changed.');
        final current=await readStandaloneByKey(key);
        if(current==null||current.sha256!=audio.sha256||current.role!=audio.role)throw const FormatException('Recording changed.');
        return path;
      });

  Future<String> _uniqueLocalTitle(String title,String key,{int limit=256}) async {
    final rows=await _list(recoverInterruptedDeletes:false);
    final used=rows.where((row)=>row.key!=key&&isStandalone(row)).map((row)=>row.title.toLowerCase()).toSet();
    if(!used.contains(title.toLowerCase()))return title;
    final dot=title.lastIndexOf('.');
    final ext=dot>0&&formats.contains(title.substring(dot+1).toLowerCase())?title.substring(dot):'';
    final stem=ext.isEmpty?title:title.substring(0,dot);
    for(var n=2;;n++){
      final suffix=' ($n)$ext';
      final base=stem.length+suffix.length<=limit?stem:stem.substring(0,limit-suffix.length);
      final candidate='$base$suffix';
      if(!used.contains(candidate.toLowerCase()))return candidate;
    }
  }

  // Listing repairs interrupted deletes, so it is not an exclusive-owner read.
  Future<List<LocalAudio>> list() => PortableStoreAccess.write(root, _list);

  Future<List<LocalAudio>> inspect() => PortableStoreAccess.read(
    root,
    () => _list(recoverInterruptedDeletes: false),
  );

  Future<List<LocalAudio>> _list({bool recoverInterruptedDeletes = true}) async {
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
          if (_samePath(row.path, '$actual.json') &&
              await FileSystemEntity.type(actual, followLinks: false) ==
                  FileSystemEntityType.file) {
            found.putIfAbsent(item.key, () => item.atPath(actual));
          }
        } on Object {
          // Leave inconsistent records untouched so recovery can inspect them.
        }
      }
    }

    final media = Directory('${root.path}/media');
    // Recover an interrupted Library deletion. If the audio still exists,
    // restore its metadata; otherwise remove just the completed marker.
    if (recoverInterruptedDeletes &&
        FileSystemEntity.typeSync(media.path, followLinks: false) ==
            FileSystemEntityType.directory) {
      final markerBase = RegExp(
        r'^([a-f0-9]{64}\.(wav|flac|mp3))\.json\.pending-delete$',
      );
      await for (final entry in media.list(followLinks: false)) {
        if (entry is! File) continue;
        final base = markerBase
            .firstMatch(entry.uri.pathSegments.last)
            ?.group(1);
        if (base == null) continue;
        final audio = '${media.path}/$base';
        final sidecar = '$audio.json';
        try {
          final kind = FileSystemEntity.typeSync(audio, followLinks: false);
          if (kind == FileSystemEntityType.file &&
              FileSystemEntity.typeSync(sidecar, followLinks: false) ==
                  FileSystemEntityType.notFound) {
            entry.renameSync(sidecar);
          } else if (kind == FileSystemEntityType.notFound) {
            entry.deleteSync();
          }
        } on FileSystemException {
          // Leave the marker untouched if the storage is unavailable.
        }
      }
    }
    await scan(media);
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
    audio.sort((a,b){
      final x=a.personalFocusLevel;final y=b.personalFocusLevel;
      if(x!=null||y!=null){if(x==null)return 1;if(y==null)return -1;final order=x.compareTo(y);if(order!=0)return order;}
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return audio;
  }

  // Android document providers expose content URIs, not filesystem paths.
  // Hold a temporary private copy only for the operation that uses it.
  Future<T?> withPickedAudio<T>(
    Future<T?> Function(File source, String title) use,
  ) => _withPickedSource((file, name) async {
    final extension = _sourceExtension(name);
    if (!SelectedAudioDecode.formats.contains(extension)) return use(file, name);
    final decoded = await _decodeSelected(file, extension,
      privateSource: Platform.isAndroid || Platform.isIOS);
    try {
      return await use(decoded.file, name);
    } finally {
      await _discardQuickPlayFile(decoded.file);
    }
  });

  Future<T?> _withPickedSource<T>(
    Future<T?> Function(File source, String title) use,
  ) async {
    if (Platform.isAndroid) {
      final picked = await androidAudioSelection(channel);
      if (picked == null) return null;
      return withAndroidIntakeAudio(picked, use);
    }
    if (Platform.isMacOS) return withMacOSPickedAudio(use);
    if (Platform.isIOS) {
      final picked = await channel.invokeMapMethod<String, String>('pickAudio');
      if (picked == null) return null;
      return withIOSIntakeAudio(picked, use);
    }
    final picked = await desktopFileSelector().openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: 'Audio', extensions: pickerFormats.expand((format) => [format, format.toUpperCase()]).toList()),
      ],
    );
    if (picked == null) return null;
    return use(File(picked.path), picked.name);
  }

  static Future<Map<String, String>?> androidAudioSelection(
    MethodChannel channel,
  ) async {
    try {
      return await channel.invokeMapMethod<String, String>('pickAudio');
    } on PlatformException catch (error) {
      if (error.code != 'tv_document_picker_unavailable') rethrow;
      throw const LibraryActionException(
        LibraryActionIssue.televisionPickerUnavailable,
        'This TV has no system file picker. Use a saved Library item or downloaded OCF audio.',
      );
    }
  }

  // Keep the user-selected security scope alive only for managed import.
  // Quick Play has a different lease and remains separately gated on macOS.
  static const macAudioImportChannel = MethodChannel(
    'org.ocfproject.ocf.preview/macos-audio-import',
  );

  Future<T?> withMacOSPickedAudio<T>(
    Future<T?> Function(File source, String title) use,
  ) async {
    final picked = await macAudioImportChannel.invokeMapMethod<String, String>(
      'pickAudio',
    );
    if (picked == null) return null;
    try {
      final path = picked['path'];
      final name = picked['name'];
      if (path == null || !path.startsWith('/') || name == null || name.isEmpty) {
        throw const FormatException('The selected audio file could not be opened.');
      }
      return await use(File(path), name);
    } finally {
      await macAudioImportChannel.invokeMethod<void>('releaseAudio');
    }
  }

  static final _iosIntakeName = RegExp(
    r'^ocf-[0-9a-fA-F-]{36}\.(wav|flac|mp3|m4a)$',
  );

  Directory get _iosIntake => Directory('${root.path}/apple-intake');

  // An iOS Files provider grant is closed by native code before Dart receives
  // the bounded app-owned copy. Only a regular file directly in that intake
  // is eligible for use or deletion.
  Future<T?> withIOSIntakeAudio<T>(
    Map<String, String> picked,
    Future<T?> Function(File source, String title) use,
  ) async {
    const invalid = FormatException('The selected audio file could not be opened.');
    final path = picked['path'];
    final title = picked['name'];
    if (path == null || !path.startsWith('/') ||
        path.split('/').any((part) => part == '.' || part == '..') ||
        title == null || title.isEmpty) throw invalid;
    final incoming = File(path);
    final name = incoming.uri.pathSegments.last;
    if (!_iosIntakeName.hasMatch(name) || _sourceExtension(title) != _sourceExtension(name) ||
        await FileSystemEntity.type(_iosIntake.path, followLinks: false) !=
            FileSystemEntityType.directory) throw invalid;
    final canonical = await _iosIntake.resolveSymbolicLinks();
    if (await incoming.parent.resolveSymbolicLinks() != canonical) throw invalid;
    final staged = File('$canonical/$name');
    if (await FileSystemEntity.type(staged.path, followLinks: false) !=
        FileSystemEntityType.file) throw invalid;
    try {
      final bytes = await staged.length();
      if (bytes <= 0 || bytes > maxBytes) throw invalid;
      return await use(staged, title);
    } finally {
      if (await FileSystemEntity.type(staged.path, followLinks: false) ==
          FileSystemEntityType.file) await staged.delete();
    }
  }

  // A killed process cannot run its Dart disposer. Clean only our private
  // randomly named regular intake files before a new picker is available.
  Future<void> recoverAbandonedIOSIntake() async {
    try {
      if (await FileSystemEntity.type(_iosIntake.path, followLinks: false) !=
          FileSystemEntityType.directory) return;
      await for (final entry in _iosIntake.list(followLinks: false)) {
        if (entry is File && _iosIntakeName.hasMatch(entry.uri.pathSegments.last)) {
          try { await entry.delete(); } on FileSystemException { /* Retry next launch. */ }
        }
      }
    } on FileSystemException { /* Preserve normal library startup. */ }
  }

  // A process kill may leave the compressed provider copy before conversion
  // finishes. Only clean this new format's own private regular picker files.
  Future<void> recoverAbandonedAndroidCompressedIntake() async {
    final intake = Directory('${root.path}/intake');
    try {
      if (await FileSystemEntity.type(intake.path, followLinks: false) !=
          FileSystemEntityType.directory) return;
      await for (final entry in intake.list(followLinks: false)) {
        if (entry is File &&
            RegExp(r'^ocf-[^/]+\.(m4a|ogg)$').hasMatch(entry.uri.pathSegments.last)) {
          try { await entry.delete(); } on FileSystemException { /* Retry next launch. */ }
        }
      }
    } on FileSystemException { /* Preserve normal Library startup. */ }
  }

  // Resolve Android's app-data aliases before checking containment. Only a
  // regular file directly inside the private intake is eligible for cleanup.
  Future<T?> withAndroidIntakeAudio<T>(
    Map<String, String> picked,
    Future<T?> Function(File source, String title) use,
  ) async {
    final title = picked['name'];
    if (title == null) {
      throw const LibraryActionException(LibraryActionIssue.androidPickerRetry, 'The Android picker could not open the selected file. Choose it again.');
    }
    final staged = await _androidIntakeFile(picked);
    try {
      if (_sourceExtension(title) != _sourceExtension(staged.path)) {
        throw const FormatException('Audio type mismatch.');
      }
      return await use(staged, title);
    } finally {
      if (await FileSystemEntity.type(staged.path, followLinks: false) ==
          FileSystemEntityType.file) {
        await staged.delete();
      }
    }
  }

  Future<File> _androidIntakeFile(Map<String, String> picked) async {
    const invalid = LibraryActionException(LibraryActionIssue.androidPickerRetry, 'The Android picker could not open the selected file. Choose it again.');
    final path = picked['path'];
    if (path == null ||
        !path.startsWith('/') ||
        path.split('/').any((part) => part == '.' || part == '..')) {
      throw invalid;
    }
    final incoming = File(path);
    final name = path.substring(path.lastIndexOf('/') + 1);
    if (!RegExp(r'^ocf-[^/]+\.(wav|flac|mp3|m4a|ogg)$').hasMatch(name)) throw invalid;
    final intake = Directory('${root.path}/intake');
    if (await FileSystemEntity.type(intake.path, followLinks: false) !=
        FileSystemEntityType.directory)
      throw invalid;
    final canonicalIntake = await intake.resolveSymbolicLinks();
    if (await incoming.parent.resolveSymbolicLinks() != canonicalIntake) {
      throw invalid;
    }
    final staged = File('$canonicalIntake/$name');
    if (await FileSystemEntity.type(staged.path, followLinks: false) !=
        FileSystemEntityType.file)
      throw invalid;
    return staged;
  }

  /// The native document picker creates a bounded, app-owned temporary copy.
  /// Android may spell the app-data root differently from the Dart library.
  /// Accept only its direct, regular private intake file, not the provider
  /// document itself or a link, and return the canonical path for disposal.
  Future<File> androidIntakeDocument(
    Map<String, String> picked, {
    required bool artwork,
  }) async {
    const invalid = FormatException(
      'The system picker returned an unexpected file.',
    );
    final path = picked['path'];
    final title = picked['name'];
    if (path == null || !path.startsWith('/') || title == null ||
        title.isEmpty || path.substring(1).split('/').any(
          (part) => part.isEmpty || part == '.' || part == '..',
        )) {
      throw invalid;
    }
    final incoming = File(path);
    final name = path.substring(path.lastIndexOf('/') + 1);
    final allowed = artwork
        ? RegExp(r'^ocf-[0-9]+\.(png|jpg|jpeg)$')
        : RegExp(r'^ocf-[0-9]+\.(zip|json)$');
    final match = allowed.firstMatch(name);
    if (match == null || match.end != name.length ||
        title.split('.').last.toLowerCase() != match.group(1) ||
        !title.contains('.')) {
      throw invalid;
    }
    try {
      final canonicalRoot = await root.resolveSymbolicLinks();
      final intake = Directory('$canonicalRoot/intake');
      if (await FileSystemEntity.type(intake.path, followLinks: false) !=
              FileSystemEntityType.directory ||
          await intake.resolveSymbolicLinks() != intake.path ||
          await FileSystemEntity.type(
            incoming.parent.path, followLinks: false,
          ) != FileSystemEntityType.directory ||
          await incoming.parent.resolveSymbolicLinks() != intake.path) {
        throw invalid;
      }
      final staged = File('${intake.path}/$name');
      if (await FileSystemEntity.type(staged.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await staged.resolveSymbolicLinks() != staged.path) {
        throw invalid;
      }
      return staged;
    } on FileSystemException {
      throw invalid;
    }
  }

  static bool get quickExternalPickerAvailable =>
      Platform.isAndroid || Platform.isLinux || Platform.isWindows ||
      Platform.isIOS || Platform.isMacOS;

  Future<QuickPlayFileLease?> pickQuickPlayFile() async {
    if (Platform.isAndroid) {
      final picked = await androidAudioSelection(channel);
      return picked == null ? null : quickPlayAndroidIntake(picked);
    }
    if (Platform.isIOS) {
      final picked = await channel.invokeMapMethod<String, String>('pickAudio');
      return picked == null ? null : quickPlayIOSIntake(picked);
    }
    if (Platform.isMacOS) {
      return withMacOSPickedAudio(
        (file, name) => quickPlayMacOSScopedFile(file, name),
      );
    }
    final picked = await desktopFileSelector().openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: 'Audio', extensions: pickerFormats.expand((format) => [format, format.toUpperCase()]).toList()),
      ],
    );
    if (picked == null) return null;
    return quickPlayDesktopFile(File(picked.path), picked.name);
  }

  Directory get _quickPlayIntake => Directory('${root.path}/quick-play-intake');

  // A prior process might be killed without running its Dart disposers. This
  // is called once at startup before any native picker opens.
  Future<void> recoverAbandonedQuickPlayFiles() async {
    final intake = _quickPlayIntake;
    try {
      if (await FileSystemEntity.type(intake.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        return;
      }
      await for (final entity in intake.list(followLinks: false)) {
        if (entity is File &&
            RegExp(r'^ocf-[^/]+\.(wav|flac|mp3|m4a|ogg)(\.cancel)?$')
                .hasMatch(entity.uri.pathSegments.last)) {
          try {
            await entity.delete();
          } on FileSystemException {
            // Read-only/corrupt cache entries must not block app startup.
          }
        }
      }
    } on FileSystemException {
      // Normal playback and the saved Library remain usable.
    }
  }

  // App-private intake follows the same containment check as Library import
  // but is not committed to Library storage or included in backup.
  Future<QuickPlayFileLease> quickPlayAndroidIntake(
    Map<String, String> picked, {
    Future<double> Function(String)? inspect,
  }) async {
    var staged = await _androidIntakeFile(picked);
    try {
      final title = picked['name'];
      if (title == null) throw const FormatException('Missing audio name.');
      final extension = _sourceExtension(title);
      if (extension != _sourceExtension(staged.path)) throw const FormatException('Audio type mismatch.');
      if (SelectedAudioDecode.formats.contains(extension)) {
        try {
          return await _quickPlayDecoded(staged, title, extension, inspect, privateSource: true);
        } finally {
          await _discardQuickPlayFile(staged);
        }
      }
      final intake = _quickPlayIntake;
      final type = await FileSystemEntity.type(intake.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        await intake.create();
      } else if (type != FileSystemEntityType.directory) {
        throw const FileSystemException('Quick Play storage is unavailable.');
      }
      // Rename the Android provider copy, never the original selected URI.
      final name = staged.uri.pathSegments.last;
      staged = await staged.rename('${intake.path}/$name');
      final audio = await _quickPlayInspect(staged, title, inspect);
      return QuickPlayFileLease._ownedFile(audio, staged);
    } catch (_) {
      try {
        await staged.delete();
      } on FileSystemException {
        // Preserve the original picker/inspection exception.
      }
      rethrow;
    }
  }

  // The iOS provider already returned an owned, bounded app-private copy.
  // Move it to the separate transient lease folder before ending intake scope.
  Future<QuickPlayFileLease?> quickPlayIOSIntake(
    Map<String, String> picked, {
    Future<double> Function(String)? inspect,
  }) => withIOSIntakeAudio(picked, (staged, title) async {
    final extension = _sourceExtension(title);
    if (SelectedAudioDecode.formats.contains(extension)) {
      return _quickPlayDecoded(staged, title, extension, inspect, privateSource: true);
    }
    final target = await _newQuickPlayFile(extension);
    try {
      // The temporary destination was exclusively created by us, and both
      // paths are in the same app-private root. Never rename a provider path.
      final moved = await staged.rename(target.path);
      final audio = await _quickPlayInspect(moved, title, inspect);
      return QuickPlayFileLease._ownedFile(audio, moved);
    } catch (_) {
      await _discardQuickPlayFile(target);
      rethrow;
    }
  });

  // macOS's picker security scope must outlive the bounded copy, not the
  // session. The managed Library is never changed by a Quick Play selection.
  Future<QuickPlayFileLease> quickPlayMacOSScopedFile(
    File source, String title, {Future<double> Function(String)? inspect}) =>
      _quickPlayOwnedCopy(source,title,inspect:inspect);

  /// Snapshot a selected provider receipt into the existing transient playback
  /// lifecycle before the remote connection closes. No second network transfer,
  /// provider identifier, URL, access key or password enters the Library.
  Future<QuickPlayFileLease> quickPlaySourceReceipt(SourceFile receipt,
      String title, MediaRole role, {Future<double> Function(String)? inspect,String? displayTitle,int? personalFocusLevel,bool personalDetailsEdited=false,void Function(SourcePreparationPhase)? onStage}) async {
    onStage?.call(SourcePreparationPhase.checking);
    if(!{MediaRole.signalBed,MediaRole.completeRecording,MediaRole.ambience}.contains(role)||
        receipt.bytes<=0||receipt.bytes>maxBytes||title.isEmpty||title.length>256||
        RegExp(r'[/\\:#\x00-\x1f]').hasMatch(title)) {
      throw const FormatException('Invalid selected audio receipt.');
    }
    final source=File(receipt.privatePath);
    if(await FileSystemEntity.type(source.path,followLinks:false)!=FileSystemEntityType.file||
        await source.length()!=receipt.bytes)throw const FormatException('The source transfer changed.');
    // Listener-requested local display title only. The provider path, access
    // link/key/password, item ID and revision never enter managed metadata.
    final chosen=(displayTitle??title).trim();
    if(chosen.isEmpty||chosen.length>256||RegExp(r'[/\\:#\x00-\x1f\x7f]').hasMatch(chosen)||
       (personalFocusLevel!=null&&(role!=MediaRole.signalBed||personalFocusLevel<1||personalFocusLevel>999)))throw const FormatException('Invalid personal audio details.');
    final extension=_sourceExtension(title);
    final codecName=chosen.toLowerCase().endsWith('.$extension')?chosen:'$chosen.$extension';
    final lease=await _quickPlayOwnedCopy(source,codecName,inspect:inspect,role:role,expectedBytes:receipt.bytes,rolePinned:true,sourceStage:onStage);
    final local=lease.audio;lease._audio=LocalAudio(local.sha256,local.extension,chosen,local.role,local.seconds,local.note,local.managedPath,local.origin,personalFocusLevel);
    lease._privateSource=true;
    lease._personalDetailsEdited=personalDetailsEdited||personalFocusLevel!=null;
    try {
      if(await source.length()!=receipt.bytes)throw const FormatException('The source transfer changed.');
      return lease;
    }catch(_){await lease.close();rethrow;}
  }

  Future<QuickPlayFileLease> _quickPlayOwnedCopy(
    File source, String title, {
    Future<double> Function(String)? inspect,
    MediaRole role = MediaRole.completeRecording,
    int? expectedBytes,
    bool rolePinned=false,
    void Function(SourcePreparationPhase)? sourceStage,
  }) async {
    final extension = _sourceExtension(title);
    if (SelectedAudioDecode.formats.contains(extension)) {
      return _quickPlayDecoded(source, title, extension, inspect, role:role,rolePinned:rolePinned,sourceStage:sourceStage);
    }
    sourceStage?.call(SourcePreparationPhase.copying);
    final target = await _newQuickPlayFile(extension);
    try {
      var bytes = 0;
      final writer = target.openWrite();
      try {
        await writer.addStream(source.openRead().map((chunk) {
          AudioImportOperation.current?.check();
          bytes += chunk.length;
          if (bytes > maxBytes) {
            throw const FileSystemException('Audio files must be at most 4 GiB.');
          }
          return chunk;
        }));
        await writer.flush();
      } finally {
        await writer.close();
      }
      if(expectedBytes!=null&&bytes!=expectedBytes)throw const FormatException('The source transfer changed.');
      sourceStage?.call(SourcePreparationPhase.checking);
      final audio = await _quickPlayInspect(target, title, inspect, role:role);
      return QuickPlayFileLease._ownedFile(audio, target,rolePinned:rolePinned);
    } catch (_) {
      await _discardQuickPlayFile(target);
      rethrow;
    }
  }

  Future<File> _newQuickPlayFile(String extension) async {
    final intake = _quickPlayIntake;
    final type = await FileSystemEntity.type(intake.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      await intake.create();
    } else if (type != FileSystemEntityType.directory) {
      throw const FileSystemException('Quick Play storage is unavailable.');
    }
    final canonical = await intake.resolveSymbolicLinks();
    final random = Random.secure();
    final token = List.generate(4, (_) =>
      random.nextInt(0x100000000).toRadixString(16).padLeft(8, '0')).join();
    final target = File('$canonical/ocf-$token.$extension');
    // No accidental overwrite, even on an unpredictable random collision.
    await target.create(exclusive: true);
    return target;
  }

  Future<void> _discardQuickPlayFile(File target) async {
    try {
      if (await FileSystemEntity.type(target.path, followLinks: false) ==
          FileSystemEntityType.file) await target.delete();
    } on FileSystemException { /* Retry on next cold startup. */ }
  }

  Future<QuickPlayFileLease> quickPlayDesktopFile(
    File file,
    String name, {
    Future<double> Function(String)? inspect,
  }) async {
    final extension = _sourceExtension(name);
    if (SelectedAudioDecode.formats.contains(extension)) {
      return _quickPlayDecoded(file, name, extension, inspect);
    }
    return QuickPlayFileLease.readOnly(
      await _quickPlayInspect(file, name, inspect),
      file.path,
    );
  }

  Future<({File file,NormalizedAudioReceipt receipt})> _decodeSelected(File original, String extension,
      {bool privateSource = false,bool hashOutput=false,void Function(SourcePreparationPhase)? sourceStage}) async {
    final operation=AudioImportOperation.current;
    operation?.check();
    final target = await _newQuickPlayFile('wav');
    File? stagedSource;
    try {
      // Desktop providers expose a read-only external path. Snapshot its
      // bytes privately so the structural validation and actual OS decode
      // inspect the same file, even if the original changes after selection.
      // Android/iOS already supplied an app-private bounded provider copy.
      if (!privateSource) {
        sourceStage?.call(SourcePreparationPhase.copying);
        stagedSource = await _newQuickPlayFile(extension);
        final writer = stagedSource.openWrite();
        var size = 0;
        try {
          await writer.addStream(original.openRead().map((chunk) {
            operation?.check();
            size += chunk.length;
            if (size > maxBytes) {
              throw const FileSystemException('Audio files must be at most 4 GiB.');
            }
            return chunk;
          }));
          await writer.flush();
        } finally {
          await writer.close();
        }
      }
      sourceStage?.call(SourcePreparationPhase.decoding);
      final receipt=await SelectedAudioDecode.toWav(stagedSource ?? original,target,extension,
        maxInputBytes:maxBytes,hashOutput:hashOutput,availableBytesOverride:availableDecodedBytesForTest);
      return (file:target,receipt:receipt);
    } catch (_) {
      await _discardQuickPlayFile(target);
      rethrow;
    } finally {
      if (stagedSource != null) await _discardQuickPlayFile(stagedSource);
    }
  }

  Future<QuickPlayFileLease> _quickPlayDecoded(File original, String name,
      String extension, Future<double> Function(String)? inspect,
      {bool privateSource = false,MediaRole role=MediaRole.completeRecording,bool rolePinned=false,void Function(SourcePreparationPhase)? sourceStage}) async {
    final target = await _decodeSelected(original, extension, privateSource: privateSource,sourceStage:sourceStage);
    try {
      sourceStage?.call(SourcePreparationPhase.checking);
      await target.receipt.verify(target.file);
      final duration=inspect==null?target.receipt.duration:await inspect(target.file.path);
      if(!duration.isFinite||duration<=0)throw const FormatException('Invalid normalized audio.');
      AudioImportOperation.current?.check();
      final audio=LocalAudio('', 'wav', name, role,duration);
      return QuickPlayFileLease._ownedFile(audio,target.file,rolePinned:rolePinned);
    } catch (_) {
      await _discardQuickPlayFile(target.file);
      rethrow;
    }
  }

  Future<LocalAudio> _quickPlayInspect(
    File file,
    String name,
    Future<double> Function(String)? inspect, {
    String? storedFormat,
    MediaRole role=MediaRole.completeRecording,
  }) async {
    final extension = storedFormat ?? _extension(name);
    final bytes = await file.length();
    if (bytes <= 0 || bytes > maxBytes) {
      throw const FileSystemException('The audio is empty or exceeds 4 GiB.');
    }
    final path = file.path;
    final duration = await (inspect?.call(path) ??
        _inspectAudioInBackground(path));
    if (!duration.isFinite || duration <= 0) {
      if (storedFormat != null) {
        throw const LibraryActionException(LibraryActionIssue.unsupportedEncoding,
          'This decoded audio is corrupt or uses an unsupported codec.');
      }
      throw const FormatException('This audio uses an unsupported encoding.');
    }
    // Empty digest is deliberate: this transient item is never a Library key.
    return LocalAudio('', extension, name, role, duration);
  }

  Future<LocalAudio?> pickAndImport(MediaRole role) => _withPickedSource(
    (file, name) {
      if (Platform.isAndroid || Platform.isIOS) {
        final extension = _sourceExtension(name);
        if (SelectedAudioDecode.formats.contains(extension)) {
          return _importDecoded(file, name, extension, role, privateSource: true);
        }
        return _commit(file, name, role);
      }
      return importFile(file, name, role);
    },
  );

  // Only an explicit managed import records a compressed-source content
  // identity. This is a disposable index, not another copy of the audio.
  // The actual managed media and its existing portable references remain
  // authoritative, so cache loss, deletion, or restore never loses audio.
  static const _normalizedCacheVersion = 1;
  Future<LocalAudio> _importDecoded(File source,String name,String extension,
      MediaRole role,{MediaOrigin? origin, bool privateSource=false,bool preserveTitle=false}) async {
    final operation=AudioImportOperation.current;
    File? snapshot;
    try {
      if(!privateSource) {
        snapshot=await _newQuickPlayFile(extension);
        final sink=snapshot.openWrite(); var size=0;
        try {
          await sink.addStream(source.openRead().map((chunk){
            operation?.check();size+=chunk.length;
            if(size>maxBytes)throw const FileSystemException('Audio files must be at most 4 GiB.');
            operation?.update(AudioImportStage.opening,size);
            return chunk;
          }));
        }finally{await sink.close();}
      }
      final selected=snapshot??source;
      final inputBytes=await selected.length();
      if(inputBytes<=0||inputBytes>maxBytes)throw const FormatException('Invalid selected audio size.');
      final sourcePath=selected.path;
      operation?.check(); operation?.update(AudioImportStage.validating);
      final originalHash=await _withAudioCancelMarker(operation,(marker)=>_hashAudioInBackground(sourcePath,marker));
      operation?.check();
      final index=Directory('${root.path}/selected-audio-cache');
      final entry=File('${index.path}/v$_normalizedCacheVersion-$extension-$originalHash.json');
      final indexType=await FileSystemEntity.type(index.path,followLinks:false);
      final cacheSafe=indexType==FileSystemEntityType.notFound||indexType==FileSystemEntityType.directory;
      final reused=cacheSafe?await _reuseNormalized(entry,role,origin,operation):null;
      if(reused!=null)return reused;
      final decoded=await _decodeSelected(selected,extension,privateSource:true,hashOutput:true);
      try {
        final item=await _commit(decoded.file,name,role,origin:origin,storedFormat:'wav',receipt:decoded.receipt,preserveTitle:preserveTitle);
        if(item.role!=role || item.origin!=origin) {
          throw const LibraryActionException(LibraryActionIssue.audioRoleMismatch,'An existing Library copy has a different audio role.');
        }
        try {
          // Index is not session data; never fail a completed import merely
          // because its disposable acceleration record cannot be written.
          if(cacheSafe)await index.create(recursive:true);
          if(cacheSafe&&await FileSystemEntity.type(index.path,followLinks:false)==FileSystemEntityType.directory&&await index.list().take(2048).length<2048) {
            final temp=await index.createTemp('.index-');
            try {
              final file=await File('${temp.path}/entry.json').writeAsString(jsonEncode({'key':item.key,'bytes':decoded.receipt.bytes,'rate':decoded.receipt.rate,'channels':decoded.receipt.channels,'frames':decoded.receipt.frames}),flush:true);
              await file.rename(entry.path);
            }finally{await temp.delete(recursive:true);}
          }
        } on FileSystemException {/* Optional cache. */}
        return item;
      }finally{await _discardQuickPlayFile(decoded.file);}
    }finally{if(snapshot!=null)await _discardQuickPlayFile(snapshot);}
  }

  Future<T> _withAudioCancelMarker<T>(AudioImportOperation? operation,Future<T> Function(String?) action) async {
    if(operation==null)return action(null);
    operation.check();
    final owned=await _newQuickPlayFile('wav');
    final marker=File('${owned.path}.cancel');
    try {
      operation.setCancelMarker(marker);
      return await action(marker.path);
    }finally{
      operation.setCancelMarker(null);
      await _discardQuickPlayFile(marker);
      await _discardQuickPlayFile(owned);
    }
  }

  Future<LocalAudio?> _reuseNormalized(File index,MediaRole role,MediaOrigin? origin,AudioImportOperation? operation) async {
    if(await FileSystemEntity.type(index.path,followLinks:false)!=FileSystemEntityType.file)return null;
    try {
      if(await index.length()>4096)return null;
      final record=jsonDecode(await index.readAsString());
      if(record is! Map<String,dynamic> || record['key'] is! String ||
          !RegExp(r'^[a-f0-9]{64}\.wav$').hasMatch(record['key'] as String)) return null;
      final key=record['key'] as String;
      final item=(await list()).where((item)=>item.key==key&&isStandalone(item)).firstOrNull;
      if(item==null)return null;
      if(item.role!=role || item.origin!=origin)throw const LibraryActionException(LibraryActionIssue.audioRoleMismatch,'An existing Library copy has a different audio role.');
      operation?.check(); operation?.update(AudioImportStage.verifying);
      final path=pathOf(item);
      if(await FileSystemEntity.type(path,followLinks:false)!=FileSystemEntityType.file)return null;
      final receipt=await _withAudioCancelMarker(operation,(marker)=>NormalizedAudioReceipt.readInBackground(path,hash:true,cancelPath:marker));
      operation?.check();
      if(receipt.sha!=item.sha256 || receipt.bytes!=record['bytes'] ||
          receipt.rate!=record['rate'] || receipt.channels!=record['channels'] ||
          receipt.frames!=record['frames'])return null;
      await receipt.verify(File(path));
      return item;
    } on AudioImportCancelled {rethrow;}
      on LibraryActionException {rethrow;}
      on FormatException {return null;}
      on FileSystemException {return null;}
  }

  Future<LocalAudio> importFile(
    File original,
    String name,
    MediaRole role, {
    MediaOrigin? origin, bool preserveTitle=false,
  }) async {
    final extension = _sourceExtension(name);
    if (SelectedAudioDecode.formats.contains(extension)) {
      return _importDecoded(original, name, extension, role, origin: origin,preserveTitle:preserveTitle);
    }
    return _importPreparedFile(original,name,extension,role,origin:origin,preserveTitle:preserveTitle);
  }

  /// Explicitly persist an already decoded temporary Quick Play lease. Its
  /// display title can still end in .m4a/.ogg while its validated bytes are
  /// PCM WAV. Never decode these bytes a second time based on the title.
  Future<LocalAudio> importQuickPlayLease(QuickPlayFileLease lease,MediaRole role) async {
    final extension = lease.audio.extension;
    if (lease._cleanup != null || !formats.contains(extension)) {
      throw const LibraryActionException(LibraryActionIssue.unsupportedEncoding,
        'The selected audio lease is no longer available.');
    }
    var saved=await _importPreparedFile(File(lease.path),lease.audio.title,extension,role,
      restrictedSource:lease._privateSource,personalFocusLevel:lease.audio.personalFocusLevel);
    if(lease._privateSource&&lease._personalDetailsEdited&&saved.role==role&&
        (saved.personalFocusLevel!=lease.audio.personalFocusLevel||saved.title!=lease.audio.title)){
      // Duplicate bytes retain their key/role. An explicit local edit made
      // during Sources selection must survive Keep and Save Favorite too.
      saved=await updatePersonalDetails(saved,lease.audio.title,lease.audio.personalFocusLevel);
    }
    return saved;
  }

  /// Extract only from an owned, verified standalone local file. The caller
  /// never associates this newly derived byte identity with a full remote revision.
  Future<LocalAudio> importPrivateSourceExcerpt({
    QuickPlayFileLease? lease, LocalAudio? source, required SourceTrimRange range,
    required String title, required MediaRole role, int? personalFocusLevel,
    void Function(SourcePreparationPhase)? onStage,
  }) async {
    if ((lease == null) == (source == null) ||
        (lease != null && (!lease._privateSource || lease._cleanup != null || lease.audio.role != role)) ||
        (source != null && (!isStandalone(source) || source.role != role))) {
      throw const SourceException(SourceFailure.closed);
    }
    final input = File(lease?.path ?? pathOf(source!));
    final seconds = lease?.audio.seconds ?? source!.seconds;
    if (!range.fits(seconds)) throw const SourceException(SourceFailure.invalidTrimRange);
    if (await FileSystemEntity.type(input.path, followLinks:false) != FileSystemEntityType.file) {
      throw const SourceException(SourceFailure.changed);
    }
    var format=range.preferFlac?'flac':'wav';
    var target=await _newQuickPlayFile(format);
    try {
      if(range.preferFlac){
        onStage?.call(SourcePreparationPhase.trimming);
        if(!await NativeEngine.extractSourceFlac(input.path,target.path,range.start,range.end)){
          await _discardQuickPlayFile(target);
          format='wav';target=await _newQuickPlayFile(format);
        }
      }
      if(format=='wav'){
        onStage?.call(SourcePreparationPhase.trimmingWav);
        await NativeEngine.extractClipInBackground(input.path,target.path,range.start,range.end);
      }
      final measured = await _inspectAudioInBackground(target.path);
      if ((measured - (range.end-range.start)).abs() > 0.002 || !measured.isFinite) {
        throw const SourceException(SourceFailure.trimFailed);
      }
      onStage?.call(SourcePreparationPhase.saving);
      // If the supplied title is a filename, label the newly encoded excerpt
      // with its actual format. Personal names without an audio suffix remain
      // untouched, and existing saved items are never silently renamed.
      final suffix=RegExp(r'\.(wav|flac|mp3|m4a|ogg)$',caseSensitive:false);
      final excerptTitle=title.replaceFirst(suffix,'.$format');
      return await _commit(target,excerptTitle,role,storedFormat:format,origin:MediaOrigin.excerpt,
        restrictedSource:true,personalFocusLevel:personalFocusLevel);
    } on SourceException { rethrow; } catch (_) {
      throw const SourceException(SourceFailure.trimFailed);
    } finally {
      await _discardQuickPlayFile(target);
    }
  }

  Future<LocalAudio> _importPreparedFile(File original,String name,
      String extension,MediaRole role,{MediaOrigin? origin,bool restrictedSource=false,int? personalFocusLevel,bool preserveTitle=false}) async {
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
      return await _commit(stage, name, role, origin: origin, storedFormat: extension,
        restrictedSource:restrictedSource,personalFocusLevel:personalFocusLevel,preserveTitle:preserveTitle);
    } finally {
      await temp.delete(recursive: true);
    }
  }

  static String _sourceExtension(String name) {
    final extension = name.split('.').last.toLowerCase();
    if (!name.contains('.') || !pickerFormats.contains(extension)) {
      throw const LibraryActionException(LibraryActionIssue.chooseFormat,
        'Choose a WAV, FLAC, MP3 or M4A file.');
    }
    return extension;
  }

  static String _extension(String name) {
    final extension = name.split('.').last.toLowerCase();
    if (!formats.contains(extension) || !name.contains('.')) {
      throw const LibraryActionException(LibraryActionIssue.chooseFormat, 'Choose a WAV, FLAC, or MP3 file.');
    }
    return extension;
  }

  Future<LocalAudio> saveRecording(
    File staged,
    String title,
    MediaRole role,
    String? note, {
    bool preserveDraft = false,
    MediaOrigin? origin,
    bool preferFlac=true,
  }) {
    final draftRoot = '${root.path}/recording-drafts/';
    if (!staged.absolute.uri.toString().startsWith(
          Directory(draftRoot).absolute.uri.toString(),
        ) ||
        !staged.path.endsWith('.wav')) {
      throw const FileSystemException('The recording is not in app storage.');
    }
    return PortableStoreAccess.write(root,()async{
      if(await FileSystemEntity.type(staged.path,followLinks:false)!=FileSystemEntityType.file)
        throw const FileSystemException('The recording is unavailable.');
      File? encoded;
      if(preferFlac&&{MediaRole.narration,MediaRole.affirmation}.contains(role)){
        // Encoding failure or unavailable precision must leave the original
        // draft intact. A verified, smaller FLAC is optional until commit.
        try{encoded=await _verifiedRecordingFlac(staged);}catch(_){/* Preserve WAV fallback. */}
      }
      if(encoded!=null){
        try{return await _commitOwned(encoded,'$title.flac',role,note:note,origin:origin,storedFormat:'flac');}
        finally{await _discardQuickPlayFile(encoded);}
      }
      return _commitOwned(staged,'$title.wav',role,note:note,preserveSource:preserveDraft,origin:origin);
    });
  }

  /// Own temporary FLAC until the caller commits it. Never overwrites the WAV.
  /// Native encoder checks the complete decoded waveform and original geometry.
  /// A larger (or unsupported) FLAC is not a space-saving replacement.
  Future<File?> _verifiedRecordingFlac(File original)async{
    final available=availableRecordingFlacBytesForTest;
    if(available!=null&&available<await original.length()+1024*1024)return null;
    final target=await _newQuickPlayFile('flac');
    bool retained=false;
    try{
      if(!await NativeEngine.encodeRecordingFlac(original.path,target.path))return null;
      final bytes=await target.length();
      if(bytes<=0||bytes>=await original.length())return null;
      retained=true;return target;
    }finally{if(!retained)await _discardQuickPlayFile(target);}
  }

  /// Explicit non-destructive conversion of an existing personal voice WAV.
  /// Existing accepted-take, mix, favorite, session, backup and export keys are
  /// deliberately never rewritten. The copy is a new independent local asset.
  Future<LocalAudio> saveRecordingFlacCopy(LocalAudio audio,String name)=>
    PortableStoreAccess.write(root,()async{
      if(!isStandalone(audio)||audio.extension!='wav'||!{MediaRole.narration,MediaRole.affirmation}.contains(audio.role))
        throw const FormatException('Choose a standalone WAV voice recording.');
      final current=await readStandaloneByKey(audio.key);
      if(current==null||current.role!=audio.role)throw const FormatException('The recording changed.');
      final original=File(pathOf(current));
      if(await _hashAudioInBackground(original.path)!=current.sha256)
        throw const FormatException('The recording changed.');
      final encoded=await _verifiedRecordingFlac(original);
      if(encoded==null)throw const FormatException('A smaller lossless FLAC copy is not available.');
      try{
        if(await _hashAudioInBackground(original.path)!=current.sha256)
          throw const FormatException('The recording changed.');
        final restricted=(await PrivateSourceAssets.read(root)).contains(current.key);
        final saved=await _commitOwned(encoded,name,current.role,note:current.note,
          origin:current.origin,storedFormat:'flac',restrictedSource:restricted);
        if(saved.role!=current.role||saved.origin!=current.origin||saved.note!=current.note)throw const FormatException('An existing copy has different metadata.');
        return saved;
      }finally{await _discardQuickPlayFile(encoded);}
    });

  Future<LocalAudio> _commit(
    File staged,
    String name,
    MediaRole role, {
    String? note,
    bool preserveSource = false,
    MediaOrigin? origin,
    String? storedFormat,
    NormalizedAudioReceipt? receipt,
    bool restrictedSource = false,
    int? personalFocusLevel, bool preserveTitle=false,
  }) => PortableStoreAccess.write(
    root,
    () => _commitOwned(
      staged,
      name,
      role,
      note: note,
      preserveSource: preserveSource,
      origin: origin,
      storedFormat: storedFormat,
      receipt: receipt,
      restrictedSource: restrictedSource,
      personalFocusLevel:personalFocusLevel,preserveTitle:preserveTitle,
    ),
  );

  Future<LocalAudio> _commitOwned(
    File staged,
    String name,
    MediaRole role, {
    String? note,
    bool preserveSource = false,
    MediaOrigin? origin,
    String? storedFormat,
    NormalizedAudioReceipt? receipt,
    bool restrictedSource = false,
    int? personalFocusLevel,bool preserveTitle=false,
  }) async {
    final operation=AudioImportOperation.current;
    operation?.check();
    final extension = storedFormat ?? _extension(name);
    final bytes = await staged.length();
    if (bytes <= 0 || bytes > maxBytes)
      throw const FileSystemException('The audio is empty or exceeds 4 GiB.');
    final stagePath = staged.path;
    await receipt?.verify(staged);
    final duration=receipt?.duration??await _inspectAudioInBackground(stagePath);
    if (!duration.isFinite || duration <= 0) {
      throw const LibraryActionException(LibraryActionIssue.unsupportedEncoding, 'This audio is corrupt or uses an unsupported encoding.');
    }
    operation?.check();
    operation?.update(AudioImportStage.verifying);
    final hash=receipt?.sha??await _withAudioCancelMarker<String>(operation,(marker)=>_hashAudioInBackground(stagePath,marker));
    operation?.check();
    operation?.update(AudioImportStage.saving);
    final title = name.length <= 256 ? name : name.substring(0, 256);
    if(personalFocusLevel!=null&&(role!=MediaRole.signalBed||personalFocusLevel<1||personalFocusLevel>999))throw const FormatException('Invalid personal Focus level.');
    var audio = LocalAudio(
      hash,
      extension,
      title,
      role,
      duration,
      note,
      null,
      origin,
      personalFocusLevel,
    );
    final media = await Directory('${root.path}/media').create(recursive: true);
    final file = File(pathOf(audio));
    final record = File('${file.path}.json');
    // A listener's expressly saved local audio has the same portability
    // regardless of how it arrived. Existing byte and role checks remain;
    // sensitive provider details never enter the managed LocalAudio.
    if (await file.exists()) {
      if (await file.length() != bytes ||
          await _withAudioCancelMarker(operation,(marker)=>_hashAudioInBackground(file.path,marker)) != hash) {
        throw const LibraryActionException(LibraryActionIssue.localCopyChanged, 'The local copy has changed. It was not overwritten.');
      }
    }
    if (await record.exists() && await file.exists()) {
      // An existing managed copy keeps its title and role.
      return LocalAudio.fromJson(
        jsonDecode(await record.readAsString()) as Map<String, Object?>,
      );
    }
    if(!preserveTitle&&origin!=MediaOrigin.templateTake){
      final unique=await _uniqueLocalTitle(title,audio.key);
      if(unique!=title)audio=LocalAudio(hash,extension,unique,role,duration,note,null,origin,personalFocusLevel);
    }
    operation?.check();
    if (restrictedSource) await PrivateSourceAssets.mark(root, audio.key);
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

Future<String> _hashAudioFile(String path,String? marker) async {
  var next=DateTime.fromMillisecondsSinceEpoch(0);
  return (await sha256.bind(File(path).openRead().map((chunk){
    final now=DateTime.now();
    if(marker!=null&&!now.isBefore(next)){
      next=now.add(const Duration(milliseconds:100));
      if(File(marker).existsSync())throw const AudioImportCancelled();
    }
    return chunk;
  })).first).toString();
}

// Keep worker closures in helper scopes with only primitive sendable values;
// otherwise Dart can capture the caller's live Widget/ChangeNotifier context.
Future<String> _hashAudioInBackground(String path,[String? marker]) =>
    Isolate.run<String>(()=>_hashAudioFile(path,marker));
Future<double> _inspectAudioInBackground(String path) =>
    Isolate.run<double>(()=>NativeEngine.fileDuration(path,inspect:true));
