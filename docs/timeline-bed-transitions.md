# Adjustable Timeline bed transitions

In **Create → Timeline**, choose **Bed transition fade**. Use **Auto** for
the existing playback behavior or choose a duration between 0.25 and 10
seconds. The setting follows the saved timeline and applies both when you
play it and when you export it as FLAC. This is not an end-of-session fade, Quick
Play loop crossfade, Focus sweep, exit signal, or a crossfade of spoken clips.

An explicit request from 0.25 to 10 seconds at 48 kHz is a ceiling. A join
requires two adjacent beds and cannot use more than one quarter of either
block. The planner honors the selected audio windows, never extends a
non-looping source, and retains the existing early-blend fallback when the
outgoing samples cannot continue past the join. It does not move block or
spoken-cue timing, a sleep deadline, or Focus and waking cues.

## Saved sessions and compatibility

An explicit duration uses nested timeline recipe schema 8 and adds the
required bed-transition capability to a portable session. Older apps reject
the explicit recipe rather than ignoring the setting. Auto writes the
original recipe form. Neither voice offsets, the block schedule, Focus
sweeps, nor the ending are changed by the preference.

The application uses separate versioned playback and export interfaces
when a transition is explicit. It refuses a custom transition if the
loaded native engine lacks the required interface; it does not substitute
Auto. The native PCM suite and widget tests do not stand in for actual
platform installer and physical audio checks.
