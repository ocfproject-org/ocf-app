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

class ProofFailure(ValueError):
    """Only fixed semantic witness labels and bounded numeric facts."""
    def __init__(self,reason,**facts):
        super().__init__(reason);self.reason=reason;self.facts=facts

def require(ok,reason='PAYLOAD_SOURCE_GUARD',**facts):
    if not ok:raise ProofFailure(reason,**facts)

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
    require(app.name=='OCF.app' and app.resolve(strict=True)==app.absolute(),'APP_PATH_NOT_CANONICAL')
    info=app/'Contents/Info.plist'
    require(info.is_file() and not info.is_symlink(),'APP_INFO_MISSING_OR_LINK')
    require(plistlib.loads(info.read_bytes()).get('LSApplicationCategoryType')==CATEGORY,'APP_CATEGORY_MISMATCH')
    result={}
    for path in entries(app):
        rel=path.relative_to(app).as_posix()
        require('\t' not in rel and '\n' not in rel and '\r' not in rel,'APP_ENTRY_NAME_UNREPRESENTABLE')
        mode=path.lstat().st_mode
        if stat.S_ISLNK(mode):
            target=path.resolve(strict=True)
            require(target==app or app in target.parents,'APP_LINK_ESCAPES_BUNDLE')
        else:
            require(stat.S_IMODE(mode)==public_mode(mode),'APP_ENTRY_MODE_NOT_PUBLIC',mode=oct(stat.S_IMODE(mode)),entry_kind='directory' if stat.S_ISDIR(mode) else 'regular',signature_resource=('_CodeSignature' in path.parts))
        result[rel]=(stat.S_IFMT(mode),stat.S_IMODE(mode))
    require(len(result)>1,'APP_EMPTY')
    return result

def verify_bom(app,expanded,runner=subprocess.run):
    expected=verify_app(app)
    # Restrict to the sole expanded component containing the verified payload.
    require(app.parent.name=='Payload' and expanded.resolve(strict=True)==expanded.absolute() and expanded in app.parents,'BOM_PAYLOAD_LOCATION')
    boms=[p for p in expanded.rglob('Bom') if p.is_file() and not p.is_symlink()]
    require(len(boms)==1 and boms[0].parent==app.parent.parent,'BOM_COMPONENT_LOCATION',bom_count=len(boms),matches_payload_parent=(len(boms)==1 and boms[0].parent==app.parent.parent))
    try:
        proc=runner(['/usr/bin/lsbom','-p','fmug',str(boms[0])],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,check=True)
    except subprocess.CalledProcessError as e:
        raise ProofFailure('BOM_TOOL_EXIT',exit_code=e.returncode) from None
    require(len(proc.stdout)<=32*1024*1024,'BOM_OUTPUT_TOO_LARGE')
    seen=set();owners=set();root_owned=0;component_root_seen=False
    for raw in proc.stdout.decode('utf-8').splitlines():
        cols=raw.split('\t')
        require(len(cols)==4,'BOM_ROW_FIELD_COUNT',columns=len(cols),row_number=len(seen)+1)
        name,mode,uid,gid=cols
        owner_valid=all(re.fullmatch(r'[0-9]{1,10}',v) and int(v)<2**32 for v in (uid,gid))
        if name=='.':
            # Xcode's native BOM tool can print an octal-zero component-root
            # placeholder: this is NOT an installed OCF.app entry. Accept
            # only this exact root path, once, with numeric ownership and
            # either its sentinel zero or a normal public directory mode.
            mode_valid=(mode=='0' or (bool(re.fullmatch(r'[0-7]{4,7}',mode)) and
                        stat.S_IFMT(int(mode,8))==stat.S_IFDIR and
                        stat.S_IMODE(int(mode,8))==public_mode(int(mode,8))))
            require(not component_root_seen and owner_valid and mode_valid,'BOM_COMPONENT_ROOT_FORMAT',
                    duplicate=component_root_seen,zero_sentinel=mode=='0',owner_valid=owner_valid)
            component_root_seen=True
            continue
        require(re.fullmatch(r'[0-7]{4,7}',mode) and owner_valid,
                'BOM_MODE_OR_OWNER_FORMAT',mode_length=len(mode),mode_is_octal=bool(re.fullmatch(r'[0-7]{1,10}',mode)),
                mode_zero_sentinel=mode=='0',uid_is_decimal=bool(re.fullmatch(r'[0-9]{1,10}',uid)),
                gid_is_decimal=bool(re.fullmatch(r'[0-9]{1,10}',gid)))
        require(name=='./OCF.app' or name.startswith('./OCF.app/'),'BOM_ENTRY_OUTSIDE_EXPECTED_PREFIX',
                plain_app_prefix=(name=='OCF.app' or name.startswith('OCF.app/')),
                root_dot_slash=(name=='./'),root_dot=(name=='.'),dot_slash_prefix=name.startswith('./'))
        rel='.' if name=='./OCF.app' else name[len('./OCF.app/'):]
        p=PurePosixPath(rel)
        require(not p.is_absolute() and '..' not in p.parts and str(p)==rel and rel in expected and rel not in seen,'BOM_ENTRY_IDENTITY_MISMATCH',exists_in_expansion=rel in expected,duplicate=rel in seen)
        seen.add(rel)
        m=int(mode,8)
        # Compare exact actual installed mode/type with the expanded payload.
        require((stat.S_IFMT(m),stat.S_IMODE(m))==expected[rel],'BOM_EXPANDED_MODE_MISMATCH',
                bom_type=oct(stat.S_IFMT(m)),expanded_type=oct(expected[rel][0]),
                bom_permissions=oct(stat.S_IMODE(m)),expanded_permissions=oct(expected[rel][1]))
        owners.add((int(uid),int(gid)))
        root_owned+=int(uid=='0')
    require(component_root_seen and seen==set(expected),'BOM_INCOMPLETE_APP_ENTRIES',component_root_seen=component_root_seen,seen_count=len(seen),expected_count=len(expected))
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
    except ProofFailure as error:
        import json
        print('MAC_STORE_PAYLOAD_PROOF_HELD '+json.dumps({'reason':error.reason,**error.facts},sort_keys=True,separators=(',',':')),file=sys.stderr)
        sys.exit('Mac payload category, ordinary-user permissions, or BOM verification failed. Private paths withheld.')
    except (ValueError,OSError,TypeError,KeyError,RuntimeError,plistlib.InvalidFileException,subprocess.SubprocessError):
        sys.exit('Mac payload category, ordinary-user permissions, or BOM verification failed. Private paths withheld.')
if __name__=='__main__':main()
