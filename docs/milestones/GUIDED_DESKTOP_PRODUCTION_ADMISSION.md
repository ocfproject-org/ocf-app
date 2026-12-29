# Held ordinary Windows and Linux detailed guided installer routing

**Source preparation only. No ordinary guided desktop production admission,
no native build or real-device parity, no installer signing or publication.**
The exact existing native proof is separate from ordinary distribution.
Default packaging remains unmarked and rejects accidentally retained
proof/production guided assets or host code. No workflow opts into production.

## Actual current package routes

| Target | Existing ordinary path | Dormant guided binding |
| --- | --- | --- |
| Ubuntu/Pop!_OS 24.04 amd64 | packaging/with-ordinary-desktop-source.py → packaging/build-linux-preview.sh OUTPUT_DEB --staged-locale-source → packaging/build-deb.sh | Additional final --guided-production, only exact github-linux-deb staged release and official channel. Protected record before Flutter, exact production bundle before DEB, exact approved DEB hash before output. Runtime libwebkit2gtk-4.1-0 (>= 2.40) and libjavascriptcoregtk-4.1-0 (>= 2.40) dependencies only for qualifying guided DEB; build requires corresponding official WebKitGTK headers. Actual ELF links must match. No existing AppImage product packager in this source; do not label a DEB or local bundle AppImage support. |
| Windows 11 x64 portable ZIP | same staged source helper → packaging/build-windows-preview.ps1 -StagedLocaleSource | Additional explicit -GuidedProduction; exact github-windows-preview source/version/locale/history, protected receipt before Flutter, exact bundle and independently approved ZIP hash before official filename. No proof-marked ZIP. |
| Windows 11 x64 per-user Setup | packaging/build-windows-setup.ps1 -Zip ... -ZipSha256 ... -PlannedVersion ... -OutputDirectory ... → existing Inno Setup script | Additional explicit -GuidedProduction, protected ZIP input, exact guided bundle, signed protected record and matching release identity. Candidate Setup stays in separate temporary output until exact approved Setup hash; ordinary unmarked Setup rejects guided marked/stale input. No runtime installer or SDK auto-download, no elevated install/scope change. Microsoft Store/MSIX is a separate unqualified channel, not inferred from Setup. |

The existing .355 normal desktop and updater/package identity contracts are
unchanged. Guided payload in current bundle staging is
data/ocf_guided/{stillwater.html,light-box.html,paths.html,protocol.js,notices/...}.
Only a future approved production build adds a bounded public
admission-summary.json, with source/version/channel and protected admission
hash, not private reviewer contents, credentials or signatures. On Windows,
the existing exact selected x64 static WebView2 loader/header staging and
license/source-byte receipt remain distinct from the trusted signature receipt.
On Linux, existing DEB docs, projectM source archive/notice and replacement
checks stay independent; no downloaded MilkDrop preset/texture archive is
bundled. No existing native audio or updater code is changed.

## Distinct protected production gate (currently impossible to authorize)

Production needs OCF_MAIN_GUIDED_VISUALS=true plus
OCF_DESKTOP_GUIDED_HOST_PRODUCTION=true and the explicit native production
marker set by the ordinary builder only after prebuild admission. The proof
mark OCF_DESKTOP_GUIDED_HOST_PROOF cannot coexist. Native attachment uses
a common compile gate, but production verifies a distinct
productionCapability handshake. The production bridge is derived by strictly
removing only the fixed proof-only synthetic-fetch fragment from the unchanged
reviewed proof bridge; production native compile omits proof pixel/input
counters and their methods. Ordinary packages cannot qualify from a test-only
bridge or proof capability.

packaging/guided-desktop-production.py deliberately contains **no protected
release-controller public key**, no independently reviewed OpenSSL verifier
executable hashes, and no independently trusted Windows SDK signature
receipt identity. These must be separately reviewed source changes; setting
an environment variable cannot fill them. A signed external canonical
JSON authorization plus detached Ed25519 signature would be verified against
the source-pinned protected controller public key and reviewed verifier
binary. The external signed record binds the actual app source SHA without
a circular self-referencing source commit. It must bind exact platform,
channel, version/build, fresh staged source file-manifest digest, locale
receipt, frozen changelog, exact runtime HTML/production bridge/notice byte
inventory, and every required evidence digest. The fresh prebuild source
inventory is checked against the protected signed digest; CMake rechecks
every original member, with no stale-tree reuse. Generated build changes
that alter original source bytes fail closed; qualify actual staged builds
before altering this invariant.

