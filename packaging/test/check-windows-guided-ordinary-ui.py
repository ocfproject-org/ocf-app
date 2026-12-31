#!/usr/bin/env python3
"""Validate bounded held Windows ordinary UI evidence; never asset or distribution admission."""
import json, re, sys
from pathlib import Path
SCENES=('stillwater','energy-bar','trip','box','paths')
ACTIONS={'stillwater':['save-appearance','hide-show'], 'energy-bar':['play-pause','next-reset'], 'trip':['play-pause','next-reset'], 'box':['play-pause','next-reset'], 'paths':['change-duration','play-pause','restart','camera-reset']}
KEYS={'schema','kind','source','phase','terminal','passed','scenes','coldAppearanceSaved','coldPathsOptionObserved','networkIsolated','independentAudioPlaybackVerified','packageBuilt','productionAdmission','distributionAuthorized'}
FALSE=('networkIsolated','independentAudioPlaybackVerified','packageBuilt','productionAdmission','distributionAuthorized')
def check(raw,source,exit_code):
 if not isinstance(raw,dict) or set(raw)!=KEYS or raw['schema']!=1 or raw['kind']!='held-windows-main-guided-ui-only' or not re.fullmatch('[a-f0-9]{40}',source) or raw['source']!=source or raw['terminal'] is not True or any(raw[k] is not False for k in FALSE):raise ValueError('Invalid held-only ordinary Windows receipt')
 rows=raw['scenes']
 if not isinstance(rows,list) or len(rows)>len(SCENES):raise ValueError('Invalid route inventory')
 for row,scene in zip(rows,SCENES):
  if not isinstance(row,dict) or set(row)!={'scene','pixels','actions'} or row['scene']!=scene or row['actions']!=ACTIONS[scene]:raise ValueError('Missing or unexpected route/action evidence')
  p=row['pixels']
  if not isinstance(p,dict) or set(p)!={'samples','lit','varied','distinct','changed'}:raise ValueError('Malformed compositor evidence')
  if p['samples']!=2304 or not all(type(v) is int and 0<=v<=2304 for v in p.values()) or p['lit']<=20 or p['varied']<=20 or p['distinct']<8 or (scene!='stillwater' and p['changed']<=20):raise ValueError('Insufficient actual compositor evidence')
 if raw['passed'] is True:
  if exit_code!=0 or raw['phase']!='complete' or len(rows)!=len(SCENES) or raw['coldAppearanceSaved'] is not True or raw['coldPathsOptionObserved'] is not True:raise ValueError('Incomplete ordinary app route/settings evidence')
  return True
 if raw['passed'] is not False or exit_code==0:raise ValueError('False terminal status')
 return False
if __name__=='__main__':
 p=Path(sys.argv[1])
 if not p.is_file() or p.is_symlink() or p.stat().st_size>32768:raise ValueError('Invalid bounded evidence file')
 data=json.loads(p.read_text(encoding='utf-8-sig'));sys.exit(0 if check(data,sys.argv[2],int(sys.argv[3])) else 1)
