// SPDX-License-Identifier: Apache-2.0
// Private, inactive macOS Original cache backend. Platform UI wiring must
// first bind root to OCF appData and call acceptMotion only after its dialog.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const _packName = '.milkdrop-ocf-original-v1';
const _consentName = '.original-motion-consent-v1';
const _maxExpanded = 16 * 1024 * 1024;

typedef _Source = ({
  String repo,
  String revision,
  String digest,
  String folder,
  int bytes,
  int entries,
  int maxEntry,
  Set<String> extensions,
});

const _sources = <_Source>[
  (
    repo: 'presets-milkdrop-original',
    revision: 'e03b83e3338d8f1ed6cbcf908c719f249ef24288',
    digest: '4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d',
    folder: 'Milkdrop-Original',
    bytes: 1422296,
    entries: 552,
    maxEntry: 128 * 1024,
    extensions: {'.milk'},
  ),
  (
    repo: 'presets-milkdrop-texture-pack',
    revision: '6368812f27bc747b517218fbf89d21d59afce4d9',
    digest: '38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a',
    folder: 'textures',
    bytes: 3490286,
    entries: 67,
    maxEntry: 4 * 1024 * 1024,
    extensions: {'.bmp', '.dds', '.jpg', '.jpeg', '.png', '.tga', '.webp'},
  ),
];

const originalPackDownloadBytes = 4912582;

class VerifiedMacOSOriginalPack {
  VerifiedMacOSOriginalPack._(this._root, Map<String, Digest> presets)
    : _presets = Map.unmodifiable(presets),
      names = List.unmodifiable(presets.keys.toList()..sort());

  final String _root;
  final Map<String, Digest> _presets;
  final List<String> names;

  String get textures => _join(_root, 'textures');

  /// A requested catalog key, never an arbitrary path. Reverify the selected
  /// file immediately before handing the local path to the renderer.
  Future<String?> resolve(String name) async {
    final expected = _presets[name];
    if (expected == null) return null;
    final path = _join(_join(_root, 'Milkdrop-Original'), name);
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.file)
      return null;
    try {
      final file = await File(path).open();
      try {
        final bytes = await file.read(_sources.first.maxEntry + 1);
        return bytes.length <= _sources.first.maxEntry &&
                sha256.convert(bytes) == expected
            ? path
            : null;
      } finally {
        await file.close();
      }
    } on FileSystemException {
      return null;
    }
  }
}

class MacOSOriginalPackStore {
  MacOSOriginalPackStore(this.root);
  final Directory root;
  Future<VerifiedMacOSOriginalPack>? _active;

  Future<bool> motionAccepted() async {
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory)
      return false;
    final path = _join(root.path, _consentName);
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.file)
      return false;
    try {
      final f = await File(path).open();
      try {
        return ascii.decode(await f.read(5), allowInvalid: true) == 'yes\n';
      } finally {
        await f.close();
      }
    } on FileSystemException {
      return false;
    }
  }

  /// Only the explicit Start button after the existing motion disclosure
  /// may call this. Asset presence/previous scene/history cannot grant it.
  Future<void> acceptMotion() async {
    await root.create(recursive: true);
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException('Original pack root is not a directory');
    }
    final scratch = await root.createTemp('.consent-');
    try {
      final tmp = await File(_join(scratch.path, 'choice'))
          .writeAsString('yes\n', flush: true);
      await tmp.rename(_join(root.path, _consentName));
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  Future<String?> readPreference(String kind) async {
    final key = _preferenceFilename(kind);
    if (!await motionAccepted()) return null;
    try {
      return utf8.decode(_readFile(_join(root.path, key), 255));
    } on Object {
      return null;
    }
  }

  Future<void> writePreference(String kind, String value) async {
    final key = _preferenceFilename(kind);
    final bytes = utf8.encode(value);
    if (!await motionAccepted() || bytes.length > 255) return;
    final scratch = await root.createTemp('.original-pref-');
    try {
      final tmp = await File(_join(scratch.path, 'value'))
          .writeAsBytes(bytes, flush: true);
      await tmp.rename(_join(root.path, key));
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  // User-triggered retry after verification found a corrupted cache. Never
  // follow an alias or remove unrelated app data or the consent/preferences.
  Future<void> discardCorruptedPackForRetry() async {
    if (!await motionAccepted() || _active != null) {
      throw StateError('Original pack cannot be repaired now');
    }
    final path = _join(root.path, _packName);
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(path).delete(recursive: true);
    } else if (type != FileSystemEntityType.notFound) {
      throw const FormatException(
        'Invalid Original cache root is not a directory',
      );
    }
  }

  Future<VerifiedMacOSOriginalPack?> openCached() async {
    final parent = root.absolute.path;
    final pack = _join(parent, _packName);
    if (!await motionAccepted()) return null;
    final type = await FileSystemEntity.type(pack, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.directory) {
      throw const FormatException('Original pack cache is not a directory');
    }
    return Isolate.run(() => _open(pack));
  }

  /// Explicitly consented first use only; cache reuse opens no HTTP client.
  /// Concurrent callers of the app-owned store reuse the same transfer.
  Future<VerifiedMacOSOriginalPack> acquire({void Function(int)? progress}) =>
      _active ??= _acquire(progress).whenComplete(() => _active = null);

  Future<VerifiedMacOSOriginalPack> _acquire(
    void Function(int)? progress,
  ) async {
    if (!await motionAccepted()) {
      throw StateError('Original motion has not been accepted');
    }
    final cached = await openCached();
    if (cached != null) return cached;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    final timeout = Timer(
      const Duration(seconds: 90),
      () => client.close(force: true),
    );
    int done = 0;
    try {
      final archives = <Uint8List>[];
      for (final source in _sources) {
        final uri = Uri.https(
          'codeload.github.com',
          '/projectM-visualizer/${source.repo}/zip/${source.revision}',
        );
        final request = await client.getUrl(uri);
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok ||
            (response.contentLength >= 0 &&
                response.contentLength != source.bytes)) {
          throw const FormatException('Unexpected Original archive response');
        }
        final input = _BoundedBytes(source.bytes);
        await for (final chunk in response.timeout(
          const Duration(seconds: 15),
        )) {
          input.add(chunk);
          progress?.call(done + input.length);
        }
        final bytes = input.take();
        _verifyArchive(source, bytes);
        archives.add(bytes);
        done += bytes.length;
      }
      final parent = root.absolute.path;
      return await _installInIsolate(parent, archives);
    } finally {
      timeout.cancel();
      client.close(force: true);
    }
  }
}

