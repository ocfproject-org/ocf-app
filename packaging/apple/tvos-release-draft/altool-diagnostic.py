#!/usr/bin/env python3
"""Credential-free public CLI capability and bounded private result indicators."""
import importlib.util
import json
from pathlib import Path
import re
import sys

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('diag',P.parent/'mac-store-validation-diagnostic.py')
diag=importlib.util.module_from_spec(spec);spec.loader.exec_module(diag)

def platform_argv(help_raw,man_raw=b''):
    # Literal option declarations, never merely a stray tvOS prose word.
    # The Apple CLI uses appletvos in the published installed-manual syntax;
    # use its *actual pinned runner* advertised value (including tvos alias
    # only if advertised as a type), not a guessed spelling.
    sources=[]
    for name,raw in [('help',help_raw),('installed-manual',man_raw)]:
        if len(raw)>diag.MAX_BYTES:raise ValueError('oversize public usage')
        text=raw.decode('utf-8','replace')
        # man output may contain formatting/backspaces; remove formatting
        # pairs without exposing any raw text.
        text=re.sub(r'.\x08','',text)
        values=set()
        chunks=re.findall(r"(?mi)(?:--type|(?<!\w)-t)\s*(?:[= ]\s*)?[\x22\x27]?\{([^}]{1,300})\}", text)
        for chunk in chunks:
            values.update(re.findall(r'(?<![\w-])(?:appletvos|tvos)(?![\w-])',chunk,re.I))
        # Help normally has the one option declaration with a same-line
        # platform enumeration; permit that explicit declaration as well.
        for line in text.splitlines():
            if re.search(r'(?i)^\s*(?:-t,?\s+)?--type\b',line) and re.search(r'\bios\b|\bmacos\b|\bosx\b',line,re.I):
                values.update(re.findall(r'(?<![\w-])(?:appletvos|tvos)(?![\w-])',line,re.I))
        if values:
            sources.append((name,{v.lower() for v in values}))
    if not sources:return None,[],False
    common=set.intersection(*(x[1] for x in sources));value='appletvos' if 'appletvos' in common else ('tvos' if 'tvos' in common else None)
    xml=bool(re.search(r'(?<![\w-])--output-format(?![\w-])',help_raw.decode('utf-8','replace'))
             and re.search(r'\bxml\b',help_raw.decode('utf-8','replace'),re.I))
    return value,[name for name,_ in sources],xml

def result(raw,status,stage):
    if stage not in ('validation','upload'):raise ValueError('unknown diagnostic stage')
    out=diag.classify(raw,status)
    out['stage']=stage
    out['outcome']=('COMMAND_ACCEPTED' if status==0 else 'COMMAND_NOT_CONFIRMED')
    # The legacy classifier's categories are fixed; augment the known CLI
    # invalid --type wording without publishing raw text.
    if re.search(rb'(?i)(?:invalid|unsupported|unrecognized|unknown)[^\r\n]{0,150}(?:--type|platform)',raw):
        out['reason_indicators']=sorted(set(out['reason_indicators'])|{'platform_or_argument'})
    return out

if __name__=='__main__':
    try:
        if len(sys.argv)==5 and sys.argv[1]=='help':
            h=Path(sys.argv[2]);m=Path(sys.argv[3]);rc=int(sys.argv[4])
            if not 0<=rc<=255:raise ValueError('bad public status')
            value,sources,xml=platform_argv(diag.read_private(h),diag.read_private(m))
            # Fixed output tokens only; the status itself is not a failure.
            print('TVOS_ALTOOL_HELP_WITNESS '+json.dumps({'help_exit':rc,'platform':value,'evidence':sources,'xml_advertised':xml},sort_keys=True,separators=(',',':')),file=sys.stderr)
            if value is None:sys.exit('Pinned altool usage did not establish literal Apple TV platform type; no validation attempted.')
            print(value+' '+('xml' if xml else 'normal'))
        elif len(sys.argv)==5 and sys.argv[1]=='result':
            print('TVOS_ALTOOL_RESULT '+json.dumps(result(diag.read_private(Path(sys.argv[3])),int(sys.argv[4]),sys.argv[2]),sort_keys=True,separators=(',',':')))
        else:raise ValueError('bad operation')
    except (ValueError,TypeError,OSError,OverflowError,RecursionError):
        sys.exit('TVOS altool diagnostic unavailable; private raw output withheld.')
