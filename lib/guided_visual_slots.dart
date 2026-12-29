// SPDX-License-Identifier: Apache-2.0

/// Typed preparation identity from authored preparation and custom templates.
/// No title matching or recording analysis. Labs persists optional visual metadata;
/// ordinary timelines without explicit identity remain unsupported for prep cues.
const persistGuidedVisualMetadata = bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS');

enum GuidedPreparationSlot {
  comfort('part.body-comfort'),
  box('part.preparation'),
  relaxation('part.relaxation'),
  tuning('part.resonant-tuning'),
  energyBall('part.energy-ball'),
  focusTen('part.focus-ten');

  const GuidedPreparationSlot(this.slot);
  final String slot;
}

final _preparationSlot = Expando<GuidedPreparationSlot>('labs-preparation');

GuidedPreparationSlot? guidedPreparationSlot(Object block) =>
    _preparationSlot[block];

T withGuidedPreparationSlot<T extends Object>(
  T block,
  GuidedPreparationSlot? slot,
) {
  _preparationSlot[block] = slot;
  return block;
}

/// Explicit Focus Journey hold selection, including local/experimental beds.
final _focusLevel = Expando<int>('labs-focus-hold');

int? guidedFocusLevel(Object block) => _focusLevel[block];

T withGuidedFocusLevel<T extends Object>(T block, int? level) {
  _focusLevel[block] = level == null || level < 1 || level > 49 ? null : level;
  return block;
}

T copyGuidedBlockIdentity<T extends Object>(T block, Object origin) =>
    withGuidedFocusLevel(
      withGuidedPreparationSlot(block, guidedPreparationSlot(origin)),
      guidedFocusLevel(origin),
    );
