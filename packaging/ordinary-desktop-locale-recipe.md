# Ordinary desktop locale activation recipe (inert)

This complements `ordinary-release-workflow.patch`; neither file activates a build. The inert patch now carries the two desktop staging calls and the independent artifact verifier's `--locale-source` / `--locale-build` checks. The source capability marker is `desktop_regular_locale: es-pt-BR-v1`; its presence alone does not change the live workflow. Keep the established first-parent plan, frozen notes, independent desktop publication, and the existing Android signing-input stages unchanged.

| Existing platform gate | Locale receipt channel | Native feature |
|---|---|---|
| Linux AMD64 DEB | `github-linux-deb` | Keep measured-v1 Linux renderer and exact ELF check |
| Windows x64 portable ZIP | `github-windows-preview` | Keep native version-resource and portable-layout checks |

For each native job, consume the allocator's exact App source SHA, version name and desktop build number, plus its frozen bundled changelog. Require a clean checkout at that SHA for the public-input projector. Run the existing command below with a fresh payload directory outside both checkouts; projector failure is a failure of that platform, never an English-only substitute on an ordinary push.

```sh
bash packaging/stage-regular-locale-payload.sh "$SOURCE" "$CHANNEL" "$VERSION" "$BUILD" "$PAYLOAD"
python packaging/register-regular-locale-payload.py "$ARCHIVE" "$PAYLOAD" \
  --channel "$CHANNEL" --app-revision "$SOURCE" \
  --version-name "$VERSION" --version-code "$BUILD"
```

`ARCHIVE` is the disposable build source from the exact allocation, not the checkout used by the Git-based plan or frozen-notes rendering. Copy the frozen bundled changelog into that archive. Register before the native Flutter build. Use `python packaging/with-ordinary-desktop-source.py --repo REPO --scratch SCRATCH --source SOURCE --channel CHANNEL --version VERSION --build BUILD --notes FROZEN --notes-sha SHA -- COMMAND`. Run `bash packaging/build-linux-preview.sh /outside/package.deb --staged-locale-source` from the isolated source via that command; retain the Linux renderer/prefix flags from the normal measured preparation. For Windows, use a direct PowerShell invocation with `-File packaging/build-windows-preview.ps1 -OutputDirectory ABSOLUTE_EXTERNAL_PATH -PlannedVersion VERSION+BUILD -StagedLocaleSource` (no PreviousSource; the original allocator's frozen notes have already been staged). Preserve any existing native smoke flags. Both builders deliberately reject the marker without explicit opt-in, verify the registered source before Flutter and verify the built Flutter asset tree before promotion; Windows also checks frozen history in the zipped payload and Linux must retain its independent DEB extraction verifier.

Pass `OCF_DESKTOP_LOCALE_PAYLOAD=1` and `OCF_DESKTOP_LOCALE_REVISION`, `OCF_DESKTOP_LOCALE_VERSION`, `OCF_DESKTOP_LOCALE_BUILD` with the exact same identity; pass the corresponding `OCF_REGULAR_LOCALE_PAYLOAD=true`, version and build Dart defines. The Linux job also sets measured renderer flags from the inert patch; do not couple Windows admission to Linux or Android's outcome. On verified old exact-source manual replays without these capabilities, keep the old package path and do not claim translation support.

Before promoting that platform, call the existing verifier with its actual archive/digest/version/platform/output, its existing frozen history argument, and the additional pair `--locale-source "$SOURCE" --locale-build "$BUILD"`. Verify the real retained artifact byte content: embedded exact frozen changelog, byte-matching locale receipt, expected localized and canonical English assets and Flutter AssetManifest entries. Retain the packaged receipt beside the candidate evidence, not as an alternative to inspecting the package. Before workflow activation, exercise the installed normal language selector after cold start with the intact payload (both languages) and a corrupt fixture (English only) on each native target. Do not call this recipe or hash-verification alone an installed result.

Windows Setup is not activated by this recipe. Its separate source draft has a strict same-run/public-ZIP promotion contract. Merge and validate that source separately before adding a production Setup job to this inert review:
1. Wait for independent `verify-desktop` to retain the exact Windows ZIP and its SHA-256. A Linux-only success is not a Windows input. Bind the downloaded artifact to its exact run/source/digest and refuse a missing or mismatched Windows member.
2. Feed that ZIP, SHA-256 and exact planned version/build to `build-windows-setup.ps1`; never regenerate an English-only ZIP. Retain existing native PE/version-resource, file-inventory, checksum and Inno Setup checks.
3. Use the dedicated standard-account smoke harness on the intended ephemeral `windows-setup` job, with a verified previous Setup baseline and the same candidate ZIP. Require the full install/upgrade/launch/uninstall proof and preserved synthetic settings before upload. The host guard must not be broadened. Separately exercise the intact/corrupt locale paths on the installed candidate; a generic launch alone is insufficient.
4. Retain the tested EXE and its single SHA-256 sidecar as the exact `ocf-windows-setup-x64-SOURCE-RUN-ATTEMPT` artifact. Promotion waits for `publish-desktop` to have published the same Windows ZIP under the exact frozen release ID/body digest: invoke the distinct append-only Setup publisher with source, version, frozen body SHA, release ID, Setup artifact ID/digest and Windows ZIP SHA. Never overwrite the portable receipt or mark an incomplete release as complete.
5. A failed or absent Setup lane must not hold back independently verified DEB or portable ZIP assets. Do not alter Google Play or signing workflows here.

## Test evidence and remaining native proof

The existing locale-packaging discovery command runs the shared Android/desktop fixture module:
```sh
python3 -m unittest discover -s packaging/tests -p 'test_android*.py'
```
The fixture checks isolated adapter staging and cleanup, the Linux flag fail-closed branch, duplicate Windows source bodies, PowerShell AST parsing (explicitly skipped if `pwsh` is unavailable) and read-only `git apply --check` for the inert proposal. These are source/input checks. They do not compile or launch a locale-marked native package. The existing Linux admission and renderer rehearsals still build their ordinary paths, not this proposed opt-in release. Actual Linux/Windows staged package builds with the frozen source and reviewed receipt, both native language choices and corrupt fallback are required before any activation or publication. Run on the existing approved native/rehearsal hosts when available; no additional workflow activation is implied by this document.
