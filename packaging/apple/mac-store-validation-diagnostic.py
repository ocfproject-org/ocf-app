#!/usr/bin/env python3
"""Bounded private altool diagnostic; emit only fixed categories and code tokens."""
import json
import os
from pathlib import Path
import plistlib
import re
import stat
import sys
from xml.parsers.expat import ExpatError

MAX_BYTES=1024*1024
# Multiple phrase matches are clues, not a diagnosis or authorization.
CATEGORIES={
    'authentication': r'\b(?:authentication failed|invalid credentials|invalid api key|unable to authenticate|not authorized|unauthorized)\b',
    'account_or_agreement': r'\b(?:agreement.*(?:required|expired)|contract.*(?:required|expired)|account.*(?:agreement|contract))\b',
    'bundle_identity': r'\b(?:bundle identifier|bundle id|cfbundleidentifier)\b',
    'version_or_train': r'\b(?:cfbundleshortversionstring|cfbundleversion|version train|version number|build number|pre-release train)\b',
    'signature_or_entitlement': r'\b(?:code sign(?:ing|ature)|invalid signature|entitlements?|provisioning profile|certificate)\b',
    'package_or_structure': r'\b(?:invalid package|installer package|package structure|invalid bundle(?! (?:identifier|id))|bundle structure|invalid executable|invalid binary|mach-o|architecture)\b',
    'metadata_or_privacy': r'\b(?:privacy manifest|privacyinfo\.xcprivacy|usage description|info\.plist|missing required icon|app icon|export compliance|encryption)\b',
    'transport_or_service': r'\b(?:timed out|timeout|service unavailable|network connection|connection reset|could not connect|try again later|server unavailable)\b',
    'platform_or_argument': r'\b(?:unknown platform|invalid platform|unsupported platform|unrecognized argument|unknown option|unrecognized option)\b',
}
KNOWN_HTTP={400,401,403,404,408,409,413,422,429,500,502,503,504}
MESSAGE_KEYS={'message','description','localizeddescription','localizedfailurereason','nslocalizeddescription','nslocalizedfailurereason','nslocalizedrecoverysuggestion','reason','detail','title','suggestion'}
ERROR_KEYS={'product-errors','producterrors','errors','error','error-message','errormessage'}
CODE_KEYS={'code','errorcode','error-code','deliverycode'}
STATUS_KEYS={'status','statuscode','httpstatus','httpstatuscode'}

def read_private(path):
    fd=os.open(path,os.O_RDONLY | getattr(os,'O_NOFOLLOW',0))
    try:
        info=os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size>MAX_BYTES or info.st_mode&0o077:
            raise ValueError('unacceptable private diagnostic file')
        with os.fdopen(fd,'rb',closefd=False) as f:raw=f.read(MAX_BYTES+1)
        if len(raw)>MAX_BYTES:raise ValueError('oversize diagnostic')
        return raw
    finally:os.close(fd)

def help_witness(raw):
    text=raw.decode('utf-8','replace')
    flags=('--validate-app','--type','--apiKey','--apiIssuer','--output-format')
    return {'required_flags':all(re.search(r'(?<![\w-])'+re.escape(flag)+r'(?![\w-])',text) for flag in flags),
            'xml':bool(re.search(r'\bxml\b',text,re.I)),
            'macos':bool(re.search(r'\bmacos\b',text,re.I)),
            'osx':bool(re.search(r'\bosx\b',text,re.I))}

def check_help(raw):
    witness=help_witness(raw)
    return all(witness[k] for k in ('required_flags','xml','macos'))

