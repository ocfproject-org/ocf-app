"""Credential-free review pin generation; no run dispatch or installer."""
import copy
import hashlib
import importlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

APPLE = Path(__file__).resolve().parents[1]
ROOT = APPLE.parents[1]
sys.path.insert(0, str(APPLE))
repin = importlib.import_module("adhoc-owner-repin")


class RepinTests(unittest.TestCase):
    def setUp(self):
        self.files = {path: (ROOT / path).read_text() for path in repin.FILES}
        old, old_sha, old_run, old_checks = repin.template_pins(self.files)
        self.build = old + 1
        self.source = "a" * 40 if old_sha != "a" * 40 else "b" * 40
        tag = f"v0.1.0-alpha.{self.build}"
        self.evidence = {
            "build": self.build, "source": self.source, "installed_build_floor": old,
            "tag": {"ref": "refs/tags/"+tag, "object": {"type": "commit", "sha": self.source,
                                                         "url": "example"}},
            "release": {"id": 200, "tag_name": tag, "target_commitish": self.source,
                        "draft": False, "prerelease": True, "published_at": "fixture", "body": "fixture"},
            "required_status_checks": [{"context": n, "integration_id": 15368}
                                       for n in repin.CHECK_NAMES],
            "checks": [{"id": max(old_checks.values())+i+1, "head_sha": self.source, "name": n,
                        "status": "completed", "conclusion": "success", "app": {"id": 15368}}
                       for i, n in enumerate(repin.CHECK_NAMES)],
            "run": {"id": old_run+1, "path": repin.RELEASE_PATH, "head_sha": self.source,
                    "head_branch": "main", "event": "push", "run_attempt": 1,
                    "status": "completed", "conclusion": "success"},
        }

    def test_exact_patch_run_all_existing_fixtures_in_isolated_copy(self):
        before = {p: hashlib.sha256(v.encode()).hexdigest() for p,v in self.files.items()}
        output = repin.render(self.files, self.evidence)
        self.assertEqual(before, {p: hashlib.sha256(v.encode()).hexdigest() for p,v in self.files.items()})
        self.assertEqual(repin.template_pins(output)[:2], (self.build, self.source))
        for path in repin.FILES:
            self.assertNotEqual(self.files[path], output[path])
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copytree(APPLE, root/"packaging/apple", ignore=shutil.ignore_patterns("__pycache__"))
            for path, contents in output.items():
                target = root/path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(contents)
            subprocess.run([sys.executable, "-m", "unittest", "discover", "-s",
                            str(root/"packaging/apple/tests"), "-p", "test_adhoc_owner.py"], check=True,
                           capture_output=True, text=True)

    def test_reject_inexact_or_old_candidate_evidence(self):
        changes = [
            lambda e: e.update(build=self.build-1),
            lambda e: e.update(installed_build_floor=self.build),
            lambda e: e.update(installed_build_floor=self.build-2),
            lambda e: e.update(source="bad"),
            lambda e: e["tag"]["object"].update(type="tag"),
            lambda e: e["release"].update(draft=True),
            lambda e: e["release"].update(prerelease=False),
            lambda e: e["release"].update(target_commitish="b"*40),
            lambda e: e["required_status_checks"].pop(),
            lambda e: e["checks"][0]["app"].update(id=1),
            lambda e: e["checks"][0].update(head_sha="c"*40),
            lambda e: e["checks"][0].update(conclusion="failure"),
            lambda e: e["checks"].append(e["checks"][0]),
            lambda e: e["run"].update(run_attempt=2),
            lambda e: e["run"].update(head_branch="other"),
            lambda e: e["run"].update(conclusion="failure"),
            lambda e: e["run"].update(event="workflow_dispatch"),
        ]
        for change in changes:
            e = copy.deepcopy(self.evidence)
            change(e)
            with self.assertRaises(ValueError):
                repin.render(self.files, e)

    def test_reject_drift_in_expected_exact_pattern(self):
        files = dict(self.files)
        files[repin.FILES[0]] += "\n" + "Alpha." + str(self.build-1) + "\n"
        with self.assertRaises(ValueError):
            repin.render(files, self.evidence)


if __name__ == "__main__":
    unittest.main()
