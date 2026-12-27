#!/usr/bin/env python3
"""Check the exact Apple Mac installer critical extensions before a supplemental chain check.

Apple WWDR CPS section 4.11.6 defines these critical extensions. The actual
macOS pkgutil trust/signature and exact leaf hash still decide admission.
"""
import sys
from pathlib import Path

EXPECTED = {
    bytes.fromhex('551d13'): bytes.fromhex('3000'),
    bytes.fromhex('551d25'): bytes.fromhex('300b06092a864886f763640409'),
    bytes.fromhex('551d0f'): bytes.fromhex('03020780'),
    bytes.fromhex('2a864886f76364060108'): bytes.fromhex('0500'),
}


def require(value):
    if not value:
        raise ValueError('Invalid installer critical-extension profile')


def tlvs(data):
    i = 0
    while i < len(data):
        require(i + 2 <= len(data))
        tag, length = data[i:i+2]
        i += 2
        require(tag & 31 != 31)
        if length & 128:
            count = length & 127
            require(0 < count <= 4 and i+count <= len(data) and data[i] != 0)
            length = int.from_bytes(data[i:i+count], 'big')
            i += count
            require(length >= 128)
        require(i+length <= len(data))
        yield tag, data[i:i+length]
        i += length


def one(data, tag):
    rows = list(tlvs(data))
    require(len(rows) == 1 and rows[0][0] == tag)
    return rows[0][1]


def verify_leaf(der):
    require(0 < len(der) <= 65536)
    certificate = list(tlvs(one(der, 0x30)))
    require([r[0] for r in certificate] == [0x30, 0x30, 0x03])
    tbs = list(tlvs(certificate[0][1]))
    ext = [r[1] for r in tbs if r[0] == 0xa3]
    require(len(ext)==1)
    found, seen = {}, set()
    for tag, payload in tlvs(one(ext[0], 0x30)):
        require(tag==0x30)
        fields=list(tlvs(payload));require(len(fields) in (2,3))
        require(fields[0][0]==6 and fields[-1][0]==4 and fields[0][1])
        oid=fields[0][1];require(oid not in seen);seen.add(oid)
        if len(fields)==3:
            require(fields[1]==(1,b'\xff'))
            found[oid]=fields[-1][1]
    require(found==EXPECTED)


if __name__ == '__main__':
    try:
        verify_leaf(Path(sys.argv[1]).read_bytes())
        print('APPLE_INSTALLER_EXACT_CRITICAL_EXTENSION_PROFILE_VERIFIED')
    except (OSError,IndexError,ValueError):
        sys.exit('Apple installer critical extension profile rejected; no trust override')
