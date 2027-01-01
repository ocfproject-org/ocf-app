# Paths · Experimental Android Labs

Input: maintainer-supplied OCF-Paths-Kit.zip, SHA-256
`3c9b713979c14a807a3036d183b899c7515f48c61e404da391d372231f8ef5a7`.
The 36-second MP4 is a demonstration only, not an audio or practice timing
source. The actual self-contained live renderer retains the author's sea,
forest/meadow, cave/veil/falls, and aurora shaders, original noise field and
eight embedded tiles. The maintainer has authorized public open-source Labs
distribution of the authored runtime and source. The exact source kit is
preserved under `source-kit/` with its original per-file hashes in
`public-source-receipt.json`. The project license applies to authored project
material, with the included OFL font terms preserved. Preview MP4/JPG,
development source and tests are not packaged in the APK. Only the verified
self-contained runtime asset enters the opted-in native Stillwater Labs
variant; users’ private maps and imported media remain on-device.

## Navigation and controls

Play → Visual practice Labs → Paths · Guided backgrounds. Open Background or
Settings to choose open practice, full preparation, the 15–21 journey or an
individual preparation/Focus slot. The six preparation markers default to the
same authored ocean surf view. Every slot has an independent saved scene,
walking speed, water/wind flow, light mode and optional Off setting. The two
pins override the prep/Focus group without destroying individual recipes;
unpin restores those recipes. More custom visual slots are explicitly labeled
as visual-only, and no ordinary guided audio picker is expanded.

Natural, spatial rainbow (where the original water/light shader supports it),
eleven preset hues, editable RGB/hex custom color and Follow Focus remain
available. A stationary view uses speed zero independently of the field/water
flow. Durations include 20/30 min and bounded custom 0.25–180 min, loop,
reduced motion, optional camera sway, quality and guidance. Fullscreen retains
accessible transport; pause holds the visual clock; a cumulative loop continues
the same pinned background without resetting position. The renderer samples
the independently controlled absolute host position. The source preview's
weights are editable only for the silent visual practice.

The existing app audio engine is optional and separately controlled. Paths
does not synthesize or select a Focus tone, does not create a Focus 20 bed,
does not change or stop an already-running session when opened/paused/closed,
and never uses the demonstration preview audio (there is none). Explicit
Paths audio settings use the same role-safe library/focus-bed selectors and
the existing playback engine; starting requires an explicit action and an
idle engine, and playback remains app-owned if the visual route closes. The verified .18 policy applies only to explicitly owned Paths audio: transient inactive (rotation/IME) and the system picker keep it continuous, while genuine backgrounding pauses it explicitly. Unrelated audio is never touched.

## Actual foreground composition and scope

Background is also offered on the existing Flutter Energy Ball, conversion
box, REBAL, seven-center and silent guided-example visual canvases in private
Android Labs. Off is the default, preserving their original appearance.
Follow saved choices uses the current shared slot recipe/pin; each of the
eight direct choices can override the displayed backdrop without rewriting the
shared saved recipe. A single native Paths landscape is composed first, with
the existing actual Flutter foreground painter over it. Only the original
opaque foreground backdrop/atmosphere is omitted when enabled; the actual
existing body projection, field, center, box and energy shapes/controls remain.
No stacked native WebViews or substitute foreground scene is created.
Existing separate native Stillwater body/EBT/Light-and-Box 3D routes remain
unchanged and independently available. Compositing their two separate WebGL
engines into one native canvas is not claimed by this stage.

The guided-example time is its own actual synthetic visual track. Production
recording synchronization is **not admitted**: no exact audio encoding
timestamp receipt exists. `VerifiedPathsRecordingTrack` admits only reviewed
records bound to exact asset ID, SHA-256, publication-manifest SHA, cue receipt
and duration; unknown cues and gaps return no linked frame. The production
record list is empty rather than extrapolating from the visual preview or
renaming unsupported audio. Future real marker frames can use the exact
existing stable preparation/Focus slot and absolute session seconds.

