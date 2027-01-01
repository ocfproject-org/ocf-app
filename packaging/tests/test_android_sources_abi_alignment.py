"""Only the exact verified ARMv7 SDK may use 4 KiB LOAD alignment."""
import hashlib
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
spec=importlib.util.spec_from_file_location("delivery",ROOT/"check-android-delivery.py")
delivery=importlib.util.module_from_spec(spec)
spec.loader.exec_module(delivery)

class Alignment(unittest.TestCase):
    def test_receipt_requires_exact_pinned_bytes_and_abi(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            payload=root/"libmega.so"
            payload.write_bytes(b"synthetic witness only")
            receipt={
              "abi":"armeabi-v7a","sdk_revision":"c9b4bb1648595a27a566f0854694332bca58dd78",
              "vcpkg_revision":"9e593bb18ea69cc5095e012465dcd675a822ed0d",
              "ndk":"27.1.12297006","min_api":28,"elf_load_alignment_min":4096,
              "jni_sha256":"46f079b2a95c9210c17e037472408b12c4d5194032bf5eb241f7c041ee637900",
              "sha256":hashlib.sha256(payload.read_bytes()).hexdigest()}
            path=root/"receipt.json"
            def write():path.write_text(json.dumps(receipt))
            write()
            self.assertTrue(delivery.verified_armv7_sources(path,payload))
            self.assertFalse(delivery.verified_armv7_sources(None,payload))
            receipt["abi"]="x86_64";write()
            self.assertFalse(delivery.verified_armv7_sources(path,payload))
            receipt["abi"]="armeabi-v7a";write()
            payload.write_bytes(b"wrong library")
            self.assertFalse(delivery.verified_armv7_sources(path,payload))
            payload.write_bytes(b"synthetic witness only")
            receipt["sdk_revision"]="bad";write()
            self.assertFalse(delivery.verified_armv7_sources(path,payload))
