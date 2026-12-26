#!/usr/bin/env python3
"""Actual read-only GitHub check/run evidence admission for held future candidate."""
import hashlib
import ast
import tempfile
import importlib.util
import json
from pathlib import Path
import re
import subprocess
import sys

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('admission',P/'autonomous-qa-admission.py');ad=importlib.util.module_from_spec(spec);spec.loader.exec_module(ad)
REPO='ocfproject-org/ocf-app'
REQUIRED={'Flutter analysis and Linux widget regression','Measured Visualizer regressions','Check feature documentation and screenshot links'}
RUNNER_WORKFLOW='.github/workflows/apple-autonomous-unsigned-rehearsal.yml'
LEGACY_289_PROOF=Path(__file__).resolve().parent/'alpha289-runner-legacy-proof.json'
LEGACY_289_PROOF_SHA256='9276bde50924c211f8a65af002c449561aae9070517949905e62d418961dc21d'


def require(value,message):
    if not value:raise ValueError(message)


def receive(path, *, raw=False, run=subprocess.run):
    result=run(['gh','api',f'repos/{REPO}/'+path],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Required actual CI evidence unavailable')
    return result.stdout if raw else json.loads(result.stdout)


def digest(value):return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':')).encode()).hexdigest()


def verify_checks(cfg,read=receive):
    c=cfg['candidate']; actual=read('rules/branches/main')
    contexts=set()
    for rule in actual:
        if rule.get('type')=='required_status_checks':
            for row in rule['parameters']['required_status_checks']:
                require(row.get('integration_id')==15368,'Unexpected required CI integration');contexts.add(row['context'])
    require(REQUIRED<=contexts,'Protected main required checks missing')
    checks=[];seen=set()
    for cid in c['ci_check_ids']:
        row=read(f'check-runs/{cid}')
        require(row.get('id')==cid and row.get('head_sha')==c['ci_head'] and row.get('status')=='completed' and row.get('conclusion')=='success' and row.get('app',{}).get('id')==15368 and row.get('name') not in seen,'Wrong source/check or unsuccessful exact CI')
        seen.add(row['name']);checks.append({k:row[k] for k in ('id','name','head_sha','status','conclusion')})
    require(contexts<=seen,'Required protected CI evidence incomplete')
    require(digest(sorted(checks,key=lambda x:x['id']))==c['ci_receipt_sha256'],'Protected CI receipt digest changed')


def ordered_job_receipt(job):
    obj={k:job[k] for k in ('id','name','head_sha','run_id','status','conclusion','labels','runner_name')}
    steps=job.get('steps');require(isinstance(steps,list) and bool(steps),'Missing actual ordered runner steps')
    obj['steps']=[{k:s[k] for k in ('number','name','status','conclusion')} for s in steps]
    require(all(s['status']=='completed' and s['conclusion']=='success' for s in obj['steps']),'Actual runner step did not succeed')
    require(all(type(s['number']) is int and s['number']>0 for s in obj['steps']) and [s['number'] for s in obj['steps']]==sorted(set(s['number'] for s in obj['steps'])),'Unexpected runner step ordering')
    return obj


def run_receipt(run):
    return {k:run[k] for k in ('id','path','head_branch','head_sha','status','conclusion','event')}


