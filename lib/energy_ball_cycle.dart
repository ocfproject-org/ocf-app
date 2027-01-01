// SPDX-License-Identifier: Apache-2.0

/// An independently authored visual exercise, not a recording cue map.
/// Normalize either the chosen self-paced duration or a typed preparation
/// block to this cycle. Unknown recordings must never acquire inferred cues.
enum EnergyBallPhase { heart, expanding, retained, withdrawing, withdrawn }

class EnergyBallCycleSample {
  const EnergyBallCycleSample(this.phase, this.expansion);
  final EnergyBallPhase phase;
  final double expansion;

  // REBAL is an optional additional circulating field, not a replacement
  // for the sphere. It begins once the sphere is established and ends when
  // the sphere has returned to its center.
  bool get rebalOverlay =>
      phase == EnergyBallPhase.retained ||
      phase == EnergyBallPhase.withdrawing;
}

class EnergyBallCycle {
  const EnergyBallCycle._();

  static const durationMs = 26000;
  static const expandStartMs = 3120;
  static const retainStartMs = 10920;
  static const withdrawStartMs = 21320;
  static const withdrawnStartMs = 25480;

  static int positionMs(double seconds, double durationSeconds) {
    if (!seconds.isFinite ||
        !durationSeconds.isFinite ||
        durationSeconds <= 0) {
      return 0;
    }
    return ((seconds / durationSeconds).clamp(0.0, 1.0) * durationMs).round();
  }

  static EnergyBallCycleSample atFraction(
    double fraction, {
    bool reducedMotion = false,
  }) => atPosition(
    fraction.isFinite ? (fraction.clamp(0.0, 1.0) * durationMs).round() : 0,
    reducedMotion: reducedMotion,
  );

  static EnergyBallCycleSample atPosition(
    int milliseconds, {
    bool reducedMotion = false,
  }) {
    final ms = milliseconds.clamp(0, durationMs);
    final phase = ms < expandStartMs
        ? EnergyBallPhase.heart
        : ms < retainStartMs
        ? EnergyBallPhase.expanding
        : ms < withdrawStartMs
        ? EnergyBallPhase.retained
        : ms < withdrawnStartMs
        ? EnergyBallPhase.withdrawing
        : EnergyBallPhase.withdrawn;
    final extent = switch (phase) {
      EnergyBallPhase.heart || EnergyBallPhase.withdrawn => 0.0,
      EnergyBallPhase.expanding =>
        (ms - expandStartMs) / (retainStartMs - expandStartMs),
      EnergyBallPhase.retained => 1.0,
      EnergyBallPhase.withdrawing =>
        1 - (ms - withdrawStartMs) / (withdrawnStartMs - withdrawStartMs),
    };
    return EnergyBallCycleSample(
      phase,
      reducedMotion ? (extent >= .5 ? 1.0 : 0.0) : extent,
    );
  }
}
