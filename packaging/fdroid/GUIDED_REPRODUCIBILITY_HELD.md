# F-Droid full guided qualification and reproducibility — held

This is a separate channel contract, not a modification of the ordinary hosted `apk` matrix, Play AAB or GitHub Preview release. Exact reviewed input is the combined local `b12743052b371f64ccd653e150ec799346c18d2b` rehearsal. `build-unsigned.sh` and `org.ocfproject.ocf.draft.yml` remain byte-for-byte unchanged. The latter is still a local non-submittable metadata draft. `guided-reproducibility-policy.json` is **held**, `admitted:false`, `publication_authorized:false`, with `production_recipe`, `metadata_submission` and `apksigcopier_tool` null. No production F-Droid route is enabled. No signature, archive, store submission, real build or device operation was performed for this contract.

Official F-Droid [Reproducible Builds](https://f-droid.org/docs/Reproducible_Builds/) explains verification against upstream developer-signed APKs by copying/verifying the embedded APK signature; APK v2/v3 covers the package's remaining bytes, not merely decompressed member hashes. Its [Build Metadata Reference](https://f-droid.org/docs/Build_Metadata_Reference/) and [Submitting Quick Start](https://f-droid.org/docs/Submitting_to_F-Droid_Quick_Start_Guide/) specify the independent build recipe, developer reference binary (`Binaries` or per-build `binary`) and allowed signing-key fingerprint. Our draft currently has only the existing candidate developer SHA-256 pin. It does not establish F-Droid approval, the actual developer certificate or the Play app-signing certificate. Do not fabricate a `Builds`/`Binaries` entry, signed URL/version or submission receipt.

## Explicit separate unsigned qualification recipe

`packaging/fdroid/build-guided-qualification.sh --held-qualification EXACT_SOURCE VERSION_NAME VERSION_CODE NEW_FIXED_WORK_DIR PINNED_PROJECTM_CHECKOUT VERIFIED_LOCAL_LOCALE_SOURCE FROZEN_CHANGELOG` is a future local/approved reproducibility qualification recipe only. It is not called in any workflow; **do not run this simply to set a proof flag**. Provision the separately reviewed pinned Flutter revision, Gradle 9.5.0, Android SDK/NDK 27.1.12297006, CMake 3.22.1, locks and offline dependency caches. Set `OCF_FDROID_FROZEN_NOTES_SHA256` to the independently frozen exact note digest. Both builders must use the same fixed canonical build workspace/tool versions, locale source and source date epoch so embedded Flutter paths, NDK/compiler/linker outputs, R8/Art Profiles and SDK revisions can be audited; actual F-Droid buildserver inputs remain to be reviewed. Use clean independent machines/containers, not copied prebuilt `.so` files or an APK copied to a second path.

The recipe archives the exact clean source, stages the whole locale payload against immutable pins using a local already-verified source input, stages the exact frozen English and four translated release-note files and compiled native notification resources. No external recording/music fetch; the approved existing textual source inputs must be produced/reviewed independently, not translated ad hoc. Native ProjectM/ProjectM-eval are built from the original pinned clean local public source checkout through `stage-android-projectm.sh --measured-regular`, with original notices and all three eligible ABIs `armeabi-v7a`, `arm64-v8a`, `x86_64`. No raw presets, private media, raw authoring archive, private design or demo movie is bundled. Full exact approved detailed native HTML, six artworks, catalog, bundled authored cues/ambience and all source-declared Flutter app data, existing lawful source notices and guide materials are verified. No renderer-less or lightweight-only substitute.

The distinct `ocf-fdroid-guided-unsigned` / `OCF_FDROID_GUIDED_QUALIFICATION=true` native/Dart route uses the common store identity `org.ocfproject.ocf` and `OCF_STORE_BUILD=true` (common store identity, updater disabled), but **not** `ocf-store-unsigned`, Play ABI rehearsal, direct GitHub updater, Preview/Labs IDs or `OCF_MAIN_GUIDED_RELEASE_CANDIDATE`. It pairs `OCF_MAIN_GUIDED_VISUALS` with real native renderer and exact triple ABI build. It requires a separate `fdroid` locale receipt and generated native qualification descriptor binding policy, source, actual renderer staging manifest, locale and notes. Native locale admission matches the marked installed package, exact source receipt digest and actual single signing-certificate fingerprint against the existing draft developer pin. Same-package Play cannot open `fdroid`, nor reverse. An unsigned package or ephemeral/wrong cert cannot prove installed F-Droid locale admission. This is not an authorization to use that certificate. The ordinary Play/Preview behavior and existing signing/updater policies remain untouched.

## Actual artifact verification and separate reproducibility evidence

`verify_guided_candidate.py` is a read-only source/package inspector; `prepare` only stages exact receipts/notices in a disposable archive. `inspect` requires exact clean source, version/code, renderer manifest and independently frozen notes; directly inspects APK ZIP and exact six native libraries in each ABI, ELF/ZIP 16 KiB alignment with the existing distinct ARMv7 userspace rules, exact native guided/render/locale exports, compiled native notification inventory, exact package/SDK identity and absence of direct installer permissions/provider/queries, unsigned status, exact content/locale/English pins and closed app data tree. The existing cross-channel guided content gate still refuses `fdroid`; this is its independent counterpart, never a Play receipt disguised as F-Droid.

`compare` requires three independently supplied local files (upstream unsigned output, separately rebuilt unsigned output, actual developer-signed reference). It checks both unsigned outputs and the existing signed artifact through the same exact source/content/identity/license verifier, requires byte-identical unsigned SHA, verifies the reference with the pinned Android SDK `apksigner verify --verbose --print-certs` (single matching metadata draft cert, v2/v3 signature), then runs the reviewed exact **local** `apksigcopier compare signed.apk --unsigned rebuilt.apk` verifier. It does not use a key, call a signing operation, create a distribution APK or submit metadata. The verifier tool/executable/distribution/version pin is intentionally null pending independent review; no compare is runnable until then. The comparator and direct certificate verifier use the same exact selected SDK build-tools 36.0.0 `apksigner`, a closed system-plus-selected-SDK PATH with lookup equality enforced, and a clean subprocess environment; any `APKSIGCOPIER_*` environment override is rejected, not used to force a comparison pass. F-Droid's documentation and the reviewed [upstream apksigcopier FAQ/source](https://github.com/obfusk/apksigcopier/tree/3546ac613de67d8328eb8ee73d09d00636e71845) identify recent `apksigner` alignment and embedded-path compatibility issues. The separate held synthetic qualification (reviewed apksigcopier 1.1.1, SDK 36.0.0, preverified 16 KiB unsigned APK, no OCF package/key) observed that default signing replaced the 0xd935 alignment field and failed exact signature comparison, whereas signing with `--alignment-preserved` retained the verified alignment and passed v2/v3 comparison; tampered unsigned bytes were rejected. This is evidence for a **future independently reviewed F-Droid-only signer recipe prerequisite**: preserve already-verified native ZIP alignment, verify exact developer signature and post-signing 16 KiB alignment, and require the actual independent OCF unsigned byte match plus signature comparison. It does not approve signing, alter Preview/Play signing, activate a comparator tool pin, or establish real OCF package reproducibility. Solve any byte differences rather than weakening the proof to member hashes, disabling alignment checks or overriding comparator defaults. Actual independent build provenance is not established by equal local file hashes/paths; retain external F-Droid buildserver/recipe, audited toolchain and reviewed exact source/log/artifact evidence separately. Even after successful signature/byte matching this checker reports `admitted:false`, `publication_authorized:false`, `independent_build_verified:false`, and `installed_runtime_verified:false`.

Before any separate production admission: actual full guided native renderer/audio/seek/pause/reduced-motion/remote/TV on all ABIs, exact reviewed cues/pose/locale/inner-document behavior (do not advertise zh-Hans detailed parity from outer texts alone), owner-approved fallback presentation where necessary, saved settings/portable import and same-certificate installed upgrade/rollback; audited F-Droid free-source/NDK/Flutter prebuilt dependency recipe, exact source and licenses for all existing assets/audio/fonts, ProjectM LGPL and notices, no proprietary SDK/credentials/private material, source code and buildserver recipe eligibility; independently verified actual developer signing identity and original APK reproducibility, actual F-Droid metadata `Builds`/source commit/version and signed binary URL, `fdroid lint`/buildserver and review/submission approvals, exact final receipt/package identity and public readback. Keep Play signer/installer/update paths distinct, no assumed cross-channel upgrade if cert differs. A new source policy and independent post-artifact authorization are required before production or metadata submission; the held draft cannot be made public by a local proof flag or merely changing YAML.

## Separate disposable synthetic equality step (not developer admission)

The existing exact offline builder and real developer-reference verifier are
already sufficient once independently reviewed production inputs and actual
developer signature exist. Before that, `compare-synthetic-qualification.py`
is a **separate held hosted-only test** for two independently supplied actual
unsigned builder-output directories. It requires the first attempt of a GitHub-hosted
runner in the exact OCF repository, rejects the production main push and known
production-signing/provider environment, and checks the declared actual clean
source before inspecting any builder output or generating a synthetic key. It never changes the production
`apksigcopier_tool` pin (which must remain null here), draft certificate,
metadata, production recipe, store updater, or signing policy.

A future separately reviewed credential-free hosted qualification must first
establish two clean independent build environments with the **same canonical
workspace**, pinned Flutter/Gradle/SDK/NDK/projectM/eval sources, independently
prepared offline dependency caches, immutable locale inputs and approved
frozen notes. Existing `stage-regular-locale-payload.sh EXACT_SOURCE fdroid
VERSION CODE NEW_OUTPUT` can produce the pinned textual source payload;
the standalone F-Droid builder independently verifies each required localized
and English byte again. Do not manufacture a synthetic published
CHANGELOG heading, download protected media, copy prebuilt renderer libraries
between builders, or silently turn the ordinary hosted APK/Play route into
F-Droid. Obtain the explicit independently reviewed exact notes digest,
including all four translated packs, then run the existing builder separately
in each reviewed environment:

```sh
OCF_FDROID_FROZEN_NOTES_SHA256="$FROZEN_SHA" \
  bash packaging/fdroid/build-guided-qualification.sh --held-qualification \
  "$SOURCE" "$VERSION" "$CODE" "$FIXED_WORK" "$PINNED_PROJECTM" "$VERIFIED_LOCALE_SOURCE" "$FROZEN"
```

The two actual unsigned outputs, the renderer SHA manifest, both original
builder receipts, and their exact APK checksum file must be supplied to the
same **disposable, authorized comparison environment** under separate
runner-local directories. Do not put these packages in public artifacts or
use a real developer key. There is no newly authorized transfer/hosted workflow
here: a reviewed private transfer or independently isolated local builder
arrangement, canonical-path reproducibility, and independently prefilled
offline cache provenance still need real qualification. Two copied files or
two local paths do not establish independent build provenance.

The prior independently reviewed synthetic tool fixture established
apksigcopier 1.1.1 with Click 8.1.8 in a deterministic isolated zipapp
SHA-256 `5598b876d481726c67bb98f820e27a9ce3288ecc05229c74d66c7e62a6d3dd1a`.
Its exact public wheels were respectively
`0834bb7d6f3607bb0994cf8cd2e26b8f0c9d481e13b75872e0fa9cec052e519b` and
`63c132bbbed01578a06712a2d1f497bb62d9c1c0d329b7903a866228027263b2`;
recreate the independently reviewed executable exactly, not a mutable package
or ambient PATH tool. This synthetic-only fixed tool digest does **not**
populate the separate real developer comparison policy pin. The existing
reviewed isolated SDK signer environment remains mandatory.

```sh
python3 packaging/fdroid/compare-synthetic-qualification.py \
  --held-synthetic-compare --source "$SOURCE" --version "$VERSION" --build "$CODE" \
  --builder-a "$RUNNER_TEMP/builder-a-output" --builder-b "$RUNNER_TEMP/builder-b-output" \
  --frozen-notes "$RUNNER_TEMP/frozen-changelog.md" --frozen-notes-sha256 "$FROZEN_SHA" \
  --reviewed-tool "$RUNNER_TEMP/apksigcopier-reviewed.pyz" --android-sdk "$ANDROID_HOME" \
  --receipt "$RUNNER_TEMP/fdroid-synthetic-equivalence-receipt.json"
```

The helper re-inspects both actual unsigned APKs using the full existing
source/locale/native/asset/license/manifest/16 KiB gate, checks original
builder receipts against those actual inspections and requires byte-identical
unsigned APKs and renderer manifests. Only then may it generate a new
throwaway signer in private disposable scratch, sign the first APK with the
already verified SDK36 alignment-preserving synthetic recipe, verify the
actual single non-developer certificate, v2/v3 signatures, signed ZIP
alignment and exact content, and use the reviewed comparator against the
**other** actual unsigned APK. Exact input/reference digests are rechecked.
The synthetic key and signed reference are deleted even on failure; no
package or key is emitted by this comparator. A bounded held receipt reports
actual observations or a fixed failure stage, never raw tool output. Its
`independent_build_verified`, `developer_signature_verified`,
`installed_runtime_verified`, `production_recipe_verified`,
`metadata_submission_verified`, `admitted` and `publication_authorized`
remain false even after synthetic equality succeeds. Real independent builder
provenance, actual developer-signed equivalence, F-Droid source/license and
metadata/buildserver review, physical runtime/upgrade and final publication
admission are separate. No two-build hosted workflow or native compilation,
synthetic signing, or actual F-Droid submission was performed by preparing
this source.

## Independent offline input preflight before the two builds

The current ordinary hosted Play job provisions public pinned Flutter, Gradle,
SDK/NDK/CMake and a text-locale projection, then uses online Gradle dependency
resolution. That is **not** an F-Droid offline dependency cache witness. At
this source the generated Dart lock has 44 public `pub.dev` hosted SHA-256
entries and five Flutter SDK entries; the Android source pins plugin versions
and Gradle distribution SHA, but has **no Gradle dependency lockfiles or
dependency verification metadata**. A matching observed Gradle cache cannot
be advertised as a locked/independently approved resolver graph.

For a future expressly approved *disposable* hosted two-builder test, prepare
two separate clean environments with the following identical absolute layout
(each environment has its own files and dependency cache, not a copied cache
or a copied APK). No production account/key, private media, shared user
Gradle/Pub home, or public APK/key artifact transfer:

```
/opt/ocf-fdroid-held/
  source/                  exact reviewed App checkout, tracked clean
  flutter/                 pinned Flutter checkout with required SDK artifacts
  jdk/                     approved JDK 21 distribution
  android-sdk/             platform36, build-tools36.0.0, NDK27.1.12297006, CMake3.22.1
  gradle/gradle-9.5.0-all.zip
  gradle/gradle-9.5.0/     exact unpacked distribution
  gradle-home/             dedicated public Maven artifact/resolver cache
  pub-cache/               dedicated app-resolution cache
  projectm/                pinned public ProjectM + pinned vendor/projectm-eval
  locale/                  independently projected, verified pinned textual inputs
  frozen/CHANGELOG.md      independently approved frozen exact English notes
  work/                    MUST NOT exist before the actual offline build
```

In each environment provision the tool distributions from the existing
reviewed public pins and verify actual distribution hashes and source
revisions. Independently prefill the dedicated Pub cache from the exact
reviewed `pubspec.lock` with `flutter pub get --enforce-lockfile` in a
disposable preparation archive, not the clean control checkout; preserve the
actual `hosted-hashes/pub.dev` sidecars. Prefill the Maven dependency artifacts
and resolver metadata using a separately reviewed public-only dependency
resolution run for the **same F-Droid configuration and source** after the
required staging. The existing Play cache or a generic Gradle
`:app:dependencies` report alone cannot establish complete F-Droid offline
resolution. In particular the actual configuration, included Flutter Gradle
build, plugin/transitive dependencies, artifact transforms and SDK artifacts
must all be available when the existing builder executes with
`--offline --no-daemon --no-build-cache`. Do not add init scripts, signing or
credential config to either dedicated cache. Do not change the ordinary
release workflow or source locks to get a pass. Record the independent
provisioning/runner identity, exact approved public artifact provenance,
actual dependency resolution graph and offline network isolation separately.
The Gradle transitive lock/verification gap must be resolved by independently
reviewed source and real buildserver evidence before production.

The new `preflight-offline-inputs.py` is a bounded read-only source preflight
on that *fixed* layout. It has no external Python dependency beyond the
existing local source verifiers and never resolves/downloads dependencies,
executes a build, signs, installs or reads cache credential/config contents.
It inherits the held exact first-attempt GitHub-hosted OCF scope and rejects
production/provider environments. It checks the exact clean source, source
epoch, build inputs, pinned tool revisions/Gradle zip digest, selected SDK/JDK
tool/package hashes, verified pinned English/localized text input and exact
frozen English/four localized note bytes. It observes only lock-listed public
Pub packages and their SHA sidecars/extracted package-tree digests, and the
dedicated Gradle Maven `files-2.1` coordinate/artifact content-addressed SHA1
paths plus actual SHA-256/mode/size inventory. It rejects redirected or
mutable/repeated artifacts, unexpected lock sources, private/init config,
oversized observations, noncanonical paths and missing metadata directories.
It does **not** read private resolver metadata contents or certify actual
archive extraction provenance, a complete resolver graph, all toolchain
bytes, or complete offline build sufficiency.

Future invocation in each independently prepared canonical environment:

```sh
export FLUTTER_SDK=/opt/ocf-fdroid-held/flutter
export ANDROID_HOME=/opt/ocf-fdroid-held/android-sdk
export JAVA_HOME=/opt/ocf-fdroid-held/jdk
export GRADLE_BIN=/opt/ocf-fdroid-held/gradle/gradle-9.5.0/bin/gradle
export GRADLE_USER_HOME=/opt/ocf-fdroid-held/gradle-home
export PUB_CACHE=/opt/ocf-fdroid-held/pub-cache
cd /opt/ocf-fdroid-held/source
python3 packaging/fdroid/preflight-offline-inputs.py --held-input-preflight \
  --source "$SOURCE" --receipt "$RUNNER_TEMP/fdroid-inputs-$BUILDER.json" \
  observe --builder "$BUILDER" --version "$VERSION" --build "$CODE" --frozen-sha256 "$FROZEN_SHA"
```

`BUILDER` is explicitly `a` or `b`. Compare the two bounded input observation
receipts only through a separately reviewed authorized private transfer
(they contain public dependency coordinates and digests, not raw packages,
keys, files or credentials):

```sh
python3 packaging/fdroid/preflight-offline-inputs.py --held-input-preflight \
  --source "$SOURCE" --receipt "$RUNNER_TEMP/fdroid-input-equivalence.json" \
  compare --builder-a "$RUNNER_TEMP/fdroid-inputs-a.json" \
          --builder-b "$RUNNER_TEMP/fdroid-inputs-b.json"
```

A successful equality receipt is only a same-observed-inputs witness; the
actual independent provenance, Gradle lock, offline build, developer signer
and publication/admission booleans remain false. The actual existing held
offline builder must still execute separately in each environment with its
new canonical `work` directory, frozen notes digest and exact locale/renderer
inputs, then the separately held synthetic equivalence verifier must compare
the two actual unsigned outputs against a fresh disposable signed reference.
Any cache or output difference, missing dependency, or build failure must be
diagnosed rather than resolved by reusing another builder's output or ignoring
an artifact. No two-builder provisioning run, actual cache inspection, build,
signing or new hosted trigger was performed in preparing this source.

## Reviewed Gradle metadata coverage before independent offline builds

At exact `cba7ab31eb5837424e1e06a68a388153a9e2eb34`, the Android source
still contains no Gradle dependency lockfile and no
`android/gradle/verification-metadata.xml`. The distinct held canonical
builder path has not actually been provisioned. The earlier tiny synthetic
signature comparator result is not a full APK or dependency provenance
witness. Do not manufacture a lock/checksum from the current user's cache
or copy one builder's existing cache to the other.

Gradle's official [dependency verification](https://docs.gradle.org/current/userguide/dependency_verification.html)
and [dependency locking](https://docs.gradle.org/current/userguide/dependency_locking.html)
contracts distinguish observed checksums, independent trust and locked
resolution. The actual useful next provisioning work, separately reviewed
and authorized, is:

1. Use the exact canonical disposable source/tool/cache layout above on a
   dedicated public-only environment. Prepare the exact F-Droid staged
   archive (local.properties, verified pinned locale/frozen notes, renderer
   source, qualification descriptor and the same explicit unsigned F-Droid
   native/Dart properties as the existing builder). Do not run Gradle in the
   clean control checkout. The existing offline builder is deliberately not
   an online prefill script; isolate and review a preparation/resolution
   procedure before actual prefill. No production signer, account, private
   media, direct/Play installer flags or raw public APK artifact.
2. A *candidate bootstrap* dependency-resolution invocation in that prepared
   archive can use its exact pinned `GRADLE_BIN`, same F-Droid properties,
   dedicated cache and these Gradle switches/tasks:

   ```sh
   "$GRADLE_BIN" --no-daemon --no-build-cache \
     --write-verification-metadata sha256 \
     :app:dependencies :app:buildEnvironment
   ```

   The omitted properties must be the exact separately verified existing
   F-Droid descriptor/native/Dart/locale/ABI inputs from the builder, not
   defaults or another channel. This command is a bootstrap inventory only:
   Gradle's documentation warns generated metadata trusts what was fetched
   and may miss task-time/custom resolution. A dry-run, one dependency
   report, AGP version pin or equal cache hash cannot establish complete
   graph or origin. Do not use this command on the actual host now.
3. Independently review the full public artifact provenance (including
   plugin marker, plugin/buildscript classpaths, included Flutter Gradle
   build, Maven POM/module metadata, JAR/AAR and all actual task-time
   dependencies) against appropriate publisher/verified upstream checksums
   or signatures and retain the trusted evidence separately. The exact
   metadata must explicitly verify metadata plus SHA-256 without broad
   ignored/trusted-artifact bypasses. A checksum annotated “Generated by
   Gradle” is not independent verification; provenance and licensing need
   review of the actual external source/artifact. Source review—not an
   automatically generated file—must freeze the exact reviewed metadata
   bytes and their independent expected SHA before qualification.
4. Review appropriate Gradle dependency-locking source for **all actually
   used resolvable configurations** and relevant project/buildscript/included
   build scopes. In an approved disposable preparation only, Gradle's
   `--write-locks` on actually resolved lockable configurations can produce
   candidate lock state; it does not establish coverage if a configuration
   is never resolved or locking was never enabled. Capture the actual
   resolved configuration/component/edge graph and selected artifact digests
   (including task-time resolution and transforms), independently review it
   with the lock and metadata bytes, and retain source/tool/output evidence.
   Do not invent a lockfile from a cache listing or edit the pinned Flutter
   checkout to fake a lock. Any real reviewed lock/metadata source change
   needs a new exact-source review before the two separate builds. Actual
   strict offline build with no dependency download and no omitted
   configuration is still required; record actual Gradle strict verification
   behavior and dependency graph, not a synthetic flag.

The narrow `check-reviewed-gradle-metadata.py` **read-only** checker consumes
the two actual existing offline-input observation receipts and an independently
reviewed actual Gradle metadata XML plus its independently supplied expected
SHA-256. It reuses the existing exact source/input equivalence verifier
before checking metadata, accepts only the closed checksum-only,
metadata-inclusive form, exactly one SHA-256 per artifact, safe immutable
coordinates, and no broad trust, alternate digest or verification bypass.
The reviewed inventory must exactly cover both dedicated actual Maven cache
artifact inventories (no unseen/missing/mismatched/extra files). It does not
generate metadata or lockfiles, execute Gradle, fetch dependencies, inspect
credential config, infer actual graph completeness or authenticate the
independent review that provided the expected SHA. An actual generated
metadata form outside this explicitly held strict shape requires review,
not an automatic parser relaxation. No raw metadata or artifact content is
emitted, only exact digests and count.

Future explicitly held invocation in the approved disposable comparison
environment, with the actual independent preflight observations and
independently frozen reviewed XML supplied privately:

```sh
python3 packaging/fdroid/check-reviewed-gradle-metadata.py \
  --held-checksum-coverage --source "$SOURCE" \
  --builder-a "$RUNNER_TEMP/fdroid-inputs-a.json" \
  --builder-b "$RUNNER_TEMP/fdroid-inputs-b.json" \
  --reviewed-metadata "$RUNNER_TEMP/verification-metadata.xml" \
  --expected-metadata-sha256 "$INDEPENDENT_REVIEWED_METADATA_SHA" \
  --receipt "$RUNNER_TEMP/fdroid-gradle-checksum-coverage.json"
```

The coverage receipt is a necessary observed-artifact integrity cross-check,
not a Gradle dependency lock, proof of actual graph or publisher provenance,
independent builder, actual offline strict-build result, real F-Droid
developer signature or publication admission. All those booleans remain
false even when coverage matches. Actual independent provisioning, immutable
source review and two real offline APK builds, followed by the separate
synthetic comparison and real F-Droid review, remain outstanding.
