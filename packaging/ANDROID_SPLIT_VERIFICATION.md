# Offline Android Play split preflight

Run this check on a Linux workstation before handing an upload-signed
`org.ocfproject.ocf` bundle to the Play release operator. It does not sign the
bundle, contact Play, or install APKs.

Requirements: Bash, Python 3, `readelf`, Java and `keytool`, Android Build
Tools 36.0.0 in `ANDROID_HOME`, and bundletool 1.18.3. Set `BUNDLETOOL_JAR`
to its standalone JAR, or `BUNDLETOOL_CLASSPATH` to its complete classpath.
If required, set `JAVA_HOME` for the matching Java tools. Use a local copy
of the AAB and the SHA-256 from its separate handoff receipt; do not put
upload-signed bundles or credentials in CI or Git.

```sh
export ANDROID_HOME="/path/to/android-sdk"
export BUNDLETOOL_JAR="/path/to/bundletool-all-1.18.3.jar"
./packaging/check-play-bundle-splits.sh \
  "/path/to/candidate.aab" VERSION_CODE EXPECTED_AAB_SHA256
```

The script verifies the exact AAB hash, then uses a temporary self-signed key
to examine split sets for these **synthetic** devices (English, 420 dpi):

| Android SDK | Device ABI | Expected result |
| --- | --- | --- |
| 24 and 36 | arm64-v8a and x86_64 | Each set has one base; correct package, code and temporary signer; no other ABI; required Flutter/OCF native libraries; 16 KiB ZIP/ELF alignment |
| 23 | arm64-v8a | Bundletool rejects the unsupported SDK |
| 24 | armeabi-v7a | Bundletool rejects the unsupported 32-bit ABI |

An unrelated tool failure does not count as a passing rejection. The
temporary key, APKs and specs are removed on exit. Never install or distribute
the temporary-signed APKs: they cannot prove a Play-signed upgrade and could
conflict with the production package on a tester's device.

A pass does **not** establish Play acceptance/signing, device installation,
first launch, playback, update, or data retention. Verify those independently
with the proper Play-signed build on a disposable or approved physical
target. Do not uninstall a user's existing build to make a test pass.
