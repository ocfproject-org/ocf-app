// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/labs_measured_stereo.dart';

void main() {
  test('layer selection follows both carriers and never the list index', () {
    const chosen = (leftHz: 198.0, rightHz: 202.0);
    const other = (leftHz: 298.0, rightHz: 302.0);
    const one = LabsMeasuredStereoReading(pairs: [chosen]);
    expect(one.pairForSelection(null), chosen);
    const multi = LabsMeasuredStereoReading(pairs: [chosen, other]);
    expect(multi.pairForSelection(null), isNull);
    expect(multi.selectablePairs, [chosen, other]);
    const reordered = LabsMeasuredStereoReading(
      pairs: [other, (leftHz: 198.05, rightHz: 201.94)],
    );
    expect(reordered.pairForSelection(chosen), reordered.pairs.last);
    expect(reordered.pairForSelection((leftHz: 201, rightHz: 205)), isNull);
    expect(
      const LabsMeasuredStereoReading(pairs: [other]).pairForSelection(chosen),
      isNull,
    );
    const ambiguous = LabsMeasuredStereoReading(
      pairs: [chosen],
      ambiguous: true,
    );
    expect(ambiguous.selectablePairs, isEmpty);
    expect(ambiguous.pairForSelection(chosen), isNull);
    const duplicate = LabsMeasuredStereoReading(
      pairs: [chosen, (leftHz: 198.1, rightHz: 202.1)],
    );
    expect(duplicate.pairForSelection(chosen), isNull);
    const reverse = LabsMeasuredStereoReading(
      pairs: [(leftHz: 202, rightHz: 198)],
    );
    expect(reverse.pairForSelection(chosen), isNull);
  });

  test('measured modes require explicit packaged capability', () {
    expect(
      regularAndroidMeasuredAnalysisEnabled,
      const bool.fromEnvironment('OCF_TEST_EXPECT_REGULAR_MEASURED'),
    );
    expect(
      regularLinuxMeasuredAnalysisEnabled,
      const bool.fromEnvironment('OCF_TEST_EXPECT_LINUX_MEASURED'),
    );
    expect(
      labsMeasuredAnalysisEnabled,
      const bool.fromEnvironment('OCF_TEST_EXPECT_MEASURED') ||
          const bool.fromEnvironment('OCF_TEST_EXPECT_REGULAR_MEASURED') ||
          const bool.fromEnvironment('OCF_TEST_EXPECT_LINUX_MEASURED'),
    );
  });
}
