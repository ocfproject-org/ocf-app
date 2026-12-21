# SPDX-License-Identifier: Apache-2.0
"""Exercise release-verifier decisions with generated APKs and tool output."""
from contextlib import redirect_stdout
from importlib.util import module_from_spec, spec_from_file_location
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest import TestCase, mock
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile


import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
spec = spec_from_file_location(
    "delivery", Path(__file__).resolve().parents[1] / "check-android-delivery.py"
)
delivery = module_from_spec(spec)
spec.loader.exec_module(delivery)
CERT = "12" * 32


class AndroidDeliveryTest(TestCase):
    def setUp(self):
        work = TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.metadata = {}
        self.manifests = {}

    def apk(self, name, abis=(), *, split=None, signer=CERT, version="7",
            package="org.ocfproject.ocf", skip=None, elf_alignment="0x4000",
            compression=ZIP_STORED, manifest="E: application (line=9)\n"):
        path = self.root / f"{name}.apk"
        badging = f"package: name='{package}' versionCode='{version}'"
        if split:
            badging += f" split='{split}'"
        self.metadata[path.name] = signer, badging
        self.manifests[path.name] = manifest
        with ZipFile(path, "w", compression=compression) as archive:
            for abi in abis:
                for lib in sorted(delivery.REQUIRED.difference({skip})):
                    archive.writestr(f"lib/{abi}/{lib}", f"{abi} {elf_alignment}")
        return path

    def tool(self, executable, *args):
        tool = Path(executable).name
        if tool == "apksigner":
            signer, _ = self.metadata[args[-1].name]
            return f"Signer #1 certificate SHA-256 digest: {signer}\n"
        if tool == "aapt2":
            if args[1] == "xmltree":
                self.assertEqual(args[2:4], ("--file", "AndroidManifest.xml"))
                return self.manifests[args[-1].name]
            return self.metadata[args[-1].name][1]
        if tool == "zipalign":
            self.assertEqual(args[:-1], ("-c", "-P", "16", "4"))
            return ""
        self.assertEqual(tool, "readelf")
        abi, alignment = args[-1].read_text().split()
        if args[0] == "-hW":
            return f"Machine: {delivery.ABI_MACHINES[abi]}\n"
        self.assertEqual(args[0], "-lW")
        return f"  LOAD 0x00 {alignment}\n"

    def verify(self, *apks, universal=False):
        args = SimpleNamespace(
            apk=apks, universal=universal, abi="arm64-v8a",
            cert_sha256=CERT, package="org.ocfproject.ocf", version_code="7",
            build_tools=self.root,
        )
        with mock.patch.object(delivery, "run", side_effect=self.tool), \
                redirect_stdout(StringIO()):
            delivery.check(args)

    def test_accepts_universal_and_selected_splits(self):
        self.verify(self.apk("universal", delivery.ABI_MACHINES), universal=True)
        self.verify(self.apk("base"),
                    self.apk("arm", ["arm64-v8a"], split="config.arm64_v8a"))

    def test_rejects_provisional_assets_on_ordinary_apk_and_split(self):
        for abis, split in [(["arm64-v8a"], None), (["arm64-v8a"], "config.arm64_v8a")]:
            candidate = self.apk("leak", abis, split=split)
            with ZipFile(candidate, "a") as archive:
                archive.writestr(
                    "assets/flutter_assets/assets/personal/provisional/es.json", "{}"
                )
            with self.assertRaisesRegex(ValueError, "not a standard delivery"):
                if split is None:
                    self.verify(candidate)
                else:
                    self.verify(self.apk("base"), candidate)

    def test_rejects_unapproved_platform_language_picker(self):
        base = self.apk("base", ["arm64-v8a"], manifest=(
            "E: application (line=9)\n"
            "  A: android:localeConfig(0x0101063c)=@0x7f120001\n"
        ))
        with self.assertRaisesRegex(ValueError, "app-language settings are not approved"):
            self.verify(base)
        invalid = self.apk("invalid", ["arm64-v8a"], manifest="")
        with self.assertRaisesRegex(ValueError, "invalid base Android manifest"):
            self.verify(invalid)

    def test_rejects_wrong_signer_package_and_version_on_any_split(self):
        base = self.apk("base")
        for overrides, reason in [
            ({"signer": "34" * 32}, "unexpected current signer"),
            ({"package": "org.ocfproject.ocf.preview"}, "unexpected package"),
            ({"version": "8"}, "unexpected version code"),
        ]:
            with self.subTest(reason=reason), self.assertRaisesRegex(ValueError, reason):
                self.verify(base, self.apk("arm", ["arm64-v8a"],
                                           split="config.arm64_v8a", **overrides))

    def test_rejects_partial_universal_or_mixed_device_abis(self):
        arm = self.apk("arm", ["arm64-v8a"])
        universal = self.apk("universal", delivery.ABI_MACHINES)
        with self.assertRaisesRegex(ValueError, "x86_64: missing native libraries"):
            self.verify(arm, universal=True)
        with self.assertRaisesRegex(ValueError, "unexpected ABI: x86_64"):
            self.verify(universal)

    def test_rejects_missing_libraries_bad_alignment_and_compression(self):
        for overrides, reason in [
            ({"skip": "libocf_engine.so"}, "missing native libraries: libocf_engine.so"),
            ({"elf_alignment": "0x1000"}, "fails ELF 16 KiB alignment"),
            ({"compression": ZIP_DEFLATED}, "compressed native library"),
        ]:
            with self.subTest(reason=reason), self.assertRaisesRegex(ValueError, reason):
                self.verify(self.apk("bad", ["arm64-v8a"], **overrides))

    def test_requires_one_base_and_unique_selected_splits(self):
        split = self.apk("arm", ["arm64-v8a"], split="config.arm64_v8a")
        with self.assertRaisesRegex(ValueError, "exactly one base"):
            self.verify(split)
        with self.assertRaisesRegex(ValueError, "duplicate split"):
            self.verify(self.apk("base"), split,
                        self.apk("other", split="config.arm64_v8a"))
