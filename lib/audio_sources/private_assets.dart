// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

/// Local provenance markers, not provider metadata or export restrictions. Markers are committed
/// before managed bytes and deliberately survive removal/reimport of an asset.
/// They contain no names, links, access material or media content.
abstract final class PrivateSourceAssets {
  static final _key = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');
  static const directory = 'private-source-assets';

  static Future<Set<String>> read(Directory root) async {
    final folder = Directory('${root.path}/$directory');
    final type = await FileSystemEntity.type(folder.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return {};
    if (type != FileSystemEntityType.directory) _invalid();
    final result = <String>{};
    await for (final entry in folder.list(followLinks: false)) {
      final key = entry.uri.pathSegments.last;
      if (entry is! File || !_key.hasMatch(key) || await entry.length() != 0) {
        _invalid();
      }
      result.add(key);
    }
    return result;
  }

  static Future<void> mark(Directory root, String key) async {
    if (!_key.hasMatch(key)) _invalid();
    await read(root); // Reject links or damaged provenance metadata.
    final folder = await Directory('${root.path}/$directory').create();
    await File('${folder.path}/$key').writeAsBytes(const [], flush: true);
  }

  static Never _invalid() => throw const FormatException(
    'Private audio provenance could not be read.',
  );
}
