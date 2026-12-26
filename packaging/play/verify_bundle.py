#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Signature-only changes, exact bundle manifest and payload verification."""
from pathlib import Path
import hashlib
import re
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipFile

from publisher import Hold, require, decode, sha_file, stream_digest

SIG = re.compile(r"META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC))\Z", re.I)
A = "{http://schemas.android.com/apk/res/android}"


def members(path):
    result = {}
    with ZipFile(path) as z:
        require(len(z.namelist()) == len(set(z.namelist())), "Duplicate AAB entry")
        for info in z.infolist():
            if not info.is_dir() and not SIG.fullmatch(info.filename):
                with z.open(info) as stream:
                    result[info.filename] = stream_digest(stream)
    return result


def verify(unsigned, signed, manifest, candidate):
    require(sha_file(unsigned) == candidate["unsigned_sha256"], "Unsigned AAB receipt changed")
    require(members(unsigned) == members(signed), "Signing changed AAB payload")
    root = ET.parse(manifest).getroot()
    require(root.get("package") == "org.ocfproject.ocf" and
            root.get(A + "versionName") == candidate["version"]
            and root.get(A + "versionCode") == str(candidate["build"])
            and root.find("application").get(A + "label") == "Open Consciousness Functions"
            and root.find("uses-sdk").get(A + "minSdkVersion") == "24",
            "Wrong signed ordinary Play application identity")
    return sha_file(signed)


if __name__ == "__main__":
    try:
        print(verify(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]),
                     decode(Path(sys.argv[4]).read_bytes())))
    except (Hold, OSError, ValueError, KeyError, IndexError, AttributeError):
        sys.exit("Signed AAB payload or manifest verification failed")
