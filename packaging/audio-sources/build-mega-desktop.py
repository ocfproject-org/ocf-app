#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Build one native desktop Sources bridge from exact separately owned official SDK/vcpkg trees."""
import argparse, hashlib, json, os, platform, shutil, subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
PINS={'sdk':'c9b4bb1648595a27a566f0854694332bca58dd78','vcpkg':'9e593bb18ea69cc5095e012465dcd675a822ed0d'}
def run(args,**kw):subprocess.run([str(x) for x in args],check=True,**kw)
def git(path,*args):return subprocess.check_output(['git','-C',str(path),*args],text=True).strip()
def digest(path):
    value=hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda:f.read(1024*1024),b''):value.update(block)
    return value.hexdigest()
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('sdk','vcpkg','work'):p.add_argument('--'+name,type=Path,required=True)
    p.add_argument('--libsecret-header-root',type=Path);p.add_argument('--jobs',type=int,default=4)
    a=p.parse_args();sdk=a.sdk.resolve();vcpkg=a.vcpkg.resolve();work=a.work.resolve();work.mkdir(parents=True,exist_ok=True)
    for key,path in [('sdk',sdk),('vcpkg',vcpkg)]:
        if git(path,'rev-parse','HEAD')!=PINS[key] or git(path,'status','--porcelain','--untracked-files=no'):raise SystemExit('Official source revision/cleanliness mismatch')
    if platform.machine().lower() not in ('x86_64','amd64'):raise SystemExit('Desktop candidate SDK currently x64 only')
    windows=platform.system()=='Windows';target='windows' if windows else 'linux'
    if platform.system() not in ('Windows','Linux'):raise SystemExit('Unsupported desktop host')
    if not 1<=a.jobs<=8:raise SystemExit('Invalid build concurrency')
    build=work/'build';dist=work/'bridge';installed=work/'vcpkg-installed'
    if dist.exists():raise SystemExit('Refusing existing bridge artifact directory')
    source=git(ROOT,'rev-parse','HEAD');input_dir=ROOT/'native/audio_sources'
    source_files={f.relative_to(ROOT).as_posix():digest(f) for f in sorted(input_dir.iterdir()) if f.is_file() and f.suffix in ('.h','.cpp','.txt')}
    env=os.environ.copy();env['VCPKG_MAX_CONCURRENCY']=str(a.jobs);env['VCPKG_ROOT']=str(vcpkg);env['VCPKG_DOWNLOADS']=str(work/'downloads');env['VCPKG_FEATURE_FLAGS']='manifests'
    (work/'downloads').mkdir(exist_ok=True);cache=work/'binary-cache';cache.mkdir(exist_ok=True);env['VCPKG_DEFAULT_BINARY_CACHE']=str(cache)
    exe=vcpkg/('vcpkg.exe' if windows else 'vcpkg')
    if not exe.exists():run([vcpkg/('bootstrap-vcpkg.bat' if windows else 'bootstrap-vcpkg.sh'),'-disableMetrics'],env=env,cwd=vcpkg)
    generator=['-G','Visual Studio 17 2022','-A','x64'] if windows else ['-G','Ninja']
    flags=['-S',ROOT/'native/audio_sources','-B',build,*generator,'-DCMAKE_BUILD_TYPE=Release',f'-DOCF_MEGA_SDK_SOURCE={sdk}',f'-DCMAKE_TOOLCHAIN_FILE={vcpkg}/scripts/buildsystems/vcpkg.cmake',f'-DVCPKG_ROOT={vcpkg}',f'-DVCPKG_TARGET_TRIPLET=x64-{target}-mega',f'-DVCPKG_MANIFEST_DIR={sdk}',f'-DVCPKG_INSTALLED_DIR={installed}',f'-DVCPKG_OVERLAY_TRIPLETS={sdk}/cmake/vcpkg_overlay_triplets',f'-DVCPKG_OVERLAY_PORTS={sdk}/cmake/vcpkg_overlay_ports','-DVCPKG_MANIFEST_FEATURES=use-openssl','-DVCPKG_MANIFEST_NO_DEFAULT_FEATURES=ON']
    if a.libsecret_header_root:
        if windows:raise SystemExit('Linux-only qualification option')
        flags.append(f'-DOCF_LIBSECRET_HEADER_ROOT={a.libsecret_header_root.resolve()}')
    run(['cmake',*flags],env=env);run(['cmake','--build',build,'--config','Release','--target','ocf_desktop_audio_sources','--parallel',str(a.jobs)],env=env)
    run(['cmake','--install',build,'--config','Release','--prefix',dist],env=env)
    filename='ocf_desktop_audio_sources.dll' if windows else 'libocf_desktop_audio_sources.so';binary=dist/filename
    if not binary.is_file():raise SystemExit('Native bridge output missing')
    notice=dist/'notices';ports=notice/'vcpkg';ports.mkdir()
    for item in sorted((installed/f'x64-{target}-mega'/'share').glob('*/copyright')):
        shutil.copyfile(item,ports/(item.parent.name+'.txt'))
    if not list(ports.iterdir()):raise SystemExit('Dependency notice inventory missing')
    if source_files!={f.relative_to(ROOT).as_posix():digest(f) for f in sorted(input_dir.iterdir()) if f.is_file() and f.suffix in ('.h','.cpp','.txt')}:raise SystemExit('Bridge inputs changed during build')
    receipt={'schema':1,'provider':'mega','app_source':source,'source_files':source_files,'sdk':PINS['sdk'],'vcpkg':PINS['vcpkg'],'target':target+'-x64','library':filename,'sha256':digest(binary),'notices':{f.relative_to(notice).as_posix():digest(f) for f in sorted(notice.rglob('*')) if f.is_file()}}
    (dist/'bridge-receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');print(json.dumps(receipt,sort_keys=True))
if __name__=='__main__':main()
