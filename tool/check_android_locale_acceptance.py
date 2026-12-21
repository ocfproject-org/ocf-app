#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Replay scoped Android-only QA evidence without ADB, a network, or credentials."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import tarfile
from xml.etree import ElementTree


REQUIRED = {
    "source-commit.txt", "installed.sha256", "baseline-identity.txt",
    "upgrade-identity.txt", "backup-before.sha256", "backup-after.sha256",
    "baseline-library-es.xml", "upgrade-library-es.xml", "upgrade-info-pt.xml",
    "upgrade-browse-pt.xml", "upgrade-settings-es.xml", "upgrade-settings-pt.xml",
    "timeline-es-cold.xml", "timeline-es-survives-pt.xml", "timeline-pt-cold.xml",
    "help-native-es-typed.txt", "help-native-pt-BR-typed.txt", "probe-removed.txt",
}
MAX_ARCHIVE = 2 << 20
MAX_MEMBER = 128 << 10
SHA1 = re.compile(r"[0-9a-f]{40}\Z")
SHA256 = re.compile(r"[0-9a-f]{64}\Z")
LOCALES = {"en", "es", "pt-BR"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest_label(text):
    return hashlib.sha256(text.encode()).hexdigest()


def read_archive(path, expected_sha):
    require(path.stat().st_size <= MAX_ARCHIVE, "evidence archive exceeds size bound")
    require(hashlib.sha256(path.read_bytes()).hexdigest() == expected_sha,
            "evidence archive SHA-256 differs from independent run")
    found = {}
    seen = set()
    with tarfile.open(path, "r|gz") as tar:
        for member in tar:
            if member.name == "." and member.isdir():
                continue
            name = member.name.removeprefix("./")
            require(re.fullmatch(r"[\w.-]+", name) is not None and name not in {".", ".."},
                    "unexpected archive path")
            require(member.isfile() and 0 <= member.size <= MAX_MEMBER, "unsafe archive member")
            require(name not in seen and len(seen) < 64, "duplicate or excessive archive members")
            seen.add(name)
            if name in REQUIRED:
                stream = tar.extractfile(member)
                require(stream is not None, "missing archive payload")
                found[name] = stream.read(MAX_MEMBER + 1).decode("utf-8")
    require(found.keys() == REQUIRED, "required evidence member missing")
    return found


def one(pattern, payload):
    matches = re.findall(pattern, payload, re.M)
    require(len(matches) == 1, f"expected exactly one field for {pattern}")
    return matches[0]


def compare_upgrade(found, source, apk, from_code, to_code):
    require(found["source-commit.txt"].strip() == source, "source commit mismatch")
    require(one(r"^([a-f0-9]{64})\s+/data/app/[^\s]+/base\.apk\s*$",
                found["installed.sha256"]) == apk, "installed package hash mismatch")
    a, b = [found[f"{phase}-identity.txt"] for phase in ("baseline", "upgrade")]
    for key in ("appId", "firstInstallTime"):
        pattern = rf"^\s*{key}=([^\r\n]+)"
        require(one(pattern, a) == one(pattern, b), f"{key} changed")
    for payload, code in ((a, from_code), (b, to_code)):
        require(int(one(r"^\s*versionCode=(\d+)\b", payload)) == code,
                "unexpected versionCode")
    require(to_code > from_code, "baseline version must precede candidate")
    a, b = [found[f"backup-{phase}.sha256"] for phase in ("before", "after")]
    pattern = r"^([a-f0-9]{64})\s+(/sdcard/Download/OCF-backup-[\d_-]+\.ocfbackup)\s*$"
    require(one(pattern, a) == one(pattern, b), "synthetic exported backup changed")
    # This is retention, not proof that any restore wrote data.


def labels(xml, widget=None):
    require("<!" not in xml, "XML declarations for DTD/entities are not allowed")
    root = ElementTree.fromstring(xml)
    require(root.tag == "hierarchy", "not an Android UI hierarchy")
    for n in root.iter("node"):
        if n.get("package") != "org.ocfproject.ocf.preview":
            continue
        if widget is not None and n.get("class") != widget:
            continue
        if n.get("enabled") == "true":
            label = n.get("text") or n.get("content-desc") or ""
            if label:
                yield label


def compare_ui(found, policy):
    # Product labels stay out of committed fixtures. The reviewer independently
    # derived these opaque hashes from expected display strings, not from dumps.
    expected = {
        "wav", "timeline_es", "timeline_pt", "help_es", "help_pt",
        "about_es_prefix", "about_pt_prefix", "start_pt_prefix",
        "prep_pt_first_line", "energy_pt_cues",
    }
    require(isinstance(policy, dict) and set(policy) == expected and all(isinstance(h, str) and SHA256.fullmatch(h)
                                           for h in policy.values()), "invalid label policy")

    def check(name, check_names, part=lambda s: s, widget=None):
        actual = {digest_label(part(label)) for label in labels(found[name], widget)}
        require({policy[k] for k in check_names} <= actual,
                f"expected label evidence not found in {name}")

    # The baseline observed the reference as Local Playback's selected source;
    # the successor observed the same reference in the Library row.
    check("baseline-library-es.xml", ("wav",), lambda s: s.split("\n")[-1])
    check("upgrade-library-es.xml", ("wav",), lambda s: s.split("\n")[0])
    for name, keys in (
        ("timeline-es-cold.xml", ("timeline_es",)),
        ("timeline-es-survives-pt.xml", ("timeline_es",)),
        ("timeline-pt-cold.xml", ("timeline_es", "timeline_pt")),
    ):
        check(name, keys, lambda s: s.split("\n")[0], "android.widget.Button")
    for name, key in (("upgrade-settings-es.xml", "about_es_prefix"),
                      ("upgrade-settings-pt.xml", "about_pt_prefix"),
                      ("upgrade-info-pt.xml", "start_pt_prefix")):
        check(name, (key,), lambda s: s.split("\n")[0])
    check("upgrade-browse-pt.xml", ("prep_pt_first_line",),
          lambda s: s.split("\n")[0], "android.widget.Button")
    check("upgrade-browse-pt.xml", ("energy_pt_cues",),
          lambda s: (s.split("\n") + [""])[1], "android.widget.Button")


def compare_native(found, policy):
    for locale, policy_key in (("es", "help_es"), ("pt-BR", "help_pt")):
        name = f"help-native-{locale}-typed.txt"
        value = found[name]
        require(one(r"^INSTRUMENTATION_RESULT: locale=(.*)$", value) == locale,
                "native locale evidence mismatch")
        require(one(r"^INSTRUMENTATION_RESULT: state=(.*)$", value) == "typed",
                "native query state was not typed")
        for claim in ("editable", "focused", "canSetText", "hintMatches", "textMatches"):
            require(one(rf"^INSTRUMENTATION_RESULT: {claim}=(.*)$", value) == "true",
                    f"native claim absent or false: {claim}")
        hint = one(r"^INSTRUMENTATION_RESULT: verifiedHint=(.+)$", value)
        require(digest_label(hint) == policy[policy_key], "native help hint digest differs")
        require(one(r"^INSTRUMENTATION_CODE: (-?\d+)$", value) == "-1",
                "native probe did not complete")
    require(found["probe-removed.txt"].strip() == "Probe absent", "probe cleanup not observed")


def check_schedule(schedule, manual_ids):
    require(isinstance(schedule, list) and all(isinstance(row, dict) for row in schedule),
            "schedule must be a list of action objects")
    ids = [row.get("family") for row in schedule]
    require(len(ids) == len(set(ids)) and set(ids) == manual_ids,
            "schedule must name every manual audit family exactly once")
    for row in schedule:
        require(set(row) == {"family", "session", "minutes", "locales", "mode", "next"},
                "unknown schedule fields")
        require(row["mode"] in {"offline", "native-offline", "isolated-control",
                                "policy-gated", "device-only"}, "unknown gate")
        require(isinstance(row["minutes"], int) and 1 <= row["minutes"] <= 30,
                "unbounded action")
        require(set(row["locales"]) == LOCALES and len(row["locales"]) == len(LOCALES)
                and isinstance(row["next"], str) and row["next"].strip(), "unaligned coverage")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--archive-sha256", required=True)
    p.add_argument("--source-commit", required=True)
    p.add_argument("--package-sha256", required=True)
    p.add_argument("--baseline-code", type=int, required=True)
    p.add_argument("--candidate-code", type=int, required=True)
    p.add_argument("--labels", type=Path, required=True)
    p.add_argument("--json", action="store_true", help="Emit scoped machine-readable observations")
    args = p.parse_args()
    try:
        require(SHA1.fullmatch(args.source_commit) is not None, "invalid source commit")
        require(all(SHA256.fullmatch(v) for v in (args.archive_sha256, args.package_sha256)),
                "invalid SHA-256 input")
        data = read_archive(args.archive, args.archive_sha256)
        policy = json.loads(args.labels.read_text())
        compare_upgrade(data, args.source_commit, args.package_sha256,
                        args.baseline_code, args.candidate_code)
        compare_ui(data, policy)
        compare_native(data, policy)
    except (ValueError, OSError, tarfile.TarError, ElementTree.ParseError) as error:
        p.exit(1, f"Scoped Android evidence not verified: {error}\n")
    if args.json:
        observations = (
            ("language-persistence", "upgrade with Spanish Library and settings route", "es", "android-ui"),
            ("backup-states", "synthetic exported backup retention only", "es", "android-package"),
            ("timeline-runtime-copy", "cold saved default title", "es", "android-ui"),
            ("timeline-runtime-copy", "cold saved default title and retained Spanish row", "pt-BR", "android-ui"),
            ("browse-assets", "two exact ordered cues", "pt-BR", "android-ui"),
            ("preparation-learning", "offline list title only", "pt-BR", "android-ui"),
            ("help-assets", "Start here", "pt-BR", "android-ui"),
            ("help-assets", "focused editable search with native hint and typed value", "es", "android-accessibility"),
            ("help-assets", "focused editable search with native hint and typed value", "pt-BR", "android-accessibility"),
            ("info-docs", "About title", "es", "android-ui"),
            ("info-docs", "About title", "pt-BR", "android-ui"),
        )
        print(json.dumps({
            "kind": "scoped-replay-not-release-evidence",
            "platform": "android",
            "source_commit": args.source_commit, "package_sha256": args.package_sha256,
            "archive_sha256": args.archive_sha256,
            "baseline_code": args.baseline_code, "candidate_code": args.candidate_code,
            "observations": [dict(family=f"manual::{f}", action=a, locale=l, layer=layer)
                             for f, a, l, layer in observations],
        }, indent=2))
    else:
        print("Android Preview evidence replay: exact upgrade identity and synthetic retention; "
              "installed ES/PT saved Timeline, PT Browse/Info, native ES/PT Help editable hint. "
              "Not live execution, not an approval, not an exhaustive audit receipt.")


if __name__ == "__main__":
    main()
