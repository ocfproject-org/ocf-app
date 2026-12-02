// SPDX-License-Identifier: Apache-2.0
// Packet rebasing adapted from the OCF public Smart Play composer and
// virtual-flac.mjs, open-consciousness-functions-audio @ 3327ff45.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'official.dart';

const _dir = '/assets/data/smart-play/';
const _edition = '0.3.0';
final _digest = RegExp(r'^[a-f0-9]{64}$');
final _revision = RegExp(r'^[a-f0-9]{16}$');
final _control = RegExp(r'^[a-z][a-z0-9-]{0,60}$');
const _limit = 256 * 1024 * 1024;
const _voices = {'Mike — Original Voice'};

bool smartEdition(OfficialAudio offer) =>
    !offer.isPreparation &&
    offer.tag == 'audio-$_edition' &&
    offer.locale == 'en-US' &&
    _voices.contains(offer.voice);

Never _invalid() => throw const FormatException(
  'Smart Play data does not match the published recording.',
);

class SmartControl {
  const SmartControl(this.id, this.label, this.original, this.options);
  final String id, label, original;
  final List<String> options;
}

class SmartCatalog {
  SmartCatalog(this.revision, this.inventory, this.sessions);

  factory SmartCatalog.parse(List<int> body) {
    final data = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    final revision = data['revision'] as String;
    if (!_revision.hasMatch(revision)) _invalid();
    return SmartCatalog(
      revision,
      data['inventory'] as Map<String, dynamic>,
      data['sessions'] as Map<String, dynamic>,
    );
  }

  final String revision;
  final Map<String, dynamic> inventory, sessions;

  List<SmartControl> controls(String id) {
    final session = sessions[id];
    if (session == null) return [];
    return (session['controls'] as List)
        .map((row) {
          final id = row['control'] as String;
          final options = (row['options'] as Map<String, dynamic>).keys
              .toList();
          if (!_control.hasMatch(id) ||
              options.any((option) => !_control.hasMatch(option)))
            _invalid();
          return SmartControl(
            id,
            row['name'] as String,
            row['original'] as String,
            options,
          );
        })
        .toList(growable: false);
  }
}

class SmartTransfer {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  bool cancelled = false;
  void close() => _client.close(force: true);
  void cancel() {
    cancelled = true;
    close();
  }

  void _check() {
    if (cancelled) throw const TransferCancelled();
  }

  Future<HttpClientResponse> _get(Uri uri) async {
    _check();
    final request = await _client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    final r = await request.close().timeout(const Duration(seconds: 30));
    if (r.statusCode != 200)
      throw HttpException('Smart Play server returned HTTP ${r.statusCode}.');
    return r;
  }

