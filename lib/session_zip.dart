// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'session_artwork.dart';

// OCF Session Pack v1 uses conventional ZIP stored entries, not a
// general-purpose unzipper. It rejects compression, descriptors, ZIP64,
// directories and unrecognized paths rather than guessing how to expand them.
final class SessionZip {
  static const maxArchive = 2 * 1024 * 1024 * 1024;
  static const maxMetadata = 128 * 1024;
  static const coverPath = 'artwork/cover.png';
  // At most 128 unique timeline sources, one manifest and one cover.
  static const maxEntries = 130;
  static const _local = 0x04034b50, _central = 0x02014b50, _end = 0x06054b50;
  static final _mediaPath = RegExp(r'^media/[a-f0-9]{64}\.(wav|flac|mp3)$');
  static bool _validName(String n) =>
      n == 'session.json' || n == coverPath || _mediaPath.hasMatch(n);

  static bool _validSize(String name, int size) =>
      size > 0 &&
      (name != 'session.json' || size <= maxMetadata) &&
      (name != coverPath || size <= maxPortableArtwork);

  static Never _bad() =>
      throw const FormatException('Invalid or unsupported OCF session ZIP.');
  static ByteData _read(RandomAccessFile handle, int length) {
    final bytes = handle.readSync(length);
    if (bytes.length != length) _bad();
    return ByteData.sublistView(bytes);
  }

  static int _u16(ByteData data, int index) =>
      data.getUint16(index, Endian.little);
  static int _u32(ByteData data, int index) =>
      data.getUint32(index, Endian.little);
  static void _w16(ByteData data, int index, int value) =>
      data.setUint16(index, value, Endian.little);
  static void _w32(ByteData data, int index, int value) =>
      data.setUint32(index, value, Endian.little);
  static void _write(RandomAccessFile file, ByteData data) =>
      file.writeFromSync(data.buffer.asUint8List());

  /// Exact size of the ZIP that this stored-entry writer would produce.
  static int storedSize(Map<String, int> files) =>
      22 +
      files.entries.fold<int>(
        0,
        (sum, entry) =>
            sum + 30 + 46 + 2 * ascii.encode(entry.key).length + entry.value,
      );

  /// Writes to a temporary output owned by the caller. The caller can publish
  /// the completed file with one rename. Source bytes are not loaded at once.
  static void write(
    File out,
    Map<String, File> files, {
    bool verifyMediaHashes = false,
  }) {
    if (files.length > maxEntries ||
        !files.containsKey('session.json') ||
        !files.keys.every(_validName))
      _bad();
    var payload = 0;
    for (final item in files.entries) {
      final size = item.value.lengthSync();
      if (!_validSize(item.key, size)) _bad();
      payload += size;
      if (payload > maxArchive - 65536) _bad();
    }

    final output = out.openSync(mode: FileMode.writeOnly);
    final directory = <_Entry>[];
    try {
      for (final item in files.entries) {
        final path = ascii.encode(item.key);
        final source = item.value.openSync();
        try {
          final length = source.lengthSync();
          if (!_validSize(item.key, length)) _bad();
          final offset = output.positionSync();
          final header = ByteData(30);
          _w32(header, 0, _local);
          _w16(header, 4, 20);
          _w16(header, 6, 0x0800);
          _w16(header, 12, 0x0021);
          _w32(header, 18, length);
          _w32(header, 22, length);
          _w16(header, 26, path.length);
          _write(output, header);
          output.writeFromSync(path);

          var left = length;
          final crc = _Crc32();
          final sink = _DigestSink();
          final hash = verifyMediaHashes && item.key.startsWith('media/')
              ? sha256.startChunkedConversion(sink)
              : null;
          while (left > 0) {
            final chunk = source.readSync(left > 65536 ? 65536 : left);
            if (chunk.isEmpty) _bad();
            crc.add(chunk);
            hash?.add(chunk);
            output.writeFromSync(chunk);
            left -= chunk.length;
          }
          hash?.close();
          if (source.lengthSync() != length ||
              hash != null &&
                  sink.value.toString() != item.key.substring(6, 70)) {
            throw const FormatException(
              'A selected audio file failed verification during export.',
            );
          }
          directory.add(_Entry(item.key, offset, length, crc.value));
          final end = output.positionSync();
          final crcBytes = ByteData(4);
          _w32(crcBytes, 0, crc.value);
          output.setPositionSync(offset + 14);
          _write(output, crcBytes);
          output.setPositionSync(end);
        } finally {
          source.closeSync();
        }
      }
      final offset = output.positionSync();
      for (final entry in directory) {
        final name = ascii.encode(entry.name);
        final header = ByteData(46);
        _w32(header, 0, _central);
        _w16(header, 4, 20);
        _w16(header, 6, 20);
        _w16(header, 8, 0x0800);
        _w16(header, 14, 0x0021);
        _w32(header, 16, entry.crc);
        _w32(header, 20, entry.size);
        _w32(header, 24, entry.size);
        _w16(header, 28, name.length);
        _w32(header, 42, entry.offset);
        _write(output, header);
        output.writeFromSync(name);
      }
      final end = ByteData(22);
      _w32(end, 0, _end);
      _w16(end, 8, directory.length);
      _w16(end, 10, directory.length);
      _w32(end, 12, output.positionSync() - offset);
      _w32(end, 16, offset);
      _write(output, end);
      output.flushSync();
    } finally {
      output.closeSync();
    }
  }

