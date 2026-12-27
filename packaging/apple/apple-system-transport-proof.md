# Apple primary system transport: proof only

This source candidate prepares Apple lock-screen, Control Center, headset and
system media transport while the ordinary primary engine remains the only
audio owner. It deliberately does not enable the feature in distributed
builds. Debug Simulator proof uses the explicitly set
`OCF_APPLE_SYSTEM_TRANSPORT_PROOF`; both the native bridge registration and
Dart channel admission are disabled for Release builds. A separately reviewed
activation change is required after native proof.

- Only known public catalog track titles reach the OS. Local files, narration,
  recipe names, artwork and layer names remain in the app; system display
  uses the existing localized generic Local playback label.
- Playing/paused state, measured finite position and duration, seek capability
  and preparing/seek gates are synchronized with the real primary engine.
  Indefinite or unseekable sessions do not expose a false timeline.
- Explicit play only resumes an existing paused session; pause, toggle,
  bounded seek and stop reuse the existing engine controls. Stopped/failed/
  expired/disposed state clears Now Playing; no remote event starts a new
  recording or a secondary engine.
- Native command callbacks capture their exact session and gate revision under
  lock, recheck on the platform thread, then Dart checks both tokens and current
  authoritative engine state. New sessions and disposal invalidate old callbacks.
- Android MediaSession, native audio focus/session configuration, engine and
  private data remain unchanged.

The credential-free proof workflow is limited to the dedicated same-repository
source branch and requires the explicit queue marker in the draft PR body.
After other native proof work has finished, add
`<!-- ocf-apple-transport-proof: queue -->` to queue exactly one bounded job.
It runs one hosted Mac worker sequentially:
iOS native controller contract tests, actual synthetic 20-second silent local
recording through the normal Library/Play route on iOS Simulator, native
MediaPlayer metadata readback and callback dispatcher pause/seek/resume/stop,
post-stop rejection, ordinary unsigned iOS device compile and macOS Debug
native compile including its contract tests. The Simulator-only debug commands
are not compiled into physical iOS or Release packages. No signing identity,
Apple API, app upload, protected media or personal device is used.

Actual hardware lock-screen/headset event delivery and background behavior
cannot be proved by the Simulator callback injection alone. Perform separate
owner-authorized physical iPhone checks before describing those as verified;
macOS system delivery similarly needs its own native runtime check. Do not
claim a feature shipped simply because its proof source exists.
