# Windows x64 preview acceptance

Cross-compilation of the C++ DLL and Linux-side Flutter tests do not establish
a runnable Windows app. The following checks apply to the exact unsigned ZIP,
not to a debug executable from the source checkout.

1. Build on x64 Windows with the pinned Flutter SDK and Visual Studio C++
   workload. Run `packaging\build-windows-preview.ps1 -SmokeLaunch`. Save
   its SHA-256 and record the source commit, Windows build, architecture,
   Flutter version and Visual Studio toolchain. Keep the ZIP private.
2. On the target Windows machine, with Visual C++ x64 runtime available,
   extract the entire ZIP and launch from Explorer. Also launch using a
   shortcut with a different working directory. Confirm the branded icon and
   app title. Default appearance follows system; changed explicit appearance
   remains after a relaunch.
3. Choose a non-private stereo fixture using the native picker, with a name
   containing non-ASCII characters. Verify correct ears. Import twice,
   close/reopen the app, and test that the managed library still plays it.
   If possible repeat with the test `LOCALAPPDATA` path containing Unicode:
   this exercises the actual managed storage path, not just the source picker.
4. Start the stereo fixture plus generic noise using a 1-minute timer. Minimize
   the app, restore, pause beyond the original cutoff, then resume and verify
   all audio stops after the remaining active listening time. Verify closing
   stops playback and restarting never resumes on its own.
5. With microphone permission, make an expendable spoken clip, save and play
   it. Exercise canceled capture and denied mic access without losing other
   files or settings. Export a synthetic session JSON and a ZIP, re-import
   them with the native dialogs, and verify that import does not start playing.
6. Explicitly check the official catalog, download a public test recording,
   disconnect networking, and play the verified offline copy. Verify no audio
   downloads while simply browsing. If testing a Smart Play build, verify it
   separately against the published shared clips; ordinary Original playback
   is not proof that Smart Play works.

Do not report a test as passed if the user or reviewer only saw the launcher.
Windows unavailable is a build/physical validation blocker, not a failed audio
test. The script's smoke launch uses a temporary app data folder and does not
access the user's saved library.
