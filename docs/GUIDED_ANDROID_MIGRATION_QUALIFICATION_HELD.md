# Held staged Android migration proof — not release admission

This source-only proposal adds the exclusive draft #591 marker
`<!-- ocf-guided-native-proof: android-migration:EXACT_CURRENT_HEAD_SHA -->`.
Do not add it or activate this workflow until separately reviewed/authorized.
Other existing Android, TV, split, Apple and desktop markers remain exclusive;
the same concurrency group prevents native-job overlap. No manual dispatch, fork
or stale/repeated marker qualifies. The job verifies the live public draft marker
before build and again before native guest work. Exact reviewed product base c5
(c5ab9dd91b9a76af284619127d11f6d576ae97aa) must remain unchanged except these
explicit QA-only paths and the optional exact three-file reviewed TV diagnostic
patch identified below; any other newer base requires separate review.

Producer checkout is exact public Labs e087e8bd49fe42efd0a73740ace7cf31abdb8ba2
from `ocfproject-org/ocf-app-labs`, held code-only ref
`supervisor/held-labs-guided-preferences-export-only-e087`; sole public parent
ab8289b45f3e7091550af6e7e713939df49b0c0d / v0.1.0-labs.30. Genuine detailed
Stillwater, measured x64 native, private Labs .30/5030 lineage and correct unsigned
package gates remain; no release locale marker, fake notes, new release or tag.
The actual earlier Pop local rehearsal independently verified both unsigned
builds, exact stage→AGP merged→NDK strip→APK bytes, distinct package IDs/UIDs,
actual 14-file/3-take Labs native restore and exact 7-media/3-take full public
SAF synthetic archive readback, actual Labs export-only page and ordinary module
route. That receiver was d14, not new held c5 successor. No old evidence is
relabeled as a new install.

This hosted stage exercises **one** actual detailed Stillwater audio scene,
not all five scenes or 22 saved preference slots. Every actual install additionally checks the package manager reports one monolithic base APK, exact package/version/code and primary x86_64 ABI, no secondary ABI, and reads back at most the signed local input size plus one byte from that exact installed base. The signed input and installed bytes must SHA-match; retain only bounded hash/size/ABI/version/UID receipt, not APK data. Both distinct UIDs must match the final package readback.

It creates the deterministic
synthetic native archives, restores producer seed in actual UI, exports source
archive and validates raw managed SHA/extension/sidecar/role and accepted take
provenance. It selects in actual role-scoped Library controls three known
synthetic sources, sets distinct nondefault levels and master level, exports
actual producer preferences. It seeds receiver's independent native collisions,
exports strict destination-before inventory, requires actual disabled/unchecked
missing-media row before any source-media restore and exits review without
adding anything. It restores actual source export, audits exact union and
preserved destination media/take collision, re-reviews eligible checked audio
row, confirms actual apply then compares receiver export to actual source
preferences. It requires native detailed WebView nonblank pixels, real native
audio elapsed progression, pause, seek acknowledgement, resume/stop; cold
receiver export plus old Labs export equality and distinct package UID readback.
Unknown/ambiguous labels, unavailable UI, unexpected package or bounds fail
closed. No raw user files, private app paths or bogus prefilled preferences.

Remaining **separate mandatory coverage**: all 22 actual saved slots, other four
full scene audio routes, deliberate preexisting appearance preference collision,
separate native Box picture/sentinel round trip and repeated encoded/pixel
fidelity, full cold reopen and exact old source backup re-export after all data
stages, actual physical device and normal release gates. The staged success
marker cannot imply this complete migration or release readiness; synthetic pulses
are not speech/cue fidelity or acoustic output. Known Box re-encoding remains a
separate design fidelity blocker. No release/admission code is touched.

Hosted only with real KVM. Provision public pinned deps/build before native work;
loopback-only guest namespace verified, exact AVD, no USB/default ADB, no guest
network, no software fallback. Disposable synthetic signer key deleted before
launch; only bounded synthetic evidence directory uploaded, never APK/key or
private app data. Inputs/build/guest all in separate temporary subtree, always
removed after evidence. If host cannot support isolated KVM, stop and retain
failure; no blind local software retry. The prior real local software guest
required 13-minute boot and had Android system-server/ANR/black-frame delays;
this is why actual hosted KVM proof is now required.

