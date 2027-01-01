#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact 362 Store delivery admission. Never submits for review.

Owner approved one exact signed validation/upload following native packaging
and real media checks. Picker/recording and full runtime acceptance remain
required before App Review submission. Existing protected environment,
one-use allocation, provider validation, and signed-byte checks still apply.
"""
import hashlib, importlib.util, io, json, os, re, subprocess, sys, zipfile
from pathlib import Path
P=Path(__file__).resolve().parent
REPO='ocfproject-org/ocf-app'; REPO_ID=1481042039
SOURCE='548f10a2c9c5435357e1c8f3b89cc8282fb9c1e2'; BUILD='362'
NATIVE_CONTROL='140181ea92646c68be09ae7e5a1db38ce5c944f8'
MEDIA_HEAD='8ca5969a38966b594f2d712882356c2f2e30c951'; MEDIA_RUN=53081206100
SHA=re.compile(r'[a-f0-9]{64}\Z')
WORKFLOWS={'ios':'apple-testflight.yml','macos':'apple-mac-app-store.yml'}
NATIVE={'ios':(53079407586,164365703649,'apple-autonomous-unsigned-rehearsal.yml','device-package',18376314681,'public-store-unsigned-native-terminal-receipt','ace7f3db9aaae69d4cdfb735a09fbb85c77d822aaee1cbc2a9af472225d9a807'),
        'macos':(53079410665,164365782544,'apple-mac-app-store-native-rehearsal-v2.yml','native-archive',18376338606,'mac-store-native-rehearsal-v2-public-stage','bee67040bcf35ea8dccf853ea1ab955d615e448601959addaccea85b8b64d798')}
MEDIA={'ios':(164371121675,18378959345,'aecdcc35053e31b8db2179a6e3aab1094209c3746f4e8412d09d8904e0a11ec9'), 'macos':(164371121970,18377719891,'cc844029ca89f296c000753fa0addb8a9664edb6d8ba8394e64f5342fb85eb5d')}

def require(ok,why):
    if not ok:raise ValueError(why)
def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'));m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m

def context(platform,env):
    c,s,b=load('public-store-source-admission').context(env)
    require(platform in WORKFLOWS and env.get('GITHUB_WORKFLOW_REF')==REPO+'/.github/workflows/'+WORKFLOWS[platform]+'@refs/heads/main','Wrong direct Store workflow')
    require(env.get('OCF_PUBLIC_UPLOAD_REQUESTED')=='true' and env.get('OCF_PUBLIC_UPLOAD_ENABLED')=='true' and env.get('OCF_PUBLIC_COMPETING_UPLOAD_ENABLED')=='false','Authorized Store upload only; no competing route')
    q=load('public-store-source-admission').queue_evidence(env)
    if q is not None:
        require(q['item']['platform']==('IOS' if platform=='ios' else 'MAC_OS') and q['item']['source']==s and q['item']['build']==int(b),'Wrong standing queue platform/source')
        return c
    require((s,b)==(SOURCE,BUILD),'Exact authorized direct Store build only')
    policy=load('public-store-upload-reservation')
    policy.policy('IOS' if platform=='ios' else 'MAC_OS',s,b)
    return c

def read(path):
    return json.loads(subprocess.check_output(['gh','api','--method','GET','repos/'+REPO+'/'+path]))
def blob(path):
    return subprocess.check_output(['gh','api','--method','GET','repos/'+REPO+'/'+path])
def run_check(r,run,head,path,event,branch,terminal=True):
    require(all(r.get(k)==v for k,v in {'id':run,'head_sha':head,'path':'.github/workflows/'+path,'event':event,'head_branch':branch,'run_attempt':1}.items()),'Wrong exact proof run')
    require(r.get('repository',{}).get('id')==REPO_ID and r.get('head_repository',{}).get('id')==REPO_ID,'Wrong proof repository')
    if terminal: require(r.get('status')=='completed' and r.get('conclusion')=='success','Native package run not successful')
def job_check(j,job,run,head,name,required):
    require(all(j.get(k)==v for k,v in {'id':job,'run_id':run,'head_sha':head,'name':name,'status':'completed','conclusion':'success'}.items()),'Exact successful job absent')
    for step in required:
        found=[s for s in j['steps'] if s.get('name')==step]
        require(len(found)==1 and found[0].get('conclusion')=='success','Native required job step absent')
def artifact_check(a,aid,run,head,name,digest):
    require(type(aid) is int and SHA.fullmatch(digest or '') and a.get('id')==aid and a.get('name')==name and a.get('expired') is False and a.get('digest')=='sha256:'+digest,'Exact proof artifact absent or changed')
    w=a.get('workflow_run',{});require(w.get('id')==run and w.get('head_sha')==head and w.get('repository_id')==REPO_ID and w.get('head_repository_id')==REPO_ID,'Wrong artifact source or repository')
def receipt(a,member,digest,download):
    require(0<a['size_in_bytes']<=65536,'Unbounded receipt')
    raw=download('actions/artifacts/'+str(a['id'])+'/zip')
    require(0<len(raw)<=65536 and hashlib.sha256(raw).hexdigest()==digest,'Proof receipt ZIP changed')
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        rows=z.infolist();require(len(rows)==1 and rows[0].filename==member and not rows[0].is_dir() and 0<rows[0].file_size<=16384,'Wrong receipt contents')
        return json.loads(z.read(rows[0]))
def media_check(v,platform):
    require(v.get('schema')==1 and v.get('source')==SOURCE and v.get('build')==int(BUILD) and v.get('platform')==platform and v.get('run')==str(MEDIA_RUN) and v.get('workflow_head')==MEDIA_HEAD and v.get('distributionAuthorized') is False,'Wrong frozen media proof')
    require(set(v['phases'])=={'initial','cold'},'Incomplete real native media proof')
    for phase,record in v['phases'].items():
        require(record.get('phase')==phase and record.get('platform')==platform and record.get('schema')==1,'Wrong media phase')
        require(all(record.get(x) is True for x in ('nativeDataRoot','sameBytes','independentLibraryReopen','nativePlaybackClock','completed')),'Real playback or import witness missing')
        require(record.get('managedImport')==(phase=='initial') and record.get('coldProcessReopen')==(phase=='cold'),'Cold process witness wrong')
        require(all(record.get(x) is False for x in ('systemPicker','recording','physical')),'This proof does not establish other release gates')
def evidence(platform,readfn=read,download=blob):
    job,aid,digest=MEDIA[platform];require(aid is not None and digest is not None,'Runtime proof still pending')
    nrun,njob,npath,nname,naid,naname,ndigest=NATIVE[platform]
    run_check(readfn('actions/runs/'+str(nrun)),nrun,NATIVE_CONTROL,npath,'workflow_dispatch','main')
    step='Build exact production identity unsigned device package and verify native resources' if platform=='ios' else 'Build exact native production identity uncredentialed universal archive and package'
    required=[step]+(['Verify actual unsigned package terminal witness'] if platform=='macos' else [])
    job_check(readfn('actions/jobs/'+str(njob)),njob,nrun,NATIVE_CONTROL,nname,required)
    native=readfn('actions/artifacts/'+str(naid));artifact_check(native,naid,nrun,NATIVE_CONTROL,naname,ndigest)
    if platform=='ios':
        v=receipt(native,'ocf-native-receipt.json',ndigest,download)
        require(v['kind']=='unsigned_ios_public_store_device_terminal' and v['schema']==3 and v['source']==SOURCE and v['build']==int(BUILD) and v['bundle']=='org.ocfproject.ocf' and v['native_marketing_version']=='1.0' and v['workflow_sha']==NATIVE_CONTROL and v['unsigned'] is True and set(v['locales'])=={'en','es','pt-BR','fr','zh-Hans'},'Unsigned iOS proof identity mismatch')
    run_check(readfn('actions/runs/'+str(MEDIA_RUN)),MEDIA_RUN,MEDIA_HEAD,'apple-store-native-media-proof.yml','pull_request','supervisor/apple-store-native-media-proof-20270101',terminal=False)
    job_check(readfn('actions/jobs/'+str(job)),job,MEDIA_RUN,MEDIA_HEAD,'native ('+platform+', '+('macos-26-intel' if platform=='ios' else 'macos-26')+')',['Run once against actual frozen app source with a synthetic fixture','Preserve actual native proof receipt'])
    media=readfn('actions/artifacts/'+str(aid));artifact_check(media,aid,MEDIA_RUN,MEDIA_HEAD,'apple-store-native-media-'+platform+'-362',digest)
    media_check(receipt(media,'ocf-store-media-proof.json',digest,download),platform)

def main():
    platform=sys.argv[1];control=context(platform,os.environ);source=load('public-store-source-admission');c,p,b=source.context(os.environ);q=source.queue_evidence(os.environ)
    source.verify_git(c,p,b,queued=q)
    if q is None:evidence(platform)
    print('Exact Store signed validation/upload admitted; App Review submission remains held for recording/picker/physical and other required acceptance.')
if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,IndexError,TypeError,OSError,subprocess.CalledProcessError,zipfile.BadZipFile) as e:sys.exit('Exact Store delivery admission rejected: '+str(e))
