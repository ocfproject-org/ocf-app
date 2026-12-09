# Draft Spanish copy for the Alpha.120 interface

[The worklist](es-alpha120-unwired-ui.json) records English strings still written
directly in the Dart UI and provisional neutral Spanish copy. It is not loaded
by the app and does not change the approved-language list. The pinned Alpha.120
source is in the worklist; its companion stereo-check draft closes the missing
ARB keys but does not remove these English literals.

Start with About and diagnostics, then storage and backup. Each message has a
proposed stable ID and source file. The English is written as displayed copy:
adjacent Dart strings are joined, and interpolations are given readable names.
For example, `{reviewName}` is the existing `_job.reviewName`, not a value to
translate. Each interpolated row records its original Dart expression. Replace
embedded English fallback literals with localized equivalents when wiring the
message. Use whole messages and ICU plural rules for counts; keep accessibility
labels and error/privacy behavior alongside visible labels.

The worklist also covers portions of My Morning, recording, session import and
export, and Smart Play settings. That first worklist is not a census of every hard-coded string. The additional files below cover the editor and native Android areas separately; platform bridges and lower-level operations outside those areas still warrant an integration audit. No diagnostic codes or user content were translated.
The About and privacy shells are separate from translating the release-note or
legal documents they display. Get native-speaker and in-context review before
selecting these strings in any preview or changing locale approval.

## Additional copy batches

- [Timeline, trim and mixer](es-alpha120-timeline-trim-mixer.json): editor controls,
  accessibility labels, timeline timing/Focus constraints, and user-facing errors.
- [Affirmation and personal editors](es-alpha120-affirmations-personal.json):
  affirmation recording and editing, morning routines, Personal Functions,
  shared voice setup, and plan and saved-take errors.
- [Native Android](es-alpha120-android.json): reminder and playback notification
  labels, share chooser, document picker and transfer failures. Built-in Android
  reality-check wording mirrors the Spanish Flutter draft. Keep numbered Android
  substitutions (`%1$s`, `%2$s`, `%1$d`) and the plural selector.

These three files are additional coverage beyond the first worklist. They use
`sourceBindings` to record original expressions for named placeholders, and
Android XML rows also retain the resource name. Do not turn them into
`values-es` resources or add Android locale declarations until review and
integration are authorized. Leave persisted action/bridge/channel IDs, the old
English title used as a legacy reminder classifier, app branding, authored
cue/script text, and internal log/debug-only messages unchanged. Native system
permission text controlled by Android is not app copy.
