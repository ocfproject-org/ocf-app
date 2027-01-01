// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/adaptive_shell.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/tv_presentation.dart';

/// Measure only the newly painted white pixels in the top edge band of the
/// actual destination's bounds, not existing text/icon or selected tint.
Future<({int left, int right, int count})> _outlineEdge(
  WidgetTester tester,
  Key key,
  Rect rect, {
  bool bottom = false,
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final local = rect.shift(-boundary.localToGlobal(Offset.zero));
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      var left = image.width, right = -1, count = 0;
      final startY = bottom ? local.bottom.ceil() : local.top.ceil() - 7;
      for (var y = startY; y < startY + 7; y++) {
        for (var x = local.left.ceil(); x < local.right.floor(); x++) {
          if (y < 0 || y >= image.height || x < 0 || x >= image.width) continue;
          final offset = (y * image.width + x) * 4;
          if (bytes.getUint8(offset) >= 254 &&
              bytes.getUint8(offset + 1) >= 254 &&
              bytes.getUint8(offset + 2) >= 254 &&
              bytes.getUint8(offset + 3) >= 254) {
            if (x < left) left = x;
            if (x > right) right = x;
            count++;
          }
        }
      }
      return (left: left, right: right, count: count);
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  for (final (brightness, scale) in [
    (Brightness.dark, 2.0),
    (Brightness.light, 1.2),
  ]) {
    testWidgets(
      'TV rail Create focus aligns to actual whole destination while Play remains selected: $brightness/$scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        const frame = Key('rail-composited-frame');
        int selected = 0;
        await tester.pumpWidget(
          RepaintBoundary(
            key: frame,
            child: MaterialApp(
              theme: ocfTheme(brightness, television: true),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: TelevisionPresentation(child: child!),
              ),
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (_, setState) => AdaptiveShell(
                    selectedIndex: selected,
                    onSelected: (index) => setState(() => selected = index),
                    transport: const SizedBox.shrink(),
                    content: Text('Page $selected'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = find.text('Create');
        final ink = find.ancestor(
          of: label,
          matching: find.byWidgetPredicate((w) => w is InkResponse),
        );
        expect(ink, findsOneWidget);
        final tile = tester.getRect(ink);
        final icon = tester.getRect(find.byIcon(Icons.add_circle_outline));
        final text = tester.getRect(label);
        final rail = tester.getRect(find.byType(NavigationRail));
        final visual = icon.expandToInclude(text);
        print(
          'Rail geometry tile=${tile.width}x${tile.height} visual=${visual.width}x${visual.height} vertical margins=${visual.top - tile.top}/${tile.bottom - visual.bottom}',
        );
        final padding = visual.top - tile.top < tile.bottom - visual.bottom
            ? visual.top - tile.top
            : tile.bottom - visual.bottom;
        final balanced = Rect.fromLTRB(
          tile.left,
          visual.top - padding,
          tile.right,
          visual.bottom + padding,
        );
        expect(
          balanced.bottom,
          lessThan(tile.bottom),
          reason: 'Measured inter-destination whitespace must not skew the visible focus cue',
        );
        final before = await _outlineEdge(tester, frame, tile);
        final beforeBottom = await _outlineEdge(
          tester,
          frame,
          balanced,
          bottom: true,
        );
        expect(before.count, 0);
        for (var i = 0; i < 2; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
        }
        expect(selected, 0);
        expect(
          tester
              .widget<NavigationRail>(find.byType(NavigationRail))
              .selectedIndex,
          0,
        );
        expect(find.text('Page 0'), findsOneWidget);
        final focus = FocusManager.instance.primaryFocus!.rect;
        expect(
          focus,
          tile,
          reason: 'Whole actual InkResponse is the focus target',
        );
        expect(focus.left, lessThanOrEqualTo(icon.left));
        expect(focus.right, greaterThanOrEqualTo(icon.right));
        expect(focus.top, lessThanOrEqualTo(icon.top));
        expect(focus.bottom, greaterThanOrEqualTo(text.bottom));
        expect(focus.center.dx, closeTo(rail.center.dx, 1));
        expect(icon.center.dx, closeTo(focus.center.dx, 1));
        expect(text.center.dx, closeTo(focus.center.dx, 1));
        final after = await _outlineEdge(tester, frame, balanced);
        expect(after.count, greaterThan(0));
        expect(
          (after.left + after.right) / 2,
          closeTo(tile.center.dx, 1.5),
          reason: 'Actual composited focus outline is horizontally centered on the tile',
        );
        final bottom = await _outlineEdge(
          tester,
          frame,
          balanced,
          bottom: true,
        );
        expect(
          bottom.count - beforeBottom.count,
          greaterThan(tile.width * 2),
          reason: 'Composited lower outline centers the real icon and label, not trailing row spacing',
        );
        expect((bottom.left + bottom.right) / 2, closeTo(tile.center.dx, 1.5));
        final trailing = await _outlineEdge(tester, frame, tile, bottom: true);
        expect(
          trailing.count,
          lessThan(tile.width * 2),
          reason: 'No stale broad outline over trailing spacing',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(selected, 2);
        expect(find.text('Page 2'), findsOneWidget);
      },
    );
  }
}
