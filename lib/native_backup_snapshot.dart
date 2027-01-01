// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'native_backup_archive.dart';
import 'native_backup_inventory.dart';
import 'native_backup_selection.dart';
import 'personal_takes.dart';
import 'reminder_backup_payload.dart';
import 'portable_store_access.dart';
import 'session_pack.dart';
import 'quick_play_favorites.dart';
import 'audio_sources/source_backup_payload.dart';

/// Capture portable data while the managed root is exclusively leased.
/// File checks also reject concurrent changes made outside the app lease.
final class NativeBackupSnapshot {
  static final _packId = RegExp(r'^[a-f0-9]{64}$');
  static Never _changed() => throw const FormatException(
    'Saved data changed or could not be read. Try the backup again.',
  );

  static Future<({Directory stage, NativeBackupInventory inventory})> capture({
    required Directory source,
    required Directory workParent,
    bool Function()? cancelled,
    Set<BackupCategory>? categories,
    int? maxStagedBytes,
    Future<ReminderBackupPayload?> Function()? captureReminders,
    Future<List<int>?> Function()? captureSources,
    NativeBackupByteProgress? onProgress,
  }) {
    final selected = selectsFullPortableBackup(categories)
        ? null
        : Set<BackupCategory>.unmodifiable(categories!);
    if (selected?.isEmpty ?? false) {
      throw ArgumentError('Select at least one backup category.');
    }
    return PortableStoreAccess.exclusive(
      source,
      () => _capture(
        source,
        workParent,
        cancelled,
        selected,
        maxStagedBytes,
        captureReminders,
        captureSources,
        onProgress,
      ),
    );
  }

