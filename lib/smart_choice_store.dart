// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'portable_store_access.dart';

/// Device-local Smart Play choices keyed by exact official recording.
final class SmartChoiceStore {
  SmartChoiceStore(this.root, this.assetId) {
    if (!RegExp(r'^asset-[a-f0-9]{64}$').hasMatch(assetId)) {
      throw const FormatException('Invalid official recording identifier.');
    }
  }

  final Directory root;
  final String assetId;
  Directory get _directory => Directory('${root.path}/smart-play-settings');
  File get _file => File('${_directory.path}/$assetId.json');

  Future<Map<String, String>> load() => PortableStoreAccess.read(root, _load);

  Future<Map<String, String>> _load() async {
    if (!await _file.exists() || await _file.length() >= 8192) return {};
    try {
      final raw = jsonDecode(await _file.readAsString());
      if (raw is! Map<String, Object?>) return {};
      return {
        for (final entry in raw.entries)
          if (entry.value is String) entry.key: entry.value as String,
      };
    } on FormatException {
      // A malformed choice must not prevent a new session.
      return {};
    }
  }

  Future<void> save(Map<String, String> choices) =>
      PortableStoreAccess.write(root, () => _save(choices));

  Future<void> _save(Map<String, String> choices) async {
    await _directory.create(recursive: true);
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
