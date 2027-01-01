#!/usr/bin/env python3
"""Independently verify exact pinned Android MEGA SDK artifact sets."""
import argparse
import hashlib
import json
import pathlib
import re
import subprocess

SDK = "c9b4bb1648595a27a566f0854694332bca58dd78"
VCPKG = "9e593bb18ea69cc5095e012465dcd675a822ed0d"
JNI = "46f079b2a95c9210c17e037472408b12c4d5194032bf5eb241f7c041ee637900"
ABI = {
    "arm64-v8a": ("ELF64", "AArch64", 16384),
    "x86_64": ("ELF64", "Advanced Micro Devices X86-64", 16384),
    "armeabi-v7a": ("ELF32", "ARM", 4096),
}
def one(binary, abi):
    elfclass,machine,minimum=ABI[abi]
    assert binary.is_file() and not binary.is_symlink()
    assert {x.name for x in binary.parent.iterdir()} == {"libmega.so"}
    data=binary.read_bytes()
    assert not re.search(rb"/(?:home|Users|root)/[^\x00\r\n]+",data), "Private build-path strings in SDK"
    elf=subprocess.check_output(["readelf","-h",str(binary)],text=True)
    assert re.search(r"Class:\s+"+elfclass+r"\b",elf)
    assert re.search(r"Machine:\s+"+re.escape(machine)+r"\s*$",elf,re.M)
    segments=subprocess.check_output(["readelf","-lW",str(binary)],text=True)
    alignments=[int(s.split()[-1],16) for s in segments.splitlines() if s.strip().startswith("LOAD")]
    assert alignments and min(alignments)>=minimum
    notes=subprocess.check_output(["readelf","-n",str(binary)],text=True)
    raw_note=re.search(r"description data: ([0-9a-f ]+)",notes)
    assert raw_note
    note=bytes.fromhex(raw_note[1])
    assert int.from_bytes(note[:4],"little")==28
    assert note[4:68].rstrip(b"\0")==b"r27b" and note[68:132].rstrip(b"\0")==b"12297006"
    deps=subprocess.check_output(["readelf","-d",str(binary)],text=True)
    assert set(re.findall(r"Shared library: \[(.*?)\]",deps))<={"libc.so","libm.so","libdl.so","liblog.so"}
    syms=subprocess.check_output(["nm","-D","--defined-only",str(binary)],text=True)
    names=sorted({line.split()[-1] for line in syms.splitlines() if line.split() and line.split()[-1].startswith("Java_nz_mega_sdk_megaJNI_")})
    digest=hashlib.sha256(("\n".join(names)+"\n").encode()).hexdigest()
    assert digest==JNI,"SDK JNI wrapper mismatch"
    return dict(sdk_revision=SDK,vcpkg_revision=VCPKG,ndk="27.1.12297006",abi=abi,min_api=28,
                sha256=hashlib.sha256(data).hexdigest(),jni_sha256=digest,elf_load_alignment_min=minimum)
def verify_set(stage,abis,write=False):
    stage=stage.resolve(strict=True)
    assert abis and len(abis)==len(set(abis)) and set(abis)<=set(ABI)
    assert {x.name for x in (stage/"libs").iterdir()}==set(abis)
    records={a:one(stage/"libs"/a/"libmega.so",a) for a in sorted(abis)}
    actual=records[abis[0]] if len(abis)==1 else {"schema":1,"artifacts":records}
    path=stage/"receipt.json"
    if write:path.write_text(json.dumps(actual,indent=2,sort_keys=True)+"\n")
    else:assert json.loads(path.read_text())==actual,"SDK receipt mismatch"
    return actual
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("stage",type=pathlib.Path)
    p.add_argument("--abis",nargs="+",choices=ABI,required=True)
    p.add_argument("--write",action="store_true")
    a=p.parse_args()
    print(json.dumps(verify_set(a.stage,a.abis,a.write),sort_keys=True))
