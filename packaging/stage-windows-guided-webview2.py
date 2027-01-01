#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Stage only pinned, pre-audited WebView2 x64 SDK headers/static loader.

No fetching or executing third-party code. The caller supplies an independently
verified official NuGet archive and its reviewed SHA256. NuGet signature,
license and source/dependency review are required separately before release.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import stat
import tempfile
import xml.etree.ElementTree as ET
import zipfile

VERSION = "1.0.2903.40"
FILES = {
    "build/native/include/WebView2.h": "include/WebView2.h",
    "build/native/include/WebView2EnvironmentOptions.h": "include/WebView2EnvironmentOptions.h",
    "build/native/x64/WebView2LoaderStatic.lib": "lib/WebView2LoaderStatic.lib",
}
NUSPEC = "Microsoft.Web.WebView2.nuspec"


def stage(archive, expected, destination):
    if not re.fullmatch("[a-f0-9]{64}", expected) or not archive.is_file() or archive.is_symlink():
        raise ValueError("Explicit SHA256 and regular reviewed NuGet package required")
    if archive.stat().st_size > 32 * 1024 * 1024:
        raise ValueError("Unexpectedly large SDK archive")
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    if digest != expected:
        raise ValueError("SDK archive digest mismatch")
    with zipfile.ZipFile(archive) as z:
        rows = z.infolist()
        names = [r.filename.casefold() for r in rows]
        if len(names) != len(set(names)) or z.testzip() is not None:
            raise ValueError("Duplicate or corrupt SDK archive member")
        for r in rows:
            p = PurePosixPath(r.filename)
            if p.is_absolute() or ".." in p.parts or "\\" in r.filename or ":" in r.filename:
                raise ValueError("Unsafe SDK archive member")
            mode = (r.external_attr >> 16) & 0o170000
            if mode not in (0, stat.S_IFREG, stat.S_IFDIR):
                raise ValueError("Nonregular SDK archive member")
        if NUSPEC.casefold() not in names or ".signature.p7s" not in names:
            raise ValueError("Expected signed NuGet package metadata")
        members = {r.filename.casefold(): r for r in rows}
        root = ET.fromstring(z.read(members[NUSPEC.casefold()]))
        metadata = {c.tag.rsplit("}",1)[-1]: c.text for c in root.findall(".//{*}metadata/*")}
        if metadata.get("id") != "Microsoft.Web.WebView2" or metadata.get("version") != VERSION:
            raise ValueError("SDK identity/version mismatch")
        # Read only selected runtime SDK inputs, not other architectures,
        # executable build scripts, examples or generated package targets.
        selected = {}
        for source,target in FILES.items():
            row = members.get(source.casefold())
            if not row or row.is_dir() or not 0 < row.file_size <= 16 * 1024 * 1024:
                raise ValueError("Missing/bounded SDK input")
            selected[target] = z.read(row)
        # Preserve the original package's redistribution notice. Accept only
        # known top-level filename spellings; no path from package metadata.
        licenses = [r for r in rows if "/" not in r.filename and
                    r.filename.casefold() in ("license.txt","license","license.md")]
        if len(licenses) != 1 or not 0 < licenses[0].file_size <= 256 * 1024:
            raise ValueError("Expected one upstream SDK license text")
        selected["LICENSE.webview2.txt"] = z.read(licenses[0])
    receipt = {"schema": 1, "package": "Microsoft.Web.WebView2", "version": VERSION,
               "archive_sha256": digest,
               "files": {k: hashlib.sha256(v).hexdigest() for k,v in sorted(selected.items())},
               "signature_verified_by_this_script": False,
               "distribution_authorized": False}
    selected["source-receipt.json"] = (json.dumps(receipt,indent=2,sort_keys=True)+"\n").encode()
    if destination.exists():
        if destination.is_symlink() or not destination.is_dir():
            raise ValueError("Invalid SDK stage")
        entries=list(destination.rglob("*"))
        if any(p.is_symlink() for p in entries):raise ValueError("Symlinked SDK stage")
        actual = {str(p.relative_to(destination)).replace("\\","/") for p in entries if p.is_file()}
        if actual != set(selected) or any((destination/k).is_symlink() or (destination/k).read_bytes()!=v for k,v in selected.items()):
            raise ValueError("Existing SDK stage differs from reviewed inputs")
        return receipt
    # Transactional build-local stage. No files outside destination.
    with tempfile.TemporaryDirectory(prefix=".guided-webview2-",dir=destination.parent) as temp:
        stage_root = Path(temp)/"sdk"; stage_root.mkdir()
        for k,v in selected.items():
            target=stage_root/k; target.parent.mkdir(parents=True,exist_ok=True)
            target.write_bytes(v)
        stage_root.rename(destination)
    return receipt


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("archive",type=Path);p.add_argument("sha256");p.add_argument("destination",type=Path)
    args=p.parse_args();stage(args.archive,args.sha256,args.destination)

if __name__=="__main__":
    main()
