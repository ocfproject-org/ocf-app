# SPDX-License-Identifier: Apache-2.0
"""Exercise CMake's real generated install script, not a mocked path parser."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


HELPER = Path(__file__).resolve().with_name("normalize-prefix.cmake")


class PrefixInstallTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source"
        self.source.mkdir()
        self.prefix = self.root / "a-prefix"
        notices = self.prefix / "licenses" / "nested"
        notices.mkdir(parents=True)
        (notices / "license.txt").write_bytes(b"exact synthetic notice\n")
        (self.prefix / "receipt.json").write_bytes(b"exact synthetic receipt\n")
        self.build = self.root / "build"
        self.dest = self.root / "installed"
        self.env = {**os.environ, "OCF_TEST_PREFIX": self.prefix.as_posix().replace("/", "\\")}
        self.cmake = shutil.which("cmake")
        self.assertIsNotNone(self.cmake, "The source qualification needs real CMake")

    def tearDown(self):
        self.temp.cleanup()

    def configure(self, normalized=True, env=None):
        # Same generated DIRECTORY/FILES install operations as the actual
        # held Windows package, but this fixture uses only synthetic bytes.
        setup = (f'include("{HELPER.as_posix()}")\n'
                 'ocf_normalize_windows_projectm_prefix("$ENV{OCF_TEST_PREFIX}" prefix)\n'
                 if normalized else 'set(prefix "$ENV{OCF_TEST_PREFIX}")\n')
        (self.source / "CMakeLists.txt").write_text(
            "cmake_minimum_required(VERSION 3.14)\n"
            "project(ocf_prefix_fixture NONE)\n" + setup +
            'install(DIRECTORY "${prefix}/licenses/" DESTINATION "licenses/OCF-ProjectM")\n'
            'install(FILES "${prefix}/receipt.json" DESTINATION "licenses/OCF-ProjectM")\n',
            encoding="utf-8",
        )
        return subprocess.run(
            [self.cmake, "-S", str(self.source), "-B", str(self.build)],
            env=env or self.env, capture_output=True, text=True,
        )

    def install(self):
        return subprocess.run(
            [self.cmake, "--install", str(self.build), "--prefix", str(self.dest)],
            env=self.env, capture_output=True, text=True,
        )

    def test_normalized_real_install_preserves_exact_bytes(self):
        config = self.configure()
        self.assertEqual(config.returncode, 0, config.stdout + config.stderr)
        rule = (self.build / "cmake_install.cmake").read_text(encoding="utf-8")
        self.assertIn(self.prefix.as_posix() + "/licenses/", rule)
        self.assertNotIn(self.env["OCF_TEST_PREFIX"], rule)
        result = self.install()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual((self.dest / "licenses/OCF-ProjectM/nested/license.txt").read_bytes(),
                         b"exact synthetic notice\n")
        self.assertEqual((self.dest / "licenses/OCF-ProjectM/receipt.json").read_bytes(),
                         b"exact synthetic receipt\n")

    def test_raw_backslash_rule_is_not_safe_for_generated_install(self):
        config = self.configure(normalized=False)
        self.assertEqual(config.returncode, 0, config.stdout + config.stderr)
        rule = (self.build / "cmake_install.cmake").read_text(encoding="utf-8")
        self.assertIn(self.env["OCF_TEST_PREFIX"], rule)
        result = self.install()
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertRegex(result.stdout + result.stderr, r"Invalid (?:character escape|escape sequence)")
        self.assertFalse((self.dest / "licenses/OCF-ProjectM/receipt.json").exists())

    def test_prefix_list_is_rejected(self):
        env = {**self.env, "OCF_TEST_PREFIX": self.env["OCF_TEST_PREFIX"] + ";other"}
        config = self.configure(env=env)
        self.assertNotEqual(config.returncode, 0)
        self.assertIn("Use an exact isolated native proof prefix", config.stdout + config.stderr)


if __name__ == "__main__":
    unittest.main()
