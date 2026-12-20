"""Stock runner diagnostic; only synthetic Documents data and a debug APK."""
import hashlib
import math
from pathlib import Path
import re
import struct
import subprocess
import sys
import time
import wave
import xml.etree.ElementTree as ET

ADB, TMP = sys.argv[1:]
APP = "org.ocfproject.ocf.preview"
NAME = "OCF synthetic external.wav"
REMOTE = "/sdcard/Download/" + NAME
XML = "/data/local/tmp/ocf-quickplay-ui.xml"
LAST = []


def adb(*args):
    return subprocess.check_output([ADB, *args], text=True, timeout=20).strip()


def nodes():
    global LAST
    adb("shell", "rm", "-f", XML)
    adb("shell", "uiautomator", "dump", XML)
    LAST = list(ET.fromstring(adb("shell", "cat", XML)).iter("node"))
    return LAST


def labels(n):
    return [n.get("text", ""), n.get("content-desc", "")]


def match(label, package=None, prefix=False):
    for n in nodes():
        if package and not n.get("package", "").endswith(package):
            continue
        if any((v.startswith(label) if prefix else label in v.splitlines()) for v in labels(n)):
            return n
    return None


def wait(fn, seconds=30):
    until = time.monotonic() + seconds
    while time.monotonic() < until:
        try:
            result = fn()
            if result is not None:
                return result
        except (ET.ParseError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
            pass
        time.sleep(0.5)
    raise AssertionError("Timed out waiting for expected screen/control")


def tap(n):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.attrib["bounds"]))
    assert x2 > x1 and y2 > y1, n.attrib
    adb("shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2))


def press(label, **kwargs):
    tap(wait(lambda: match(label, **kwargs)))


def first_match(*checks):
    for check in checks:
        item = check()
        if item is not None:
            return item
    return None


def clock(prefer=None):
    values = {}
    for n in nodes():
        for v in labels(n):
            # Now Playing publishes both an elapsed label and slider semantics.
            found = re.search(r"(?:Elapsed(?: time)?:\s*|Playback position,\s*)(\d+):(\d{2})(?::(\d{2}))?", v, re.I)
            if found:
                a,b,c = found.groups()
                values["elapsed"] = int(a)*60+int(b) if c is None else int(a)*3600+int(b)*60+int(c)
            remaining = re.fullmatch(r"Sleep timer: (\d+):(\d{2}) remaining", v)
            if remaining:
                m, sec = map(int, remaining.groups())
                values["sleep countdown"] = m*60+sec
    if prefer is not None:
        return (prefer, values[prefer]) if prefer in values else None
    for kind in ("elapsed", "sleep countdown"):
        if kind in values:
            return kind, values[kind]
    return None


def manifest():
    return adb("shell", "run-as", APP, "find", ".", "-type", "f").splitlines()


def managed(paths):
    return sorted(p for p in paths if "/media/" in p or "/session-packs/" in p)


try:
    local = Path(TMP) / NAME
    rate = 16000
    with wave.open(str(local), "wb") as w:
        w.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        second = b"".join(struct.pack("<h", int(1300*math.sin(2*math.pi*330*i/rate)))
                          for i in range(rate))
        w.writeframes(second * 75)
    sha = hashlib.sha256(local.read_bytes()).hexdigest()
    adb("push", str(local), REMOTE)
    adb("shell", "am", "start", "-n", APP + "/.MainActivity")
    wait(lambda: match("Quick Play", package=APP))
    before = manifest()
    assert not any("/quick-play-intake/" in p for p in before)
    press("Quick Play", package=APP)
    press("Audio file")
    press("Open an audio file")
    # ACTION_OPEN_DOCUMENT can initially show Audio, a virtual MediaStore
    # category that may not have indexed this just-created Downloads fixture.
    # Navigate physically through stock DocumentsUI, not through the virtual root.
    press("Show roots", package=".documentsui")
    roots = [label for n in nodes()
             if n.get("package", "").endswith(".documentsui")
             for label in labels(n) if label]
    try:
        download_root = wait(lambda: match("Downloads", package=".documentsui"), 8)
    except AssertionError:
        print("Stock DocumentsUI roots:", roots)
        adb("shell", "input", "keyevent", "4")
        press("Search", package=".documentsui")
        adb("shell", "input", "text", "OCF%ssynthetic%sexternal")
    else:
        tap(download_root)
    press(NAME, package=".documentsui")
    press("Start playback")
    player = wait(lambda: first_match(
        lambda: match(NAME, package=APP, prefix=True),
        lambda: match("Open Now Playing", package=APP, prefix=True),
    ))
    if any(v.startswith("Open Now Playing") for v in labels(player)):
        tap(player)
    wait(lambda: first_match(
        lambda: match(NAME, package=APP),
        lambda: match(NAME.removesuffix(".wav"), package=APP),
    ))
    wait(lambda: match("Playing", package=APP), 15)
    kind, first = wait(clock, 15)
    time.sleep(4)
    wait(lambda: match("Playing", package=APP), 15)
    _, later = wait(lambda: clock(kind), 15)
    advanced = later > first if kind == "elapsed" else later < first
    assert advanced, (kind, first, later)
    during = manifest()
    assert managed(during) == managed(before)
    assert any("/quick-play-intake/" in p for p in during)
    press("Stop")
    wait(lambda: True if not any("/quick-play-intake/" in p for p in manifest()) else None, 15)
    assert managed(manifest()) == managed(before)
    assert adb("shell", f"sha256sum '{REMOTE}'").split()[0] == sha
    print(f"PASS: real Documents picker, {kind} {first}s -> {later}s with track Playing, no managed import, intake reclaimed, source unchanged")
except BaseException:
    try:
        print("Synthetic fixture metadata:", adb("shell", f"ls -ln '{REMOTE}'; sha256sum '{REMOTE}'"))
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        pass
    print("Last stock-emulator UI:", [(n.get("package"), *labels(n), n.get("bounds")) for n in LAST if any(labels(n))])
    raise