String _join(String parent, String name) =>
    '$parent${Platform.pathSeparator}$name';
String _preferenceFilename(String kind) => switch (kind) {
  'last' => '.original-last-v1',
  'rotation' => '.original-rotation-v1',
  _ => throw ArgumentError.value(kind, 'Original preference'),
};
String _archiveName(int slot) => 'archive-$slot.zip';
Digest _sha(Uint8List bytes) => sha256.convert(bytes);

void _verifyArchive(_Source source, Uint8List bytes) {
  if (bytes.length != source.bytes || _sha(bytes).toString() != source.digest) {
    throw const FormatException('Original archive SHA-256/size mismatch');
  }
}

class _BoundedBytes implements Sink<List<int>> {
  _BoundedBytes(this.limit);
  final int limit;
  final _bytes = BytesBuilder(copy: false);
  int get length => _bytes.length;
  @override
  void add(List<int> data) {
    if (data.length > limit - length) {
      throw const FormatException('Original asset exceeds its byte limit');
    }
    _bytes.add(data);
  }

  @override
  void close() {}
  Uint8List take() => _bytes.takeBytes();
}

// Fixed-format ZIP reader limited to the two SHA-pinned GitHub archives.
// Never writes archive paths directly. The caller receives leaf names/data.
Map<String, Uint8List> _entries(_Source source, Uint8List input) {
  _verifyArchive(source, input);
  final data = ByteData.sublistView(input);
  int short(int p) => data.getUint16(p, Endian.little);
  int word(int p) => data.getUint32(p, Endian.little);
  const endSignature = 0x06054b50;
  final minEnd = input.length > 65557 ? input.length - 65557 : 0;
  int end = input.length - 22;
  for (; end >= minEnd; end--) {
    if (word(end) == endSignature && end + 22 + short(end + 20) == input.length)
      break;
  }
  if (end < minEnd ||
      short(end + 4) != 0 ||
      short(end + 6) != 0 ||
      short(end + 8) != short(end + 10)) {
    throw const FormatException('Unsupported Original archive directory');
  }
  final count = short(end + 10);
  final central = word(end + 16);
  if (count > 4096 || central > end || central + word(end + 12) != end) {
    throw const FormatException('Invalid Original archive directory bounds');
  }
  final prefix = '${source.repo}-${source.revision}/${source.folder}/';
  int position = central;
  int expanded = 0;
  final seen = <String>{};
  final result = <String, Uint8List>{};
  for (var i = 0; i < count; i++) {
    if (position + 46 > end || word(position) != 0x02014b50) {
      throw const FormatException('Invalid Original archive central record');
    }
    final r = position;
    final nameSize = short(r + 28);
    position += 46 + nameSize + short(r + 30) + short(r + 32);
    if (position > end)
      throw const FormatException('Invalid Original entry bounds');
    final rawName = utf8.decode(
      Uint8List.sublistView(input, r + 46, r + 46 + nameSize),
    );
    if (!rawName.startsWith(prefix) || rawName == prefix) continue;
    final name = rawName.substring(prefix.length);
    final extension = name.lastIndexOf('.');
    final mode = (word(r + 38) >> 16) & 0xf000;
    final method = short(r + 10);
    final size = word(r + 24);
    final compressed = word(r + 20);
    final offset = word(r + 42);
    if (name.isEmpty ||
        utf8.encode(name).length > 255 ||
        name.contains(RegExp(r'[/\\:\x00-\x1f\x7f]')) ||
        !seen.add(name.toLowerCase()) ||
        extension < 0 ||
        !source.extensions.contains(name.substring(extension).toLowerCase()) ||
        (mode != 0 && mode != 0x8000) ||
        (short(r + 8) & 1) != 0 ||
        (method != 0 && method != 8) ||
        size == 0 ||
        size > source.maxEntry ||
        result.length >= source.entries ||
        expanded + size > _maxExpanded ||
        offset + 30 > central ||
        word(offset) != 0x04034b50 ||
        short(offset + 6) != short(r + 8) ||
        short(offset + 8) != method ||
        short(offset + 26) != nameSize) {
      throw const FormatException('Invalid Original asset entry');
    }
    final payload = offset + 30 + nameSize + short(offset + 28);
    if (payload + compressed > central ||
        rawName !=
            utf8.decode(
              Uint8List.sublistView(input, offset + 30, offset + 30 + nameSize),
            )) {
      throw const FormatException('Original asset payload mismatch');
    }
    final zipped = Uint8List.sublistView(input, payload, payload + compressed);
    final output = _BoundedBytes(size);
    if (method == 0) {
      output.add(zipped);
    } else {
      final inflater = ZLibCodec(raw: true).decoder
          .startChunkedConversion(output);
      inflater.add(zipped);
      inflater.close();
    }
    final bytes = output.take();
    if (bytes.length != size)
      throw const FormatException('Original asset length mismatch');
    expanded += size;
    result[name] = bytes;
  }
  if (position != end || result.length != source.entries) {
    throw const FormatException('Incomplete Original archive');
  }
  return result;
}

