// SPDX-License-Identifier: Apache-2.0
// Shared source-only verifier for the exact installed Original visual pack.
// No acquisition/extraction, renderer path admission, or App capability.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const originalPresetCount = 552;
const originalTextureCount = 67;
const originalArchiveIdentity =
    '4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d '
    '38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a';
// Canonical SHA-256 of the exact previously verified authorized installed
// pack manifest, independently rehashed against all 619 cached visual files.
// Hash only; no local paths, file names, asset bytes or proprietary material.
const pinnedOriginalManifestSha256 =
    '6c7b9294f55d3602d1542943a2eba49c8764c75e1ea6d8cf1710b9dec905de20';
const _manifestLimit = 222000;
const _expandedLimit = 16 * 1024 * 1024;
const _presetFolder = 'Milkdrop-Original';
const _textureFolder = 'textures';
const _active = '.milkdrop-active-v1';
const _textureExtensions = {
  '.bmp',
  '.dds',
  '.jpg',
  '.jpeg',
  '.png',
  '.tga',
  '.webp',
};
final _hex = RegExp(r'^[0-9a-f]{64}$');
final _windowsReserved = RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$');

Never _invalid(String reason) => throw FormatException(reason);

String _join(String parent, String name) =>
    parent.endsWith(Platform.pathSeparator)
    ? '$parent$name'
    : '$parent${Platform.pathSeparator}$name';

bool _portableName(String name, String folder) {
  if (name.isEmpty ||
      name.length > 255 ||
      name.endsWith(' ') ||
      name.endsWith('.') ||
      name.contains(RegExp(r'[<>:"/\\|?*]'))) {
    return false;
  }
  // The exact original catalog is wholly ASCII. Restrict this fixed pack,
  // not arbitrary user assets or locale/UI names. This avoids platform
  // Unicode normalization/casefold collisions and preserves every asset.
  if (name.codeUnits.any((c) => c < 32 || c > 126)) return false;
  final dot = name.lastIndexOf('.');
  if (dot <= 0) return false;
  final stem = name.substring(0, name.indexOf('.')).trimRight().toUpperCase();
  if (stem.isEmpty || _windowsReserved.hasMatch(stem)) return false;
  final extension = name.substring(dot).toLowerCase();
  return folder == _presetFolder
      ? extension == '.milk'
      : folder == _textureFolder && _textureExtensions.contains(extension);
}

final class _Manifest {
  _Manifest(this.hashes, this.canonicalSha256);
  final Map<String, String> hashes;
  final String canonicalSha256;
}

_Manifest _parseManifest(String text) {
  if (text.length > _manifestLimit ||
      text.codeUnits.any((unit) => unit > 127)) {
    _invalid('Original pack manifest exceeds permitted ASCII bounds');
  }
  final lines = const LineSplitter().convert(text);
  if (lines.length != 1 + originalPresetCount + originalTextureCount ||
      lines.first != originalArchiveIdentity) {
    _invalid('Original pack identity or count differs');
  }
  final entries = <String, String>{};
  final caseNames = <String>{};
  int presets = 0, textures = 0;
  for (final line in lines.skip(1)) {
    if (line.length <= 65 ||
        line[64] != ' ' ||
        !_hex.hasMatch(line.substring(0, 64))) {
      _invalid('Invalid Original pack manifest digest line');
    }
    final relative = line.substring(65);
    final parts = relative.split('/');
    if (parts.length != 2 || !_portableName(parts[1], parts[0])) {
      _invalid('Invalid Original pack relative name');
    }
    if (entries.containsKey(relative) ||
        !caseNames.add(relative.toLowerCase())) {
      _invalid('Duplicate or case-colliding Original pack name');
    }
    entries[relative] = line.substring(0, 64);
    if (parts[0] == _presetFolder) {
      presets++;
    } else {
      textures++;
    }
  }
  if (presets != originalPresetCount || textures != originalTextureCount) {
    _invalid('Original pack folder count differs');
  }
  // Canonical ASCII path order, normalized LF; no rewriting of cache bytes.
  final sorted = entries.keys.toList()..sort();
  final canonical = StringBuffer('$originalArchiveIdentity\n');
  for (final key in sorted) {
    canonical.writeln('${entries[key]} $key');
  }
  return _Manifest(
    Map.unmodifiable(entries),
    sha256.convert(utf8.encode(canonical.toString())).toString(),
  );
}

/// Structural inspection only. A digest result is not a catalog or admission.
/// Tests can analyze synthetic manifests without any override of the real pin.
String canonicalOriginalManifestDigest(String text) =>
    _parseManifest(text).canonicalSha256;

/// The only constructible catalog is produced by our complete exact verifier.
/// Catalog carries logical names/fingerprint, never a caller-supplied path.
final class VerifiedOriginalPackCatalog {
  VerifiedOriginalPackCatalog._(List<String> presets)
    : presetNames = List.unmodifiable(presets);
  final List<String> presetNames;
  String get manifestSha256 => pinnedOriginalManifestSha256;
  int get textureCount => originalTextureCount;
}

