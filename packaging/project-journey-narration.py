#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Regenerate/verify original OCF local reading text against an exact Core checkout."""
import argparse, json, os, subprocess, yaml, re, pathlib
parser=argparse.ArgumentParser(description=__doc__); parser.add_argument('core',type=pathlib.Path); parser.add_argument('--check',action='store_true'); parser.add_argument('--output',type=pathlib.Path,default=pathlib.Path(__file__).resolve().parents[1]/'assets/help/journey-narration.json'); args=parser.parse_args(); core=args.core; out=args.output; sha='4939aaf520277b20ad0b9b5f36a42eac8dfdc59c'
files=['shared-session-003','ordered-preparation-001','optional-preparation-003','OCF-EXP-007-Energy-Ball','OCF-FND-004-Relax','relaxation-short-001']
shared='hplus.shared.'; optional='hplus.optional.'; energy='hplus.function.ocf-exp-007.'
sections={
 'body-comfort.full':[shared+'body-comfort'],
 'preparation.full':[shared+'transmutation-box.'+k for k in ('begin','place','complete')],
 'preparation.reminder':[shared+'transmutation-box.'+k for k in ('place','complete')],
 'relaxation.full':[shared+'settling.'+k for k in ('begin','support','face','jaw-neck','shoulders','hands','chest-breathing','abdomen-lower-back','hips-thighs','lower-legs-feet','whole-body-awareness')],
 'relaxation.short':[shared+'settling.brief'],
 'resonant-tuning.full':[optional+'resonant-tuning.v3.'+k for k in ('begin','complete')],
 'resonant-tuning.reminder':[optional+'resonant-tuning.'+k for k in ('begin','complete')],
 'energy-ball.full':[energy+'guided-first']+[energy+'guided-healing-'+str(n) for n in range(2,6)]+[optional+'energy-ball.v3.complete'],
 'energy-ball.reminder':[optional+'energy-ball.v3.'+k for k in ('begin','complete')],
 'focus-ten.full':[shared+'focus10.approach']+[shared+'relaxation.short.'+n for n in ('one','two','three','four','five','six','seven','eight','nine','ten')]+[shared+'focus10.ready'],
}
res={'schema':1,'sourceCommit':sha,'sourceRepository':'ocfproject-org/open-consciousness-functions','sections':sections,'locales':{}}
for lang in ['en-US','es','pt-BR','fr','zh-Hans']:
 docs={f:yaml.safe_load(subprocess.check_output(['git','-C',str(core),'show',f'{sha}:locales/{lang}/{f}.yaml'], env={**os.environ,'GIT_NO_LAZY_FETCH':'1'})) for f in files}
 entries={k:(f,v) for f,d in docs.items() for k,v in d.get('entries',{}).items()}; command=docs['OCF-EXP-007-Energy-Ball']; relax=docs['OCF-FND-004-Relax']
 substitutions={'cue.id.OCF-CMD-EXP-007-PRIMARY':command['activation']['spoken_cue']['text'],'cue.id.OCF-CMD-EXP-007-DEFLATE':next(c['spoken_cue']['text'] for c in command['secondary_commands'] if c['command_id']=='OCF-CMD-EXP-007-DEFLATE'),'cue.id.OCF-CMD-FND-004-PRIMARY':relax['activation']['spoken_cue']['text'],'function.title.OCF-FND-004':relax['title']['text']}
 lookup={}
 for keys in sections.values():
  for k in keys:
   file,v=entries[k];t=v['text']; assert isinstance(t,str) and t.strip() and (lang!='en-US' or v['status']=='reviewed'),(lang,k,v['status']); t=re.sub(r'{{\s*([^{}]+?)\s*}}',lambda m:substitutions[m.group(1)],t);assert '{{' not in t and '}}' not in t; lookup[k]={'text':t,'status':v['status'],'source':f'locales/{lang}/{file}.yaml','version':v['version']}
 res['locales'][lang]=lookup
rendered=(json.dumps(res,ensure_ascii=False,indent=2)+'\n').encode('utf-8')
if args.check:
    if out.read_bytes()!=rendered: raise SystemExit('Local reading projection differs from exact Core inputs.')
else:
    out.write_bytes(rendered)
print('Verified original local preparation reading projection',len(rendered),'bytes')
