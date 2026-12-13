// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'portable_store_access.dart';
import 'session_zip.dart';

/// A root-local metadata change. A directory image is restricted to a
/// locally-owned session recipe and its optional cover, never audio bytes.
typedef SwapImage = Map<String, Uint8List>;
typedef SwapChange = ({String path, SwapImage? before, SwapImage? after});

class AudioSwapJournal {
  AudioSwapJournal(this.root);
  final Directory root;
  Directory get _work => Directory('${root.path}/.audio-swap-v1');

  static final _pack = RegExp(r'^session-packs/[a-f0-9]{64}$');
  static final _sha256 = RegExp(r'^[a-f0-9]{64}$');
  static const _files = {
    'saved-mix.json': 16384,
    'session-timeline.json': 4 * 1024 * 1024,
    'website-library.json': 4 * 1024 * 1024,
  };

  static bool _allowed(String path) =>
      _files.containsKey(path) || _pack.hasMatch(path);
  static Never _unsafe() => throw const FormatException(
    'The reviewed replacement could not be applied safely.',
  );

  static Future<void> recoverStartup(Directory root) =>
      PortableStoreAccess.exclusive(
        root,
        () => AudioSwapJournal(root).recover(),
      );

  /// Use only while holding the exclusive lease for [root].
  Future<SwapImage?> read(String path) async {
    if (!_allowed(path)) _unsafe();
    if (_pack.hasMatch(path)) {
      final base = await _type('${root.path}/session-packs');
      if (base == FileSystemEntityType.notFound) return null;
      if (base != FileSystemEntityType.directory) _unsafe();
    }
    return _readAt('${root.path}/$path', path);
  }

  static Future<FileSystemEntityType> _type(String p) =>
      FileSystemEntity.type(p, followLinks: false);

  static Future<Uint8List> _readFile(String path, int max) async {
    if (await _type(path) != FileSystemEntityType.file) _unsafe();
    final reader = await File(path).open();
    try {
      final bytes = await reader.read(max + 1);
      if (bytes.isEmpty || bytes.length > max) _unsafe();
      return bytes;
    } finally {
      await reader.close();
    }
  }

  static Future<SwapImage?> _readAt(String address, String path) async {
    final kind = await _type(address);
    if (kind == FileSystemEntityType.notFound) return null;
    if (!_pack.hasMatch(path)) {
      return {'': await _readFile(address, _files[path]!)};
    }
    if (kind != FileSystemEntityType.directory) _unsafe();
    final folder = Directory(address);
    final entries = await folder.list(followLinks: false).toList();
    for (final item in entries) {
      final name = item.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (name == 'session.json' && item is File) continue;
      if (name == 'artwork' && item is Directory) {
        final cover = await item.list(followLinks: false).toList();
        if (cover.length == 1 &&
            cover.single is File &&
            cover.single.path.replaceAll('\\', '/') ==
                '$address/${SessionZip.coverPath}'.replaceAll('\\', '/')) {
          continue;
        }
      }
      _unsafe();
    }
    final recipe = await _readFile(
      '$address/session.json',
      SessionZip.maxMetadata,
    );
    final cover = '$address/${SessionZip.coverPath}';
    return {
      'session.json': recipe,
      if (await _type(cover) != FileSystemEntityType.notFound)
        SessionZip.coverPath: await _readFile(cover, 2 * 1024 * 1024),
    };
  }

  static String? digest(SwapImage? image) {
    if (image == null) return null;
    final keys = image.keys.toList()..sort();
    return sha256
        .convert(
          utf8.encode(
            jsonEncode({
              for (final key in keys)
                key: sha256.convert(image[key]!).toString(),
            }),
          ),
        )
        .toString();
  }

  Future<void> commit(List<SwapChange> changes) async {
    await recover();
    if (changes.isEmpty) return;
    if (changes.length > 260 ||
        changes.map((row) => row.path).toSet().length != changes.length) {
      _unsafe();
    }
    if (changes.fold<int>(
          0,
          (total, row) =>
              total +
              [
                ...?row.before?.values,
                ...?row.after?.values,
              ].fold<int>(0, (sum, bytes) => sum + bytes.length),
        ) >
        32 * 1024 * 1024) {
      _unsafe();
    }
    for (final row in changes) {
      if (digest(await read(row.path)) != digest(row.before) ||
          digest(row.before) == digest(row.after)) {
        _unsafe();
      }
    }
    await _work.create();
    final receipt = File('${_work.path}/prepared.json');
    try {
      for (final (i, row) in changes.indexed) {
        await _stage('$i-before', row.before);
        await _stage('$i-after', row.after);
      }
      final draft = File('${_work.path}/receipt.tmp');
      await draft.writeAsString(
        jsonEncode([
          for (final row in changes)
            {
              'path': row.path,
              'before': digest(row.before),
              'after': digest(row.after),
            },
        ]),
        flush: true,
      );
      await draft.rename(receipt.path);
      for (final (i, row) in changes.indexed) {
        await _install(i, row.path, row.after);
      }
      await receipt.rename('${_work.path}/committed.json');
    } catch (_) {
      if (await receipt.exists()) {
        await recover();
      } else if (await _type('${_work.path}/committed.json') ==
          FileSystemEntityType.notFound) {
        await _work.delete(recursive: true);
      }
      rethrow;
    }
    await recover();
  }