The protected manifest requires actual exact source/native proof, actual
package proof, physical runtime, security, wake/lifecycle, update/rollback,
native dependency evidence, recipient rebuild/source delivery, complete
license/notice review and owner release review. It requires the exact
prior independently qualified DEB or ZIP **and** Setup hashes. This means
non-reproducible artifacts fail rather than substituting a newly built
package; the protected release controller must establish an appropriate
exact final artifact admission path before using this route. Do not put
a fabricated fixture receipt or self-reported boolean in a production
manifest. The current tests only prove the gates fail closed and the
schema/positive synthetic internal transformations; they authorize nothing.

Windows SDK 1.0.2903.40 fixed official bytes and catalog SHA-512 match are
held technical byte evidence, NOT trustworthy package signature validation.
Source pin stays unset until the separate windows-sdk diagnostic obtains
actual trusted NuGet author/repository signature, timestamp/chain and
revocation evidence, independently reviewed. Existing Evergreen WebView2
runtime installation/version/architecture still needs actual target
qualification; no runtime download/install is introduced. The proof and
production route both require the exact renderer assets and security
policy; no credentials or signing key supplied by this source.

## Real release gates still required (per platform and channel)

1. Native host compile and actual detailed scenes on the exact reviewed
   source/SDK/ABI, actual compositor pixels, pointer/keyboard, native file
   import/export, all five detailed modes and actual cue/appearance/Paths
   state, local-only network denial, cleanup and offline operation, audio
   continuity and saved settings. Host proof is not package or device proof.
2. Independent actual final normal installer/portable qualification, exact
   product/version/PE or Debian identity, all locales and frozen release
   notes, renderer and package file/dependency inventory, notice and source
   receipt review, supported OS/driver/runtime versions, ordinary unmarked
   fallback and no proof diagnostics. Physical playback and real screen
   wake/idle policy, foreground/background/fullscreen, accessibility and
   long-running lifecycle/performance, actual offline document operations,
   fail/pause/resume/reopen, and exact options across all ordinary routes.
3. Windows ZIP and standard-account per-user Setup clean install, app-local
   VC runtime, actual downloaded update and previous-version rollback,
   renderer replacement where required, no stale owned guided files on
   removal/rollback and preservation of separate user Library/preferences/
   cache/reminders. The existing Inno script does not yet prove an in-place
   feature-removing guided downgrade; do not release until installer
   ownership and cleanup passes actual update/rollback/uninstall.
   No distribution of SDK tooling or unreviewed runtime. Store/MSIX
   restrictions are independent.
4. Linux DEB actual install/update/remove and downgrade on supported physical
   target, exact official runtime dependency resolution and notices,
   app-owned bundle cleanup and untouched user Library/settings, actual
   supported graphics driver and audio/wake behavior. No unsupported distro,
   AppImage, alternate architecture, or renderer substitution claim.
5. Existing #583 Windows projectM source/rebuild/recipient delivery and
   attribution/channel gates remain separate and mandatory if combined
   with that optional feature. The 91-file inventory is metadata, not
   retained matching source archives, independent recipient rebuild or
   legal review. Existing Linux projectM source/relinkability notices
   remain intact. Obtain owner/adopted legal review of actual WebView2,
   WebKitGTK, fonts and renderer package delivery terms. Retain reviewed
   exact original source/recipe/notice material and source-delivery
   proof wherever required; this document is not a legal conclusion.
6. Only a future protected distribution controller may bind those exact
   evidence identities, source, staged files, actual package hashes,
   release channel and owner approval into a signed external admission.
   Reconcile trusted keys/verifier and exact runtime SDK receipt in source
   with separate review; independently verify final release artifacts,
   existing release CI, publication approvals and platform-specific
   signing/store/update gates. No direct release workflow is activated.
