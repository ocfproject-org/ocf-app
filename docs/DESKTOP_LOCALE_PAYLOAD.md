# Desktop locale payload admission

Current admitted ordinary Linux and Windows Preview builds contain the same exact Spanish, Brazilian Portuguese, French and Simplified Chinese provisional text projection as marked Android Preview and Play builds. Existing English resources, stable IDs, translated cue data and local user recordings are unchanged. The native channel identifies the compiled target and binds the exact staged receipt; the Dart loader verifies the receipt, all 33 localized assets, five English assets and the complete semantic model before exposing the admitted locales. Unmarked, malformed, cross-platform, partial and version-mismatched payloads remain on the existing English path. The marker is a build binding, not a publisher signature or a claim about the current OS installation method.

## Building a marked native target

Use a disposable source archive and the same pinned source projection used for Android. Stage with `packaging/regular-locale-payload.py --channel <channel> --app-revision <source> --version-name <version> --version-code <build> stage ...` and register it with `packaging/register-regular-locale-payload.py` using the same explicit `--channel`, `--app-revision`, `--version-name` and `--version-code`, never in the developer's checkout. Test-only receipt-derived registration requires the explicit `--test-use-receipt-identity` option and is not a release input. Use `github-linux-deb` for the DEB and `github-windows-preview` for the Windows ZIP/Setup payload (both contain the same PE runner). The release version is Alpha and build number matches the normal desktop release; Windows PE build fields must fit 16 bits. Set all four build-only environment variables for configuring the native runner:

- `OCF_DESKTOP_LOCALE_PAYLOAD=1`
- `OCF_DESKTOP_LOCALE_REVISION=<source>`
- `OCF_DESKTOP_LOCALE_VERSION=<version>`
- `OCF_DESKTOP_LOCALE_BUILD=<build>`

Build Release with `--dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true`, `--dart-define=OCF_APP_VERSION=<version>` and `--dart-define=OCF_APP_BUILD=<build>`. On Windows pass matching native `--build-name` and `--build-number` as usual. Do not set the flag for a plain English target. Existing desktop updater authorization remains independent. After packaging, extract in scratch and apply `verify-desktop-tree` to the actual Flutter assets with the same receipt arguments, verify native executable/version/layout and exercise Settings and English fallback in the packaged app. This is package admission, not publication permission. The current ordinary release workflow calls this capability for eligible targets; older unmarked builds remain English-only.

macOS/iOS use the separate [Apple native bundle binding](APPLE_LOCALE_PAYLOAD.md), not the Linux or Windows native evidence channels. No localized official audio is implied.

### Ordinary release tooling (activated source-local policy)

From a clean checkout of the exact planned App source, run the existing
projector for the applicable channel (`github-linux-deb` or
`github-windows-preview`) with the allocated version and build code:

```sh
bash packaging/stage-regular-locale-payload.sh \
  "$SOURCE" "$CHANNEL" "$VERSION" "$BUILD" "$NEW_PAYLOAD_DIR"
```

The projector uses the same pinned public inputs and verifies English assets
before staging. Register the payload into the isolated build source using
`packaging/register-regular-locale-payload.py` with the same identity, and use
the native desktop compile and Flutter flags described above. Do not modify a
primary checkout or change the release allocator.

When admission is required, pass `--locale-source "$SOURCE" --locale-build
"$BUILD"` to `packaging/verify-release-candidate.py` alongside its existing
artifact, checksum and history arguments. The verifier checks the actual
DEB/ZIP archive for exact locale receipt and member bytes, rejecting missing,
duplicate, additional locale, or corrupt data. This is not an installed
admission test: verify actual native build identity and the valid/corrupt
language startup paths separately before publication. Older packages that do
not declare locale admission continue to use the existing verifier contract.
