// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A successful download can finish on any screen. The notice belongs only
/// to the screen visible at completion; it must not follow the next route.
class DownloadCompletionNotice extends NavigatorObserver {
  OverlayEntry? _entry;
  Timer? _expiry;
  Route<dynamic>? _top;
  Object? _page;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (identical(topRoute, previousTopRoute)) return;
    _top = topRoute;
    dismiss();
  }

  /// Tabs and Create subpages can change within the root Navigator route.
  void pageChanged(Object page) {
    if (_page == page) return;
    _page = page;
    dismiss();
  }

  void show(String text) {
    final overlay = navigator?.overlay;
    if (overlay == null || !overlay.mounted) return;
    dismiss();
    final root = _top?.isFirst ?? true;
    final entry = OverlayEntry(
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        final scale = MediaQuery.textScalerOf(context).scale(14);
        final allowance = (scale - 14).clamp(0, 56) * 4;
        final size = MediaQuery.sizeOf(context);
        final rail =
            size.width >= 640 + allowance ||
            (size.width >= 520 + allowance && size.height < 340);
        final bottom = root && !rail ? 96.0 : 16.0;
        return Positioned(
          left: 16,
          right: 16,
          bottom: bottom + MediaQuery.paddingOf(context).bottom,
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Material(
                elevation: 6,
                color: colors.inverseSurface,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            text,
                            style: TextStyle(color: colors.onInverseSurface),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonTooltip,
                        icon: Icon(Icons.close, color: colors.onInverseSurface),
                        onPressed: dismiss,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    _entry = entry;
    overlay.insert(entry);
    _expiry = Timer(const Duration(seconds: 4), dismiss);
  }

  void dismiss() {
    _expiry?.cancel();
    _expiry = null;
    final entry = _entry;
    _entry = null;
    if (entry == null) return;
    entry.remove();
    entry.dispose();
  }
}
