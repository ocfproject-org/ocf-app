#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact installed package bytes, separate bounded representative UI result."""
import json,os,runpy,sys
from pathlib import Path
H=runpy.run_path(str(Path(__file__).with_name('held-guided-windows-setup-evidence.py')))
M=runpy.run_path(str(Path(__file__).resolve().parents[1]/'guided-desktop-production.py'))
require=M['require']

def audio_admission(r,visual_passed):
    silence=r.get('silentVisualMonitor')
    if r.get('audioEndpointStatus')=='unavailable':
        require(visual_passed and silence is None,'Unavailable audio endpoint cannot claim measured silence or mask a visual failure')
        return 'pending',None
    require('audioEndpointStatus' not in r and isinstance(silence,dict) and set(silence)=={'samples','peak','actualRenderEndpoints'} and silence['actualRenderEndpoints'] is True and type(silence['samples']) is int and silence['samples']>=50 and type(silence['peak']) in (float,int) and 0<=silence['peak']<=.001,'actual hosted visual-only silence absent')
    return 'measured',silence

def main():
    mode=sys.argv[1];out=Path(sys.argv[2]); build=json.loads((out/'package-build-result.json').read_text())
    review=json.loads((out/'build-review.json').read_text())
    require(build['source']==review['source']==os.environ['REVIEWED_SOURCE'] and build['distributionAuthorized'] is False,'held package identity mismatch')
    require(M['hash_file'](out/'build-review.json')==build['build_review_sha256'],'review changed')
    if mode=='installed':
        location=Path(sys.argv[3]);crt=Path(sys.argv[4])
        package=out/f"ocf-held-guided_{build['version']}_windows-x64.zip"
        require(M['hash_file'](package)==build['artifacts']['zip']['sha256'],'ZIP bytes changed')
        files=H['zip_inventory'](package);expected=H['setup_expected'](files,crt)
        H['verify_installed'](location,expected,True); M['verify_candidate_bundle'](location,review)
        (out/'installed-exact.json').write_bytes(M['canonical']({'source':build['source'],'zip_sha256':build['artifacts']['zip']['sha256'],'setup_sha256':build['artifacts']['setup']['sha256'],'installed_exact':True}))
        return 0
    require(mode=='runtime','unknown held check')
    work=Path(sys.argv[3]);code=int(sys.argv[4]);installed=json.loads((out/'installed-exact.json').read_text())
    raw=M['bounded'](work/'ordinary-ui-result.json',32768);r=json.loads(raw.decode('utf-8-sig'))
    require(r['kind']=='held-windows-installed-guided-representative' and r['source']==build['source'] and r['terminal'] is True and r['packageBuilt'] is True and r['distributionAuthorized'] is False and r['productionAdmission'] is False,'invalid installed UI evidence')
    scenes=r['scenes'];names=('stillwater','paths')
    require(isinstance(scenes,list) and len(scenes)<=2,'invalid representative scene inventory')
    for i,row in enumerate(scenes):
        require(set(row)=={'scene','pixels','actions'} and row['scene']==names[i],'invalid scene witness')
        p=row['pixels'];require(set(p)=={'samples','lit','varied','distinct','changed'} and p['samples']==2304 and all(type(v) is int and 0<=v<=2304 for v in p.values()) and p['lit']>20 and p['varied']>20 and p['distinct']>=8 and (i==0 or p['changed']>20),'invalid real pixel evidence')
    passed=code==0 and r['passed'] is True and r['phase']=='complete' and len(scenes)==2 and r['coldAppearanceSaved'] is True and r['coldPathsOptionObserved'] is True
    receipt={'schema':1,'kind':'held-windows-installed-guided-representative','source':build['source'],'artifacts':build['artifacts'],'actualInstalledBytesVerified':installed['installed_exact'] is True,'scenes':scenes,'phase':r['phase'],'coldAppearanceSaved':r['coldAppearanceSaved'],'coldPathsOptionObserved':r['coldPathsOptionObserved'],'passed':passed,'productionAdmission':False,'distributionAuthorized':False}
    if os.environ.get('OCF_ORDINARY_GUIDED_REVIEW')=='1':
        status,silence=audio_admission(r,passed)
        if status=='pending':
            receipt.update(passed=False,actualVisualRuntimeVerified=True,audioEndpointStatus='unavailable',silentVisualMonitor=None)
            # Explicitly non-admitted. Preserve actual visual evidence and exact
            # package bytes so audio-capable qualification can occur separately.
            with (out/'package-visual-runtime-pending-audio.json').open('xb') as f:f.write(M['canonical'](receipt))
            return 3
        receipt['silentVisualMonitor']=silence
    with (out/'package-runtime-result.json').open('xb') as f:f.write(M['canonical'](receipt))
    return 0 if passed else 1
if __name__=='__main__':raise SystemExit(main())