def classify(raw,rc):
    if len(raw)>MAX_BYTES or type(rc) is not int or not 0<=rc<=255:raise ValueError('invalid result')
    docs=[]
    candidates=[raw]
    # Some altool versions emit a timestamp before their one XML plist.
    # Only a single unambiguous bounded plist document is considered.
    if raw.count(b'<?xml')==raw.count(b'</plist>')==1:
        start=raw.index(b'<?xml');end=raw.index(b'</plist>')+len(b'</plist>')
        if start<end:candidates.append(raw[start:end])
    for candidate in candidates:
        try:
            docs=[plistlib.loads(candidate)]
            break
        except (ValueError,TypeError,OverflowError,ExpatError,plistlib.InvalidFileException):pass
    if not docs:
        try:docs=[json.loads(raw)]
        except (ValueError,UnicodeError,RecursionError):pass
    messages=[];codes=set();statuses=set();numeric=set();count=0
    def code(s):
        if type(s) is str:
            codes.update(re.findall(r'(?<![A-Z0-9])ITMS-[0-9]{5}(?![A-Z0-9])',s))
        # Recognize only bounded negative delivery-code values in a
        # structured error-code field; never echo arbitrary strings.
        if type(s) is str and re.fullmatch(r'-1[89][0-9]{3}',s):s=int(s)
        if type(s) is int and -19999<=s<=-18000:numeric.add(s)
    def status(s):
        if (type(s) is int and s in KNOWN_HTTP) or (type(s) is str and s in {str(n) for n in KNOWN_HTTP}):statuses.add(int(s))
    def walk(node,depth=0,in_error=False):
        nonlocal count
        count+=1
        if count>4096 or depth>24:raise ValueError('oversize diagnostic structure')
        if isinstance(node,list):
            for x in node:walk(x,depth+1,in_error)
        elif isinstance(node,dict):
            for k,v in node.items():
                key=str(k).lower()
                error=in_error or key in ERROR_KEYS
                if key in CODE_KEYS and error:code(v)
                if key in STATUS_KEYS and error:status(v)
                if type(v) is str and error and (key in MESSAGE_KEYS or key in ERROR_KEYS):
                    messages.append(v[:8192]);code(v)
                if isinstance(v,(dict,list)):walk(v,depth+1,error)
        elif type(node) is str and in_error:
            messages.append(node[:8192]);code(node)
    for doc in docs:walk(doc)
    if not docs:
        # Only explicit error lines. Never dump raw output or arbitrary values.
        for line in raw.decode('utf-8','replace').splitlines():
            if re.search(r'\b(?:ERROR|Error Domain|Error Code|ITMS-[0-9]{5})\b',line):
                line=line[:8192];messages.append(line);code(line)
                m=re.search(r'\b(?:HTTP(?: status)?|status code)\s*[:=]?\s*(\d{3})\b',line,re.I)
                if m:status(m.group(1))
                m=re.search(r'\bError Code\s*[:=]\s*(-1[89][0-9]{3})(?![0-9])',line,re.I)
                if m:code(m.group(1))
    reasons=sorted(k for k,r in CATEGORIES.items() if any(re.search(r,m,re.I) for m in messages))
    if len(codes)>20 or len(statuses)>20 or len(numeric)>20:raise ValueError('ambiguous diagnostic codes')
    return {'exit_code':rc,'structured_output':bool(docs),'itms_codes':sorted(codes),
            'http_status_codes':sorted(statuses),'altool_numeric_codes':sorted(numeric),'reason_indicators':reasons,
            'outcome':'CLI_VALIDATION_SUCCESS_NO_UPLOAD' if rc==0 else 'VALIDATION_NOT_CONFIRMED_NO_UPLOAD'}

if __name__=='__main__':
    try:
        if len(sys.argv)==3 and sys.argv[1]=='help':
            raw=read_private(Path(sys.argv[2]))
            print('PINNED_ALTOOL_HELP_WITNESS '+json.dumps(help_witness(raw),sort_keys=True,separators=(',',':')))
            if not check_help(raw):sys.exit('Pinned altool help did not confirm required flags/platform/XML; no validation attempted.')
            print('PINNED_ALTOOL_VALIDATION_FLAGS_MACOS_XML_CONFIRMED')
        elif len(sys.argv)==4 and sys.argv[1]=='result':
            print('MAC_295_VALIDATION_DIAGNOSTIC '+json.dumps(classify(read_private(Path(sys.argv[2])),int(sys.argv[3])),sort_keys=True,separators=(',',':')))
        else:raise ValueError('wrong command')
    except (ValueError,TypeError,KeyError,OSError,OverflowError,RecursionError):
        sys.exit('Mac validation diagnostic could not safely classify output; private log withheld and no upload.')
