#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Publish an exact Android-only frozen prerelease after local signed upgrade proof."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from importlib import import_module
from urllib.parse import urlencode
from desktop_promotion import promote
from release_order import wait_first_publication

P = import_module('prepare-local-preview-pair')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def load(path):
    return json.loads(path.read_bytes())


def verify_runtime(path, prep, prep_path, apk):
    proof = load(path)
    require(proof['schema'] == 1 and proof['kind'] == 'local-signed-preview-upgrade', 'Wrong runtime proof')
    for key in ('tag','source','run_id','run_attempt','release_id','previous'):
        require(proof[key] == prep[key], 'Runtime proof identity differs: ' + key)
    require(proof['preparation_sha256'] == P.digest(prep_path) and proof['candidate_sha256'] == P.digest(apk),
            'Runtime proof not bound to exact signed package')
    require(all(proof[key] is True for key in ('upgrade','cold_settings_retained','downgrade_rejected','no_app_crash')),
            'Incomplete actual upgrade proof')
    evidence = proof['evidence']
    required = {'runtime-predecessor-package.txt','runtime-upgrade-package.txt','runtime-after-downgrade.txt',
                'runtime-downgrade-rejection.log','runtime-crash-buffer.txt','runtime-final-start.log','runtime-top-resumed.txt'}
    require(isinstance(evidence,dict) and required <= set(evidence) and len(evidence) <= 100, 'Incomplete runtime evidence')
    for name,digest in evidence.items():
        require(re.fullmatch(r'[A-Za-z0-9_.-]+',name) and name not in ('.','..') and P.HEX.fullmatch(digest)
                and P.digest(path.parent/name) == digest, 'Changed runtime evidence')
    build = P.identity(prep['tag'],prep['source'],prep['run_id'])[1]
    require(proof['build'] == build and all(f'versionCode={build}' in (path.parent/name).read_text()
            for name in ('runtime-upgrade-package.txt','runtime-after-downgrade.txt')),
            'Actual installed version differs')
    require('INSTALL_FAILED_VERSION_DOWNGRADE' in (path.parent/'runtime-downgrade-rejection.log').read_text()
            and 'org.ocfproject.ocf.preview' not in (path.parent/'runtime-crash-buffer.txt').read_text(),
            'Runtime downgrade or crash proof failed')
    return proof


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    for name in ('tag','source','body-sha256'):cli.add_argument('--'+name,required=True)
    for name in ('run-id','release-id'):cli.add_argument('--'+name,required=True,type=int)
    for name in ('pair','armv7','runtime-proof'):cli.add_argument('--'+name,required=True,type=Path)
    cli.add_argument('--publish',action='store_true',help='Activate the exact frozen draft only after all checks; otherwise verify only')
    args=cli.parse_args()
    for name in ('pair','armv7','runtime_proof'):
        setattr(args,name,getattr(args,name).resolve(strict=True))
    try:
        require(not os.environ.get('GITHUB_ACTIONS') and sys.platform=='linux','Local Linux delivery only')
        version,build=P.identity(args.tag,args.source,args.run_id)
        P.frozen_draft_identity(args.release_id,args.body_sha256)
        os.chdir(P.ROOT)
        head=P.gh('git/ref/heads/main')['object']['sha'];chain=P.git('rev-list','--first-parent',head).splitlines()
        require(args.source in chain and P.git('rev-parse','HEAD') in chain and not P.git('status','--porcelain','--untracked-files=no'),
                'Clean reviewed main-line delivery control required')
        receipts=[]; packages={}; unsigned={}
        for directory,arch_map,filename in ((args.pair,P.ARCHES,'preview-preparation.json'),(args.armv7,P.ARMV7,'preview-armv7-preparation.json')):
            path=directory/filename;prep=load(path);receipts.append((prep,path,arch_map))
            require((prep['tag'],prep['source'],prep['run_id'],prep['run_attempt'],prep['release_id'],prep['frozen_draft_body_sha256'])==
                    (args.tag,args.source,args.run_id,1,args.release_id,args.body_sha256),'Different frozen preparation identity')
            require(prep['schema']==1 and prep['runtime_verified'] is False and prep['publication_authorized'] is False,
                    'Preparation receipt must not claim runtime or publication')
            signed=prep['signed']; require(signed['tag']==args.tag and signed['schema']==1 and len(signed['assets'])==len(arch_map),'Wrong signed receipt')
            for arch,abi in arch_map.items():
                filename=f'ocf-preview_{version}_android_{arch}.apk'; p=directory/filename; u=directory/f'ocf-preview_{version}_android_{arch}_unsigned.apk'
                rows=[row for row in signed['assets'] if row['abi']==abi]
                require(len(rows)==1 and rows[0]['file']==filename and rows[0]['build']==build
                        and rows[0]['sha256']==P.digest(p) and rows[0]['bytes']==p.stat().st_size
                        and prep['unsigned'][arch]['unsigned_sha256']==P.digest(u),'Signed or unsigned APK differs from preparation')
                packages[arch]=p;unsigned[arch]=u
        proof=verify_runtime(args.runtime_proof,receipts[0][0],receipts[0][1],packages['x64'])
        prior=P.gh(f"releases/tags/{proof['predecessor_tag']}")
        prior_name=f"ocf-preview_{proof['predecessor_tag'][1:]}_android_x64.apk"
        require(prior['draft'] is False and prior['target_commitish']==proof['previous'] and any(a['name']==prior_name and a['digest']=='sha256:'+proof['predecessor_sha256'] for a in prior['assets']), 'Previous public APK identity differs')
        pair=json.loads(subprocess.check_output(['bash',str(P.ROOT/'packaging/verify-paired-github-preview-update.sh'),args.tag,unsigned['arm64'],packages['arm64'],unsigned['x64'],packages['x64']]))
        armv7=json.loads(subprocess.check_output(['bash',str(P.ROOT/'packaging/verify-signed-github-preview-update.sh'),args.tag,unsigned['armv7'],packages['armv7']]))
        require(pair==receipts[0][0]['signed'] and armv7==receipts[1][0]['signed'],'Independent signed updater re-verification differs')
        with tempfile.TemporaryDirectory(prefix='ocf-verified-android-draft-') as temp:
            temp=Path(temp); files={p.name:p for p in packages.values()}; sums=[]
            for name,p in sorted(files.items()):
                line=f'{P.digest(p)}  {name}\n';sums.append(line);(temp/(name+'.sha256')).write_text(line)
            (temp/'SHA256SUMS.txt').write_text(''.join(sums))
            for filename,value in (('OCF-ANDROID-PREVIEW-UPDATE.json',pair),('OCF-ANDROID-UPDATE.json',pair),('OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json',armv7)):
                (temp/filename).write_text(json.dumps(value,indent=2)+'\n')
            files.update({p.name:p for p in temp.iterdir()}); expected={name:'sha256:'+P.digest(p) for name,p in files.items()}
            # Only opaque hashes, public version/run identity and the exact
            # Android asset inventory leave the local test workstation.
            proof_file=temp/'OCF-ANDROID-INDEPENDENT-RELEASE.json'
            receipt={'schema':1,'kind':'verified-independent-android-publication',
                     'tag':args.tag,'source':args.source,'run_id':args.run_id,'run_attempt':1,
                     'release_id':args.release_id,'body_sha256':args.body_sha256,
                     'runtime_proof_sha256':P.digest(args.runtime_proof),'assets':expected,
                     'origin_jobs':{k:v for prep,_,_ in receipts for k,v in prep['jobs'].items()},
                     'origin_artifacts':{k:v for prep,_,_ in receipts for k,v in prep['artifacts'].items()}}
            proof_file.write_text(json.dumps(receipt,sort_keys=True,indent=2)+'\n')
            files[proof_file.name]=proof_file; expected={**expected,proof_file.name:'sha256:'+P.digest(proof_file)}
            def find(tag):
                ref=P.gh(f'git/ref/tags/{tag}')['object'];require((ref['type'],ref['sha'])==('commit',args.source),'Exact tag moved')
                return P.gh(f'releases/{args.release_id}')
            def check(row):
                require(row['id']==args.release_id and row['target_commitish']==args.source and hashlib.sha256(row['body'].encode()).hexdigest()==args.body_sha256,'Frozen draft changed')
                require(len({a['name'] for a in row['assets']})==len(row['assets']) and all(a['name'] in expected and a['state']=='uploaded' and a['digest']==expected[a['name']] and a['size']==files[a['name']].stat().st_size for a in row['assets']), 'Unexpected or changed draft asset')
            row=find(args.tag);check(row)
            for prep,path,arch_map in receipts:
                pins={'frozen_release_id':args.release_id,'frozen_body_sha256':args.body_sha256,'verified_existing_assets':expected} if row['draft'] else {}
                jobs,artifacts,_,release=P.records(args.tag,args.source,args.run_id,arches=arch_map,**pins)
                require(jobs==prep['jobs'] and artifacts==prep['artifacts'] and release['id']==args.release_id,'Original hosted evidence changed')
                # Re-read the authenticated archive itself: receipt metadata alone cannot bind APK bytes.
                for arch,artifact in artifacts.items():
                    with tempfile.TemporaryDirectory(prefix='ocf-recheck-preview-origin-') as work:
                        work=Path(work);archive=work/'input.zip';P.fetch(archive,artifact)
                        hosted=P.extract(archive,work/'contents',artifact,version,arch)
                        require(P.digest(hosted)==P.digest(unsigned[arch]),'Local unsigned input differs from hosted original')
            if row['draft']:
                wait_first_publication(args.source,args.tag,row,1)
            elif len(row['assets'])!=len(files):
                raise ValueError('Already public; never use draft route to add missing assets')
            if not args.publish:
                print('Verified exact local Android delivery; no upload or publication');return
            def upload(release_id,name):
                require(P.digest(files[name])==expected[name].split(':')[1],'Verified local asset changed')
                current=find(args.tag);check(current);require(current['draft'] is True,'Only owned draft may receive files')
                endpoint=f'https://uploads.github.com/repos/{P.REPO}/releases/{release_id}/assets?'+urlencode({'name':name})
                subprocess.run(['gh','api','--method','POST',endpoint,'-H','Content-Type: application/octet-stream','--input',str(files[name])],check=True,stdout=subprocess.DEVNULL)
            def publish(release_id):
                current=find(args.tag);check(current);wait_first_publication(args.source,args.tag,current,1)
                subprocess.run(['gh','api','--method','PATCH',f'repos/{P.REPO}/releases/{release_id}','-F','draft=false','-f','make_latest=false'],check=True,stdout=subprocess.DEVNULL)
            was_draft=row['draft']
            result=promote(args.tag,args.source,expected,find,upload,publish,check)
            print(f"Verified public Android-only prerelease {args.tag} ({result['id']})")
            if was_draft:
                # Original workflow_run already completed before local signing.
                # Request the ordinary guarded downstream workflows once after
                # verified first publication. Existing Store ledgers still own
                # provider deduplication; never retry an uncertain dispatch.
                for workflow,inputs in (
                    ('google-play-closed-alpha.yml',['-f','mode=deliver','-f',f'candidate_run_id={args.run_id}']),
                    ('apple-store-delivery-queue.yml',[]),('repository-changelog-sync.yml',[])):
                    requested=subprocess.run(['gh','workflow','run',workflow,'-R',P.REPO,'--ref','main',*inputs],check=False)
                    print(f"{workflow}: {'dispatch requested' if requested.returncode==0 else 'dispatch unconfirmed; reconcile before retry'}")
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError) as error:
        cli.error(str(error))

if __name__=='__main__':main()
