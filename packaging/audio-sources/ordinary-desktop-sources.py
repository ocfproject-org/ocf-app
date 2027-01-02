#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare and verify exact same-run ordinary desktop Sources evidence.

The reviewed capability is held until a separate normal activation. This tool
never signs, uploads, publishes, contacts a provider folder or grants admission.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform as host_platform
import re
import runpy
import stat
import subprocess
import tempfile
import tarfile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
PINNED = runpy.run_path(str(Path(__file__).with_name("stage-desktop-sources.py")))
GATE = ROOT / "packaging/desktop-sources-ordinary-review.json"
TARGETS = {"linux": "linux-x64", "windows": "windows-x64"}
MAX_PROOF = 64 * 1024
MAX_NOTICE = 4 * 1024 * 1024
MAX_LIBRARY = 128 * 1024 * 1024
REVIEWED_FEATURE = "24597ff56a4cb3cb17e3d3ea90300f9e1fffff2a"
NATIVE = {"actualNativeLibrary": True, "secureStore": True, "encryptedBackupRoundtrip": True,
          "invalidFolderRejectedBeforeLogin": True, "providerNetworkTransfer": "not-tested",
          "syntheticProfile": True}
UI_COMMON = {"syntheticLinkReview": True, "actualClipboardPasteExact": True,
             "encryptedBookmarkSavedAndReopened": True, "providerNetworkTransfer": "not-tested"}
UI = {"linux": {**UI_COMMON, "actualInstalledSourcesUi": True, "exactExtractedPackageLauncher": False},
      "windows": {**UI_COMMON, "actualPackagedSourcesUi": True, "accessibilityApi": "MSAA",
                  "nativeKeyboardShortcutsAccepted": True}}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def canonical(value):
    return (json.dumps(value, sort_keys=True, separators=(",", ":")) + "\n").encode()


def load(raw):
    def unique(pairs):
        d = {}
        for key, value in pairs:
            require(key not in d, "Duplicate Sources evidence field")
            d[key] = value
        return d
    return json.loads(raw, object_pairs_hook=unique)


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def digest(path):
    require(path.is_file() and not path.is_symlink(), "Expected regular Sources evidence/package")
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def enabled(path=GATE):
    require(not path.is_symlink(), "Invalid desktop Sources capability symlink")
    if not path.exists():
        return False  # historical source before this capability
    require(path.is_file() and not path.is_symlink(), "Invalid desktop Sources capability")
    value = load(path.read_bytes())
    require(set(value) == {"schema", "activation", "reviewed_feature"} and
            type(value["schema"]) is int and value["schema"] == 1,
            "Unknown desktop Sources capability")
    if value["activation"] == "held":
        require(value["reviewed_feature"] is None, "Held capability cannot claim a review")
        return False
    require(value["activation"] == "reviewed-ordinary" and
            value["reviewed_feature"] == REVIEWED_FEATURE,
            "Explicit exact reviewed desktop Sources feature required")
    require(subprocess.run(["git", "-C", str(ROOT), "merge-base", "--is-ancestor",
                            REVIEWED_FEATURE, "HEAD"]).returncode == 0,
            "Reviewed desktop Sources feature must be present in source ancestry")
    return True


def exact_context(source, platform, version=None):
    require(re.fullmatch(r"[0-9a-f]{40}", source) and git("rev-parse", "HEAD") == source,
            "Exact current Sources checkout required")
    require(platform in TARGETS, "Unknown desktop Sources platform")
    if version is not None:
        require(re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]*", version), "Invalid ordinary version")
    require(enabled() and all(os.environ.get(k) == v for k, v in {
        "GITHUB_ACTIONS": "true", "RUNNER_ENVIRONMENT": "github-hosted",
        "GITHUB_REPOSITORY": "ocfproject-org/ocf-app", "GITHUB_EVENT_NAME": "push",
        "GITHUB_REF": "refs/heads/main", "GITHUB_REF_PROTECTED": "true",
        "GITHUB_SHA": source}.items()), "Reviewed protected-main desktop package run required")


def keyboard_preflight_scope(source):
    """Admit only the ordinary protected-main Windows job to the real witness."""
    exact_context(source, "windows")
    require(host_platform.system() == "Windows" and all(os.environ.get(k) == v for k, v in {
        "RUNNER_OS": "Windows", "GITHUB_JOB": "windows", "SOURCE": source,
        "GITHUB_WORKFLOW_REF": "ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/main",
    }.items()), "Exact reviewed ordinary Windows transport scope required")