Future<void> _exactType(String path, FileSystemEntityType type) async {
  if (await FileSystemEntity.type(path, followLinks: false) != type) {
    _invalid('Original pack entry is absent or not a regular file/folder');
  }
  final entity = type == FileSystemEntityType.directory
      ? Directory(path)
      : File(path);
  if (await entity.resolveSymbolicLinks() != path) {
    _invalid('Original pack path is aliased or escaped');
  }
}

Future<void> _activeEntries(String active) async {
  final expected = <String>{'manifest', _presetFolder, _textureFolder};
  await for (final entry in Directory(active).list(followLinks: false)) {
    final name = entry.path.split(Platform.pathSeparator).last;
    if (!expected.remove(name))
      _invalid('Unexpected Original pack active entry');
  }
  if (expected.isNotEmpty) _invalid('Original pack active entries incomplete');
}

Future<Uint8List> _boundedBytes(File file, int limit) async {
  final length = await file.length();
  if (length <= 0 || length > limit)
    _invalid('Original pack file size differs');
  final bytes = BytesBuilder(copy: false);
  await for (final block in file.openRead(0, limit + 1)) {
    if (bytes.length + block.length > limit)
      _invalid('Original pack read exceeded bound');
    bytes.add(block);
  }
  if (bytes.length != length || await file.length() != length)
    _invalid('Original pack file changed during verification');
  return bytes.takeBytes();
}

/// Read-only candidate inspection of the fixed pack beneath a *trusted
/// app-private visualizer root supplied by the future platform host*. Not a
/// file-picker import API. Only pinned canonical manifest and every exact
/// file digest can return a catalog. No download, extraction, write, preset
/// activation, texture, platform flag or consent is carried by the result.
Future<VerifiedOriginalPackCatalog> verifyPortableOriginalPack(
  Directory appPrivateRoot,
) async {
  try {
    final supplied = appPrivateRoot.absolute.path;
    if (await FileSystemEntity.type(supplied, followLinks: false) !=
        FileSystemEntityType.directory) {
      _invalid('Original pack private root unavailable');
    }
    // Platform app-private roots can have an ordinary OS ancestor alias;
    // canonicalize that root once, then reject all internal path aliases.
    final root = await appPrivateRoot.resolveSymbolicLinks();
    final active = _join(root, _active);
    await _exactType(active, FileSystemEntityType.directory);
    await _activeEntries(active);
    final manifestPath = _join(active, 'manifest');
    await _exactType(manifestPath, FileSystemEntityType.file);
    final manifest = _parseManifest(
      utf8.decode(
        await _boundedBytes(File(manifestPath), _manifestLimit),
        allowMalformed: false,
      ),
    );
    if (manifest.canonicalSha256 != pinnedOriginalManifestSha256) {
      _invalid('Original pack manifest is not the exact pinned file identity');
    }
    final remaining = Map<String, String>.of(manifest.hashes);
    final presets = <String>[];
    for (final folder in [_presetFolder, _textureFolder]) {
      final directory = _join(active, folder);
      await _exactType(directory, FileSystemEntityType.directory);
      final expectedCount = folder == _presetFolder
          ? originalPresetCount
          : originalTextureCount;
      final maxFile = folder == _presetFolder ? 128 * 1024 : 4 * 1024 * 1024;
      final names = <String>{};
      var total = 0;
      await for (final entry in Directory(directory).list(followLinks: false)) {
        final name = entry.path.split(Platform.pathSeparator).last;
        if (!_portableName(name, folder) ||
            !names.add(name.toLowerCase()) ||
            names.length > expectedCount ||
            entry is! File) {
          _invalid('Unexpected or colliding Original pack file');
        }
        final path = _join(directory, name);
        await _exactType(path, FileSystemEntityType.file);
        final expected = remaining.remove('$folder/$name');
        if (expected == null) _invalid('Original pack file not listed');
        final before = await File(path).stat();
        if (before.size <= 0 ||
            before.size > maxFile ||
            total + before.size > _expandedLimit)
          _invalid('Original pack expanded size differs');
        final bytes = await _boundedBytes(File(path), maxFile);
        final after = await File(path).stat();
        if (before.size != after.size ||
            before.modified != after.modified ||
            sha256.convert(bytes).toString() != expected) {
          _invalid('Original pack cached file digest differs');
        }
        await _exactType(path, FileSystemEntityType.file);
        total += bytes.length;
        if (folder == _presetFolder) presets.add(name);
      }
      if (names.length != expectedCount)
        _invalid('Original pack folder incomplete');
    }
    if (remaining.isNotEmpty || presets.length != originalPresetCount)
      _invalid('Original pack manifest incomplete');
    presets.sort();
    return VerifiedOriginalPackCatalog._(presets);
  } on FileSystemException {
    _invalid('Original pack cache not safely accessible');
  }
}
