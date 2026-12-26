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

For assistive technology, the known source wording in the editor and
guided reading pane carries its declared script locale (en-US, es, pt-BR,
or fr), independently of the interface language. The editable field
attributes just the exact source text, not its label, help, or action
buttons. Arbitrary edits are not assigned a guessed language; restoring
the original wording restores that source language. The guided recorder
keeps the selected prompt's existing declared identity. No change to
accepted-take matching, wording, recording, or storage is needed.

The ordinary guide and selectable script readers similarly distinguish
known source text from interface controls. A canonical English fallback
keeps en-US metadata under another UI language; localized guide content
uses its actual resolved source locale, including a reviewed parent pack
where applicable. Standalone English cues or mixed link reasons keep
independent source attributes; languages are not inferred from arbitrary
user-entered words or opaque embedded fragments. This provides accessibility
metadata, not a guarantee about device screen-reader voices or pronunciation.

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

## Planned custom function templates

The [custom function roadmap](CUSTOM_FUNCTION_TEMPLATES.md) adds a separate,
versioned starter for user-authored opener, body, closer and cues, with
editable local recipes and explicit share/import. This planned path will not
require adding a function to the official catalog, and does not change the
existing 59 official Personal Function plans.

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

## Provisional localized script fixtures

The normal Personal Function entry resolves the effective app locale. English
continues to use the existing timed catalog. A non-English provisional
projection is read-only and cannot start audio or assemble a session. A missing
locale, a missing function or a rejected receipt never selects English instead.

For internal testing, use the pinned Core native-order text preview for
LOCKED-008 / shared-session revision 003. Provide a private manifest with
`locale`, a full `core_revision`, and ordered-independent `functions` rows.
Supply each allowed function's stable `id`, localized `title`, and SHA-256
`sha256` of its exact Core preview named `<id>.json` in the input directory.
Keep a gated external cue as an `id` with `status: gated-external-cue` and no
script, and include the stable Core `command_id` responsible for the block. The two rights-held Core resources are rejected even when present in
an input. Never use a manually stitched or English-fallback preview.

```sh
python3 tool/project-personal-draft.py manifest.json private-core-exports private-draft.json
```

The generator prints the exact locale, upstream revision and payload SHA-256
for an independently checked fixture receipt. Tests inject a fixture bundle;
the production receipt list is intentionally empty and Spanish is not offered
in Settings. An empty receipt list is not a way to expose shipping content.
A future packaged bundle requires explicit asset registration, review of exact
provenance and verified complete supported scope. Do not mark a draft reviewed
or edit the English catalog to accommodate it.
