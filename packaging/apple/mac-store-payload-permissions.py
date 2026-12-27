#!/usr/bin/env python3
"""New Mac Store payload admission: category and ordinary-user modes, no signing."""
import argparse
import os
from pathlib import Path, PurePosixPath
import plistlib
import re
import stat
import subprocess
import sys

CATEGORY='public.app-category.healthcare-fitness'

def require(ok):
    if not ok:raise ValueError('Mac payload permission/category proof failed')

def entries(root):
    require(root.is_dir() and not root.is_symlink())
    yield root
    # os.walk with followlinks=False never descends through a symlink.
    for base,dirs,files in os.walk(root,followlinks=False,onerror=lambda e: (_ for _ in ()).throw(e)):
        for n in dirs+files:
            yield Path(base)/n

def public_mode(mode):
    kind=stat.S_IFMT(mode);bits=stat.S_IMODE(mode)
    require(not bits&0o7000)
    if kind==stat.S_IFDIR:return bits|0o555
    require(kind==stat.S_IFREG)
    return bits|0o444|(0o111 if bits&0o111 else 0)

def normalize_source(work,private):
    # Only the exact disposable product tree under our private runner scratch.
    # Never follow symlinks, modify shared hardlinks, or touch the parent.
    runner=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    private=private.absolute()
    require(private.parent.resolve(strict=True)==runner and private.resolve(strict=True)==private and
            re.fullmatch(r'ocf-mac-native-v2\.[A-Za-z0-9]+|ocf-mac-app-store',private.name) and
            private.stat().st_uid==os.getuid() and stat.S_IMODE(private.stat().st_mode)==0o700)
    work=work.absolute()
    require(work.parent==private and work.name=='public-product' and work.resolve(strict=True)==work and
            not (work/'.git').exists())
    changed=0
    for path in entries(work):
        info=path.lstat()
        if stat.S_ISLNK(info.st_mode):continue
        require(info.st_uid==os.getuid())
        desired=public_mode(info.st_mode)
        if desired!=stat.S_IMODE(info.st_mode):
            # Never alter regular files sharing an inode with another path.
            require(stat.S_ISDIR(info.st_mode) or info.st_nlink==1)
            fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
            try:
                check=os.fstat(fd)
                require((check.st_dev,check.st_ino,check.st_mode,check.st_nlink)==
                        (info.st_dev,info.st_ino,info.st_mode,info.st_nlink))
                os.fchmod(fd,desired)
            finally:os.close(fd)
            changed+=1
    return changed

def verify_app(app):
    require(app.name=='OCF.app' and app.resolve(strict=True)==app.absolute())
    info=app/'Contents/Info.plist'
    require(info.is_file() and not info.is_symlink())
    require(plistlib.loads(info.read_bytes()).get('LSApplicationCategoryType')==CATEGORY)
    result={}
    for path in entries(app):
        rel=path.relative_to(app).as_posix()
        require('\t' not in rel and '\n' not in rel and '\r' not in rel)
        mode=path.lstat().st_mode
        if stat.S_ISLNK(mode):
            target=path.resolve(strict=True)
            require(target==app or app in target.parents)
        else:
            require(stat.S_IMODE(mode)==public_mode(mode))
        result[rel]=(stat.S_IFMT(mode),stat.S_IMODE(mode))
    require(len(result)>1)
    return result

def verify_bom(app,expanded,runner=subprocess.run):
    expected=verify_app(app)
    # Restrict to the sole expanded component containing the verified payload.
    require(app.parent.name=='Payload' and expanded.resolve(strict=True)==expanded.absolute() and expanded in app.parents)
    boms=[p for p in expanded.rglob('Bom') if p.is_file() and not p.is_symlink()]
    require(len(boms)==1 and boms[0].parent==app.parent.parent)
    proc=runner(['/usr/bin/lsbom','-p','fmug',str(boms[0])],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,check=True)
    require(len(proc.stdout)<=32*1024*1024)
    seen=set();owners=set();root_owned=0
    for raw in proc.stdout.decode('utf-8').splitlines():
        cols=raw.split('\t')
        require(len(cols)==4)
        name,mode,uid,gid=cols
        require(re.fullmatch(r'[0-7]{4,7}',mode) and all(re.fullmatch(r'[0-9]{1,10}',v) and int(v)<2**32 for v in (uid,gid)))
        if name=='.':continue # component root, not installed app
        require(name=='./OCF.app' or name.startswith('./OCF.app/'))
        rel='.' if name=='./OCF.app' else name[len('./OCF.app/'):]
        p=PurePosixPath(rel)
        require(not p.is_absolute() and '..' not in p.parts and str(p)==rel and rel in expected and rel not in seen)
        seen.add(rel)
        m=int(mode,8)
        # Compare exact actual installed mode/type with the expanded payload.
        require((stat.S_IFMT(m),stat.S_IMODE(m))==expected[rel])
        owners.add((int(uid),int(gid)))
        root_owned+=int(uid=='0')
    require(seen==set(expected))
    return {'entries':len(seen),'ownership_pair_count':len(owners),'root_owned_entries':root_owned,
            'ordinary_user_readable':True,'category':CATEGORY}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action',choices=('normalize-source','verify-app','verify-bom'))
    parser.add_argument('paths',nargs='+',type=Path)
    ns=parser.parse_args()
    try:
        if ns.action=='normalize-source':
            require(len(ns.paths)==2)
            count=normalize_source(*ns.paths)
            print('MAC_PUBLIC_BUILD_SOURCE_NORMALIZED_PRE_SIGNING',count)
        elif ns.action=='verify-app':
            require(len(ns.paths)==1)
            rows=verify_app(ns.paths[0])
            print('MAC_STORE_PAYLOAD_CATEGORY_AND_NONROOT_MODES_PASS',CATEGORY,len(rows))
        else:
            require(len(ns.paths)==2)
            import json
            print('MAC_STORE_PACKAGE_BOM_OWNERSHIP_MODES_PASS '+json.dumps(verify_bom(*ns.paths),sort_keys=True,separators=(',',':')))
    except (ValueError,OSError,TypeError,KeyError,RuntimeError,plistlib.InvalidFileException,subprocess.SubprocessError):
        sys.exit('Mac payload category, ordinary-user permissions, or BOM verification failed. Private paths withheld.')
if __name__=='__main__':main()
