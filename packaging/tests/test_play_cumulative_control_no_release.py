# SPDX-License-Identifier: Apache-2.0
"""Regression coverage for one exact Play note-control source range."""
import importlib.util
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "packaging"))
spec = importlib.util.spec_from_file_location("control", ROOT / "packaging/sync-repository-changelog.py")
control = importlib.util.module_from_spec(spec)
spec.loader.exec_module(control)


def git(*args):
    return subprocess.check_output(["git", "--no-replace-objects", "-C", str(ROOT), *args])


class PlayCumulativeControl(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.old = control.PLAY_CUMULATIVE_CONTROL_BASE
        # Resolve the first real introduction, not a mutable checkout or a later
        # candidate. This test also works on a normal merge commit.
        path = pathlib.Path(__file__).relative_to(ROOT).as_posix()
        candidates = git("log", "--ancestry-path", "--reverse", "--format=%H", cls.old + "..HEAD").decode().splitlines()
        cls.candidate = next(ref for ref in candidates
                             if subprocess.run(["git", "-C", str(ROOT), "cat-file", "-e", ref + ":" + path],
                                               stderr=subprocess.DEVNULL).returncode == 0)
        cls.synthetic = "a" * 40

    def read(self, *args):
        if args[0] == "diff":
            return git("diff", "--no-renames", "--name-only", self.old, self.candidate)
        if args[0] == "show":
            return git("show", args[1].replace(self.synthetic + ":", self.candidate + ":", 1))
        if args[0] == "ls-tree":
            return git(*(self.candidate if x == self.synthetic else x for x in args))
        raise AssertionError(args)

    def test_exact_control(self):
        self.assertTrue(control.is_exact_play_cumulative_control(git, self.old, self.candidate))
        self.assertTrue(control.is_no_release(git, self.old, self.candidate))
        self.assertFalse(control.is_exact_play_cumulative_control(self.read, "b" * 40, self.synthetic))

    def test_reject_product_sdk_provider_admission_and_unrelated_paths(self):
        for path in ("lib/main.dart", "android/app/build.gradle", "packaging/play/admission.py",
                     ".github/workflows/google-play.yml", "docs/unrelated.md"):
            with self.subTest(path=path):
                def altered(*args):
                    result = self.read(*args)
                    return result + path.encode() + b"\n" if args[0] == "diff" else result
                self.assertFalse(control.is_exact_play_cumulative_control(altered, self.old, self.synthetic))

    def test_reject_activation_edited_manifest_and_mode_change(self):
        for path in ("packaging/play/cumulative_compound.py",
                     "packaging/play/cumulative_qualification_scope.py",
                     "release-notes/play-cumulative-historical-scope/0.1.0-alpha.379.json"):
            with self.subTest(path=path):
                def altered(*args):
                    result = self.read(*args)
                    if args[0] == "show" and args[1] == self.synthetic + ":" + path:
                        return result + b"\n# activation or changed review scope"
                    return result
                self.assertFalse(control.is_exact_play_cumulative_control(altered, self.old, self.synthetic))
        def changed_mode(*args):
            result = self.read(*args)
            if args[0] == "ls-tree" and args[-1] == "packaging/play/cumulative_compound.py":
                return result.replace(b"100644 blob ", b"100755 blob ", 1)
            return result
        self.assertFalse(control.is_exact_play_cumulative_control(changed_mode, self.old, self.synthetic))


if __name__ == "__main__":
    unittest.main()
