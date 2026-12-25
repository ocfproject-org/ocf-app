# Apple platform differences and follow-up work

This is a source inventory and implementation roadmap, not a release approval
or a claim of feature equivalence. Keep the existing production readiness
hold, protected release environments, signer gates and platform-specific
capability checks unchanged. Do not enable a capability until its actual native
implementation, package admission and user entry point are tested.

## Current user-visible differences

| Area | Current Apple source | Other admitted builds |
| --- | --- | --- |
| Playback and portable sessions | Shared audio/timeline engine, session templates, managed import, Quick Play, staged session/recipe transfer and backup workflows are in the isolated Apple parity stack. Native package and actual device acceptance are tracked separately. | Existing Android/Linux/Windows packages retain their reviewed paths. |
| Languages | Explicit separate Apple preview and production receipts; four-language text package only when native marker + exact bytes verify. No claim of localized official recordings. | Existing marked Android, Play, Linux and Windows packages. |
| Eyes Open visualization | Not admitted; no Apple native projectM renderer or measured-analysis build channel exists. Now Playing does not show the Visualizer tile. | Packaged Android Preview/Play and marked Linux; no implied Windows support. |
| Native practice reminders | Not admitted; Settings does not show Practice Reminders on Apple. Native backup does not capture/activate Android-specific reminder rules or custom bedtime sound on Apple. | Android-only native reminder scheduler, tone picker, alarms and action handling. |
| Notifications and updater | Apple does not use the Android download/backup/reminder notification service or GitHub APK installer. Store updates are through their actual Apple distribution channel; native Apple notification work is separate. | Android-specific progress/backup notifications and Preview updater as implemented; other platforms differ. |
| Export/storage directories | Apple per-operation Files/Save or explicitly selected batch folder, app-private OS storage. No persistent external folder/bookmark or data-folder relocation has been granted. | Existing Android document-provider and supported desktop folder settings. |

The source for these explicit gates is [main.dart](../../lib/main.dart),
[renderer admission](../../lib/labs_projectm_session.dart),
[measured-analysis admission](../../lib/labs_measured_stereo.dart),
[native build configuration](../../native/CMakeLists.txt), and
[native reminder platform](../../lib/reminder_platform.dart).
Portable backup Settings entries are available on both Apple targets through
the existing review pages; that route does not imply Android reminder parity.
See [native parity evidence and remaining acceptance](APPLE_NATIVE_PARITY.md).

## Separate workstream A: Apple ProjectM / measured visuals

1. Audit the actual pinned renderer and preset/texture licenses and current
   target compatibility. Choose a supported Apple graphics/texture integration
   with native lifecycle and minimal privilege, not Android EGL or an
   unrelated substitute. Apple recommends
   [Metal interoperation and migration](https://developer.apple.com/documentation/Metal/mixing-metal-and-opengl-rendering-in-a-view);
   verify a real renderer on the final Apple target before admitting one.
2. Implement a separate native renderer bridge and package-time capability
   check, independent of playback; add actual native passive audio tap and
   measured-analysis symbol gate only when present and verified.
3. Verify supported preset integrity/cache/opt-in photosensitivity warning,
   inline/fullscreen, pause/resume, rotation, controls, accessibility and
   resource disposal. Exercise independent, reference, smooth, and measured
   stereo including ambiguous/multi-layer choice and measured-source loss.
   Compare source semantics and playback clock; visuals must never alter audio.
4. Native unit/render fixtures plus actual installed Apple user entry,
   permission-independent playback, cold cache, interruptions and physical
   performance/thermal checks. No appearance of unsupported settings.

## Separate workstream B: Apple native practice reminders

1. Implement an Apple-specific capability channel with explicit contextual
   [notification authorization](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications),
   supported, denied, revoked and later re-enabled state, no Android exact-alarm
   semantics inferred.
2. Map user-selected rules to actual local
   [notification scheduling](https://developer.apple.com/documentation/UserNotifications/scheduling-a-notification-locally-from-your-app),
   respecting native delivery/recurrence constraints, timezone/DST/restart
   and canceled/edited rules. Localize actual alerts and actions in all four
   admitted languages; retain user text unchanged.
3. Evaluate actual Apple
   [custom notification sound restrictions](https://developer.apple.com/documentation/usernotifications/unnotificationsound)
   before presenting bedtime custom sound options. Use only reviewed
   app-owned or explicitly selected user sound material and private local
   storage, with denial/cancel and cleanup.
4. Wire practice entry actions/deep links, actual foreground/background
   behavior, privacy-preserving lock screen, optional backup transfer of
   supported reminder data and explicit review/activation. Do not imply
   identical Android alarm behavior where Apple cannot provide it. Verify
   real hosted/simulator behavior where supported and actual approved device
   notification delivery before exposing the feature.

These are independent implementation workstreams, not a new requirement to
change the existing signing hold or a reason to delay otherwise passing
non-Apple build lanes.
