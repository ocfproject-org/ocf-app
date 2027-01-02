#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Collect exact static libraries and system framework flags from link proof."""
import argparse
from pathlib import Path
import re
import shlex

p=argparse.ArgumentParser();p.add_argument('link',type=Path);p.add_argument('build',type=Path);p.add_argument('owned',type=Path);p.add_argument('archives',type=Path);p.add_argument('flags',type=Path);a=p.parse_args()
owned=a.owned.resolve();build=a.build.resolve();items=shlex.split(a.link.read_text());archives=[];flags=[];search=[]
def owned_file(file):
    resolved=file.resolve();assert resolved.is_file() and resolved.is_relative_to(owned),f'Non-owned static dependency: {file.name}'
    assert resolved.suffix=='.a';return resolved
def include(file):
    value=str(owned_file(file))
    if value not in archives:archives.append(value)
for i,item in enumerate(items):
    if item=='-L' and i+1<len(items):search.append(Path(items[i+1]))
    elif item.startswith('-L') and len(item)>2:search.append(Path(item[2:]))
for i,item in enumerate(items):
    if item.endswith('.a'):
        file=Path(item);include(file if file.is_absolute() else build/file)
    elif item=='-framework' and i+1<len(items):
        name=items[i+1];assert re.fullmatch(r'[A-Za-z0-9_]+',name);flags.extend(['-framework',name])
    elif item.startswith('-l') and len(item)>2:
        name=item[2:];assert re.fullmatch(r'[A-Za-z0-9_.+]+',name)
        possible=[(folder if folder.is_absolute() else build/folder)/('lib'+name+'.a') for folder in search]
        existing=next((f for f in possible if f.is_file() and f.resolve().is_relative_to(owned)),None)
        if existing:include(existing)
        else:
            # The actual arm64 tvOS device probe links -ldl successfully;
            # Apple resolves its system alias via the verified libSystem.
            # Keep the explicit allowlist rather than admitting arbitrary flags.
            assert name in {'c++','System','m','z','iconv','resolv','bz2','xml2','compression','sqlite3','dl'},f'Unexpected unowned library flag: {name}'
            flags.append(item)
assert any('libocf_tv_source_transport.a' in f for f in archives)
assert any('libSDKlib.a' in f for f in archives)
a.archives.write_text('\n'.join(archives)+'\n');a.flags.write_text(' '.join(flags)+'\n')