  static Future<({Directory stage, NativeBackupInventory inventory})> _capture(
    Directory source,
    Directory workParent,
    bool Function()? cancelled,
    Set<BackupCategory>? selected,
    int? maxStagedBytes,
    Future<ReminderBackupPayload?> Function()? captureReminders,
    Future<List<int>?> Function()? captureSources,
    NativeBackupByteProgress? onProgress,
  ) async {
    void checkCancel() {
      if (cancelled?.call() ?? false) throw const NativeBackupCancelled();
    }

    checkCancel();
    final available = await _inventory(source, checkCancel);
    // A previously imported setup is not active. Android exports the current
    // rules instead of silently copying a pending import into the next backup.
    final reminderPath = ReminderBackupPayload.archivePath;
    final canIncludeReminders =
        selected == null || selected.contains(BackupCategory.reminders);
    final reminderBytes = captureReminders != null && canIncludeReminders
        ? (await captureReminders())?.encode()
        : null;
    // Capture explicitly selected sources as an authenticated encrypted
    // envelope. A pending restore file is never recaptured automatically.
    final sourcesPath = SourceBackupPayload.archivePath;
    final rawSources = captureSources != null &&
        (selected == null || selected.contains(BackupCategory.settings))
        ? await captureSources() : null;
    final sourceBytes = rawSources == null ? null : SourceBackupPayload.validate(rawSources);
    checkCancel();
    final before = <String, FileStat>{};
    final sessionMedia = <String>{};
    final voiceMedia = <String>{};
    const takeIndex = 'personal-accepted-takes.json';
    const websiteLibrary = 'website-library.json';

    Future<String> boundedMetadata(String path) async {
      checkCancel();
      final file = File('${source.path}/$path');
      final stat = await _regularFile(file);
      final limit = NativeBackupInventory.maxFileSize(path)!;
      if (stat.size > limit) _tooLarge();
      before[path] = stat;
      final input = await file.open();
      try {
        final bytes = await input.read(stat.size + 1);
        if (bytes.length != stat.size ||
            !_same(stat, await _regularFile(file))) {
          _changed();
        }
        return utf8.decode(bytes);
      } finally {
        await input.close();
      }
    }

    if (selected?.contains(BackupCategory.voice) == true &&
        available.contains(takeIndex)) {
      // PersonalTakeIndex supplies the same strict dependency interpretation
      // as restore. Its own parser limits the file and rejects invalid rows.
      final file = File('${source.path}/$takeIndex');
      final stat = await _regularFile(file);
      if (stat.size > NativeBackupInventory.maxFileSize(takeIndex)!)
        _tooLarge();
      before[takeIndex] = stat;
      voiceMedia.addAll((await PersonalTakeIndex(source).read()).values);
    }
    if (selected?.contains(BackupCategory.sessions) == true) {
      if (available.contains(websiteLibrary)) {
        final data = jsonDecode(await boundedMetadata(websiteLibrary));
        if (data is! Map<String, Object?>) _changed();
        for (final favorite in nativeQuickPlayFavorites(data)) {
          sessionMedia.addAll(favorite.mediaKeys);
        }
      }
      for (final path in available) {
        if (!path.startsWith('session-packs/') ||
            !path.endsWith('/session.json'))
          continue;
        final data = jsonDecode(await boundedMetadata(path));
        if (data is! Map<String, Object?>) _changed();
        final recipe = PackRecipe.decode(data);
        sessionMedia.addAll(
          recipe.media
              .map((item) => item.key)
              .where((key) => !recipe.included.contains(key)),
        );
      }
    }
    final files =
        selected == null
              ? available.toList()
              : selectNativeBackupPaths(
                  available.toSet(),
                  selected,
                  sessionMedia: sessionMedia,
                  voiceMedia: voiceMedia,
                ).toList()
          ..sort();
    if (captureReminders != null) files.remove(reminderPath);
    List<int>? projectedLibrary;
    if (selected != null && files.contains(websiteLibrary)) {
      final library = jsonDecode(await boundedMetadata(websiteLibrary));
      if (library is! Map<String, Object?>) _changed();
      projectedLibrary = utf8.encode(
        jsonEncode(selectBackupLibrary(library, selected)),
      );
    }
    if ((reminderBytes?.length ?? 0) > ReminderBackupPayload.maxBytes) _tooLarge();
    var total = (reminderBytes?.length ?? 0) + (sourceBytes?.length ?? 0);
    for (final path in files) {
      checkCancel();
      final stat = await _regularFile(File('${source.path}/$path'));
      final planned = before[path];
      if (planned != null && !_same(planned, stat)) _changed();
      before[path] = stat;
      final copySize =
          (path == websiteLibrary ? projectedLibrary?.length : null) ??
          stat.size;
      if (copySize > NativeBackupInventory.maxFileSize(path)!) _tooLarge();
      total += copySize;
      if (total > NativeBackupInventory.maxPayloadBytes) _tooLarge();
    }
    if (maxStagedBytes != null && total > maxStagedBytes) {
      throw const FormatException(
        'The selected backup files exceed the staging limit.',
      );
    }
    var totalCopied = 0;
    onProgress?.call(totalCopied, total);
    checkCancel();
    final stage = await workParent.createTemp('ocf-backup-snapshot-');
    try {
      final rows = <Map<String, Object>>[];
      for (final path in files) {
        checkCancel();
        final from = File('${source.path}/$path');
        final stat = before[path]!;
        if (!_same(stat, await _regularFile(from))) _changed();
        final projected = path == websiteLibrary ? projectedLibrary : null;
        final copySize = projected?.length ?? stat.size;
        final target = File('${stage.path}/$path');
        await target.parent.create(recursive: true);
        final output = await target.open(mode: FileMode.writeOnly);
        final checksum = _SnapshotDigest();
        final digest = sha256.startChunkedConversion(checksum);
        var copied = 0;
        try {
          final chunks = projected == null
              ? from.openRead()
              : Stream.value(projected);
          await for (final chunk in chunks) {
            checkCancel();
            copied += chunk.length;
            if (copied > copySize) _changed();
            digest.add(chunk);
            await output.writeFrom(chunk);
            totalCopied += chunk.length;
            onProgress?.call(totalCopied, total);
          }
          digest.close();
          // This private stage is never a recoverable or published artifact.
          // A successful close makes it readable by the archive writer;
          // durability and readback are checked on the completed archive.
        } finally {
          await output.close();
        }
        if (copied != copySize || !_same(stat, await _regularFile(from))) {
          _changed();
        }
        rows.add({
          'path': path,
          'bytes': copied,
          'sha256': checksum.value.toString(),
        });
      }
      if (reminderBytes != null) {
        checkCancel();
        await File('${stage.path}/$reminderPath').writeAsBytes(reminderBytes);
        totalCopied += reminderBytes.length;
        onProgress?.call(totalCopied, total);
        rows.add({
          'path': reminderPath,
          'bytes': reminderBytes.length,
          'sha256': sha256.convert(reminderBytes).toString(),
        });
      }
      if (sourceBytes != null) {
        checkCancel();
        await File('${stage.path}/$sourcesPath').writeAsBytes(sourceBytes);
        totalCopied += sourceBytes.length;
        onProgress?.call(totalCopied, total);
        rows.add({'path':sourcesPath,'bytes':sourceBytes.length,
          'sha256':sha256.convert(sourceBytes).toString()});
      }
      final after = await _inventory(source, checkCancel);
      if (after.length != available.length) _changed();
      for (var i = 0; i < available.length; i++) {
        if (available[i] != after[i]) _changed();
      }
      for (var i = 0; i < files.length; i++) {
        checkCancel();
        final path = files[i];
        if (!_same(
          before[path]!,
          await _regularFile(File('${source.path}/$path')),
        )) {
          _changed();
        }
      }
      final inventory = NativeBackupInventory.decode(
        utf8.encode(
          jsonEncode({
            'format': 'ocf-native-backup',
            'version': 1,
            'files': rows,
          }),
        ),
      );
      return (stage: stage, inventory: inventory);
    } catch (_) {
      await stage.delete(recursive: true);
      rethrow;
    }
  }

