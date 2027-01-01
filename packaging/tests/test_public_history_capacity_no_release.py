# SPDX-License-Identifier: Apache-2.0
import importlib.util
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "packaging"))
spec = importlib.util.spec_from_file_location("control", ROOT / "packaging/sync-repository-changelog.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class HistoryCapacityControl(unittest.TestCase):
    def test_reviewed_exact_control_only(self):
        old = "a42079fbc6c92a9db13de564ff4b4b5f0543082f"
        new = "a" * 40
        note = "release-notes/fragments/fix-public-release-history-capacity.txt"
        history = subprocess.check_output(["git", "-C", str(ROOT), "log", "--ancestry-path", "--reverse", "--format=%H", old + "..HEAD"], text=True).splitlines()
        introduction = next((ref for ref in history if subprocess.run(["git", "-C", str(ROOT), "cat-file", "-e", ref + ":" + note], stderr=subprocess.DEVNULL).returncode == 0), None)

        def read(*args):
            if args[0] == "diff":
                return ("\n".join(sorted(m.PUBLIC_HISTORY_CAPACITY_PATHS)) + "\n").encode()
            ref, path = args[1].split(":", 1)
            if ref == new:
                return subprocess.check_output(["git", "-C", str(ROOT), "show", introduction + ":" + path]) if introduction else (ROOT / path).read_bytes()
            raise AssertionError(args)

        self.assertTrue(m.is_exact_public_history_capacity(read, old, new))
        self.assertFalse(m.is_exact_public_history_capacity(read, "b" * 40, new))
        self.assertFalse(m.is_exact_public_history_capacity(lambda *a:read(*a) + b"lib/main.dart\n" if a[0] == "diff" else read(*a), old, new))
        self.assertFalse(m.is_exact_public_history_capacity(lambda *a:read(*a) + b"\n" if a[0] == "show" else read(*a), old, new))
