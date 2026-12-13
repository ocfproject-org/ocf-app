// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'portable_store_access.dart';

/// App-wide defaults and overrides keyed by exact official recording.
final class SmartChoiceStore {
  SmartChoiceStore(this.root, String assetId) : _name = assetId {
    if (!RegExp(r'^asset-[a-f0-9]{64}$').hasMatch(assetId)) {
      throw const FormatException('Invalid official recording identifier.');
    }
  }

  SmartChoiceStore.appDefault(this.root) : _name = 'default-v1';

  final Directory root;

  final String _name;
  static final _optionId = RegExp(r'^[a-z][a-z0-9-]{0,60}$');
  Directory get _directory => Directory('${root.path}/smart-play-settings');
  File get _file => File('${_directory.path}/$_name.json');

  Future<Map<String, String>?> load() => PortableStoreAccess.read(root, _load);

  Future<Map<String, String>?> _load() async {
    if (await FileSystemEntity.type(_directory.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(_file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await _file.length() > 8192)
      return null;
    try {
      final raw = jsonDecode(await _file.readAsString());
      if (raw is! Map<String, Object?> ||
          raw.entries.any(
            (entry) =>
                !_optionId.hasMatch(entry.key) ||
                entry.value is! String ||
                !_optionId.hasMatch(entry.value as String),
          ))
        return null;
      return {
        for (final entry in raw.entries)
          if (entry.value is String) entry.key: entry.value as String,
      };
    } on FormatException {
      // A malformed choice must not prevent a new session.
      return null;
    }
  }

  Future<void> save(Map<String, String> choices) =>
      PortableStoreAccess.write(root, () => _save(choices));

  Future<void> clear() => PortableStoreAccess.write(root, () async {
    if (await FileSystemEntity.type(_directory.path, followLinks: false) ==
            FileSystemEntityType.directory &&
        await FileSystemEntity.type(_file.path, followLinks: false) ==
            FileSystemEntityType.file) {
      await _file.delete();
    }
  });

  Future<void> _save(Map<String, String> choices) async {
    final kind = await FileSystemEntity.type(
      _directory.path,
      followLinks: false,
    );
    if (kind == FileSystemEntityType.notFound) {
      await _directory.create(recursive: true);
    } else if (kind != FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid Smart Play settings directory.');
    }
    final temporary = await _directory.createTemp('.save-');
    try {
      final file = File('${temporary.path}/choices.json');
      await file.writeAsString(jsonEncode(choices), flush: true);
      await file.rename(_file.path);
    } finally {
      await temporary.delete(recursive: true);
    }
  }
}
