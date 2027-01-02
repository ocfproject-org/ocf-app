#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify actual signed Preview upgrade on an explicitly owned disposable emulator."""
import argparse, pathlib, subprocess, time, xml.etree.ElementTree as E, re, hashlib, json, os
from importlib import import_module
P=import_module('prepare-local-preview-pair')
cli=argparse.ArgumentParser(description=__doc__)
for name in ('tag','source','predecessor-tag','serial','avd'):
    cli.add_argument('--'+name,required=True)
cli.add_argument('--run-id',required=True,type=int)
for name in ('pair','predecessor','output'):
    cli.add_argument('--'+name,required=True,type=pathlib.Path)
args=cli.parse_args()
if not __debug__ or os.environ.get('GITHUB_ACTIONS') or not re.fullmatch(r'emulator-[0-9]{4,5}',args.serial) or not re.fullmatch(r'OCFRelease[0-9]+Disposable',args.avd):
    cli.error('Local owned disposable emulator required')
version,build=P.identity(args.tag,args.source,args.run_id)
prev_version,prev_build=P.identity(args.predecessor_tag,args.source,args.run_id)
assert prev_build < build
pkg='org.ocfproject.ocf.preview'; serial=args.serial; adb=str(pathlib.Path(os.environ['ANDROID_HOME'])/'platform-tools/adb')
receipt=args.pair/'preview-preparation.json'; r=json.loads(receipt.read_text()); old=args.predecessor;new=args.pair/f'ocf-preview_{version}_android_x64.apk'
assert (r['tag'],r['source'],r['run_id'],r['run_attempt'])==(args.tag,args.source,args.run_id,1)
entry=[x for x in r['signed']['assets'] if x['abi']=='x86_64']; assert len(entry)==1; x=entry[0]
assert x['file']==new.name and x['package']==pkg and x['build']==build and x['bytes']==new.stat().st_size and x['signerSha256']=='768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c'
assert P.digest(new)==x['sha256']
prior=P.gh(f'releases/tags/{args.predecessor_tag}'); ref=P.gh(f'git/ref/tags/{args.predecessor_tag}')
assert prior['draft'] is False and prior['prerelease'] is True and prior['published_at'] and prior['target_commitish']==r['previous'] and (ref['object']['sha'],ref['object']['type'])==(r['previous'],'commit')
assert old.name==f'ocf-preview_{prev_version}_android_x64.apk'
prior_assets=[a for a in prior['assets'] if a['name']==old.name];assert len(prior_assets)==1;pa=prior_assets[0]
assert pa['state']=='uploaded' and pa['size']==old.stat().st_size and pa['digest']=='sha256:'+P.digest(old)
root=args.output;root.mkdir(mode=0o700)
def a(*args,check=True,timeout=60): return subprocess.run([adb,'-s',serial,*args],check=check,timeout=timeout,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
def save(name,r): (root/name).write_text(r.stdout); return r.stdout
def ui(name):
 for i in range(5):
  r=a('shell','uiautomator','dump','/sdcard/ocf-local-release-ui.xml',check=False,timeout=40)
  if r.returncode==0:
   t=a('shell','cat','/sdcard/ocf-local-release-ui.xml').stdout; (root/name).write_text(t); return list(E.fromstring(t).iter('node'))
  time.sleep(2)
 raise RuntimeError('UI dump unavailable')
def tap(n):
 x1,y1,x2,y2=map(int,re.findall(r'\d+',n['bounds'])); a('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));time.sleep(2)
def find(nodes,match): return next((n.attrib for n in nodes if match(n.attrib)),None)
def desc(x): return x.get('content-desc','')+' '+x.get('text','')
def settings(prefix):
 for i in range(4):
  nodes=ui(f'{prefix}-ui-{i}.xml'); item=find(nodes,lambda n:'Settings\nTab 4 of 4' in desc(n)); assert item, 'Settings tab missing'
  if item.get('selected')=='true':break
  tap(item)
 else:raise RuntimeError('Settings not selected')
 for i in range(5):
  nodes=ui(f'{prefix}-settings-{i}.xml'); item=find(nodes,lambda n:'App theme\n' in desc(n));
  if item: return item
  a('shell','input','swipe','520','1830','520','650','400');time.sleep(1)
 raise RuntimeError('App theme selector missing')
def launch(prefix): save(prefix+'-start.log',a('shell','am','start','-W','-n',pkg+'/.MainActivity'));time.sleep(4)
for i in range(75):
 r=a('shell','getprop','sys.boot_completed',check=False,timeout=10)
 if r.returncode==0 and r.stdout.strip()=='1':break
 time.sleep(4)
else:raise RuntimeError('Emulator boot timed out')
assert serial+'\tdevice' in subprocess.check_output([adb,'devices'],text=True); assert a('emu','avd','name').stdout.splitlines()[0]==args.avd, 'Refusing a non-owned emulator'; assert not a('shell','pm','path',pkg,check=False).stdout.startswith('package:'), 'Expected clean disposable emulator'; a('shell','input','keyevent','82');a('logcat','-c'); save('runtime-predecessor-install.log',a('install',str(old),timeout=180)); launch('runtime-predecessor'); selector=settings('runtime-predecessor');tap(selector); menu=ui('runtime-theme-menu.xml');light=find(menu,lambda n:desc(n).strip()=='Light'); assert light; tap(light); assert 'Light' in desc(settings('runtime-predecessor-theme-set'))
assert f'versionCode={prev_build}' in save('runtime-predecessor-package.txt',a('shell','dumpsys','package',pkg)); a('shell','am','force-stop',pkg); save('runtime-upgrade-install.log',a('install','-r',str(new),timeout=180)); launch('runtime-upgrade'); p=save('runtime-upgrade-package.txt',a('shell','dumpsys','package',pkg)); assert f'versionCode={build}' in p; assert 'Light' in desc(settings('runtime-upgrade-theme-retained')); a('shell','am','force-stop',pkg); launch('runtime-cold-restart'); assert 'Light' in desc(settings('runtime-cold-theme-retained')); r=a('install','-r',str(old),check=False,timeout=180); s=save('runtime-downgrade-rejection.log',r); assert r.returncode!=0 and 'INSTALL_FAILED_VERSION_DOWNGRADE' in s; assert f'versionCode={build}' in save('runtime-after-downgrade.txt',a('shell','dumpsys','package',pkg)); launch('runtime-final'); top=save('runtime-top-resumed.txt',a('shell','dumpsys','activity','activities'));assert pkg in top; crash=save('runtime-crash-buffer.txt',a('logcat','-b','crash','-d'));assert pkg not in crash;print('PASS: actual prior-to-current upgrade, Light saved and cold retained, downgrade rejected, no app crash')

proof={'schema':1,'kind':'local-signed-preview-upgrade','tag':args.tag,'source':args.source,'run_id':args.run_id,'run_attempt':1,'release_id':r['release_id'],'previous':r['previous'],'predecessor_tag':args.predecessor_tag,'predecessor_sha256':P.digest(old),'candidate_sha256':P.digest(new),'preparation_sha256':P.digest(receipt),'build':build,'upgrade':True,'cold_settings_retained':True,'downgrade_rejected':True,'no_app_crash':True,'evidence':{p.name:P.digest(p) for p in root.iterdir() if p.is_file()}}
(root/'runtime-proof.json').write_text(json.dumps(proof,sort_keys=True,indent=2)+'\n')
