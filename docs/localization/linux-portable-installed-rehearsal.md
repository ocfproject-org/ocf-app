# Linux locale installer rehearsal

[Run 50753809623](https://github.com/ocfproject-org/ocf-app/actions/runs/50753809623)
proved Linux widget routes and that an **uninstalled debug bundle** ran on an
isolated Xvfb display. The checkout used test head 97a5ec5. The staging script
archived the App source pinned by its registry, ed8075928a30f72289451d0f4186a82ea1b9e443,
and overlaid reviewed staging tools, fixtures and recorder source. That is
not installed-package evidence or permission to publish.

This draft adds a separate Linux x64 Actions rehearsal. It does not itself
activate any language or build a distributable package. Run it against an
exact reviewed App runtime containing the title fix from App #273, a staged
Linux launcher using [portable admission](portable-locale-admission.md), and
a frozen Linux plan. The ca7f82b Android APK, 97a5ec5 test-only head, and older
debug bundle are not substitutes. Do not claim installed before a manual run.

The same-repository staging run must expose an Actions input named
linux-portable-locale-input, containing exactly staged-source.tar.gz and
locale-plan.json. Archive names must be root-relative and canonical (no
leading ./, absolute paths, .git, symlinks or owner data); keep the archive
under 96 MiB expanded and omit all downloaded official recordings and
preset packs. Do not supply a receipt from another build. Supply the full
App runtime commit and independently confirmed digests for archive and
plan. The script checks unchanged English inputs, preserved English history,
the ordinary manifest and lock before generating its private receipt.

On a designated disposable GitHub Ubuntu 24.04 x64 runner, the manual lane
builds the normal ocf-preview release-mode Debian format, verifies package
metadata and configured English/translated assets, refuses a pre-existing
installation, then installs only its own package. It compares installed
binary, launcher and data against the extracted package and uses isolated
Home/XDG, synthetic null audio and Xvfb/AT-SPI. The small real-entry smoke
checks actual Home and Settings in English, Spanish and Brazilian Portuguese.
It does not claim all #248 user journeys, audible output, other OS, tests
on the user's Pop!_OS, or physical devices. No test publishes, signs, tags or
uploads a binary. Cleanup purges the runner's test package and removes scratch.

The PR automatically runs **source policy only**. A registered workflow and
the exact staged input are required before the manual installer lane. Passing
a source policy check is not an installed result.

### Freeze the Linux packet without building or installing

Use `packaging/freeze-linux-portable-locale.py` only on an independently
reviewed, non-Android staged archive for the exact intended runtime. For the
first post-title rehearsal this is App #273
`328cb95d48cec20ff4501b7e4db325f546269698`, not the older locale registry App
pin, Android archive, or its tests-only successor. The source registry still
identifies the canonical locale content and is retained even when its source
App revision differs from the exact staged App. The reviewed stage must
already include the separately bound portable runtime App revision. Do not
just insert that marker into older inputs. The old private stager deliberately pins older App source
bytes; those pins are not loosened by this tool.

```sh
python3 packaging/freeze-linux-portable-locale.py \
  --repository /path/to/local/git/object-database-or-checkout \
  --runtime-sha "$reviewed_app_commit" \
  --input /path/to/reviewed-input.tar.gz --input-sha256 "$reviewed_input_digest" \
  --inventory-sha256 "$exact_route_inventory_digest" \
  --audio-sha "$reviewed_audio_commit" --website-sha "$reviewed_website_commit" \
  --version "$candidate_version" --output /path/to/empty-output
```

The output contains only the local staged archive and plan. The adapter compares
the exact Git archive’s English catalogs, language strings, dependency lock,
Timeline sources, and locale registry, checks the pinned content/assets, and
replaces the test launcher with Linux x64 direct receipt admission. It does
not consume an Android receipt or enable an ordinary release. On any receipt
or catalog failure, the staged app retains only ordinary language choices;
it does not rewrite the saved preference. The hosted preparation step
generates the receipt and independently rechecks the packet.

Making the archive still requires a reconciled non-Android source stage and
independently reviewed input/output digests. The synthetic tests exercise the
hosted preparation entry, not an installed package or locale acceptance.

### Fixed post-title PR rehearsal

The one same-repository `qa/linux-portable-post-title-rehearsal` PR against
`build/linux-portable-locale-launcher` may use a GitHub-hosted Ubuntu runner
instead of waiting for manual workflow registration. Its only inputs are the
hard-coded public OCF source commits in
`packaging/replay-linux-portable-post-title.sh`. It reprojects canonical
locale content at the older pinned baseline, cleanly reapplies only the four
audited source changes and generated assets to the exact newer App, and
verifies the result through the same prepare/build/install checks. Conflicts
and missing or changed inputs stop the rehearsal.

Digests in that run establish what the same run used; they do not turn the
fixture into an independently approved release candidate. No artifact is
uploaded, no release is published, and the disposable package is purged. The
inventory digest covers the exact ordinary source before staging. Only the
installed Home and Settings smoke can count as observed installed behavior.
