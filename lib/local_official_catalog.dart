// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import 'offline_editions.dart';
import 'official.dart';

/// One offline catalog resolver for Browse and Favorites. Never refreshes or
/// downloads on its own; saved editions supplement the exact local list.
Future<List<OfficialAudio>> mergeLocalSavedEditions(
  Directory root,
  List<OfficialAudio> current,
) async {
  try {
    final saved = await OfflineEditionStore(root).savedRecordings();
    final byAsset = {for (final item in current) item.assetId: item};
    for (final item in saved) {
      byAsset.putIfAbsent(item.assetId, () => item);
    }
    return byAsset.values.toList()..sort((a, b) {
      final v1 = a.edition.split('.').map(int.tryParse).toList();
      final v2 = b.edition.split('.').map(int.tryParse).toList();
      for (var i = 0; i < 3; i++) {
        final order = (v2.elementAtOrNull(i) ?? 0).compareTo(
          v1.elementAtOrNull(i) ?? 0,
        );
        if (order != 0) return order;
      }
      return a.assetId.compareTo(b.assetId);
    });
  } catch (_) {
    return current;
  }
}

Future<List<OfficialAudio>> loadLocalOfficialCatalog(Directory root) async {
  var catalog = <OfficialAudio>[];
  try {
    catalog = await OfficialTransfer.cachedCatalog(root);
  } catch (_) {
    // A bad local cache does not hide the bundled list.
  }
  if (catalog.length <= 1) {
    try {
      final data = await rootBundle.load('assets/catalog/catalog.json');
      catalog = await OfficialAudio.browseInBackground(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {
      // Keep any independently cached legacy entry and offer Refresh.
    }
  }
  catalog = await mergeLocalSavedEditions(root, catalog);
  return catalog;
}
