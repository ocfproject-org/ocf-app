# Stock AOSP installer acceptance

The hosted-only probe checks the native updater handoff, not the Flutter UI,
network transport or production certificate. It uses the official SDK stock
AOSP API 36 default x86_64 revision 2 on ephemeral GitHub Ubuntu. It refuses
Google Play packages and requires AOSP to display its interactive installer.
The Google Play Store image and its Play Protect scan behavior are separate.

The runner prepares two never-published x64 fixtures, an ephemeral synthetic
signer and no-op ELF libraries. Only the first APK is installed via ADB. It
embeds the exact second APK and checksum and substitutes only the signer
fingerprint in its copy of the production native verifier. The test uses the
visible Android Settings source approval and system installer controls, and
verifies Cancel, accepted version, UID and an app-readable marker. No network
candidate, app-op grant, security bypass, real key, upload or release.
