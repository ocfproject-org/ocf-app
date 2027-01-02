# SPDX-License-Identifier: Apache-2.0
"""Exact combined inactive history/Play control, never an app release."""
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


class CombinedHistoryControl(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base = control.PLAY_HISTORY_CONTROL_BASE
        path = pathlib.Path(__file__).relative_to(ROOT).as_posix()
        refs = git("log", "--ancestry-path", "--reverse", "--format=%H", cls.base + "..HEAD").decode().splitlines()
        cls.candidate = next(ref for ref in refs
                             if subprocess.run(["git", "-C", str(ROOT), "cat-file", "-e", ref + ":" + path],
                                               stderr=subprocess.DEVNULL).returncode == 0)
        cls.synthetic = "a" * 40

    def read(self, *args):
        if args[0] == "diff":
            return git("diff", "--no-renames", "--name-only", self.base, self.candidate)
        if args[0] == "show":
            return git("show", args[1].replace(self.synthetic + ":", self.candidate + ":", 1))
        if args[0] == "ls-tree":
            return git(*(self.candidate if x == self.synthetic else x for x in args))
        raise AssertionError(args)

    def test_actual_combined_control(self):
        self.assertTrue(control.is_exact_play_history_control(git, self.base, self.candidate))
        self.assertTrue(control.is_no_release(git, self.base, self.candidate))
        self.assertFalse(control.is_exact_play_history_control(self.read, "b" * 40, self.synthetic))

    def test_reject_extra_product_provider_or_release_control_path(self):
        for path in ("lib/main.dart", "packaging/guided_android_release_policy.py",
                     "packaging/play/admission.py", "packaging/audio-sources/build-mega-android-sdk.sh",
                     ".github/workflows/app-release-candidates.yml", "docs/unrelated.md"):
            with self.subTest(path=path):
                def altered(*args):
                    result = self.read(*args)
                    return result + path.encode() + b"\n" if args[0] == "diff" else result
                self.assertFalse(control.is_exact_play_history_control(altered, self.base, self.synthetic))

    def test_reject_missing_or_mode_change(self):
        path = "packaging/public_release_history.py"
        def missing(*args):
            result = self.read(*args)
            return result.replace(path.encode() + b"\n", b"", 1) if args[0] == "diff" else result
        self.assertFalse(control.is_exact_play_history_control(missing, self.base, self.synthetic))
        for path in (path, "packaging/sync-repository-changelog.py"):
            def changed_mode(*args):
                result = self.read(*args)
                if args[0] == "ls-tree" and args[-1] == path:
                    return result.replace(b"100644 blob ", b"100755 blob ", 1)
                return result
            self.assertFalse(control.is_exact_play_history_control(changed_mode, self.base, self.synthetic))

    def test_reject_changed_bytes_including_classifier_itself(self):
        for path in ("packaging/play/cumulative_compound.py", "packaging/play/cumulative_qualification_scope.py",
                     "packaging/public_release_history.py", "release-notes/localized-fragments.json",
                     "packaging/sync-repository-changelog.py"):
            with self.subTest(path=path):
                def altered(*args):
                    result = self.read(*args)
                    return result + b"\n# changed" if args[0] == "show" and args[1] == self.synthetic + ":" + path else result
                self.assertFalse(control.is_exact_play_history_control(altered, self.base, self.synthetic))


if __name__ == "__main__":
    unittest.main()
