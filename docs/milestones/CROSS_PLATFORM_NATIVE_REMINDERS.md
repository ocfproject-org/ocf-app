# Cross-platform native practice reminders

Status: **source draft; not a release or signing admission.** The Android
implementation remains unchanged. The Apple, Linux and Windows native extensions are isolated source drafts. Settings and practice reader entry points connect to real platform backends; native status gates usable settings. Windows is limited to notification-registered Setup. No public admission or release is granted by these tests.

## Capability and platform constraints

| Capability | Android (existing) | iOS/iPadOS/macOS (this source) | Linux (this stacked source) | Windows (this combined draft) |
|---|---|---|---|---|
| App-closed delivery | AlarmManager, receiver replenishes | UserNotifications framework owns repeats/one-shot queue after save | A user-session systemd calendar timer + separate notification helper, not a Flutter UI timer | Native scheduled Windows toast, not a Flutter UI timer |
| Permission | Android notification permission; exact alarm settings separate | Explicit alert/sound authorization only when saving enabled reminders; no APNs, background mode or entitlements | Explicit user timer opt-in and detectable notifications service; no administrator privileges, no linger enable | Installed application identity and actual OS notifications setting; no elevation or automatic registry registration from a portable app |
| Daily/hourly/bedtime | Native local recurrence; Android doze/settings apply | OS calendar repeats at selected wall-clock minute; bedtime starts after first interval, ends quiet, nightly cap; OS may delay/skip | Calendar timer, no wake capability; helper skips overdue slots and does not replay stale cues | Scheduled toast queue; finite horizon and refill on launch; power-off may drop delivery |
| Random daytime | Native deterministic day choices and replenishment | Existing deterministic dated planner; 60 total request budget, nearest random events after reserving repeat slots/dream; reopen regularly | 60 total calendar requests, refill dated random checks on open | Bounded dated requests; refill on launch |
| One-time dream | One instant; exact-alarm fallback | UTC date components, one instant; no exact-alarm entitlement or guarantee | Absolute UTC calendar instant | Absolute scheduled instant |
| Time-zone/DST | Native time-change receiver; recurring local wall clock | OS recurring calendar wall clock; refresh local finite queue on open/resume/date/offset/language changes; OS chooses actual repeated/skipped minute behavior | Local calendar timer semantics and refresh; no claim before test | Absolute dated toast delivery; refresh local plan on time-zone change/app reopen |
| Actions | Validated native routes (warm/cold), no automatic audio | Default tap opens whitelisted existing practice/Settings destination; foreground and cold response; no automatic audio | Actual D-Bus action capability checked; own installed warm route, strict cold argument if unavailable; manual open on servers without actions | Installer-owned AUMID and activation registration; verify warm/cold and uninstall behavior |
| Content and tones | Four-language native notification resources, device and bundled tones, selected checks, custom bedtime clip | Four-language public fixed copy, no personal text/paths; default or same two bundled short tones; selected checks opened in-app, custom bedtime audio rejected on explicit restore review | Four-language generic copy; sound-file hint, desktop may ignore; local preview utility optional; unsupported custom sound import fails closed | Fixed localized copy; real sound/activation capability not assumed |
| Reboot / cancel / privacy | Native restart recovery, local rules and explicit opt-out | OS-owned pending requests; app re-registers enabled rules on open. Cancel only OCF practice prefix; no destructive removal of foreign notifications | User units retained/removed only on explicit Save/disable; no linger, wake or guaranteed off-session alert. Disable before uninstall; orphan timers inert while package is absent | OS-owned finite scheduled requests; remove exact owned tags on disable/uninstall; no guarantee after computer off |

The Apple adapter sets no permission merely on launch. It schedules at most 60
native requests (a deliberately conservative application bound, not a claim
about every current OS limit). UNCalendarNotificationTrigger recurring
requests leave time zone unpinned; one-shot requests pin UTC components. Native
input uses known action and tone IDs and rejects duplicates, unknown fields,
out-of-range times and private content. Before replacing owned requests, it
validates the entire incoming plan; after adding it checks the actual pending
IDs, attempts rollback of prior owned requests on failure, and reports failure.
Displayed content is public copy; saved custom reality-check content remains
in the existing local reader. Tap is navigation only, not an instruction to
start audio. Native scheduled sound/Focus settings are authoritative.

Portable reminder backup stays explicit-review-only. Apple source includes
ordinary reminder backup capture and restores through the same schedule
admission. Imported custom bedtime clip cannot be applied on Apple; the
pending setup and existing reminders remain unchanged. No Apple background
permission, push/account, advertising, analytics, or new audio generation.

