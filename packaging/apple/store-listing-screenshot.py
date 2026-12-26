#!/usr/bin/env python3
"""Capture/validate original Apple listing screenshots; never submit or sign.

Operator must use a disposable synthetic-data profile and independently reviewed
Store-eligible candidate receipt. Technical evidence is not publication approval.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import platform
import re
import struct
import subprocess
import sys
import zlib

BUNDLE = 'org.ocfproject.ocf'
LOCALES = ('en-US', 'es', 'pt-BR', 'fr')
SCREENS = ('browse', 'quick-play', 'timeline', 'favorites', 'journey', 'language', 'library')
# Apple Screenshot Specifications checked 2026-12-26. Required slot families,
# deliberately exclude optional smaller iPhones from the publication collection.
SIZES = {
    'iphone-large': {(1260,2736), (1290,2796), (1320,2868), (1284,2778), (1242,2688)},
    'ipad-13': {(2064,2752), (2048,2732)},
    'mac': {(1280,800), (1440,900), (2560,1600), (2880,1800)},
}
RECEIPT = 'assets/locale-package/receipt.json'


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024*1024), b''):
            h.update(block)
    return h.hexdigest()


def sha(value):
    return isinstance(value,str) and re.fullmatch(r'[0-9a-f]{64}',value)


def candidate(data, slot):
    require(isinstance(data,dict) and data.get('schema') == 1, 'Expected candidate receipt schema 1')
    require(re.fullmatch(r'[0-9a-f]{40}',data.get('source','')), 'Exact product source required')
    build = data.get('build')
    require(type(build) is int and 285 < build <= 9999 and data.get('release_version') == f'0.1.0-alpha.{build}',
            'A distinct higher exact Preview-aligned build is required, not internal build 285')
    require(data.get('marketing_version') == '0.1.0' and data.get('bundle_id') == BUNDLE and data.get('team_id')=='B4N594FPL6', 'Unexpected production app/team identity')
    require(data.get('platform') == ('macos' if slot=='mac' else 'ios'), 'Wrong platform candidate')
    require(data.get('audience') == 'APP_STORE_ELIGIBLE' and data.get('processing_state') == 'VALID', 'Not an eligible processed standard build')
    require(all(sha(data.get(k)) for k in ('signed_package_sha256','locale_receipt_sha256','signed_acceptance_receipt_sha256','ui_parity_receipt_sha256')), 'Exact package, locale and independently reviewed acceptance/parity receipt digests required')
    if slot=='mac':
        require(data.get('mac_category_uti') in ('public.app-category.healthcare-fitness','public.app-category.lifestyle'), 'Owner-reviewed Mac category required')
    require(type(data.get('published_release_id')) is int and data['published_release_id'] > 0, 'Published source receipt missing')
    require(data.get('actual_signed_acceptance_reviewed') is True and data.get('simulator_or_mac_parity_reviewed') is True,
            'Human-reviewed actual signed device/production parity is required')
    return data


def run(args, **kw):
    return subprocess.check_output(args,text=True,**kw).strip()


def verify_bundle(product, app, data, slot):
    require(run(['git','-C',str(product),'rev-parse','HEAD']) == data['source'], 'Product checkout is not exact candidate source')
    subprocess.run(['git','-C',str(product),'diff','--quiet'],check=True)
    subprocess.run(['git','-C',str(product),'diff','--cached','--quiet'],check=True)
    require(run(['git','-C',str(product),'rev-parse',f"refs/tags/v{data['release_version']}^{{commit}}"] ) == data['source'], 'Exact release tag mismatch')
    mac=slot=='mac'
    info_path=app/('Contents/Info.plist' if mac else 'Info.plist')
    info=plistlib.loads(info_path.read_bytes())
    require(info.get('CFBundleIdentifier')==BUNDLE and info.get('CFBundleShortVersionString')==data['marketing_version']
            and info.get('CFBundleVersion')==str(data['build']), 'Installed bundle ID/name/build differs from production receipt')
    require(info.get('TFInternalTestingOnly',False) is False, 'Internal-only app cannot be used for public screenshots')
    require(info.get('CFBundleSupportedPlatforms')==(['MacOSX'] if mac else ['iPhoneSimulator']), 'Unexpected actual capture platform')
    assets=app/('Contents/Frameworks/App.framework/Resources/flutter_assets' if mac else 'Frameworks/App.framework/flutter_assets')
    if mac and not assets.is_dir():
        # Standard versioned Flutter framework layout; exact fallback only.
        assets=app/'Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets'
    require(digest(assets/RECEIPT)==data['locale_receipt_sha256'], 'Production locale receipt differs')
    subprocess.run([sys.executable,str(product/'packaging/regular-locale-payload.py'),
                    '--channel','apple-macos-production' if mac else 'apple-ios-production',
                    '--app-revision',data['source'],'--version-name',data['release_version'],'--version-code',str(data['build']),
                    'verify-apple-tree',str(assets)],cwd=product,check=True)
    if mac:
        require(info.get('LSApplicationCategoryType') == data['mac_category_uti'], 'Actual signed Mac category differs from reviewed receipt')
        subprocess.run(['codesign','--verify','--deep','--strict',str(app)],check=True)
        # Do not print signer metadata. An ad-hoc bundle is not the signed Store app.
        detail=subprocess.run(['codesign','-dv','--verbose=4',str(app)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,check=True).stderr
        require('Signature=adhoc' not in detail and f"TeamIdentifier={data['team_id']}" in detail.splitlines() and 'Authority=' in detail,
                'Mac capture bundle must have actual distribution signing')


def png_dimensions(path):
    """Validate PNG framing/CRC, RGB 8-bit and absence of alpha/transparency."""
    with path.open('rb') as f:
        require(f.read(8)==b'\x89PNG\r\n\x1a\n','Expected native PNG')
        dimensions=None; ids=False; first=True; decompressor=zlib.decompressobj(); pixels=bytearray(); expected=0
        while True:
            hdr=f.read(8); require(len(hdr)==8,'Truncated PNG')
            n,typ=struct.unpack('>I4s',hdr); require(n<=128*1024*1024,'Unreasonable PNG chunk')
            chunk=f.read(n); crc=f.read(4); require(len(chunk)==n and len(crc)==4,'Truncated PNG chunk')
            require(struct.unpack('>I',crc)[0]==zlib.crc32(typ+chunk)&0xffffffff,'PNG CRC mismatch')
            if first:
                require(typ==b'IHDR' and n==13,'Missing PNG header')
                w,h,bits,color,comp,filt,inter=struct.unpack('>IIBBBBB',chunk)
                require(w>0 and h>0 and bits==8 and color==2 and comp==filt==0 and inter==0,'Apple listing PNG must be noninterlaced 8-bit RGB without alpha; retain raw capture for review')
                expected=(w*3+1)*h
                require(expected<=32*1024*1024,'PNG exceeds bounded listing resolution')
                dimensions=(w,h); first=False
            elif typ==b'tRNS':
                raise ValueError('Transparent screenshot is not a public listing asset')
            elif typ==b'IDAT':
                ids=True
                pixels.extend(decompressor.decompress(chunk,expected+1-len(pixels)))
                require(len(pixels)<=expected and not decompressor.unconsumed_tail and not decompressor.unused_data,'Invalid PNG compressed data')
            elif typ==b'IEND':
                require(n==0 and ids and not f.read(1) and decompressor.eof and len(pixels)==expected,'Malformed/truncated PNG')
                require(all(x<=4 for x in pixels[::dimensions[0]*3+1]),'Invalid PNG row filter')
                return dimensions


def jpeg_dimensions(path):
    """Read baseline/progressive JPEG SOF; reject truncated/no RGB frame."""
    with path.open('rb') as f:
        require(f.read(2)==b'\xff\xd8','Expected native JPEG')
        while True:
            marker=f.read(1); require(marker==b'\xff','Malformed JPEG marker')
            code=f.read(1)
            while code==b'\xff': code=f.read(1)
            require(len(code)==1 and code not in (b'\xda',b'\xd9'),'JPEG frame not found')
            size=f.read(2); require(len(size)==2,'Truncated JPEG')
            n=struct.unpack('>H',size)[0]; require(n>=2,'Invalid JPEG segment')
            payload=f.read(n-2); require(len(payload)==n-2,'Truncated JPEG segment')
            if code in (b'\xc0',b'\xc1',b'\xc2'):
                require(len(payload)>=6,'Truncated JPEG frame')
                bits,h,w,components=struct.unpack('>BHHB',payload[:6]); require(bits==8 and components==3 and w>0 and h>0,'Expected 8-bit three-channel JPEG')
                f.seek(-2,os.SEEK_END); require(f.read(2)==b'\xff\xd9','Truncated JPEG image')
                return w,h


def image_shape(path,slot):
    require(path.is_file() and not path.is_symlink() and path.stat().st_size<=128*1024*1024,'Screenshot must be regular bounded file')
    shape=png_dimensions(path) if path.suffix.lower()=='.png' else jpeg_dimensions(path) if path.suffix.lower() in ('.jpg','.jpeg') else None
    allowed=SIZES[slot]
    if slot!='mac': allowed=allowed | {(h,w) for w,h in allowed}
    require(shape in allowed,f'Native screenshot dimensions do not match required {slot} family; do not resize a different UI')
    if platform.system()=='Darwin':
        # Apple's image reader must also decode the original file successfully.
        decoded=run(['sips','-g','pixelWidth','-g','pixelHeight','-g','hasAlpha',str(path)])
        require(re.search(r'pixelWidth:\s*'+str(shape[0])+r'\b',decoded) and re.search(r'pixelHeight:\s*'+str(shape[1])+r'\b',decoded) and re.search(r'hasAlpha:\s*no\b',decoded), 'Apple image reader did not verify exact RGB screenshot')
    return shape


def record(path,data,slot,locale,screen,method):
    require(locale in LOCALES and screen in SCREENS,'Unknown listing locale or storyboard screen')
    w,h=image_shape(path,slot)
    return {'schema':1,'review_only':True,'source':data['source'],'build':data['build'],'marketing_version':data['marketing_version'],
            'platform':data['platform'],'bundle_id':BUNDLE,'slot':slot,'locale':locale,'screen':screen,'capture_method':method,
            'width':w,'height':h,'sha256':digest(path),'signed_package_sha256':data['signed_package_sha256'],
            'locale_receipt_sha256':data['locale_receipt_sha256'],'signed_acceptance_receipt_sha256':data['signed_acceptance_receipt_sha256'],
            'ui_parity_receipt_sha256':data['ui_parity_receipt_sha256'],'human_visual_review_pending':True}


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('candidate',type=Path)
    ap.add_argument('slot',choices=SIZES)
    ap.add_argument('locale',choices=LOCALES)
    ap.add_argument('screen',choices=SCREENS)
    ap.add_argument('image',type=Path)
    ap.add_argument('--product-checkout',type=Path,required=True)
    ap.add_argument('--simulator-udid',help='Capture actual installed matching production Simulator UI on dedicated test device')
    ap.add_argument('--mac-app',type=Path,help='Actual matching signed native Mac application, for an imported original Device Hub/window PNG/JPEG')
    ap.add_argument('--physical-ios-receipt',action='store_true',help='Record original Device Hub/device screenshot; operator already independently verified signed device identity')
    ap.add_argument('--isolated-synthetic-profile',action='store_true',required=True)
    ap.add_argument('--actual-app-visible',action='store_true',required=True)
    args=ap.parse_args()
    data=candidate(json.loads(args.candidate.read_text()),args.slot)
    require(sum(bool(x) for x in (args.simulator_udid,args.mac_app,args.physical_ios_receipt))==1,'Choose one factual capture source')
    require(run(['git','-C',str(args.product_checkout),'rev-parse','HEAD'])==data['source'],'Wrong exact product checkout')
    subprocess.run(['git','-C',str(args.product_checkout),'diff','--quiet'],check=True)
    subprocess.run(['git','-C',str(args.product_checkout),'diff','--cached','--quiet'],check=True)
    require(run(['git','-C',str(args.product_checkout),'rev-parse',f"refs/tags/v{data['release_version']}^{{commit}}"] )==data['source'],'Wrong exact product tag')
    if args.simulator_udid:
        require(platform.system()=='Darwin' and args.slot!='mac','Simulator capture requires dedicated Mac/iOS Simulator')
        require(re.fullmatch(r'[0-9A-Fa-f-]{36}',args.simulator_udid),'Exact Simulator UUID required')
        require(not args.image.exists() and args.image.suffix.lower()=='.png','Capture to a new native PNG, never overwrite')
        app=Path(run(['xcrun','simctl','get_app_container',args.simulator_udid,BUNDLE,'app']))
        verify_bundle(args.product_checkout,app,data,args.slot)
        subprocess.run(['xcrun','simctl','io',args.simulator_udid,'screenshot','--type=png',str(args.image)],check=True)
        method='actual production simulator capture; physical signed parity separately reviewed'
    elif args.mac_app:
        require(platform.system()=='Darwin' and args.slot=='mac','Mac capture verification requires actual native Mac')
        verify_bundle(args.product_checkout,args.mac_app,data,args.slot)
        method='operator-imported original actual signed Mac screenshot; visual review pending'
    else:
        require(args.slot!='mac','Physical iOS screenshot only for iPhone/iPad')
        method='operator-imported original signed-device screenshot; device receipt independently reviewed'
    evidence=record(args.image,data,args.slot,args.locale,args.screen,method)
    sidecar=args.image.with_suffix(args.image.suffix+'.review.json')
    require(not sidecar.exists() and not sidecar.is_symlink(),'Refuse to overwrite review evidence')
    with sidecar.open('x') as stream: json.dump(evidence,stream,indent=2);stream.write('\n')
    print('Technical capture evidence recorded; human review and all public admission gates still required.')


if __name__=='__main__':
    try: main()
    except (ValueError,OSError,TypeError,KeyError,zlib.error,subprocess.CalledProcessError) as error:
        sys.exit(f'Screenshot review rejected: {error}')
