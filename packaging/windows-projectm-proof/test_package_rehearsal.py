# SPDX-License-Identifier: Apache-2.0
import importlib
import json
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from verify_prefix import EXPECTED, PACKAGE_NOTICES, manifest_files
from check_replacement_exports import verify as replacement
package_verify = importlib.import_module("verify-package-rehearsal").verify
sha = importlib.import_module("verify-package-rehearsal").sha

class HeldPackageTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.prefix = self.root / "prefix"
        self.witness = self.root / "witness"
        self.prefix.mkdir()
        self.witness.mkdir()
        self.source = "a" * 40
        self.members = {}
        for name in list(PACKAGE_NOTICES) + ["bin/projectM-4.dll", "bin/libEGL.dll", "bin/libGLESv2.dll", "bin/archive.dll"]:
            file = self.prefix / name
            file.parent.mkdir(parents=True, exist_ok=True)
            data = ("fixture " + name).encode()
            file.write_bytes(data)
            target = (name.removeprefix("bin/") if name.startswith("bin/")
                      else "licenses/OCF-ProjectM/" + name.removeprefix("licenses/"))
            self.members[target] = data
        self.receipt = {**EXPECTED, "files": manifest_files(self.prefix)}
        raw = json.dumps(self.receipt).encode()
        (self.prefix / "receipt.json").write_bytes(raw)
        self.members["licenses/OCF-ProjectM/receipt.json"] = raw
        (self.witness / "source.tar").write_bytes(b"fixture")
        (self.witness / "receipt.json").write_text(json.dumps({
            "status": "held-source-witness-only", "distribution_authorized": False,
            "app_revision": self.source, "prefix_receipt_sha256": sha(raw),
            "files": manifest_files(self.witness),
        }), encoding="utf-8")
        self.members.update({
            "ocf_preview.exe": b"held native fixture", "ocf_engine.dll": b"fixture engine",
            "data/flutter_assets/assets/locale-package/receipt.json": json.dumps({
                "app_revision": self.source, "channel": "github-windows-preview",
                "version_name": "0.1.0-alpha.350", "version_code": 60001,
                "locales": ["es", "pt-BR", "fr", "zh-Hans"],
                "official_localized_audio_available": False,
            }).encode(),
        })

    def tearDown(self):
        self.tmp.cleanup()

    def verify(self, version="0.1.0-alpha.350+60001"):
        archive = self.root / "held.zip"
        with ZipFile(archive, "w") as output:
            for member, data in self.members.items():
                output.writestr(member, data)
        package_verify(archive, self.prefix, self.witness, self.source, self.root / "receipt.json", version)

    def test_held_exact_fixture(self):
        self.verify()
        self.assertFalse(json.loads((self.root / "receipt.json").read_text())["distribution_authorized"])

    def test_tampered_library_and_test_endpoint_rejected(self):
        original = self.members["projectM-4.dll"]
        self.members["projectM-4.dll"] = b"tampered"
        with self.assertRaises(ValueError):
            self.verify()
        self.members["projectM-4.dll"] = original
        self.members["ocf_preview.exe"] += b"proofSetPackPreset"
        with self.assertRaises(ValueError):
            self.verify()

    def test_case_collision_and_changed_source_rejected(self):
        self.members["PROJECTM-4.DLL"] = b"fixture"
        with self.assertRaises(ValueError):
            self.verify()
        del self.members["PROJECTM-4.DLL"]
        (self.witness / "source.tar").write_bytes(b"changed")
        with self.assertRaises(ValueError):
            self.verify()

    def test_current_package_requires_its_offline_receipt(self):
        model = importlib.import_module("offline-package-witness")
        key = "data/flutter_assets/assets/locale-package/receipt.json"
        locale = json.loads(self.members[key])
        locale.update(version_name="0.1.0-alpha.355", version_code=60002)
        self.members[key] = json.dumps(locale).encode()
        with self.assertRaisesRegex(ValueError, "offline graph/receipt"):
            self.verify("0.1.0-alpha.355+60002")
        evidence = self.witness / "offline-codegen"
        evidence.mkdir()
        graph = Path(__file__).with_name("codegen-lock") / "runner-graph.json"
        (evidence / "ocf-codegen-graph.json").write_bytes(graph.read_bytes())
        r = {"schema": 1, "source": self.source, "registry": model.REGISTRY,
             "graph_sha256": model.GRAPH_SHA, "wheel_lock_sha256": model.LOCK_SHA,
             "renderer_sha256": sha(self.members["projectM-4.dll"]),
             "offline_codegen_rebuild_verified": True, "distribution_authorized": False}
        raw = json.dumps(r).encode()
        (evidence / "receipt.json").write_bytes(raw)
        receipt_path = self.witness / "receipt.json"
        receipt = json.loads(receipt_path.read_text())
        receipt["files"] = manifest_files(self.witness)
        receipt["offline_codegen_receipt_sha256"] = sha(raw)
        receipt_path.write_text(json.dumps(receipt))
        self.verify("0.1.0-alpha.355+60002")
        self.assertEqual(json.loads((self.root / "receipt.json").read_text())[
            "offline_codegen_receipt_sha256"], sha(raw))
        r["renderer_sha256"] = "f" * 64
        raw = json.dumps(r).encode()
        (evidence / "receipt.json").write_bytes(raw)
        receipt["files"] = manifest_files(self.witness)
        receipt["offline_codegen_receipt_sha256"] = sha(raw)
        receipt_path.write_text(json.dumps(receipt))
        with self.assertRaisesRegex(ValueError, "Offline receipt differs"):
            self.verify("0.1.0-alpha.355+60002")

    def test_abi_witness_must_retain_every_export(self):
        original, modified = self.root / "original.txt", self.root / "modified.txt"
        rows = [" 1 0 1000 projectm_create", " 2 1 1001 projectm_destroy",
                " 3 2 1002 projectm_get_version_components"]
        original.write_text("\n".join(rows))
        modified.write_text("\n".join(rows + [" 4 3 1003 ocf_projectm_relink_witness"]))
        self.assertEqual(replacement(original, modified), 3)
        modified.write_text("\n".join(rows[1:] + [" 4 3 1003 ocf_projectm_relink_witness"]))
        with self.assertRaises(ValueError):
            replacement(original, modified)

if __name__ == "__main__":
    unittest.main()
