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


def clock():
    for n in nodes():
        for v in labels(n):
            # Now Playing publishes both an elapsed label and slider semantics.
            found = re.search(r"(?:Elapsed(?: time)?:\s*|Playback position,\s*)(\d+):(\d{2})(?::(\d{2}))?", v, re.I)
            if found:
                a,b,c = found.groups()
                return int(a)*60+int(b) if c is None else int(a)*3600+int(b)*60+int(c)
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
    wait(lambda: match(NAME, package=".documentsui") or match("Show roots", package=".documentsui"))
    if match(NAME, package=".documentsui") is None:
        press("Show roots", package=".documentsui")
        press("Downloads", package=".documentsui")
    press(NAME, package=".documentsui")
    press("Start playback")
    if wait(lambda: match(NAME, package=APP, prefix=True) or match("Open Now Playing", package=APP, prefix=True)):
        open_player = match("Open Now Playing", package=APP, prefix=True)
        if open_player is not None:
            tap(open_player)
    wait(lambda: match(NAME, package=APP, prefix=True) or match(NAME.removesuffix(".wav"), package=APP, prefix=True))
    first = wait(clock, 15)
    time.sleep(4)
    later = wait(clock, 15)
    assert later > first, (first, later)
    during = manifest()
    assert managed(during) == managed(before)
    assert any("/quick-play-intake/" in p for p in during)
    press("Stop")
    wait(lambda: True if not any("/quick-play-intake/" in p for p in manifest()) else None, 15)
    assert managed(manifest()) == managed(before)
    assert adb("shell", f"sha256sum '{REMOTE}'").split()[0] == sha
    print(f"PASS: real Documents picker, native elapsed {first}s -> {later}s, no managed import, intake reclaimed, source unchanged")
except BaseException:
    print("Last stock-emulator UI:", [(n.get("package"), *labels(n), n.get("bounds")) for n in LAST if any(labels(n))])
    raise
