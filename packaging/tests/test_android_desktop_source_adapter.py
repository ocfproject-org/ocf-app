"""Deterministic fixture for desktop staging; no native build or download."""
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import runpy
import sys
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location(
    "ordinary_desktop", Path(__file__).parents[1] / "with-ordinary-desktop-source.py"
)
ADAPTER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ADAPTER)


class OrdinaryDesktopSourceTest(unittest.TestCase):
    def test_isolated_exact_receipt_and_frozen_notes_and_cleanup(self):
        with tempfile.TemporaryDirectory() as directory:
            outer = Path(directory)
            repo = outer / "repo"
            repo.mkdir()

            def git(*args):
                return subprocess.check_output(["git", "-C", str(repo), *args])

            git("init", "-q")
            (repo / "CHANGELOG.md").write_bytes(b"original\n")
            (repo / "canonical.txt").write_bytes(b"one\ntwo\n")
            git("add", ".")
            git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                "commit", "-qm", "fixture")
            source = git("rev-parse", "HEAD").decode().strip()
            git("config", "core.autocrlf", "true")
            notes = outer / "frozen.md"
            notes.write_bytes(b"frozen")
            sha = hashlib.sha256(b"frozen").hexdigest()
            channel = "github-linux-deb"
            version = "0.1.0-alpha.248"
            args = (repo, outer, source, channel, version, 248, notes, sha)
            run = subprocess.run
            calls = []

            def dispatch(argv, **kwargs):
                if argv[0] == "git":
                    return run(argv, **kwargs)
                calls.append(argv)
                if len(calls) == 1:
                    Path(argv[-1]).mkdir()
                elif len(calls) == 2:
                    self.assertEqual(argv[-8:], [
                        "--channel", channel, "--app-revision", source,
                        "--version-name", version, "--version-code", "248",
                    ])
                    fixture = Path(argv[2]) / "fixture-receipt"
                    fixture.write_text(source, encoding="utf-8")
                else:
                    self.assertEqual(len(calls), 3)
                    self.assertEqual(Path(argv[1]).name, "stage-localized-release-notes.py")
                    self.assertEqual(argv[2], "stage")
                    self.assertEqual(Path(argv[3], "CHANGELOG.md").read_bytes(), b"frozen")
                    self.assertEqual(argv[4:], [version, sha])

            with self.assertRaisesRegex(ValueError, "exact source"):
                with ADAPTER.staged_source(repo, outer, "0" * 40, *args[3:]):
                    self.fail()
            (repo / "untracked").touch()
            with self.assertRaisesRegex(ValueError, "clean"):
                with ADAPTER.staged_source(*args):
                    self.fail()
            (repo / "untracked").unlink()
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                with ADAPTER.staged_source(*args[:-1], "0" * 64):
                    self.fail()
            with patch.object(ADAPTER.subprocess, "run", side_effect=dispatch):
                with self.assertRaisesRegex(RuntimeError, "fixture teardown"):
                    with ADAPTER.staged_source(*args) as (staged, env):
                        self.assertEqual((staged / "CHANGELOG.md").read_bytes(), b"frozen")
                        self.assertEqual((staged / "canonical.txt").read_bytes(), b"one\ntwo\n")
                        self.assertEqual((staged / "fixture-receipt").read_text(), source)
                        self.assertEqual(env["OCF_DESKTOP_LOCALE_REVISION"], source)
                        self.assertEqual(env["OCF_FROZEN_CHANGELOG_SHA256"], sha)
                        self.assertEqual(env["OCF_LINUX_PREVIEW_VERSION"], version + "+248")
                        self.assertFalse((staged / ".git").exists())
                        raise RuntimeError("fixture teardown")
            self.assertFalse(staged.exists())
            self.assertEqual((repo / "CHANGELOG.md").read_bytes(), b"original\n")
            self.assertEqual(git("status", "--porcelain"), b"")

    def test_windows_native_probe_relative_files_do_not_poison_exact_staging(self):
        probe = runpy.run_path(str(Path(SPEC.origin).with_name("isolated-windows-native-sources-proof.py")))
        with tempfile.TemporaryDirectory() as directory:
            outer = Path(directory)
            repo = outer / "repo"
            repo.mkdir()
            def git(*args):
                return subprocess.check_output(["git", "-C", str(repo), *args])
            git("init", "-q")
            (repo / "CHANGELOG.md").write_bytes(b"original\n")
            git("add", ".")
            git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                "commit", "-qm", "fixture")
            source = git("rev-parse", "HEAD").decode().strip()
            notes = outer / "frozen.md"
            notes.write_bytes(b"frozen")
            sha = hashlib.sha256(b"frozen").hexdigest()
            args = (repo, outer, source, "github-windows-preview", "0.1.0-alpha.389", 389, notes, sha)
            # Reproduce the actual guard failure with a synthetic relative SDK
            # file, without assuming the unlogged .389 filename or contents.
            keyboard = [sys.executable, "-c", "from pathlib import Path; Path('keyboard.tmp').touch()"]
            native = [sys.executable, "-c", "from pathlib import Path; assert Path('keyboard.tmp').is_file(); Path('sdk.tmp').touch(); print('synthetic proof')"]
            subprocess.run(keyboard, cwd=repo, check=True)
            subprocess.run(native, cwd=repo, check=True)
            with self.assertRaisesRegex(ValueError, "clean and at exact source.*sdk.tmp"):
                with ADAPTER.staged_source(*args):
                    self.fail()
            (repo / "keyboard.tmp").unlink()
            (repo / "sdk.tmp").unlink()
            receipt = outer / "native-runtime-proof.json"
            probe["isolated_probes"](repo, outer, source, keyboard, native, receipt)
            self.assertEqual(receipt.read_text().strip(), "synthetic proof")
            self.assertEqual(git("status", "--porcelain"), b"")
            self.assertFalse(list(outer.glob("native-proof-*")))
            # The actual staging context now admits the clean source: retain
            # its real Git archive/extraction, stub only network projectors.
            run = subprocess.run
            calls = []
            def dispatch(argv, **kwargs):
                if argv[0] == "git":
                    return run(argv, **kwargs)
                calls.append(argv)
                if len(calls) == 1:
                    Path(argv[-1]).mkdir()
                elif len(calls) == 2:
                    self.assertEqual(argv[-8:], ["--channel", "github-windows-preview", "--app-revision", source,
                                                  "--version-name", "0.1.0-alpha.389", "--version-code", "389"])
                else:
                    self.assertEqual(len(calls), 3)
            with patch.object(ADAPTER.subprocess, "run", side_effect=dispatch):
                with ADAPTER.staged_source(*args) as (staged, env):
                    self.assertEqual((staged / "CHANGELOG.md").read_bytes(), b"frozen")
                    self.assertFalse((staged / "sdk.tmp").exists())
                    self.assertEqual(env["OCF_DESKTOP_LOCALE_REVISION"], source)
            self.assertEqual(git("status", "--porcelain"), b"")
            self.assertEqual(len(calls), 3)
            # Failed probes cannot write a positive receipt or suppress a
            # tracked source change. Do not clean the test's Git checkout.
            bad = [sys.executable, "-c", "from pathlib import Path; import sys; Path('keyboard.tmp').touch(); Path(sys.argv[1]).write_text('modified')", str(repo / "CHANGELOG.md")]
            failed_receipt = outer / "failed.json"
            with self.assertRaisesRegex(ValueError, "after native qualification.*CHANGELOG.md"):
                probe["isolated_probes"](repo, outer, source, bad, native, failed_receipt)
            self.assertFalse(failed_receipt.exists())
            self.assertEqual((repo / "CHANGELOG.md").read_text(), "modified")
            with self.assertRaisesRegex(ValueError, "before native qualification.*CHANGELOG.md"):
                probe["isolated_probes"](repo, outer, source, keyboard, native, failed_receipt)
            self.assertFalse(failed_receipt.exists())

    def test_linux_staged_flags_fail_before_invoking_flutter(self):
        import os
        import shutil

        if not all(shutil.which(tool) for tool in ("bash", "realpath", "sed")):
            self.skipTest("Linux packaging shell utilities unavailable")
        builder = SPEC.origin.replace(
            "with-ordinary-desktop-source.py", "build-linux-preview.sh"
        )
        env = {
            **os.environ,
            "FLUTTER": "must-not-run",
            "OCF_LINUX_PREVIEW_VERSION": "0.1.0-alpha.248+248",
            "OCF_LINUX_EXPERIMENTAL_VISUAL_SOURCES": "0",
            "OCF_DESKTOP_LOCALE_PAYLOAD": "1",
        }
        for flags, expected in [
            ([], "Locale-marked build requires --staged-locale-source."),
            (["--unknown"], "Unknown Linux preview build option."),
            (["--staged-locale-source"], None),
        ]:
            with self.subTest(flags=flags):
                result = subprocess.run(
                    ["bash", builder, "unused.deb", *flags],
                    env={**env, "OCF_DESKTOP_LOCALE_REVISION": "invalid"},
                    capture_output=True, text=True, timeout=10,
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn("must-not-run", result.stderr)
                if expected:
                    self.assertIn(expected, result.stderr)

    def test_windows_builder_is_one_complete_script(self):
        builder = Path(SPEC.origin).with_name("build-windows-preview.ps1")
        source = builder.read_text(encoding="utf-8")
        # Detect duplicated or truncated script bodies even without PowerShell.
        for sentinel in (
            "[CmdletBinding()]",
            "$versionOutput = & flutter",
            "$source = (& git rev-parse HEAD)",
            "& flutter build windows",
            "Pop-Location",
            "Invalid staged desktop release identity or frozen history.",
        ):
            self.assertEqual(source.count(sentinel), 1, sentinel)
        self.assertIn("'^[a-f0-9]{40}$'", source)
        self.assertIn("'^[a-f0-9]{64}$'", source)

    def test_windows_builder_powershell_parser(self):
        import os
        import shutil

        builder = Path(SPEC.origin).with_name("build-windows-preview.ps1")
        shell = shutil.which("pwsh")
        if not shell:
            self.skipTest("PowerShell parser unavailable; use native Windows rehearsal")
        result = subprocess.run(
            [shell, "-NoProfile", "-NonInteractive", "-Command",
             "$tokens = $null; $errors = $null; "
             "[System.Management.Automation.Language.Parser]::ParseFile("
             "$env:OCF_TEST_WINDOWS_BUILDER, [ref]$tokens, [ref]$errors) | Out-Null; "
             "if ($errors.Count) { $errors | Out-String | Write-Error; exit 1 }"],
            env={**os.environ, "OCF_TEST_WINDOWS_BUILDER": str(builder.resolve())},
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_desktop_rehearsal_is_read_only_and_exact_branch(self):
        repo = Path(SPEC.origin).parents[1]
        workflow = (repo / ".github/workflows/desktop-regular-locale-rehearsal.yml").read_text()
        for token in (
            "qa/desktop-regular-locales-20261224",
            "contents: read",
            "--channel github-linux-deb",
            "--channel github-windows-preview",
            "--staged-locale-source",
            "-StagedLocaleSource",
            "verify-desktop-locale-package.py",
            "persist-credentials: false",
        ):
            self.assertIn(token, workflow)
        self.assertNotIn("contents: write", workflow)
        self.assertNotIn("gh release", workflow)
        self.assertNotIn("git push", workflow)
