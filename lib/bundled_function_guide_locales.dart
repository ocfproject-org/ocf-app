// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';

import 'function_guide_locales.dart';

const _index = 'assets/catalog/documentation-index.json';
const _reviewedPrefix = 'assets/catalog/function-locales-reviewed/';

/// Loads only the packaged, reviewed overlay directory. Translation drafts
/// are never considered, even if their locale matches the device.
Future<FunctionGuideLocales> loadBundledFunctionGuideLocales(
  AssetBundle bundle,
) async {
  List<int> bytes(ByteData data) =>
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  var result = FunctionGuideLocales.fromDocumentationIndex(
    bytes(await bundle.load(_index)),
  );
  final manifest = await AssetManifest.loadFromAssetBundle(bundle);
  final packs = manifest.listAssets().where((path) {
    if (!path.startsWith(_reviewedPrefix) || !path.endsWith('.json')) {
      return false;
    }
    final tag = path.substring(_reviewedPrefix.length, path.length - 5);
    return normalizeFunctionGuideLocale(tag) == tag;
  }).toList()..sort();
  for (final path in packs) {
    try {
      final tag = path.substring(_reviewedPrefix.length, path.length - 5);
      final next = result.withReviewedPack(bytes(await bundle.load(path)));
      if (next.availableLocales.contains(tag) &&
          !result.availableLocales.contains(tag)) {
        result = next;
      }
    } on FormatException {
      // A rejected pack must not make the English guide unavailable.
    }
  }
  return result;
}