## Narrow reviewed TV diagnostic reconciliation (no remote action)

Current base remains exact c5. Root separately identified TV diagnostic patch
SHA256 `36883d151ac33f6181983e55f9e32f15217a67ca364e457fea53093542db0fb8`.
Independent isolated reapply against exact c5 returned exactly three disjoint QA
files (no product, asset, workflow or release gate edits):

- `packaging/tests/test_tv_disposable_recon.py` → blob b1bd3c40200a7c8b5b99c0bec53bd37ac684d30d
- `packaging/tv_disposable_dpad_qa.py` → blob 9a2c96a0d80b06dfc8c8bbcf9851c4f3cb7c3fec
- `packaging/tv_disposable_recon.py` → blob 947beef98fd20542e48f2b00728b38c5997202e6

The guard admits either none or all three exact resulting **100644** blob IDs,
not just a filename allowlist. Any other content/mode or partial application
fails closed. Root can combine these separately reviewed patches without
changing the current c5 base or broadly allowing unrelated TV files.

For any further successor, first review that exact full SHA/tree and
`git diff --name-status c5 TV_SHA`, `git diff --check c5 TV_SHA`, and complete
patch. Confirm no product source, renderer, release policy, signing, workflow or
asset changes outside individually approved TV QA files. Prefer re-pinning
`base` and exact tree only to a separately reviewed successor with documented
exact c5→TV diff and retaining the nine migration-only allowlist entries; or keep
c5 and admit only explicitly reviewed exact resulting file blobs/modes and
atomic patch set. Reapply/test against the new exact reviewed tree, record new
patch hash and authorize only a new exact current-head marker after the TV run
finishes. Never add broad `packaging/**`, `tests/**` or infer approval from a
successor branch. No actual TV or hosted activation in this proposal.

## Held hosted network namespace correction (run 52577311717)

The exact staged Android migration run 52577311717/job162684907372 reached the
hosted KVM requirement and package provisioning, then `unshare --user
--map-root-user --net` failed creating `/proc/self/uid_map` with Operation not
permitted on Ubuntu 24.04. No native build or QA artifact was produced; this is
an environment preflight failure, not a product or migration result.

The proposed correction uses the *same* `guided-hosted-isolated-netns.sh` in
preflight and actual runtime. The existing disposable runner's sudo is used only
for trusted absolute `/usr/bin/unshare --net`, fixed literal namespace setup and
raising `lo`. No repo script, build, device command or caller stdin executes as
root. The root setup uses `env -i`; it verifies the namespace differs from the
original, only loopback exists, and no IPv4 or IPv6 default route. It then execs
trusted `setpriv` to the original nonzero runner real/effective UID and GID,
clears supplementary groups, empties inheritable/ambient/bounding capabilities,
and sets `NoNewPrivs` before executing any workload. The dropped static code
checks exact UID/GID, zero all five cap sets (inheritable, permitted, effective,
bounding, ambient), NoNewPrivs 1, exact different network namespace, only lo, no
IPv4/IPv6 default route and read/write KVM. It uses an explicit cleared guest
environment, not inherited root or credential variables. Only after these checks
can the unprivileged guest script receive stdin. The runtime Bash and Python
identity guard independently repeat namespace, capabilities and no-route checks.
No user namespace, host sysctl/AppArmor changes, root ADB/build, default ADB,
physical devices, software acceleration fallback, or relaxation of isolation.

Preflight is bounded to 30 seconds; a distinct owner-safe synthetic diagnostic
artifact records preflight status/error even if native work never starts.
Actual hosted sudo network namespace capability remains to be tested by a new
separately authorized exact marker; if unsupported the job stops, no fallback.
Offline tests intercept the outer sudo argv in a disposable test copy only,
parse both exact nested shell payloads without executing root or unshare, test
failure closure and dropped-identity/capability/NNP negatives. They do not claim
actual hosted KVM or migration proof. All existing staged scope and release
holds remain unchanged. The prior exact c5 product-diff allowlist admits only
this newly reviewed helper path in addition to the previously exact QA paths.
