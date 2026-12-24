# Linux freeze diagnostics

The built-in **Settings → About OCF → App diagnostics** viewer is off by default. After explicit opt-in, it records
sanitized app errors and feature events. It may not open while OCF is frozen.
On Linux, with diagnostics enabled the native runner also writes a separate local file that does not
require Flutter to remain responsive:

```sh
tail -n 35 "${XDG_STATE_HOME:-$HOME/.local/state}/ocf-preview/diagnostics/linux-stall-v1.log"
```

The file contains fixed event names and seconds since that launch, not
click coordinates, window titles, file paths, session names, journal entries,
device identifiers, or raw exceptions. The worker caps it at 16 KiB and
only writes to an owner-only regular file. It never uploads anything.
Review the file before choosing to share it. The existing issue report
review and explicit consent rules are unchanged.

For a first-click freeze, the preceding `linux-start`, `first-flutter-frame`
and `first-pointer-press` lines identify how far the app got.
`gtk-stalled` indicates that the GTK event loop stopped answering.
`dart-pulse-missing` means no Dart heartbeat arrived while GTK was ticking;
it is not a stack trace. If both still respond but the window does not
repaint, the result narrows the next investigation to rendering, window
integration, or input handling; it does not establish a graphics cause.

Developers: run `bash linux/tests/run-stall-monitor-test.sh` on Linux with
a C++14 compiler and GLib development files. It exercises the native writer
and simulated GTK/Dart stalls and recovery without touching a live app.
