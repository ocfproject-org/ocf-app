# SPDX-License-Identifier: Apache-2.0
"""Use the genuine Files and stock Package Installer UIs, never adb install."""
import os
import re
import subprocess
import time
import xml.etree.ElementTree as ET

APP = "org.ocfproject.ocf.preview"
FILES = "com.android.documentsui"
INSTALLER = "com.android.packageinstaller"


def a(*args):
    return subprocess.check_output(
        [os.environ["OCF_PROBE_ADB"], "-s", "emulator-5560", *args], text=True, timeout=40
    )


def nodes():
    path = "/sdcard/ocf-public-ui.xml"
    a("shell", "uiautomator", "dump", path)
    return list(ET.fromstring(a("exec-out", "cat", path)).iter("node"))


def locate(label, pkg, *, scroll=False, click=False):
    end = time.monotonic() + 45
    observed = set()
    while time.monotonic() < end:
        for n in nodes():
            fields = [n.get("text", ""), n.get("content-desc", "")]
            observed.update((n.get("package"), v) for v in fields if v)
            if n.get("package") == pkg and any(
                label.casefold() in (s.casefold() for s in v.splitlines()) for v in fields
            ):
                if click:
                    x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds")))
                    a("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                return
        if scroll:
            a("shell", "input", "swipe", "400", "1400", "400", "650", "350")
        time.sleep(1)
    raise RuntimeError(f"Did not observe {label!r} in {pkg}: {sorted(observed)}")


def tap(label, pkg, *, scroll=False):
    locate(label, pkg, scroll=scroll, click=True)


def files(ordinal):
    result = a("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW_DOWNLOADS", "-p", FILES)
    print(result.strip(), flush=True)
    if "Error" in result:
        raise RuntimeError("Stock AOSP Files does not expose its Downloads activity")
    tap(f"OCF-{ordinal}.apk", FILES)


def package(ordinal):
    assert f"versionCode={2245 if ordinal == 245 else 2246}" in a("shell", "dumpsys", "package", APP)
    identity = a("shell", "pm", "list", "packages", "-U", APP).strip()
    assert identity.startswith(f"package:{APP} uid:")
    return identity


def settings():
    a("shell", "am", "force-stop", APP)
    a("shell", "monkey", "-p", APP, "-c", "android.intent.category.LAUNCHER", "1")
    tap("Settings", APP)


a("shell", "input", "keyevent", "KEYCODE_WAKEUP")
a("shell", "wm", "dismiss-keyguard")
# ADB's sys.boot_completed alone preceded a System UI ANR last attempt.
# Observe a stopped boot animation and a stable interactive Home before Files.
a("shell", "input", "keyevent", "KEYCODE_HOME")
end = time.monotonic() + 90
stable = 0
while time.monotonic() < end:
    if a("shell", "getprop", "init.svc.bootanim").strip() != "stopped":
        time.sleep(2)
        continue
    ui = nodes()
    if any("isn't responding" in n.get("text", "") for n in ui):
        raise RuntimeError("Stock System UI ANR before Files launch")
    if any(n.get("package") == "com.android.launcher3" for n in ui):
        stable += 1
        if stable == 3:
            break
    else:
        stable = 0
    time.sleep(3)
else:
    raise RuntimeError("Stock Home did not become stable after boot")
print("Stock Home stayed interactive over three UI observations.", flush=True)
files(245)
tap("Settings", INSTALLER)
tap("Allow from this source", "com.android.settings")
a("shell", "input", "keyevent", "4")
# Re-enter from Files if Settings did not return directly to confirmation.
try:
    tap("Install", INSTALLER)
except RuntimeError:
    files(245)
    tap("Install", INSTALLER)
tap("Done", INSTALLER)
uid = package(245)
settings()
tap("App theme", APP, scroll=True)
tap("Dark", APP)
settings()
locate("Dark", APP, scroll=True)
print(f"Manually installed Alpha.245 and created app-visible theme marker: {uid}", flush=True)

files(246)
tap("Cancel", INSTALLER)
assert package(245) == uid
files(246)
tap("Update", INSTALLER)
tap("Done", INSTALLER)
assert package(246) == uid
settings()
locate("Dark", APP, scroll=True)
print(f"Stock installer Cancel retained 2245; Accept installed 2246 and cold UI kept Dark: {uid}", flush=True)
settings()
tap("About OCF", APP, scroll=True)
tap("App updates", APP, scroll=True)
tap("Check now", APP, scroll=True)
locate("No compatible update was found.", APP, scroll=True)
print("Exact signed Alpha.246 Settings > App updates > Check now showed no compatible update.", flush=True)
