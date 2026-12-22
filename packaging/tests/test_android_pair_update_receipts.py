# SPDX-License-Identifier: Apache-2.0
import copy
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

TOOL = Path(__file__).resolve().parents[1] / "pair-android-update-receipts.py"
TAG = "v0.1.0-alpha.246"
SIGNER = "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c"


class PairAndroidUpdateReceiptsTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        root = Path(scratch.name)
        self.args = [TAG]
        self.docs = []
        self.files = []
        for arch, abi in (("arm64", "arm64-v8a"), ("x64", "x86_64")):
            apk = root / f"ocf-preview_{TAG[1:]}_android_{arch}.apk"
            payload = f"Synthetic receipt bytes for {abi}".encode()
            apk.write_bytes(payload)
            receipt = root / f"{arch}.json"
            doc = {"schema": 1, "tag": TAG, "assets": [{
                "file": apk.name, "package": "org.ocfproject.ocf.preview", "abi": abi,
                "build": 2246, "minimumSdk": 24, "signerSha256": SIGNER,
                "bytes": len(payload), "sha256": hashlib.sha256(payload).hexdigest(),
            }]}
            self.docs.append(doc)
            self.files.append(receipt)
            self.write(doc, receipt)
            self.args += [receipt, apk]

    def write(self, doc, receipt):
        receipt.write_text(json.dumps(doc), encoding="utf-8")

    def run_tool(self, *args):
        return subprocess.run([sys.executable, TOOL, *self.args, *args],
                              capture_output=True, text=True)

    def rejected(self, *args):
        result = self.run_tool(*args)
        self.assertNotEqual(result.returncode, 0, result)
        self.assertEqual(result.stdout, "", result)

    def test_pairs_exact_signed_artifact_receipt_fields_in_order(self):
        result = self.run_tool()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {
            "schema": 1, "tag": TAG, "assets": [doc["assets"][0] for doc in self.docs],
        })

    def test_rejects_wrong_fields_and_wrong_archive_bytes(self):
        for key, value in (("abi", "arm64-v8a"), ("build", 2247), ("sha256", "0" * 64),
                           ("signerSha256", "0" * 64), ("minimumSdk", True),
                           ("file", "ordinary-combined.apk"), ("bytes", 1)):
            with self.subTest(key=key):
                doc = copy.deepcopy(self.docs[1])
                doc["assets"][0][key] = value
                self.write(doc, self.files[1])
                self.rejected()
        self.write(self.docs[1], self.files[1])
        apk = self.args[4]
        data = apk.read_bytes()
        apk.write_bytes(b"X" + data[1:])
        self.rejected()

    def test_rejects_mixed_tag_extra_asset_and_extra_input(self):
        doc = copy.deepcopy(self.docs[0])
        doc["tag"] = "v0.1.0-alpha.247"
        self.write(doc, self.files[0])
        self.rejected()
        doc["tag"] = TAG
        doc["assets"].append(self.docs[1]["assets"][0])
        self.write(doc, self.files[0])
        self.rejected()
        self.write(self.docs[0], self.files[0])
        self.rejected("ordinary-combined.apk")

    def test_rejects_duplicate_json_keys(self):
        self.files[0].write_text('{"schema": 2, ' + json.dumps(self.docs[0])[1:],
                                encoding="utf-8")
        self.rejected()


if __name__ == "__main__":
    unittest.main()
