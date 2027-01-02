#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import sys,re
work,out=map(Path,sys.argv[1:3]);phase=sys.argv[3]
out.mkdir(parents=True,exist_ok=True)
candidates=list(work.glob('*.log'))+list(work.glob('build-*/vcpkg-manifest-install.log'))
buildtrees=work/'vcpkg/buildtrees'
if buildtrees.is_dir():
    errors=[p for p in buildtrees.rglob('*.log') if p.is_file() and (p.name.endswith('-err.log') or 'error' in p.name.lower())]
    errors.sort(key=lambda p:(p.name.startswith('patch-'),-p.stat().st_mtime))
    candidates+=errors[:8]
    icu=buildtrees/'icu'
    if icu.is_dir():
        primary=[p for p in icu.rglob('*.log') if p.is_file() and not p.name.startswith('patch-')]
        candidates+=sorted(primary,key=lambda p:p.stat().st_mtime,reverse=True)[:6]
total=0
for index,file in enumerate(dict.fromkeys(candidates)):
    if not file.is_file():continue
    lines=file.read_text(errors='replace').splitlines()
    selected=set(range(min(60,len(lines))))|set(range(max(0,len(lines)-45),len(lines)))
    error_context=set()
    for i,line in enumerate(lines):
        if re.search(r'error:|failed|fatal|could not|not found|assertion| requires |CMake Error',line,re.I):error_context.update(range(max(0,i-3),min(len(lines),i+4)))
    selected.update(sorted(error_context)[:140])
    data='\n'.join(lines[i] for i in sorted(selected)).replace(str(work),'<owned-sdk-stage>')
    encoded=data.encode()[:150000]
    if total+len(encoded)>2*1024*1024:break
    total+=len(encoded)
    name=f'{index:02d}-{file.name}'
    (out/name).write_bytes(encoded)
    print('---',name,'---',file=sys.stderr);print(data[-18000:],file=sys.stderr)
(out/'terminal.txt').write_text(phase+' failed\n')
