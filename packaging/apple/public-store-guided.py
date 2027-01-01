#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Use the existing exact guided admission in routine Store builds.

Held/historical routes keep their existing bytes and Flutter flags. An
admitted route uses the exact reviewed normalized evidence in protected
control, stages before compilation, and independently verifies archive assets
and Store identity before any upload. No signing or provider calls here.
"""
import argparse
import importlib
import json
import os
from pathlib import Path
import plistlib
import re
import sys

gate = importlib.import_module('guided-delivery-admission')

def defines(bind):
    return ['--dart-define=OCF_MAIN_GUIDED_VISUALS=true',
            f'--dart-define=OCF_APPLE_GUIDED_DELIVERY={bind["digest"]}',
            '--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery']

def admitted(route, raw, env):
    gate.require(route in gate.STORE_ROUTES, 'Public Store route required')
    policy=json.loads(raw, object_pairs_hook=gate.host.unique)
    gate.require(type(policy) is dict and set(policy)=={'schema','admitted','routes'} and
                 type(policy['schema']) is int and policy['schema']==1 and
                 type(policy['admitted']) is bool and type(policy['routes']) is dict and
                 set(policy['routes'])==set(gate.ROUTES), 'Malformed guided Store policy')
    if not policy['admitted']:
        gate.require(all(v is None for v in policy['routes'].values()), 'Held policy contains nonempty guided admission')
        return None
    if policy['routes'][route] is None:
        return None
    d=gate.read_policy(raw,route)
    control=gate.check_context(d,route,env)
    gate.check_control(control,d,raw,route)
    channel=gate.validate_evidence(d,route,gate.ROOT/gate.EVIDENCE_ROOT/route)
    return d,channel

def version(root, route):
    platform=gate.ROUTES[route][0]
    info=plistlib.loads(gate.assets.regular(root,f'{platform}/Runner/Info.plist'))
    gate.require(info['CFBundleShortVersionString']==gate.native_marketing(route),
                 'Staged native Store marketing version differs from guided binding')

def package_identity(app, route, bind):
    platform=gate.ROUTES[route][0]
    prefix=app if platform=='ios' else app/'Contents'
    info=plistlib.loads(gate.assets.regular(prefix,'Info.plist'))
    gate.require((info.get('CFBundleIdentifier'),info.get('CFBundleShortVersionString'),info.get('CFBundleVersion'))==
                 (bind['bundle'],bind['version'],bind['build']), 'Actual Store app guided identity mismatch')
    exe=info.get('CFBundleExecutable','')
    gate.require(isinstance(exe,str) and re.fullmatch(r'[A-Za-z0-9_.-]+',exe) and exe not in ('.','..'), 'Invalid app executable')
    native=prefix/exe if platform=='ios' else prefix/'MacOS'/exe
    framework=prefix/'Frameworks/App.framework'
    dart=framework/'App' if platform=='ios' else framework/'Versions/A/App'
    flutter=framework/'flutter_assets' if platform=='ios' else framework/'Versions/A/Resources/flutter_assets'
    # Conservative exact compiled-binding witness, not runtime or signature
    # proof. Apple native and Dart AOT constants may be UTF8 or UTF16LE.
    for binary in (native,dart):
        gate.require(binary.is_file() and binary.resolve().is_relative_to(app.resolve()), 'Missing actual guided native/AOT binary')
        raw=binary.read_bytes()
        gate.require(any(bind['digest'].encode(enc) in raw for enc in ('utf-8','utf-16-le')), 'Missing exact compiled guided delivery binding')
    return flutter

def run(action, route, root, raw, env, app=None, package=None):
    chosen=admitted(route,raw,env)
    if chosen is None:
        return [] if action in ('stage','defines') else {'guided_admitted':False,'publication_authorized':False}
    d,channel=chosen
    version(root,route)
    bind=gate.binding(d,route)
    if action=='stage':
        result=gate.prepare_stage(root,d,route,channel,read_source=lambda p:gate.git('show',f"{d['source']}:{p}"))
        gate.require(result['dart_defines']==defines(bind), 'Unexpected guided Store defines')
        return defines(bind)
    if action=='defines':
        gate.assets.verify(root,root,True,delivery_marker=gate.marker(bind))
        return defines(bind)
    gate.require(app is not None and package is not None and package.is_file() and not package.is_symlink(), 'Actual Store app/package required')
    flutter=package_identity(app,route,bind)
    result=gate.verify_content_stage(root,flutter,d,route,channel,package if route=='ios-testflight' else None)
    return {**result,'guided_admitted':True,'actual_package_sha256':gate.content.digest_file(package),
            'compiled_binding_bytes_verified':True,'actual_bundle_identity_verified':True,
            'publication_authorized':False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('action',choices=('stage','defines','verify'))
    p.add_argument('route',choices=gate.STORE_ROUTES)
    p.add_argument('root',type=Path)
    p.add_argument('--app',type=Path)
    p.add_argument('--package',type=Path)
    a=p.parse_args()
    result=run(a.action,a.route,a.root,gate.assets.regular(gate.ROOT,gate.POLICY,128*1024),os.environ,a.app,a.package)
    if isinstance(result,list):
        for entry in result: print(entry)
    else: print(json.dumps(result,sort_keys=True))
if __name__=='__main__':
    try: main()
    except (ValueError,OSError,KeyError,TypeError) as exc: sys.exit('Guided ordinary Store preparation refused: '+str(exc))