  Future<void> _stage(String name, SwapImage? image) async {
    if (image == null) return;
    final path = '${_work.path}/$name';
    if (image.containsKey('')) {
      await File(path).writeAsBytes(image['']!, flush: true);
      return;
    }
    await Directory(path).create();
    for (final file in image.entries) {
      final staged = File('$path/${file.key}');
      await staged.parent.create(recursive: true);
      await staged.writeAsBytes(file.value, flush: true);
    }
  }

  Future<void> _install(int i, String path, SwapImage? image) async {
    final target = '${root.path}/$path';
    final pack = _pack.hasMatch(path);
    final name = 'install-$i';
    if (image == null) {
      if (pack) {
        // The transaction never replaces an existing directory in place.
        if (await _type(target) != FileSystemEntityType.notFound) {
          await Directory(target).rename('${_work.path}/retired-$i');
        }
      } else if (await _type(target) != FileSystemEntityType.notFound) {
        await File(target).delete();
      }
    } else {
      final staging = '${_work.path}/$name';
      final type = await _type(staging);
      if (type == FileSystemEntityType.file) await File(staging).delete();
      if (type == FileSystemEntityType.directory) {
        await Directory(staging).delete(recursive: true);
      }
      await _stage(name, image);
      if (pack) {
        await Directory(staging).rename(target);
      } else {
        await File(staging).rename(target);
      }
    }
  }

  /// Recover only the fixed journal. Refuse to overwrite any target whose
  /// current bytes are neither the reviewed source nor our own replacement.
  Future<void> recover() async {
    final kind = await _type(_work.path);
    if (kind == FileSystemEntityType.notFound) return;
    if (kind != FileSystemEntityType.directory) _unsafe();
    final prepared = '${_work.path}/prepared.json';
    final committed = '${_work.path}/committed.json';
    final hasPrepared = await _type(prepared) != FileSystemEntityType.notFound;
    final hasCommitted =
        await _type(committed) != FileSystemEntityType.notFound;
    if (hasPrepared && hasCommitted) _unsafe();
    final known = RegExp(
      r'^(prepared\.json|committed\.json|receipt\.tmp|[0-9]+-(before|after)|(?:install|retired)-[0-9]+)$',
    );
    await for (final entity in _work.list(followLinks: false)) {
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is Link || !known.hasMatch(name)) _unsafe();
    }
    if (!hasPrepared && !hasCommitted) {
      await _work.delete(recursive: true);
      return;
    }
    final receipt = hasCommitted ? committed : prepared;
    final raw = jsonDecode(
      utf8.decode(await _readFile(receipt, 128 * 1024)),
    );
    if (raw is! List || raw.isEmpty || raw.length > 260) _unsafe();
    final pending = <({int i, String path, SwapImage? wanted})>[];
    final paths = <String>{};
    for (final (i, row) in raw.indexed) {
      if (row is! Map<String, Object?> ||
          row['path'] is! String ||
          !_allowed(row['path'] as String) ||
          !paths.add(row['path'] as String) ||
          !_validDigest(row, 'before') ||
          !_validDigest(row, 'after') ||
          row['before'] == row['after']) {
        _unsafe();
      }
      final path = row['path'] as String;
      final live = digest(await read(path));
      if (live != row['before'] && live != row['after']) _unsafe();

      final desired = row[hasCommitted ? 'after' : 'before'];
      // An older build may have been killed while removing staged images.
      // An already-settled target needs no staged bytes to attest its state.
      if (live == desired) continue;
      final wanted = desired == null
          ? null
          : await _readAt(
              '${_work.path}/$i-${hasCommitted ? 'after' : 'before'}',
              path,
            );
      if (digest(wanted) != desired) _unsafe();
      pending.add((i: i, path: path, wanted: wanted));
    }
    for (final row in pending.reversed) {
      await _install(row.i, row.path, row.wanted);
    }
    // Once all targets have settled, make every subsequent startup treat
    // the journal as scratch before removing any staged images.
    await File(receipt).delete();
    await _work.delete(recursive: true);
  }

  static bool _validDigest(Map<String, Object?> row, String key) {
    final value = row[key];
    return row.containsKey(key) &&
        (value == null ||
            value is String && value.length == 64 && _sha256.hasMatch(value));
  }
}
