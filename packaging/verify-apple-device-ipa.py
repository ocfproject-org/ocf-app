#!/usr/bin/env python3
"""Validate the unsigned personal re-signing package on the Apple builder."""
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys
from zipfile import ZipFile

ipa, app, source, version, build = sys.argv[1:]
ipa, app = Path(ipa), Path(app)
prefix = f"Payload/{app.name}/"
with ZipFile(ipa) as archive:
    assert archive.testzip() is None, "Corrupt IPA entry"
    for entry in archive.namelist():
        assert entry == "Payload/" or entry.startswith(prefix), entry
        assert ".." not in Path(entry).parts, entry
    info = plistlib.loads(archive.read(f"{prefix}Info.plist"))
    assert archive.read(f"{prefix}Info.plist") == (app / "Info.plist").read_bytes()
    assert info["CFBundleVersion"] == build and info["CFBundleShortVersionString"] == version
    assert info["CFBundlePackageType"] == "APPL"
    assert info["CFBundleSupportedPlatforms"] == ["iPhoneOS"]
    assert info["CFBundleIdentifier"] == "org.ocfproject.ocfPreview"
    assert info["MinimumOSVersion"] == "15.0"
    assert "UIBackgroundModes" not in info, "Review background capabilities separately"
    assert archive.read(f"{prefix}{info['CFBundleExecutable']}") == (
        app / info["CFBundleExecutable"]
    ).read_bytes()

assert not list(app.rglob("*.mobileprovision")), "Unexpected signing profile"
assert not list(app.rglob("*.appex")), "Unexpected provisioned extension"
assert not any(p.is_symlink() for p in app.rglob("*")), "Unexpected symlink in iOS bundle"
macho_magic = {
    bytes.fromhex(v) for v in ("cffaedfe", "feedfacf", "cafebabe", "bebafeca",
                               "cafebabf", "bfbafeca")
}
records = []
for path in sorted(app.rglob("*")):
    if not path.is_file():
        continue
    with path.open("rb") as handle:
        if handle.read(4) not in macho_magic:
            continue
    rel = path.relative_to(app).as_posix()
    with ZipFile(ipa) as archive:
        assert archive.read(prefix + rel) == path.read_bytes(), rel
    arches = subprocess.check_output(["xcrun", "lipo", "-archs", path], text=True).split()
    assert arches == ["arm64"], f"{rel}: unexpected arch {arches}"
    load = subprocess.check_output(["xcrun", "vtool", "-show-build", path], text=True)
    assert re.search(r"(?m)^\s*platform IOS\s*$", load), (rel, load)
    minos = re.search(r"(?m)^\s*minos (\S+)\s*$", load)
    assert minos and tuple(map(int, minos[1].split("."))) <= (15, 0, 0), (rel, load)
    deps = subprocess.check_output(["xcrun", "otool", "-L", path], text=True)
    linked = []
    for line in deps.splitlines()[1:]:
        library = line.strip().split(" (compatibility", 1)[0]
        if library.startswith("@rpath/"):
            name = library.removeprefix("@rpath/")
            if name.startswith("libswift") and name.endswith(".dylib"):
                # iOS provides system Swift dylibs; a bundled copy, if present,
                # is discovered and audited as its own Mach-O below.
                pass
            else:
                assert (app / "Frameworks" / name).is_file(), (rel, library)
        else:
            assert library.startswith(("/System/Library/", "/usr/lib/")), (rel, library)
        linked.append(library)
    codesign = subprocess.run(
        ["codesign", "-d", "--entitlements", "-", path],
        capture_output=True, check=False,
    )
    if codesign.stdout:
        assert not plistlib.loads(codesign.stdout), f"{rel}: requires signing entitlements"
    if codesign.returncode != 0:
        assert b"code object is not signed at all" in codesign.stderr, (rel, codesign.stderr)
    else:
        signature = subprocess.run(["codesign", "-dv", path], capture_output=True, check=True)
        assert b"Signature=adhoc" in signature.stderr, f"{rel}: non-ad-hoc signature"
    records.append(dict(path=rel, architectures=arches, minimumOS=minos[1], linked=linked))

display_version = "0.1.0-alpha.116-apple-preview"
aot = (app / "Frameworks/App.framework/App").read_bytes()
assert display_version.encode() in aot, "Apple preview display version not in Dart AOT"
main = info["CFBundleExecutable"]
assert {main, "Frameworks/App.framework/App", "Frameworks/Flutter.framework/Flutter"} <= {
    row["path"] for row in records
}, records
symbols = subprocess.check_output(["xcrun", "nm", "-gU", app / main], text=True)
for name in ("engine_new", "play_recording", "file_duration", "track_elapsed", "take_whole_track_receipt"):
    assert re.search(rf"(?m) _ocf_{name}$", symbols), name

print(json.dumps(dict(
    source=source, bundle=info["CFBundleIdentifier"], minIOS=info["MinimumOSVersion"],
    version=version, displayVersion=display_version, build=build, deviceOnly=True, unsignedOrAdhoc=True,
    profilePresent=False, provisionedEntitlements=False, binaries=records,
), indent=2))
