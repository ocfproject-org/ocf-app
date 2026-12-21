# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import runpy
import subprocess
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

PACKAGING = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PACKAGING))
from portable_locale_admission import ENGLISH, candidate_receipt, file_digest, required_assets
f = runpy.run_path(str(PACKAGING / "freeze-linux-portable-locale.py"))


class LinuxFreezeTest(unittest.TestCase):
    def setUp(self):
        import json
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / "ordinary"
        self.stage = self.root / "reviewed"
        self.repo.mkdir()
        self.stage.mkdir()
        self.args = SimpleNamespace(repository=self.repo, input=self.root / "input.tar.gz",
                                    output=self.root / "output", version="0.1.0-alpha.240",
                                    audio_sha="b"*40, website_sha="c"*40,
                                    inventory_sha256="d"*64)
        self.args.output.mkdir()
        for rel in required_assets():
            value = b"fixture"
            if rel == "CHANGELOG.md":
                value = b"# History\n\n## Alpha.239\n\nExisting English entry.\n"
            self.write(self.stage, rel, value)
            if rel in ENGLISH:
                self.write(self.repo, rel, value)
        self.write(self.repo, "pubspec.yaml", b"flutter:\n  assets:\n")
        self.write(self.stage, "pubspec.yaml", ("flutter:\n  assets:\n" +
                   "".join(f"    - {p}\n" for p in sorted(required_assets()))).encode())
        self.content_app = "f"*40
        doc = {"schema": 1, "core_revision": "e"*40, "app_revision": self.content_app, "locales": {}}
        for locale, choice, prefix in (
                ("es", "spanish", "Activa"), ("pt-BR", "brazilianPortuguese", "Ative")):
            doc["locales"][locale] = dict(
                language=choice, prefix=prefix,
                personal=file_digest(self.stage / f"assets/personal/provisional/{locale}.json"),
                morning=file_digest(self.stage / f"assets/practice/morning-cues-{locale}.json"),
                affirmations=file_digest(self.stage / f"assets/practice/affirmations-{locale}.json"))
        for target in (self.repo, self.stage):
            for rel in ("pubspec.lock", "lib/timeline.dart", "lib/timeline_page.dart",
                        "lib/l10n/app_en.arb"):
                self.write(target, rel, b"post-title source or lock")
            self.write(target, f["REGISTRY"], json.dumps(doc).encode())
        self.git("init", "-q")
        self.git("add", ".")
        self.git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                 "commit", "-qm", "exact post-title test source")
        self.args.runtime_sha = self.git("rev-parse", "HEAD").strip()
        self.write(self.stage, "lib/main.dart",
                   (f["IMPORT"] + "\nvoid main() {\n" + f["OLD"] + "\n}\n").encode())
        self.write(self.stage, "lib/private_locale_registry.dart",
                   (f"const privateAppRevision = '{self.content_app}';\n"
                    f"const portableRuntimeSourceRevision = '{self.args.runtime_sha}';\n"
                    + f["OLD_AVAILABILITY"] + "\n").encode())

    def git(self, *parts):
        return subprocess.check_output(["git", "-C", str(self.repo), *parts], text=True)

    def write(self, root, rel, data):
        path = root / rel
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_bytes(data)

    def stage_archive(self):
        f["pack"](self.stage, self.args.input)
        self.args.input_sha256 = file_digest(self.args.input)

    def test_frozen_packet_runs_through_real_hosted_preparation_entry(self):
        self.stage_archive()
        f["freeze"](self.args)
        plan = self.args.output / "locale-plan.json"
        archive = self.args.output / "staged-source.tar.gz"
        extracted = self.root / "hosted-stage"
        extracted.mkdir()
        f["REHEARSAL"]["prepare"](SimpleNamespace(
            plan=plan, plan_sha256=file_digest(plan), runtime_sha=self.args.runtime_sha,
            ordinary=self.repo, stage=extracted, policy=PACKAGING.parent,
            staged_archive=archive, archive_sha256=file_digest(archive)))
        launcher = (extracted / "lib/main.dart").read_text()
        self.assertIn("readPortableLocaleAdmission()", launcher)
        self.assertIn("const trace = bool.fromEnvironment(", launcher)
        self.assertIn("Portable Linux preferred locale tags:", launcher)
        self.assertIn("Portable Linux receipt admitted:", launcher)
        self.assertIn("admission.target.channel == 'linux-direct'", launcher)
        self.assertIn("setVerifiedPortableProvisionalLocales(false);", launcher)
        self.assertNotIn("OCF_PRIVATE_PROVISIONAL_LOCALES", launcher)
        registry = (extracted / "lib/private_locale_registry.dart").read_text()
        self.assertIn(f"const privateAppRevision = '{self.content_app}';", registry)
        self.assertIn(f"const portableRuntimeSourceRevision = '{self.args.runtime_sha}';", registry)
        self.assertNotEqual(self.args.runtime_sha, self.content_app)
        receipt = "assets/locale-release/portable-receipt.json"
        checked = f["read_plan"](plan, file_digest(plan))
        self.assertEqual((extracted / receipt).read_bytes(), candidate_receipt(checked, file_digest(plan)))
        self.assertFalse((self.repo / receipt).exists())
        self.assertEqual([], self.git("status", "--porcelain").splitlines())

    def test_never_accept_wrong_digest_or_changed_timeline(self):
        self.write(self.stage, "lib/timeline.dart", b"stale title source")
        self.stage_archive()
        with self.assertRaisesRegex(ValueError, "exact runtime input: lib/timeline.dart"):
            f["freeze"](self.args)
        self.args.input_sha256 = "f"*64
        with self.assertRaisesRegex(ValueError, "independently frozen"):
            f["freeze"](self.args)

    def test_no_android_receipt_old_registry_or_english_drift(self):
        with self.assertRaisesRegex(ValueError, "exact reviewed runtime"):
            f["launcher"](f["IMPORT"] + "\n" + f["OLD"],
                          f"const privateAppRevision = '{self.content_app}';\n" +
                          f["OLD_AVAILABILITY"], self.args.runtime_sha, self.content_app)
        self.write(self.stage, "assets/locale-canary/receipt.json", b"not Linux")
        with self.assertRaisesRegex(ValueError, "platform receipt"):
            f["freeze_stage"](self.stage, self.repo, self.args)
        (self.stage / "assets/locale-canary/receipt.json").unlink()
        (self.stage / "assets/locale-canary").rmdir()
        self.write(self.stage, "assets/personal/en-US.json", b"changed English")
        with self.assertRaisesRegex(ValueError, "English baseline differs"):
            f["freeze_stage"](self.stage, self.repo, self.args)


if __name__ == "__main__":
    unittest.main()
