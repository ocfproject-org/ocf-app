# Windows native reminder candidate — source and hosted proof, not enabled

This is the Windows implementation lane for the cross-platform reminders work,
stacked on the Apple/shared contract. The combined isolated draft connects
the real native status receipt to shared Windows settings and clearly labels
system-sound and finite-schedule limitations. Portable or unregistered
builds remain unsupported. It is not a released feature.

## Native contract and admission

- Existing ordinary per-user Windows Setup only: the installer writes the
  existing exact marker, Start menu AUMID/ToastActivatorCLSID and app-owned
  HKCU COM registration. A normal portable ZIP merely contains dormant code;
  it does not create a shortcut, protocol, COM registration, service, login
  task, startup item, permission override, cloud service or reminder schedule.
  Existing Setup before this feature does not have the registration and is
  therefore not admitted. No elevated install/notification behavior promised.
- Native candidate verifies exact app path, non-reparse files and exact marker,
  actual shortcut target and properties, and exact quoted COM command and
  AUMID registry identity. It checks the OS notification status and depends on
  OS consent/settings; the explicit permission button can open Windows
  Settings but never changes those settings or returns success from opening
  the page alone. The user must return/retry.
- The planner consumes validated local rules, follows local calendar days/DST
  (skips nonexistent minutes, repeated minute once), includes the prior night
  for an after-midnight bedtime cue, and schedules a finite 18-day horizon
  plus a one-shot dream up to 30 days. Replanning after resume/day/timezone or
  language changes requires the shared integration. A one-shot remains UTC;
  if the timezone changes while OCF is closed, existing dated alerts will
  not magically change to the new wall clock. Reopen OCF to update the queue.
  Limit 600, no silently dropped in-bounds occurrence. No indefinite promise
  of recurrence without opening OCF; no persistent background agent.
- The native method channel accepts only `requests` (four keys per row: `id`,
  `action`, `epochMs`, `tone`) and `locale`; IDs bind action and epoch. Actual
  platform queue uses Windows `ScheduledToastNotification` Tag/Group, validates
  all rows, replaces only exact owned groups, checks readback by tag/group/time,
  and attempts restoration of old future requests on failure. It never returns
  success when a new request is rejected or readback differs. Opt-out cancels
  only owned pending/delivered notifications, even if OS alerts are disabled.
  Uninstall invokes a cleanup-only entrypoint before removing the app's
  identity; forced/manual uninstall or OS/service failure is not guaranteed
  to clean notification history. No personal recording or journal text in
  any notification; fixed generic localized title/body in EN/ES/PT-BR/FR.
- Windows controls the sound, volume, interruption settings and notification
  visibility. The finite planner uses only the system notification sound;
  custom bedtime clips are rejected, not silently included. Shared UI must
  explain that named OCF gentle WAVs do not replace the Windows system sound
  and disable misleading preview/selection. No request for Android exact
  alarm permission, no guaranteed audible or lock-screen delivery. Windows
  documents about five minutes of late delivery and missed alerts when the PC
  was off longer; no catch-up promises. Future notification may be in Action
  Center without a visible banner because of OS settings.
- COM activation handles the five existing allowlisted navigation destinations
  only, verifies the exact AUMID and payload, accepts no user controls or path.
  On activation it posts a bounded window message; Flutter receives the
  existing `openAction` callback after the channel is ready, otherwise
  `takeLaunchAction`. No playback auto-start. The actual user-visible route
  remains unadmitted until shared integration tests.

## Evidence boundary / compatibility risk

Microsoft's older WinRT desktop API documentation warns about desktop toast
scheduling, whereas the newer scheduling guide describes `AddToSchedule` and
the official CommunityToolkit compatibility implementation explicitly primes
an identity-less AUMID with a suppressed short-expiry toast before first
scheduling and reads the native pending collection. OCF's implementation uses
that OS primitive without adopting a new runtime dependency, verifies real
native acceptance and rejects errors; it does not infer capability from
compile, package registration or a UI timer. The suppressed registration
notification is silent, fixed public text, removed immediately, and happens
only on explicit registration/opt-in of a missing identity or explicit
nonempty queue replacement, never on startup/status/cancel. If
Windows policy/runner cannot deliver real scheduled notifications, the
candidate gate must remain unadmitted. No fallback based on a fake timer or
broad background permissions.

- Pure C++ fixed-payload/validation probe and Dart dated planner tests use
  synthetic data, work locally without Windows. These prove policy, not OS
  scheduling. The dedicated credential-free hosted PR workflow compiles the
  genuine WinRT backend (isolated C++20 for the current MSVC / modern
  coroutine header), exact Windows runner and candidate Setup, then uses
  only a synthetic standard medium-integrity account on a disposable runner
  to test actual native queue, persisted across process exit, cancellation,
  delivered history and direct COM cold launch of the installed application.
  Exact native head `ecc7bb1abf793a3a353b26332df6f610bd92321b`,
  [hosted run 51886609972](https://github.com/ocfproject-org/ocf-app/actions/runs/51886609972),
  proved actual standard-user schedule/readback, separate-process persistence,
  selective/all cancellation, delivered notification history, installed
  identity cleanup, direct COM callback and cold Flutter window creation.
  A same-session, same-user mutex serializes native queue transactions across
  processes; a bounded FIFO worker keeps Windows UI and Flutter replies on
  their proper threads. A 600-record actual readback and cancellation passed
  in 48,011 ms, with caller progress; the shared UI displays progress until
  receipt and does not retry automatically. The actual installed cleanup-only
  path removed the native queue, and the ordinary uninstaller removed
  registered identity. No independent post-uninstall readback is claimed.
  A direct COM ABI call is not a human click in Action Center; physical
  notification interaction and installed user acceptance remain separate. A missing OS witness is a
  failed runtime check, not a capability proof. No artifact publication/signing.

Primary references (accessed Dec 2026):
- [Scheduled app notifications and delivery window](https://learn.microsoft.com/en-us/windows/apps/design/shell/tiles-and-notifications/scheduled-toast)
- [WinRT `ToastNotifier.AddToSchedule`](https://learn.microsoft.com/en-us/uwp/api/windows.ui.notifications.toastnotifier.addtoschedule)
- [WinRT desktop notifier caveat](https://learn.microsoft.com/en-us/uwp/api/windows.ui.notifications.toastnotificationmanager.createtoastnotifier)
- [CommunityToolkit desktop compatibility source (AUMID, silent first-toast registration)](https://github.com/CommunityToolkit/WindowsCommunityToolkit/blob/main/Microsoft.Toolkit.Uwp.Notifications/Toasts/Compat/ToastNotificationManagerCompat.cs)
- [Toolkit scheduled builder](https://github.com/CommunityToolkit/WindowsCommunityToolkit/blob/main/Microsoft.Toolkit.Uwp.Notifications/Toasts/Builder/ToastContentBuilder.cs)
- [Win32 AUMID and installer shortcut](https://learn.microsoft.com/en-us/windows/win32/shell/enable-desktop-toast-with-appusermodelid)
- [Win32 notification COM activation](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/win32_tile_badge_notif/respond-to-toast-activations)
- [Inno Setup shortcut properties](https://jrsoftware.org/inno-setup/documentation/topic_iconssection.htm)
