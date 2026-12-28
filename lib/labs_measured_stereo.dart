// SPDX-License-Identifier: Apache-2.0

// Measured analysis is a separate packaged capability. Regular Android
// builds must explicitly admit both the renderer and the analysis symbols;
// neither the ordinary Visualizer nor the Labs identity alone enables it.
const regularAndroidMeasuredAnalysisEnabled =
    bool.fromEnvironment('OCF_MAIN_PROJECTM_ANDROID') &&
    bool.fromEnvironment('OCF_EXPERIMENTAL_VISUAL_SOURCES') &&
    bool.fromEnvironment('OCF_MAIN_PROJECTM_ANALYSIS');

// The Linux renderer is separately packaged and admitted by its CMake
// checks. No renderer or measured option is inferred on ordinary Windows or Apple.
const regularLinuxMeasuredAnalysisEnabled =
    bool.fromEnvironment('OCF_MAIN_PROJECTM_LINUX') &&
    bool.fromEnvironment('OCF_EXPERIMENTAL_VISUAL_SOURCES') &&
    bool.fromEnvironment('OCF_MAIN_PROJECTM_LINUX_ANALYSIS');

const windowsMeasuredAnalysisProofEnabled =
    bool.fromEnvironment('OCF_WINDOWS_PROJECTM_PROOF') &&
    bool.fromEnvironment('OCF_WINDOWS_PROJECTM_ANALYSIS_PROOF') &&
    (bool.fromEnvironment('OCF_WINDOWS_PROJECTM_PACED_NULL_PROOF') !=
        bool.fromEnvironment('OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL')) &&
    bool.fromEnvironment('OCF_EXPERIMENTAL_VISUAL_SOURCES') &&
    bool.fromEnvironment('OCF_LABS_ORIGINAL_MOTION');

const labsMeasuredAnalysisEnabled =
    (bool.fromEnvironment('OCF_PRIVATE_LABS') &&
        bool.fromEnvironment('OCF_LABS_MEASURED_ANALYSIS')) ||
    regularAndroidMeasuredAnalysisEnabled ||
    regularLinuxMeasuredAnalysisEnabled ||
    windowsMeasuredAnalysisProofEnabled;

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

  static bool _eligible(MeasuredStereoPair pair) {
    final gap = (pair.rightHz - pair.leftHz).abs();
    return pair.leftHz.isFinite &&
        pair.rightHz.isFinite &&
        pair.leftHz >= 75 &&
        pair.leftHz <= 700 &&
        pair.rightHz >= 75 &&
        pair.rightHz <= 700 &&
        gap >= .65 &&
        gap <= 20;
  }

  // A globally ambiguous reading can contain some reciprocal pairs, but is
  // not eligible for visual control. Do not infer confidence from list order.
  List<MeasuredStereoPair> get selectablePairs =>
      ambiguous ? const [] : pairs.where(_eligible).toList(growable: false);

  MeasuredStereoPair? get reliablePair =>
      !ambiguous && pairs.length == 1 && _eligible(pairs.single)
      ? pairs.single
      : null;

  // Follow the explicitly chosen pair by BOTH carriers, not index or beat
  // alone. A missing, ambiguous, or non-unique match cannot drive visuals.
  MeasuredStereoPair? pairForSelection(MeasuredStereoPair? selection) {
    if (selection == null) return reliablePair;
    final matches = selectablePairs
        .where(
          (pair) =>
              (pair.leftHz - selection.leftHz).abs() <= .25 &&
              (pair.rightHz - selection.rightHz).abs() <= .25,
        )
        .toList(growable: false);
    return matches.length == 1 ? matches.single : null;
  }
}

typedef LabsMeasuredStereoTap = ({
  bool Function(bool) enable,
  LabsMeasuredStereoReading? Function() read,
  void Function() dispose,
});