  static Never _tooLarge() =>
      throw const FormatException('Saved data exceeds the backup size limit.');

  static bool _same(FileStat a, FileStat b) =>
      a.size == b.size && a.modified == b.modified && a.changed == b.changed;

  static Future<FileStat> _regularFile(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file)
      _changed();
    final stat = await file.stat();
    if (stat.type != FileSystemEntityType.file) _changed();
    return stat;
  }

  static Future<List<String>> _inventory(
    Directory root,
    void Function() check,
  ) async {
    final paths = <String>[];
    String name(FileSystemEntity item) =>
        item.uri.pathSegments.where((part) => part.isNotEmpty).last;

    void add(String path, FileSystemEntity item) {
      if (path == SourceBackupPayload.archivePath || NativeBackupInventory.maxFileSize(path) == null) return;
      // Explicitly saved managed audio is portable, including source audio.
      // Only the strict inventory allowlist decides which files are portable;
      // source links, keys, passwords, cached names and local provenance
      // markers remain excluded.
      if (item is! File) _changed();
      paths.add(path);
      if (paths.length > NativeBackupInventory.maxEntries) {
        throw const FormatException('Too many files for one backup.');
      }
    }

    Future<void> scanFiles(String path) async {
      final directory = Directory('${root.path}/$path');
      final type = await FileSystemEntity.type(
        directory.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.notFound) return;
      if (type != FileSystemEntityType.directory) _changed();
      await for (final item in directory.list(followLinks: false)) {
        check();
        add('$path/${name(item)}', item);
      }
    }

    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory)
      _changed();
    await for (final item in root.list(followLinks: false)) {
      check();
      add(name(item), item);
    }
    await scanFiles('media');
    await scanFiles('smart-play-settings');
    final packs = Directory('${root.path}/session-packs');
    final kind = await FileSystemEntity.type(packs.path, followLinks: false);
    if (kind != FileSystemEntityType.notFound) {
      if (kind != FileSystemEntityType.directory) _changed();
      await for (final pack in packs.list(followLinks: false)) {
        check();
        final id = name(pack);
        if (!_packId.hasMatch(id)) continue;
        if (pack is! Directory) _changed();
        final prefix = 'session-packs/$id';
        await scanFiles(prefix);
        await scanFiles('$prefix/artwork');
        await scanFiles('$prefix/media');
      }
    }
    return paths..sort();
  }
}

final class _SnapshotDigest implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
