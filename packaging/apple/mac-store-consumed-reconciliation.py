#!/usr/bin/env python3
"""Exact old MAC_OS build 295 provider reconciliation. GET only; no delivery."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

P=Path(__file__).resolve().parent
def load(name,path):
    spec=importlib.util.spec_from_file_location(name,P/path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module
a=load('validation','mac-store-validation-admission.py')
u=a.u
mac=load('provider','mac-store-autonomous-asc.py')
asc=mac.asc
require=u.require
WORKFLOW='.github/workflows/apple-mac-store-consumed-reconciliation.yml'
UPLOAD_HASH='36d2e1805f6d15b3e2be72c8a9ff547e35801527eae64046cecc5f07cd84e125'
FILE_HASH='5d418de581a77a140e24a63e37e39d12b51f5a706812a1498366278a17cbb4f5'
CREATED='2026-12-26T21:19:12-08:00'
FILE_SIZE=274128
OLD_ERRORS={'90242','90255'}
MAX_BODY=1024*1024
STATES={'AWAITING_UPLOAD','UPLOAD_COMPLETE','PROCESSING','COMPLETE','FAILED','INVALID','VALID'}
UPLOAD_FIELDS='cfBundleShortVersionString,cfBundleVersion,platform,createdDate,state,uploadedDate,build'
FILE_FIELDS='assetDeliveryState,assetType,fileSize,sourceFileChecksums'
def digest(value):
    return hashlib.sha256(value.encode('utf-8')).hexdigest()
def identity(value,expected):
    return isinstance(value,str) and bool(re.fullmatch(r'[A-Za-z0-9-]{1,128}',value)) and digest(value)==expected

def context(env):
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':u.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
           'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
           'GITHUB_WORKFLOW_REF':u.REPO+'/'+WORKFLOW+'@refs/heads/main',
           'OCF_MAC_RECONCILIATION_ENABLED':'true','OCF_MAC_RECONCILIATION_SCOPE':'mac-store-consumed-reconciliation-295',
           'OCF_REVIEWED_SHA':u.PRODUCT,'OCF_APPLE_BUILD_NUMBER':'295','OCF_APPLE_VERSION':u.VERSION}
    require(all(env.get(k)==v for k,v in exact.items()),'Wrong protected reconciliation context')
    flags=('OCF_MAC_UPLOAD_ENABLED','OCF_MAC_VALIDATION_ENABLED','OCF_MAC_SIGNED_PROOF_ENABLED',
           'OCF_MAC_LEGACY_PROOF_ENABLED','OCF_PUBLIC_STORE_SIGNING_ENABLED','OCF_PUBLIC_STORE_UPLOAD_ENABLED',
           'OCF_DIRECT_MAC_SIGNING_ENABLED','OCF_DIRECT_NOTARIZATION_ENABLED','OCF_IOS_AUTONOMOUS_SIGNING_ENABLED',
           'OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED')
    require(not any(env.get(k)=='true' for k in flags),'Competing Apple delivery lane')
    sha=env.get('OCF_APPROVED_WORKFLOW_SHA','')
    require(re.fullmatch(r'[0-9a-f]{40}',sha) and sha==env.get('GITHUB_SHA') and
            re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ID','')),'Wrong protected reconciliation run')
    return sha

def prior_ledger():
    # Immutable root-owned historical proof, not a new reservation.
    a.consumed_reservation()
def admission(env=None,check=True):
    sha=context(dict(os.environ if env is None else env))
    if check:
        u.git_pins(sha);u.metadata(u.policy());a.failed_metadata();prior_ledger()
    return sha

def route(kind,uid=None):
    # Fixed queries, never request upload operations, signed URLs or file names.
    if kind=='app':
        return '/v1/apps',{'filter[bundleId]':asc.BUNDLE,'fields[apps]':'bundleId','limit':'2'}
    if kind=='groups':
        return f'/v1/apps/{u.APP}/betaGroups',{'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup','limit':'200'}
    if kind=='builds':
        return '/v1/builds',{'filter[app]':u.APP,'filter[preReleaseVersion.version]':u.VERSION,'filter[preReleaseVersion.platform]':'MAC_OS','fields[builds]':'version,processingState,buildAudienceType,expired','limit':'200'}
    if kind=='uploads':
        return f'/v1/apps/{u.APP}/buildUploads',{'filter[platform]':'MAC_OS','fields[buildUploads]':'cfBundleShortVersionString,cfBundleVersion,platform','limit':'100'}
    if kind in ('upload','files','file_links'):
        require(identity(uid,UPLOAD_HASH),'Unreviewed historical upload identity')
        path=f'/v1/buildUploads/{uid}'
        if kind=='upload':
            return path,{'include':'build','fields[buildUploads]':UPLOAD_FIELDS,'fields[builds]':'version,processingState'}
        if kind=='files':
            return path+'/buildUploadFiles',{'fields[buildUploadFiles]':FILE_FIELDS,'limit':'200'}
        return path+'/relationships/buildUploadFiles',{'limit':'200'}
    if kind=='file':
        require(identity(uid,FILE_HASH),'Unreviewed historical upload file')
        return f'/v1/buildUploadFiles/{uid}',{'fields[buildUploadFiles]':FILE_FIELDS}
    raise ValueError('Unexpected read route')

def scoped_token(key,path,params,now=None,sign=subprocess.run,env=None):
    env=os.environ if env is None else env
    kid,issuer=(env[n] for n in ('OCF_APPLE_API_KEY_ID','OCF_APPLE_API_ISSUER'))
    require(re.fullmatch(r'[A-Z0-9]{10}',kid) and re.fullmatch(r'[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}',issuer),'Invalid key metadata')
    now=int(time.time()) if now is None else now
    query=urllib.parse.urlencode({k:v for k,v in params.items() if k not in ('limit','cursor','sort')},safe='[],')
    scope='GET '+path+('?' + query if query else '')
    encode=lambda obj:asc.b64(json.dumps(obj,separators=(',',':')).encode())
    body=encode({'alg':'ES256','kid':kid,'typ':'JWT'})+b'.'+encode({'iss':issuer,'iat':now,'exp':now+60,'aud':'appstoreconnect-v1','scope':[scope]})
    signature=sign(['openssl','dgst','-sha256','-sign',str(key)],input=body,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,check=True).stdout
    return (body+b'.'+asc.b64(asc.der_to_jose(signature))).decode()

def get_exact(key,kind,uid=None,*,open_request=None,scoped=scoped_token,unscoped=mac.unscoped_token):
    path,params=route(kind,uid)
    invoke=urllib.request.build_opener(asc.NoRedirect).open if open_request is None else open_request
    def once(jwt):
        req=urllib.request.Request(asc.HOST+path+'?'+urllib.parse.urlencode(params),
                                   headers={'Authorization':'Bearer '+jwt,'Accept':'application/json'},method='GET')
        try:
            with invoke(req,timeout=25) as response:
                require(response.status==200,'Non-success exact provider read')
                raw=response.read(MAX_BODY+1)
                require(len(raw)<=MAX_BODY,'Oversize exact provider response')
                obj=json.loads(raw)
                require(isinstance(obj,dict),'Malformed provider response')
                return obj
        except urllib.error.HTTPError as error:
            try:problem=json.loads(error.read(65536))
            except (ValueError,OSError):problem=None
            if asc.exact_scope_error(error.code,problem):
                raise asc.ScopeMismatch('Exact read scope rejected') from None
            raise ValueError('Exact provider read denied or failed') from None
    try:return once(scoped(key,path,params))
    except asc.ScopeMismatch:
        # Apple documents no-scope JWT. The fallback is permitted only after
        # this exact scope error, on the fixed old reservation read routes.
        require(kind in ('uploads','upload','files','file_links','file'),'Unexpected scope rejection')
        return once(unscoped(key))

def complete(obj):
    require(isinstance(obj.get('data'),list) and isinstance(obj.get('links'),dict) and not obj['links'].get('next'),'Incomplete collection')
    total=obj.get('meta',{}).get('paging',{}).get('total')
    require(type(total) is int and total==len(obj['data']) and total<=200,'Unverified collection count')
    return obj['data']

def state_code(value):
    return value if isinstance(value,str) and value in STATES else 'UNKNOWN'
def detail_codes(rows):
    if not isinstance(rows,list) or len(rows)>20:return [],False
    codes=[];valid=True
    for x in rows:
        val=x.get('code') if isinstance(x,dict) else None
        if type(val) is int:val=str(val)
        if isinstance(val,str) and re.fullmatch(r'(?:ITMS-)?[0-9]{5}',val):
            codes.append(val.removeprefix('ITMS-'))
        else:valid=False
    return sorted(set(codes)),valid

def state_witness(value,keys):
    if not isinstance(value,dict) or set(value)!=set(keys):
        return 'UNKNOWN',[],False
    codes,valid=detail_codes(value['errors'])
    # Warnings or informational details are not silently ignored.
    valid=valid and all(value[k]==[] for k in keys if k not in ('state','errors'))
    return state_code(value['state']),codes,valid

def record_attrs(detail,uid,kind):
    row=detail.get('data')
    require(isinstance(row,dict) and row.get('id')==uid and row.get('type')==kind and isinstance(row.get('attributes'),dict),'Wrong exact detail')
    return row,row['attributes']

def files_witness(rows,uid):
    require(len(rows)==1 and rows[0].get('type')=='buildUploadFiles' and rows[0].get('id')==uid,'Wrong file relation')
    return True

def reconcile(key,read=get_exact,ledger=prior_ledger,emit=print):
    report={'old_record_reconciled':False,'completed_mac_builds':None,'pending_mac_uploads':None,
            'old_record_identity_matched':False,'old_record_state':'UNKNOWN','old_record_error_codes':[],
            'uploaded_date_null':False,'associated_build_null':False,'file_link_count':None,
            'file_collection_count':None,'file_identity_matched':False,'file_asset_description_only':False,
            'file_state':'UNKNOWN','file_error_codes':[],'file_size_and_checksums_match':False,
            'partial_bytes_unknown':True,'no_upload_or_deletion':True}
    try:
        ledger()
        apps=complete(read(key,'app'))
        require(len(apps)==1 and apps[0].get('id')==u.APP and apps[0].get('type')=='apps' and apps[0].get('attributes',{}).get('bundleId')==asc.BUNDLE,'Wrong app')
        groups=complete(read(key,'groups'))
        require(all(row.get('type')=='betaGroups' and row.get('attributes',{}).get('publicLinkEnabled') is False and isinstance(row.get('attributes',{}).get('isInternalGroup'),bool) for row in groups),'Unknown beta group')
        asc.check_groups(groups)
        builds=complete(read(key,'builds'));report['completed_mac_builds']=len(builds)
        uploads=complete(read(key,'uploads'));report['pending_mac_uploads']=len(uploads)
        require(builds==[] and len(uploads)==1,'Unreviewed provider history')
        row=uploads[0];uid=row.get('id')
        require(row.get('type')=='buildUploads' and identity(uid,UPLOAD_HASH) and
                row.get('attributes')=={'cfBundleShortVersionString':u.VERSION,'cfBundleVersion':'295','platform':'MAC_OS'},'Wrong historical upload')
        report['old_record_identity_matched']=True
        doc=read(key,'upload',uid);r,attrs=record_attrs(doc,uid,'buildUploads')
        require(attrs.get('cfBundleShortVersionString')==u.VERSION and attrs.get('cfBundleVersion')=='295' and
                attrs.get('platform')=='MAC_OS' and attrs.get('createdDate')==CREATED,'Historical provider identity changed')
        state,codes,valid=state_witness(attrs.get('state'),('errors','infos','state','warnings'))
        report.update(old_record_state=state,old_record_error_codes=codes,uploaded_date_null=('uploadedDate' in attrs and attrs['uploadedDate'] is None))
        relation=r.get('relationships',{}).get('build',{})
        report['associated_build_null']=isinstance(relation,dict) and 'data' in relation and relation['data'] is None and doc.get('included')==[]
        links=complete(read(key,'file_links',uid));report['file_link_count']=len(links)
        files=complete(read(key,'files',uid));report['file_collection_count']=len(files)
        require(len(links)==1 and identity(links[0].get('id'),FILE_HASH),'Unknown file association')
        file_id=links[0]['id'];files_witness(links,file_id);files_witness(files,file_id)
        report['file_identity_matched']=True
        file_doc=read(key,'file',file_id);_,f=record_attrs(file_doc,file_id,'buildUploadFiles')
        listed=files[0].get('attributes')
        require(isinstance(listed,dict) and listed==f,'File collection/detail changed')
        fstate,fcodes,fvalid=state_witness(f.get('assetDeliveryState'),('errors','state','warnings'))
        report.update(file_state=fstate,file_error_codes=fcodes,
                      file_asset_description_only=f.get('assetType')=='ASSET_DESCRIPTION',
                      file_size_and_checksums_match=(type(f.get('fileSize')) is int and f['fileSize']==FILE_SIZE and isinstance(f.get('sourceFileChecksums'),(dict,list)) and bool(f['sourceFileChecksums'])))
        require(valid and codes==[] and state=='AWAITING_UPLOAD' and report['uploaded_date_null'] and report['associated_build_null'] and
                fvalid and fstate=='FAILED' and len(f['assetDeliveryState']['errors'])==2 and set(fcodes)==OLD_ERRORS and report['file_asset_description_only'] and report['file_size_and_checksums_match'],'Historical record not fully reconciled')
        # Repeat exact histories and state to narrow the read/decision race.
        require(complete(read(key,'builds'))==builds and complete(read(key,'uploads'))==uploads and
                read(key,'upload',uid)==doc and complete(read(key,'file_links',uid))==links and
                complete(read(key,'files',uid))==files and read(key,'file',file_id)['data']['attributes']==f,'Provider history changed during reconciliation')
        ledger()
        report['old_record_reconciled']=True
    except (ValueError,TypeError,KeyError,AttributeError,OSError,subprocess.SubprocessError):
        pass # Fixed bounded report only; a missing or changed field is a hold.
    emit('MAC_CONSUMED_295_PROVIDER_RECONCILIATION '+json.dumps(report,sort_keys=True,separators=(',',':')))
    return report

def fresh_candidate_precondition(candidate,report,new_ref_absent):
    # This is only one prerequisite for a *separately admitted* exact newer
    # product and proof. Caller must already prove independently exact source,
    # release receipt, fresh ledger absence, no competing uploader, etc.
    require(type(candidate.get('build')) is int and 295<candidate['build']<=9999 and
            candidate.get('version')==u.VERSION and candidate.get('platform')=='MAC_OS' and candidate.get('app')==u.APP and
            isinstance(candidate.get('source'),str) and re.fullmatch(r'[0-9a-f]{40}',candidate['source']) and candidate['source']!=u.PRODUCT and
            report.get('old_record_reconciled') is True and
            report.get('completed_mac_builds')==0 and report.get('pending_mac_uploads')==1 and
            report.get('old_record_identity_matched') is True and report.get('old_record_state')=='AWAITING_UPLOAD' and
            report.get('old_record_error_codes')==[] and report.get('uploaded_date_null') is True and
            report.get('associated_build_null') is True and report.get('file_link_count')==1 and
            report.get('file_collection_count')==1 and report.get('file_identity_matched') is True and
            report.get('file_asset_description_only') is True and report.get('file_state')=='FAILED' and
            report.get('file_error_codes')==sorted(OLD_ERRORS) and report.get('file_size_and_checksums_match') is True and
            new_ref_absent is True,
            'Fresh candidate remains held')
    return True

if __name__=='__main__':
    try:
        require(len(sys.argv)==2,'Expected private key path')
        admission()
        report=reconcile(Path(sys.argv[1]))
        require(report['old_record_reconciled'],'Historical record remains held')
        print('MAC_295_EXACT_PRIOR_FAILED_DESCRIPTION_RECONCILED_READ_ONLY; no upload authorized')
    except (ValueError,TypeError,KeyError,AttributeError,OSError,subprocess.SubprocessError):
        sys.exit('Mac historical reconciliation incomplete or held; no upload authorized.')
