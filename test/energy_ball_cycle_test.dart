// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/energy_ball_cycle.dart';

void main() {
  test('visual phase is deterministic across chosen durations, paused seek and loop', () {
    for (final seconds in [10.0, 60.0, 1200.0, 1800.0, 3600.0]) {
      EnergyBallCycleSample at(double fraction, {bool reduced = false}) =>
          EnergyBallCycle.atPosition(EnergyBallCycle.positionMs(seconds * fraction, seconds), reducedMotion: reduced);
      expect(at(0).phase, EnergyBallPhase.heart);
      expect(at(.27).phase, EnergyBallPhase.expanding);
      expect(at(.27).expansion, closeTo(.5, 1e-8));
      expect(at(.6).phase, EnergyBallPhase.retained);
      expect(at(.6).expansion, 1);
      expect(at(.6).rebalOverlay, isTrue);
      expect(at(.9).phase, EnergyBallPhase.withdrawing);
      expect(at(.9).expansion, closeTo(.5, 1e-8));
      expect(at(.9).rebalOverlay, isTrue);
      expect(at(1).phase, EnergyBallPhase.withdrawn);
      expect(at(1).expansion, 0);
      expect(at(1).rebalOverlay, isFalse);
      expect(at(0).expansion, 0); // loop/reset and backward seek
      expect(at(-1).expansion, 0);
      expect(at(.20, reduced: true).expansion, 0);
      expect(at(.35, reduced: true).expansion, 1);
    }
    expect(EnergyBallCycle.positionMs(double.nan, 60), 0);
    expect(EnergyBallCycle.positionMs(30, 0), 0);
  });
}