  /// Extracts into a caller-owned empty staging directory, never into the
  /// library. Errors leave that directory for the caller to discard.
  static Set<String> extract(File input, Directory stage) {
    final size = input.lengthSync();
    if (size < 22 || size > maxArchive) _bad();
    if (!stage.existsSync() || stage.listSync(followLinks: false).isNotEmpty)
      _bad();
    final file = input.openSync();
    final names = <String>{};
    final entries = <_Entry>[];
    try {
      file.setPositionSync(size - 22);
      final end = _read(file, 22);
      final count = _u16(end, 10);
      final length = _u32(end, 12);
      final offset = _u32(end, 16);
      if (_u32(end, 0) != _end ||
          _u16(end, 4) != 0 ||
          _u16(end, 6) != 0 ||
          _u16(end, 8) != count ||
          _u16(end, 20) != 0 ||
          count == 0 ||
          count > maxEntries ||
          offset + length != size - 22 ||
          length > maxMetadata)
        _bad();
      file.setPositionSync(offset);
      for (var i = 0; i < count; i++) {
        final data = _read(file, 46);
        final flags = _u16(data, 8);
        final pathLength = _u16(data, 28);
        final byteCount = _u32(data, 24);
        final localOffset = _u32(data, 42);
        final kind = (_u32(data, 38) >> 16) & 0xf000;
        if (_u32(data, 0) != _central ||
            (flags != 0 && flags != 0x0800) ||
            _u16(data, 10) != 0 ||
            _u16(data, 30) != 0 ||
            _u16(data, 32) != 0 ||
            _u16(data, 34) != 0 ||
            _u32(data, 20) != byteCount ||
            pathLength == 0 ||
            pathLength > 96 ||
            byteCount == 0 ||
            (kind != 0 && kind != 0x8000) ||
            localOffset + 30 + pathLength + byteCount > offset)
          _bad();
        final name = ascii.decode(_read(file, pathLength).buffer.asUint8List());
        if (!_validName(name) ||
            !names.add(name) ||
            !_validSize(name, byteCount))
          _bad();
        entries.add(_Entry(name, localOffset, byteCount, _u32(data, 16)));
      }
      if (!names.contains('session.json') || file.positionSync() != size - 22)
        _bad();

      entries.sort((a, b) => a.offset.compareTo(b.offset));
      var next = 0;
      for (final entry in entries) {
        if (entry.offset != next) _bad();
        file.setPositionSync(entry.offset);
        final header = _read(file, 30);
        final pathLength = _u16(header, 26);
        final flags = _u16(header, 6);
        if (_u32(header, 0) != _local ||
            (flags != 0 && flags != 0x0800) ||
            _u16(header, 8) != 0 ||
            _u16(header, 28) != 0 ||
            _u32(header, 14) != entry.crc ||
            _u32(header, 18) != entry.size ||
            _u32(header, 22) != entry.size ||
            pathLength != entry.name.length ||
            ascii.decode(_read(file, pathLength).buffer.asUint8List()) !=
                entry.name)
          _bad();
        final out = File('${stage.path}/${entry.name}');
        out.parent.createSync(recursive: true);
        final target = out.openSync(mode: FileMode.writeOnly);
        try {
          var remaining = entry.size;
          final crc = _Crc32();
          while (remaining > 0) {
            final chunk = file.readSync(remaining > 65536 ? 65536 : remaining);
            if (chunk.isEmpty) _bad();
            crc.add(chunk);
            target.writeFromSync(chunk);
            remaining -= chunk.length;
          }
          if (crc.value != entry.crc) _bad();
          target.flushSync();
        } finally {
          target.closeSync();
        }
        next = file.positionSync();
      }
      if (next != offset) _bad();
      return names;
    } finally {
      file.closeSync();
    }
  }
}

final class _Entry {
  const _Entry(this.name, this.offset, this.size, this.crc);
  final String name;
  final int offset, size, crc;
}

final class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

final class _Crc32 {
  static final _table = List<int>.generate(256, (i) {
    var n = i;
    for (var j = 0; j < 8; j++) {
      n = (n >>> 1) ^ ((n & 1) == 0 ? 0 : 0xedb88320);
    }
    return n;
  }, growable: false);

  int _crc = 0xffffffff;
  void add(List<int> bytes) {
    for (final n in bytes) {
      _crc = (_crc >>> 8) ^ _table[(_crc ^ n) & 255];
    }
  }

  int get value => _crc ^ 0xffffffff;
}
