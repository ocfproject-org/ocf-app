#!/usr/bin/env python3
"""Validate bounded held Windows ordinary UI evidence; never asset or distribution admission."""
import json, re, sys
from pathlib import Path
SCENES=('stillwater','energy-bar','trip','box','paths')
ACTIONS={'stillwater':['save-appearance','hide-show'], 'energy-bar':['play-pause','next-reset'], 'trip':['play-pause','next-reset'], 'box':['play-pause','next-reset'], 'paths':['change-duration','play-pause','restart','camera-reset']}
KEYS={'schema','kind','source','phase','terminal','passed','lastControl','controlDiagnostic','nativeActions','menuPointerActions','readFailures','lastReadHresult','errorKind','errorType','errorHresult','errorLine','scenes','coldAppearanceSaved','coldPathsOptionObserved','networkIsolated','independentAudioPlaybackVerified','packageBuilt','productionAdmission','distributionAuthorized'}
FALSE=('networkIsolated','independentAudioPlaybackVerified','packageBuilt','productionAdmission','distributionAuthorized')
def check(raw,source,exit_code):
 if not isinstance(raw,dict) or set(raw)!=KEYS or raw['schema']!=1 or raw['kind']!='held-windows-main-guided-ui-only' or not re.fullmatch('[a-f0-9]{40}',source) or raw['source']!=source or raw['terminal'] is not True or any(raw[k] is not False for k in FALSE):raise ValueError('Invalid held-only ordinary Windows receipt')
 diagnostic=raw['controlDiagnostic']
 allowed_caption={'OCF Preview','Play','Listen','Library','Create','Settings','Visual practice','Detailed 3D','Learn Energy Bar Tool · Focus 10','Focus 15 → 21','Energy Conversion Box','Paths · Guided backgrounds','Save appearance','Hide imagery','Show imagery','Back','Detailed view. Escape returns to app controls.','Detailed 3D style','Play','Pause','Next','Restart','Next step','Reset','5 Minutes','Done','Play visuals','Pause visuals','Restart visuals','Reset camera'}
 if raw['lastControl'] is not None and raw['lastControl'] not in allowed_caption:raise ValueError('Unbounded control diagnostic')
 if raw['errorKind'] not in (None,'observation-deadline','ambiguous-control','owned-window-lost','action-unavailable','tree-bound','viewport-client-unavailable','viewport-bounds','viewport-unowned','viewport-count','control-unowned','menu-pointer-unavailable','other'):raise ValueError('Unbounded failure kind')
 if diagnostic is not None:
  if set(diagnostic)!={'caption','accessibilityApi','ownedWindows','ownedNodes','exactVisible','exactEnabled','ownedWindowTitleExact','screen'} or diagnostic['accessibilityApi']!='MSAA' or diagnostic['caption'] not in allowed_caption or type(diagnostic['ownedWindowTitleExact']) is not bool:raise ValueError('Invalid owned control diagnostic')
  if any(type(diagnostic[k]) is not int or not 0<=diagnostic[k]<=1200 for k in ('ownedNodes','exactVisible','exactEnabled')) or diagnostic['exactEnabled']>diagnostic['exactVisible'] or diagnostic['exactVisible']>diagnostic['ownedNodes'] or type(diagnostic['ownedWindows']) is not int or not 0<=diagnostic['ownedWindows']<=1:raise ValueError('Invalid control counts')
  if set(diagnostic['screen'])!={'OCF Preview','Play','Listen','Library','Create','Settings','Visual practice','Detailed 3D','3D unavailable on this device.'} or any(type(v) is not int or not 0<=v<=1200 for v in diagnostic['screen'].values()):raise ValueError('Unbounded screen diagnostic')
 if type(raw['nativeActions']) is not int or not 0<=raw['nativeActions']<=100:raise ValueError('Invalid native action count')
 if type(raw['menuPointerActions']) is not int or not 0<=raw['menuPointerActions']<=6 or raw['menuPointerActions']>raw['nativeActions']:raise ValueError('Invalid exact menu input count')
 if type(raw['readFailures']) is not int or not 0<=raw['readFailures']<=20000 or type(raw['lastReadHresult']) is not int or not -2147483648<=raw['lastReadHresult']<=0 or (raw['readFailures']==0)!=(raw['lastReadHresult']==0):raise ValueError('Invalid bounded COM read diagnostic')
 if raw['errorType'] is not None and (not isinstance(raw['errorType'],str) or not re.fullmatch(r'[A-Za-z][A-Za-z0-9]{0,79}',raw['errorType'])):raise ValueError('Invalid bounded exception type')
 if raw['errorHresult'] is not None and (type(raw['errorHresult']) is not int or not -2147483648<=raw['errorHresult']<=2147483647):raise ValueError('Invalid bounded exception HRESULT')
 if raw['errorLine'] is not None and (type(raw['errorLine']) is not int or not 0<=raw['errorLine']<=10000):raise ValueError('Invalid bounded exception line')
 rows=raw['scenes']
 if not isinstance(rows,list) or len(rows)>len(SCENES):raise ValueError('Invalid route inventory')
 for row,scene in zip(rows,SCENES):
  if not isinstance(row,dict) or set(row)!={'scene','pixels','actions'} or row['scene']!=scene or row['actions']!=ACTIONS[scene]:raise ValueError('Missing or unexpected route/action evidence')
  p=row['pixels']
  if not isinstance(p,dict) or set(p)!={'samples','lit','varied','distinct','changed'}:raise ValueError('Malformed compositor evidence')
  if p['samples']!=2304 or not all(type(v) is int and 0<=v<=2304 for v in p.values()) or p['lit']<=20 or p['varied']<=20 or p['distinct']<8 or (scene!='stillwater' and p['changed']<=20):raise ValueError('Insufficient actual compositor evidence')
 if raw['passed'] is True:
  if diagnostic is None or diagnostic['ownedWindows']!=1 or raw['nativeActions']!=40 or raw['menuPointerActions']!=6 or any(raw[k] is not None for k in ('errorKind','errorType','errorHresult','errorLine')) or exit_code!=0 or raw['phase']!='complete' or len(rows)!=len(SCENES) or raw['coldAppearanceSaved'] is not True or raw['coldPathsOptionObserved'] is not True:raise ValueError('Incomplete ordinary app route/settings evidence')
  return True
 if raw['passed'] is not False or exit_code==0:raise ValueError('False terminal status')
 return False
if __name__=='__main__':
 p=Path(sys.argv[1])
 if not p.is_file() or p.is_symlink() or p.stat().st_size>32768:raise ValueError('Invalid bounded evidence file')
 data=json.loads(p.read_text(encoding='utf-8-sig'));sys.exit(0 if check(data,sys.argv[2],int(sys.argv[3])) else 1)
