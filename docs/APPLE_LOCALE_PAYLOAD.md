# Apple locale payloads

The same complete, pinned ES/PT-BR provisional text package can be built for the existing ordinary macOS preview or iOS app. These channels use the real `org.ocfproject.ocfPreview` bundle identifier. The native Swift binary carries a compile-time marker containing the exact reviewed receipt digest and app revision/version/build. At runtime the native channel also checks the actual bundle ID, Apple marketing version 0.1.0, bundle version matching the Alpha number, and application package type. Dart verifies the canonical receipt and all localized/English data as on Android and desktop. Missing, tampered or wrong-target markers keep the existing English interface. This is not Apple publisher-signature verification. A personal-signing process that changes the bundle ID is not admitted by this binding; it requires a separately reviewed identity, not a bypass.

This is opt-in implementation source, not an available public multilingual Apple build. Native compilation, marked/rejected installed entry-point checks and device acceptance remain pending. Keep the normal unmarked Apple package unchanged until those checks pass.

Build only in a disposable source archive:

1. Generate the same pinned paired text inputs as on other targets.
2. Stage with `regular-locale-payload.py --channel apple-macos-preview|apple-ios-preview --app-revision <source> --version-name 0.1.0-alpha.N --version-code N stage ...`.
3. Run `python3 packaging/prepare-apple-regular-locale.py <archive root> <staged payload>`. It verifies all source bytes and adds only the selected target's native marker to the disposable Swift source.
4. Use the normal Apple version mapping (`--build-name=0.1.0 --build-number=N`) and `--dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define=OCF_APP_VERSION=0.1.0-alpha.N --dart-define=OCF_APP_BUILD=N`. The existing unsigned macOS debug/Simulator lanes also require the explicit `--dart-define=OCF_APPLE_LOCALE_PREVIEW=true`. An unmarked debug or release stays English.
5. Validate actual bundle identity and `verify-apple-tree` on its Flutter asset root, then exercise the shipped native entry point with an admitted and a rejected receipt. Regular iOS device build requires its existing signing workflow for installation; Simulator and local macOS debug evidence are not device or distribution proof.

No localized audio is implied. Existing updater, signing, Apple bundle identifier, and canonical English data remain unchanged. Automatic release workflow enablement is separate.
