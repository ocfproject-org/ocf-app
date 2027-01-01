# Portable locale admission (source preparation)

This is a separate contract for Linux, Windows, macOS and iPhone/iPad.
Android's signer and APK receipt stay Android-only. The ordinary launcher,
English defaults, App Store and Google Play are unchanged. This change does
not wire the staged launcher, build packages, prove that a particular device
supports a feature, or publish a release.

| Candidate target | Currently admitted proposal | Distinct package proof required |
|---|---|---|
| Linux x64 | `linux-direct` | Exact Debian archive, architecture, extracted Flutter assets, installed native audio/storage |
| Windows x64 | `windows-direct` | Exact portable ZIP, x64 executable, installed Windows playback, persistence and dialogs |
| macOS arm64/x64 | `macos-direct` | Exact architecture slice(s) and release bundle, appropriate Developer ID/notarization for normal public distribution, installed app |
| iPhone/iPad arm64 | `ios-personal-signing` | iPhoneOS device archive, never a Simulator product, archive-to-personally-signed installed lineage and actual device run; no TestFlight/App Store admission here |

An unavailable iPhone, Windows runner, or macOS credential cannot strand a
verified Linux package. It also cannot be reported as passing its own target.

## Before building an isolated candidate

1. Pin the exact App source and canonical Core, Audio, and website refs.
   Reuse the existing approved Spanish and Brazilian Portuguese registry and
   provisional content projection. The Audio en-US recordings and contract
   stay separate; text localization does not create a translated official
   recording.
2. Build a throwaway source tree with the existing generated Personal Function
   loader and other staged assets; use the reviewed App Info/Help pack and the
   release's bundled changelog. Generate [the source coverage inventory](app-locale-acceptance.md)
   at this exact source using the #248 tool. The artifact is incomplete if
   the source inventory or unmodified English baseline has drifted.
3. Review and freeze one JSON plan and its **independently trusted** SHA-256
   for one target. A hash freshly computed from unknown inputs is not approval.
   Use schema `1`, `status: "provisional"`, exact alpha `version`,
   `locales: ["es", "pt-BR"]`, target
   `{platform, architecture, channel}`, `revisions: {app, core, audio, website}`
   (full Git commit IDs), `registry_sha256`, `inventory_sha256` and
   `assets` mapping exact canonical packaged paths to SHA-256. The exact
   required English and localized paths are exposed by
   `portable_locale_admission.required_assets()`. Pin every path, including
   unchanged English source assets and the exact build-generated changelog.
   The `--registry` file is the canonical `tool/private-locale-registry.json`
   from the verified projection. The staged Personal/Morning/Affirmations bytes
   are checked against that registry in addition to the delivery plan.

```sh
python3 packaging/portable_locale_admission.py candidate \
  --plan "$FROZEN_PLAN" --plan-sha256 "$TRUSTED_PLAN_SHA" \
  --registry "$CANONICAL_REGISTRY" --assets-root "$ISOLATED_APP_SOURCE" \
  --receipt-output "$NEW_PRIVATE_RECEIPT"
```

Copy that new receipt to `assets/locale-release/portable-receipt.json` only
in the isolated target build tree, declare that exact asset in its temporary
`pubspec.yaml`, and add the verified values as target-only Dart defines:
`OCF_PORTABLE_LOCALE_RECEIPT_SHA256`, `OCF_PORTABLE_LOCALE_APP_COMMIT`,
`OCF_PORTABLE_LOCALE_VERSION`. Do not ship the generic private provisional
enable flag on a public artifact. The staged launcher invokes
`readPortableLocaleAdmission()` once before initial locale selection, and
passes its choices only if both the exact receipt/asset check and the existing
canonical Personal Function loader succeed. Otherwise keep the existing English
choices without changing saved preferences. It must use the same admitted
state for the app's other localized help/guide/cue renderers, not a second
bypass flag. Normal `main.dart` is deliberately not edited by this PR.

On iOS, the staged launcher must supply a native device capability probe. Have
the Swift host return false when `#if targetEnvironment(simulator)` is true,
and also check the packaged Info.plist/Mach-O iPhoneOS identity with the
existing Apple packaging verifier. An arm64 simulator can share the same FFI
architecture as a phone; ABI alone cannot admit it. No store channel or
native iOS notification permission is created by this contract.

## Release verification is separate from a successful build

Use the trusted existing format-specific verifier first. Extract
`flutter_assets` **from that exact candidate artifact** into a disposable,
isolated directory, not from a conveniently similar build-tree copy. Rerun
its platform signing, installer architecture and required compatibility checks.
For iOS personal signing, record the archive-to-installed-package re-signing
lineage and the actual device in the run evidence; an unsigned-archive-only
or Simulator test is insufficient. Then:

```sh
python3 packaging/portable_locale_admission.py release \
  --plan "$FROZEN_PLAN" --plan-sha256 "$TRUSTED_PLAN_SHA" \
  --registry "$CANONICAL_REGISTRY" --assets-root "$EXTRACTED_FLUTTER_ASSETS" \
  --inventory "$SOURCE_INVENTORY_JSON" --evidence "$EXACT_TEST_EVIDENCE_JSON" \
  --package "$EXACT_PACKAGE" --tested-source "$EXACT_TESTED_SOURCE_TREE"
```

This compares the packaged receipt and every English/localized asset byte,
and verifies that the #248 evidence applies to that exact App SHA, source
inventory and package digest. Existing platform package/signing verification
remains authoritative; this tool does not extract or publish. It doesn't
blindly trust an inventory digest copied onto a report with removed rows.
The selected platform needs installed evidence for the real startup, Settings
locale persistence, Browse, Preparation and Help routes; those gates do not
accept an unavailable device as an excuse. Truly unsupported individual
capabilities can include explicit unavailability proof in the target's own
receipt; an untested supported capability remains unverified. Passing a
widget test is never a replacement for that receipt, and source or mocked
policy proof never authorizes public locale promotion.
