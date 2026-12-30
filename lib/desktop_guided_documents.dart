// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import 'desktop_file_selector.dart';
import 'media.dart';
import 'paths_model.dart';
import 'portable_store_access.dart';

const _maxDesign = 16 * 1024 * 1024;
const _maxImage = 12 * 1024 * 1024;
const _maxEmbedded = 3 * 1024 * 1024;
const _chunk = 24576;
const _originalSymbols = [
  'thought',
  'concern',
  'distraction',
  'pain',
  'physical',
  'money',
  'work',
  'stress',
  'fear',
  'time',
  'relationship',
  'memory',
];
const _currentSymbols = [..._originalSymbols, 'expectations'];

bool _keys(Map<Object?, Object?> o, Set<String> allowed, {bool exact = true}) =>
    o.keys.every(allowed.contains) && (!exact || o.length == allowed.length);
bool _color(Object? v) =>
    v is String && RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(v);

String? _mime(Uint8List b) {
  if (b.length < 12) return null;
  bool at(int offset, List<int> sig) =>
      List.generate(sig.length, (i) => b[offset + i] == sig[i]).every((x) => x);
  if (at(0, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
    return 'image/png';
  if (at(0, [0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (at(0, [0x52, 0x49, 0x46, 0x46]) && at(8, [0x57, 0x45, 0x42, 0x50]))
    return 'image/webp';
  return null;
}

Future<Uint8List> _readBounded(Stream<List<int>> chunks, int cap) async {
  final b = BytesBuilder(copy: false);
  await for (final chunk in chunks) {
    if (b.length + chunk.length > cap)
      throw const FormatException('Document bounds');
    b.add(chunk);
  }
  if (b.isEmpty) throw const FormatException('Empty document');
  return b.takeBytes();
}

Future<bool> _picture(Object? value, int maximum) async {
  if (value == null || value == '') return true;
  if (value is! String || value.length > 5000000) return false;
  final comma = value.indexOf(',');
  if (comma < 0) return false;
  final prefix = value.substring(0, comma);
  if (!{'data:image/png;base64', 'data:image/webp;base64'}.contains(prefix))
    return false;
  try {
    final bytes = base64Decode(value.substring(comma + 1));
    if (bytes.length > _maxEmbedded ||
        _mime(bytes) != prefix.substring(5, prefix.indexOf(';')))
      return false;
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        return descriptor.width >= 1 &&
            descriptor.height >= 1 &&
            descriptor.width <= maximum &&
            descriptor.height <= maximum;
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  } catch (_) {
    return false;
  }
}

/// Closed v1/v2 design format, matching the Android native document boundary.
/// The caller supplies only explicitly selected documents or the fixed private
/// local design. No URLs or paths cross the viewer boundary.
Future<bool> validateDesktopBoxDesign(String raw) async {
  if (raw.length > _maxDesign || utf8.encode(raw).length > _maxDesign)
    return false;
  try {
    final o = jsonDecode(raw);
    if (o is! Map || !_keys(o, {'version', 'paint', 'catalog', 'chosen'}))
      return false;
    final version = o['version'];
    if (version is! int || !{1, 2}.contains(version)) return false;
    final symbols = version == 1 ? _originalSymbols : _currentSymbols;
    final paint = o['paint'];
    if (paint is! Map ||
        !_keys(paint, {
          'shell',
          'metal',
          'inside',
          'grain',
          'image',
          'title',
        }, exact: false) ||
        !_color(paint['shell']) ||
        !_color(paint['metal']) ||
        !_color(paint['inside']) ||
        !{'lapis', 'wood', 'marble', 'custom'}.contains(paint['grain']) ||
        paint['title'] is! String ||
        (paint['title'] as String).length > 64 ||
        !await _picture(paint['image'], 1024) ||
        (paint['grain'] == 'custom' &&
            (paint['image'] is! String || (paint['image'] as String).isEmpty)))
      return false;
    final catalog = o['catalog'];
    if (catalog is! List ||
        catalog.length < symbols.length ||
        catalog.length > symbols.length + 12)
      return false;
    for (var i = 0; i < catalog.length; i++) {
      final item = catalog[i];
      final allowed = {
        'id',
        'label',
        'color',
        'customLabel',
        if (i >= symbols.length) ...['glyph', 'image'],
        if (i >= symbols.length && version == 2) ...['shape', 'inscription'],
      };
      if (item is! Map ||
          !_keys(item, allowed, exact: false) ||
          item['id'] != (i < symbols.length ? symbols[i] : 'personal') ||
          item['label'] is! String ||
          (item['label'] as String).isEmpty ||
          (item['label'] as String).length > 32 ||
          (item['color'] != null && !_color(item['color'])) ||
          (item.containsKey('customLabel') && item['customLabel'] is! bool))
        return false;
      if (i >= symbols.length) {
        if (item['glyph'] is! String ||
            (item['glyph'] as String).length > 4 ||
            !await _picture(item['image'], 320))
          return false;
        if (item.containsKey('shape') &&
            (item['shape'] is! String ||
                !RegExp(r'^[a-z][a-z0-9_-]{0,31}$')
                    .hasMatch(item['shape'] as String)))
          return false;
        if (item.containsKey('inscription') &&
            (item['inscription'] is! String ||
                (item['inscription'] as String).length > 32 ||
                (item['inscription'] as String).codeUnits.any((c) => c < 32)))
          return false;
      }
    }
    final chosen = o['chosen'];
    return chosen is List &&
        chosen.length <= symbols.length &&
        chosen.every((i) => i is int && i >= 0 && i < catalog.length) &&
        chosen.toSet().length == chosen.length;
  } catch (_) {
    return false;
  }
}

Future<String> _reencode(Uint8List bytes, int maximum) async {
  if (_mime(bytes) == null) throw const FormatException('Unsupported raster');
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width < 1 ||
          descriptor.height < 1 ||
          descriptor.width > 16384 ||
          descriptor.height > 16384 ||
          descriptor.width * descriptor.height > 64 * 1024 * 1024) {
        throw const FormatException('Raster bounds');
      }
      // Re-encode as a PNG. A high-entropy source may exceed the 3 MiB
      // embedded limit at 1024px; shrink safely rather than preserve metadata.
      for (var cap = maximum; cap >= 160; cap = (cap * .75).floor()) {
        final factor = math.min(
          1.0,
          cap / math.max(descriptor.width, descriptor.height),
        );
        final codec = await descriptor.instantiateCodec(
          targetWidth: math.max(1, (descriptor.width * factor).floor()),
          targetHeight: math.max(1, (descriptor.height * factor).floor()),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final data = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (data != null && data.lengthInBytes <= _maxEmbedded) {
              return 'data:image/png;base64,${base64Encode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes))}';
            }
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
      throw const FormatException('Encoded raster bounds');
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<void> _atomicDesktopExport(File target, String raw) async {
  final type = await FileSystemEntity.type(target.path, followLinks: false);
  if (type != FileSystemEntityType.notFound &&
      type != FileSystemEntityType.file) {
    throw const FormatException('Invalid export target');
  }
  final temp = await target.parent.createTemp('.ocf-guided-export-');
  try {
    final file = await File('${temp.path}/document')
        .writeAsString(raw, flush: true);
    // Same volume; only the user-selected destination is replaced.
    await file.rename(target.path);
  } finally {
    await temp.delete(recursive: true);
  }
}

class DesktopGuidedDocuments {
  DesktopGuidedDocuments(this.id, this._view);
  final int id;
  final MethodChannel _view;
  static const _host = MethodChannel(
    'org.ocfproject.ocf/desktop-guided-native',
  );
  bool busy = false, _closed = false;

  void dispose() {
    _closed = true;
  }

  Future<void> _signal(String name, Object? value) async {
    if (!_closed)
      await _host.invokeMethod<void>('documentEvent', {
        'id': id,
        'name': name,
        'value': value,
      });
  }

  Future<bool> _send(String method, [Object? payload]) async =>
      !_closed && await _view.invokeMethod<bool>(method, payload) == true;

  Future<String?> _snapshot() async {
    final length = await _view.invokeMethod<int>('snapshotDesign');
    if (length == null || length < 1 || length > _maxDesign) return null;
    final out = StringBuffer();
    try {
      for (var offset = 0; offset < length;) {
        if (_closed) return null;
        final size = math.min(_chunk, length - offset);
        final part = await _view.invokeMethod<String>('designChunk', {
          'offset': offset,
          'size': size,
        });
        if (part == null || part.isEmpty || part.length > size) return null;
        out.write(part);
        offset += part.length;
      }
      final raw = out.toString();
      return await validateDesktopBoxDesign(raw) ? raw : null;
    } finally {
      if (!_closed) await _send('clearSnapshot');
    }
  }

  Future<bool> _receive(String kind, String data) async {
    if (!await _send('receiveStart', kind)) return false;
    var offset = 0;
    while (offset < data.length && !_closed) {
      var end = math.min(offset + _chunk, data.length);
      if (end < data.length &&
          data.codeUnitAt(end - 1) >= 0xd800 &&
          data.codeUnitAt(end - 1) <= 0xdbff)
        end--;
      if (!await _send('receiveChunk', data.substring(offset, end)))
        return false;
      offset = end;
    }
    if (_closed || !await _send('receiveFinish')) return false;
    for (var i = 0; i < 240 && !_closed; i++) {
      final raw = await _view.invokeMethod<String>('receiveResult');
      if (raw == 'ok') return true;
      if (raw != 'pending') return false;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return false;
  }

  Future<String?> _localRead(Directory root) async => PortableStoreAccess.read(
    root,
    () async {
      final file = File('${root.path}/stillwater-light-box-v1.json');
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file)
        return null;
      final raw = utf8.decode(await _readBounded(file.openRead(), _maxDesign));
      return await validateDesktopBoxDesign(raw) ? raw : null;
    },
  );

  Future<bool> _localWrite(Directory root, String raw) async =>
      PortableStoreAccess.write(root, () async {
        final file = File('${root.path}/stillwater-light-box-v1.json');
        final type = await FileSystemEntity.type(file.path, followLinks: false);
        if (type != FileSystemEntityType.notFound &&
            type != FileSystemEntityType.file)
          return false;
        final tmp = await root.createTemp('.guided-box-');
        try {
          final selected = await File('${tmp.path}/design')
              .writeAsString(raw, flush: true);
          await selected.rename(file.path);
          return true;
        } finally {
          await tmp.delete(recursive: true);
        }
      });

  /// Explicit renderer command or a user-selected host operation. The document
  /// service never accepts a caller-provided filesystem path or external URL.
  Future<bool> operate(String kind) async {
    if (_closed ||
        busy ||
        !{
          'texture',
          'picture',
          'import',
          'save',
          'restore',
          'export',
        }.contains(kind))
      return false;
    busy = true;
    var ok = false, message = 'load_failed', picker = false;
    try {
      await _send('pause');
      await _signal('manual', null);
      if (kind == 'restore') {
        final root = (await ManagedLibrary.open()).root;
        final raw = await _localRead(root);
        if (raw == null) {
          message = 'no_private_design';
          return false;
        }
        ok = await _receive('design', raw);
        message = ok ? 'private_restored' : 'load_failed';
      } else if (kind == 'save' || kind == 'export') {
        final raw = await _snapshot();
        if (raw == null) {
          message = 'design_unsupported';
          return false;
        }
        if (kind == 'save') {
          ok = await _localWrite((await ManagedLibrary.open()).root, raw);
          message = ok ? 'private_saved' : 'design_save_failed';
        } else {
          picker = true;
          await _signal('pickerActive', true);
          final selected = await desktopFileSelector().getSaveLocation(
            acceptedTypeGroups: [
              const XTypeGroup(label: 'JSON', extensions: ['json']),
            ],
            options: const SaveDialogOptions(
              suggestedName: 'OCF Energy Conversion Box.json',
            ),
          );
          if (selected == null || _closed) {
            message = 'no_export';
            return false;
          }
          if (!selected.path.toLowerCase().endsWith('.json')) {
            message = 'export_failed';
            return false;
          }
          final target = File(selected.path);
          final type = await FileSystemEntity.type(
            target.path,
            followLinks: false,
          );
          if (type != FileSystemEntityType.notFound &&
              type != FileSystemEntityType.file) {
            message = 'export_failed';
            return false;
          }
          await _atomicDesktopExport(target, raw);
          ok = true;
          message = 'exported';
        }
      } else {
        picker = true;
        await _signal('pickerActive', true);
        final image = kind != 'import';
        final selected = await desktopFileSelector().openFile(
          acceptedTypeGroups: [
            image
                ? const XTypeGroup(
                    label: 'Image',
                    extensions: ['png', 'jpg', 'jpeg', 'webp'],
                  )
                : const XTypeGroup(label: 'JSON', extensions: ['json']),
          ],
        );
        if (selected == null || _closed) {
          message = 'no_file';
          return false;
        }
        final bytes = await _readBounded(
          selected.openRead(),
          image ? _maxImage : _maxDesign,
        );
        if (image) {
          final png = await _reencode(bytes, kind == 'texture' ? 1024 : 320);
          ok = await _receive(kind, png);
          message = ok ? 'picture_loaded' : 'load_failed';
        } else {
          final raw = utf8.decode(bytes);
          if (!await validateDesktopBoxDesign(raw)) {
            message = 'design_unsupported';
            return false;
          }
          ok = await _receive('design', raw);
          message = ok ? 'design_imported' : 'load_failed';
        }
      }
      return ok;
    } catch (_) {
      return false;
    } finally {
      try {
        if (picker) await _signal('pickerActive', false);
        if (!_closed)
          await _send('operationDone', {'ok': ok, 'message': message});
      } catch (_) {
        /* View changed or closed while the picker was open. */
      }
      busy = false;
    }
  }
}

/// Desktop Paths import/export reuses existing bounded path-map validation.
/// Shared route selects this implementation only after host admission.
class DesktopPathsMapFiles {
  const DesktopPathsMapFiles();
  Future<PathsMap?> pick() async {
    final file = await desktopFileSelector().openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (file == null) return null;
    return PathsMap.decode(
      utf8.decode(await _readBounded(file.openRead(), 65536)),
    );
  }

  Future<bool> export(PathsMap map) async {
    final validated = PathsMap.decode(map.encode());
    final result = await desktopFileSelector().getSaveLocation(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
      options: const SaveDialogOptions(suggestedName: 'OCF Paths.json'),
    );
    if (result == null || !result.path.toLowerCase().endsWith('.json'))
      return false;
    final file = File(result.path);
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file)
      return false;
    await _atomicDesktopExport(file, validated.encode());
    return true;
  }
}
