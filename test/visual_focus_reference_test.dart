// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/visual_focus_reference.dart';

void main() {
  test(
    'hash-bound multi-component hold profiles preserve ramps and families',
    () {
      expect(visualFocusReferences.map((p) => p.holdIndex), [2, 0, 2, 4, 4]);
      expect(visualFocusReferences.map((p) => p.holdSeconds), [
        965,
        1800,
        1165,
        1140,
        1095,
      ]);
      for (final p in visualFocusReferences) {
        expect(p.presetSha256, matches(r'^[0-9a-f]{64}$'));
        expect(p.id, endsWith('.yaml'));
        expect(p.components.length, greaterThan(2));
        final frame = p.analysisFrame(4);
        expect(frame, hasLength(1024));
        expect(frame, isNot(p.analysisFrame(7)));
        for (var i = 0; i < frame.length; i += 2) {
          expect(frame[i], frame[i + 1]);
          expect(frame[i], inInclusiveRange(-0.24, 0.24));
        }
      }
      final ramp = visualFocusReferences.first.components.first;
      expect(ramp.startHz, 4.057);
      expect(ramp.endHz, 3.886);
      expect(ramp.cycles(965, 965), closeTo((4.057 + 3.886) * 965 / 2, 1e-9));
      expect(
        visualFocusReferences[1].components
            .where((c) => c.kind == VisualFocusComponentKind.sam)
            .map((c) => c.startHz),
        [40, 40, 40],
      );
      expect(
        visualFocusReferences[2].components.map((c) => c.startHz),
        containsAll([0.75, 1.5, 4, 10]),
      );
      expect(
        visualFocusReferences[2].components.last.kind,
        VisualFocusComponentKind.stereoLfo,
      );
    },
  );
}
