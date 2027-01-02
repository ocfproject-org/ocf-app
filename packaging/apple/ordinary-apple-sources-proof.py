#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Validate retained native Sources evidence without confusing Mac ad-hoc failure with a pass."""
from hashlib import sha256
import io
import json
import re
import stat
import zipfile

SDK='c9b4bb1648595a27a566f0854694332bca58dd78'
VCPKG='9e593bb18ea69cc5095e012465dcd675a822ed0d'
REPO_ID=1481042039
LIMIT=128*1024
STATES={'ios':'ios-synthetic-qualified','macos':'macos-ad-hoc-identity-gap'}
IOS_FILES={'apple-source-receipt.txt','apple-source-sdk-receipt.json','apple-source-privacy-receipt.json'}
MAC_FILES={'host-privacy-receipt.json','host-sdk-receipt.json','macos-keychain-context.json'}

def require(ok,msg):
    if not ok:raise ValueError(msg)
def sha(raw):return sha256(raw).hexdigest()
def hexstr(v,n):return isinstance(v,str) and re.fullmatch('[a-f0-9]{'+str(n)+'}',v) and set(v)!={'0'}
def unique(rows):
    d={}
    for k,v in rows:
        require(k not in d,'Duplicate Sources proof member');d[k]=v
    return d
def parse(raw):return json.loads(raw,object_pairs_hook=unique)
def record(row,platform):
    require(type(row) is dict and set(row)=={'source','run','job','attempt','artifact_id','artifact_sha256','provider_metadata_sha256','state'} and hexstr(row['source'],40) and all(hexstr(row[k],64) for k in ('artifact_sha256','provider_metadata_sha256')) and all(type(row[k]) is int and row[k]>0 for k in ('run','job','attempt','artifact_id')) and row['state']==STATES[platform],'Invalid distinct reviewed Sources evidence')
    return row

def sdk_receipt(raw):
    # The original successful SDK stage prints a bounded diagnostic prelude
    # before its final single JSON receipt. Ignore inert non-JSON lines only.
    try: return parse(raw)
    except (ValueError,UnicodeError):
        rows=[]
        for line in raw.splitlines():
            if line.lstrip().startswith(b'{'):rows.append(parse(line))
        require(len(rows)==1,'Missing or ambiguous original Sources SDK receipt')
        return rows[0]

def verify(raw,metadata,row,platform):
    record(row,platform)
    require(0<len(raw)<=LIMIT and sha(raw)==row['artifact_sha256'] and 0<len(metadata)<=LIMIT and sha(metadata)==row['provider_metadata_sha256'],'Original reviewed Sources evidence bytes differ')
    m=parse(metadata);require(type(m) is dict and set(m)=={'artifact','job'},'Invalid reviewed Sources provider metadata')
    a,j=m['artifact'],m['job'];w=a.get('workflow_run',{});source=row['source'];ios=platform=='ios';result='success' if ios else 'failure'
    expected_name=('ocf-apple-sources-ios-' if ios else 'apple-source-sdk-failure-macos-')+source
    require(a.get('id')==row['artifact_id'] and a.get('name')==expected_name and a.get('digest')=='sha256:'+row['artifact_sha256'] and a.get('size_in_bytes')==len(raw) and w.get('id')==row['run'] and w.get('head_sha')==source and w.get('head_branch')=='supervisor/apple-sources-native-successor-20270101' and w.get('repository_id')==w.get('head_repository_id')==REPO_ID,'Wrong exact original Sources artifact')
    require(all(j.get(k)==v for k,v in {'id':row['job'],'run_id':row['run'],'run_attempt':row['attempt'],'head_sha':source,'name':'apple-source-host ('+platform+')','status':'completed','conclusion':result}.items()),'Wrong actual Sources job state')
    steps={'Verify exact source, notices and pinned Xcode/Flutter':'success','Actual installed Apple source channel (synthetic only)':result,'Retain public-safe source qualification receipt only':'success' if ios else 'skipped','Retain bounded actual SDK or host failure evidence':'skipped' if ios else 'success'}
    for name,status in steps.items():
        matches=[s for s in j['steps'] if s.get('name')==name]
        require(len(matches)==1 and matches[0].get('conclusion')==status,'Sources actual job step differs')
    expected=IOS_FILES if ios else MAC_FILES
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        rows=z.infolist();require(len(rows)==len(expected) and {r.filename for r in rows}==expected and all(not r.is_dir() and not r.flag_bits&1 and stat.S_IFMT(r.external_attr>>16) in (0,stat.S_IFREG) and 0<r.file_size<=65536 for r in rows),'Unsafe original Sources proof ZIP')
        sdk=sdk_receipt(z.read('apple-source-sdk-receipt.json' if ios else 'host-sdk-receipt.json'))
        require(sdk['sdk_revision']==SDK and sdk['vcpkg_revision']==VCPKG and sdk['websocket_upload'] is False and sdk['public_static_icu'] is True and set(sdk['slices'])==({'iphonesimulator:arm64'} if ios else {'macosx:arm64'}) and all(type(sdk[k]) is dict and bool(sdk[k]) and all(hexstr(v,64) for v in sdk[k].values()) for k in ('notice_files','xcframework_files')),'Original native Sources SDK proof pin differs')
        priv=parse(z.read('apple-source-privacy-receipt.json' if ios else 'host-privacy-receipt.json'))
        require(priv['source']==source and priv['platform']==platform and priv['sdk_revision']==SDK and priv['actual_linked_apple_sources_sdk'] is True and priv['additional_reason_review_required']==[] and priv['manifest_tracking_declared'] is False and priv['network_collection_verified'] is False and priv['privacy_labels_ready_for_store'] is False,'Sources privacy hint evidence incomplete or overstated')
        if ios:
            text=z.read('apple-source-receipt.txt').decode()
            require(text==source+' ios actual host SDK initialization, fixed invalid-link response, private backup channel, synthetic local selected-file FLAC/decoded PCM and exact notices passed; no remote share or transfer, no signing/publication.\n','Original iOS source synthetic proof differs')
        else:
            diag=parse(z.read('macos-keychain-context.json'))
            require(diag=={'schema':1,'actual_app_present':True,'ad_hoc_signature':True,'console_user_matches_process':True,'entitlements_readable':True,'gui_user_context_present':True,'has_application_identifier':False,'has_embedded_profile':False,'has_keychain_access_groups':False,'signature_metadata_readable':True},'Mac failure is not the reviewed ad-hoc identity gap')
    return {'state':row['state'],'signed_runtime_verified':False,'remote_transfer_verified':False,'privacy_labels_ready_for_store':False,'macos_signed_bookmark_test_required':not ios}