## Native Linux source extension

Linux uses actual user-scoped systemd calendar timer/service pairs, not a
long-running Flutter process. Users see an explicit opt-in explanation before
Save. An installed helper and reachable systemd user manager are required;
if the desktop service becomes unavailable, owned opt-out still works.
Fixed command arguments contain only whitelisted action, locale, tone, and
calendar identifiers. The helper verifies the planned local minute or UTC
instant before presenting a real freedesktop notification; an overdue cue is
skipped even if the manager wakes after suspend. When the desktop advertises
actions, the owned sender waits at most 95 seconds, closes its notification,
and routes a tap over an app-specific user D-Bus action or cold executable.
No administrator actions, linger, sleep detection, network, private text,
or automatic playback. A desktop that cannot act on a notification still
shows the generic reminder; open OCF manually. The selected bundled sound
is a desktop notification hint, not forced audio.

A private receipt names only OCF's owned user timer files. On explicit Save,
validate the old exact unit content and all collisions, replace atomically
at the file level, verify active/enabled native timer IDs, and restore prior
owned units on failure. Cancellation addresses only receipt-owned units.
Disable and save before uninstall; user unit files outside package ownership
cannot be safely deleted across every user's home by the privileged package
manager. Conditions prevent orphan units running while the package is absent.
Actual package-install, user-systemd schedule across logout/reboot, real
desktop display/tap and OS sound still need installed-device acceptance.

## Primary references

