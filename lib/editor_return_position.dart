// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

/// Keeps a nested editor from restoring the previously focused name field and
/// scrolling it into view. Preserve the stable card's viewport coordinate, not
/// a mutable list index or a title that may change. Lazy children may not yet
/// be mounted on return; restore the old pixels first, then correct the anchor.
class EditorReturnPosition {
  EditorReturnPosition._(this.controller, this.anchor, this.pixels, this.top);
  final ScrollController controller;
  final GlobalKey? anchor;
  final double pixels;
  final double? top;

  static double? _top(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero).dy
        : null;
  }

  static EditorReturnPosition capture(
    ScrollController scroll, [
    GlobalKey? card,
  ]) {
    final result = EditorReturnPosition._(
      scroll,
      card,
      scroll.hasClients ? scroll.offset : 0,
      _top(card),
    );
    // Route focus otherwise remembers a TextField above the user's current
    // view. Do not request any subsequent text input focus automatically.
    FocusManager.instance.primaryFocus?.unfocus(
      disposition: UnfocusDisposition.scope,
    );
    return result;
  }

  void restore(bool Function() mounted) {
    void jump(double value) {
      if (!mounted() || !controller.hasClients) return;
      final position = controller.position;
      final target = value
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      if ((position.pixels - target).abs() > 0.5) controller.jumpTo(target);
    }

    if (!mounted() || !controller.hasClients) return;
    final returnedPixels = controller.offset;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted() ||
          !controller.hasClients ||
          (controller.offset - returnedPixels).abs() > .5)
        return;
      jump(pixels);
      final restoredPixels = controller.offset;
      // The first jump can remount lazy ListView cards. Correct for resized
      // rows/changed text without forcing the entire card to the viewport top.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted() ||
            !controller.hasClients ||
            (controller.offset - restoredPixels).abs() > .5)
          return;
        // Do not pull the viewport back if the listener has already scrolled.
        final current = _top(anchor);
        if (top != null && current != null)
          jump(controller.offset + current - top!);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
