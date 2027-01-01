#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held ordinary main-app UI proof, only a fresh isolated hosted X display.

No install or distribution. No screen bytes, logs, user data or raw exceptions
leave the worker. The same compiled real Preview main app owns every action.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import struct
import subprocess
import sys
import tempfile
import time

KIND = 'held-linux-main-guided-ui-only'
SCENES = ('stillwater', 'energy-bar', 'trip', 'box', 'paths')
COLD_SCENES={'cold-appearance':'stillwater','cold-paths':'paths'}
ACTIONS = {
    'stillwater': ('save-appearance', 'hide-show'),
    'energy-bar': ('play-pause', 'next-restart'),
    'trip': ('play-pause', 'next-reset'),
    'box': ('play-pause', 'next-reset'),
    'paths': ('change-duration', 'play-pause', 'seek-reset', 'camera-reset'),
}
PHASES = {'scope', 'start', 'home', *SCENES, 'cold-start', 'cold-appearance', 'cold-paths', 'complete'}
DETAIL = 'Detailed view. Escape returns to app controls.'
MAX_RECEIPT = 32768
LAYOUT_LINE = re.compile(rb'^(?:flutter: )?OCF_GUIDED_VIEWPORT_RECT (stillwater|energy-bar|trip|box|paths) ([0-9]{1,10}) ([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}) ([0-9]{1,7}),([0-9]{1,7})$')

def texture_layout(raw,mode):
    require(len(raw)<=1048576 and mode in SCENES)
    matches=[]
    # Child stdout can end in a line still being written; only complete
    # records are evidence. A malformed complete marker still fails closed.
    raw=raw[:raw.rfind(b'\n')+1]
    for line in raw.splitlines():
        if b'OCF_GUIDED_VIEWPORT_RECT' not in line:continue
        match=LAYOUT_LINE.fullmatch(line)
        require(match is not None)
        matches.append(match.groups())
    if not matches:return None
    last=matches[-1]
    require(last[0].decode('ascii')==mode)
    frames,presented=map(int,last[8:10])
    require(0<frames<=1000000 and 0<presented<=1000000)
    return (int(last[1]),tuple(map(int,last[2:6])),tuple(map(int,last[6:8])),frames,presented)

BOX_BACK_LINE=re.compile(rb'^(?:flutter: )?OCF_GUIDED_BOX_BACK_RECT (box-3d|box) ([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4}),([0-9]{1,4})$')

def box_back_layout(raw,route):
    require(len(raw)<=1048576 and route in ('box-3d','box'))
    markers=[]
    for line in raw[:raw.rfind(b'\n')+1].splitlines():
        if b'OCF_GUIDED_BOX_BACK_RECT' not in line:continue
        m=BOX_BACK_LINE.fullmatch(line);require(m is not None)
        markers.append(m.groups())
    if not markers or markers[-1][0].decode('ascii')!=route:return None
    values=tuple(map(int,markers[-1][1:]));return values[:4],values[4:]

def box_back_bounds(witness):
    require(isinstance(witness,dict) and set(witness)=={'route','rect','client','ownerVerified'}
            and witness['route'] in ('box-3d','box') and witness['ownerVerified'] is True)
    rect,client=witness['rect'],witness['client']
    require(isinstance(rect,list) and len(rect)==4 and isinstance(client,list) and len(client)==4
            and all(type(v) is int for v in rect+client))
    l,t,w,h=rect;x,y,vw,vh=client
    require(0<=x and 0<=y and 160<=vw<=1440 and 90<=vh<=1700 and x+vw<=1440 and y+vh<=1700
            and 0<=l and 0<=t and 16<=w<=128 and 16<=h<=128 and l+w<=vw and t+h<=vh)
    return x+l,y+t,w,h

def owned_client(raw):
    # xwininfo on the exact owned foreground window. Never persist raw text.
    require(len(raw)<=65536)
    values=[]
    for label in ('Absolute upper-left X','Absolute upper-left Y','Width','Height'):
        hits=re.findall(r'^\s*'+re.escape(label)+r':\s*(-?[0-9]{1,5})\s*$',raw,re.M)
        require(len(hits)==1);values.append(int(hits[0]))
    return tuple(values)

def layout_bounds(witness):
    require(isinstance(witness,dict) and set(witness)=={'mode','nativeId','rect','client','ownerVerified','frames','presented'}
            and witness['mode'] in SCENES and type(witness['nativeId']) is int and 0<=witness['nativeId']<=2147483647
            and witness['ownerVerified'] is True
            and all(type(witness[k]) is int and 0<witness[k]<=1000000 for k in ('frames','presented')))
    rect,client=witness['rect'],witness['client']
    require(isinstance(rect,list) and len(rect)==4 and isinstance(client,list) and len(client)==4
            and all(type(v) is int for v in rect+client))
    l,t,w,h=rect;x,y,vw,vh=client
    require(0<=x and 0<=y and 160<=vw<=1440 and 90<=vh<=1700 and x+vw<=1440 and y+vh<=1700
            and 0<=l and 0<=t and w>=160 and h>=90 and l+w<=vw and t+h<=vh)
    return (x+l,y+t,w,h)

# Only a closed synthetic native readiness line is eligible for the hosted log.
# Raw app output never leaves the worker (including on timeout/failure).
READY_LINE = re.compile(rb'^(?:flutter: )?(OCF_GUIDED_READY stillwater (?:ready|awaiting-ready|awaiting-appearance) (?:unavailable|-?[0-9]{1,7}(?:,-?[0-9]{1,7}){16}))$')
VIEWPORT_LINE = re.compile(rb'^(?:flutter: )?(OCF_GUIDED_VIEWPORT_(?:STAGE (?:layout-no-bounds|layout-too-small|layout-not-current|create-pending|create-start|create-reply|on-created)|FAILURE (?:create|resize|visibility|input)))$')
HOST_LINE = re.compile(rb'^(OCF_GUIDED_HOST_(?:CREATE (?:request|validated|opened|reply)|DOCUMENT ready|LIFECYCLE (?:register-failed|native-fail|close) -?[0-9]{1,7}(?:,-?[0-9]{1,7}){16}|DIMENSIONS [0-9]{1,4}(?:,[0-9]{1,4}){3},-?[01]))$')

def ready_diagnostics(log):
    log.seek(0)
    found=[]; ready_count=0; other_count=0
    for n, line in enumerate(log.read(1048576).splitlines()):
        if n>=10000 or len(found)>=24:break
        if len(line)>400:continue
        match=READY_LINE.fullmatch(line)
        if match:
            if ready_count<8:found.append(match.group(1).decode('ascii'));ready_count+=1
            continue
        match=VIEWPORT_LINE.fullmatch(line) or HOST_LINE.fullmatch(line)
        if match and other_count<16:
            found.append(match.group(1).decode('ascii'));other_count+=1
    return found
SEED = {'pose':'standing','field':'rebal','expansion':1.0,'chakra':'all',
        'system':'off','labels':True,'overlay':False,'clockwise':False,
        'speed':1.0,'tint':'gold','quality':'auto','region':'all'}
CLOCK = re.compile(r'^([0-9]{1,2}:[0-9]{2}) / ([0-9]{1,2}:[0-9]{2})(?: · .+)?$')
CONTROL_NAMES = {'Play','Visual practice','Detailed 3D','Learn Energy Bar Tool · Focus 10',
                 'Focus 15 → 21','Energy Conversion Box','Detailed 3D style','Paths · Guided backgrounds',
                 'Save appearance','Hide imagery','Show imagery','Back','Pause','Next','Restart',
                 'Next step','Reset','Settings','5 Minutes','Done','Play visuals','Pause visuals',
                 'Restart visuals','Reset camera','pixel-sample','seek-slider',DETAIL}

CONTROL_STAGES = {'locate','action-lookup','accessible-action','accessible-complete','geometry-locate',
                  'pointer-action','pointer-complete','box-pointer-action','box-pointer-complete','await-visible','visible','selected-home',
                  'viewport-geometry','viewport-crop-check','viewport-sampled'}
NATIVE_FALLBACK_MARKERS = ('Detailed view unavailable',
    '3D unavailable on this device. The lightweight visual practice remains available.',
    '3D unavailable on this device.', '3D unavailable · lightweight view',
    'Lightweight static background · live 3D unavailable')
SCREEN_MARKERS = ('OCF Preview','Listen','Play','Library','Create','Settings','Visual practice',
                  'Detailed 3D','Learn Energy Bar Tool · Focus 10','Focus 15 → 21',
                  'Energy Conversion Box','Paths · Guided backgrounds',DETAIL,'Save appearance',
                  'Hide imagery','Show imagery','Lightweight views','Appearance saved',
                  'Appearance was not saved',*NATIVE_FALLBACK_MARKERS)
