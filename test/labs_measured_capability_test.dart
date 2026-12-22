// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/labs_measured_stereo.dart';

void main() {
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
