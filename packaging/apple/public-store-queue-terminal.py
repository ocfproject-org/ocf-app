#!/usr/bin/env python3
"""Emit a canonical secret-free eligible Store receipt from actual provider readback."""
import hashlib,importlib.util,json,os,sys
from pathlib import Path
P=Path(__file__).resolve().parent

def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m

def receipt(platform,provider,package_sha,evidence):
    q=load('public-store-delivery-queue');item=evidence['item'];intent=evidence['intent'];run=evidence['dispatch']['run_id']
    expected={'platform':platform,'version':'1.0','build':str(item['build']),'eligible':True,'processing':'VALID','audience':'APP_STORE_ELIGIBLE','submission_authorized':False}
    q.require(item['platform']==platform and all(provider.get(k)==v for k,v in expected.items()),'No actual eligible provider result')
    proof={'schema':1,'event':'VALID_ELIGIBLE','queue_sha256':q.digest(item),'intent_sha256':q.digest(intent),'run_id':run,
           'source':item['source'],'platform':platform,'marketing':'1.0','build':item['build'],'processing':'VALID',
           'audience':'APP_STORE_ELIGIBLE','eligible':True,'submission_authorized':False,'build_id':provider['build_id'],'package_sha256':package_sha}
    return q.terminal_shape(item,intent,run,proof)

def main():
    if len(sys.argv)!=4:raise ValueError('Expected platform, verified package and signed receipt hash')
    source=load('public-store-source-admission');e=source.queue_evidence(os.environ)
    if e is None:raise ValueError('Not an actual standing queue delivery')
    provider=json.load(sys.stdin);package=Path(sys.argv[2]);
    if not package.is_file() or package.is_symlink():raise ValueError('Missing verified signed package')
    h=hashlib.sha256()
    with package.open('rb') as f:
        for block in iter(lambda:f.read(4*1024*1024),b''):h.update(block)
    if h.hexdigest()!=sys.argv[3]:raise ValueError('Signed package changed after provider send')
    proof=receipt(sys.argv[1],provider,h.hexdigest(),e)
    out=Path(os.environ['RUNNER_TEMP'])/'ocf-public-store-terminal';out.mkdir(exist_ok=False)
    (out/'provider-terminal.json').write_bytes(load('public-store-delivery-queue').canonical(proof))

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,TypeError,OSError):sys.exit('Exact queue terminal receipt unavailable; do not retry upload.')
