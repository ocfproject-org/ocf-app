// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'tv_presentation.dart';

/// Adapts navigation and transport without moving the active page subtree.
class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.transport,
    required this.content,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget transport;
  final Widget content;

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell> {
  final _transportKey = GlobalKey();
  final _televisionRail = FocusNode(
    debugLabel: 'TV navigation rail',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final _railOutlineParts = List.generate(4, (_) => (
    icon: GlobalKey(), label: GlobalKey(),
  ), growable: false);
  bool _televisionFocusInitialized = false;

  @override
  void dispose() {
    _televisionRail.dispose();
    super.dispose();
  }

  void _initializeTelevisionFocus() {
    if (_televisionFocusInitialized) return;
    _televisionFocusInitialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      // Only establish initial focus. Never take it from an editing control,
      // a dialog, the user's remote input, or a restored route.
      final primary = FocusManager.instance.primaryFocus;
      if (primary != null && primary is! FocusScopeNode) return;
      final choices = _televisionRail.traversalDescendants.toList();
      if (choices.isEmpty) return;
      choices[widget.selectedIndex.clamp(0, choices.length - 1)].requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final l10n = ocfStrings(context);
        final destinations = [
          (Icons.play_arrow, l10n.tabPlay),
          (Icons.library_music_outlined, l10n.tabLibrary),
          (Icons.add_circle_outline, l10n.tabCreate),
          (Icons.settings_outlined, l10n.tabSettings),
        ];
        // Leave enough room for a readable single-column body beside the rail.
        // Large text expands the rail's labels; no device or OS assumptions.
        final labelSize = MediaQuery.textScalerOf(context).scale(14);
        final textAllowance = (labelSize - 14).clamp(0, 56) * 4;
        final rail =
            constraints.maxWidth >= 640 + textAllowance ||
            (constraints.maxWidth >= 520 + textAllowance &&
                constraints.maxHeight < 340);
        final television =
            MediaQuery.navigationModeOf(context) == NavigationMode.directional;
        if (television && rail) _initializeTelevisionFocus();
        final transport = KeyedSubtree(
          key: _transportKey,
          child: widget.transport,
        );
        return Row(
          children: [
            if (rail)
              SizedBox(
                height: constraints.maxHeight,
                child: _railNavigation(destinations, television),
              ),
            Expanded(
              key: const ValueKey('shell-page-column'),
              child: Column(
                children: [
                  if (rail) transport,
                  Expanded(
                    key: const ValueKey('shell-content'),
                    child: widget.content,
                  ),
                  if (!rail) transport,
                  if (!rail)
                    NavigationBar(
                      selectedIndex: widget.selectedIndex,
                      onDestinationSelected: widget.onSelected,
                      destinations: [
                        for (final (icon, label) in destinations)
                          NavigationDestination(icon: Icon(icon), label: label),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _railNavigation(
    List<(IconData, String)> destinations,
    bool television,
  ) {
    final desktopRail = !television &&
        (defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.windows);
    final navigation = FocusTraversalGroup(
      child: NavigationRail(
        scrollable: true,
        selectedIndex: widget.selectedIndex,
        onDestinationSelected: widget.onSelected,
        labelType: NavigationRailLabelType.all,
        destinations: [
          for (var index = 0; index < destinations.length; index++)
            NavigationRailDestination(
              icon: television ? KeyedSubtree(
                key: _railOutlineParts[index].icon,
                child: Icon(destinations[index].$1),
              ) : Icon(destinations[index].$1),
              label: television ? KeyedSubtree(
                key: _railOutlineParts[index].label,
                child: Text(destinations[index].$2),
              ) : desktopRail ? Semantics(
                // NavigationRail supplies the actual InkWell activation and
                // selected state, but its destination omits enabled/button
                // flags. On desktop AT-SPI this otherwise exposes a disabled
                // panel despite ordinary pointer/keyboard navigation working.
                // Merge those flags into the same destination, do not create
                // a second gesture or change the visual/focus layout.
                enabled: true,
                button: true,
                child: Text(destinations[index].$2),
              ) : Text(destinations[index].$2),
            ),
        ],
      ),
    );
    return television
        ? Focus(focusNode: _televisionRail, child: TelevisionRailOutlineScope(
            parts: _railOutlineParts, child: navigation,
          ))
        : navigation;
  }
}