- [Apple local notification scheduling](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app): operating system delivery when app is closed, explicit removal.
- [Apple authorization](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications): explicit contextual request, re-check current settings.
- [Apple calendar trigger](https://developer.apple.com/documentation/usernotifications/uncalendarnotificationtrigger): repeating date components.
- [Apple notification delegate and default action](https://developer.apple.com/documentation/usernotifications/unusernotificationcenterdelegate): install before app finishes launching; receive actual user response.
- [Apple legacy local notification bound](https://developer.apple.com/documentation/UIKit/UILocalNotification): documents historical 64-request limitation; our own cap stays below it, without assuming undocumented current behavior.
- [Microsoft scheduled toasts](https://learn.microsoft.com/en-us/windows/apps/design/shell/tiles-and-notifications/scheduled-toast): OS-owned queue, five-minute delivery window, explicit cancellation.
- [Microsoft desktop notification identity](https://learn.microsoft.com/en-us/windows/win32/shell/enable-desktop-toast-with-appusermodelid): installer shortcut with valid AUMID.
- [Microsoft desktop activation](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/win32_tile_badge_notif/respond-to-toast-activations): COM activation if app may be closed; a protocol-only alternative needs its own validated handler.
- [Inno Setup shortcut parameters](https://jrsoftware.org/ishelp/topic_iconssection.htm): AUMID and toast activator CLSID are supported installer metadata.
- [freedesktop notifications](https://specifications.freedesktop.org/notification/latest/protocol.html): display protocol, capability-dependent actions, no scheduling API.
- [systemd timer semantics](https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html): user manager typically starts with login; local calendar timers, suspend and persistence require explicit policy.

## Verification and release gates

The isolated Apple draft has local shared analyzer and focused reminder,
calendar, settings, backup/restore regressions. Hosted credential-free workflow
exercises actual Swift calendar trigger construction and compiles real Apple
Simulator/macOS packages with byte-identical existing tone resources. That is
not an OS authorization/notification delivery or physical-device claim. Before
release, verify real Settings save/deny, pending receipts, delivery while app
closed, cold/warm tap, cancellation, bedtime cap/time-zone changes, data
isolation and a real signed Apple device as applicable. Existing Apple signing
and distribution hold is not modified. Linux local native helper/route and private D-Bus action proof, isolated simulated user-manager transaction tests, and real calendar parser checks are independent of actual installed systemd/desktop acceptance. Windows exact native standard-user scheduling/delivery, responsive 600-row queue, direct COM callback and installer cleanup passed as documented in [the native evidence](WINDOWS_NATIVE_REMINDER_CANDIDATE.md). The isolated combined draft still requires real physical user notification interaction and release admission. Native build/calendar/parser evidence is not equivalent to Apple permission, closed-app delivery, or installed Linux user-session acceptance.

## Installed Linux user-manager acceptance rehearsal

The forward aggregate reconciliation adds a hosted-only, disposable standard
user proof to the exact installed marked DEB lane. The test byte-compares the
installed helper against the candidate package, starts only the synthetic
account’s real systemd user manager with no linger, and owns only a synthetic
D-Bus notification/action server on that account’s bus. Actual Dart scheduling
commands, timer files and ownership receipts are checked, then the scheduling
process exits. The actual OS timer must invoke the actual installed helper,
receive locale/sound-hint and action acknowledgements on the synthetic server,
and close the owned notification. Selective cancellation, user-manager
restart retention and final cancellation require actual native readback; an
unrelated synthetic unit file must remain unchanged. All test-owned user state
is removed; no existing user account, display, notification daemon, app data,
network or audio is used. The first exact run proved the real schedule but
could not observe delivered notification/action; the manually started
synthetic manager lacked the ordinary desktop session bus environment. The
corrected fixture imports only its account-local D-Bus address and runtime
directory (not an app-side or system-wide setting). Exact source
`0627dcc69c2bab6f0fc68a68ab67d59a393e2b24`,
[marked installed-DEB job 160503577865](https://github.com/ocfproject-org/ocf-app/actions/runs/51913376792/job/160503577865),
passed actual schedule, timer firing after the scheduling process exited,
locale/sound-hint, synthetic action and close receipts, selective
cancellation, actual user-manager restart retention and final cancellation.
An ordinary configured desktop user session and notification service remain
required. This is not a human desktop notification click or physical
logout/suspend/reboot acceptance. Those, Apple signed-device authorization
and closed-app delivery, and Windows human click remain separate release gates.

## Android bedtime Library tone adapter (separate chooser draft)

The actual shared source chooser uses Library, Presets and Choose file on
Android. Library offers only standalone short ambience or complete-recording
assets, 0.05–8 seconds, up to 2 MiB, never Focus/signal-bed, narration,
affirmation, template-take, legacy prompt-bound accepted IDs, session-pack or arbitrary paths. Native staging
independently checks exact app-private canonical source/sidecar paths, role,
duration and origin, bounded input and SHA-256 identity, then runs the same
existing decoder (including compatible direct M4A/OGG in the newer aggregate), non-silent PCM limits, gentle -12 dBFS peak/no amplification
and edge fades as the direct file picker. The normalized content-addressed
draft is the sole saved tone reference; no Library source path or personal
metadata is scheduled or embedded in the reminder backup. An audition is
not consent or scheduling; cancellation/failure keeps the prior selection,
Save commits the rule, and removal cleans only unneeded owned cue drafts
after a successful Save. Library bytes and sidecars are never changed.
Apple/Linux offer bundled presets only; Windows uses system sound. The
existing cross-platform delivery gates and Android real-device chooser/
decoder playback acceptance remain distinct.

## Conventional Linux user-session safety correction

The first synthetic manager rehearsal proved why a usable timer receipt is not
by itself evidence that delivery can reach the desktop: an otherwise running
manual user manager lacked the ordinary session bus environment. The current
source now admits new Linux schedules only for the same effective non-root UID
and conventional local `/run/user/<uid>/bus` (explicit matching address or
GLib local default). Native status checks that exact helper connection. Each
owned service binds its own `Environment=XDG_RUNTIME_DIR=%t` and
`Environment=DBUS_SESSION_BUS_ADDRESS=unix:path=%t/bus`; systemd expands `%t`
for the user manager. It never imports or changes manager-wide variables,
enables lingering, sends a status notification, or attaches to foreign/remote
buses. The systemctl subprocess alone uses the conventional same-user bus, so
cancellation remains available from a mismatched/missing notification session
if the user manager is reachable. The Settings and backup review explain that
new schedules cannot be saved in unavailable sessions. Disabling all Linux
reminders and saving cancels all owned timers without asking for permission.

The exact former owned service format remains recognized for rollback, removal
and replacement, while arbitrary edited environment or command text is rejected.
Only newly written owned units use the bound bus. Existing opted-in settings
can refresh when explicitly eligible; fresh rules are off, and no user action
means no initial enrollment. The new hosted proof requires missing/nonstandard
app-session rejection, unchanged manager environment, actual systemd specifier
expansion, legacy migration and post-process delivery/cancellation. Actual
physical hardware and human notification interaction are still independent.

Primary systemd references: [unit specifiers](https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html), [per-process Environment](https://www.freedesktop.org/software/systemd/man/latest/systemd.exec.html), [user runtime directory](https://www.freedesktop.org/software/systemd/man/latest/user@.service.html).