def verify_legacy_289_log_unavailable(c,job,run,workflow_blob):
    # Exact historical .289 raw log was independently read and verified by the
    # authorized local supervisor. The hosted read-only job token can obtain
    # job/run/steps but cannot fetch cross-run logs. This is NOT a general
    # fallback and cannot accept caller-supplied alternate receipts.
    raw=LEGACY_289_PROOF.read_bytes()
    require(hashlib.sha256(raw).hexdigest()==LEGACY_289_PROOF_SHA256,'Pinned historical proof file changed')
    p=json.loads(raw);require(p.get('schema')==1 and p.get('purpose')=='exact Alpha.289 historical hosted log access limitation only','Unexpected historical proof')
    require(c==p.get('candidate') and digest(c)==p.get('candidate_sha256'),'Not the exact independently verified .289 historical candidate receipt')
    require(c['source']=='3bd4fa4437f7e01f83ca78e7309850e02a096229' and c['build']==289 and c['runner_job_id']==160705124475 and c['runner_label']=='macos-26-intel' and c['runner_receipt_sha256']==p.get('actual_authorized_raw_log_sha256'),'Wrong fixed historical runner identity')
    require(workflow_blob==p.get('runner_workflow_blob'),'Historical generic runner workflow blob changed')
    j=ordered_job_receipt(job);r=run_receipt(run)
    require(j==p.get('runner_job') and digest(j)==p.get('runner_job_sha256') and r==p.get('runner_run') and digest(r)==p.get('runner_run_sha256'),'Historical runner job/run/ordered step receipt changed')
    marker=f"AUTONOMOUS_UNSIGNED_DEVICE_CAPABILITY_PASS {c['source']} {c['build']} {c['runner_label']} XCODE_26_5_17F42"
    require(p.get('terminal_marker')==marker and re.fullmatch(r'[0-9a-f]{64}',p.get('hosted_readonly_diagnostic_log_sha256','')),'Historical raw-log or access-limitation evidence incomplete')
    print('EXACT_289_PINNED_RAW_LOG_AND_LIVE_ORDERED_JOB_RECEIPT_VERIFIED')


NATIVE_TERMINAL_CHECKS=['pinned_host_xcode_sdk_export','exact_published_notes','unsigned_production_identity','packaged_privacy_source','exact_locale_payload','native_localized_permissions','arm64_physical_ios_binaries','ordinary_runtime_ffi_exports_no_labs']
NATIVE_HASH_KEYS={'notes','locale_receipt','info','privacy','runner_binary','app_framework','flutter_framework','native_permission_sources','runtime_exports'}


def exact_product_contract(source):
    def read(path):return subprocess.check_output(['git','--no-replace-objects','-C',str(ad.ROOT),'show',source+':'+path],text=True)
    tree=ast.parse(read('packaging/regular-locale-payload.py'));hits=[node.value for node in tree.body if isinstance(node,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='LOCALES' for t in node.targets)]
    require(len(hits)==1,'Missing actual product locale pins');locales=ast.literal_eval(hits[0]);require(isinstance(locales,tuple) and 'en' not in locales and len(set(locales))==len(locales),'Malformed product locale pins')
    symbols=set(re.findall(r"'((?:ocf_)[a-zA-Z0-9_]+)'",read('lib/engine.dart')))
    excluded={'ocf_android_shared_engine','ocf_labs_visual_enable','ocf_labs_visual_read','ocf_labs_analysis_enable','ocf_labs_analysis_latest','ocf_labs_analysis_spectrum'}
    require(not ({n for n in symbols if n.startswith('ocf_labs_')}-excluded),'Unknown ordinary ABI contract')
    return ['en']+list(locales),len(symbols-excluded)