ROOT_COUNTS = ('desktopRoots','appRoots','pidErrors','pidUnknown')
SCAN_COUNTS = (*ROOT_COUNTS,'visited','showing','exact','partial','shownExact','visibleExact',
               'sensitiveExact','enabledExact','actionableExact','selectedExact','boundedExact','extentErrors','zeroExtent',
               'uniqueBounds','preferredBounds',
               'playExact','playShown','playSelected')
MAX_ATSPI_ROOTS=128
MAX_ATSPI_NODES=1200
HOME_REQUIRED=('OCF Preview','Listen','Play','Visual practice')
PRACTICE_MARKERS=('Detailed 3D','Learn Energy Bar Tool · Focus 10','Focus 15 → 21',
                  'Energy Conversion Box','Paths · Guided backgrounds')
SUPPORTED_ACTIONS={'click','activate','press','tap'}
ACTION_STATES={'not-queried','available','unavailable','lookup-error','ambiguous'}
TARGET_ROLES={'unknown','push-button','page-tab','radio-button','check-box','other'}
ROLE_PROBES={'not-queried','returned','none','unknown','lookup-error'}

PROFILE_COMPONENTS = {'HOME':'home','XDG_CONFIG_HOME':'config','XDG_DATA_HOME':'data',
                      'XDG_CACHE_HOME':'cache','XDG_RUNTIME_DIR':'runtime'}
SCOPE_COMPONENTS = {'work','bundle','display','network','profile','app','scope',*PROFILE_COMPONENTS.values()}
SCOPE_REASONS = {'identity-mismatch','env-mismatch','directory-missing','symlink',
                 'owner-mismatch','mode-mismatch','not-empty','io-failure'}

class Held(ValueError):
    pass

class ScopeHeld(Held):
    def __init__(self,component,reason):
        if component not in SCOPE_COMPONENTS or reason not in SCOPE_REASONS:
            raise ValueError('Invalid closed scope diagnostic')
        super().__init__('observed-gate-failed')
        self.component,self.reason=component,reason

def require_scope(ok,component,reason):
    if not ok:
        raise ScopeHeld(component,reason)

def require(ok):
    if not ok:
        raise Held('observed-gate-failed')

def unique_pairs(pairs):
    out={}
    for k,v in pairs:
        require(k not in out);out[k]=v
    return out

def bounded_json(path, limit):
    require(not path.is_symlink() and path.is_file() and 0 < path.stat().st_size <= limit)
    return json.loads(path.read_bytes(),object_pairs_hook=unique_pairs)

