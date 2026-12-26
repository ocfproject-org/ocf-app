#!/usr/bin/env python3
"""Compare each exact admitted Apple native permission resource to source."""
import argparse
import ast
from pathlib import Path
import plistlib
import re
import subprocess
import sys


def require(value,message):
    if not value:raise ValueError(message)


def source_locales(root):
    # Read the immutable product's exact pinned locale tuple without executing
    # it or maintaining a stale separate Apple-specific language list.
    tree=ast.parse((root/'packaging/regular-locale-payload.py').read_text())
    hits=[node.value for node in tree.body if isinstance(node,ast.Assign) and any(isinstance(target,ast.Name) and target.id=='LOCALES' for target in node.targets)]
    require(len(hits)==1,'Missing exact product locale constant')
    locales=ast.literal_eval(hits[0]);require(isinstance(locales,tuple) and bool(locales) and all(isinstance(x,str) and re.fullmatch(r'[a-z]{2,3}(?:-[A-Za-z]{2,8})?',x) for x in locales) and len(set(locales))==len(locales) and 'en' not in locales,'Malformed exact product locales')
    return ('en',)+locales


def read_strings(path,run=subprocess.run):
    require(path.is_file() and not path.is_symlink(),'Missing native localized permission file')
    # Xcode can compile OpenStep text .strings to binary plist; compare actual
    # semantic dictionary with the exact source, not raw representation bytes.
    result=run(['plutil','-convert','xml1','-o','-',str(path)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Malformed native localized permission file')
    obj=plistlib.loads(result.stdout)
    require(isinstance(obj,dict) and isinstance(obj.get('NSMicrophoneUsageDescription'),str) and bool(obj['NSMicrophoneUsageDescription'].strip()),'Native microphone purpose missing')
    return obj


def verify(root,app,platform,reader=read_strings):
    require(platform in ('ios','macos'),'Unknown Apple native platform')
    source=root/platform/'Runner';resources=app if platform=='ios' else app/'Contents/Resources'
    for lang in source_locales(root):
        rel=Path(f'{lang}.lproj')/'InfoPlist.strings'
        require(reader(source/rel)==reader(resources/rel),f'Native localized permission source mismatch: {lang}')
        print(f'APPLE_NATIVE_PERMISSION_SOURCE_MATCH {lang}')


def main():
    ap=argparse.ArgumentParser();ap.add_argument('product_source',type=Path);ap.add_argument('packaged_app',type=Path);ap.add_argument('platform',choices=('ios','macos'));a=ap.parse_args();verify(a.product_source,a.packaged_app,a.platform)

if __name__=='__main__':
    try:main()
    except (ValueError,OSError,TypeError,SyntaxError,plistlib.InvalidFileException):sys.exit('Exact Apple native localized permission resource verification failed')
