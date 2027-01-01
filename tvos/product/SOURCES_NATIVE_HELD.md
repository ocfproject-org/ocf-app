# Native Apple TV Sources successor (development only)

This successor is a dependent development draft carrying #574 exact
`e16847b61fff25a6cebdd5b97a5e55bbba3cebb9` and is independent of
its active guided native proof. The GitHub base is the existing #626 branch
so its unrelated Apple reminder and iOS/macOS SDK workflows are not re-queued;
retarget to main only after both parent sources are integrated. The exact canonical shared
Apple Sources #626 ancestor `a94882ac89e9ed1a5540bdf8866c116390cd54d8`
contains the common #623 Sources feature, portable MEGA core, native Apple
transport, TV-only secure defaults backend and localized provider privacy
copy. Their source history is merged verbatim, not duplicated. No MEGA folder, externally hosted recording, user backup, or
meditation audio has been opened or rendered. `OCF_TV_MEGA_DEV` remains off
until actual TV-specific SDK/source and device qualification.

## Implemented source

- Review HTTPS MEGA folder links locally, including separate keys/password
  wrappers, labels, explicit save or browse-once, and the same nonblocking
  provider privacy notice in all five app locales. Actual listing and selected
  transfer use the single shared native `OCFSourceTransport` and terminal
  prepare/cancel/dispose contract; no second downloader. Browser supplies
  breadcrumbs, loaded-folder search, selected transfer bytes, cancel, reuse of
  the same staged revision, bounded preview, standalone role/title/Focus
  metadata, explicit FLAC/WAV trim and save/use handoff. Reusing a cached
  revision verifies the existing bytes; explicit Save edits its title/Focus
  details without changing the content key or downloading again. Preview and
  session-only use do not mutate the saved details. Conflicting roles are
  explained rather than replacing the existing item. No source identifier is
  placed in a playback/export path.
- Quick Play uses the existing one-engine independent mixer and distinct
  complete-recording route. Durable recipe keys and small registry metadata
  remain when tvOS purges media; missing media is not counted as offline-ready.
  The exact revision is verified by original hash before restore; changed
  revisions do not replace old bindings. Shared TV-only authenticated encrypted
  defaults/Keychain storage stores critical bookmarks and revision bindings;
  optional encrypted listing cache is disposable. Limits use Apple TV defaults
  size bounds. A private Simulator fixture uses a dedicated defaults suite and
  valid synthetic silent WAV before/after eviction, explicit mismatch rejection,
  ciphertext/oversize checks, cached title/Focus save and duplicate-title
  rejection with unchanged bytes and recipe (prepared, not yet executed natively).
- Full visual-session FLAC export uses a new explicitly versioned shared native
  `ocf_render_guided_visual_mix_flac_v1`. Same lane producer and queued mixer as
  live audio, fixed user-selected bed/narration/ambience/master, natural timing,
  no hidden normalization, existing v8/v9 defaults untouched. Quick Play whole
  recording sharing is separately labeled as original bytes.
- User-controlled local transfer starts only from explicit export/restore, binds
  a private local IPv4 address, requires an unguessable single-use token, expires
  in five minutes, can be stopped, rejects unknown paths/unknown methods and
  concurrent or oversized requests, never advertises a public service. Source
  bookmarks are password-encrypted with the existing interoperable envelope;
  standalone audio backup uses the same OCF native-backup v1 header, manifest,
  hashes and media sidecars. Restore validates the complete archive before
  applying its supported standalone-media and Sources subset additively. Other
  known application data is verified but not installed on TV; missing/purged or
  conflicting items are explicitly counted, never silently substituted. Full
  mix audio export includes no private folder links or credentials. The
  development-only manifest adds Apple-required DiskSpace reason E174.1 for
  locally observable space gates (official Apple user-default reason already
  exists in the distribution manifest; the reviewed distribution bytes remain
  unchanged pending actual linked SDK/privacy and signed payload review).

## TV-specific official SDK build path

`packaging/apple/tvos-sources-proof` pins MEGA SDK
`c9b4bb1648595a27a566f0854694332bca58dd78` and vcpkg
`9e593bb18ea69cc5095e012465dcd675a822ed0d`. The upstream TV path cannot simply
reuse iOS/macOS libraries: its Apple framework selection pulls desktop-only
Cocoa/DiskArbitration/CoreServices for non-iOS targets and its Objective-C
Foundation selection omits TV. The exact-preimage patch changes those narrow
TV platform conditionals only; it does not set USE_IOS, enable thumbnails or
suppress TLS/SDK hash checks. The pinned ICU overlay also requires autoconf,
automake and autoconf-archive on Apple build hosts. Missing tools are installed
only on the disposable hosted runner; the actual AX_CHECK_COMPILE_FLAG macro
probe and primary dependency diagnostics are retained before SDK compilation.
Dedicated arm64 TV device and simulator triplets,
separate installed dependencies, no vcpkg binary cache, actual Mach-O platform
and architecture receipts, linkable common ObjC/C++ transport, TV private
store typecheck, real device and simulator Xcode app compile/link plus
synthetic Simulator storage fixture are wired in a credential-free exact-head draft workflow.
The same existing pinned source projection stages the real guided payload into
both unsigned app bundles so the ordinary Library Sources button is available.
A second simulator XCTest enters that button with the native Siri Remote,
navigates a synthetic offline-only cached folder, previews cached synthetic
silence, saves a Focus attribute, reopens it and reads the persisted value.
The fixture link deliberately cannot resolve to a provider; it does not
substitute for SDK/network qualification. No remote media lookup, account
credentials, installer, signing or publishing.

## Evidence and remaining qualification

On Pop!_OS: 74 portable packaging tests (72 pass, two Swift-only skips), exact
pinned upstream patch preimages verified read-only, actual native Release engine
build, live-vs-offline sample comparison across all eight source permutations,
and independent decoded 24-bit FLAC fixture test across seven nonempty lane
combinations, master zero, invalid gain, cancellation cleanup and ordinary
v8/v9 decoded PCM equality. Tests used only synthetic nonmusical sample data.
The actual portable C++ request parser used by the local server passes wrong
token, path traversal, bare CR/LF, duplicate/chunked headers, numeric overflow,
expired/reused/closed, oversized and truncated request rejection. No actual
tvOS SDK build or this SwiftUI source/backup/export route has passed a native
target yet. Actual TV device+simulator compile/link, synthetic provider/remote
controls, durable eviction and real local transfer tests, privacy/network review
and real TV acceptance are required before ordinary flag admission. No Store submission or audio
release is authorized by this local source work.
