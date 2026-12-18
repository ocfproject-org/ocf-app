// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

/// Materialize only a bundled ambience clip in the app cache. It never
/// becomes a personal recording or a portable backup dependency.
Future<String> quickPlayAmbiencePath(
  Directory root,
  String asset, {
  AssetBundle? bundle,
}) async {
  final filename = switch (asset) {
    'assets/ambience/rain.flac' => 'rain.flac',
    'assets/ambience/ocean-surf.flac' => 'ocean-surf.flac',
    _ => throw ArgumentError.value(asset, 'asset'),
  };
  final data = await (bundle ?? rootBundle).load(asset);
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final sha = sha256.convert(bytes).toString();
  final cache = await Directory('${root.path}/cache/quick-play-ambience')
      .create(recursive: true);
  final target = File('${cache.path}/$sha-$filename');
  if (await target.exists() &&
      await target.length() == bytes.length &&
      (await sha256.bind(target.openRead()).first).toString() == sha) {
    return target.path;
  }
  final temporary = await cache.createTemp('.incoming-');
  try {
    final staged = await File('${temporary.path}/$filename')
        .writeAsBytes(bytes, flush: true);
    await staged.rename(target.path);
    return target.path;
  } finally {
    await temporary.delete(recursive: true);
  }
}
