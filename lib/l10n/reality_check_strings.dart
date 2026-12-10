// SPDX-License-Identifier: Apache-2.0
import '../reminder_schedule.dart';
import 'app_localizations.dart';

/// UI-only projection: never change the serialized ID, user's own prompt,
/// or notification content sent to the native scheduler.
({String label, String prompt}) realityCheckCopy(
  AppLocalizations strings,
  RealityCheckType type,
) => switch (type) {
  RealityCheckType.standard => (
    label: strings.realityCheckStandardLabel,
    prompt: strings.realityCheckStandardPrompt,
  ),
  RealityCheckType.fingerThroughPalm => (
    label: strings.realityCheckFingerThroughPalmLabel,
    prompt: strings.realityCheckFingerThroughPalmPrompt,
  ),
  RealityCheckType.stretchFinger => (
    label: strings.realityCheckStretchFingerLabel,
    prompt: strings.realityCheckStretchFingerPrompt,
  ),
  RealityCheckType.pinchNose => (
    label: strings.realityCheckPinchNoseLabel,
    prompt: strings.realityCheckPinchNosePrompt,
  ),
  RealityCheckType.readTwice => (
    label: strings.realityCheckReadTwiceLabel,
    prompt: strings.realityCheckReadTwicePrompt,
  ),
  RealityCheckType.countFingers => (
    label: strings.realityCheckCountFingersLabel,
    prompt: strings.realityCheckCountFingersPrompt,
  ),
  RealityCheckType.checkTime => (
    label: strings.realityCheckCheckTimeLabel,
    prompt: strings.realityCheckCheckTimePrompt,
  ),
  RealityCheckType.simpleMath => (
    label: strings.realityCheckSimpleMathLabel,
    prompt: strings.realityCheckSimpleMathPrompt,
  ),
  RealityCheckType.mentalFlight => (
    label: strings.realityCheckMentalFlightLabel,
    prompt: strings.realityCheckMentalFlightPrompt,
  ),
  RealityCheckType.checkReflection => (
    label: strings.realityCheckCheckReflectionLabel,
    prompt: strings.realityCheckCheckReflectionPrompt,
  ),
  RealityCheckType.personalTotem => (
    label: strings.realityCheckPersonalTotemLabel,
    prompt: strings.realityCheckPersonalTotemPrompt,
  ),
  RealityCheckType.traceSteps => (
    label: strings.realityCheckTraceStepsLabel,
    prompt: strings.realityCheckTraceStepsPrompt,
  ),
};

String selectedRealityCheckLabel(
  AppLocalizations strings,
  RealitySelection selection,
  String id,
) =>
    selection.custom[id]?.title ??
    realityCheckCopy(strings, RealitySelection.presets[id]!).label;

String selectedRealityCheckPreview(
  AppLocalizations strings,
  RealitySelection selection,
  Iterable<String> shown,
) {
  final ids = shown.toList(growable: false);
  if (ids.length == 1) {
    final id = ids.single;
    return selection.custom[id]?.prompt ??
        realityCheckCopy(strings, RealitySelection.presets[id]!).prompt;
  }
  return ids
      .map((id) {
        final custom = selection.custom[id];
        return custom == null
            ? selectedRealityCheckLabel(strings, selection, id)
            : '${custom.title}: ${custom.prompt}';
      })
      .join(' • ');
}
