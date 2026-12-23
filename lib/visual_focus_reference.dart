// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;
import 'dart:typed_data';

part 'visual_focus_reference_data.dart';

enum VisualFocusComponentKind { pair, sam, tremolo, stereoLfo }

class VisualFocusComponent {
  const VisualFocusComponent(this.kind, this.startHz, this.endHz, this.weight);

  final VisualFocusComponentKind kind;
  final double startHz, endHz, weight;

  // Integral of the referenced linear rate ramp, in cycles.
  double cycles(double phaseSeconds, double durationSeconds) =>
      startHz * phaseSeconds +
      (endHz - startHz) * phaseSeconds * phaseSeconds / (2 * durationSeconds);
}

class VisualFocusReference {
  const VisualFocusReference(
    this.id,
    this.presetSha256,
    this.holdIndex,
    this.holdSeconds,
    this.components,
  );

  final String id, presetSha256;
  final int holdIndex, holdSeconds;
  final List<VisualFocusComponent> components;

  /// Reference phases run 160x slower than the canonical model. This is
  /// deliberately not an audible reconstruction, a playback-phase claim, or
  /// a literal screen brightness driver. Reference starts at manual choice.
  Float32List analysisFrame(double referenceSeconds) {
    final safe = referenceSeconds.isFinite && referenceSeconds >= 0
        ? referenceSeconds
        : 0.0;
    final t = (safe / 160).clamp(0.0, holdSeconds.toDouble());
    var total = 0.0;
    var weighted = 0.0;
    for (final component in components) {
      total += component.weight;
      weighted +=
          component.weight *
          math.sin(2 * math.pi * component.cycles(t, holdSeconds.toDouble()));
    }
    final envelope = 0.17 + 0.07 * (total == 0 ? 0 : weighted / total);
    final samples = Float32List(1024);
    for (var frame = 0; frame < samples.length ~/ 2; frame++) {
      final sample = envelope * math.sin(2 * math.pi * 160 * frame / 48000);
      samples[frame * 2] = sample;
      samples[frame * 2 + 1] = sample;
    }
    return samples;
  }
}
