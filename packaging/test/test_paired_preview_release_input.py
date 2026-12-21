from hashlib import sha256
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from paired_preview_release_input import export_unsigned, validate


class PairedPreviewReleaseInputTest(unittest.TestCase):
    def test_separate_private_and_public_version_floors(self):
        for candidate, public, okay in ((239, 2238, False), (240, 2240, False), (240, 2238, True)):
            with self.subTest(candidate=candidate, public=public):
                version = f"0.1.0-alpha.{candidate}"
                notes = f"## {version}\n\n- Add both provisional languages.\n".encode()
                args = (version, public, "a" * 40, "b" * 40, notes, sha256(notes).hexdigest())
                if okay:
                    self.assertEqual(validate(*args), 2000 + candidate)
                else:
                    with self.assertRaisesRegex(ValueError, "must exceed"):
                        validate(*args)

    def test_exact_frozen_notes_and_source_required(self):
        notes = b"## 0.1.0-alpha.239\n\n- Different release.\n"
        args = ("0.1.0-alpha.240", 2238, "a" * 40, "b" * 40, notes)
        with self.assertRaisesRegex(ValueError, "digest mismatch"):
            validate(*args, "0" * 64)
        with self.assertRaisesRegex(ValueError, "needs one entry"):
            validate(*args, sha256(notes).hexdigest())
        with self.assertRaisesRegex(ValueError, "exact App"):
            validate(*args[:2], "main", *args[3:], sha256(notes).hexdigest())

    def test_output_is_new_and_checksums_match(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            payload = root / "payload"
            payload.write_bytes(b"synthetic")
            output = root / "handoff"
            export_unsigned(output, payload, payload, payload)
            self.assertEqual(
                (output / "SHA256SUMS.txt").read_text().splitlines(),
                [f"{sha256(b'synthetic').hexdigest()}  {name}"
                 for name in ("CHANGELOG.md", "receipt.json", "unsigned-preview.apk")],
            )
            with self.assertRaises(FileExistsError):
                export_unsigned(output, payload, payload, payload)
            self.assertEqual((output / "unsigned-preview.apk").read_bytes(), b"synthetic")
