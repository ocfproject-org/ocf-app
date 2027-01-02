import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "ci-pull-request-base.py"
spec = importlib.util.spec_from_file_location("ci_base", SCRIPT)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class MergeBaseTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name)
        self.git("init", "-q")
        self.git("config", "user.name", "Synthetic")
        self.git("config", "user.email", "synthetic@example.invalid")
        self.git("commit", "-q", "--allow-empty", "-m", "root")
        self.tree = self.git("rev-parse", "HEAD^{tree}")
        root = self.git("rev-parse", "HEAD")
        self.base = self.commit("actual base", root)
        self.stale = self.commit("old base branch", root)
        self.head = self.commit("PR head", self.stale)
        self.merge = self.commit("synthetic merge", self.base, self.head)
        self.git("update-ref", "refs/remotes/origin/main", self.commit("advanced main", self.base))
        self.payload = {"number": 629, "pull_request": {
            "number": 629, "base": {"ref": "main", "sha": self.stale,
                                    "repo": {"full_name": "example/ocf"}},
            "head": {"sha": self.head}}}
        self.event = self.repo / "event.json"
        self.env = {"GITHUB_EVENT_NAME": "pull_request", "GITHUB_EVENT_PATH": str(self.event),
                    "GITHUB_BASE_REF": "main", "GITHUB_REPOSITORY": "example/ocf",
                    "GITHUB_REF": "refs/pull/629/merge", "GITHUB_SHA": self.merge}
        self.checkout(self.merge)

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.repo, text=True).strip()

    def commit(self, message, *parents):
        return self.git("commit-tree", self.tree, *[item for p in parents for item in ("-p", p)],
                        "-m", message)

    def checkout(self, sha):
        self.git("checkout", "-q", "--detach", sha)

    def resolve(self):
        self.event.write_text(json.dumps(self.payload))
        return module.resolve(self.env, self.repo)

    def test_actual_base_even_when_event_base_is_stale_and_main_advances(self):
        self.assertEqual(self.resolve(), self.base)

    def test_current_event_base(self):
        self.payload["pull_request"]["base"]["sha"] = self.base
        self.assertEqual(self.resolve(), self.base)

    def test_reject_other_ref(self):
        self.env["GITHUB_BASE_REF"] = "other"
        with self.assertRaises(ValueError):
            self.resolve()

    def test_reject_wrong_event_head(self):
        self.payload["pull_request"]["head"]["sha"] = self.stale
        with self.assertRaises(ValueError):
            self.resolve()

    def test_reject_wrong_checkout(self):
        self.checkout(self.head)
        with self.assertRaises(ValueError):
            self.resolve()

    def test_reject_wrong_merge_ref(self):
        self.env["GITHUB_REF"] = "refs/pull/630/merge"
        with self.assertRaises(ValueError):
            self.resolve()

    def test_reject_non_merge(self):
        self.checkout(self.head)
        self.env["GITHUB_SHA"] = self.head
        with self.assertRaises(ValueError):
            self.resolve()

    def test_reject_reversed_parents(self):
        wrong = self.commit("reversed merge", self.head, self.base)
        self.checkout(wrong)
        self.env["GITHUB_SHA"] = wrong
        with self.assertRaises(ValueError):
            self.resolve()

    def test_reject_unrelated_first_parent(self):
        wrong = self.commit("unrelated merge", self.stale, self.head)
        self.checkout(wrong)
        self.env["GITHUB_SHA"] = wrong
        with self.assertRaises(subprocess.CalledProcessError):
            self.resolve()

    def test_reject_octopus_merge(self):
        wrong = self.commit("three parents", self.base, self.head, self.stale)
        self.checkout(wrong)
        self.env["GITHUB_SHA"] = wrong
        with self.assertRaises(ValueError):
            self.resolve()


if __name__ == "__main__":
    unittest.main()
