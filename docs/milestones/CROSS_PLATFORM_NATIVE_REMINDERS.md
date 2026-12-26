# Cross-platform native practice reminders

Status: **source draft; not a release or signing admission.** The Android
implementation remains unchanged. The first native extension is Apple; desktop
backends need separate honest platform verification. Settings and practice
reader entry points are exposed only for Android and this Apple native adapter,
not merely because Flutter shares the editor.

## Capability and platform constraints

| Capability | Android (existing) | iOS/iPadOS/macOS (this source) | Linux (next native lane) | Windows (next native lane) |
|---|---|---|---|---|
| App-closed delivery | AlarmManager, receiver replenishes | UserNotifications framework owns repeats/one-shot queue after save | A user-session systemd calendar timer + separate notification helper, not a Flutter UI timer | Native scheduled Windows toast, not a Flutter UI timer |
| Permission | Android notification permission; exact alarm settings separate | Explicit alert/sound authorization only when saving enabled reminders; no APNs, background mode or entitlements | Explicit user timer opt-in and detectable notifications service; no administrator privileges, no linger enable | Installed application identity and actual OS notifications setting; no elevation or automatic registry registration from a portable app |
| Daily/hourly/bedtime | Native local recurrence; Android doze/settings apply | OS calendar repeats at selected wall-clock minute; bedtime starts after first interval, ends quiet, nightly cap; OS may delay/skip | Calendar timer; no waking suspended computer or catch-up burst | Scheduled toast queue; finite horizon and refill on launch; power-off may drop delivery |
| Random daytime | Native deterministic day choices and replenishment | Existing deterministic dated planner; 60 total request budget, nearest random events after reserving repeat slots/dream; reopen regularly | Bounded dated requests, refill on launch | Bounded dated requests; refill on launch |
| One-time dream | One instant; exact-alarm fallback | UTC date components, one instant; no exact-alarm entitlement or guarantee | Absolute UTC calendar instant | Absolute scheduled instant |
| Time-zone/DST | Native time-change receiver; recurring local wall clock | OS recurring calendar wall clock; refresh local finite queue on open/resume/date/offset/language changes; OS chooses actual repeated/skipped minute behavior | Local calendar timer semantics and refresh; no claim before test | Absolute dated toast delivery; refresh local plan on time-zone change/app reopen |
| Actions | Validated native routes (warm/cold), no automatic audio | Default tap opens whitelisted existing practice/Settings destination; foreground and cold response; no automatic audio | Desktop daemon may not support interaction; validate capabilities and route to existing process or cold launch | Installer-owned AUMID and activation registration; verify warm/cold and uninstall behavior |
| Content and tones | Four-language native notification resources, device and bundled tones, selected checks, custom bedtime clip | Four-language public fixed copy, no personal text/paths; default or same two bundled short tones; selected checks opened in-app, custom bedtime audio rejected on explicit restore review | Fixed localized copy; real audio/tap capability not assumed | Fixed localized copy; real sound/activation capability not assumed |
| Reboot / cancel / privacy | Native restart recovery, local rules and explicit opt-out | OS-owned pending requests; app re-registers enabled rules on open. Cancel only OCF practice prefix; no destructive removal of foreign notifications | User units retained/removed only on explicit Save/disable; user login required, no guaranteed off-session alert; no background resident application | OS-owned finite scheduled requests; remove exact owned tags on disable/uninstall; no guarantee after computer off |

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
and distribution hold is not modified. Native desktop lanes require their own
package registration, scheduling, integration and uninstall receipts; until
then desktop reminder access remains unsupported, not a faux parity flag.
