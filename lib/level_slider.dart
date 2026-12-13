// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

const ocfVolumeLabel = 'OCF volume';
const ocfVolumeHelp =
    'Changes OCF audio only. Use your device controls for system volume.';
const sleepTimerHelp =
    'Counts down only while playback runs. Pausing also pauses the timer.';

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
    return MergeSemantics(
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
  }
}
