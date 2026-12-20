# SPDX-License-Identifier: Apache-2.0
"""Fail-closed Debian payload and projectM provenance checks, without Flutter or network."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "build-deb.sh"
RENDERER = "4967dc003e5206d7df3ff447287f7609c47d2343"
EVALUATOR = "e8c311e86f4d8c082e96e02b6a33525034eee6d4"


class LinuxRendererPackageTest(unittest.TestCase):
    def test_finished_deb_only_allows_usr_payload(self):
        for unexpected in (None, "projectm-source.tar", "opt/unrelated", "usr"):
            with self.subTest(unexpected=unexpected), tempfile.TemporaryDirectory() as scratch:
                root = Path(scratch)
                stage = root / "stage"
                control = stage / "DEBIAN/control"
                control.parent.mkdir(parents=True)
                control.write_text(
                    "Package: ocf-preview\nVersion: 1.0\nArchitecture: all\n"
                    "Maintainer: OCF\nDescription: layout test\n",
                    encoding="utf-8",
                )
                if unexpected == "usr":
                    (stage / "usr").write_bytes(b"not a directory")
                else:
                    docs = stage / "usr/share/doc/ocf-preview"
                    docs.mkdir(parents=True)
                    (docs / "projectM-4.1.8-source.tar.gz").touch()
                    if unexpected:
                        bad_path = stage / unexpected
                        bad_path.parent.mkdir(parents=True, exist_ok=True)
                        bad_path.write_bytes(b"unintended payload")
                deb = root / "test.deb"
                subprocess.run(
                    ["dpkg-deb", "--root-owner-group", "--build", stage, deb],
                    check=True, capture_output=True,
                )
                result = subprocess.run(
                    ["bash", SCRIPT.with_name("check-deb-layout.sh"), deb],
                    check=False, text=True, capture_output=True,
                )
                if unexpected:
                    self.assertNotEqual(0, result.returncode, result)
                    self.assertIn("Unexpected Debian payload member", result.stderr)
                else:
                    self.assertEqual(0, result.returncode, result)

    def test_invalid_renderer_preserves_release_boundary(self):
        cases = {
            "cmp": "differs byte-for-byte",
            "renderer-pin": "Unexpected projectM source revision",
            "eval-pin": "Unexpected projectM evaluator revision",
            "dirty": "source working tree is modified",
            "soname": "unexpected SONAME",
            "curl": "missing shared dependency libcurl.so.4",
            "symlink": "symlinks are not accepted",
            "no-prefix": "requires the matching pinned source/build prefix",
        }
        for mode, wanted in cases.items():
            with self.subTest(mode=mode), tempfile.TemporaryDirectory() as scratch:
                self.check_failure(Path(scratch), mode, wanted)

    def check_failure(self, root, mode, wanted):
        bundle = root / "bundle"
        lib = bundle / "lib"
        lib.mkdir(parents=True)
        app = bundle / "ocf_preview"
        app.touch()
        app.chmod(0o700)
        (lib / "libocf_engine.so").touch()
        prefix = root / "prefix"
        (prefix / "src/vendor/projectm-eval").mkdir(parents=True)
        built = prefix / "build/src/libprojectM/libprojectM-4.so.4.1.8"
        built.parent.mkdir(parents=True)
        built.write_bytes(b"not matching" if mode == "cmp" else b"fixture")
        render = lib / "libprojectM-4.so.4"
        if mode == "symlink":
            render.symlink_to(built)
        else:
            render.write_bytes(b"fixture")
        tools = root / "bin"
        tools.mkdir()
        commands = {
            "readelf": """case "$1:$2" in
-h:*) echo 'Machine: Advanced Micro Devices X86-64' ;;
-d:*/libprojectM*) [[ "$MODE" == soname ]] || echo 'SONAME [libprojectM-4.so.4]' ;;
-d:*) echo ' (NEEDED) [libprojectM-4.so.4] [libarchive.so.13] [libEGL.so.1] [libGLESv2.so.2]'
      [[ "$MODE" == curl ]] || echo ' (NEEDED) [libcurl.so.4]' ;;
esac
exit 0
""",
            "git": f"""if [[ "$3" == diff ]]; then [[ "$MODE" != dirty ]]; exit; fi
if [[ "$2" == */projectm-eval ]]; then
  if [[ "$MODE" == eval-pin ]]; then echo wrong; else echo {EVALUATOR}; fi
elif [[ "$MODE" == renderer-pin ]]; then echo wrong; else echo {RENDERER}; fi
""",
        }
        for command, body in commands.items():
            file = tools / command
            file.write_text("#!/bin/bash\n" + body, encoding="utf-8")
            file.chmod(0o700)
        output = root / "not-created.deb"
        args = ["bash", str(SCRIPT), str(bundle), "0.1.0~alpha.1-1", str(output)]
        if mode != "no-prefix":
            args.append(str(prefix))
        result = subprocess.run(
            args, text=True, capture_output=True, check=False,
            env={**os.environ, "PATH": f"{tools}:{os.environ['PATH']}", "MODE": mode},
        )
        self.assertEqual(1, result.returncode, result)
        self.assertIn(wanted, result.stderr)
        self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
