import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[3]
spec=importlib.util.spec_from_file_location("runtime",ROOT/"packaging/apple/verify-runtime-native-exports.py")
runtime=importlib.util.module_from_spec(spec);spec.loader.exec_module(runtime)


class RuntimeExportTests(unittest.TestCase):
    def test_regular_dyld_rows_and_rejections(self):
        expected={"ocf_engine_new","ocf_engine_free"}
        prefix="Runner [arm64]:\n -exports:\n offset symbol\n"
        valid=prefix+" 0x00000100 _ocf_engine_new\n 0x00000220 _ocf_engine_free\n"
        self.assertEqual(runtime.verify_output(expected,valid),2)
        for text in (valid.replace(" 0x00000220 _ocf_engine_free",""),
                     valid.replace("0x00000220","0x00000000"),
                     valid.replace("_ocf_engine_free\n","_ocf_engine_free [absolute]\n"),
                     valid.replace("0x00000220 _ocf_engine_free","[re-export] _ocf_engine_free (from other)"),
                     valid+" [re-export] _ocf_labs_visual_read (from other)\n",
                     valid+" 0x00000500 _ocf_android_shared_engine\n",
                     valid+" 0x00000500 _ocf_engine_free\n",
                     valid.replace("-exports:","-imports:")):
            with self.subTest(text=text):
                with self.assertRaises(ValueError):
                    runtime.verify_output(expected,text)

    def test_requires_real_nonempty_bounded_trie_in_arm64_executable(self):
        pack=lambda *v:struct.pack("<"+"I"*len(v),*v)
        h=lambda size,count=1,cpu=0x0100000C,typ=2:pack(0xfeedfacf,cpu,0,typ,count,size,0,0)
        direct=pack(0x80000033,16,48,4)
        compat=pack(0x80000022,48,0,0,0,0,0,0,0,0,80,4)
        with tempfile.TemporaryDirectory() as d:
            binary=Path(d)/"Runner"
            for data,expected in ((h(16)+direct+b"\x01abc",(48,4)),(h(48)+compat+b"\x01abc",(80,4))):
                binary.write_bytes(data);self.assertEqual(runtime.export_trie(binary),expected)
            binary.write_bytes(h(16,cpu=0x01000007)+direct+b"\x01abc")
            self.assertEqual(runtime.export_trie(binary,"x86_64"),(48,4))
            with self.assertRaises(ValueError):runtime.export_trie(binary,"arm64")
            with self.assertRaises(ValueError):runtime.export_trie(binary,"arm64e")
            binary.write_bytes(h(16)+direct+b"\x01abc")
            with self.assertRaises(ValueError):runtime.export_trie(binary,"x86_64")
            for data in (h(16)+direct+b"\0"*4, h(16)+direct, h(16,cpu=7)+direct+b"\x01abc",
                         h(16,typ=6)+direct+b"\x01abc", h(16)+pack(0x80000033,16,10000,4)+b"\x01abc",
                         h(16)+pack(0x80000033,16,48,0)+b"\x01abc"):
                binary.write_bytes(data)
                with self.assertRaises(ValueError):runtime.export_trie(binary)
