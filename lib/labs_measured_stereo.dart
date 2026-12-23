// SPDX-License-Identifier: Apache-2.0

// Measured analysis is a separate packaged capability. Regular Android
// builds must explicitly admit both the renderer and the analysis symbols;
// neither the ordinary Visualizer nor the Labs identity alone enables it.
const regularAndroidMeasuredAnalysisEnabled =
    bool.fromEnvironment('OCF_MAIN_PROJECTM_ANDROID') &&
    bool.fromEnvironment('OCF_EXPERIMENTAL_VISUAL_SOURCES') &&
    bool.fromEnvironment('OCF_MAIN_PROJECTM_ANALYSIS');

// The Linux renderer is separately packaged and admitted by its CMake
// checks. No renderer or measured option is inferred on Windows or Apple.
const regularLinuxMeasuredAnalysisEnabled =
    bool.fromEnvironment('OCF_MAIN_PROJECTM_LINUX') &&
    bool.fromEnvironment('OCF_EXPERIMENTAL_VISUAL_SOURCES') &&
    bool.fromEnvironment('OCF_MAIN_PROJECTM_LINUX_ANALYSIS');

const labsMeasuredAnalysisEnabled =
    (bool.fromEnvironment('OCF_PRIVATE_LABS') &&
        bool.fromEnvironment('OCF_LABS_MEASURED_ANALYSIS')) ||
    regularAndroidMeasuredAnalysisEnabled ||
    regularLinuxMeasuredAnalysisEnabled;

typedef MeasuredStereoPair = ({double leftHz, double rightHz});
typedef MeasuredStereoAm = ({int channel, double rateHz});

final class LabsMeasuredStereoReading {
  const LabsMeasuredStereoReading({
    this.pairs = const [],
    this.ambiguous = false,
    this.am,
  });

  final List<MeasuredStereoPair> pairs;
  final bool ambiguous;
  final MeasuredStereoAm? am;

  MeasuredStereoPair? get reliablePair {
    if (ambiguous || pairs.length != 1) return null;
    final pair = pairs.single;
    final gap = (pair.rightHz - pair.leftHz).abs();
    return pair.leftHz.isFinite &&
            pair.rightHz.isFinite &&
            pair.leftHz >= 75 &&
            pair.leftHz <= 700 &&
            pair.rightHz >= 75 &&
            pair.rightHz <= 700 &&
            gap >= .65 &&
            gap <= 20
        ? pair
        : null;
  }
}

typedef LabsMeasuredStereoTap = ({
  bool Function(bool) enable,
  LabsMeasuredStereoReading? Function() read,
  void Function() dispose,
});
