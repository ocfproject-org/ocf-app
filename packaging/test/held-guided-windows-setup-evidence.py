#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Dormant, read-only held Windows ordinary ZIP/Setup evidence primitives.

No CLI, packaging/install/launch operation, production controller, or result
admission. Future exact hosted route must independently qualify real binaries,
PE version/architecture, actual standard-account install state and UI.
"""
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import stat
import unicodedata
from zipfile import ZipFile

SDK_SHA = 'ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74'
SDK_SHA512_B64 = 'pDLSrpyma3xyOGXlw3Aowy7XceBdeJbukZzKLVdPCFvyfnn8PrCLylMn6c456ja0TcOOal8IdQCVONDRU2OGkw=='
SDK_FILES = {
    'build/native/include/WebView2.h':'include/WebView2.h',
    'build/native/include/WebView2EnvironmentOptions.h':'include/WebView2EnvironmentOptions.h',
    'build/native/x64/WebView2LoaderStatic.lib':'lib/WebView2LoaderStatic.lib',
}
VERSIONS = {'baseline':'0.1.0-alpha.60011+60011','guided':'0.1.0-alpha.60012+60012'}
GUIDED = 'data/ocf_guided/'
MARKER = 'ocf-install-channel.json'
MARKER_BYTES = b'{"schema":1,"channel":"github-install","platform":"windows","scope":"user","app_id":"OCFProject.OCF.Windows.User"}'
CRT = {'msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll'}
UNINSTALL = {'unins000.exe','unins000.dat'}
REQUIRED = {'ocf_preview.exe','ocf_engine.dll','flutter_windows.dll',
            'file_selector_windows_plugin.dll','data/app.so','data/icudtl.dat'}
HOST_MARK = b'org.ocfproject.ocf/desktop-guided-native'
PROOF_MARK = b'proofEvidence'
MAX_FILE = 512 << 20
MAX_BYTES = 2 << 30
MAX_FILES = 40000
RESERVED = re.compile(r'(?i)(?:CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|COM[1-9¹²³]|LPT[1-9¹²³])(?:\..*)?\Z')


def require(ok):
    if not ok:
        raise ValueError('held-windows-setup-evidence-mismatch')


def name_key(name):
    return unicodedata.normalize('NFC',name).casefold()


def clean_name(name):
    p=PurePosixPath(name)
    require(name and not p.is_absolute() and str(p)==name
            and all(part not in ('','.','..') and part[-1] not in (' ','.')
                    and not RESERVED.fullmatch(part)
                    and not any(c in '<>:"\\|?*' or ord(c)<32 for c in part)
                    for part in p.parts))
    return name


def identity_bytes(raw):
    require(len(raw)<=MAX_FILE)
    return len(raw),hashlib.sha256(raw).hexdigest()


def identity_stream(stream,size,limit=MAX_FILE):
    require(0<=size<=limit)
    h=hashlib.sha256();seen=0
    while block:=stream.read(1<<20):
        seen+=len(block);require(seen<=size);h.update(block)
    require(seen==size)
    return size,h.hexdigest()


def plain(path, directory=False):
    info=path.lstat()
    require(not stat.S_ISLNK(info.st_mode)
            and not getattr(info,'st_file_attributes',0)&0x400
            and (stat.S_ISDIR(info.st_mode) if directory else stat.S_ISREG(info.st_mode)))
    return info


def absent(path):
    try:path.lstat()
    except FileNotFoundError:return True
    return False

def file_identity(path,root):
    require(path.is_relative_to(root))
    for parent in path.parents:
        if parent==root:break
        plain(parent,True)
    info=plain(path)
    with path.open('rb') as stream:return identity_stream(stream,info.st_size)


def directory_inventory(root):
    root=Path(root);plain(root,True);root=root.resolve(strict=True)
    seen=set();files={};total=0
    for path in root.rglob('*'):
        name=clean_name(path.relative_to(root).as_posix())
        key=name_key(name)
        require(key not in seen and len(seen)<MAX_FILES);seen.add(key)
        info=path.lstat()
        if stat.S_ISDIR(info.st_mode):
            plain(path,True);continue
        value=file_identity(path,root);files[name]=value;total+=value[0]
        require(total<=MAX_BYTES)
    return files


def zip_inventory(package):
    """Read actual ZIP files by streaming; never extract or execute them."""
    package=Path(package);info=plain(package)
    require(0<info.st_size<=MAX_BYTES)
    files={};seen={};total=0
    with ZipFile(package) as archive:
        for row in archive.infolist():
            name=clean_name(row.filename[:-1] if row.is_dir() else row.filename)
            key=name_key(name)
            mode=(row.external_attr>>16)&0o170000
            require(key not in seen and len(seen)<MAX_FILES
                    and not row.external_attr&0x400
                    and mode in (0,stat.S_IFDIR if row.is_dir() else stat.S_IFREG)
                    and not row.flag_bits&1)
            seen[key]=(row.is_dir(),name)
            if row.is_dir():
                require(row.file_size==0);continue
            total+=row.file_size;require(total<=MAX_BYTES)
            with archive.open(row) as stream:
                files[name]=identity_stream(stream,row.file_size)
    # Reject file/directory ancestor collisions, including case aliases for
    # intermediate directories that were omitted from the ZIP directory list.
    dirs={}
    for _,name in seen.values():
        for parent in PurePosixPath(name).parents:
            if str(parent)=='.':continue
            p=str(parent);key=name_key(p)
            require(key not in seen or seen[key]==(True,p))
            require(key not in dirs or dirs[key]==p);dirs[key]=p
    require(REQUIRED<=files.keys() and not any(name_key(p) in
            {MARKER.casefold(),*(n.casefold() for n in UNINSTALL)} for p in files))
    return files


def sdk_notice_identities(archive):
    """Read only the exact already independently signature-qualified SDK.

    Re-derive the existing staging receipt's exact original bytes. This is
    not a fresh package signature verification or a production SDK pin.
    The future hosted caller must repeat its trusted signature gate.
    """
    import base64
    archive=Path(archive);info=plain(archive)
    require(info.st_size==8769233)
    raw=archive.read_bytes()
    require(hashlib.sha256(raw).hexdigest()==SDK_SHA
            and base64.b64encode(hashlib.sha512(raw).digest()).decode('ascii')==SDK_SHA512_B64)
    with ZipFile(archive) as z:
        rows=z.infolist();names={row.filename.casefold():row for row in rows}
        require(len(rows)==len(names))
        selected={}
        for source,dest in SDK_FILES.items():
            row=names[source.casefold()]
            require(not row.is_dir() and 0<row.file_size<=16<<20)
            selected[dest]=hashlib.sha256(z.read(row)).hexdigest()
        license_rows=[r for r in rows if '/' not in r.filename and
                      r.filename.casefold() in ('license.txt','license','license.md')]
        require(len(license_rows)==1 and 0<license_rows[0].file_size<=256<<10)
        license_raw=z.read(license_rows[0])
        selected['LICENSE.webview2.txt']=hashlib.sha256(license_raw).hexdigest()
    receipt={'schema':1,'package':'Microsoft.Web.WebView2','version':'1.0.2903.40',
             'archive_sha256':SDK_SHA,'files':selected,
             'signature_verified_by_this_script':False,'distribution_authorized':False}
    receipt_raw=(json.dumps(receipt,indent=2,sort_keys=True)+'\n').encode()
    return {'notices/webview2/LICENSE.webview2.txt':identity_bytes(license_raw),
            'notices/webview2/source-receipt.json':identity_bytes(receipt_raw)}


def reviewed_guided_files(source_root,sdk_archive):
    root=Path(source_root);plain(root,True);root=root.resolve(strict=True)
    assets='android/app/src/stillwater/assets/'
    mapping={'stillwater.html':assets+'stillwater/index.html',
             'light-box.html':assets+'stillwater-light-box/index.html',
             'paths.html':assets+'stillwater-paths/index.html',
             'protocol.js':'native/guided_desktop/protocol.js'}
    for scene in ('stillwater','stillwater-light-box','stillwater-paths'):
        leaves=['INTEGRATION.md','runtime-receipt.json']
        if scene!='stillwater':leaves+=['OFL-Cormorant.txt','OFL-DM-Sans.txt']
        for leaf in leaves:mapping[f'notices/{scene}/{leaf}']=f'docs/third-party/{scene}/{leaf}'
    expected={GUIDED+k:file_identity(root/v,root) for k,v in mapping.items()}
    expected.update({GUIDED+k:v for k,v in sdk_notice_identities(sdk_archive).items()})
    return expected


def guided_path_present(root):
    # Case-insensitive Windows identity even in portable POSIX fixtures.
    for data in Path(root).iterdir():
        if name_key(data.name)!='data':continue
        plain(data,True)
        if any(name_key(p.name)=='ocf_guided' for p in data.iterdir()):return True
    return False

def package_identity(package):
    with package.open('rb') as stream:
        return identity_stream(stream,plain(package).st_size,MAX_BYTES)

def verify_zip(package,bundle,source_root,sdk_archive,role,source):
    """Bind actual held ZIP to actual exact build output and proof assets."""
    require(role in VERSIONS and re.fullmatch(r'[a-f0-9]{40}',source))
    package=Path(package)
    require(package.name==f'ocf-held-guided-qualification-{role}.zip')
    before=package_identity(package)
    files=zip_inventory(package)
    require(files==directory_inventory(bundle))
    with ZipFile(package) as z:
        guided_dirs=[clean_name(r.filename[:-1]) for r in z.infolist() if r.is_dir()
                     and name_key(r.filename).startswith(GUIDED.casefold())]
        row=z.getinfo('ocf_preview.exe')
        require(0<row.file_size<=128<<20)
        runner=z.read(row)
    actual={k:v for k,v in files.items() if name_key(k).startswith(GUIDED.casefold())}
    if role=='guided':
        require(actual==reviewed_guided_files(source_root,sdk_archive)
                and HOST_MARK in runner and PROOF_MARK in runner
                and all(any(k.startswith(d+'/') for k in actual) for d in guided_dirs))
    else:
        require(not actual and not guided_dirs and HOST_MARK not in runner and PROOF_MARK not in runner)
        require(not guided_path_present(bundle))
    size,digest=package_identity(package)
    require((size,digest)==before)
    return files,{'source':source,'role':role,'syntheticVersion':VERSIONS[role],
                  'zipSha256':digest,'zipBytes':size,'files':len(files),
                  'runnerSha256':files['ocf_preview.exe'][1],
                  'distributionAuthorized':False}


def setup_expected(files,crt_directory):
    """Existing same Setup payload: ZIP + only missing app-local CRT + marker.

    Caller must independently qualify the actual MSVC CRT input and actual
    Setup builder/PE metadata. This function never builds or installs.
    """
    root=Path(crt_directory);plain(root,True);root=root.resolve(strict=True)
    expected=dict(files)
    require(MARKER not in expected and not UNINSTALL&expected.keys())
    for name in CRT:
        require(not any(name_key(k)==name.casefold() and k!=name for k in expected))
        if name not in expected:expected[name]=file_identity(root/name,root)
    expected[MARKER]=identity_bytes(MARKER_BYTES)
    return expected


def verify_installed(root,expected,guided):
    """Actual installed files must equal expected payload except own uninstaller.

    Actual Windows token, registry, shortcut, PE version, process closure,
    setup return code and app launch/UI are independent host observations.
    """
    actual=directory_inventory(root)
    require(UNINSTALL<=actual.keys() and all(actual[k][0]>0 for k in UNINSTALL))
    require({k:v for k,v in actual.items() if k not in UNINSTALL}==expected)
    require(all(k in actual for k in CRT) and actual[MARKER]==identity_bytes(MARKER_BYTES))
    folder=Path(root)/GUIDED
    if guided:
        require(any(k.startswith(GUIDED) for k in expected));plain(folder,True)
    else:
        require(not any(name_key(k).startswith(GUIDED.casefold()) for k in actual)
                and not guided_path_present(root))
    return {k:actual[k] for k in UNINSTALL}


def verify_removed(root):
    root=Path(root)
    if not absent(root):
        plain(root,True)
        require(not any(root.iterdir()))


def saved_profile(profile):
    """Actual saved guided options + separate synthetic user-owned sentinel."""
    root=Path(profile);plain(root,True);root=root.resolve(strict=True)
    require(root.name=='OCF Preview')
    return {key:file_identity(root/key,root)
            for key in ('stillwater-appearance-v1.json','labs-paths-v1.json','qa-synthetic.txt')}
