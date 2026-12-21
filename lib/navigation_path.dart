// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';

/// Compact, wrapping context for child pages. The consistent app-bar arrow
/// provides one-level Up navigation; the path is descriptive, not a second nav.
class NavigationPath extends StatelessWidget {
  const NavigationPath(this.segments, {super.key, this.semanticLabel});

  final List<String> segments;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        label: semanticLabel ?? ocfStrings(context)
            .settingsLocationSemantics(segments.join(', ')),
        excludeSemantics: true,
        child: Text(
          segments.join(' › '),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// A named app-bar Back action for platforms that do not expose the
/// framework's default Back tooltip to assistive technology.
class NamedPageBack extends StatelessWidget {
  const NamedPageBack(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => Navigator.maybePop(context),
    tooltip: label,
    icon: Icon(Icons.adaptive.arrow_back, semanticLabel: label),
  );
}
