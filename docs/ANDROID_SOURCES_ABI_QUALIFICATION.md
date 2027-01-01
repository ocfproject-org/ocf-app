# Android Sources ABI qualification (preparation, not distribution)

The Android Sources SDK is built from MEGA SDK v10.24.0 at
`c9b4bb1648595a27a566f0854694332bca58dd78` and vcpkg at
`9e593bb18ea69cc5095e012465dcd675a822ed0d`, NDK 27.1.12297006, native API 28.
The generated Java wrappers must be byte-identical across all selected ABIs.
The independent SDK receipt binds ABI, JNI symbol set, actual ELF/NDK identity,
artifact bytes and required load alignment. The bundled native SDK bytes and
upstream notices must match the verified stage.

Android's [16 KB page-size guidance](https://developer.android.com/guide/practices/page-sizes)
applies the 16 KB ELF requirement to 64-bit Android devices and checks the
arm64-v8a and x86_64 shared libraries. Both ABI builds retain at least 16 KiB
LOAD alignment and every APK retains the existing ZIP alignment verification.
The 32-bit armeabi-v7a MEGA SDK's 4 KiB alignment is accepted **only** for
`libmega.so` after the independently checked SDK receipt and actual package
bytes match. No exemption applies to arbitrary native libraries or either
64-bit ABI. The previously established ARMv7 NDK libc++ exception is unchanged.

Local credential-free Sources qualification packages use a synthetic version,
explicit local-only marker and no protected production release policy mark.
The protected verifier and signed delivery verifier reject these packages.
They can prove ordinary package compilation, exact ABI inventories, notices,
manifest and privacy checks, but are not signing inputs or release candidates.

Actual Android TV testing uses an isolated x86_64 API 36 television emulator,
a synthetic folder provider, deterministic local non-musical WAV and native
playback/FLAC extraction. It does not exercise a real user's MEGA credentials
or remote audio. Native SDK no-account initialization is independently tested.
A successful ARMv7 ELF build is not a device-runtime proof; available test
images are 64-bit only. Additional ABI/Play publication remains separately
subject to normal protected release admission and qualification.
