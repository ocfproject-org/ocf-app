// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureType, DisplayFeatureState;

import 'package:material_ui/material_ui.dart';

/// Keep the existing Navigator and active playback state mounted while an
/// actual separating hinge/fold changes the available continuous viewport.
/// Flat, unobstructed folds and ordinary windows retain their full area.
/// A single safe pane is used until an intentional two-pane UI is designed;
/// no control or platform-view surface should straddle a physical hinge.
class FoldablePresentation extends StatelessWidget {
  const FoldablePresentation({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = Offset.zero & media.size;
    final obstructions = media.displayFeatures
        .where(
          (feature) =>
              (feature.type == DisplayFeatureType.hinge ||
                  feature.type == DisplayFeatureType.fold) &&
              (feature.bounds.shortestSide > 0 ||
                  feature.state == DisplayFeatureState.postureHalfOpened),
        )
        .map((feature) => feature.bounds);
    final panes = DisplayFeatureSubScreen.subScreensInBounds(
      screen,
      obstructions,
    ).where((pane) => pane.width > 0 && pane.height > 0).toList();
    // Largest continuous pane; stable top/leading tie to avoid switching
    // sides when equal. Flutter's splitter handles zero-width tabletop folds.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    panes.sort((a, b) {
      final area = (b.width * b.height).compareTo(a.width * a.height);
      if (area != 0) return area;
      final top = a.top.compareTo(b.top);
      return top != 0
          ? top
          : (rtl ? b.left.compareTo(a.left) : a.left.compareTo(b.left));
    });
    final pane = panes.isEmpty ? screen : panes.first;
    final margins = EdgeInsets.fromLTRB(
      pane.left,
      pane.top,
      screen.right - pane.right,
      screen.bottom - pane.bottom,
    );
    EdgeInsets local(EdgeInsets original) => EdgeInsets.fromLTRB(
      math.max(0, original.left - margins.left),
      math.max(0, original.top - margins.top),
      math.max(0, original.right - margins.right),
      math.max(0, original.bottom - margins.bottom),
    );
    final scoped = pane == screen
        ? media
        : media
              .removeDisplayFeatures(pane)
              .copyWith(
                size: pane.size,
                systemGestureInsets: local(media.systemGestureInsets),
                displayFeatures: [
                  for (final feature in media.displayFeatures)
                    if (pane.overlaps(feature.bounds))
                      DisplayFeature(
                        bounds: pane
                            .intersect(feature.bounds)
                            .shift(-pane.topLeft),
                        type: feature.type,
                        state: feature.state,
                      ),
                ],
              );
    // Stable tree on every posture, including no feature. Do not switch the
    // Navigator between parents or reset an editing/transport subtree.
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: margins,
        child: ClipRect(
          child: MediaQuery(data: scoped, child: child),
        ),
      ),
    );
  }
}
