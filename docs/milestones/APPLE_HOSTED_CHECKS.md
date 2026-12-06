# Apple hosted preview checks

Run **Hosted preview build checks** manually on the reviewed source ref. The
existing Windows job remains independent. Apple uses the standard
GitHub-hosted `macos-26` runner, specifically selects Xcode 26.5, checks the
iOS device SDK, uses the pinned Flutter checkout and enforces the Dart lock.
The job does not require Apple enrollment, signing keys or a local Mac.

- Retains three separate archives for seven days: **unsigned iPhone device
  app** (not installable on an ordinary iPhone), **debug iPhone Simulator
  app**, and **macOS debug app** (not notarized). Use `SHA256SUMS.txt` and
  `build-info.txt` to check the contents, source, application identity and
  actual image, architecture, Xcode and SDK versions.
- Installs the exact Simulator archive on an available iPhone 17 / iOS 26+
  simulator. Launches, captures the screen, terminates, and relaunches.
  The Flutter integration check separately exercises the actual app UI on
  that simulator, including Settings and bundled listening-help navigation.
- The current Apple targets do not initialize the native OCF engine or
  provide a managed library directory. The smoke test verifies the native
  engine rejects the unsupported target, the UI shows the storage problem,
  and playback and import/export controls are not falsely enabled. Native audio, session/timer execution, iOS file transfer,
  recording, background media and real device behavior are not verified.
  When implementing Apple audio, replace the explicit unavailable-state
  assertions with real synthetic playback, pause, resume, stop and timed
  completion tests without using personal recordings.

iOS preview identity: `org.ocfproject.ocfPreview`; deployment target 15.
Do not use the preview identity to register a public App Store app without
settling the intended production identifier. No microphone purpose string,
background audio declaration, cross-store privacy claim or entitlement should
be added before the corresponding Apple behavior is implemented and checked.
Review dependency privacy manifests and required-reason APIs for the final
binary before any App Store submission.

[Runner image and tools](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md)
· [Apple upload requirements](https://developer.apple.com/support/upcoming-requirements/)
· [Flutter iOS deployment](https://docs.flutter.dev/deployment/ios)
