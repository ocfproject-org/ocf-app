#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Freeze reviewed staged input for the Linux rehearsal; never install or publish."""
from __future__ import annotations

import argparse
import gzip
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import tarfile
from tempfile import TemporaryDirectory

from portable_locale_admission import (
    HEX40, HEX64, LOCALES, confined_file, file_digest, hash_bytes, read_json,
    read_plan, required_assets, require, verify_assets, verify_registry,
)

HERE = Path(__file__).resolve().parent
POLICY = "lib/l10n/portable_locale_admission.dart"
REGISTRY = "tool/private-locale-registry.json"
LINUX = {"platform": "linux", "architecture": "x64", "channel": "linux-direct"}
# Reuse the same bounded extractor and English/lock checks used by hosted CI.
REHEARSAL = runpy.run_path(str(HERE / "prepare-linux-portable-rehearsal.py"))
DEFAULT = "  runApp(const OcfPreview());\n  startLinuxStallPulse();"
IMPORT = "import 'private_locale_preview_gate.dart';"
OLD_AVAILABILITY = ("const privateProvisionalLocalesAvailable = "
                    "bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES');")
OLD = """  if (const bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES')) {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(resolvePrivateLocalePreview(enabled: true).then((preview) {
      if (preview.loader == null) {
        runApp(PrivateLocalePreviewUnavailable(
          onContinueInEnglish: () => runApp(const OcfPreview()),
        ));
      } else {
        runApp(OcfPreview(
          languageChoices: preview.choices,
          personalDraftLoader: preview.loader,
        ));
      }
      startLinuxStallPulse();
    }));
    return;
  }
""" + DEFAULT
NEW = """  if (Platform.isLinux &&
      const String.fromEnvironment('OCF_PORTABLE_LOCALE_RECEIPT_SHA256') != '') {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(_runPortableLinuxPreview());
    return;
  }
""" + DEFAULT + """
}

Future<void> _runPortableLinuxPreview() async {
  const trace = bool.fromEnvironment('OCF_HOSTED_PORTABLE_LOCALE_TRACE');
  if (trace) {
    final preferred = PlatformDispatcher.instance.locales
        .map((locale) => locale.toLanguageTag()).join(',');
    stdout.writeln('Portable Linux preferred locale tags: $preferred');
  }
  try {
    final admission = await readPortableLocaleAdmission();
    if (trace) stdout.writeln('Portable Linux receipt admitted: ${admission != null}');
    if (admission != null && admission.target.channel == 'linux-direct') {
      setVerifiedPortableProvisionalLocales(true);
      final preview = await resolvePrivateLocalePreview(enabled: true);
      if (trace) stdout.writeln(
        'Portable Linux canonical catalogs admitted: ${preview.loader != null}',
      );
      if (preview.loader != null) {
        runApp(OcfPreview(
          languageChoices: admission.choices,
          personalDraftLoader: preview.loader,
        ));
        startLinuxStallPulse();
        return;
      }
    }
  } catch (_) {
    if (trace) stdout.writeln('Portable Linux admission threw before startup');
    // Missing or altered assets never expand the ordinary choices.
  }
  setVerifiedPortableProvisionalLocales(false);
""" + DEFAULT
NEW_AVAILABILITY = """bool _portableLocaleVerified = false;
bool get privateProvisionalLocalesAvailable => _portableLocaleVerified;
void setVerifiedPortableProvisionalLocales(bool verified) {
  _portableLocaleVerified = verified;
}"""


def once(source, old, new):
    require(source.count(old) == 1, "Unexpected staged launcher or registry shape")
    return source.replace(old, new, 1)


def launcher(main, registry, runtime_sha, content_app_sha):
    require("OCF_ANDROID_LOCALE_CANARY" not in main + registry,
            "Android canary activation is not a Linux input")
    main = once(main, IMPORT, IMPORT +
                "\nimport 'l10n/portable_locale_admission.dart';"
                "\nimport 'private_locale_registry.dart'"
                " show setVerifiedPortableProvisionalLocales;")
    main = once(main, OLD, NEW)
    registry = once(registry, OLD_AVAILABILITY, NEW_AVAILABILITY)
    # Morning Cue payloads attest to their source App, not the current
    # launcher's Git revision. Keep both pins separate and exact.
    require(HEX40.fullmatch(content_app_sha)
            and registry.count(f"const privateAppRevision = '{content_app_sha}';") == 1,
            "Generated Dart registry does not match canonical content provenance")
    require(registry.count(f"const portableRuntimeSourceRevision = '{runtime_sha}';") == 1,
            "Generated Dart registry must already name the exact reviewed runtime")
    require("OCF_PRIVATE_PROVISIONAL_LOCALES" not in main + registry,
            "Generic provisional switch remains active")
    return main, registry


