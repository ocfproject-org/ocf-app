#!/usr/bin/env python3
"""Additional held standard Apple package guards; not a privacy/legal admission."""
import argparse
from pathlib import Path
import plistlib
import sys

CATEGORIES = {"public.app-category.healthcare-fitness", "public.app-category.lifestyle"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def plist(path):
    require(path.is_file() and not path.is_symlink(), "Expected regular packaged/source plist")
    value = plistlib.loads(path.read_bytes())
    require(isinstance(value,dict), "Expected plist dictionary")
    return value


def privacy(source, packaged):
    expected, actual = plist(source), plist(packaged)
    require(type(expected.get('NSPrivacyTracking')) is bool and
            all(isinstance(expected.get(k),list) for k in ('NSPrivacyTrackingDomains','NSPrivacyCollectedDataTypes','NSPrivacyAccessedAPITypes')),
            'Malformed reviewed app privacy manifest')
    require(actual == expected,'Actual packaged app privacy manifest differs from reviewed source')
    # Exact app-owned plist equality is not the transitive SDK audit or an App Privacy label.


def standard_info(info_path):
    info=plist(info_path)
    require(info.get('TFInternalTestingOnly',False) is False,'Internal-only or ambiguous Apple package cannot enter standard Store route')


def category(source, packaged=None):
    expected=plist(source).get('LSApplicationCategoryType')
    require(expected in CATEGORIES,'No separately reviewed Mac category in source; owner choice and App Store record review required')
    if packaged is not None:
        require(plist(packaged).get('LSApplicationCategoryType')==expected,'Actual Mac category differs from reviewed source')


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('operation',choices=('privacy','standard-info','category'))
    ap.add_argument('source',type=Path)
    ap.add_argument('packaged',type=Path,nargs='?')
    args=ap.parse_args()
    if args.operation=='privacy':
        require(args.packaged is not None,'Packaged privacy path required');privacy(args.source,args.packaged)
    elif args.operation=='standard-info':
        require(args.packaged is None,'Expected one signed Info.plist');standard_info(args.source)
    else: category(args.source,args.packaged)


if __name__=='__main__':
    try:main()
    except (ValueError,OSError,TypeError,plistlib.InvalidFileException):sys.exit('Standard Apple package guard refused missing, malformed or mismatched evidence')
