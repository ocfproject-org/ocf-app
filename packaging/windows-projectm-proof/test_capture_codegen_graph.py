# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    "capture_codegen_graph", Path(__file__).with_name("capture-codegen-graph.py"))
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class CaptureCodegenGraphTest(unittest.TestCase):
    def fixture(self):
        return {"version": "1", "environment": {"platform_system": "Windows",
                "platform_machine": "AMD64", "python_full_version": "3.12.8",
                "private": "discard"}, "installed": [{"metadata": {
                    "name": "VirtualEnv", "version": "1.0", "requires_dist": ["pip>=1"],
                    "description": "discard"}, "metadata_location": "discard"}]}

    def test_only_portable_identity_and_dependencies(self):
        result = MODULE.sanitize(self.fixture())
        self.assertEqual(result["installed"], [{"metadata": {"name": "virtualenv",
            "version": "1.0", "requires_dist": ["pip>=1"]}}])
        self.assertNotIn("discard", repr(result))

    def test_reject_direct_dependency_and_wrong_context(self):
        snapshot = self.fixture()
        snapshot["installed"][0]["direct_url"] = {"url": "file:///unapproved"}
        with self.assertRaises(ValueError):
            MODULE.sanitize(snapshot)
        snapshot = self.fixture()
        snapshot["installed"][0]["metadata"]["requires_dist"] = ["a @ https://example.invalid/a"]
        with self.assertRaises(ValueError):
            MODULE.sanitize(snapshot)
        snapshot = self.fixture()
        snapshot["environment"]["platform_system"] = "Linux"
        with self.assertRaises(ValueError):
            MODULE.sanitize(snapshot)

    def test_reject_duplicate(self):
        snapshot = self.fixture()
        snapshot["installed"] *= 2
        with self.assertRaises(ValueError):
            MODULE.sanitize(snapshot)

    def test_utf8_metadata_is_discarded_but_invalid_bytes_fail(self):
        snapshot = self.fixture()
        snapshot['installed'][0]['metadata']['description'] = 'Crème brûlée'
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'inspect.json'
            raw = json.dumps(snapshot, ensure_ascii=False)
            path.write_bytes(raw.encode('utf-8'))
            self.assertEqual(MODULE.load(path), MODULE.sanitize(snapshot))
            path.write_bytes(raw.encode('cp1252'))
            with self.assertRaises(UnicodeDecodeError):
                MODULE.load(path)
