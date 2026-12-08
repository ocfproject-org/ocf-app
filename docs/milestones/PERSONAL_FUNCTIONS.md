# Record a Personal Function

Go to **Create → Build a Personal Function**. Search by name or OCF ID to
choose from all 59 OCF function plans in the pinned en-US catalog, then
choose local beds for Focus 10 and Focus 11. Preparation Learning is a
standalone recording, not a function template. The spoken structure and
timing come from the pinned source, but local beds are not the desktop
renderer's DSP and authored cue IDs are not extra sounds.

Open a required part to read or edit the prompt, record it, audition it
through to the end, then accept it. The script scrolls separately from the
recorder controls. During audition you can see playback progress and pause
without starting over. Accepted shared takes match on the exact prompt
identity and text. The next function only needs its unique prompts when the
shared takes are already available. Energy Ball includes its own guided
practice and Resonant Tuning before Focus 10. Imprint
and Recall use separate recordings even though both say “Plus Recall.”
Edited recordings and their wording stay on this device; reopen the prompt,
load the previously accepted wording and choose **Use this wording** to reuse
that version. Retakes do not change old timelines.

**Use a premixed preparation instead** accepts an existing local excerpt.
Confirm it ends in Focus 10 and has no waking return. The excerpt substitutes
only for settling through the Focus 10 count and is not layered over a new
bed. It does not substitute for the function or later shared prompts.
Energy Ball uses its recorded preparation to preserve its guided practice
before Focus 10. The
optional sleep passes reuse the selected function body at the canonical quiet
level. **Leave asleep** skips the waking return but preserves the closer.
Check its wording; the app does not paraphrase it. Waking C1 remains an
independent optional overlay in the timeline editor, not an automatic part
of the template.

**Review in timeline** opens a preview. Play, export, or edit it without
erasing the previous current draft. **Keep as current timeline** explicitly
replaces the current draft. A ZIP can contain the actual selected recordings
and beds for another device. It does not include the accepted-take index or
the edited wording metadata. Share a ZIP only if you want to share those
recorded audio clips.

## Refresh the bundled catalog

Use a checkout of the upstream commit pinned in
`tool/export-personal-prompts.py`, with its Python dependencies installed.
From this app's root, regenerate both the catalog and its timing fixtures:

```sh
PYTHONPATH="$OCF_SOURCE/scripts" "$OCF_PYTHON" tool/export-personal-prompts.py \
  "$OCF_SOURCE" "$OCF_SOURCE/audio/session-plans/en-US" \
  assets/personal/en-US.json --fixture test/fixtures/personal-timing.json
```

The exporter checks each compact plan against the canonical expansion before
writing. Tests check the exact event clock and assemble each plan with
synthetic takes; no audio, generated voice, or user takes go into the catalog.

### Spanish Nutricia recording integration (internal)

The opt-in guide script is a reading preview. The personal-plan adapter now
matches its default Locked-008 events in order to the pinned native template
before handing the wording to the existing recorder and assembler. Both
inputs are verified; English wording and published audio durations are not
used. Recordings are matched by resource, locale and exact wording digest.
Nutricia's default script needs 40 distinct takes, not 43: 37 shared prompts
and three specific to Nutricia. One body take is placed four times. Measured
speech length controls the timeline.

No new recorder entry point is exposed yet. Only the default narration was
validated; alternate endings and premixed preparation are not part of this
initial integration. Spanish official audio is not included. Existing
English takes and saved sessions are unchanged.

### Opt-in builder route

Use a private build with
`--dart-define=OCF_SPANISH_PERSONAL_RECORDING_PREVIEW=true`, then open
**Create → Record Nutricia in Spanish (preview)**. Nothing is selected
automatically. Choose the two sound beds and record or reuse exact takes.
The list shows the count of distinct required takes; the timeline reuses
the same body audio at each of the four placements. Review in the timeline
before saving. This route uses the default waking ending only. It does not
download Spanish audio or touch the original official recording.

Ordinary builds omit this entry. The Spanish draft is independent of the
system or app language and of the opt-in reading preview.

### Script language and screen readers

The guide reader tags draft cue and script text as Spanish or Brazilian
Portuguese without changing the controls' language. The recorder tags the
read-along and wording editor from the selected prompt; the read-along
remains selectable. Language announcements depend on the platform and its
installed screen-reader voices. Widget tests check language metadata, not
the spoken output of TalkBack, VoiceOver, or Orca.
