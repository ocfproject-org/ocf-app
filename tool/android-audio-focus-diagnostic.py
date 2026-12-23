"""Verify notification ducking and sleep-session recovery in stock Android."""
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
NAME = "OCF audio focus test.wav"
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


def player_status():
    return media_session_state(adb("shell", "dumpsys", "media_session"))


def media_session_state(info):
    blocks = re.split(r"\n\s+Sessions Stack[^\n]*\n", info)
    for b in reversed(blocks):
        hit = re.search(r"package=org\.ocfproject\.ocf\.preview[^\n]*\n(?:[^\n]*\n){0,12}?.*?state=PlaybackState \{state=(?:[A-Z_]+\()?(\d+)\b",b)
        if hit: return int(hit[1])
    return None

def screen_off():
    return re.search(r"mWakefulness=(?:Asleep|Dozing)", adb("shell","dumpsys","power")) is not None

def fixture(delay, hold, gain=2):
    adb("logcat","-c")
    adb("shell","am","start","-W","-n","org.ocfproject.test.focus/.Probe",
        "--ei","delay",str(delay),"--ei","hold",str(hold),"--ei","gain",str(gain))

def focus_log():
    return adb("logcat","-d","-s","OCF_TEST_FOCUS:I")

try:
    adb("shell","cmd","connectivity","airplane-mode","enable")
    adb("shell","cmd","notification","set_dnd","priority")
    assert adb("shell","settings","get","global","zen_mode")=="1"
    print("Stock test emulator: Do Not Disturb on; airplane mode",flush=True)
    local = Path(TMP)/NAME
    rate=16000
    with wave.open(str(local),"wb") as w:
        w.setparams((1,2,rate,0,"NONE","not compressed"))
        second=b"".join(struct.pack("<h",round(1300*math.sin(2*math.pi*330*i/rate))) for i in range(rate))
        w.writeframes(second*240)
    adb("shell","mkdir","-p","/sdcard/Download")
    adb("push",str(local),REMOTE)
    adb("shell","am","start","-n",APP+"/.MainActivity")
    press("Quick Play",package=APP)
    press("Audio file")
    press("Open an audio file")
    press("Show roots",package=".documentsui")
    try:
        download_root = wait(lambda: match("Downloads", package=".documentsui"), 8)
    except AssertionError:
        adb("shell", "input", "keyevent", "4")
        press("Search", package=".documentsui")
        adb("shell", "input", "text", "OCF%saudio%sfocus%stest")
    else:
        tap(download_root)
    press(NAME,package=".documentsui")
    press("Start playback")
    player = wait(lambda: first_match(
        lambda: match(NAME, package=APP, prefix=True),
        lambda: match(NAME.removesuffix(".wav"), package=APP),
        lambda: match("Open Now Playing", package=APP, prefix=True),
    ))
    if any(v.startswith("Open Now Playing") for v in labels(player)):
        tap(player)
    wait(lambda: True if player_status()==3 else None,30)
    kind,first=wait(clock,30)
    for dnd_command,zen in (("priority","1"),("all","0")):
        adb("shell","cmd","notification","set_dnd",dnd_command)
        assert adb("shell","settings","get","global","zen_mode")==zen
        fixture(5000,27000,3)
        wait(lambda: True if "requested=3 granted=1" in focus_log() else None,25)
        assert player_status()==3, player_status()
        _,duck_first=wait(lambda: clock(kind),12)
        time.sleep(3)
        _,duck_after=wait(lambda: clock(kind),12)
        assert player_status()==3 and "released" not in focus_log(), (player_status(),focus_log())
        assert (duck_after>duck_first if kind=="elapsed" else duck_after<duck_first),(kind,duck_first,duck_after)
        print(f"PASS (DND {zen}): duckable focus granted to another UID without pausing; {kind} {duck_first}->{duck_after}",flush=True)
        wait(lambda: True if "released" in focus_log() else None,45)
    adb("shell","cmd","notification","set_dnd","priority")
    assert adb("shell","settings","get","global","zen_mode")=="1"
    fixture(9000,15000)
    adb("shell","input","keyevent","223")
    wait(lambda: True if screen_off() else None,15)
    wait(lambda: True if "requested=2 granted=1" in focus_log() else None,25)
    wait(lambda: True if player_status()==2 and screen_off() else None,12)
    print("PASS: Android granted transient media focus to a separate UID; OCF paused while screen was off",flush=True)
    wait(lambda: True if "released" in focus_log() else None,25)
    wait(lambda: True if player_status()==3 and screen_off() else None,15)
    print("PASS: OCF resumed on system focus return while screen was still off",flush=True)
    adb("shell","input","keyevent","224")
    adb("shell","wm","dismiss-keyguard")
    _,after=wait(lambda: clock(kind),30)
    assert (after>first if kind=="elapsed" else after<first),(kind,first,after)
    print(f"PASS: same track clock advanced {kind} {first}->{after}",flush=True)
    fixture(4000,15000)
    wait(lambda: True if "requested=2 granted=1" in focus_log() and player_status()==2 else None,25)
    adb("shell","cmd","media_session","dispatch","stop")
    wait(lambda: True if player_status() in (None,1) else None,10)
    wait(lambda: True if "released" in focus_log() else None,25)
    assert player_status() in (None,1), player_status()
    print("PASS: deliberate Stop while interrupted prevented restart when focus returned",flush=True)
except BaseException:
    print("Last UI:",[(n.get("package"),*labels(n),n.get("bounds")) for n in LAST if any(labels(n))],flush=True)
    print("Media session:",adb("shell","dumpsys","media_session")[:9000],flush=True)
    print("Focus fixture:",focus_log(),flush=True)
    raise
