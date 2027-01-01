// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

String levelDisplay(double value) => '${(value * 100).round()}%';

/// Reuses percentage semantics and the platform's native slider interactions.
class LevelSlider extends StatelessWidget {
  const LevelSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.semanticPercent,
  });

  final String label;
  final double value;
  final ValueChanged<double>? onChanged;
  final String Function(int)? semanticPercent;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    final control = MergeSemantics(
      child: Semantics(
        label: label,
        child: Slider(
          value: value,
          semanticFormatterCallback: (level) =>
              semanticPercent?.call((level * 100).round()) ??
              '${(level * 100).round()} percent',
          // Repeated keyboard or assistive-technology steps can leave a tiny
          // positive remainder at 0%. Treat only numeric noise as exact mute.
          onChanged: change == null
              ? null
              : (level) => change(level < 1e-12 ? 0.0 : level),
        ),
      ),
    );
    // The television focus ring is painted outside the native slider bounds.
    // Reserve room for its full stroke so adjacent labels stay unobscured.
    return MediaQuery.navigationModeOf(context) == NavigationMode.directional
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: control,
          )
        : control;
  }
}
