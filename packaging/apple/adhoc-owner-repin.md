# Prepare a reviewed owner-private candidate pin update

The owner-private workflow is intentionally **not** a generic signing service.
Its exact product source, build, original candidate run and each required check
ID are checked in both jobs, including before credentials. Use this offline
helper to prepare replacement pins for a newer **already published ordinary**
candidate, not to run (or approve) the private workflow. The existing Alpha.340
lane stays unchanged until a separately reviewed pin update merges.

Collect independently verified public evidence into a private local JSON file:
- `build`: numeric published ordinary Alpha build, strictly newer than the
  current private workflow and the installed build;
- `source`: exact 40-character commit SHA for that build;
- `installed_build_floor`: actual installed owner device build number, checked
  by the separately authorized installer. Do not include device IDs or other
  private data. The helper rejects build numbers at or below this floor;
- `tag`, `release`: exact public tag-ref and published release records;
- `required_status_checks`: exact flattened protected-main check declarations,
  with context and integration ID;
- `checks`: exact three public successful candidate check-run records;
- `run`: exact public successful attempt-1 ordinary release-candidate run.

In an isolated, clean checkout of independently reviewed protected main, after
the exact intended product is published and is on that first-parent history:

```sh
python3 packaging/apple/adhoc-owner-repin.py \
  --repo . --reviewed-template EXACT_CURRENT_MAIN_SHA \
  --evidence /absolute/private/reviewed-public-evidence.json \
  > /absolute/private/owner-private-candidate.patch
git apply --check /absolute/private/owner-private-candidate.patch
```

Review the resulting precise patch, including new exact check IDs, run ID,
workflow and transfer binding, test expectations, and no unrelated change.
Only then apply in a dedicated branch, run the dedicated fixture suite with
cryptography installed, and review/merge normally. The helper cannot mutate
GitHub or the checkout; it only emits a patch. It rejects unexpected template
patterns and legacy verifier drift, requiring independent review instead of
relaxing existing gates. It never guesses the next build or reads secrets.

The new candidate's reviewed control commit must subsequently satisfy the
existing fixture and protected-main gates. The public stage must replay the
exact published ordinary tag and frozen release notes, and both jobs must
independently recheck required status checks and original candidate run.
Do not enable the one-shot flag until the exact new workflow, product, device
profile and one-time recipient key configuration are approved. Leave existing
Apple distribution lanes unchanged, and do not reuse the old private recipient
key. No app upload, new certificates, device registration, signing or device
installation is done by this helper. The existing signer, device profile/cert
pins, ciphertext transfer, temporary secret cleanup and independent installer
steps remain mandatory. Immediately before installing, independently recheck
the actual device/build, exact decrypted IPA SHA/profile/device/certificate
and same app identity — stop on downgrade, never remove an installed app. Once
complete, disable the one-shot flag and remove temporary key/secret material.
