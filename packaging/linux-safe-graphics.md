# If OCF freezes on Linux

Open **OCF Preview (Safe Graphics)** from your application menu, or run
**ocf-preview --safe-graphics**. It opens the same app with the same settings,
library, and saved downloads. There is no need to uninstall, move or reset
anything. Close the frozen copy first if it is still running.

The shortcut uses X11 (or XWayland on a Wayland desktop) and requests software
rendering. If the Mesa EGL vendor file is available, it uses that vendor.
This can be slower than the normal launcher and is a workaround, not a
diagnosis of the graphics driver. The normal shortcut and system-wide graphics
settings are unchanged.
