# Separate standard Play from provisional locale testing

The ordinary Play bundle rehearsal compares five bundled English catalog and
practice inputs with the exact selected App source tree. It rejects private
provisional text packs and Android Preview or direct-installer locale receipts
in every bundle module. It makes no changes to the language selector or store
configuration. Localized Android system resources are not a private data pack.
The same read-only check can inspect an already built or signed AAB:

    python3 packaging/check-standard-play-locale.py PATH_TO_AAB --english-source EXACT_APP_TREE

This is a package-isolation check, not locale admission or installed evidence.
It does not verify package identity/signing or replace the existing AAB
validation and signed-upgrade checks.

To make Spanish and Brazilian Portuguese available in a future Play build,
freeze the exact vetted App/Core/Audio inputs and bundled locale data. Use a
distinct store admission contract: do not turn the Android Preview bridge on
for Play or borrow its APK certificate/receipt. Verify the exact production
candidate and English baseline against independently pinned assets; when
authorized, test the Play-generated installed APK set (base and required
splits) and its Play distribution certificate. Keep the signed upload AAB,
release record and exact installed payload proof distinct. A local build or
bundletool rehearsal is useful but does not prove Play distribution.
Independently verify the corresponding desktop target's own installed package
and do not reuse Android evidence there. A downloadable locale update feed
is separate from initially bundling already approved translations.