  Future<List<int>> _metadata(String file, int limit) async {
    final bytes = BytesBuilder(copy: false);
    final r = await _get(Uri.https('ocfproject.org', '$_dir$file'));
    await for (final chunk in r.timeout(const Duration(seconds: 30))) {
      _check();
      if (bytes.length + chunk.length > limit) _invalid();
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<SmartCatalog> catalog() async =>
      SmartCatalog.parse(await _metadata('registry.json', 2 * 1024 * 1024));

  Future<File> _asset(
    Directory folder,
    SmartCatalog catalog,
    String key,
  ) async {
    final item = catalog.inventory[key];
    if (item is! Map<String, dynamic>) _invalid();
    final sha = item['sha256'] as String;
    final length = item['bytes'] as int;
    final uri = Uri.parse(item['url'] as String);
    if (!_digest.hasMatch(sha) ||
        length <= 0 ||
        length > _limit ||
        uri.scheme != 'https' ||
        uri.host != 'ocfproject-org.github.io' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        uri.hasQuery ||
        uri.hasFragment ||
        !RegExp(
          r'^/ocf-smart-play-media-0[1-6]/v0\.3\.0/[a-zA-Z0-9_.-]+\.flac$',
        ).hasMatch(uri.path))
      _invalid();
    final target = File('${folder.path}/$sha.flac');
    if (await target.exists() &&
        await target.length() == length &&
        (await sha256.bind(target.openRead()).first).toString() == sha)
      return target;
    final stage = await folder.createTemp('.asset-');
    try {
      final file = File('${stage.path}/part');
      final r = await _get(uri);
      if (r.contentLength >= 0 && r.contentLength != length) _invalid();
      final w = await file.open(mode: FileMode.write);
      var bytes = 0;
      try {
        await for (final chunk in r.timeout(const Duration(seconds: 35))) {
          _check();
          bytes += chunk.length;
          if (bytes > length) _invalid();
          await w.writeFrom(chunk);
        }
        await w.flush();
      } finally {
        await w.close();
      }
      _check();
      if (bytes != length ||
          (await sha256.bind(file.openRead()).first).toString() != sha)
        _invalid();
      return await file.rename(target.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  Future<File> prepare(
    Directory root,
    OfficialAudio offer,
    SmartCatalog catalog,
    Map<String, String> choices, {
    void Function(String)? progress,
  }) async {
    if (!smartEdition(offer) || choices.isEmpty) _invalid();
    final id = offer.functionId;
    for (final entry in choices.entries) {
      if (!catalog
          .controls(id)
          .any((c) => c.id == entry.key && c.options.contains(entry.value)))
        _invalid();
    }
    final rows = planSmartPackets(
      jsonDecode(utf8.decode(await _metadata('$id.json', 16 * 1024 * 1024)))
          as Map<String, dynamic>,
      catalog.revision,
      id,
      choices,
    );
    final cache = Directory('${root.path}/smart-play-sources');
    await cache.create(recursive: true);
    final sources = <String, String>{};
    for (final key
        in rows.where((r) => r[0] != -1).map((r) => r[0] as String).toSet()) {
      progress?.call(
        key.startsWith('original-')
            ? 'Verifying original audio…'
            : 'Verifying $key…',
      );
      _check();
      sources[key] = (await _asset(cache, catalog, key)).path;
    }
    _check();
    progress?.call('Putting your selected sections together…');
    // Keep only the active and next assembled session; sources are separately reusable.
    final playback = Directory('${root.path}/smart-play-working');
    await playback.create(recursive: true);
    final file = await playback.createTemp('session-');
    try {
      final output = File('${file.path}/session.flac');
      await writeSmartFlac(output, rows, sources, check: _check);
      _check();
      return output;
    } catch (_) {
      await file.delete(recursive: true);
      rethrow;
    }
  }
}

List<List<dynamic>> planSmartPackets(
  Map<String, dynamic> index,
  String revision,
  String functionId,
  Map<String, String> choices,
) {
  if (index['revision'] != revision ||
      index['rate'] != 44100 ||
      choices.isEmpty)
    _invalid();
  final original = (index['master'] as List).cast<List<dynamic>>();
  if (original.isEmpty ||
      original.any(
        (row) => row.length != 5 || row[0] != 'original-$functionId',
      ))
    _invalid();
  final rows = <List<dynamic>>[];
  final used = <String>{};
  var position = 0;
  for (final checkpoint in index['checks'] as List) {
    final control = checkpoint['control'] as String;
    final choice = choices[control];
    if (choice == null) continue;
    if (!used.add(control)) _invalid();
    final edit = checkpoint['options'][choice];
    if (edit == null) _invalid();
    final from = edit['from'] as int, to = edit['to'] as int;
    if (from < position || from > to || to > original.length) _invalid();
    rows.addAll(original.getRange(position, from));
    final replacement = (edit['packets'] as List).cast<List<dynamic>>();
    if (replacement.any(
      (r) =>
          r.length != 5 ||
          (r[0] != -1 &&
              (r[0] is! String ||
                  ((r[0] as String).startsWith('original-') &&
                      r[0] != 'original-$functionId'))),
    ))
      _invalid();
    final delta =
        replacement.fold<int>(0, (sum, row) => sum + (row[3] as int)) -
        original
            .getRange(from, to)
            .fold<int>(0, (sum, row) => sum + (row[3] as int));
    if (delta != edit['frames']) _invalid();
    rows.addAll(replacement);
    position = to;
  }
  if (used.length != choices.length) _invalid();
  rows.addAll(original.skip(position));
  if (rows.length > 100000) _invalid();
  return rows;
}

List<int> _number(int value) {
  if (value < 128) return [value];
  for (var n = 2; n < 8; n++) {
    if (value < (1 << (5 * n + 1))) {
      return [
        256 - (1 << (8 - n)) + (value >> (6 * (n - 1))),
        for (var i = n - 2; i >= 0; i--) 128 + ((value >> (6 * i)) & 63),
      ];
    }
  }
  _invalid();
}

List<int> _table(int bits, int poly) => List.generate(256, (i) {
  var x = i << (bits - 8);
  for (var j = 0; j < 8; j++) {
    x = ((x << 1) & ((1 << bits) - 1)) ^ ((x >> (bits - 1)) != 0 ? poly : 0);
  }
  return x;
});
final _crc8 = _table(8, 7), _crc16 = _table(16, 0x8005);
int _checksum(Uint8List bytes, int end, {required bool header}) {
  var crc = 0;
  if (header) {
    for (var i = 0; i < end; i++) {
      crc = _crc8[bytes[i] ^ crc];
    }
  } else {
    for (var i = 0; i < end; i++) {
      crc = ((crc << 8) & 65535) ^ _crc16[bytes[i] ^ (crc >> 8)];
    }
  }
  return crc;
}

Uint8List rebaseSmartFrame(
  Uint8List old,
  int position,
  int samples,
  int priorWidth,
) {
  if (old.length < 10 ||
      old[0] != 255 ||
      (old[1] != 248 && old[1] != 249) ||
      (old[3] & 1) != 0)
    _invalid();
  final type = old[2] >> 4, rate = old[2] & 15, first = old[4];
  var width = 1;
  if (first >= 128) {
    width = 0;
    for (var n = 2; n <= 7; n++) {
      if ((first & (128 >> n)) == 0) {
        width = n;
        break;
      }
    }
  }
  final i = 4 + width;
  if (width == 0 || width != priorWidth || type == 0 || i + 2 >= old.length)
    _invalid();
  final extra = type == 6
      ? 1
      : type == 7
      ? 2
      : 0;
  final n = switch (type) {
    1 => 192,
    6 => old[i] + 1,
    7 => old[i] * 256 + old[i + 1] + 1,
    >= 8 => 256 << (type - 8),
    _ => 576 << (type - 2),
  };
  final end =
      i +
      extra +
      (rate == 12
          ? 1
          : (rate == 13 || rate == 14)
          ? 2
          : 0);
  if (end >= old.length - 2 ||
      n != samples ||
      _checksum(old, end, header: true) != old[end] ||
      _checksum(old, old.length - 2, header: false) !=
          old[old.length - 2] * 256 + old.last)
    _invalid();
  final number = _number(position);
  final head = Uint8List.fromList([
    255,
    249,
    old[2],
    old[3],
    ...number,
    ...old.getRange(i, end),
  ]);
  final result = Uint8List(old.length + number.length - width)
    ..setAll(0, head)
    ..[head.length] = _checksum(head, head.length, header: true)
    ..setRange(
      head.length + 1,
      old.length + number.length - width - 2,
      old,
      end + 1,
    );
  final crc = _checksum(result, result.length - 2, header: false);
  result[result.length - 2] = crc >> 8;
  result[result.length - 1] = crc & 255;
  return result;
}

Future<void> writeSmartFlac(
  File output,
  List<List<dynamic>> rows,
  Map<String, String> paths, {
  void Function()? check,
}) async {
  var count = 0, min = 65535, max = 0;
  for (final r in rows) {
    final n = r[3] as int;
    if (n < 1 || n > 65535) _invalid();
    if (n > max) max = n;
    if (n < min) min = n;
    count += n;
  }
  if (count <= 0 || count >= (1 << 36)) _invalid();
  if (min < 16) min = 16;
  if (max < 16) max = 16;
  final header = ByteData(42)
    ..setUint32(0, 0x664c6143)
    ..setUint32(4, 0x80000022)
    ..setUint16(8, min)
    ..setUint16(10, max)
    ..setUint64(18, (44100 << 44) | (1 << 41) | (15 << 36) | count);
  final handles = <String, RandomAccessFile>{};
  final sink = await output.open(mode: FileMode.write);
  try {
    await sink.writeFrom(header.buffer.asUint8List());
    var at = 0, size = 42;
    String? bufferedPath;
    var blockStart = 0;
    var block = Uint8List(0);
    final pending = BytesBuilder(copy: false);
    for (final row in rows) {
      check?.call();
      final int n = row[3] as int, oldSize = row[2] as int;
      if (oldSize <= 0 || oldSize > 65536) _invalid();
      final Uint8List packet;
      if (row[0] == -1) {
        packet = base64Decode(row[1] as String);
      } else {
        final path = paths[row[0]];
        if (path == null) _invalid();
        final offset = row[1] as int;
        if (offset < 0) _invalid();
        if (path != bufferedPath ||
            offset < blockStart ||
            offset + oldSize > blockStart + block.length) {
          final file = handles[path] ??= await File(path).open();
          await file.setPosition(offset);
          block = await file.read(1024 * 1024);
          blockStart = offset;
          bufferedPath = path;
        }
        if (offset + oldSize > blockStart + block.length) _invalid();
        packet = Uint8List.sublistView(
          block,
          offset - blockStart,
          offset - blockStart + oldSize,
        );
      }
      if (packet.length != oldSize) _invalid();
      final frame = rebaseSmartFrame(packet, at, n, row[4] as int);
      size += frame.length;
      if (size > _limit) _invalid();
      pending.add(frame);
      if (pending.length >= 512 * 1024) {
        await sink.writeFrom(pending.takeBytes());
      }
      at += n;
    }
    if (pending.isNotEmpty) await sink.writeFrom(pending.takeBytes());
    await sink.flush();
  } finally {
    await sink.close();
    for (final handle in handles.values) {
      await handle.close();
    }
  }
}
