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
export, and Smart Play settings. It is not a census of every hard-coded string:
timeline and trim controls, affirmation editing, mixer and personal templates,
native Android dialogs/notifications, and errors from lower-level services need
an additional inventory. No diagnostic codes or user content were translated.
The About and privacy shells are separate from translating the release-note or
legal documents they display. Get native-speaker and in-context review before
selecting these strings in any preview or changing locale approval.