All visible new Flutter copy uses stable IDs for en/es/pt-BR/fr/zh-Hans.
No user preference contains scripts, audio identities, file URLs or labels
from unvalidated sources.

## Secure host boundary and map

`org.ocfproject.ocf.labs/paths/<view id>` is a data-only MethodChannel with
strict native creation map/slot/position and `ready`, `setMap`, `sync`,
`state`, `pause`, `suspend`, `resume`, `resetCamera`.
Only `https://paths.ocf.invalid/index.html` returns the admitted asset, with
no-store and restrictive CSP. All arbitrary navigation, networking, document
URLs, media, permissions, browser storage, file chooser and download are
denied. The native host chooses the map/slot before the original renderer's
first frame; readiness requires an actual painted frame, nonzero canvas and
nonlost WebGL context. Mobile backing pixels are bounded before the first
frame (eco 150k, normal 280k, high 420k, max DPR1) without removing authored
geometry/scene shaders. On unavailable GL, the app offers an explicitly labeled
static lightweight backdrop. Lifecycle suspends GPU work rather than changing
audio.

The validated version-1 map is private `labs-paths-v1.json` in the app root,
atomically replaced after successful validation, using portable store leases.
An app envelope stores Off and foreground choices separately from the exact
author's renderer schema. Export/import is explicit through the dedicated private native SAF JSON channel,
max 64 KiB; no generic session intake copy or filesystem path crosses the bridge; original kit maps are also accepted after strict
validation. Export includes settings only, no media, personal source document
paths or credentials. An invalid import leaves existing map unchanged. This
explicit private map backup/restore is implemented; the ordinary portable
backup inventory was not modified to leak Labs-only preferences.

Regenerate with `python3 tools/prepare_paths_viewer.py <exact verified kit>`.
The receipt checks the original HTML, all authored renderer source hashes,
embedded tile/noise hashes and exact adapted runtime. The APK scanner admits
these exact bytes only in isolated Stillwater Labs and rejects missing,
different or crossed assets and raw video/development files.

## Required actual device qualification before signed Labs delivery

1. Exact package/source/hash, ARM64 and permitted signer match existing Labs
   variant. Upgrade from current signed Labs while preserving prior settings
   and UID. Verify ordinary Preview/Play asset gate rejects Paths.
2. First launch in airplane mode; actual screenshot/visible bounds for each
   eight scene (not just readiness, no fallback claimed as WebGL). Capture
   scene motion and distinct frame samples; tap/drag; portrait and landscape,
   Back/fullscreen, 200% text and compact rotation. Explicitly exercise fallback
   on true renderer failure. Observe native log for GL/process errors, sustained
   frame rate, renderer lifecycle, and bounded memory/temperature.
3. Set custom RGB/hex, all eleven preset colors, natural/rainbow/Follow Focus;
   water falling in cave and crossing, fixed camera with changing water,
   independent speed/flow. Start a beach walk with 30 min, seek through long
   time/loop boundary; forest/meadow/cave wrapping and pinned prep/Focus
   continuity, pause/resume and reduced motion. Verify 20-min and fullscreen.
4. Assign all six prep slots, at least different Focus slots, Off, both pins
   and restore choices; restart and upgrade map retention. Export and import
   via actual Android SAF picker, reject malformed/oversized map without
   changing existing design; verify cancellation. Test representative
   localized layouts and labels for all five locales.
5. Existing independently playing safe test audio continuously through visual
   play/pause/seek, rotation and background/return; Paths never changes bed
   selection or seeks audio. Test explicitly selected Paths audio controls and
   existing Quick Play isolation. For foreground backgrounds verify actual
   painter remains visible over one live landscape, and Off restores original
   appearance. No real unsupported recording timing claim.

Source tests and headless Chromium with software WebGL/touch emulation prove
the authored renderer, not actual Android performance or user phone. Physical
device verification remains independent of emulator results.
