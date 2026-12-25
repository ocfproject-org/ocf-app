# OCF app continuation

The 95-entry OCF App Master Plan (November 27, 2026) covers foundation (P0), baseline (P1), creation depth (P2) and optional
integrations (P3). The Android/Linux [M1 handoff](M1_PLAN.md) is narrower
than the five-platform foundation in the master plan. A private alpha or a
cross-compiled library does not complete a platform or a release gate.

| Track | Nearest deliverable and boundary |
| --- | --- |
| Android/Linux M1 acceptance | Keep delivering independently tested private candidates. Run installed offline playback, portable round trips, upgrade and lifecycle checks with disposable data. Track physical Pixel playback, Android recording and TalkBack separately. |
| First-run guidance | A dismissible local tour leads with official listening. It leaves all four tabs available, does not fetch content, and can be reopened from Settings. |
| Combined timeline audio | Export the same approved timeline and cover as one portable rendered file. Reuse the native composition path, preserve stereo/joins/cues and stop time, and test parity against playback. Keep JSON and selected-media ZIP distinct. Verify resource bounds, cancellation, output protection and artwork read-back. |
| Website-to-app migration | Import existing site settings, Smart Play preferences, and private-library backups offline. Merge reviewed records without replacing native data by default. See [backup migration](WEB_MIGRATION.md). |
| App data location | Keep disposable cache distinct from saved sessions and pinned audio. Design a verified, reversible folder override and retain previous data; Android document-tree permissions differ from desktop filesystem paths. Do not silently move or delete an existing library. |
| Secondary platforms | Continue independent build and installed tests when authorized environments are available. Windows startup needs an actual runner; macOS/iOS need their actual toolchains and later signing. No store submission is implied. |
| Custom functions and Focus journeys | [Guided custom function and Focus journey starters](CUSTOM_FUNCTION_TEMPLATES.md): adjustable Smart Play-style full preparation, user-authored slots/cues or unguided Focus progressions, local playback and portable editable recipes. Develop independently; never require official catalog approval or interrupt release gates. |
| Follow-on roadmap | Resume baseline features and gates against the full register, not ad hoc replacements. Keep native official DSP parity, overnight/device reliability, and portability evidence separate from general audio playback. |
