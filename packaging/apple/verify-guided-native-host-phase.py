#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bind distinct actual Apple host phase receipts to one exact hosted run."""
import argparse
import importlib.util
import json
from pathlib import Path
import re

HERE=Path(__file__).resolve().parent
SPEC=importlib.util.spec_from_file_location('native_receipt',HERE/'verify-guided-native-host-receipt.py')
V=importlib.util.module_from_spec(SPEC);SPEC.loader.exec_module(V)


def identity(platform,source,phase,run,attempt):
    V.require(platform in ('ios','macos') and re.fullmatch(r'[0-9a-f]{40}',source), 'Invalid target/source')
    V.require(phase in ('unmarked','marked') and re.fullmatch(r'[1-9][0-9]{0,17}',run) and attempt=='1','Invalid phase/run/attempt')
    return {'schema':1,'source':source,'target':platform,'phase':phase,'run':run,'attempt':attempt,
        'runner_arch':'x86_64' if platform=='ios' else 'arm64','xcode':'26.5','xcode_build':'17F42','sdk':'26.5',
        'flutter':'ae9b586f34a8443573f82ef57c3bf914a908cbf7','native_host_phase_only':True,
        'physical_verified':False,'distribution_authorized':False}


def wrap(raw,platform,source,phase,run,attempt):
    row=identity(platform,source,phase,run,attempt)
    if phase=='unmarked':V.verify_unmarked(raw,platform)
    else:V.verify_marked(raw,platform)
    return {**row,'proof':raw}


def aggregate(unmarked,marked,platform,source,run,attempt):
    rows=[]
    for row,phase in ((unmarked,'unmarked'),(marked,'marked')):
        expected=identity(platform,source,phase,run,attempt)
        V.require(type(row) is dict and set(row)==set(expected)|{'proof'}, 'Invalid phase fields')
        V.require(all(type(row[k]) is type(v) and row[k]==v for k,v in expected.items()), 'Phase identity drift')
        rows.append(row['proof'])
    # Existing strict actual witness verification and final receipt unchanged.
    return V.verify(*rows,platform,source)


def write(out,row):
    with out.open('x',encoding='utf-8') as f:json.dump(row,f,sort_keys=True,indent=2);f.write('\n')


def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='action',required=True)
    one=sub.add_parser('phase');one.add_argument('raw',type=Path)
    both=sub.add_parser('aggregate');both.add_argument('unmarked',type=Path);both.add_argument('marked',type=Path)
    for cmd in (one,both):
        cmd.add_argument('platform',choices=('ios','macos'));cmd.add_argument('source')
        if cmd is one:cmd.add_argument('phase',choices=('unmarked','marked'))
        cmd.add_argument('run');cmd.add_argument('attempt');cmd.add_argument('output',type=Path)
    a=p.parse_args()
    if a.action=='phase':row=wrap(V.read(a.raw),a.platform,a.source,a.phase,a.run,a.attempt)
    else:row=aggregate(V.read(a.unmarked),V.read(a.marked),a.platform,a.source,a.run,a.attempt)
    write(a.output,row)
    print('GUIDED_APPLE_NATIVE_PHASE_RECEIPT_PASS; physical/release admission still held')

if __name__=='__main__':main()
