// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'engine.dart';

const rainAmbienceAsset = 'assets/ambience/rain.flac';
const oceanAmbienceAsset = 'assets/ambience/ocean-surf.flac';
const rainFieldV1Asset = 'assets/ambience/rain-field-v1.flac';
const oceanFieldV1Asset = 'assets/ambience/ocean-field-v1.flac';
const seaFieldV1Asset = 'assets/ambience/sea-field-v1.flac';

String? mixAmbienceAsset(NoiseColor? sound) => switch (sound) {
  NoiseColor.rain => rainAmbienceAsset,
  NoiseColor.ocean => oceanAmbienceAsset,
  NoiseColor.rainFieldV1 => rainFieldV1Asset,
  NoiseColor.oceanFieldV1 => oceanFieldV1Asset,
  NoiseColor.seaFieldV1 => seaFieldV1Asset,
  _ => null,
};

/// Materialize only a bundled ambience clip in the app cache. It never
/// becomes a personal recording or a portable backup dependency.
Future<String> quickPlayAmbiencePath(
  Directory root,
  String asset, {
  AssetBundle? bundle,
}) async {
  final filename = switch (asset) {
    rainAmbienceAsset => 'rain.flac',
    oceanAmbienceAsset => 'ocean-surf.flac',
    rainFieldV1Asset => 'rain-field-v1.flac',
    oceanFieldV1Asset => 'ocean-field-v1.flac',
    seaFieldV1Asset => 'sea-field-v1.flac',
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
