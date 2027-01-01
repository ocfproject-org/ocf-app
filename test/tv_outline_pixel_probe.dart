// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// In-memory composition evidence from the real TV painter and a synthetic
/// test surface. No screenshots are saved; sample the central top edge of the
/// actual primary focus rectangle, away from corners and control glyphs.
Future<int> brightFocusEdge(WidgetTester tester, Key boundaryKey) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey));
  final node = FocusManager.instance.primaryFocus!;
  final rect = node.rect.shift(-boundary.localToGlobal(Offset.zero));
  expect(rect.width, greaterThan(12));
  expect(rect.height, greaterThan(12));
  final result = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final left = (rect.left + rect.width * .35).ceil();
      final right = (rect.left + rect.width * .65).floor();
      final top = rect.top.ceil() - 7;
      var white = 0;
      for (var y = top; y < top + 7; y++) {
        for (var x = left; x < right; x++) {
          if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
          final offset = (y * image.width + x) * 4;
          if (data.getUint8(offset) >= 245 && data.getUint8(offset + 1) >= 245 &&
              data.getUint8(offset + 2) >= 245 && data.getUint8(offset + 3) >= 245) {
            white++;
          }
        }
      }
      return white;
    } finally {
      image.dispose();
    }
  });
  return result!;
}
