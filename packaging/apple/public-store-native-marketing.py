#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Stamp the exact existing Store marketing version in disposable source before signing.

Flutter pads Apple build-name to three components. The existing editable Store
version is 1.0, so the app target must carry that exact literal. The normal
Flutter build number and in-app alpha version remain unchanged. Never edit an
archive, exported signed package, project checkout or historical release.
"""
import argparse
from pathlib import Path
import plistlib


def stamp(root, platform):
    if platform not in ('ios','macos') or (root/'.git').exists():
        raise ValueError('Only disposable archived Apple product source is admitted')
    path=root/platform/'Runner'/'Info.plist'
    if not path.is_file() or path.is_symlink():raise ValueError('Missing exact Runner plist')
    before=plistlib.loads(path.read_bytes())
    if before.get('CFBundleShortVersionString')!='$(FLUTTER_BUILD_NAME)' or before.get('CFBundleVersion')!='$(FLUTTER_BUILD_NUMBER)':
        raise ValueError('Unexpected historic marketing or build version source')
    after=dict(before);after['CFBundleShortVersionString']='1.0'
    encoded=plistlib.dumps(after,sort_keys=False)
    if plistlib.loads(encoded)!=after:raise ValueError('Invalid native metadata')
    path.write_bytes(encoded)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root',type=Path);parser.add_argument('platform',choices=('ios','macos'))
    args=parser.parse_args();stamp(args.root,args.platform)
    print('Exact Store marketing version 1.0 staged before archive; build identity unchanged')
