// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';

/// A second presentation of the same transport, never a second player.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    super.key,
    required this.title,
    required this.status,
    required this.paused,
    required this.open,
    required this.toggle,
  });

  final String title, status;
  final bool paused;
  final VoidCallback open;
  final VoidCallback? toggle;

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: copy.playerOpen,
              child: InkWell(
                onTap: open,
                child: Semantics(
                  button: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          semanticsLabel: copy.playerOpenNamed(title),
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(status, style: TextStyle(color: colors.onSurface)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: paused ? copy.playerResume : copy.clipPause,
            onPressed: toggle,
            icon: Icon(
              paused ? Icons.play_arrow : Icons.pause,
              semanticLabel: paused ? copy.playerResume : copy.clipPause,
            ),
          ),
        ],
      ),
    );
  }
}
