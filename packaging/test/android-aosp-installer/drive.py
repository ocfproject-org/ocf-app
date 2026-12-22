"""Drive the disposable emulator’s visible controls only; no installer APIs."""
import os
import re
import subprocess
import time
import xml.etree.ElementTree as ET

PACKAGE = "org.ocfproject.ocf.preview"
ACTIVITY = PACKAGE + "/.ProbeActivity"


def adb(*args):
    return subprocess.check_output(
        [os.environ["OCF_PROBE_ADB"], "-s", "emulator-5560", *args],
        text=True, timeout=45,
    )


def poll(condition, description, seconds=40):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        result = condition()
        if result is not None:
            return result
        time.sleep(1)
    raise RuntimeError("Did not observe " + description)


def find(label, package):
    path = "/sdcard/ocf-aosp-visible.xml"
    adb("shell", "uiautomator", "dump", path)
    try:
        root = ET.fromstring(adb("exec-out", "cat", path))
    except ET.ParseError:
        return None
    for node in root.iter("node"):
        if node.get("package") == package and label.casefold() in (
            node.get("text", "").casefold(), node.get("content-desc", "").casefold()
        ):
            return node
    return None


def tap(label, package):
    node = poll(lambda: find(label, package), label)
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))


def open_app(*extra):
    launch = adb("shell", "am", "start", "-S", "-W", "-n", ACTIVITY, *extra)
    print(launch.rstrip(), flush=True)
    if "Status: ok" not in launch or "Error" in launch:
        raise RuntimeError("Synthetic app did not cold launch")


def logs():
    return adb("logcat", "-d", "-s", "OcfAospProbe:I", "*:S")


def wait_state(version):
    state = re.compile(rf"version={version} uid=(\d+) saved=(\S+) abi=(\S+)")

    def match():
        found = list(state.finditer(logs()))
        return found[-1] if found else None

    try:
        found = poll(match, f"cold process state for version {version}")
    except RuntimeError:
        print(logs().rstrip(), flush=True)
        print(adb("logcat", "-d", "-b", "crash", "-t", "40").rstrip(), flush=True)
        raise
    print(found.group(), flush=True)
    uid, saved, abi = found.groups()
    assert saved == "keep-private-marker", f"App-private marker was {saved}"
    assert abi == "x86_64", f"Installed Preview identity returned ABI {abi}"
    poll(lambda: find(found.group(), PACKAGE), "the state displayed by the reopened app")
    return uid


def check_candidate():
    tap("Check synthetic candidate", PACKAGE)


def installer():
    node = poll(
        lambda: find("Do you want to update this app?", "com.android.packageinstaller"),
        "the stock AOSP Android Package Installer’s interactive update confirmation",
    )
    assert node.get("resource-id").endswith("install_confirm_question_update")
    print("The stock AOSP installer showed the real update confirmation.", flush=True)


open_app("--ez", "seed", "true")
uid = wait_state(992011)
check_candidate()
poll(
    lambda: True if "readiness=sourceNotAllowed" in logs() and "candidateReads=0" in logs() else None,
    "default source denial without a candidate read",
)
assert "candidateReads=1" not in logs()
print("Default source denial left candidate unopened.", flush=True)
tap("Open Android source settings", PACKAGE)
tap_target = poll(lambda: find("Allow from this source", "com.android.settings"), "system-owned settings for Preview")
assert "openSettings=true" in logs()
assert tap_target.get("checked") == "false"
adb("shell", "input", "keyevent", "4")
poll(lambda: find("Check synthetic candidate", PACKAGE), "app after returning without granting")
assert "candidateReads=1" not in logs()
denials = logs().count("candidateReads=0")
check_candidate()
poll(lambda: True if logs().count("candidateReads=0") > denials else None, "second denied read before grant")
assert "candidateReads=1" not in logs()
tap("Open Android source settings", PACKAGE)
tap("Allow from this source", "com.android.settings")
adb("shell", "input", "keyevent", "4")
poll(lambda: find("Check synthetic candidate", PACKAGE), "app after grant")
poll(lambda: True if "resumeReadiness=ready" in logs() else None, "read-only readiness refresh")
assert "candidateReads=1" not in logs()
print("Native Settings return was read-only; grant does not read or install a candidate.", flush=True)
check_candidate()
installer()
tap("Cancel", "com.android.packageinstaller")
poll(lambda: find("Check synthetic candidate", PACKAGE), "the original app after Cancel")
assert "versionCode=992011" in adb("shell", "dumpsys", "package", PACKAGE)
adb("logcat", "-c")
open_app()
assert wait_state(992011) == uid
print(f"Cancel retained build 992011, UID {uid}, and the app-readable marker.", flush=True)

check_candidate()
installer()
tap("Update", "com.android.packageinstaller")
poll(
    lambda: True if "versionCode=992012" in adb("shell", "dumpsys", "package", PACKAGE) else None,
    "new package after explicitly accepting Android Update (no fallback)",
)
# Version publication can precede completion of the installer's foreground
# activity. Observe and dismiss the stock terminal success screen before restart.
tap("Done", "com.android.packageinstaller")
package_uid = adb("shell", "pm", "list", "packages", "-U", PACKAGE).strip()
print(f"Accepted package: build 992012; {package_uid}", flush=True)
assert f"package:{PACKAGE} uid:{uid}" in package_uid.splitlines()
open_app()
assert wait_state(992012) == uid
print(f"Update installed build 992012 and retained UID {uid} and the marker.", flush=True)
