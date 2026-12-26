# Original visual pack: portable exact read-only verification candidate

This independent source-only verifier is a reusable cache integrity component,
not a new pack installer, loader, visualizer channel, distribution of assets,
platform capability, motion consent or production admission. It does not
modify the existing Android/Linux pack handling, UI/locale text or playback.

## Source identity and exact evidence

The existing App Original visual preset/texture pack source identities are
already pinned by `linux/runner/ocf_linux_original_pack.cc`:

- `projectM-visualizer/presets-milkdrop-original` at
  `e03b83e3338d8f1ed6cbcf908c719f249ef24288`, archive SHA-256
  `4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d`.
- `projectM-visualizer/presets-milkdrop-texture-pack` at
  `6368812f27bc747b517218fbf89d21d59afce4d9`, archive SHA-256
  `38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a`.

No archive or media was downloaded or copied for this lane. The exact
previously installed, authorized local App-private cache bearing those
identity headers was independently read-only checked: all 552 presets
(4,777,905 bytes), all 67 textures (3,705,230 bytes), all 619 recorded
per-file SHA-256 values, all actual regular file identities/names/limits,
8,483,135 total bytes. Every file passed. Every actual filename is compatible
ASCII, no Windows reserved/invalid names, no case collisions, and maximum
name length 120. Nothing was filtered, smoothed, renamed, replaced or
published. Canonical manifest (exact identity header then sorted
`sha256 folder/name` rows, LF endings, final LF) SHA-256:

`6c7b9294f55d3602d1542943a2eba49c8764c75e1ea6d8cf1710b9dec905de20`

This is an additional pin derived from the previously verified installed
pack, not a claim of independent archive acquisition/verification in this
pass. The actual archive identity and source revisions remain the original
installer's gate; future acquisition/production admission must independently
confirm archive bytes match the original pins and extracted canonical
manifest matches this pin. No file names, asset bytes or per-file hash list
are stored in this public source. Only aggregate identity and counts are
recorded. Existing projectM/Original pack credit and license notices must be
preserved by future packaging; this patch distributes no presets/textures.

## Verification boundary

`lib/portable_original_pack_verifier.dart` uses the existing pinned Dart
`crypto` implementation. It requires the fixed `.milkdrop-active-v1` tree
beneath an explicit **trusted platform App-private cache root**, not a
user-provided arbitrary manifest/location for rendering. Canonicalize the
trusted directory once; exact active entries only `manifest`,
`Milkdrop-Original` and `textures`. Manifest bound, exact archive header,
all 619 entries, each lowercase SHA-256, exact canonical manifest digest,
filename/path rules, Windows reserved names/alternate streams/trailing
space/dot, case-insensitive collision prevention, known folder/extensions,
no internal symlinks/aliases, regular files, per-file/expanded bounds and
all actual per-file digest checks must pass; any failure rejects the entire
pack. ASCII is suitable **for this exact already verified fixed visual
catalog** only; never impose it on user media or localized UI/files.
Digest inspection of a synthetic manifest never creates a verified catalog.
The actual verifier accepts no arbitrary expected digest override and returns
only immutable logical preset names and pinned identity, never file paths or
renderer/consent capability. CRLF vs LF and row order are normalized only for
digest calculation; cache bytes are not rewritten. No path from a manifest
is opened as an arbitrary filesystem target; actual fixed-folder entries
must match the exact verified rows. A result is a snapshot, not perpetual
trust: future real native host must keep pack cache lifecycle atomic/stable,
recheck files at selection/use and honor original-motion consent before use.

`tool/verify_portable_original_pack.dart` is an explicit source-only command
for an authorized existing private cache root and prints only aggregate
count/digest, not names, paths, assets or media. The exact pinned local
Flutter/Dart SDK (3.50.1) resolved already cached dependencies offline,
three targeted source tests passed (canonical order/CRLF, exact counts and
Windows/path/case rejection, invented manifest/extra root entry fail closed).
The actual Dart verifier independently returned **552 presets / 67 textures**
and the exact manifest pin for that prior authorized installed pack, with no
writes or renderer dispatch. Host OS Windows/macOS cache behavior, actual
verified archive extraction/installation, app-private native pack ownership,
Unicode parent paths with projectM loader, runtime/platform admission,
original-motion consent and actual visualizer texture/preset playback remain
separate required verification gates. No normal user-facing settings or
feature flags are changed.
