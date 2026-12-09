# Smart Play and Focus bed catalog copy

This source draft covers six registry controls and four distinct option
IDs from the app-pinned Smart Play 0.3.0 registry (59 sessions), a single
display-only title pattern for the five official Focus beds, and seven
app-level verification or availability messages. Spanish and Brazilian
Portuguese use the same Smart Play terms as the existing website drafts;
some controls allow only a subset of the four options.

Use the stable control and option IDs, not an English label or a
humanized option slug, to choose localized presentation. Keep the
original/current selection identifiers, downloaded manifest, packet names,
catalog revision, input hashes and backup values exactly as they are.
Unknown trusted-registry labels must not be silently presented as
localized. Design a deliberate guarded fallback before wiring the draft.
Keep "Focus" and "Farfield" recognizable; only the on-screen title uses
the localized pattern. Never translate the stored title, filename, level,
asset URL or digest to apply this copy.

The English source messages document where future typed errors or states
should be mapped at the presentation boundary. Display a safe localized
summary for unknown failures in an opted-in preview; keep debugging
details in local diagnostics. Do not change what is validated, turn off
diagnostics, or route by translated exception prose. Existing strings
for general Smart Play and Focus bed controls already have ARB entries.
This checkpoint adds no asset bundling, runtime switch, build or tests.
