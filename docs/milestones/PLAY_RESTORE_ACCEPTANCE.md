# Large Preview-to-Play restore acceptance

This is a synthetic-only release candidate check for the earlier restore of about 104 files and 43 reusable takes. The source fixture contains 50 distinct WAV files and 50 metadata sidecars, plus the accepted-take index, one saved/pinned Morning session and portable records (approximately 104 payload files). The local destination fixture contains its own narration, accepted take and custom affirmation. No real user archive, voice, settings or device storage is required.

## Generate the test fixtures

Use an isolated checkout of the exact intended App revision and the same pinned Flutter/Dart and native dependencies as app UI CI. No signing material is needed for generation. Build the normal native library into a separately owned scratch folder, then run the real synthetic regression:

```sh
native=$(mktemp -d /tmp/ocf-play-restore-engine.XXXXXXXX)
fixture=$(mktemp -d /tmp/ocf-play-restore.XXXXXXXX)
trap 'rm -rf -- "$native"' EXIT
flutter pub get --enforce-lockfile
cmake -S native -B "$native" -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build "$native" --target ocf_engine --parallel 2
OCF_TEST_NATIVE_LAYOUT=1 LD_LIBRARY_PATH="$native" \
  OCF_PLAY_RESTORE_FIXTURE_DIR="$fixture" \
  flutter test --no-pub test/native_backup_play_restore_test.dart
printf 'Verified synthetic fixture: %s\n' "$fixture"
```

The test normally uses small PCM. With the explicit empty fixture directory, it emits `synthetic-preview.ocfbackup`, `synthetic-existing.ocfbackup` and a manifest of exact digests, selected IDs and expected files. WAV size defaults to 4 MiB per source voice/bed (roughly 200 MiB archive); use `OCF_PLAY_RESTORE_MIB_PER_WAV=1` or `8` for a smaller/larger repeat, in a **new** empty scratch folder. The test covers bounded forward reads (maximum 64 KiB), absence of live writes before approval, owner work continuing when the observing page detaches, durable ready receipt before one optional notification callback, orderly owner close/reopen, actual additive confirmation and restored take/pin/routine editing. This is a Linux widget/store integration test using the real decoder, **not** evidence of Android background survival or actual notification delivery.

## Installed Android acceptance (separate gate)

Use only a newly prepared disposable Android emulator and the **actual** verified Play-format candidate intended for shipment (package `org.ocfproject.ocf`, exact version name/code and upload/split/receipt checks). Verify the installed identity and native locale admission from the candidate's own manifests/receipt. Do not use the Preview package, an unmarked English-only build, a stale private signing input, or a user's phone. Do not clear or uninstall existing apps. The staging helper refuses non-emulators and mismatched Play version codes; it only writes a new synthetic Downloads folder and checks its bytes.

```sh
# Exact version code comes from the actual build receipt, not an example.
OCF_PLAY_RESTORE_DISPOSABLE_EMULATOR=1 bash tool/check-play-restore-device.sh \
  emulator-5554 "$PLAY_VERSION_CODE" "$fixture" stage
# Repeat this read-only sample before and during the background phase, and after.
OCF_PLAY_RESTORE_DISPOSABLE_EMULATOR=1 bash tool/check-play-restore-device.sh \
  emulator-5554 "$PLAY_VERSION_CODE" "$fixture" sample
```

1. Begin on an English OS. Dismiss ordinary first-run welcome, enable the in-app Spanish override (not the OS language), and verify the selected locale; use the exact candidate with Spanish and Brazilian Portuguese regional notification resources and the regular locale receipt. Import the existing-destination archive first. Check its local voice/affirmation remain editable and dark appearance remains selected.
2. Open Backup and opt in to the **ready for review** notification. Grant the normal Android notification prompt if offered. Choose the large `synthetic-preview.ocfbackup` from its isolated Downloads folder via the real system document picker. Observe preparation progress. Press Home while preparation is active, not before picking the document. Record activity/PID and repeated PSS/RSS samples with the helper; leave ordinary Android background management enabled. No automatic consent or data mutation should occur during review preparation.
3. The ready notification should be silent (no alert audio), in Spanish despite the English OS. Wait in background and tap the actual notification, not an adb-injected Intent. The existing app must open the pending verified Backup review, without onboarding, and display one session / 43 new reusable takes. Confirm explicitly. The 100 incoming media/sidecar files plus portable records should be additive, with existing local voice/affirmation, dark appearance and saved state preserved.
4. My Morning: verify the imported custom cue and selected synthetic affirmation, edit its routine (add a new distinct custom cue or edit the imported one), reopen and verify exact saved wording. Open its pinned saved session, verify the title and play source; then create another pinned track using `Synthetic accepted take 00` directly from the restored recording picker, without microphone capture. Check old pin remains and new pin opens. No re-recording is allowed.
5. Go offline in the emulator; change the explicit app selection to Brazilian Portuguese and repeat the actual Morning edit/voice-pick and Backup review UI, preserving user wording, existing file identities, exact take keys and both pins. Verify English app override if desired. Re-enable connectivity only when needed. Repeat the background notification with PT-BR if localization is part of the candidate release gate; re-import must add no duplicate content.
6. Compare PSS/RSS with before/after samples. A 200 MiB archive must not produce unbounded process growth or out-of-memory/restart; compare against 50 MiB and 400 MiB variants on the same emulator if measurements are inconclusive. A single sample or archive size alone is not a memory proof. Record timestamps, version code, locale, actual notification tap/deep-link, restored counts, preserved pins, and peak/delta measured in the disposable emulator. A missed notification or process restart is a failure for the ordinary-background case, not a reason to mark it green.
7. Separate intentional process-reclamation case: interrupt **preparation** in this disposable emulator before it reaches verified ready, then reopen. Current app must report preparation interrupted and require reopening the source; there is no claimed process-death-resume capability for an unverified intake. A previously ready review should reopen from its durable receipt without reapplying data or showing onboarding. Test both cases distinctly.