def pack(stage, output):
    with output.open("xb") as raw:
        with gzip.GzipFile(filename="", fileobj=raw, mode="wb", mtime=0) as zipped:
            with tarfile.open(fileobj=zipped, mode="w") as archive:
                for p in sorted(p for p in stage.rglob("*") if p.is_file()):
                    member = tarfile.TarInfo(p.relative_to(stage).as_posix())
                    member.size = p.stat().st_size
                    member.mode = 0o755 if p.stat().st_mode & 0o111 else 0o644
                    with p.open("rb") as source:
                        archive.addfile(member, source)


def freeze_stage(stage, ordinary, args):
    REHEARSAL["verify_ordinary_catalog"](stage, ordinary)
    require(not any((stage / p).exists() for p in
                    ("assets/locale-canary", "assets/locale-release",
                     "lib/android_locale_canary.dart", POLICY)),
            "Input contains another admission helper or platform receipt")
    for path in ("lib/timeline.dart", "lib/timeline_page.dart", "lib/l10n/app_en.arb", REGISTRY):
        require(confined_file(ordinary, path).read_bytes() ==
                confined_file(stage, path).read_bytes(),
                f"Staging changed exact runtime input: {path}")
    registry = confined_file(stage, REGISTRY)
    main, dart = (confined_file(stage, p) for p in
                  ("lib/main.dart", "lib/private_locale_registry.dart"))
    content = read_json(registry.read_bytes())
    rewritten_main, rewritten_dart = launcher(
        main.read_text(), dart.read_text(), args.runtime_sha, content["app_revision"],
    )
    plan = {
        "schema": 1, "status": "provisional", "target": LINUX,
        "version": args.version, "locales": list(LOCALES),
        "revisions": {"app": args.runtime_sha,
                      "core": content["core_revision"],
                      "audio": args.audio_sha, "website": args.website_sha},
        "registry_sha256": file_digest(registry), "inventory_sha256": args.inventory_sha256,
        "assets": {name: file_digest(confined_file(stage, name))
                   for name in sorted(required_assets())},
    }
    manifest = confined_file(stage, "pubspec.yaml").read_text()
    for name in plan["assets"]:
        require(manifest.count(f"    - {name}\n") == 1,
                f"Missing or duplicate staged Flutter asset: {name}")
    verify_registry(plan, registry)
    verify_assets(plan, stage)
    main.write_text(rewritten_main, encoding="utf-8")
    dart.write_text(rewritten_dart, encoding="utf-8")
    with (stage / POLICY).open("xb") as guard:
        guard.write((HERE.parent / POLICY).read_bytes())
    return (json.dumps(plan, sort_keys=True, ensure_ascii=False, indent=2) + "\n").encode()


def freeze(args):
    require(HEX40.fullmatch(args.runtime_sha), "An exact App commit is required")
    require(HEX64.fullmatch(args.input_sha256), "An independently reviewed input digest is required")
    require(args.output.is_dir() and not any(args.output.iterdir()), "Use an empty output directory")
    with TemporaryDirectory(prefix="ocf-linux-freeze.") as scratch:
        root = Path(scratch)
        ordinary, stage = root / "ordinary", root / "stage"
        ordinary.mkdir()
        stage.mkdir()
        git = ["git", "-C", str(args.repository)]
        resolved = subprocess.check_output(
            [*git, "rev-parse", "--verify", args.runtime_sha + "^{commit}"], text=True,
        ).strip()
        require(resolved == args.runtime_sha, "App source does not match reviewed commit")
        ordinary_archive = root / "ordinary.tar.gz"
        with ordinary_archive.open("xb") as stream:
            subprocess.run([*git, "archive", "--format=tar.gz", resolved], stdout=stream, check=True)
        extract = REHEARSAL["checked_extract"]
        extract(ordinary_archive, file_digest(ordinary_archive), ordinary)
        extract(args.input, args.input_sha256, stage)
        plan_raw = freeze_stage(stage, ordinary, args)
        plan, archive = root / "locale-plan.json", root / "staged-source.tar.gz"
        plan.write_bytes(plan_raw)
        plan_sha = hash_bytes(plan_raw)
        read_plan(plan, plan_sha)
        pack(stage, archive)
        for p in (archive, plan):
            with p.open("rb") as source, (args.output / p.name).open("xb") as output:
                shutil.copyfileobj(source, output)
        print(json.dumps({"runtime_sha": resolved, "input_sha256": args.input_sha256,
                          "archive_sha256": file_digest(archive), "plan_sha256": plan_sha}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("repository", "input", "output"):
        parser.add_argument("--" + key, required=True, type=Path)
    for key in ("runtime-sha", "input-sha256", "inventory-sha256",
                "audio-sha", "website-sha", "version"):
        parser.add_argument("--" + key, required=True)
    try:
        freeze(parser.parse_args())
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError, tarfile.TarError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
