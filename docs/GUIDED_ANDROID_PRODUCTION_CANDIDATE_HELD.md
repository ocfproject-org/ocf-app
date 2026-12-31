# Android ordinary guided production candidate routing (held)

This source changes neither released behavior nor release authorization. `packaging/guided-android-release-policy.json` is committed `held`; historical sources without the marker and held sources route through the original ordinary Android paths. It makes no calls to proof metadata while held. F-Droid, Apple, desktop, tvOS, current source proof router and visual scenes remain untouched. No public activation or release has been performed.

## Distinct source-bound candidate marks

`guided_android_release_policy.py` selects `guided-candidate` only from an exact reviewed product-source Git blob. An eventual qualified policy must have a proven **ancestor** source, the independent qualified triple ABI policy (from #590), and all ten closed-schema independently reviewed receipt documents under `packaging/guided-android-release-evidence/`. The activation diff must consist solely of the policy and these exact receipt files. It may not change product, renderer, audio, locale, ABI, source evidence, release code or visuals after proof. Repeat proofs against the new exact source after a subsequent product change. Hold rather than silently drop guided functionality on a stale or malformed policy. The existing old two-entry direct updater receipt and historical dual Play bundle names are unchanged.

The explicit receipt kinds/checks in source are: original hosted Android native QA; actual ARMv7, ARM64 and x64 full guided runtime/audio; physical 32/64-bit TV remote/HDMI playback; Preview same-certificate private install/update/rollback, legacy pair + separate ARMv7 receipt transport; actual Play identity/device ABI/split runtime/update/rollback; full detailed assets, licenses, cue metadata, native mixer, unchanged English and verified inner locale parity (or owner-approved explicit fallback), exact truthful frozen translated notes; required exact-source CI; and a separate reviewed candidate activation binding all other receipt digests. Sanitize receipts, retain actual privately reviewed evidence separately, do not commit user media/device secrets, and never populate these receipt fields using synthetic test values. Receipt digest structure is not itself proof of a device observation; reviewers must verify actual evidence and protected context. The hosted receipt also binds the original successful native Android Actions job/run/artifact and exact observed package/runtime receipt SHA. A future protected plan independently validates the original job metadata and the actual bounded observation ZIP and receipt bytes. Expired/unavailable evidence fails closed, rather than accepting hashes without accessible proof. Do not insert a QA marker or initiate a new proof from this source.

When independently qualified, only the original canonical protected-main push, attempt 1, exact head and clean control checkout can select the production unsigned candidate. The workflow chooses `--guided-release-control` distinct from `--guided-qualification`; direct Preview requires the original exact GitHub installer identity and regular locale staging, Play the original Play identity without installer. No automatic fallback to unmarked production if a qualified manual replay, wrong ref, or stale source is requested. BuildConfig and Dart defines must agree on `OCF_MAIN_GUIDED_VISUALS=true` and the separate `OCF_MAIN_GUIDED_RELEASE_CANDIDATE=true`; Gradle checks the staged exact policy digest and rejects direct installer qualification-mark-only variants. The receipt policy and exact reviewed native/license notice asset tree are staged only in disposable production-candidate source; normal or credential-free QA source never receives them. Independently inspect generated BuildConfig, exact archived native HTML/art/notices, actual approved locale receipt/content/frozen localized release history, and both guided native dynamic engine exports for each required ABI. Source and control content verification algorithms must agree. Actual installed normal native renderer capability and normal application behavior remain real qualification checks, not inferred from static asset presence.

## Post-candidate delivery is held separately

The source activation above can only retain an exact **unsigned** production candidate on the original protected route. The existing local paired/single direct preparation verifier independently checks the exact data and rejects `--sign` on a guided candidate. Existing Play admission independently checks the exact candidate package/receipt/source/frozen content, then deliberately stops **before candidate output/provider writer/signing**. Historic and ordinary held candidates do not enter these new guided checks unless a held marker is actually present (then unexpected embedded detailed/production assets fail). Do not repurpose the new source policy as upload permission.

A separate reviewed post-candidate admission must bind the actual immutable original-run signing input digest, source, package identity, version, ABI/channel, existing signer authorization, actual signed package/device runtime and update/rollback proof, to independently authorized channel release/readback. The final signed bytes cannot self-authorize by a digest embedded in their own pre-build source. Use existing exact protected Play candidate/provider and signing gates; no signer-key change, no direct updater on Play, no Store upload/review/publication conflation. Direct Preview must use actual original hosted artifacts only, preserve old pair/aliases and separate ARMv7 proof, sign with the existing authorized identity in a separate admitted action, verify same-certificate upgrade/rollback on real devices and retain independent exact digest and public readback. Existing ordinary release train, installer permissions, signing policies, note freezes and previous public receipts remain unchanged. This candidate step does not add or alter a provider writer, dispatch a workflow, or publish a guided app.

Before any activation, reconcile #590 ABI/source package routing, including real triple ABI split checks and physical ARMv7 direct proof. Run all exact source gates on the integrated stack, including actual platform proof and final installer inspection, and keep the actual device/ABI/TV/upgrade/rollback/locale/asset/license/signing evidence. Retain the existing full guided user scope across Preview and Google Play; no lightweight substitution. The source reviewed note must truthfully describe the actually enabled feature in all required translations; a draft qualification note is not a production completion claim. See `GUIDED_INSTALLER_RELEASE_ADMISSION.md` for other OS paths and truthful delivered completion notice requirements.

## Held local unsigned post-candidate consistency observation

The standalone `packaging/guided_android_postcandidate.py` is a read-only,
local consistency check for a future actual independently qualified
protected-source unsigned input. It does not call the network, device,
signer, provider or produce an update/publication receipt. Current held
source refuses the source-scope gate. Existing authoritative original-run,
actual full package, protected source and receipt checks must still be
reverified; local matching hashes by themselves are not proof of origin.

It consumes the actual existing unsigned-only Preview
`preview-preparation.json` and separate
`preview-armv7-preparation.json` directories, and a separate actual held
Play staging observation with original artifact ZIP and unsigned AAB.
It checks exact shared source/tag/run/release/frozen notes, original job
and artifact identities, local per-ABI APK/AAB digests, actual embedded
English notes/locale receipt and ABI path consistency, unsigned archive
shape, and original local Play archive member digest. It rejects signed
inputs, repeated identities, mismatched source/run/note/bytes, missing
ABI and unexpected package files. It does not reconstruct or download
any artifact. Legacy pair and separate ARMv7 evidence layout unchanged.

For a future separately reviewed explicit read-only caller,
`play/admission.py download(..., held_observation=True)` may retain
`held-guided-play-unsigned-observation.json` inside the already verified
private local staging directory **only after** the existing actual full
guided Play package check. It still raises the same existing guided Hold
before candidate/provider output. The default download call writes no
held observation; ordinary historical behavior remains unchanged. No
new workflow, CLI/provider path or activation exists.

Future local-only invocation after the actual exact source policies and
genuine private preparations have been independently qualified:

```sh
python3 packaging/guided_android_postcandidate.py --held-local-observation   --source "$EXACT_QUALIFIED_SOURCE" --preview-pair "$PRIVATE_PAIR"   --preview-armv7 "$PRIVATE_ARMV7" --play-stage "$PRIVATE_PLAY_STAGE"   --receipt "$PRIVATE_NEW_OBSERVATION"
```

The result is only local unsigned consistency and local source-policy shape,
never authoritative live provenance, independent full package verification,
private signing authorization, real signer/runtime/physical/rollback,
store delivery or publication. A separate trusted externally reviewed
artifact-bound private-sign-only authorization and post-sign actual
device/delivery review remain required. No trust key, signing route,
or production approval was implemented here.
