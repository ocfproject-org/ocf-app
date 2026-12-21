#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare a verified, isolated Windows portable locale tree; never publish."""

import argparse
import json
import re
import shutil
import stat
import subprocess
from pathlib import Path

from portable_locale_admission import (
    ENGLISH, HEX40, HEX64, RECEIPT, candidate_receipt, confined_file,
    file_digest, hash_bytes, read_json, read_plan, require, verify_assets, verify_registry,
)
from windows_portable_locale_probe import TARGET

REGISTRY = "tool/private-locale-registry.json"
POLICY = "lib/l10n/portable_locale_admission.dart"
BUNDLER = "packaging/build-windows-preview.ps1"
EXACT_TIMELINE = "328cb95d48cec20ff4501b7e4db325f546269698"
PRESERVE = {
    *(ENGLISH - {"CHANGELOG.md"}), "lib/l10n/app_en.arb", "lib/timeline.dart",
    "lib/timeline_page.dart", "pubspec.lock", REGISTRY, BUNDLER,
}
IMPORT = "import 'private_locale_preview_gate.dart';"
DEFAULT = "  runApp(const OcfPreview());\n  startLinuxStallPulse();"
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
NEW = """  if (Platform.isWindows &&
      !const bool.fromEnvironment('OCF_STORE_BUILD') &&
      const String.fromEnvironment('OCF_PORTABLE_LOCALE_RECEIPT_SHA256') != '') {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(_runPortableWindowsPreview());
    return;
  }
""" + DEFAULT + """
}

Future<void> _runPortableWindowsPreview() async {
  try {
    final admission = await readPortableLocaleAdmission();
    if (admission != null && admission.target.channel == 'windows-direct') {
      setVerifiedPortableProvisionalLocales(true);
      final preview = await resolvePrivateLocalePreview(enabled: true);
      if (preview.loader != null) {
        runApp(OcfPreview(
          languageChoices: admission.choices,
          personalDraftLoader: preview.loader,
        ));
        return;
      }
    }
  } catch (_) {
    // An incomplete Windows candidate must use the ordinary English choices.
  }
  setVerifiedPortableProvisionalLocales(false);
  runApp(const OcfPreview());"""
OLD_FLAG = ("const privateProvisionalLocalesAvailable = "
            "bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES');")
NEW_FLAG = """bool _portableLocaleVerified = false;
bool get privateProvisionalLocalesAvailable => _portableLocaleVerified;
void setVerifiedPortableProvisionalLocales(bool verified) {
  _portableLocaleVerified = verified;
}"""
VERSION_LINE = re.compile(r"^version: \S+\+([1-9][0-9]{0,4})$", re.MULTILINE)


def once(source, old, new):
    require(source.count(old) == 1, "Staging anchor changed or duplicated")
    return source.replace(old, new, 1)


def launcher(main, registry, runtime_sha, content_sha):
    require(HEX40.fullmatch(runtime_sha) and HEX40.fullmatch(content_sha),
            "Content and runtime pins must be exact commits")
    require("OCF_ANDROID_LOCALE_CANARY" not in main + registry
            and "OCF_PORTABLE_LOCALE_RECEIPT_SHA256" not in main + registry,
            "Do not stack platform activation adapters")
    main = once(main, IMPORT, IMPORT +
                "\nimport 'l10n/portable_locale_admission.dart';"
                "\nimport 'private_locale_registry.dart'"
                " show setVerifiedPortableProvisionalLocales;")
    main = once(main, OLD, NEW)
    registry = once(registry, OLD_FLAG, NEW_FLAG)
    content = f"const privateAppRevision = '{content_sha}';"
    require("portableRuntimeSourceRevision" not in registry,
            "Replay canonical projection, not a platform-mutated registry")
    registry = once(registry, content, content +
                    f"\nconst portableRuntimeSourceRevision = '{runtime_sha}';")
    require("OCF_PRIVATE_PROVISIONAL_LOCALES" not in main + registry,
            "Generic provisional override remains")
    return main, registry


def projection_files(root):
    require(root.is_dir() and not root.is_symlink(), "Use a projected source directory")
    result = []
    for path in root.rglob("*"):
        info = path.lstat()
        relative = path.relative_to(root).as_posix()
        require(not path.is_symlink() and not getattr(info, "st_file_attributes", 0) & 0x400,
                f"Source cannot include linked paths: {relative}")
        require(".git" not in path.relative_to(root).parts and not any(
            name in path.relative_to(root).parts for name in (".dart_tool", "__pycache__")),
            f"Use a clean source projection, not a checkout/cache: {relative}")
        if stat.S_ISREG(info.st_mode):
            result.append((relative, path))
        else:
            require(stat.S_ISDIR(info.st_mode), f"Not a regular source path: {relative}")
    return sorted(result)


def projection_digest(files):
    rows = [(name, file_digest(path)) for name, path in files]
    return hash_bytes(json.dumps(rows, ensure_ascii=False, separators=(",", ":")).encode())


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args])


def exact_runtime(repo, main, runtime):
    require(HEX40.fullmatch(main) and HEX40.fullmatch(runtime),
            "Provide independently pinned true main and runtime commits")
    for ancestor in (main, EXACT_TIMELINE):
        rc = subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor",
                             ancestor, runtime], check=False).returncode
        require(rc == 0, "Runtime must descend from true main and exact #273")
    for path in ("lib/timeline.dart", "lib/timeline_page.dart"):
        require(git(repo, "show", f"{runtime}:{path}") ==
                git(repo, "show", f"{EXACT_TIMELINE}:{path}"),
                f"Runtime no longer has the reviewed #273 timeline: {path}")
    require(git(repo, "rev-parse", "--verify", runtime + "^{commit}").decode().strip() == runtime,
            "Runtime commit did not resolve exactly")
    epoch = git(repo, "show", "-s", "--format=%ct", runtime).decode().strip()
    require(epoch.isdecimal(), "Invalid Git source date")
    return epoch