def pixel_summary(a, b):
    # Actual sampled X compositor RGB values, not a mock renderer. The unit
    # test supplies only synthetic samples to exercise rejection thresholds.
    require(len(a)==len(b)==64*36)
    return {'samples':len(a),
            'lit':sum(max(p)>8 for p in b),
            'varied':sum(p!=b[0] for p in b),
            'distinct':len(set(tuple(c//16 for c in p) for p in b)),
            'changed':sum(any(abs(x-y)>4 for x,y in zip(p,q)) for p,q in zip(a,b))}

def valid_pixels(p, moving):
    return (isinstance(p,dict) and set(p)=={'samples','lit','varied','distinct','changed'}
            and p['samples']==64*36 and all(type(v) is int and 0<=v<=64*36 for v in p.values())
            and p['lit']>20 and p['varied']>20 and p['distinct']>=8
            and (not moving or p['changed']>20))

def isolated_network(raw):
    return {line.split(':',1)[0].strip() for line in raw.splitlines() if ':' in line}=={'lo'}

def silent_monitor(raw):
    # Synthetic private null sink only: this is not physical playback and
    # cannot establish a simultaneous independent audio session.
    require(9600<=len(raw)<=768000 and len(raw)%2==0)
    peak=max(abs(i[0]) for i in struct.iter_unpack('<h',raw))
    require(peak<=8)
    return {'samples':len(raw)//2,'peak':peak}

def authorized_checkpoint(source, out):
    # Before scope diagnostics may write anything, independently require the
    # exact fresh hosted destination and the same strict first-attempt,
    # proof-only authorization. Unsafe/foreign destinations remain unwritten.
    temp=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    expected=temp/'guided-linux-ordinary-ui-checkpoint.json'
    require(sys.platform=='linux' and os.geteuid()!=0
            and re.fullmatch(r'[a-f0-9]{40}',source) is not None
            and out.resolve()==expected and not out.exists() and not out.is_symlink())
    require(all(os.environ.get(k)==v for k,v in {
        'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
        'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_RUN_ATTEMPT':'1',
        'OCF_DESKTOP_GUIDED_HOST_PROOF':'1','OCF_GUIDED_ORDINARY_UI_PROOF':'1',
        'REVIEWED_SOURCE':source}.items())
        and not os.environ.get('OCF_DESKTOP_GUIDED_PRODUCTION')
        and not os.environ.get('OCF_DESKTOP_GUIDED_HOST_PRODUCTION'))
    return expected

def profile_scope(work, environment, uid):
    # A canonical exact work directory is provided by scope. Check the
    # actual dirs with lstat, never repair permissions, follow links, adopt
    # an existing profile or guess which setting the privilege boundary used.
    profile=work/'profile'
    def owned_directory(path,component):
        try:
            info=path.lstat()
        except FileNotFoundError:
            raise ScopeHeld(component,'directory-missing') from None
        except OSError:
            raise ScopeHeld(component,'io-failure') from None
        require_scope(not stat.S_ISLNK(info.st_mode),component,'symlink')
        require_scope(stat.S_ISDIR(info.st_mode),component,'directory-missing')
        require_scope(info.st_uid==uid,component,'owner-mismatch')
        require_scope(stat.S_IMODE(info.st_mode)==0o700,component,'mode-mismatch')
    owned_directory(profile,'profile')
    for key,leaf in PROFILE_COMPONENTS.items():
        expected=profile/leaf
        owned_directory(expected,leaf)
        raw=environment.get(key)
        require_scope(isinstance(raw,str) and Path(raw)==expected,leaf,'env-mismatch')
        require_scope(expected.resolve(strict=True)==expected,leaf,'symlink')
        entries={p.name for p in expected.iterdir()}
        # A freshly started private dbus-run-session may create its own
        # XDG_RUNTIME_DIR/dbus-1/services scaffolding. Accept only the exact
        # observed empty, owner-only directory structure, never service
        # definitions, existing sockets, symlinks or arbitrary runtime state.
        if leaf=='runtime' and entries=={'dbus-1'}:
            dbus=expected/'dbus-1'
            owned_directory(dbus,leaf)
            require_scope({p.name for p in dbus.iterdir()}=={'services'},leaf,'not-empty')
            services=dbus/'services'
            owned_directory(services,leaf)
            require_scope(not any(services.iterdir()),leaf,'not-empty')
        else:
            require_scope(not entries,leaf,'not-empty')
    require_scope({p.name for p in profile.iterdir()}==set(PROFILE_COMPONENTS.values()),
                  'profile','not-empty')

def scope(work, bundle, source, out):
    temp=authorized_checkpoint(source,out).parent
    require_scope(not work.is_symlink() and work.resolve()==temp/'ocf-guided-ordinary-app'
                  and work.is_dir(),'work','identity-mismatch')
    work=work.resolve(strict=True)
    require_scope(bundle.resolve()==work/'source/build/linux/x64/release/bundle'
                  and not bundle.is_symlink(),'bundle','identity-mismatch')
    require_scope(re.fullmatch(r':[0-9]+(?:\.0)?',os.environ.get('DISPLAY','')) is not None
                  and os.environ.get('DBUS_SESSION_BUS_ADDRESS','').startswith('unix:'),
                  'display','identity-mismatch')
    require_scope(isolated_network(Path('/proc/net/dev').read_text()),
                  'network','identity-mismatch')
    profile_scope(work,os.environ,os.geteuid())
    app=bundle/'ocf_preview'
    require_scope(app.is_file() and not app.is_symlink() and os.access(app,os.X_OK)
                  and 0<app.stat().st_size<=128<<20,'app','identity-mismatch')
    require_scope(b'org.ocfproject.ocf/desktop-guided-native' in app.read_bytes(),
                  'app','identity-mismatch')
    return app

def saved_json(path):
    value=bounded_json(path,65536)
    require(isinstance(value,dict))
    return value,hashlib.sha256(path.read_bytes()).hexdigest()

def empty_receipt(source):
    return {'schema':1,'kind':KIND,'source':source,'phase':'scope','passed':False,
            'terminal':False,'error':None,'scopeComponent':None,'scopeReason':None,
            'lastControl':None,'controlDiagnostic':None,'homeEntries':[],'networkIsolated':False,'scenes':[],'layoutWitnesses':[],'boxBackWitnesses':[],'clockDiagnostic':None,'pendingVisualWitness':None,
            'appearanceSaved':False,'pathsOptionsSaved':False,
            'coldAppearanceSaved':False,'coldPathsOptionObserved':False,
            'privateSyntheticSinkReady':False,'silentVisualMonitor':None,
            'independentAudioPlaybackVerified':False,'packageBuilt':False,
            'productionAdmission':False,'distributionAuthorized':False}

def home_markers(scan):
    return (scan['appRoots']==1 and not scan['rootOverflow']
            and all(scan['screen'][name] for name in HOME_REQUIRED)
            and not any(scan['screen'][name] for name in PRACTICE_MARKERS))

def active_play_home(scan):
    return (home_markers(scan) and scan['playExact']==scan['playShown']==scan['playSelected']==1)

def selected_play_home(scan):
    return (scan['caption']=='Play' and active_play_home(scan)
            and scan['exact']==scan['shownExact']==scan['selectedExact']==1)

def semantic_target(scan):
    return (scan['appRoots']==1 and not scan['rootOverflow'] and scan['targetPidMatched']
            and scan['targetRole']!='unknown'
            and scan['exact']==scan['shownExact']==scan['sensitiveExact']==
                scan['enabledExact']==scan['actionableExact']==1)

def unique_action(scan,caption):
    return (scan['caption']==caption and scan['appRoots']==1 and not scan['rootOverflow']
            and scan['targetPidMatched']
            and scan['shownExact']==scan['sensitiveExact']==scan['enabledExact']==scan['actionableExact']==1
            and ((scan['stage']=='accessible-complete' and scan['actionOffer']=='available'
                  and (scan['uniqueBounds']==1 or semantic_target(scan)))
                 or (scan['stage']=='pointer-complete' and scan['actionOffer']=='unavailable'
                     and scan['uniqueBounds']==1)))

def validate_diagnostic(diagnostic,caption,control_names=CONTROL_NAMES,screen_markers=SCREEN_MARKERS):
    require(isinstance(diagnostic,dict)
            and set(diagnostic)=={'stage','caption','screen','rootOverflow','targetPidMatched','targetRole',
                              'roleProbe','preExtentRole','preExtentRoleProbe','semanticOnly','layoutWitness',
                              'actionOffer','actionMatches','actionName','actionRechecked',*SCAN_COUNTS}
            and diagnostic['stage'] in CONTROL_STAGES
            and diagnostic['caption']==caption
            and diagnostic['caption'] in control_names
            and diagnostic['caption'] not in ('pixel-sample','seek-slider')
            and diagnostic['caption'] is not None
            and type(diagnostic['rootOverflow']) is bool
            and type(diagnostic['targetPidMatched']) is bool
            and type(diagnostic['semanticOnly']) is bool
            and (diagnostic['layoutWitness'] is None or isinstance(diagnostic['layoutWitness'],dict))
            and diagnostic['targetRole'] in TARGET_ROLES
            and diagnostic['preExtentRole'] in TARGET_ROLES
            and diagnostic['roleProbe'] in ROLE_PROBES
            and diagnostic['preExtentRoleProbe'] in ROLE_PROBES
            and diagnostic['actionOffer'] in ACTION_STATES
            and type(diagnostic['actionRechecked']) is bool
            and type(diagnostic['actionMatches']) is int and 0<=diagnostic['actionMatches']<=64
            and (diagnostic['actionName'] is None or diagnostic['actionName'] in SUPPORTED_ACTIONS)
            and isinstance(diagnostic['screen'],dict)
            and set(diagnostic['screen'])==set(screen_markers)
            and all(type(x) is bool for x in diagnostic['screen'].values())
            and all(type(diagnostic[k]) is int and 0<=diagnostic[k]<=
                    (MAX_ATSPI_ROOTS if k in ROOT_COUNTS else MAX_ATSPI_NODES)
                    for k in SCAN_COUNTS)
            and diagnostic['appRoots']+diagnostic['pidErrors']+diagnostic['pidUnknown']<=diagnostic['desktopRoots']
            and diagnostic['showing']<=diagnostic['visited']
            and diagnostic['exact']+diagnostic['partial']<=diagnostic['visited']
            and diagnostic['shownExact']<=min(diagnostic['showing'],diagnostic['exact'])
            and diagnostic['visibleExact']<=diagnostic['shownExact']
            and diagnostic['sensitiveExact']<=diagnostic['shownExact']
            and diagnostic['enabledExact']<=diagnostic['shownExact']
            and diagnostic['actionableExact']<=min(diagnostic['sensitiveExact'],diagnostic['enabledExact'])
            and diagnostic['selectedExact']<=diagnostic['shownExact']
            and diagnostic['boundedExact']+diagnostic['extentErrors']+diagnostic['zeroExtent']<=diagnostic['shownExact']
            and diagnostic['preferredBounds']<=diagnostic['uniqueBounds']<=diagnostic['boundedExact']
            and diagnostic['playExact']<=diagnostic['visited']
            and diagnostic['playShown']<=min(diagnostic['playExact'],diagnostic['showing'])
            and diagnostic['playSelected']<=diagnostic['playShown'])
    if caption=='Play':
        require((diagnostic['playExact'],diagnostic['playShown'],diagnostic['playSelected'])==
                (diagnostic['exact'],diagnostic['shownExact'],diagnostic['selectedExact']))
    if diagnostic['rootOverflow']:
        require(diagnostic['desktopRoots']==MAX_ATSPI_ROOTS and diagnostic['appRoots']==0)
    if diagnostic['appRoots']!=1:
        require(not any(diagnostic[k] for k in SCAN_COUNTS[len(ROOT_COUNTS):])
                and not any(diagnostic['screen'].values()) and not diagnostic['targetPidMatched']
                and diagnostic['targetRole']=='unknown')
    if diagnostic['semanticOnly']:
        require(not any(diagnostic[k] for k in ('boundedExact','extentErrors','zeroExtent','uniqueBounds','preferredBounds'))
                and diagnostic['stage'] in ('locate','action-lookup','accessible-action','accessible-complete','box-pointer-action','box-pointer-complete','await-visible','visible','viewport-geometry','viewport-crop-check','viewport-sampled'))
    for role_key,probe_key in (('targetRole','roleProbe'),('preExtentRole','preExtentRoleProbe')):
        require((diagnostic[role_key]!='unknown')==(diagnostic[probe_key]=='returned'))
    offer=diagnostic['actionOffer']
    if offer=='available':
        require(diagnostic['actionRechecked'] and diagnostic['actionMatches']==1
                and diagnostic['actionName'] in SUPPORTED_ACTIONS)
    elif offer=='ambiguous':
        require(diagnostic['actionMatches']>=2 and diagnostic['actionName'] is None)
    else:
        require(diagnostic['actionMatches']==0 and diagnostic['actionName'] is None)
    if diagnostic['stage'] in ('action-lookup','accessible-action','accessible-complete'):
        require(diagnostic['targetPidMatched']
                and diagnostic['shownExact']==diagnostic['sensitiveExact']==
                    diagnostic['enabledExact']==diagnostic['actionableExact']==1
                and (diagnostic['uniqueBounds']>0 or semantic_target(diagnostic)))
    if diagnostic['stage'] in ('accessible-action','accessible-complete'):
        require(offer=='available')
    if diagnostic['stage'] in ('pointer-action','pointer-complete'):
        require(diagnostic['targetPidMatched'] and diagnostic['uniqueBounds']>0 and offer=='unavailable'
                and diagnostic['shownExact']==diagnostic['sensitiveExact']==
                    diagnostic['enabledExact']==diagnostic['actionableExact']==1)
    if diagnostic['stage'] in ('box-pointer-action','box-pointer-complete'):
        require(caption=='Back' and diagnostic['semanticOnly'] and semantic_target(diagnostic)
                and diagnostic['targetRole']=='push-button' and diagnostic['visibleExact']==1 and offer=='unavailable')
    if diagnostic['stage']=='visible':
        # This is a presence-only observation, not an invocation or pointer.
        require(diagnostic['appRoots']==1 and not diagnostic['rootOverflow']
                and diagnostic['targetPidMatched'] and diagnostic['exact']==diagnostic['shownExact']==1
                and offer=='not-queried' and not diagnostic['actionRechecked'])
    if diagnostic['stage']=='selected-home':
        require(selected_play_home(diagnostic))
    if diagnostic['caption']==DETAIL and diagnostic['stage']=='visible':
        require(not any(diagnostic['screen'][k] for k in NATIVE_FALLBACK_MARKERS))
    if diagnostic['stage'] in ('viewport-geometry','viewport-crop-check','viewport-sampled'):
        require(diagnostic['caption']==DETAIL and offer=='not-queried' and not diagnostic['actionRechecked'])
    layout=diagnostic['layoutWitness']
    if layout is not None:
        layout_bounds(layout)
        require(diagnostic['semanticOnly'] and diagnostic['stage'] in ('viewport-geometry','viewport-crop-check','viewport-sampled'))
    if diagnostic['stage'] in ('viewport-crop-check','viewport-sampled'):
        require(diagnostic['appRoots']==1 and not diagnostic['rootOverflow']
                and diagnostic['targetPidMatched'] and diagnostic['exact']==diagnostic['shownExact']==diagnostic['visibleExact']==1
                and ((layout is None and diagnostic['boundedExact']==diagnostic['uniqueBounds']==1)
                     or (layout is not None and diagnostic['semanticOnly'] and diagnostic['boundedExact']==diagnostic['uniqueBounds']==0))
                and not any(diagnostic['screen'][k] for k in NATIVE_FALLBACK_MARKERS))

def validate(raw, source, code):
    require(len(raw)<=MAX_RECEIPT)
    v=json.loads(raw,object_pairs_hook=unique_pairs)
    template=empty_receipt(source)
    require(isinstance(v,dict) and set(v)==set(template)
            and type(v['schema']) is int and v['schema']==1 and v['source']==source and v['kind']==KIND
            and v['phase'] in PHASES and v['error'] in (None,'observed-gate-failed','timeout-or-ui-error')
            and (v['lastControl'] is None or v['lastControl'] in CONTROL_NAMES)
            and isinstance(v['scenes'],list) and len(v['scenes'])<=5)
    diagnostic=v['controlDiagnostic']
    if diagnostic is not None:
        validate_diagnostic(diagnostic,v['lastControl'])
    clock=v['clockDiagnostic']
    if clock is not None:
        require(isinstance(clock,dict) and set(clock)=={'ownedExact','distinct','partial','pidErrors'}
                and all(type(x) is int and 0<=x<=MAX_ATSPI_NODES for x in clock.values())
                and clock['distinct']<=clock['ownedExact'])
    entries=v['homeEntries']
    require(isinstance(entries,list) and len(entries)<=2)
    for i,entry in enumerate(entries):
        require(isinstance(entry,dict) and set(entry)=={'route','mode','playAction','selectedPlay','practiceAction'}
                and entry['route']==('initial','cold')[i]
                and entry['mode'] in ('already-selected','clicked'))
        selected=entry['selectedPlay']
        validate_diagnostic(selected,'Play')
        require(selected['stage']=='selected-home' and selected_play_home(selected))
        action=entry['playAction']
        if entry['mode']=='already-selected':
            require(action is None)
        else:
            validate_diagnostic(action,'Play')
            require(unique_action(action,'Play') and action['selectedExact']==0
                    and action['exact']==action['shownExact']==1)
        practice=entry['practiceAction']
        if practice is None:
            require(i==len(entries)-1 and not v['passed'])
        else:
            validate_diagnostic(practice,'Visual practice')
            require(unique_action(practice,'Visual practice') and active_play_home(practice))
    if v['scenes']:
        require(entries and entries[0]['practiceAction'] is not None)
    if len(entries)==2:
        require(len(v['scenes'])==5)
    flags=[k for k,x in template.items() if type(x) is bool]
    require(all(type(v[k]) is bool for k in flags))
    require(all(v[x] is False for x in ('independentAudioPlaybackVerified','packageBuilt','productionAdmission','distributionAuthorized')))
    for i,row in enumerate(v['scenes']):
        scene=SCENES[i]
        require(isinstance(row,dict) and set(row)=={'scene','pixels','actions'}
                and row['scene']==scene and row['actions']==list(ACTIONS[scene])
                and valid_pixels(row['pixels'],scene!='stillwater'))
    witnesses=v['layoutWitnesses']
    require(isinstance(witnesses,list) and len(witnesses)<=len(v['scenes']))
    modes=[]
    for witness in witnesses:
        layout_bounds(witness)
        modes.append(witness['mode'])
    require(len(modes)==len(set(modes)) and all(mode in [row['scene'] for row in v['scenes']] for mode in modes))
    back=v['boxBackWitnesses'];require(isinstance(back,list) and len(back)<=2)
    for item in back:box_back_bounds(item)
    require(len({item['route'] for item in back})==len(back))
    if back:require(len(v['scenes'])>=4)
    pending=v['pendingVisualWitness']
    if pending is not None:
        require(isinstance(pending,dict) and set(pending)=={'scene','pixels','layout'}
                and pending['scene'] in SCENES and pending['scene']==v['phase']
                and pending['scene'] not in [row['scene'] for row in v['scenes']]
                and valid_pixels(pending['pixels'],pending['scene']!='stillwater'))
        if pending['layout'] is not None:
            layout_bounds(pending['layout']);require(pending['layout']['mode']==pending['scene'])
        require(not v['passed'])
    monitor=v['silentVisualMonitor']
    if monitor is not None:
        require(isinstance(monitor,dict) and set(monitor)=={'samples','peak'}
                and type(monitor['samples']) is int and 4800<=monitor['samples']<=384000
                and type(monitor['peak']) is int and 0<=monitor['peak']<=8)
    if v['scopeComponent'] is not None or v['scopeReason'] is not None:
        require(v['scopeComponent'] in SCOPE_COMPONENTS and v['scopeReason'] in SCOPE_REASONS
                and v['phase']=='scope' and v['terminal'] and not v['passed']
                and v['error']=='observed-gate-failed' and v['lastControl'] is None
                and diagnostic is None and not entries
                and not v['scenes'] and monitor is None
                and all(not v[k] for k in flags if k not in ('terminal',)))
    if v['passed']:
        require(monitor is not None and v['terminal'] and v['error'] is None and v['phase']=='complete'
                and len(v['scenes'])==5 and len(entries)==2
                and all(entry['practiceAction'] is not None for entry in entries) and all(v[k] for k in ('networkIsolated',
                  'appearanceSaved','pathsOptionsSaved','coldAppearanceSaved','coldPathsOptionObserved','privateSyntheticSinkReady')))
    elif v['terminal']:
        require(v['error'] is not None)
    else:
        require(v['error'] is None)
    return {'schema':1,'kind':KIND,'source':source,'processExitCode':code,
            'passed':code==0 and v['terminal'] and v['passed'],'observation':v}

def checked_result(checkpoint, source, raw_code):
    code=int(raw_code) if re.fullmatch(r'[0-9]{1,3}',raw_code) and int(raw_code)<=255 else None
    require(re.fullmatch(r'[a-f0-9]{40}',source) is not None)
    default={'schema':1,'kind':KIND,'source':source,'processExitCode':code,
             'passed':False,'observation':None}
    try:
        require(stat.S_ISREG(checkpoint.lstat().st_mode) and 0<checkpoint.stat().st_size<=MAX_RECEIPT)
        # Strict closed schema protects the artifact even on native error.
        return validate(checkpoint.read_bytes(),source,code)
    except (OSError,ValueError,TypeError,KeyError,RecursionError,OverflowError):
        return default

class Driver:
    # The original receipt schema is frozen; successors may add separate closed
    # marker/control sets without invalidating immutable historical proof bytes.
    control_names=CONTROL_NAMES
    screen_markers=SCREEN_MARKERS
    def __init__(self, work, app, out, report):
        import pyatspi
        from gi.repository import GLib
        from PIL import ImageGrab,features
        require(features.check_feature('xcb'))
        self.a,self.g,self.grab=pyatspi,GLib,ImageGrab
        self.work,self.app,self.out,self.r=work,app,out,report
        self.proc=None;self.window=None;self.pulse=None;self.app_log=None
        self.scene_log_floor=0;self.last_layout=None
        self.library=work/'profile/data/ocf-preview'
    def checkpoint(self,phase=None):
        if phase is not None:
            if phase in (*SCENES,*COLD_SCENES) and phase!=self.r['phase']:
                self.scene_log_floor=os.fstat(self.app_log.fileno()).st_size if self.app_log else 0
                self.last_layout=None
            self.r['phase']=phase
        pending=self.out.with_suffix('.pending')
        pending.write_text(json.dumps(self.r,sort_keys=True)+'\n')
        pending.replace(self.out)
    def until(self,f,seconds=25):
        end=time.monotonic()+seconds
        while time.monotonic()<end:
            if self.proc is not None:require(self.proc.poll() is None)
            if value:=f():return value
            time.sleep(.2)
        raise Held('observed-gate-failed')
    def app_roots(self):
        # The private session can also start portal GTK processes. Never
        # search, click or screenshot their accessible controls; match the
        # PID of the actual launched runner (also checked by xdotool).
        desktop=self.a.Registry.getDesktop(0)
        count=desktop.childCount
        if not 0<=count<=MAX_ATSPI_ROOTS or self.proc is None:
            return min(MAX_ATSPI_ROOTS,max(0,count)),[],0,0,count>MAX_ATSPI_ROOTS
        roots=[];errors=unknown=0
        for i in range(count):
            try:
                node=desktop.getChildAtIndex(i)
                pid=node.get_process_id()
                if pid==self.proc.pid:roots.append(node)
                elif not isinstance(pid,int) or pid<=0:unknown+=1
            except (LookupError,AttributeError,RuntimeError,self.g.Error):errors+=1
        return count,roots,errors,unknown,False
    def app_walk(self,roots):
        if len(roots)!=1:return
        queue=[roots[0]]
        for _ in range(MAX_ATSPI_NODES):
            if not queue:break
            node=queue.pop()
            try:
                state=node.getState()
                yield node,(node.name or '').splitlines(),state
                queue.extend(reversed([node.getChildAtIndex(i) for i in range(min(MAX_ATSPI_NODES,node.childCount))]))
            except (LookupError,AttributeError,RuntimeError,self.g.Error):continue
    def elements(self):
        _,roots,_,_,_=self.app_roots()
        for node,names,state in self.app_walk(roots):
            if state.contains(self.a.STATE_SHOWING):yield node,names
    def extent(self,node):
        e=node.queryComponent().getExtents(self.a.DESKTOP_COORDS)
        if e.width>0 and e.height>0:return (int(e.x),int(e.y),int(e.width),int(e.height))
        return None
    def match(self,predicate,sensitive=False,role=None):
        found={}
        for node,names in self.elements():
            try:
                if not predicate(names) or (role is not None and node.getRole()!=role):continue
                if sensitive and not node.getState().contains(self.a.STATE_SENSITIVE):continue
                if box:=self.extent(node):found.setdefault(box,node)
            except (LookupError,AttributeError,RuntimeError,self.g.Error):continue
        if len(found)==1:
            box,node=next(iter(found.items()));return node,box
        return None
    def discover_visible(self,caption):
        # Presence is a route/readback observation only, not a pointer or
        # pixel witness. A genuine detailed label can exist before its
        # native texture is ready; actual scene controls and crop still gate.
        self.mark_control(caption)
        def observed():
            target=self.control_target(caption,False,False,'await-visible',presence=True,semantic_only=True)
            scan=self.r['controlDiagnostic']
            if caption==DETAIL and any(scan['screen'][k] for k in NATIVE_FALLBACK_MARKERS):return None
            return target
        target=self.until(observed)
        self.control_stage('visible')
        return target
    def viewport_geometry(self):
        # A positive exact actual same-PID native viewport rectangle is
        # mandatory for any pixels. Never derive it from a generic window
        # or layout guess, even when the semantic presence gate passed.
        self.mark_control(DETAIL)
        def observed():
            target=self.control_target(DETAIL,False,False,'viewport-geometry',unique=True)
            scan=self.r['controlDiagnostic']
            if (scan['exact']!=1 or scan['shownExact']!=1 or scan['visibleExact']!=1 or
                    any(scan['screen'][k] for k in NATIVE_FALLBACK_MARKERS)):return None
            return target
        return self.until(observed)
    def x(self,*args):
        return subprocess.run(['xdotool',*map(str,args)],check=True,capture_output=True,text=True,timeout=5).stdout.strip()
    def mark_control(self,caption):
        require(caption in self.control_names)
        self.r.update(lastControl=caption,controlDiagnostic=None);self.checkpoint()
    def probe_role(self,node):
        # The pinned Flutter engine returns a concrete ATK role for every
        # live Flutter node. Distinguish a failed proxy call from an actual
        # unknown role without recording exception text or changing admission.
        try:
            role=node.getRole()
        except (LookupError,AttributeError,RuntimeError,self.g.Error):
            return 'unknown','lookup-error'
        if role is None:return 'unknown','none'
        if role==getattr(self.a,'ROLE_UNKNOWN',object()):return 'unknown','unknown'
        return next((label for attr,label in (
            ('ROLE_PUSH_BUTTON','push-button'),('ROLE_PAGE_TAB','page-tab'),
            ('ROLE_RADIO_BUTTON','radio-button'),('ROLE_CHECK_BOX','check-box'))
            if role==getattr(self.a,attr,object())), 'other'),'returned'
    def control_target(self,caption,button,sensitive,stage,unique=False,home=False,unselected=False,
                       allow_semantic=False,action_offer='not-queried',presence=False,semantic_only=False):
        # Actual current AT-SPI observation. Counters and exact allowlisted
        # screen-marker booleans only: no accessible strings or geometry are
        # persisted. Partial text matches are diagnostic, NEVER a target.
        require(not semantic_only or (allow_semantic and sensitive and not presence and stage=='locate')
                or (presence and not sensitive and not allow_semantic and stage=='await-visible'))
        count,roots,errors,unknown,overflow=self.app_roots()
        scan={k:0 for k in SCAN_COUNTS}
        scan.update(stage=stage,caption=caption,desktopRoots=count,appRoots=len(roots),
                    pidErrors=errors,pidUnknown=unknown,rootOverflow=overflow,
                    targetRole='unknown',roleProbe='not-queried',preExtentRole='unknown',semanticOnly=semantic_only,
                    preExtentRoleProbe='not-queried',targetPidMatched=False,layoutWitness=None,actionOffer=action_offer,
                    actionMatches=0,actionName=None,actionRechecked=False,
                    screen={k:False for k in self.screen_markers})
        found,preferred={},{};semantic=[];shown=[];pre_roles={}
        for node,names,state in self.app_walk(roots):
            scan['visited']+=1
            showing=state.contains(self.a.STATE_SHOWING)
            if showing:
                scan['showing']+=1
                for marker in self.screen_markers:
                    if marker in names:scan['screen'][marker]=True
            if 'Play' in names:
                scan['playExact']+=1
                if showing:
                    scan['playShown']+=1
                    if state.contains(self.a.STATE_SELECTED):scan['playSelected']+=1
            if caption not in names:
                if any(caption in name for name in names):scan['partial']+=1
                continue
            scan['exact']+=1
            if not showing:continue
            scan['shownExact']+=1
            if state.contains(self.a.STATE_VISIBLE):scan['visibleExact']+=1
            is_sensitive=state.contains(self.a.STATE_SENSITIVE)
            enabled=state.contains(self.a.STATE_ENABLED)
            if is_sensitive:scan['sensitiveExact']+=1
            if enabled:scan['enabledExact']+=1
            actionable=is_sensitive and enabled
            if actionable:scan['actionableExact']+=1
            if state.contains(self.a.STATE_SELECTED):scan['selectedExact']+=1
            # Only the exact known target is probed, before querying its
            # optional geometry. Retain the independent post-selection check.
            pre_roles[id(node)]=self.probe_role(node)
            box=None
            if not semantic_only:
                try:
                    box=self.extent(node)
                    if box:scan['boundedExact']+=1
                    else:scan['zeroExtent']+=1
                except (LookupError,AttributeError,RuntimeError,self.g.Error,NotImplementedError):
                    box=None;scan['extentErrors']+=1
            shown.append((node,box))
            if actionable:semantic.append((node,box))
            if not box or (sensitive and not actionable):continue
            found.setdefault(box,node)
            try:
                if button and node.getRole()==self.a.ROLE_PUSH_BUTTON:preferred.setdefault(box,node)
            except (LookupError,AttributeError,RuntimeError,self.g.Error):continue
        scan['uniqueBounds']=len(found);scan['preferredBounds']=len(preferred)
        # Exact node identity, not a rectangle, is enough for a supported
        # semantic action. No partially matching name, disabled node or
        # duplicate exact node can use this geometry-independent path.
        target=None
        valid_home=(not home or (active_play_home(scan) and
                    scan['shownExact']==scan['sensitiveExact']==scan['enabledExact']==scan['actionableExact']==1))
        valid_unselected=(not unselected or (scan['selectedExact']==0 and
                    scan['exact']==scan['shownExact']==scan['sensitiveExact']==scan['enabledExact']==scan['actionableExact']==1
                    and scan['screen']['OCF Preview'] and scan['screen']['Play']))
        valid_action=(not sensitive or scan['shownExact']==scan['sensitiveExact']==
                      scan['enabledExact']==scan['actionableExact']==1)
        if valid_home and valid_unselected and valid_action:
            if presence:
                require(stage=='await-visible' and not sensitive and not button and not allow_semantic)
                if scan['exact']==scan['shownExact']==1 and len(shown)==1:target=shown[0]
            elif (allow_semantic and scan['exact']==scan['shownExact']==scan['actionableExact']==1
                    and len(semantic)==1):
                target=semantic[0]
            elif not unique or len(found)==1:
                # Original real observed rectangle preference remains for
                # geometry: a unique preferred push button or unique box.
                for pool in (preferred,found):
                    if len(pool)==1:
                        box,node=next(iter(pool.items()));target=node,box;break
        if target is not None:
            node,box=target
            try:
                scan['targetPidMatched']=node.get_process_id()==self.proc.pid
                scan['preExtentRole'],scan['preExtentRoleProbe']=pre_roles[id(node)]
                scan['targetRole'],scan['roleProbe']=self.probe_role(node)
            except (LookupError,AttributeError,RuntimeError,self.g.Error):
                scan['targetRole']='unknown';scan['roleProbe']='lookup-error'
            if not scan['targetPidMatched'] or (box is None and not presence and not semantic_target(scan)):
                target=None
        if self.r['controlDiagnostic']!=scan:
            self.r['controlDiagnostic']=scan;self.checkpoint()
        return target
    def control_stage(self,stage):
        diagnostic=self.r['controlDiagnostic']
        require(diagnostic is not None and stage in CONTROL_STAGES)
        self.r['controlDiagnostic']={**diagnostic,'stage':stage};self.checkpoint()
    def click(self,caption,button=True,unique=False,home=False):
        self.mark_control(caption)
        def observed():
            # The actual Stillwater header and Energy Bar Play exposed the
            # same broken optional geometry proxy. Use the established real
            # semantic action path for all ordinary scene buttons; never
            # query a rectangle merely to invoke an observed accessible
            # button. Exact fresh PID, role, state and unique supported action
            # remain mandatory. No absent/failed action becomes a pointer tap.
            scene_controls=('Play','Pause','Next','Restart','Next step','Reset','Back',
                            'Settings','5 Minutes','Done','Play visuals','Pause visuals',
                            'Restart visuals','Reset camera','Fullscreen / controls','Full screen','Exit full screen','Detailed 3D style',
                            'Detailed 3D','Learn Energy Bar Tool · Focus 10',
                            'Focus 15 → 21','Energy Conversion Box','Paths · Guided backgrounds')
            if (caption in ('Save appearance','Hide imagery','Show imagery') or
                    (self.r['phase'] in (*SCENES,'cold-appearance','cold-paths') and caption in scene_controls)):
                return self.control_target(caption,button,True,'locate',unique,home,
                                           allow_semantic=True,semantic_only=True)
            target=self.control_target(caption,button,True,'locate',unique,home,allow_semantic=True)
            scan=self.r['controlDiagnostic']
            # Actual hosted proof: the real named button returned a concrete
            # role before its unsupported component query; afterwards the
            # role proxy raised. Never trust that stale role. Perform a fresh
            # complete exact-PID/tree/role observation without optional
            # geometry; the real action and its observed result still gate.
            if (target is None and scan['targetPidMatched'] and scan['preExtentRoleProbe']=='returned'
                    and scan['roleProbe']=='lookup-error' and scan['extentErrors']==1
                    and scan['exact']==scan['shownExact']==scan['actionableExact']==1):
                return self.control_target(caption,button,True,'locate',unique,home,
                                           allow_semantic=True,semantic_only=True)
            return target
        target=self.until(observed,45) if caption=='Save appearance' else self.until(observed)
        self.activate_control(caption,button,target,unique,home)
    def action_offer(self,offer,matches=0,name=None):
        require(offer in ACTION_STATES)
        self.r['controlDiagnostic']={**self.r['controlDiagnostic'],'actionOffer':offer,
                                     'actionMatches':matches,'actionName':name}
        self.checkpoint()
    def activate_control(self,caption,button,target,unique=False,home=False,unselected=False):
        node,box=target
        # Actual AT-SPI action is independent of component geometry. Recheck
        # the node's own PID, exact caption, showing, enabled and sensitive
        # state immediately before inspecting the closed actual action list.
        self.control_stage('action-lookup')
        try:
            state=node.getState()
            require(node.get_process_id()==self.proc.pid and caption in (node.name or '').splitlines()
                    and all(state.contains(x) for x in (self.a.STATE_SHOWING,self.a.STATE_ENABLED,self.a.STATE_SENSITIVE)))
            if box is None:
                role,probe=self.probe_role(node)
                require(probe=='returned' and role==self.r['controlDiagnostic']['targetRole'])
        except (Held,LookupError,AttributeError,RuntimeError,self.g.Error):
            self.action_offer('lookup-error');raise Held('observed-gate-failed') from None
        self.r['controlDiagnostic']={**self.r['controlDiagnostic'],'actionRechecked':True}
        self.checkpoint()
        try:
            actions=node.queryAction()
            count=actions.nActions
            if type(count) is not int or not 0<=count<=64:
                self.action_offer('lookup-error');raise Held('observed-gate-failed')
            supported=[]
            for i in range(count):
                raw=actions.getName(i)
                name=raw.lower() if isinstance(raw,str) else None
                if name in SUPPORTED_ACTIONS:supported.append((i,name))
        except NotImplementedError:
            supported=[]
        except (LookupError,AttributeError,RuntimeError,self.g.Error):
            self.action_offer('lookup-error');raise Held('observed-gate-failed') from None
        if len(supported)>1:
            self.action_offer('ambiguous',len(supported));raise Held('observed-gate-failed')
        if supported:
            idx,name=supported[0]
            self.action_offer('available',1,name)
            self.control_stage('accessible-action')
            require(actions.doAction(idx))
            self.control_stage('accessible-complete');return
        self.action_offer('unavailable')
        # The actual Box Back has no native semantic action or component
        # rectangle. For this exact route only, observe the real Flutter
        # RenderBox and confirm a fresh unique owned semantic button; invoke
        # a real pointer, never a guessed coordinate or failed-action replay.
        if box is None:
            require(caption=='Back' and self.r['phase']=='box' and getattr(self,'box_back_route',None) in ('box-3d','box'))
            self.box_back_pointer();return
        _,(x,y,w,h)=self.until(lambda:self.control_target(caption,button,True,'geometry-locate',
                    unique,home,unselected,action_offer='unavailable'))
        self.control_stage('pointer-action')
        require(self.x('getwindowfocus')==self.window)
        self.x('mousemove',x+w//2,y+h//2,'click','1')
        self.control_stage('pointer-complete')
    def box_back_pointer(self):
        route=self.box_back_route
        def observed():
            size=os.fstat(self.app_log.fileno()).st_size-self.box_back_log_floor
            require(0<=size<=1048576)
            marker=box_back_layout(os.pread(self.app_log.fileno(),size,self.box_back_log_floor),route)
            if marker is None:return None
            target=self.control_target('Back',True,True,'locate',unique=True,allow_semantic=True,semantic_only=True,
                                       action_offer='unavailable')
            scan=self.r['controlDiagnostic']
            if target is None or not semantic_target(scan) or scan['targetRole']!='push-button' or scan['visibleExact']!=1:return None
            require(self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
            rect,view=marker
            client=owned_client(subprocess.run(['xwininfo','-id',self.window],check=True,capture_output=True,text=True,timeout=5).stdout)
            require(client[2:]==view and self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
            witness={'route':route,'rect':list(rect),'client':list(client),'ownerVerified':True}
            return witness,box_back_bounds(witness)
        witness,(x,y,w,h)=self.until(observed)
        self.control_stage('box-pointer-action')
        require(self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
        self.x('mousemove',x+w//2,y+h//2,'click','1')
        self.control_stage('box-pointer-complete')
        self.r['boxBackWitnesses'].append(witness);self.checkpoint()
    def seek_slider(self):
        # Flutter's native ATK slider exposes its actual Increase action.
        # The app's onChanged callback seeks the actual scene clock. Read a
        # unique owned slider, recheck its live role/state, and invoke exactly
        # one real action; the caller still requires changed clock readback.
        # Never retry a failed action or use guessed pointer geometry.
        self.mark_control('seek-slider')
        def observed():
            found=[]
            for node,names in self.elements():
                try:
                    state=node.getState()
                    if (node.get_process_id()==self.proc.pid and node.getRole()==self.a.ROLE_SLIDER
                            and all(state.contains(x) for x in (self.a.STATE_SHOWING,self.a.STATE_VISIBLE,self.a.STATE_ENABLED,self.a.STATE_SENSITIVE))):
                        found.append(node)
                except (LookupError,AttributeError,RuntimeError,self.g.Error):continue
            return found[0] if len(found)==1 else None
        node=self.until(observed)
        require(self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
        state=node.getState()
        require(node.get_process_id()==self.proc.pid and node.getRole()==self.a.ROLE_SLIDER
                and all(state.contains(x) for x in (self.a.STATE_SHOWING,self.a.STATE_VISIBLE,self.a.STATE_ENABLED,self.a.STATE_SENSITIVE)))
        actions=node.queryAction();count=actions.nActions
        require(type(count) is int and 0<=count<=64)
        choices=[i for i in range(count) if isinstance(actions.getName(i),str) and actions.getName(i).lower()=='increase']
        require(len(choices)==1 and actions.doAction(choices[0]))
        require(self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))

    def clock(self):
        def get():
            # Preserve only closed counters for this real read. No transcript,
            # cue caption or guessed clock value leaves the isolated profile.
            values=set();exact=partial=errors=0
            for node,names in self.elements():
                try:
                    if node.get_process_id()!=self.proc.pid:continue
                except (LookupError,AttributeError,RuntimeError,self.g.Error):errors+=1;continue
                for name in names:
                    if CLOCK.fullmatch(name):values.add(name);exact+=1
                    elif re.search(r'[0-9]{1,2}:[0-9]{2}\s*/\s*[0-9]{1,2}:[0-9]{2}',name):partial+=1
            diagnostic={'ownedExact':exact,'distinct':len(values),'partial':partial,'pidErrors':errors}
            if self.r['clockDiagnostic']!=diagnostic:self.r['clockDiagnostic']=diagnostic;self.checkpoint()
            return next(iter(values)) if len(values)==1 else None
        return self.until(get)
    def start_sink(self):
        # Preexisting product playback engine gets only a disposable synthetic
        # Unix Pulse endpoint. Never talk to a real user or host audio server.
        socket=self.work/'profile/runtime/pulse.sock'
        require(not socket.exists() and not socket.is_symlink())
        os.environ.update(PULSE_SERVER='unix:'+str(socket),PULSE_SINK='ocf_guided_fixture')
        self.pulse=subprocess.Popen(['pulseaudio','--daemonize=no','--exit-idle-time=-1',
            '--use-pid-file=no','--log-target=stderr','-n','-L',
            'module-native-protocol-unix socket='+str(socket),'-L',
            'module-null-sink sink_name=ocf_guided_fixture rate=48000 format=s16le'],
            stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        def ready():
            require(self.pulse.poll() is None)
            result=subprocess.run(['pactl','list','short','sinks'],capture_output=True,text=True,timeout=3)
            return socket.exists() and result.returncode==0 and any(
                'ocf_guided_fixture' in line and '48000Hz' in line for line in result.stdout.splitlines())
        self.until(ready,20);self.r['privateSyntheticSinkReady']=True;self.checkpoint()
    def observe_silent_visuals(self):
        result=subprocess.run(['timeout','2','parec','--raw','--rate=48000','--channels=2',
            '--format=s16le','--device=ocf_guided_fixture.monitor'],capture_output=True,timeout=4)
        require(result.returncode==124)
        self.r['silentVisualMonitor']=silent_monitor(result.stdout);self.checkpoint()
    def stop_sink(self):
        if self.pulse is None:return
        self.pulse.terminate()
        try:self.pulse.wait(timeout=5)
        except subprocess.TimeoutExpired:self.pulse.kill();self.pulse.wait(timeout=5)
        self.pulse=None
    def app_start(self):
        env=dict(os.environ)
        self.app_log=tempfile.TemporaryFile(mode='w+b',dir=self.work/'profile')
        self.proc=subprocess.Popen([str(self.app)],env=env,stdout=self.app_log,stderr=self.app_log)
        def mapped():
            r=subprocess.run(['xdotool','search','--onlyvisible','--all','--pid',str(self.proc.pid),
                              '--name','^OCF Preview$'],capture_output=True,text=True,timeout=3)
            rows=r.stdout.splitlines() if r.returncode==0 else []
            if len(rows)==1 and self.x('getwindowpid',rows[0])==str(self.proc.pid):return rows[0]
        self.window=self.until(mapped,45)
        self.x('windowraise',self.window);self.x('windowmove',self.window,0,0)
        self.x('windowsize',self.window,1280,1500);self.x('windowfocus','--sync',self.window)
        self.until(lambda:self.x('getwindowfocus')==self.window)
    def stop(self):
        if self.proc is None:return
        self.proc.terminate()
        try:self.proc.wait(timeout=5)
        except subprocess.TimeoutExpired:self.proc.kill();self.proc.wait(timeout=5)
        self.proc=None;self.window=None
        if self.app_log is not None:
            try:
                for marker in ready_diagnostics(self.app_log):print(marker,flush=True)
            finally:
                self.app_log.close();self.app_log=None
    def home(self):
        # A selected navigation destination is legitimately non-actionable
        # (the actual hosted Play tab had no sensitive state or extent).
        # Accept it only with an exact showing selected Play in the real
        # PID-owned root AND the distinct ordinary Play home screen markers.
        self.mark_control('Play')
        def decision():
            target=self.control_target('Play',True,True,'locate',unique=True,allow_semantic=True)
            scan=self.r['controlDiagnostic']
            if selected_play_home(scan):return 'already-selected',None
            if (target is not None and scan['exact']==scan['shownExact']==1
                    and scan['selectedExact']==0 and scan['screen']['OCF Preview']
                    and scan['screen']['Play']):
                return 'clicked',target
            return None
        mode,target=self.until(decision)
        play_action=None
        if mode=='clicked':
            self.activate_control('Play',True,target,unique=True,unselected=True)
            play_action=self.r['controlDiagnostic']
            require(unique_action(play_action,'Play') and play_action['selectedExact']==0)
            self.mark_control('Play')
            def selected():
                self.control_target('Play',True,True,'locate',unique=True)
                return selected_play_home(self.r['controlDiagnostic'])
            self.until(selected)
        self.control_stage('selected-home')
        entry={'route':'initial' if not self.r['homeEntries'] else 'cold',
               'mode':mode,'playAction':play_action,'selectedPlay':self.r['controlDiagnostic'],
               'practiceAction':None}
        self.r['homeEntries'].append(entry);self.checkpoint()
        # Still require the actual distinct visible/sensitive uniquely
        # bounded Visual practice target and invoke it on the observed home
        # screen. No pretend Play click or blind bypass of the route.
        self.click('Visual practice',unique=True,home=True)
        practice=self.r['controlDiagnostic']
        require(unique_action(practice,'Visual practice') and active_play_home(practice))
        entry['practiceAction']=practice;self.checkpoint()
        for title in ('Detailed 3D','Learn Energy Bar Tool · Focus 10','Focus 15 → 21','Paths · Guided backgrounds','Energy Conversion Box'):
            self.discover_visible(title)
    def back(self):
        self.click('Back')
    def texture_geometry(self):
        # Independent actual composed viewport rectangle from the live
        # renderer, matched to the owned X client. This is not a guessed
        # crop or a replacement for real pixels or semantic presence.
        phase=self.r['phase']
        mode=COLD_SCENES.get(phase,phase)
        if self.app_log is None or mode not in SCENES:return None
        self.mark_control(DETAIL)
        def observed():
            size=os.fstat(self.app_log.fileno()).st_size-self.scene_log_floor
            require(0<=size<=1048576)
            data=os.pread(self.app_log.fileno(),size,self.scene_log_floor)
            marker=texture_layout(data,mode)
            if marker is None:return None
            ident,rect,view,frames,presented=marker
            target=self.control_target(DETAIL,False,False,'await-visible',presence=True,semantic_only=True)
            scan=self.r['controlDiagnostic']
            if (target is None or scan['visibleExact']!=1 or
                    any(scan['screen'][k] for k in NATIVE_FALLBACK_MARKERS)):return None
            require(self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
            proc=subprocess.run(['xwininfo','-id',self.window],check=True,capture_output=True,text=True,timeout=5)
            client=owned_client(proc.stdout)
            require(client[2:]==view and self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
            witness={'mode':mode,'nativeId':ident,'rect':list(rect),'client':list(client),'ownerVerified':True,'frames':frames,'presented':presented}
            bounds=layout_bounds(witness)
            self.r['controlDiagnostic']={**scan,'layoutWitness':witness,'stage':'viewport-geometry'};self.checkpoint()
            self.last_layout=witness
            return bounds
        return self.until(observed,20)
    def sample(self):
        if getattr(self,'app_log',None) is not None:
            x,y,w,h=self.texture_geometry()
        else:
            _,(x,y,w,h)=self.viewport_geometry()
        self.control_stage('viewport-crop-check')
        require(self.x('getwindowfocus')==self.window and
                self.x('getwindowpid',self.window)==str(self.proc.pid))
        require(w>=160 and h>=90 and 0<=x and 0<=y and x+w<=1440 and y+h<=1700)
        # In-memory center of exact native viewport, not button chrome or
        # global screen. Explicit isolated X display disables screenshot fallback.
        l,t=x+w//5,y+h//5; r,b=x+w*4//5,y+h*4//5
        image=self.grab.grab(bbox=(l,t,r,b),xdisplay=os.environ['DISPLAY']).convert('RGB')
        require(self.x('getwindowfocus')==self.window and
                self.x('getwindowpid',self.window)==str(self.proc.pid))
        pixels=[image.getpixel((i*(image.width-1)//63,j*(image.height-1)//35)) for j in range(36) for i in range(64)]
        self.control_stage('viewport-sampled')
        return pixels
    def witness(self,moving):
        self.mark_control('pixel-sample')
        first=self.sample()
        first_layout=getattr(self,'last_layout',None)
        def check():
            second=self.sample()
            require(getattr(self,'last_layout',None)==first_layout)
            summary=pixel_summary(first,second)
            return summary if valid_pixels(summary,moving) else None
        pixels=self.until(check,20)
        if self.r['phase'] in SCENES:
            self.r['pendingVisualWitness']={'scene':self.r['phase'],'pixels':pixels,'layout':getattr(self,'last_layout',None)}
            self.checkpoint()
        return pixels
    def renderer_start(self):
        # Let the real app start WebKit without an AT-SPI client repeatedly
        # walking its changing accessibility tree. The independent native
        # comparison with the same active private bus passed. This quiet
        # startup is bounded and makes no readiness or rendering claim:
        # the exact viewport, actual actions, saved state and pixels must
        # still be observed by the same ordinary proof afterwards.
        require(self.proc is not None and self.proc.poll() is None)
        time.sleep(10)
        require(self.proc.poll() is None)
        self.discover_visible(DETAIL)

    def restore_renderer(self):
        self.click('Hide imagery');self.discover_visible('Show imagery')
        self.click('Show imagery')
        # The native viewport can be rebuilt on visibility restoration. Give
        # WebKit the same bounded quiet startup as the initial route before
        # sampling the changing AT-SPI tree. Still require actual geometry,
        # enabled Hide control and decoded pixels afterwards.
        self.renderer_start();self.discover_visible('Hide imagery')

    def save_appearance(self,prior):
        path=self.library/'stillwater-appearance-v1.json'
        self.click('Save appearance')
        def observed():
            if not path.is_file() or path.stat().st_mtime_ns<=prior:return None
            value,digest=saved_json(path)
            require(value['pose']==SEED['pose'] and value['tint']==SEED['tint'])
            return digest
        return self.until(observed)
    def add(self,scene,pixels):
        require(self.r['pendingVisualWitness']=={'scene':scene,'pixels':pixels,'layout':self.last_layout})
        self.r['pendingVisualWitness']=None
        self.r['scenes'].append({'scene':scene,'pixels':pixels,'actions':list(ACTIONS[scene])})
        if self.last_layout is not None:
            require(self.last_layout['mode']==scene)
            self.r['layoutWitnesses'].append(self.last_layout)
        self.checkpoint()
    def run(self):
        self.library.mkdir(parents=True,exist_ok=False)
        appearance=self.library/'stillwater-appearance-v1.json'
        appearance.write_text(json.dumps(SEED)+'\n')
        self.checkpoint('start');self.start_sink();self.app_start()
        self.checkpoint('home');self.home()
        self.checkpoint('stillwater');self.click('Detailed 3D')
        self.renderer_start();first=self.save_appearance(appearance.stat().st_mtime_ns)
        self.r['appearanceSaved']=True
        self.restore_renderer()
        self.add('stillwater',self.witness(False));self.back()
        self.checkpoint('energy-bar');self.click('Learn Energy Bar Tool · Focus 10')
        self.renderer_start();self.click('Play');p=self.witness(True);self.click('Pause')
        before=self.clock();self.click('Next');self.until(lambda:self.clock()!=before)
        self.click('Restart');self.until(lambda:self.clock().startswith('0:00 /'))
        self.add('energy-bar',p);self.back()
        self.checkpoint('trip');self.click('Focus 15 → 21');self.renderer_start()
        self.click('Play');p=self.witness(True);self.click('Pause')
        before=self.clock();self.click('Next step');self.until(lambda:self.clock()!=before)
        self.click('Reset');self.until(lambda:self.clock().startswith('0:00 /'))
        self.add('trip',p);self.back()
        self.checkpoint('box');self.click('Energy Conversion Box');self.click('Detailed 3D style')
        self.renderer_start();self.click('Play');p=self.witness(True);self.click('Pause')
        before=self.clock();self.click('Next step');self.until(lambda:self.clock()!=before)
        self.click('Reset');self.until(lambda:self.clock().startswith('0:00 /'))
        self.add('box',p)
        self.box_back_route='box-3d';self.box_back_log_floor=self.scene_log_floor
        after_detail_floor=os.fstat(self.app_log.fileno()).st_size
        self.back();self.discover_visible('Detailed 3D style')
        self.box_back_route='box';self.box_back_log_floor=after_detail_floor
        self.back();self.discover_visible('Paths · Guided backgrounds')
        self.box_back_route=None
        self.checkpoint('paths');self.click('Paths · Guided backgrounds');self.renderer_start()
        self.click('Settings');self.click('5 Minutes',False);self.click('Done')
        path=self.library/'labs-paths-v1.json'
        def paths_saved():
            if not path.is_file():return None
            value,digest=saved_json(path)
            return digest if value.get('schema')=='ocf-paths-private-v1' and value.get('map',{}).get('duration')==300 else None
        paths_digest=self.until(paths_saved)
        self.r['pathsOptionsSaved']=True
        self.click('Play visuals');p=self.witness(True);self.observe_silent_visuals();self.click('Pause visuals')
        before=self.clock()
        self.seek_slider()
        self.until(lambda:self.clock()!=before)
        self.click('Restart visuals');self.until(lambda:self.clock()=='0:00 / 5:00')
        self.click('Reset camera');self.add('paths',p);self.back()
        self.stop();self.checkpoint('cold-start');self.app_start();self.home()
        self.checkpoint('cold-appearance');self.click('Detailed 3D');self.renderer_start()
        require(self.save_appearance(appearance.stat().st_mtime_ns)==first)
        require(valid_pixels(self.witness(False),False));self.r['coldAppearanceSaved']=True;self.back()
        self.checkpoint('cold-paths');self.click('Paths · Guided backgrounds');self.renderer_start()
        self.until(lambda:self.clock()=='0:00 / 5:00')
        require(paths_saved()==paths_digest);self.r['coldPathsOptionObserved']=True
        require(valid_pixels(self.witness(False),False));self.back()
        self.stop();self.r.update(passed=True,terminal=True);self.checkpoint('complete')

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cmd=cli.add_subparsers(dest='mode',required=True)
    run=cmd.add_parser('run');run.add_argument('work',type=Path);run.add_argument('bundle',type=Path);run.add_argument('out',type=Path);run.add_argument('source')
    check=cmd.add_parser('check');check.add_argument('checkpoint',type=Path);check.add_argument('out',type=Path);check.add_argument('source');check.add_argument('code')
    a=cli.parse_args()
    if a.mode=='check':
        result=checked_result(a.checkpoint,a.source,a.code)
        with a.out.open('x') as f:json.dump(result,f,sort_keys=True)
        return 0 if result['passed'] else 1
    report=empty_receipt(a.source);driver=None
    # Guard the destination and hosted identity before writing even a
    # scope failure receipt; a foreign/unsafe destination is never touched.
    try:
        out=authorized_checkpoint(a.source,a.out)
    except (OSError,KeyError,ValueError,RuntimeError):
        return 1
    # Validate every prelaunch component before opening display or starting app.
    try:
        app=scope(a.work,a.bundle,a.source,out)
    except (OSError,KeyError,ValueError,RuntimeError) as error:
        component,reason=(error.component,error.reason) if isinstance(error,ScopeHeld) else ('scope','io-failure')
        report.update(terminal=True,error='observed-gate-failed',
                      scopeComponent=component,scopeReason=reason)
        with out.open('x',encoding='utf-8') as f:
            json.dump(report,f,sort_keys=True)
        return 1
    report['networkIsolated']=True
    try:
        driver=Driver(a.work.resolve(),app,out,report);driver.run();return 0
    except Exception as error:
        report.update(terminal=True,passed=False,error='observed-gate-failed' if isinstance(error,Held) else 'timeout-or-ui-error')
        if driver:driver.checkpoint()
        else:
            with out.open('x') as f:json.dump(report,f,sort_keys=True)
        return 1
    finally:
        if driver:
            driver.stop();driver.stop_sink()

if __name__=='__main__':
    raise SystemExit(main())
