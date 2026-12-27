#!/usr/bin/env python3
"""Collect native review screenshots during the real integration storyboard.

No Store API, no signed identity; raw screenshots and receipt remain review-only.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import signal
import struct
import subprocess
import time

BUNDLE = 'org.ocfproject.ocf'
LOCALES = ('en-US', 'es-ES', 'pt-BR', 'fr-FR', 'zh-Hans')
LANGUAGE_CHOICES = {'en-US': ('english','en'), 'es-ES': ('spanish','es'),
                    'pt-BR': ('brazilianPortuguese','pt-BR'), 'fr-FR': ('french','fr'),
                    'zh-Hans': ('simplifiedChinese','zh-Hans')}
SCREENS = ('01-play', '02-browse', '03-quick-play', '04-library', '05-timeline', '06-journey', '07-custom-function', '08-settings')
SIZES = {'iphone-medium': {(1179,2556),(1206,2622)},
         'iphone-large': {(1260,2736),(1290,2796),(1320,2868),(1284,2778),(1242,2688)},
         'ipad-13': {(2064,2752),(2048,2732)},
         'mac': {(1280,800),(1440,900),(2560,1600),(2880,1800)}}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def expected():
    return [f'{i:03}-{l}-{s}' for i,(l,s) in enumerate(((l,s) for l in LOCALES for s in SCREENS),1)]


def check_language_witness(name, witness):
    """Reject a locale fallback even if the language tag happens to match."""
    require(name in expected(), 'Unknown native storyboard witness')
    locale = next(l for l in LOCALES if name[4:].startswith(l+'-'))
    screen = name[5+len(locale):]
    choice, tag = LANGUAGE_CHOICES[locale]
    choices = ('expected_choice','initial_persisted_choice','initial_selected_choice','persisted_choice','selected_choice')
    tags = ('initial_locale','observed_locale','route_locale')
    flags = ('initial_language_error','initial_language_read_failed','language_error','language_read_failed','language_warning_visible','modal_visible')
    keys = set((*choices,*tags,*flags,'settings_selection'))
    require(isinstance(witness,dict) and set(witness)==keys, 'Missing exact explicit language witness')
    require(all(witness[k]==choice for k in choices), 'Explicit persisted/selected language mismatch; fallback rejected')
    require(all(witness[k]==tag for k in tags), 'Initial or current native locale mismatch')
    require(all(witness[k] is False for k in flags), 'Language warning/error or modal visible')
    require(witness['settings_selection']==(choice if screen=='08-settings' else None), 'Actual Settings language selection mismatch')
    return witness


def check_ready_marker(name, raw):
    require(len(raw)<=4096, 'Native marker too large')
    try:
        data=json.loads(raw)
    except (ValueError,TypeError) as exc:
        raise ValueError('Native marker missing exact explicit language witness') from exc
    require(isinstance(data,dict) and set(data)=={'schema','name','language_witness'} and data['schema']==2 and data['name']==name, 'Unexpected route/explicit language marker')
    return check_language_witness(name,data['language_witness'])


def run(*args, timeout=30):
    return subprocess.check_output(args, text=True, stderr=subprocess.PIPE, timeout=timeout).strip()


def choose_sim(data, slot):
    runtime = sorted((tuple(map(int, re.search(r'iOS-(\d+(?:-\d+)*)$', d['identifier']).group(1).split('-'))), d['identifier'])
                     for d in data['runtimes'] if d.get('isAvailable') and re.search(r'iOS-(\d+(?:-\d+)*)$', d['identifier']))
    require(runtime and runtime[-1][0][0] >= 26, 'iOS 26+ runtime missing')
    wanted = {'iphone-medium': ('iPhone 17 Pro', 'iPhone 17', 'iPhone 16 Pro'), 'iphone-large': ('iPhone 17 Pro Max', 'iPhone 16 Pro Max', 'iPhone 15 Pro Max'), 'ipad-13': ('iPad Pro 13-inch (M5)', 'iPad Pro 13-inch (M4)')}[slot]
    for name in wanted:
        devices = [d['identifier'] for d in data['devicetypes'] if d['name'] == name]
        if len(devices) == 1:
            return devices[0], runtime[-1][1], name
    raise ValueError(f'No required native device family for {slot}')


def png_shape(p):
    with p.open('rb') as file:
        header = file.read(24)
    require(len(header) == 24 and header[:16] == b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR', 'Native PNG header invalid')
    return struct.unpack('>II', header[16:])


def check_native_shape(p, slot):
    shape = png_shape(p)
    require(shape in SIZES[slot], f'{slot} native screenshot wrong dimensions: {shape}; cannot resize')
    return shape


def convert(original, final, shape):
    # Apple supports JPEG. Retain lossless native PNG even when it carries
    # alpha; derive JPEG without cropping, rescaling, annotations or framing.
    subprocess.run(['sips','-s','format','jpeg','-s','formatOptions','best',str(original),'--out',str(final)], check=True, stdout=subprocess.DEVNULL)
    meta = run('sips','-g','pixelWidth','-g','pixelHeight','-g','hasAlpha','-g','format',str(final))
    require(all(re.search(pattern, meta) for pattern in (rf'pixelWidth:\s*{shape[0]}\b',rf'pixelHeight:\s*{shape[1]}\b',r'hasAlpha:\s*no\b',r'format:\s*jpeg\b')), 'Derived JPEG must retain native dimensions and be opaque')


def native_root(slot, device):
    if slot == 'mac':
        return Path.home() / 'Library/Containers' / BUNDLE / 'Data/Library/Application Support' / BUNDLE
    return Path(run('xcrun','simctl','get_app_container',device,BUNDLE,'data')) / 'Library/Application Support' / BUNDLE


def capture(args):
    root = args.output
    root.mkdir(parents=True, exist_ok=False)
    original_dir = root / 'original'; original_dir.mkdir()
    jpeg_dir = root / 'review-jpeg'; jpeg_dir.mkdir()
    require(re.fullmatch(r'[a-f0-9]{40}',args.source) and re.fullmatch(r'[a-f0-9]{40}',args.control), 'Exact SHAs required')
    require(re.fullmatch(r'[1-9][0-9]{0,3}',args.build), 'Exact build required')
    is_mac = args.slot == 'mac'
    app = args.application
    info_file = app / ('Contents/Info.plist' if is_mac else 'Info.plist')
    info = plistlib.loads(info_file.read_bytes())
    require((info.get('CFBundleIdentifier'),info.get('CFBundleShortVersionString'),info.get('CFBundleVersion')) == (BUNDLE,'0.1.0',args.build), 'Wrong app identity/version')
    require(info.get('CFBundleSupportedPlatforms') == (['MacOSX'] if is_mac else ['iPhoneSimulator']), 'Wrong platform')
    require(not info.get('TFInternalTestingOnly',False), 'Internal-only bundle is not listing candidate')
    binary = app / ('Contents/MacOS' if is_mac else '') / info['CFBundleExecutable']
    assets = app / ('Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets' if is_mac else 'Frameworks/App.framework/flutter_assets')
    if is_mac and not assets.is_dir(): assets=app/'Contents/Frameworks/App.framework/Resources/flutter_assets'
    native_receipt = assets/'assets/locale-package/receipt.json'
    require(native_receipt.is_file(), 'Missing actual locale receipt')
    receipt = {'schema':2,'language_witness_version':1,'review_only':True,'store_upload_allowed':False,'human_visual_review_pending':True,
               'capture_build_kind':'credential-free debug integration harness; not a submitted or eligible processed binary',
               'source':args.source,'control':args.control,'bundle_id':BUNDLE,'marketing_version':'0.1.0','build':int(args.build),
               'release_version':f'0.1.0-alpha.{args.build}','slot':args.slot,'device':args.device_name,'runtime':args.runtime,
               'xcode':run('xcodebuild','-version'),'native_binary_sha256':sha(binary),'app_info_sha256':sha(info_file),
               'locale_receipt_sha256':sha(native_receipt),'captures':[],'rejected':[]}
    (root/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    driver_receipt = root.parent/'listing-driver-receipt.json'
    log = root.parent/'listing-driver.log'
    require(not driver_receipt.exists() and not log.exists(),'Capture outputs must be new')
    with log.open('x') as stream:
        process = subprocess.Popen(args.command,stdout=stream,stderr=subprocess.STDOUT,start_new_session=True,
                                   env={**os.environ,'OCF_LISTING_DRIVER_RECEIPT':str(driver_receipt)})
        try:
            for name in expected():
                deadline=time.monotonic()+360
                while time.monotonic()<deadline:
                    require(process.poll() is None, f'Driver exited before {name}; inspect private synthetic QA log')
                    try: marker = native_root(args.slot,args.device)/'.ocf-listing-capture'/f'{name}.ready'
                    except subprocess.SubprocessError:
                        time.sleep(0.5); continue
                    if marker.is_file() and not marker.is_symlink(): break
                    time.sleep(0.25)
                else: raise ValueError(f'Timed out awaiting native screen witness {name}')
                language_witness=check_ready_marker(name,marker.read_text())
                raw=original_dir/f'{name}.png'; jpg=jpeg_dir/f'{name}.jpg'
                if is_mac:
                    # Window selector logs only app-owned geometry on failure.
                    try:
                        result=subprocess.run([str(args.window_helper)],text=True,capture_output=True,check=True,timeout=30)
                        if result.stderr: print(result.stderr,flush=True)
                        window=result.stdout.strip()
                    except subprocess.CalledProcessError as error:
                        print(error.stderr,flush=True); raise
                    require(re.fullmatch(r'[1-9][0-9]*',window),'Actual OCF window unavailable')
                    subprocess.run(['screencapture','-x','-o','-l',window,'-t','png',str(raw)],check=True,timeout=30)
                else:
                    subprocess.run(['xcrun','simctl','io',args.device,'screenshot','--type=png',str(raw)],check=True,timeout=30)
                try:
                    shape=check_native_shape(raw,args.slot)
                except ValueError:
                    # Retain native raw evidence even when the dimensions fail;
                    # it is never an admitted capture or a derived JPEG.
                    receipt['rejected'].append({'name':name,'width':png_shape(raw)[0], 'height':png_shape(raw)[1], 'native_sha256':sha(raw),'reason':'native geometry rejected'})
                    (root/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
                    raise
                convert(raw,jpg,shape)
                require(not receipt['captures'] or all((row['width'],row['height'])==shape for row in receipt['captures']), 'Mixed native screenshot resolutions')
                locale=next(l for l in LOCALES if name[4:].startswith(l+'-'))
                receipt['captures'].append({'name':name,'locale':locale,'screen':name[5+len(locale):], 'width':shape[0],'height':shape[1],
                    'native_sha256':sha(raw),'review_jpeg_sha256':sha(jpg),'route_witness':'actual widget, explicit persisted selection and locale match','language_witness':language_witness})
                (root/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
                marker.with_suffix('.ack').write_text('captured\n')
                print(f'OCF native capture {name} {shape[0]}x{shape[1]}',flush=True)
            require(process.wait(timeout=90)==0, 'Storyboard driver failed')
            recorded=json.loads(driver_receipt.read_text())
            require(recorded.get('nativeCaptureCount')==40 and recorded.get('productionLocaleMarkerVerified') is True and recorded.get('initialLanguageWitnessCount')==5 and recorded.get('explicitLanguageWitnessCount')==40 and recorded.get('reviewOnly') is True,'Native integration receipt incomplete')
            receipt['driver_receipt_sha256']=sha(driver_receipt)
            (root/'driver-receipt.json').write_bytes(driver_receipt.read_bytes())
            receipt['initial_language_witness_count']=recorded['initialLanguageWitnessCount']
            receipt['explicit_language_witness_count']=recorded['explicitLanguageWitnessCount']
            receipt['capture_complete']=True
            (root/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
        except Exception:
            if process.poll() is None:
                os.killpg(process.pid,signal.SIGKILL);process.wait()
            stream.flush()
            # The only process here is credential-free and uses synthetic public
            # QA data. Retain bounded diagnostic tail for runner debugging.
            tail=log.read_text(errors='replace')[-6000:]
            print(re.sub(r'https?://\S+', '<ephemeral-url-redacted>', tail),flush=True)
            raise
        finally:
            if process.poll() is None:
                os.killpg(process.pid,signal.SIGKILL);process.wait()
    print('Complete native screenshot review set; not public admission.')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--select-simulator',choices=('iphone-medium','iphone-large','ipad-13'))
    p.add_argument('--slot',choices=SIZES)
    for key in ('source','control','build','device','device-name','runtime'): p.add_argument('--'+key)
    for key in ('application','output','window-helper'): p.add_argument('--'+key,type=Path)
    p.add_argument('command',nargs=argparse.REMAINDER)
    a=p.parse_args()
    if a.select_simulator:
        # A cold hosted CoreSimulator service can take longer than 30s to enumerate.
        # Retry only a bounded timeout once; no alternate device-size fallback.
        for attempt in range(2):
            try:
                data=json.loads(run('xcrun','simctl','list','--json',timeout=180))
                print('\t'.join(choose_sim(data,a.select_simulator)));return
            except subprocess.TimeoutExpired:
                if attempt: raise
                print('Cold CoreSimulator enumeration timed out; retrying once',file=__import__('sys').stderr)
    require(a.command and a.command.pop(0)=='--' and a.command,'Driver command missing')
    capture(a)


if __name__=='__main__': main()