def identity(source, platform, version, run, attempt):
    require(platform in TARGETS and re.fullmatch(r"[0-9a-f]{40}", source) and
            re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]*", version) and
            isinstance(run, str) and re.fullmatch(r"[1-9][0-9]*", run) and
            isinstance(attempt, str) and re.fullmatch(r"[1-9][0-9]*", attempt),
            "Invalid exact Sources release identity")
    return {"schema": 1, "source": source, "platform": platform, "version": version,
            "run": run, "attempt": attempt}


def package_members(package, platform, bridge):
    """Verify actual bridge, manifest and every notice in the packaged bytes."""
    target = TARGETS[platform]
    library = PINNED["LIB"][target]
    base = "usr/lib/ocf-preview/" if platform == "linux" else ""
    lib = base + ("lib/" if platform == "linux" else "") + library
    notices = base + "data/ocf_audio_sources_notices/"
    receipt = notices + "bridge-receipt.json"
    require(set(bridge) == {"schema", "provider", "app_source", "source_files", "sdk", "vcpkg",
                            "target", "library", "sha256", "notices"} and
            type(bridge["schema"]) is int and bridge["schema"] == 1 and bridge["provider"] == "mega" and
            bridge["target"] == target and bridge["library"] == library and
            bridge["sdk"] == PINNED["PINS"]["sdk"] and bridge["vcpkg"] == PINNED["PINS"]["vcpkg"],
            "Sources SDK pin or exact bridge identity mismatch")
    inputs = {f.relative_to(ROOT).as_posix(): digest(f) for f in
              sorted((ROOT / "native/audio_sources").iterdir()) if f.is_file() and f.suffix in (".h", ".cpp", ".txt")}
    require(bridge["source_files"] == inputs, "Sources bridge does not match reviewed native source bytes")
    require(isinstance(bridge["notices"], dict) and "mega-sdk-license.txt" in bridge["notices"] and
            any(k.startswith("vcpkg/") for k in bridge["notices"]) and len(bridge["notices"]) <= 128,
            "Incomplete Sources notice inventory")
    for key, sha in bridge["notices"].items():
        require(re.fullmatch(r"(?:vcpkg/)?[A-Za-z0-9_.+-]+\.txt", key) and
                re.fullmatch(r"[0-9a-f]{64}", sha), "Unsafe Sources notice record")
    expected = {lib: bridge["sha256"], **{notices + k: v for k, v in bridge["notices"].items()}}
    require(re.fullmatch(r"[0-9a-f]{64}", bridge["sha256"]), "Invalid Sources bridge digest")
    seen = set()

    def inspect(name, directory, regular, size, open_member):
        if directory:
            return
        if name not in expected and name != receipt and not name.startswith(notices) and not any(name.endswith(item) for item in PINNED["LIB"].values()):
            return
        require(name in expected or name == receipt, "Unexpected Sources package member")
        require(name not in seen and regular, "Duplicate or nonregular Sources package member")
        seen.add(name)
        limit = MAX_LIBRARY if name == lib else MAX_NOTICE
        require(0 < size <= limit, "Invalid Sources member size")
        with open_member() as handle:
            data = handle.read(limit + 1)
        require(len(data) == size, "Incomplete Sources package member")
        if name == receipt:
            require(load(data) == bridge, "Packaged Sources receipt differs")
        else:
            require(hashlib.sha256(data).hexdigest() == expected[name], "Packaged Sources member digest differs")

    if platform == "linux":
        with tempfile.TemporaryFile() as tar:
            subprocess.run(["dpkg-deb", "--fsys-tarfile", str(package)], stdout=tar, check=True)
            tar.seek(0)
            with tarfile.open(fileobj=tar) as archive:
                for i in archive:
                    inspect(i.name.removeprefix("./"), i.isdir(), i.isfile(), i.size,
                            lambda i=i: archive.extractfile(i))
    else:
        with ZipFile(package) as archive:
            for i in archive.infolist():
                inspect(i.filename, i.is_dir(), stat.S_IFMT(i.external_attr >> 16) in (0, stat.S_IFREG),
                        i.file_size, lambda i=i: archive.open(i))
    require(seen == set(expected) | {receipt}, "Missing exact Sources library, receipt or notice members")