def verify_attested_runner(c,job,run,contract=exact_product_contract,attest_run=subprocess.run):
    proof=c['runner_attested_receipt'];fields={'schema','kind','source','tag','build','workflow_sha','run_id','job','runner_label','host_arch','xcode_build','sdk','bundle','device_arch','ordinary_abi_count','locales','checks','hashes','unsigned'}
    require(isinstance(proof,dict) and set(proof)==fields,'Malformed native terminal attestation receipt')
    expected={'schema':2,'kind':'unsigned_ios_device_terminal','source':c['source'],'tag':c['tag'],'build':c['build'],'workflow_sha':run['head_sha'],'run_id':run['id'],'job':'device-package','runner_label':c['runner_label'],'host_arch':'x86_64' if c['runner_label']=='macos-26-intel' else 'arm64','xcode_build':'17F42','bundle':'org.ocfproject.ocf','device_arch':'arm64','checks':NATIVE_TERMINAL_CHECKS,'unsigned':True}
    require(all(proof.get(k)==v for k,v in expected.items()) and re.fullmatch(r'26\.[0-9]+(?:\.[0-9]+)?',proof.get('sdk','')),'Native terminal receipt scope/source/runner changed')
    locales,count=contract(c['source']);require(proof['locales']==locales and proof['ordinary_abi_count']==count,'Actual admitted locale/ordinary ABI contract differs')
    hashes=proof['hashes'];require(isinstance(hashes,dict) and set(hashes)==NATIVE_HASH_KEYS and all(isinstance(v,str) and re.fullmatch(r'[0-9a-f]{64}',v) for v in hashes.values()) and hashes['notes']==c['release_receipt_sha256'],'Actual package hash inventory/notes differs')
    raw=json.dumps(proof,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode();require(hashlib.sha256(raw).hexdigest()==c['runner_receipt_sha256'],'Actual terminal receipt canonical SHA changed')
    ordered=ordered_job_receipt(job);names=[s['name'] for s in ordered['steps']];required=['Verify selected host, exact Xcode and public internal export options','Build exact production identity unsigned device package and verify native resources','Run actions/attest@1e69f48acb82d1966a394da916b4c1698aa569d6','Run actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02']
    require(all(n in names for n in required) and [names.index(n) for n in required]==sorted(names.index(n) for n in required),'Missing or reordered actual native/attestation steps')
    with tempfile.TemporaryDirectory() as directory:
        path=Path(directory)/'native-terminal.json';path.write_bytes(raw)
        args=['gh','attestation','verify',str(path),'--repo',REPO,'--signer-workflow',REPO+'/'+RUNNER_WORKFLOW,'--source-ref','refs/heads/main','--source-digest',run['head_sha'],'--signer-digest',run['head_sha'],'--deny-self-hosted-runners','--predicate-type','https://slsa.dev/provenance/v1','--format','json']
        result=attest_run(args,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False);require(result.returncode==0,'Exact protected native terminal attestation unavailable or invalid')
        verified=json.loads(result.stdout);require(isinstance(verified,list) and bool(verified),'No verified native workload attestation')
    print('EXACT_ATTESTED_NATIVE_TERMINAL_RECEIPT_VERIFIED')


def verify_runner(cfg,read=receive,verify_workflow=None):
    c=cfg['candidate'];job=read(f"actions/jobs/{c['runner_job_id']}")
    require(job.get('id')==c['runner_job_id'] and job.get('name')=='device-package' and job.get('status')=='completed' and job.get('conclusion')=='success' and job.get('labels')==[c['runner_label']] and job.get('runner_name'),'Actual exact chosen runner rehearsal unsuccessful')
    run=read(f"actions/runs/{job['run_id']}")
    require(run.get('path','').split('@')[0]==RUNNER_WORKFLOW and run.get('status')=='completed' and run.get('conclusion')=='success' and run.get('head_sha')==job.get('head_sha') and run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch','Unexpected no-secret runner rehearsal workflow')
    if verify_workflow is None:
        def verify_workflow(source):
            require(re.fullmatch(r'[0-9a-f]{40}',source),'Invalid actual rehearsal control SHA')
            subprocess.run(['git','--no-replace-objects','-C',str(ad.ROOT),'merge-base','--is-ancestor',source,'HEAD'],check=True)
            read_blob=lambda rev:subprocess.check_output(['git','--no-replace-objects','-C',str(ad.ROOT),'rev-parse',rev+':'+RUNNER_WORKFLOW],text=True).strip()
            blob=read_blob(source);require(blob==read_blob('HEAD'),'Actual runner rehearsal workflow changed');return blob
    workflow_blob=verify_workflow(run['head_sha'])
    if 'runner_attested_receipt' in c:verify_attested_runner(c,job,run);return
    try:raw=read(f"actions/jobs/{job['id']}/logs",raw=True)
    except ValueError:
        verify_legacy_289_log_unavailable(c,job,run,workflow_blob);return
    # A supplied/accessible but wrong raw log never uses the fallback.
    require(hashlib.sha256(raw).hexdigest()==c['runner_receipt_sha256'],'Actual native proof log digest changed')
    line=f"AUTONOMOUS_UNSIGNED_DEVICE_CAPABILITY_PASS {c['source']} {c['build']} {c['runner_label']} XCODE_26_5_17F42"
    require(any(re.search(r'Z '+re.escape(line)+r'$',s) for s in raw.decode().splitlines()),'Actual exact product/runner native device witness missing')


def main():
    cfg=ad.admission();verify_checks(cfg);verify_runner(cfg);print('EXACT_REQUIRED_CI_AND_NATIVE_RUNNER_RECEIPTS_VERIFIED')

if __name__=='__main__':
    try:main()
    except (ValueError,OSError,TypeError,KeyError,subprocess.CalledProcessError):sys.exit('Independent exact CI/native candidate evidence failed; no privileged Apple job')
