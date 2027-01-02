#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only evidence from the actual installed-host package, not Store admission."""
import argparse,hashlib,json,plistlib,re,subprocess
from pathlib import Path

CORE_REASONS={
    'NSPrivacyAccessedAPICategoryFileTimestamp':{'C617.1'},
    'NSPrivacyAccessedAPICategoryDiskSpace':{'E174.1'},
    'NSPrivacyAccessedAPICategorySystemBootTime':{'35F9.1'},
}
SYMBOL_PATTERNS={
    'NSPrivacyAccessedAPICategoryFileTimestamp':r'_(?:stat|lstat|fstat|getattrlist|fgetattrlist|fstatat)(?:\$[A-Z0-9_]+)?$',
    'NSPrivacyAccessedAPICategoryDiskSpace':r'_(?:statfs|fstatfs|statvfs|fstatvfs)(?:\$[A-Z0-9_]+)?$',
    'NSPrivacyAccessedAPICategorySystemBootTime':r'_(?:mach_absolute_time|mach_continuous_time|systemUptime)$',
    'NSPrivacyAccessedAPICategoryUserDefaults':r'_OBJC_CLASS_\$_NSUserDefaults$',
}
def require(ok,message):
    if not ok:raise ValueError(message)
def digest(path):
    h=hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda:f.read(1024*1024),b''):h.update(block)
    return h.hexdigest()
def hints(lines):
    result={}
    for line in lines:
        symbol=line.split()[-1] if line.split() else ''
        for category,pattern in SYMBOL_PATTERNS.items():
            if re.fullmatch(pattern,symbol):result.setdefault(category,set()).add(symbol)
    return {k:sorted(v) for k,v in sorted(result.items())}
def covered(manifest):
    rows=manifest.get('NSPrivacyAccessedAPITypes',[])
    actual={row['NSPrivacyAccessedAPIType']:set(row['NSPrivacyAccessedAPITypeReasons']) for row in rows}
    require(all(c in actual and reasons<=actual[c] for c,reasons in CORE_REASONS.items()),'Actual package manifest missing reviewed Sources sandbox file/disk/elapsed-time reason coverage')
    return actual
def candidates(build):
    for app in build.rglob('*.app'):
        for info,resources,executable_dir in [
            (app/'Info.plist',app,app),
            (app/'Contents/Info.plist',app/'Contents/Resources',app/'Contents/MacOS')]:
            if not info.is_file():continue
            metadata=plistlib.loads(info.read_bytes())
            if metadata.get('CFBundlePackageType')!='APPL':continue
            executable=executable_dir/metadata.get('CFBundleExecutable','')
            manifest=resources/'PrivacyInfo.xcprivacy'
            if executable.is_file() and manifest.is_file():yield app,executable,manifest
def native_binding(binary):
    found={'transport':False,'sdk':False}
    with subprocess.Popen(['nm','-a',str(binary)],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True) as p:
        for line in p.stdout:
            if 'OCFSourceTransport' in line:found['transport']=True
            if 'MegaApi' in line:found['sdk']=True
        require(p.wait()==0,'Could not inspect actual package executable symbols')
    return all(found.values())
def audit(root,source,platform):
    require(re.fullmatch('[a-f0-9]{40}',source),'Exact source required')
    build=root/'build'/('ios/iphonesimulator' if platform=='ios' else 'macos/Build/Products')
    matches={(digest(binary),digest(manifest)):(app,binary,manifest) for app,binary,manifest in candidates(build) if native_binding(binary)}
    require(len(matches)==1,'Expected one actual app executable identity linking Sources transport and official MEGA SDK')
    app,binary,manifest_path=next(iter(matches.values()))
    manifest=plistlib.loads(manifest_path.read_bytes());reasons=covered(manifest)
    imports=subprocess.check_output(['nm','-u',str(binary)],text=True)
    observed=hints(imports.splitlines())
    return {'schema':1,'source':source,'platform':platform,'actual_linked_apple_sources_sdk':True,'app_executable_sha256':digest(binary),'privacy_manifest_sha256':digest(manifest_path),'sdk_revision':'c9b4bb1648595a27a566f0854694332bca58dd78','required_reason_import_symbol_hints':observed,
        'manifest_required_reasons':{k:sorted(v) for k,v in sorted(reasons.items())},
        'additional_reason_review_required':sorted(set(observed)-set(reasons)),
        'manifest_tracking_declared':manifest.get('NSPrivacyTracking'),
        'manifest_collected_data_types':[r.get('NSPrivacyCollectedDataType') for r in manifest.get('NSPrivacyCollectedDataTypes',[])],
        'network_collection_verified':False,'provider_retention_documented':True,
        'privacy_labels_ready_for_store':False,'scope':'actual debug package SDK presence and source-specific required-reason hints; not complete privacy report, tracking determination, signed-store or remote-provider proof'}
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--root',type=Path,required=True);p.add_argument('--source',required=True);p.add_argument('--platform',choices=('ios','macos'),required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args()
    try:args.output.write_text(json.dumps(audit(args.root,args.source,args.platform),indent=2,sort_keys=True)+'\n')
    except (OSError,ValueError,KeyError,subprocess.CalledProcessError) as e:p.error(str(e))
