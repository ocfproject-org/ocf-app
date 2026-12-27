#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""One immutable, no-Store diagnostic for the held schema-2 listing harness.

This deliberately binds the public .329 product and the exact reviewed PR
helper commit. It does not admit any capture for App Store upload.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

REPOSITORY = "ocfproject-org/ocf-app"
WORKFLOW = ".github/workflows/apple-listing-schema2-proof.yml"
BASE = "a869346df03ab75449a3b5e51f2bf49dd48f9a40"
SOURCE = "754dafaf077607460b30ebfcf5ee31a6c7514d5b"
BUILD = "329"
CANDIDATE = "f7231714f05802a056202b0d13a3663d7ba29d4c"
PR = 548
HEAD_REF = "supervisor/apple-listing-explicit-language-witness-20261227"
SLOTS = ("mac", "iphone-large", "iphone-medium", "ipad-13")
LOCALES = ("en-US", "es-ES", "pt-BR", "fr-FR", "zh-Hans")
LANGUAGE_CHOICES = {
    "en-US": ("english", "en"), "es-ES": ("spanish", "es"),
    "pt-BR": ("brazilianPortuguese", "pt-BR"), "fr-FR": ("french", "fr"),
    "zh-Hans": ("simplifiedChinese", "zh-Hans"),
}
SCREENS = (
    "01-play", "02-browse", "03-quick-play", "04-library", "05-timeline",
    "06-journey", "07-custom-function", "08-settings",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def selected_slots(requested):
    require(requested == "all" or requested in SLOTS, "Invalid requested family")
    return list(SLOTS) if requested == "all" else [requested]


def check_context(env, phase):
    require(phase in ("stage", "native", "bind"), "Invalid diagnostic phase")
    exact = {
        "GITHUB_ACTIONS": "true",
        "GITHUB_REPOSITORY": REPOSITORY,
        "GITHUB_EVENT_NAME": "workflow_dispatch",
        "GITHUB_REF": "refs/heads/main",
        "GITHUB_REF_PROTECTED": "true",
        "GITHUB_WORKFLOW_REF": f"{REPOSITORY}/{WORKFLOW}@refs/heads/main",
        "RUNNER_OS": "Linux" if phase == "stage" else "macOS",
        "SOURCE": SOURCE,
        "BUILD": BUILD,
    }
    for key, value in exact.items():
        require(env.get(key) == value, f"Unexpected {key}")
    control = env.get("GITHUB_SHA", "")
    require(re.fullmatch(r"[a-f0-9]{40}", control) is not None
            and env.get("GITHUB_WORKFLOW_SHA") == control, "Unexpected workflow SHA")
    slots = selected_slots(env.get("SLOT_REQUEST"))
    if phase != "stage":
        require(env.get("SLOT") in slots, "Native family not requested")
    return control, slots


def check_pr(record):
    require(record.get("number") == PR and record.get("state") == "open"
            and record.get("merged") is False, "Exact held PR must remain open")
    head, base = record.get("head", {}), record.get("base", {})
    require(head.get("sha") == CANDIDATE and head.get("ref") == HEAD_REF
            and (head.get("repo") or {}).get("full_name") == REPOSITORY
            and base.get("ref") == "main"
            and (base.get("repo") or {}).get("full_name") == REPOSITORY,
            "Unexpected diagnostic helper PR identity")


def git(root, *args):
    return subprocess.run(["git", "-C", str(root), *args], check=True,
                          capture_output=True, text=True).stdout.strip()


def check_checkout(root, control, candidate=False):
    require(git(root, "rev-parse", "HEAD") == (CANDIDATE if candidate else control),
            "Unexpected exact checkout")
    git(root, "merge-base", "--is-ancestor", BASE, control)
    git(root, "merge-base", "--is-ancestor", SOURCE, control)
    if candidate:
        git(root, "merge-base", "--is-ancestor", BASE, CANDIDATE)
        git(root, "merge-base", "--is-ancestor", SOURCE, CANDIDATE)


def expected_names():
    return [
        f"{i:03}-{locale}-{screen}"
        for i, (locale, screen) in enumerate(
            ((loc, scr) for loc in LOCALES for scr in SCREENS), 1)
    ]


def sha(data):
    return hashlib.sha256(data).hexdigest()


def expected_witness(locale, screen):
    choice, tag = LANGUAGE_CHOICES[locale]
    return {
        **dict.fromkeys(("expected_choice", "initial_persisted_choice",
                         "initial_selected_choice", "persisted_choice",
                         "selected_choice"), choice),
        **dict.fromkeys(("initial_locale", "observed_locale", "route_locale"), tag),
        **dict.fromkeys(("initial_language_error", "initial_language_read_failed",
                         "language_error", "language_read_failed",
                         "language_warning_visible", "modal_visible"), False),
        "settings_selection": choice if screen == "08-settings" else None,
    }


def check_witnesses(captures):
    require(isinstance(captures, list)
            and all(isinstance(row, dict) for row in captures)
            and [row.get("name") for row in captures] == expected_names(),
            "Native schema-2 sequence incomplete")
    for row, (locale, screen) in zip(
            captures, ((loc, scr) for loc in LOCALES for scr in SCREENS)):
        expected = expected_witness(locale, screen)
        witness = row.get("language_witness")
        require(row.get("locale") == locale and row.get("screen") == screen
                and isinstance(witness, dict) and witness.keys() == expected.keys()
                and all(type(witness[key]) is type(value) and witness[key] == value
                        for key, value in expected.items()),
                "Native explicit language witness incomplete or mismatched")


def check_output_files(result, captures):
    for row in captures:
        for directory, extension, field in (
                ("original", "png", "native_sha256"),
                ("review-jpeg", "jpg", "review_jpeg_sha256")):
            item = result / directory / f"{row['name']}.{extension}"
            require(item.is_file() and not item.is_symlink()
                    and sha(item.read_bytes()) == row.get(field),
                    "Native capture file digest mismatch")


def bind_receipts(receipt_bytes, driver_bytes, control, slot):
    receipt, driver = json.loads(receipt_bytes), json.loads(driver_bytes)
    exact = {
        "schema": 2, "language_witness_version": 1,
        "review_only": True, "store_upload_allowed": False,
        "human_visual_review_pending": True, "source": SOURCE,
        "control": control, "build": int(BUILD), "slot": slot,
        "capture_complete": True, "initial_language_witness_count": 5,
        "explicit_language_witness_count": 40,
        "driver_receipt_sha256": sha(driver_bytes),
    }
    for key, value in exact.items():
        # Require the exact JSON type too (Python considers True == 1).
        require(type(receipt.get(key)) is type(value) and receipt[key] == value,
                f"Native receipt does not prove {key}")
    require(receipt.get("rejected") == [], "Native captures were rejected")
    check_witnesses(receipt.get("captures"))
    require(driver.get("reviewOnly") is True
            and driver.get("productionLocaleMarkerVerified") is True
            and type(driver.get("nativeCaptureCount")) is int
            and driver["nativeCaptureCount"] == 40
            and type(driver.get("initialLanguageWitnessCount")) is int
            and driver["initialLanguageWitnessCount"] == 5
            and type(driver.get("explicitLanguageWitnessCount")) is int
            and driver["explicitLanguageWitnessCount"] == 40,
            "Native driver proof incomplete")
    return {
        "schema": 1, "diagnostic_only": True, "store_upload_allowed": False,
        "human_visual_review_pending": True, "workflow_control": control,
        "helper_commit": CANDIDATE, "helper_pr": PR,
        "source": SOURCE, "build": int(BUILD), "slot": slot,
        "native_receipt_sha256": sha(receipt_bytes),
        "driver_receipt_sha256": sha(driver_bytes),
        "capture_count": 40, "initial_language_witness_count": 5,
        "explicit_language_witness_count": 40,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("phase", choices=("stage", "native", "bind"))
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--candidate-root", type=Path)
    parser.add_argument("--pr-json", type=Path)
    parser.add_argument("--result", type=Path)
    args = parser.parse_args()
    control, slots = check_context(os.environ, args.phase)
    check_checkout(args.root, control)
    if args.phase == "stage":
        check_pr(json.loads(args.pr_json.read_text()))
        with Path(os.environ["GITHUB_OUTPUT"]).open("a") as output:
            output.write("slots=" + json.dumps(slots, separators=(",", ":")) + "\n")
    else:
        check_checkout(args.candidate_root, control, candidate=True)
        if args.phase == "bind":
            receipt = args.result / "receipt.json"
            driver = args.result / "driver-receipt.json"
            require(all(item.is_file() and not item.is_symlink()
                        for item in (receipt, driver)), "Missing native receipts")
            receipt_bytes = receipt.read_bytes()
            binding = bind_receipts(receipt_bytes, driver.read_bytes(),
                                    control, os.environ["SLOT"])
            check_output_files(args.result, json.loads(receipt_bytes)["captures"])
            # Do not alter the capture receipt, falsify GITHUB_SHA, or overwrite
            # a preexisting binding; these remain review-only diagnostic bytes.
            with (args.result / "schema2-diagnostic-binding.json").open("x") as output:
                json.dump(binding, output, indent=2)
                output.write("\n")
    print(f"Approved no-Store diagnostic {args.phase}: helper {CANDIDATE}")


if __name__ == "__main__":
    main()