Uint8List _readFile(String path, int maximum) {
  if (FileSystemEntity.typeSync(path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw const FormatException(
      'Original cache does not contain a regular file',
    );
  }
  final file = File(path).openSync();
  try {
    final bytes = file.readSync(maximum + 1);
    if (bytes.length > maximum)
      throw const FormatException('Original cache file too large');
    return bytes;
  } finally {
    file.closeSync();
  }
}

VerifiedMacOSOriginalPack _open(String pack) {
  if (FileSystemEntity.typeSync(pack, followLinks: false) !=
      FileSystemEntityType.directory) {
    throw const FormatException('Invalid Original cache root');
  }
  final presets = <String, Digest>{};
  for (var i = 0; i < _sources.length; i++) {
    final source = _sources[i];
    final archive = _readFile(_join(pack, _archiveName(i)), source.bytes);
    final entries = _entries(source, archive);
    final folder = Directory(_join(pack, source.folder));
    if (FileSystemEntity.typeSync(folder.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        folder.listSync(followLinks: false).length != entries.length) {
      throw const FormatException('Original cache folder changed');
    }
    for (final entry in entries.entries) {
      final expected = _sha(entry.value);
      final actual = _readFile(_join(folder.path, entry.key), source.maxEntry);
      if (_sha(actual) != expected)
        throw const FormatException('Original cache digest changed');
      if (i == 0) presets[entry.key] = expected;
    }
  }
  return VerifiedMacOSOriginalPack._(pack, presets);
}

Future<VerifiedMacOSOriginalPack> _installInIsolate(
  String root,
  List<Uint8List> archives,
) => Isolate.run(() => _install(root, archives));

VerifiedMacOSOriginalPack _install(String root, List<Uint8List> archives) {
  final scratch = Directory(root).createTempSync('.milkdrop-staging-');
  final finalPath = _join(root, _packName);
  try {
    for (var i = 0; i < _sources.length; i++) {
      final source = _sources[i];
      final archive = archives[i];
      final entries = _entries(source, archive);
      final folder = Directory(_join(scratch.path, source.folder))
        ..createSync();
      File(_join(scratch.path, _archiveName(i)))
          .writeAsBytesSync(archive, flush: true);
      for (final entry in entries.entries) {
        final file = File(_join(folder.path, entry.key));
        // Filesystems that normalize Unicode or fold case must also reject
        // aliases; never overwrite a previously extracted leaf.
        file.createSync(exclusive: true);
        file.writeAsBytesSync(entry.value, flush: true);
      }
    }
    if (FileSystemEntity.typeSync(finalPath, followLinks: false) ==
        FileSystemEntityType.notFound) {
      scratch.renameSync(finalPath);
    }
    return _open(finalPath);
  } finally {
    if (scratch.existsSync()) scratch.deleteSync(recursive: true);
  }
}
