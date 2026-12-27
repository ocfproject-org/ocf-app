#!/usr/bin/env python3
"""Exact protected-main iPad language diagnostic; never creates listing assets."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess

spec = importlib.util.spec_from_file_location('schema2', Path(__file__).parents[1] / 'listing-capture/schema2_diagnostic.py')
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)
progress_spec = importlib.util.spec_from_file_location('native_steps', Path(__file__).with_name('native_steps.py'))
progress = importlib.util.module_from_spec(progress_spec)
progress_spec.loader.exec_module(progress)

WORKFLOW = '.github/workflows/apple-listing-ipad-language-read-diagnostic.yml'
TRIALS = ('01-english', '02-english', '03-english')
CHOICES = {'device','english','spanish','brazilianPortuguese','french','simplifiedChinese'}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def context(env, phase):
    require(phase in ('stage','native'), 'Invalid diagnostic phase')
    exact = {'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':gate.REPOSITORY,
             'GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main',
             'GITHUB_REF_PROTECTED':'true','GITHUB_WORKFLOW_REF':f'{gate.REPOSITORY}/{WORKFLOW}@refs/heads/main',
             'RUNNER_OS':'Linux' if phase=='stage' else 'macOS',
             'SOURCE':gate.SOURCE,'BUILD':gate.BUILD,'SLOT':'ipad-13'}
    for k,v in exact.items():
        require(env.get(k)==v,f'Unexpected {k}')
    control=env.get('GITHUB_SHA','')
    require(re.fullmatch(r'[0-9a-f]{40}',control) and env.get('GITHUB_WORKFLOW_SHA')==control,'Unexpected workflow SHA')
    return control


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_json(path):
    require(path.is_file() and not path.is_symlink() and path.stat().st_size<=32768,'Invalid bounded diagnostic file')
    return json.loads(path.read_text())


def validate_observation(data):
    require(isinstance(data,dict) and set(data)=={'status','elapsed_ms','choice','error_class'},'Missing exact read observation')
    require(type(data['elapsed_ms']) is int and data['elapsed_ms']>=0,'Invalid elapsed ms')
    state=data['status'];choice=data['choice'];error=data['error_class']
    require(state in ('success','error','pending'),'Invalid read status')
    if state=='success':
        require(choice in CHOICES and error is None,'Invalid success observation')
    elif state=='error':
        require(choice is None and isinstance(error,str) and re.fullmatch(r'[A-Za-z_$][A-Za-z0-9_$]{0,79}',error),'Only bounded exception class is allowed')
    else:
        require(choice is None and error is None,'Pending observation cannot claim a result')
    return data


def classify(trial):
    exact={'schema':1,'diagnostic_only':True,'store_upload_allowed':False,'expected':'english',
           'production_locale_marker_verified':True,'capture_count':0}
    boolean_fields=('initial_language_error','initial_language_read_failed','warning_visible','modal_visible','strict_initial_witness_passed')
    for k,v in exact.items():
        require(type(trial.get(k)) is type(v) and trial[k]==v,f'Invalid {k}')
    require(set(trial)==set(exact)|set(boolean_fields)|{'initial_selected','initial_locale','route_locale','initial_ui_elapsed_ms','initial_load','final_load','independent_persisted'},'Unexpected observation fields')
    require(all(type(trial.get(k)) is bool for k in boolean_fields),'Invalid initial witness flags')
    require(trial['initial_selected'] in CHOICES and all(re.fullmatch(r'[A-Za-z-]{1,20}',trial[k]) for k in ('initial_locale','route_locale')),'Invalid initial language identity')
    require(type(trial['initial_ui_elapsed_ms']) is int and trial['initial_ui_elapsed_ms']>=0,'Invalid initial UI elapsed ms')
    first=validate_observation(trial['initial_load']);final=validate_observation(trial['final_load']);stored=validate_observation(trial['independent_persisted'])
    require(first['elapsed_ms']<=final['elapsed_ms'],'Original read elapsed time moved backwards')
    if first['status']!='pending': require(first==final,'Terminal original observation changed')
    passed=(trial['initial_selected']=='english' and trial['initial_locale']=='en' and trial['route_locale']=='en'
            and stored['status']=='success' and stored['choice']=='english'
            and not any(trial[k] for k in boolean_fields[:-1]))
    require(trial['strict_initial_witness_passed'] is passed,'Strict witness result inconsistent with observed initial state')
    if passed:
        require(final['status']=='success' and final['choice']=='english','Successful UI must match actual original read')
        return 'strict_witness_passed'
    if final['status']=='error': return 'original_read_exception_observed'
    if trial['initial_language_read_failed'] and final['status']=='success' and final['elapsed_ms']>=2000:
        return 'read_completed_after_existing_two_second_deadline'
    if trial['initial_language_read_failed'] and final['status']=='pending': return 'original_read_still_pending_after_bounded_observation'
    return 'strict_witness_failed_cause_unresolved'


def summarize(result, control):
    identity=load_json(result/'identity.json')
    exact={'schema':1,'diagnostic_only':True,'store_upload_allowed':False,'source':gate.SOURCE,
           'control':control,'helper_commit':gate.CANDIDATE,'build':int(gate.BUILD),
           'version':'0.1.0-alpha.329','slot':'ipad-13','bundle_id':'org.ocfproject.ocf','capture_count':0}
    for k,v in exact.items():
        require(type(identity.get(k)) is type(v) and identity[k]==v,f'Identity mismatch {k}')
    require(identity['device'] in ('iPad Pro 13-inch (M5)','iPad Pro 13-inch (M4)') and re.fullmatch(r'com\.apple\.CoreSimulator\.SimRuntime\.iOS-\d+-\d+(?:-\d+)?',identity['runtime']),'Wrong native family')
    require(identity['xcode']=='Xcode 26.5\nBuild version 17F42\n','Unexpected Xcode')
    for k in ('native_binary_sha256','app_info_sha256','locale_receipt_sha256'):
        require(re.fullmatch(r'[a-f0-9]{64}',identity[k]),f'Missing {k}')
    command_progress=progress.proved_steps(result)
    rows=[]
    for name in TRIALS:
        path=result/(name+'.json');trial=load_json(path)
        rows.append({'trial':name,'receipt_sha256':sha(path),'classification':classify(trial),'strict_initial_witness_passed':trial['strict_initial_witness_passed']})
    passed=all(r['strict_initial_witness_passed'] for r in rows)
    receipt={'schema':1,'diagnostic_only':True,'store_upload_allowed':False,'capture_count':0,
             'source':gate.SOURCE,'control':control,'helper_commit':gate.CANDIDATE,'build':int(gate.BUILD),
             'identity_sha256':sha(result/'identity.json'),'command_progress':command_progress,
             'trials':rows,'all_strict_witnesses_passed':passed}
    with (result/'outcome.json').open('x') as f: json.dump(receipt,f,indent=2);f.write('\n')
    return passed


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('phase',choices=('stage','native','summarize'));p.add_argument('--root',type=Path,required=True)
    p.add_argument('--candidate-root',type=Path);p.add_argument('--pr-json',type=Path);p.add_argument('--result',type=Path)
    a=p.parse_args();control=context(os.environ,'stage' if a.phase=='stage' else 'native');gate.check_checkout(a.root,control)
    if a.phase=='stage': gate.check_pr(load_json(a.pr_json))
    else:
        gate.check_checkout(a.candidate_root,control,candidate=True)
        if a.phase=='summarize': require(summarize(a.result,control),'One or more real initial strict witnesses failed; diagnostic retained, never listing evidence')


if __name__=='__main__': main()