def bundler(source, receipt_sha, runtime, version, epoch):
    source = once(source, "$source = (& git rev-parse HEAD)",
                  f"$source = '{runtime}'")
    source = once(source, "$epoch = (& git show -s --format=%ct $source)",
                  f"$epoch = '{epoch}'")
    source = once(source, "$LASTEXITCODE -ne 0 -or $source -cnotmatch",
                  "$source -cnotmatch")
    source = once(source, "$LASTEXITCODE -ne 0 -or $epoch -notmatch",
                  "$epoch -notmatch")
    # Without PlannedVersion/PreviousSource the reviewed CHANGELOG is retained.
    source = once(source, '    $versionLine = $PlannedVersion',
                  "    if ($PlannedVersion -or $PreviousSource) {\n"
                  "        throw 'Use the independently reviewed bundled changelog.'\n"
                  "    }\n    $versionLine = $PlannedVersion")
    arg = '"--dart-define=OCF_APP_BUILD_DATE_UTC=$utcDate"'
    return once(source, arg, arg +
                f' "--dart-define=OCF_PORTABLE_LOCALE_RECEIPT_SHA256={receipt_sha}"'
                f' "--dart-define=OCF_PORTABLE_LOCALE_APP_COMMIT={runtime}"'
                f' "--dart-define=OCF_PORTABLE_LOCALE_VERSION={version}"')


def stage(args):
    require(not args.output.exists() and
            not args.output.resolve().is_relative_to(args.projection.resolve()),
            "Use a new output directory outside the immutable projection")
    plan = read_plan(args.plan, args.plan_sha256)
    require(plan["target"] == TARGET, "Only Windows x64 direct candidates are allowed")
    runtime = plan["revisions"]["app"]
    epoch = exact_runtime(args.repository, args.true_main, runtime)
    files = projection_files(args.projection)
    require(HEX64.fullmatch(args.projection_sha256)
            and projection_digest(files) == args.projection_sha256,
            "Projection does not match independently reviewed bytes")
    registry = confined_file(args.projection, REGISTRY)
    verify_registry(plan, registry)
    verify_assets(plan, args.projection)
    for path in sorted(PRESERVE):
        require(confined_file(args.projection, path).read_bytes() ==
                git(args.repository, "show", f"{runtime}:{path}"),
                f"Canonical runtime source changed: {path}")
    require(not any((args.projection / name).exists() for name in
                    (POLICY, "assets/locale-release", "assets/locale-canary",
                     "lib/android_locale_canary.dart")),
            "Projection already contains platform-specific admission")
    main = confined_file(args.projection, "lib/main.dart").read_text(encoding="utf-8")
    dart = confined_file(args.projection, "lib/private_locale_registry.dart").read_text(encoding="utf-8")
    origin = read_json(registry.read_bytes())["app_revision"]
    main, dart = launcher(main, dart, runtime, origin)
    manifest = confined_file(args.projection, "pubspec.yaml").read_text(encoding="utf-8")
    for path in plan["assets"]:
        require(manifest.count(f"    - {path}\n") == 1,
                f"Expected exactly one declaration in staged pubspec: {path}")
    old_version = VERSION_LINE.findall(manifest)
    require(len(old_version) == 1, "Expected one unambiguous pubspec build version")
    require(1 <= args.build <= 65535, "Windows numeric build must fit PE version field")
    manifest = VERSION_LINE.sub(f"version: {plan['version']}+{args.build}", manifest)
    manifest = once(manifest, "    - CHANGELOG.md\n",
                    "    - CHANGELOG.md\n" + f"    - {RECEIPT}\n")
    receipt = candidate_receipt(plan, args.plan_sha256)
    receipt_sha = hash_bytes(receipt)
    updated_bundler = bundler(confined_file(args.projection, BUNDLER).read_text(encoding="utf-8"),
                              receipt_sha, runtime, plan["version"], epoch)
    policy = confined_file(Path(__file__).resolve().parents[1], POLICY).read_bytes()
    args.output.mkdir()
    try:
        for relative, original in files:
            out = args.output / relative
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(original, out)
        require(projection_digest(projection_files(args.output)) == args.projection_sha256,
                "Projection changed while staging")
        updates = {"lib/main.dart": main, "lib/private_locale_registry.dart": dart,
                   "pubspec.yaml": manifest, BUNDLER: updated_bundler}
        for relative, value in updates.items():
            (args.output / relative).write_bytes(value.encode())
        (args.output / POLICY).write_bytes(policy)
        (args.output / RECEIPT).parent.mkdir(parents=True)
        (args.output / RECEIPT).write_bytes(receipt)
    except BaseException:
        shutil.rmtree(args.output)
        raise
    return {"status": "staged-source-only", "runtime_app_commit": runtime,
            "canonical_content_app_commit": origin, "receipt_sha256": receipt_sha,
            "version": plan["version"], "build": args.build}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("repository", "projection", "plan", "output"):
        parser.add_argument(f"--{key}", type=Path, required=True)
    for key in ("projection-sha256", "plan-sha256", "true-main"):
        parser.add_argument(f"--{key}", required=True)
    parser.add_argument("--build", required=True, type=int)
    try:
        print(json.dumps(stage(parser.parse_args()), sort_keys=True))
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"Windows staging failed: {exc}\n")


if __name__ == "__main__":
    main()
