// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'reminder_backup_payload.dart';
import 'audio_sources/source_backup_payload.dart';

/// The integrity inventory of native backup v1. This is distinct from a
/// Session ZIP and a website backup, and does not authorize any restore.
final class NativeBackupInventory {
  NativeBackupInventory._(this.entries);
  static const maxIndexBytes = 2 * 1024 * 1024;
  static const maxEntries = 8192;
  static const maxPayloadBytes = 32 * 1024 * 1024 * 1024;
  static const _metadata = 1024 * 1024;
  static const _audio = 4 * 1024 * 1024 * 1024;
  static final _digest = RegExp(r'^[a-f0-9]{64}$');
  static final _managed = RegExp(
    r'^media/([a-f0-9]{64})\.(wav|flac|mp3)(\.json)?$',
  );
  static final _pack = RegExp(r'^session-packs/[a-f0-9]{64}/(.*)$');
  static final _smart = RegExp(
    r'^smart-play-settings/(?:asset-[a-f0-9]{64}|default-v1)\.json$',
  );

  final Map<String, ({int size, String hash})> entries;

  /// Excludes caches, scratch/drafts being recorded, locks, device-local path
  /// preferences, credentials and host settings by allowing known files only.
  static int? maxFileSize(String path) {
    const roots = <String, int>{
      ReminderBackupPayload.archivePath: ReminderBackupPayload.maxBytes,
      SourceBackupPayload.archivePath: SourceBackupPayload.maxBytes,
      'appearance-v1.txt': 16,
      'welcome-v1-dismissed': 16,
      'saved-mix.json': 16384,
      'session-timeline.json': 16 * _metadata,
      'personal-accepted-takes.json': _metadata,
      'website-library.json': 4 * _metadata,
    };
    if (roots.containsKey(path)) return roots[path];
    if (_smart.hasMatch(path)) return 8192;
    final pack = _pack.firstMatch(path);
    final relative = pack?.group(1) ?? path;
    if (pack != null && relative == 'session.json') return 128 * 1024;
    if (pack != null && relative == 'artwork/cover.png') return 2 * _metadata;
    final media = _managed.firstMatch(relative);
    return media == null ? null : (media.group(3) == null ? _audio : 16384);
  }

  static Never _invalid() => throw const FormatException(
    'Invalid or unsupported OCF backup inventory.',
  );

  static NativeBackupInventory decode(List<int> bytes) {
    if (bytes.isEmpty || bytes.length > maxIndexBytes) _invalid();
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, Object?> ||
        data.length != 3 ||
        data['format'] != 'ocf-native-backup' ||
        data['version'] is! int ||
        data['version'] != 1) {
      _invalid();
    }
    final rows = data['files'];
    if (rows is! List<Object?> || rows.length > maxEntries) _invalid();
    final entries = <String, ({int size, String hash})>{};
    var total = 0;
    for (final row in rows) {
      if (row is! Map<String, Object?> || row.length != 3) _invalid();
      final path = row['path'];
      final hash = row['sha256'];
      final size = row['bytes'];
      if (path is! String || hash is! String || size is! int) _invalid();
      final cap = maxFileSize(path);
      if (cap == null ||
          size < (path == 'welcome-v1-dismissed' ? 0 : 1) ||
          size > cap ||
          !_digest.hasMatch(hash) ||
          entries.containsKey(path)) {
        _invalid();
      }
      final relative = _pack.firstMatch(path)?.group(1) ?? path;
      final media = _managed.firstMatch(relative);
      if (media != null && media.group(3) == null && media.group(1) != hash) {
        _invalid();
      }
      total += size;
      if (total > maxPayloadBytes) _invalid();
      entries[path] = (size: size, hash: hash);
    }
    for (final path in entries.keys) {
      final pack = _pack.firstMatch(path);
      if (pack != null &&
          !entries.containsKey(
            '${path.split('/').take(2).join('/')}/session.json',
          )) {
        _invalid();
      }
      final media = _managed.firstMatch(pack?.group(1) ?? path);
      if (media == null) continue;
      final partner = media.group(3) == null
          ? '$path.json'
          : path.substring(0, path.length - 5);
      if (!entries.containsKey(partner)) _invalid();
    }
    return NativeBackupInventory._(Map.unmodifiable(entries));
  }

  /// Validate a subset against the same inventory limits and companion-file
  /// rules as a full archive. Unknown paths never become extraction targets.
  NativeBackupInventory selectPaths(Set<String> paths) {
    if (!entries.keys.toSet().containsAll(paths)) _invalid();
    return decode(
      utf8.encode(
        jsonEncode({
          'format': 'ocf-native-backup',
          'version': 1,
          'files': [
            for (final row in entries.entries)
              if (paths.contains(row.key))
                {
                  'path': row.key,
                  'bytes': row.value.size,
                  'sha256': row.value.hash,
                },
          ],
        }),
      ),
    );
  }

  /// Check the exact list from the archive reader before extracting files.
  /// [paths] is iteration-order independent but may not contain duplicates.
  void requireExactPayload(Iterable<String> paths) {
    final seen = <String>{};
    for (final path in paths) {
      if (!entries.containsKey(path) || !seen.add(path)) _invalid();
    }
    if (seen.length != entries.length) _invalid();
  }

  /// Stream-verifies the already extracted files without opening a target
  /// library. A caller must use an exclusively owned private stage and check
  /// requireExactPayload before extraction. This verifies bytes, not recipes.
  Future<void> verifyStage(
    Directory stage, {
    void Function()? checkCancelled,
  }) => _checkStage(stage, hash: true, checkCancelled: checkCancelled);

  /// Validate regular-file layout and sizes when a caller will verify hashes
  /// while transferring each payload. Does not verify audio or file bytes.
  Future<void> verifyStageLayout(Directory stage) =>
      _checkStage(stage, hash: false);

  Future<void> _checkStage(
    Directory stage, {
    required bool hash,
    void Function()? checkCancelled,
  }) async {
    checkCancelled?.call();
    final directories = <String>{};
    Future<void> requireDir(String path) async {
      if (!directories.add(path)) return;
      if (await FileSystemEntity.type(path, followLinks: false) !=
          FileSystemEntityType.directory)
        _invalid();
    }

    await requireDir(stage.path);
    for (final item in entries.entries) {
      checkCancelled?.call();
      final parts = item.key.split('/');
      var parent = stage.path;
      for (final part in parts.take(parts.length - 1)) {
        parent = '$parent/$part';
        await requireDir(parent);
      }
      final file = File('$parent/${parts.last}');
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await file.length() != item.value.size ||
          (hash &&
              (await sha256
                          .bind(
                            file.openRead().map((chunk) {
                              checkCancelled?.call();
                              return chunk;
                            }),
                          )
                          .first)
                      .toString() !=
                  item.value.hash)) {
        _invalid();
      }
    }
    checkCancelled?.call();
  }
}
