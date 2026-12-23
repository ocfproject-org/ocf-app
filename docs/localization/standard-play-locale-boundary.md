# Separate default Play from ordinary locale admission

The default (unstaged) Play bundle rehearsal compares five bundled English
catalog and practice inputs with the exact selected App source tree. The
current source also bundles the independently approved Spanish and Brazilian
Portuguese cumulative changelog pair; both archives must match their exact
source bytes. It rejects private canary, ordinary locale content receipts,
and unregistered localized content in every bundle module. Localized Android
system resources and the admitted changelog archives are not private data packs.
The same read-only check can inspect an already built or signed default AAB:

    python3 packaging/check-standard-play-locale.py PATH_TO_AAB --english-source EXACT_APP_TREE

Current ordinary Play with the separately staged full locale payload uses
`check-regular-android-package.sh` instead. That gate requires the exact Play
receipt, version, revision, English data, selected translated content and
native generation markers; it must not be replaced by the default check.
Both rehearsal paths must retain the existing Play package identity
`org.ocfproject.ocf`, application label **Open Consciousness Functions**, and
exclude the GitHub Preview installer capability. Preview remains
`org.ocfproject.ocf.preview` and is named **OCF Preview**, including regular
language-enabled builds. This does not change the Play Store listing name.

These are package checks, not installed or distribution evidence. For a future
full signed Play candidate, preserve the exact admitted App/Core/Audio inputs.
Do not turn the Android Preview bridge on for Play or borrow its APK
certificate or receipt. When authorized, test the Play-generated installed APK
set (base and required splits) against the Play distribution certificate.
Keep the signed upload AAB, release record and exact installed payload evidence
distinct. A local build or bundletool rehearsal does not prove Play distribution.
Independently verify each desktop target's installed package. Downloadable locale
updates remain a separate product capability.
