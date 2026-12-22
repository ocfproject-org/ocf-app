# Ordinary Android locale payload admission (development gate)

The App must eventually ship the same Spanish and Brazilian Portuguese text
packs in ordinary GitHub Preview and Play builds. Private Language Test
archives are **not** regular installers and must not be relabelled. The existing
English assets, recordings, data IDs and app-language selection behavior remain
unchanged by this development tooling.

`regular-locale-pins.json` references the canonical English payload already
present in main, the exact previously checked provisional projection of
Core/App/Audio (#308), and the separate display-only 65-ID historical cue
projection from Audio #129. It deliberately does not select a new content
revision or reproduce translations. The pair includes personal session
narration, preparation, canonical My Morning cues, affirmations, function
titles, Browse cues, cue prose, guide supplements and historical cues. The
original English historical cues and recording identities stay intact. No
localized official audio is claimed; the packs are still provisional text and
historical reading translations.

## Reuse the verified bytes, not the old app

1. Use a disposable source tree from the reviewed exact locale projection
   (App commit `08599cc25d90ef3c24337fc13205554bc00517df`).
   Regenerate or recover its previously verified payloads using the existing
   rehearsal's pinned Core and Audio sources. Do not copy the old application
   entry point, runner, manifest, signing material or private profile.
2. Put the projected bytes under their exact asset paths listed by
   `regular-locale-pins.json` in a disposable source root. For the new historical
   asset, copy the exact Audio #129
   `docs/localization/historical-human-plus-cues.json` from the pinned source
   commit to `assets/practice/historical-morning-cues.json`. This is a display
   translation, not a stored row rewrite or generated recording.
3. Keep the target's five canonical English assets unchanged. Run the data
   staging gate on an exact isolated checkout of the intended App revision:

   ```sh
   python3 packaging/regular-locale-payload.py \
     --channel github-preview --app-revision "$APP_SHA" \
     --version-name "$VERSION" --version-code "$PREVIEW_CODE" stage \
     --app-root "$APP_ROOT" --source-root "$PROJECTED_ASSETS" \
     --output "$NEW_LOCALE_PAYLOAD_DIR"
   ```

   The output must not exist. The gate verifies the complete pair and English
   hashes before writing anything; it creates only the 17 localized payloads
   and one deterministic, channel-bound receipt. Extra source files (including
   old canary metadata) are not copied. It does not change the app checkout,
   publish a release, turn on locale choices, or claim a native-speaker review.
   For Play use `--channel play` and its own independently assigned version code.
4. A later integrated build step must register the exact assets and receipt
   from this payload, adapt the current runtime using the existing verified
   private loader/admission logic, and preserve the normal channel identities
   and labels. It must not enable a partial pair or silently fall back to
   English for known localized official IDs. Android OS language settings,
   Google Play update behavior and direct Preview installer capability remain
   governed by their separate existing package policies.
5. Verify the actual artifact data against the same expectations:

   ```sh
   python3 packaging/regular-locale-payload.py \
     --channel github-preview --app-revision "$APP_SHA" \
     --version-name "$VERSION" --version-code "$PREVIEW_CODE" verify \
     --archive-format apk "$APK"
   ```

   For Play, check both the AAB (`--archive-format aab`) and the actual derived
   base APK (`apk`), with Play's expected revision/version/channel. The checker
   requires every pinned byte and exactly the ordinary receipt; old Language
   Test metadata, mixed revisions, incomplete pairs, duplicates and extra
   localized members are rejected. This is not a package-identity or signer
   check: use the existing native manifest, delivery and split checks separately
   on every target, including the actual signed package/update path.

The current PR is only the reusable staging/archive gate. There is **no**
regular multilingual installer until the loader/startup wiring, runtime
settings, exact installed package acceptance (including upgrades, local
sessions and offline save/restore), and other normal release gates pass.
No change is made to production English or the existing canary flow.

## Tests

```sh
python3 -m unittest discover -s packaging/tests -p test_android_regular_locale_payload.py
```

Existing App UI CI discovers this test. It checks the actual immutable English
and committed guide assets plus synthetic negative archive/staging cases.
It does not substitute for exercising the full generated locale payload in a
real package; the installed route still needs its own exact evidence.

## Current runtime adapter (stacked development change)

The ordinary Android receipt enables the paired locale runtime only when a
release build explicitly opts in with `OCF_REGULAR_LOCALE_PAYLOAD=true`, the
native manifest package and distribution BuildConfig match, Android returns
the actual installed version and exact embedded receipt digest, and every
pinned asset and model validates. The Preview route retains its independently
verified public distribution certificate. Play uses its actual compiled
ordinary channel and package identity; the existing external delivery gate
must independently verify its real app-signing certificate, not the upload
certificate or Preview pin. No new uncertified Play key is inferred.

A later packaging integration must pass these exact Gradle properties while
registering the staged receipt and assets in the target's disposable Flutter
manifest (no old app source overlay):

- `-Pocf-regular-locale-channel=github-preview` or `play`;
- `-Pocf-regular-locale-receipt-sha256=<staged receipt hash>`;
- `-Pocf-regular-locale-app-revision=<exact integrated source commit>`.

Unmarked ordinary builds keep their original English startup. A missing or
failed full-pair check offers neither regional locale and never overwrites a
saved language choice. The admitted content is shared by the Personal
Function recorder, affirmation reading/recording, My Morning cue projection,
guides, preparation text and localized script reader; recording identities
and original English audio transcripts remain distinct. Historical cue
display text does not replace saved source words. The exact source-preparation
and Browse-cue fixture bytes are imported from the existing #308 draft;
the historical fixture is the exact Audio #129 display translation. They
remain outside the ordinary pubspec until deliberate stage admission.

The runtime test exercises synthetic complete-byte pair fixtures for both
channel receipts, negative byte/identity cases, actual pinned guide and
historical assets, and the existing recorder/affirmation model readers. For
a complete semantic rehearsal, supply the exact staged locale asset root:

```sh
OCF_REGULAR_LOCALE_FIXTURES="$NEW_LOCALE_PAYLOAD_DIR" flutter test \
  test/regular_locale_admission_test.dart
```

The full-payload case is otherwise skipped. Actual Android build, derived
Play base package, installed Settings/recording/cues/offline and update
verification, and release readiness remain separate; neither this draft nor
its fixture tests is a signed installer.