def record(package, bridge_path, native_path, ui_path, source, platform, version, run, attempt):
    bridge = PINNED["verify"](bridge_path, TARGETS[platform])
    require(bridge["app_source"] == source, "Sources bridge source differs")
    native = load(native_path.read_bytes())
    # UI tools may print bounded diagnostics preceding their final JSON.
    lines = [line for line in ui_path.read_text(encoding="utf-8-sig").splitlines() if line.startswith("{")]
    require(len(lines) == 1, "Missing or ambiguous actual Sources UI observation")
    ui = load(lines[0])
    result = {**identity(source, platform, version, run, attempt), "package_sha256": digest(package),
              "bridge": bridge, "native": native, "ui": ui}
    verify(package, result, source, platform, version, run, attempt)
    return result


def verify(package, proof, source, platform, version, run, attempt):
    want = identity(source, platform, version, run, attempt)
    require(set(proof) == set(want) | {"package_sha256", "bridge", "native", "ui"} and
            all(proof[k] == v for k, v in want.items()) and type(proof["schema"]) is int,
            "Sources proof does not identify same source/platform/version/run/attempt")
    require(proof["package_sha256"] == digest(package), "Sources proof binds another installer")
    require(canonical(proof["native"]) == canonical(NATIVE) and canonical(proof["ui"]) == canonical(UI[platform]),
            "Actual SDK, secure backup and packaged UI observations required")
    require(proof["bridge"]["app_source"] == source, "Packaged Sources receipt source differs")
    package_members(package, platform, proof["bridge"])


def prepare(work, source, platform):
    exact_context(source, platform)
    require(host_platform.system().lower() == platform, "Actual desktop host platform required")
    require(work.parent.resolve() == Path(os.environ["RUNNER_TEMP"]).resolve() and
            work.name == "ocf-ordinary-desktop-mega" and not work.exists(), "Fresh runner-owned SDK work required")
    work.mkdir()
    for name, url in (("sdk", "https://github.com/meganz/sdk.git"), ("vcpkg", "https://github.com/microsoft/vcpkg.git")):
        dest = work / name
        subprocess.run(["git", "init", str(dest)], check=True)
        subprocess.run(["git", "-C", str(dest), "remote", "add", "origin", url], check=True)
        subprocess.run(["git", "-C", str(dest), "fetch", "--depth=1", "origin", PINNED["PINS"][name]], check=True)
        subprocess.run(["git", "-C", str(dest), "checkout", "--detach", "FETCH_HEAD"], check=True)
    subprocess.run(["python", str(Path(__file__).with_name("build-mega-desktop.py")),
                    "--sdk", str(work / "sdk"), "--vcpkg", str(work / "vcpkg"),
                    "--work", str(work / "build-work"), "--jobs", "4"], check=True)
    PINNED["verify"](work / "build-work/bridge", TARGETS[platform])


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("enabled")
    key = sub.add_parser("keyboard-preflight")
    key.add_argument("--source", required=True)
    pre = sub.add_parser("prepare")
    pre.add_argument("--work", type=Path, required=True)
    for name in ("record", "verify"):
        c = sub.add_parser(name)
        for key in ("source", "platform", "version", "run", "attempt"):
            c.add_argument("--" + key, required=True)
        c.add_argument("--package", type=Path, required=True)
        c.add_argument("--proof", type=Path, required=True)
        if name == "record":
            for key in ("bridge", "native", "ui"):
                c.add_argument("--" + key, type=Path, required=True)
    pre.add_argument("--source", required=True)
    pre.add_argument("--platform", required=True)
    a = p.parse_args()
    if a.cmd == "enabled":
        print("1" if enabled() else "0")
    elif a.cmd == "keyboard-preflight":
        keyboard_preflight_scope(a.source)
    elif a.cmd == "prepare":
        prepare(a.work, a.source, a.platform)
    elif a.cmd == "record":
        exact_context(a.source, a.platform, a.version)
        require(a.run == os.environ["GITHUB_RUN_ID"] and a.attempt == os.environ["GITHUB_RUN_ATTEMPT"],
                "Actual same hosted run required")
        result = record(a.package, a.bridge, a.native, a.ui, a.source, a.platform, a.version, a.run, a.attempt)
        with a.proof.open("xb") as stream:
            stream.write(canonical(result))
    else:
        require(git("rev-parse", "HEAD") == a.source, "Exact independent Sources verification checkout required")
        require(a.proof.is_file() and not a.proof.is_symlink() and 0 < a.proof.stat().st_size <= MAX_PROOF,
                "Invalid Sources proof file")
        verify(a.package, load(a.proof.read_bytes()), a.source, a.platform, a.version, a.run, a.attempt)
        print("Exact packaged desktop Sources exposure and synthetic runtime evidence verified")


if __name__ == "__main__":
    main()