## Optional low-space publication and same-review retry (separate installed-device gate)

Run on a disposable **new emulator only**, with its userdata image on a separately owned scratch volume that has at least 2 GiB free. Never use a physical device, personal emulator, personal filesystem, or an emulator shared with another worker. Use a 400 MiB synthetic fixture (`OCF_PLAY_RESTORE_MIB_PER_WAV=8`), the exact candidate containing the Android publication headroom check, and stage both archives normally. Complete preparation and wait for the verified review first. Before allocating anything, establish baseline exported data (manifest hashes/counts, local take and pin, settings), and confirm review hasn't changed it.

The following bounded shell leg is intentionally manual between the UI actions. It allocates at most 512 MiB of owned scratch, leaves roughly 300 MiB of reported app-data-volume space, and refuses unexpected capacities, volume mismatch, existing scratch or a physical device. If the disposable userdata image is too large or too small, stop and provision a fresh suitably sized **scratch** image; do not increase the write cap. Verify the host scratch free space independently, including the actual userdata backing path, before running this leg.

```sh
# Bash; retain the values and scratch path for the subsequent retry.
serial=emulator-5554
ad=(adb -s "$serial")
[[ $serial =~ ^emulator-[0-9]+$ ]] || exit 1
[[ $("${ad[@]}" shell getprop ro.kernel.qemu | tr -d '\r') == 1 ]] || exit 1
# Check actual installed package/version with the sample helper first.
# Verify the same filesystem for app data and shell-owned scratch.
data=$("${ad[@]}" shell df -k /data/user/0 | tr -d '\r' | tail -1)
tmp=$("${ad[@]}" shell df -k /data/local/tmp | tr -d '\r' | tail -1)
[[ $(awk '{print $1}' <<< "$data") == $(awk '{print $1}' <<< "$tmp") ]] || exit 1
free=$(awk '{print $4}' <<< "$data")
[[ $free =~ ^[0-9]+$ ]] || exit 1
# Before: enough for publication on 400 MiB fixture + headroom.
# After: leave 300 MiB without excessive allocation.
(( free >= 450*1024 && free <= 812*1024 )) || exit 1
count=$(( (free - 300*1024) / 1024 ))
(( count > 0 && count <= 512 )) || exit 1
name=ocf-restore-space-$(date +%s)-$
scratch=/data/local/tmp/$name
"${ad[@]}" shell "test ! -e '$scratch' && mkdir '$scratch'" || exit 1
# An exact scratch cleanup on any allocation/verification failure; never rm -rf.
cleanup() { "${ad[@]}" shell "rm -f '$scratch/owned.bin'; rmdir '$scratch'"; }
if ! "${ad[@]}" shell "dd if=/dev/zero of='$scratch/owned.bin' bs=1048576 count=$count && sync"; then
  cleanup; exit 1
fi
after=$("${ad[@]}" shell df -k /data/user/0 | tr -d '\r' | tail -1 | awk '{print $4}')
if ! [[ $after =~ ^[0-9]+$ ]] || ! (( after >= 256*1024 && after <= 320*1024 )); then
  cleanup; exit 1
fi
printf 'Owned scratch: %s, before=%s KiB after=%s KiB\n' "$scratch" "$free" "$after"
```

While this scratch is present, explicitly tap Restore reviewed data. Expect the localized free-space message with the required additional MiB and the same review still shown; cancellation, storage errors or unexpected process restart are not passes. Verify the pre-existing dataset is unchanged (no added audio, takes, pins or altered settings). If needed use a selective export of the local-only data before/after and compare its semantic payload/hash manifest, not archive timestamp. If safe inspection cannot be completed while free space is constrained, release scratch and inspect before retrying. Do not discard the review, reopen the source or retry until the owned scratch has been released.

In the same Bash session, execute `cleanup`, sample `df -k /data/user/0`, and confirm the original space was recovered (allow other OS activity). Immediately retry Restore reviewed data on the same retained review, without picker/reopen; verify additive results and all hashes/counts in steps 3–5. Record before/after/recovered free KiB, failure text, review identity and data checks, successful retry, and exact installed build. If blocked at any precondition or the app-private free-space probe cannot be corroborated, mark this gate unverified. This leg does not prove physical device behavior, OS background survival or peak memory independently.

Keep fixture outputs/exact receipt and sanitized test evidence until recorded; remove only the exact generated fixture folder and its matching named Downloads folder when no test is active. No user profile, personal recordings, unrelated emulator data or signing artifacts should be touched. This runner stages synthetic input and samples memory; it does not automate the actual notification tap or assert UI/device acceptance. The latter requires the real installed candidate and documented observations.

Source boundary: the current app-owned preparation is independent of the Backup route, and Android's provider stream is capped at 64 KiB per request. Ready-review callback/notification routing follows verified staging. Android does not have a dedicated foreground backup service in this source; ordinary background behavior and device lifecycle are therefore genuine acceptance requirements. Process death before ready remains interruption/reopen, not a resumable verified download.
