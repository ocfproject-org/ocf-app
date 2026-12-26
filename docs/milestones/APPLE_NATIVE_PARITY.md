# Apple native parity rehearsal (not a release authorization)

This stacked draft keeps the explicit Apple production signing hold. It
addresses concrete native feature gaps on the same aggregate source as the
four-language release prep; Android/Linux/Windows are independent.

## Managed local audio

The Library's existing Add audio → role choice invokes the platform's system
picker. On macOS this reuses the exact product NSOpenPanel implementation from
[#443](https://github.com/ocfproject-org/ocf-app/pull/443), with only
user-selected read-only access and a temporary security scope held through the
managed import. Earlier exact hosted proof confirmed Cancel/Open, audio SHA,
role and cold retained selection after source removal; playback was not
established by that keyboard harness. The iOS Files picker selects one WAV,
FLAC or MP3, coordinates its read, copies a regular non-symbolic file (maximum
4 GiB) to a random app-private intake file, and closes the provider scope before
the Dart managed importer verifies/commits it. No files or bookmarks outside
the app are retained. Unconsumed private copies are removed on error or next
startup. Never delete the selected source.

A separate stacked Quick Play workstream uses the same system-selected audio
source: iOS renames its owned intake into the transient lease; macOS copies
under the temporary scope before releasing it. Both retain the private lease
only while selected/playing, preserve the original and Library, and clean
late selections, abandoned files and failures. Actual native Quick Play
acceptance remains pending. The portable custom-function and Focus-journey JSON transfer workstream
uses a narrow native byte contract (128 KiB and 256 KiB respectively), not
arbitrary file paths. iOS opens a selected JSON through a scoped coordinated
read; exports a copy of the generated JSON from a temporary private file.
macOS opens and saves exactly the file selected in the system dialogs, with
atomic replacement and temporary scope. Its app sandbox needs **user-selected
read-write** solely for the explicit Save panel; this subsumes the earlier
read-only grant but does not grant broad directories or bookmarks. Import
still only returns a recipe to the existing review UI, no implicit save or
execution. Native picker/Open/Save tests are pending. The session/clip transfer workstream uses bounded private staging for JSON
(128 KiB), ZIP (2 GiB) and cover image (8 MiB) imports; actual Session parser,
review, artwork normalization and explicit acceptance are unchanged. The app
owns only a temporary private copy; canceled reviews and cold startup clean
only generated intake and export work directories. For generated session
JSON/ZIP, FLAC and WAV clip exports (max 32 GiB, covers 24-hour stereo
timeline), Apple accepts a verified private pack stage path only. iOS Files
exports the existing private file as a system-managed copy; completion is not
a destination digest guarantee without actual native end-to-end evidence.
macOS coordinates the selected Save location, copies through the Foundation
same-volume item replacement directory and verifies byte count and SHA-256
before and after publish. Audio exports do not overwrite an existing Mac
destination; JSON/ZIP may atomically replace only a destination explicitly
confirmed in the system dialog. No persistent provider paths or bookmarks.
Actual Apple Open/Save and exported bytes still require native acceptance.
Website backup JSON (2 MiB + 16 KiB + 128 KiB) and diagnostic screenshot
PNG/JPEG (8 MiB) are separate in-memory picker reviews. Selected bytes are
coordinated, bounded, and never written to an app-side temporary file. Existing
website merge/review and diagnostic preview/explicit share remain unchanged;
diagnostics still opt-in, and no screenshot is acquired or shared automatically.
Actual native picker review is pending. The full native backup workstream keeps the existing 32 GiB payload + 2 MiB
index + fixed header limit. Native Apple document Open returns an opaque
forward-only provider stream, with one EOF reopen for dependent selective
review, 64KiB maximum read, scope release before close acknowledgment, no
whole-archive private intake copy or lasting grant. Foundation file coordination
keeps the read accessor alive during the consumer operation; the existing
Dart archive parser verifies every byte, paths, schema and selective reread.
Real available capacity of the app volume gates full/selected staging,
snapshot+archive generation and fresh restore confirmation; low space keeps
review intact when possible. Native source now justifies DiskSpace E174.1 in
the app manifests; no capacity information is transmitted. Export only accepts
the exact app-created verified backup workspace and source SHA/size. Mac
explicit Save cannot replace an existing file and verifies destination SHA/size
before reporting success. iOS must first prepare privately, then asks Files to
export a copy of a same-directory hard link under the suggested basename (no
second 32GiB copy). The system's duplicate-name dialogue remains provider-owned;
the app does not truncate or delete any selected destination. Callback alone
is not success: if the selected provider does not allow read-back or bytes
do not verify, the app reports an unverified backup and leaves any external
file untouched. Cancellation removes only private work and is not a verified
save. Native sparse-stream, destination, capacity, corruption and cancellation
tests remain required on the actual final code, and physical provider Open/Save
is still pending. The official offline-recording copy path independently
checks only locally pinned originals of the requested encoding (no network,
no format substitution). Native Apple validates exact managed source path,
byte count and digest. iOS uses a temporary private hard-link stage with
readable unique filenames and the explicit Files export-as-copy dialog;
only external provider files that pass actual read-back digest are reported
as verified, and incomplete/unverified receipts remain partial. macOS uses a
single temporary user-selected folder scope, sequential collision-resistant
names, no overwrite, private same-volume staged copies and exact destination
digest. No persistent directory/bookmark grant is added. Settings explain the
Apple per-operation Files/Save selection in four languages and do not expose
a nonfunctional persistent export folder action; private app data stays in
the OS-managed sandbox. Other platforms retain their existing default-folder
behavior. Actual Apple native batch and provider Save acceptance remains
required. A persistent selected-folder bookmark or moving Apple sandbox
data would require a distinct reviewed capability, not silently stored paths.

## Microphone and permissions

Recording consent is requested only after the user chooses the existing Record
action. A denied/restricted permission returns the existing localized denial
message and does not stop playback or create a draft. Native usage strings are
included in English, Spanish, Brazilian Portuguese and French. macOS adds
only sandbox microphone and hardened-runtime audio input grants, retaining the
least-privilege file/network rules; no screen, system audio, camera, broad
filesystem or unrelated resource grant. Active Apple recording is finalized
rather than silently resumed if the app loses foreground. Existing local
recording verification (nonempty signal, explicit save) remains in force.
Actual positive capture and interruption acceptance require validated
physical device and Mac hardware. Pre-sign native hosted tests, first signed
verify-only candidate, explicit internal TestFlight upload and real development
device installation/acceptance are distinct gates; the first internal candidate
must exist before physical TestFlight testing, and no public availability is
authorized before actual acceptance. No test may capture user audio without
their explicit action; no such capture was performed here.

## Privacy manifest source audit

Apple's [approved reason categories and IDs](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)
and [required reason API policy](https://developer.apple.com/documentation/BundleResources/describing-use-of-required-reason-api)
were checked. The application-owned privacy manifest has these reasons only:

- File timestamp **C617.1**: app-private metadata, consistency and cache
  retention, e.g. lib/native_backup_snapshot.dart reads File.stat() and
  compares snapshot metadata; lib/official.dart removes expired private
  cache entries by modification time. The engine's file inspection also uses
  metadata for app-private data.
- File timestamp **3B52.1**: explicitly selected file metadata. Native iOS
  stageSelectedAudio checks selected-file size/type before copying, and
  macOS scoped managed import checks the selected document in the app code.
- System boot time **35F9.1**: elapsed event timing in local playback/timers.
  Vendored native/third_party/miniaudio.h uses mach_absolute_time for its
  Apple timers (local playback), not tracking.

No camera, active-keyboard, defaults, disk-space or other reason is added
without source evidence. Dart uses own JSON configuration rather than a
shared-preferences plugin. Locked Apple plugin url_launcher 6.3.3 uses
url_launcher_ios 6.4.2 and url_launcher_macos 3.2.6; both package their
own privacy manifests. Flutter's pinned 3.50.1 engine also has its own iOS and
macOS manifests. The credential-free package rehearsal checks app manifest
resources and inventories embedded manifests. Actual Xcode archive privacy
report / required-reason symbol inventory, data-disclosure review (including
network services and optional export), and SDK signature validation remain
release requirements. The application-owned manifest is not a substitute
for a complete Apple privacy disclosure or SDK report.

References: [native document picker](https://developer.apple.com/documentation/UIKit/UIDocumentPickerViewController),
[macOS selected-file scope](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox),
[explicit media authorization](https://developer.apple.com/documentation/avfoundation/requesting-authorization-to-capture-and-save-media),
[App Sandbox microphone](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.microphone)
and [hardened runtime audio input](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.security.device.audio-input).

## Acceptance gates

The isolated read-only hosted workflow uses exact branch SHA, Flutter 3.50.1
and Xcode 26.5 / 17F42, explicit synthetic alpha9008, official pinned public
text, no actual publishing or release reservation. It builds an unsigned iOS
production device bundle, preview Simulator, and both separate ad hoc macOS
Release identities. It verifies bundle/receipt and permission/privacy resources,
starts exact macOS/Simulator packages and checks their private data roots,
without account credentials or uploading any binary. This is not an Apple
signed-device acceptance. Native iOS Files Open/Cancel/import/cold/clock
and permission-denial UI are still separately required; a normal packaged
startup alone does not prove them. Keep the hard production hold.
