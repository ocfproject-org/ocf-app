#!/usr/bin/env python3
"""Offline review of an already-admitted candidate's App Asset Library placement plan.

No networking, credentials, tokens, upload, write to ASC, or release authority.
A protected release job must independently verify input provenance and re-read ASC.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import sys

from capture import BUNDLE, LOCALES, SCREENS, SIZES, expected, png_shape, require, sha, check_language_witness

TEAM = 'B4N594FPL6'
APP_ID = '6852250373'
FEATURE = 'APP_STORE_VERSIONS'
TYPE = 'APP_SCREENSHOT'
CATEGORY = 'APP_SCREENSHOTS_AND_PREVIEWS'
PLATFORM = {'iphone-medium': ('ios','IPHONE_APP_STORE','IPHONE'),
            'iphone-large': ('ios','IPHONE_APP_STORE','IPHONE'),
            'ipad-13': ('ios','IPAD_APP_STORE','IPAD'), 'mac': ('macos','MAC_APP_STORE','MAC')}


def one(rows, condition, message):
    matches = [row for row in rows if condition(row)]
    require(len(matches) == 1, message)
    return matches[0]


def hex_digest(value):
    return isinstance(value,str) and re.fullmatch(r'[0-9a-f]{64}',value) is not None


def safe_path(root, relative):
    require(isinstance(relative,str) and relative and not Path(relative).is_absolute(), 'Relative evidence path required')
    parts=Path(relative).parts
    require('..' not in parts,'Evidence path escaped root')
    path=root
    for part in parts:
        path=path/part
        require(not path.is_symlink(),'Evidence path must not be symlink')
    require(path.is_file() and path.stat().st_size<=128*1024*1024,'Evidence file missing or too large')
    return path


def read(root, entry):
    path=safe_path(root,entry['path'])
    require(hex_digest(entry.get('sha256')) and sha(path)==entry['sha256'],'Exact evidence digest mismatch')
    return json.loads(path.read_text())


def identity(data, platform):
    require(data['schema']==1 and data['bundle_id']==BUNDLE and data['team_id']==TEAM and data['platform']==platform, 'Wrong reviewed candidate identity')
    require(data['audience']=='APP_STORE_ELIGIBLE' and data['processing_state']=='VALID' and data['actual_signed_acceptance_reviewed'] is True and data['simulator_or_mac_parity_reviewed'] is True,'No actual signed eligible reviewed product parity')
    require(re.fullmatch(r'[0-9a-f]{40}',data['source']) and type(data['build']) is int and 285<data['build']<=9999 and data['release_version']==f"{data['marketing_version']}-alpha.{data['build']}",'Exact published ordinary candidate required')
    require(type(data['published_release_id']) is int and data['published_release_id']>0,'Missing actual published source')
    require(all(hex_digest(data.get(k)) for k in ('signed_package_sha256','locale_receipt_sha256','signed_acceptance_receipt_sha256','ui_parity_receipt_sha256')),'Exact independent signed acceptance and visual parity digests required')
    require(data.get('asc_build_id') and data.get('asc_version_id'),'Exact eligible ASC build and version required')
    if platform=='macos':
        require(data.get('mac_category_uti') in ('public.app-category.healthcare-fitness','public.app-category.lifestyle'),'Reviewed Mac category required')
    return data


def jpeg_shape(path):
    # JPEG stores no alpha; validate an 8-bit 3-channel frame with EOI and native size.
    with path.open('rb') as f:
        require(f.read(2)==b'\xff\xd8','Expected original admitted opaque JPEG')
        while True:
            require(f.read(1)==b'\xff','Malformed JPEG marker')
            code=f.read(1)
            while code==b'\xff': code=f.read(1)
            require(len(code)==1 and code not in (b'\xda',b'\xd9'),'JPEG frame not found')
            size=f.read(2); require(len(size)==2,'Truncated JPEG')
            n=struct.unpack('>H',size)[0]; require(n>=2,'Invalid JPEG segment')
            payload=f.read(n-2); require(len(payload)==n-2,'Truncated JPEG segment')
            if code in (b'\xc0',b'\xc1',b'\xc2'):
                require(len(payload)>=6,'Truncated JPEG frame')
                bits,h,w,components=struct.unpack('>BHHB',payload[:6])
                require(bits==8 and components==3 and w>0 and h>0,'Expected 8-bit three-channel JPEG')
                f.seek(-2,2);require(f.read(2)==b'\xff\xd9','Truncated JPEG image')
                return w,h


def resolve(catalog, slot, width, height, size):
    _,platform,family=PLATFORM[slot]
    ref=one(catalog['data'],lambda x:x['type']=='appAssetLibraryRefData','Expected one current Apple ref datum')['attributes']
    feature=one(ref['features'],lambda x:x['featureId']==FEATURE,'App Store versions unavailable')
    policy=one(feature['placementPolicies'],lambda x:x['placementType']==TYPE,'Screenshot placement unavailable')
    typ=one(ref['placementTypes'],lambda x:x['placementTypeId']==TYPE,'Screenshot type unavailable')
    require(CATEGORY in typ['acceptsAssetCategories'],'Screenshot category rejected')
    options=[]
    for group in ref['placementProfileGroups']:
        if group['platform'] != platform: continue
        gid=group['placementProfileGroupId']
        display=one(ref['displayClasses'],lambda x:x['displayClassId']==group['displayClassId'],'Unknown target display class')
        if display['deviceFamily'] != family: continue
        limits=[row['maxCount'] for row in policy['groupLimits'] if gid in row['groupIds']]
        if not limits: continue
        require(len(limits)==1 and type(limits[0]) is int and limits[0]>0,'Unknown group limit')
        mapped=[row for row in typ['specMappings'] if row['placementGroupId']==gid]
        if not mapped: continue
        require(len(mapped)==1,'Ambiguous spec mappings')
        valid=[]
        for spec in ref['imageSpecs']:
            if spec['specId'] not in mapped[0]['specs']: continue
            dims=spec['dimensions']
            if (dims['minWidth'],dims['maxWidth'],dims['minHeight'],dims['maxHeight'])!=(width,width,height,height): continue
            if TYPE not in spec['compatiblePlacementTypes'] or '.jpg' not in spec['fileExtensions'] or 'image/jpeg' not in spec['mimeTypes'] or size>spec['maxFileSize']: continue
            valid.append(spec['specId'])
        if valid: options.append({'group':gid,'spec_ids':sorted(set(valid)),'max_count':limits[0],'display_class':group['displayClassId']})
    require(len(options)==1,'Native size has no unique current placement profile; refresh/review catalog, never guess or resize')
    return options[0]


def data_ref(resource, ident):
    return {'data':{'type':resource,'id':ident}}


def reservation(library, file, size, ref):
    return {'data':{'type':'appAssetLibraryImages','attributes':{'fileName':file,'fileSize':size,'category':CATEGORY,'referenceName':ref},'relationships':{'assetLibrary':data_ref('appAssetLibraries',library)}}}


def placement(group,image,localization):
    return {'data':{'type':'appAssetLibraryPlacements','attributes':{'placementType':TYPE,'placementGroup':group},'relationships':{'image':data_ref('appAssetLibraryImages',image),'appStoreVersionLocalization':data_ref('appStoreVersionLocalizations',localization)}}}


def ordering(group, ids, localization):
    return {'data':{'type':'appAssetLibraryPlacementOrderingRequests','attributes':{'placementGroup':group},'relationships':{'orderedPlacements':{'data':[{'type':'appAssetLibraryPlacements','id':i} for i in ids]},'appStoreVersionLocalization':data_ref('appStoreVersionLocalizations',localization)}}}


def make_plan(root, manifest, catalog, inventory):
    require(manifest['schema']==1 and manifest.get('admission_kind')=='protected-independent-visual-and-signed-parity','Independent protected admission receipt required; review-only capture never authorizes')
    require(inventory['schema']==1 and inventory['app_id']==APP_ID and inventory['bundle_id']==BUNDLE and inventory['library_id'],'Unexpected live-readback app/library identity')
    platforms=set(manifest['candidates'])
    require(platforms and platforms<= {'ios','macos'} and set(inventory['versions'])==platforms,'Exact selected platform candidate(s) required')
    slots={s for s in SIZES if PLATFORM[s][0] in platforms}
    candidates={p:identity(read(root,manifest['candidates'][p]),p) for p in sorted(platforms)}
    for p,c in candidates.items():
        version=inventory['versions'][p]
        require((version['id'],version['build_id'],version['version'],version['state'])==(c['asc_version_id'],c['asc_build_id'],c['marketing_version'],'PREPARE_FOR_SUBMISSION'),'Version/build not exact editable eligible candidate')
        require(version['build_audience']=='APP_STORE_ELIGIBLE' and version['build_processing_state']=='VALID','Live-readback attached build is not standard eligible and valid')
        require(set(version['localizations'])==set(LOCALES),'Exact five App Store locales required; no fallback language')
        require(len({v['id'] for v in version['localizations'].values()})==len(LOCALES),'Duplicate localization ID')
    require(set(manifest['capture_receipts'])==slots,'Missing native device family receipt')
    receipts={slot:read(root,item) for slot,item in manifest['capture_receipts'].items()}
    for slot,r in receipts.items():
        candidate=candidates[PLATFORM[slot][0]]
        require(r.get('capture_complete') is True and r.get('review_only') is True and r.get('store_upload_allowed') is False and not r.get('rejected') and len(r['captures'])==40,'Native source review set incomplete')
        require(r.get('schema')==2 and r.get('language_witness_version')==1 and r.get('initial_language_witness_count')==5 and r.get('explicit_language_witness_count')==40,'Capture predates explicit language admission; regenerate review evidence')
        require((r['slot'],r['source'],r['build'],r['release_version'],r['locale_receipt_sha256'],r['bundle_id'])==(slot,candidate['source'],candidate['build'],candidate['release_version'],candidate['locale_receipt_sha256'],BUNDLE),'Native review not same exact signed eligible product/locale receipt')
        require([x['name'] for x in r['captures']]==expected() and all(hex_digest(r.get(k)) for k in ('driver_receipt_sha256','native_binary_sha256','app_info_sha256')) and re.fullmatch(r'[0-9a-f]{40}',r['control']),'Native route/locale sequence missing')
        for cap in r['captures']:
            require(cap['name'][4:]==cap['locale']+'-'+cap['screen'],'Capture locale/screen differs from marker')
            check_language_witness(cap['name'],cap.get('language_witness'))
    groups={}; unique={}; placement_steps=[]; covered=set()
    for row in manifest['selected']:
        slot,locale,screen=row['slot'],row['locale'],row['screen']; require(slot in slots and locale in LOCALES and screen in SCREENS,'Unsupported target')
        key=slot,locale,screen; require(key not in covered,'Duplicate selected screenshot'); covered.add(key)
        c=candidates[PLATFORM[slot][0]]; r=receipts[slot]
        require(row['capture_receipt_sha256']==manifest['capture_receipts'][slot]['sha256'] and row['candidate_receipt_sha256']==manifest['candidates'][c['platform']]['sha256'],'Visual admission not bound to exact evidence')
        visual=read(root,row['visual_acceptance_receipt'])
        require(visual['schema']==1 and visual['slot']==slot and visual['locale']==locale and visual['screen']==screen and visual['image_sha256']==row['sha256'] and visual['native_sha256']==row['native_sha256'] and visual['candidate_receipt_sha256']==row['candidate_receipt_sha256'] and visual['capture_receipt_sha256']==row['capture_receipt_sha256'] and visual['actual_visual_review_passed'] is True and visual['signed_product_parity_passed'] is True and visual['ui_parity_receipt_sha256']==c['ui_parity_receipt_sha256'] and visual['signed_package_sha256']==c['signed_package_sha256'] and visual['capture_binary_sha256']==r['native_binary_sha256'],'Individual exact image visual and product parity not approved')
        cap=one(r['captures'],lambda x:x['locale']==locale and x['screen']==screen,'Missing native image')
        require(row['sha256']==cap['review_jpeg_sha256'] and row['native_sha256']==cap['native_sha256'],'Selected visual bytes differ from review source')
        raw=safe_path(root,row['original']); img=safe_path(root,row['image']); require(img.suffix=='.jpg' and sha(raw)==row['native_sha256'] and sha(img)==row['sha256'],'Selected image bytes changed')
        dims=cap['width'],cap['height'];require(dims in SIZES[slot] and png_shape(raw)==jpeg_shape(img)==dims,'Native image size mismatch; no resizing')
        target=resolve(catalog,slot,*dims,img.stat().st_size)
        version=inventory['versions'][c['platform']]; loc=version['localizations'][locale]
        require(loc['locale']==locale and loc['version_id']==version['id'],'Wrong parent version/localization')
        gkey=slot,locale
        group=groups.setdefault(gkey,{'placement_group':target['group'],'localization_id':loc['id'],'max_count':target['max_count'],'screens':[]})
        require(group['placement_group']==target['group'],'Mixed placement target family')
        require(type(row['position']) is int and row['position']>=1,'Explicit image order required')
        token='asset:'+row['sha256']; ptoken='placement:'+slot+':'+locale+':'+screen
        review_ref=f"OCF-{c['release_version']}-{slot}-{locale}-{screen}-{row['sha256'][:12]}"
        asset={'placeholder':token,'source_relative_path':row['image'],'file_sha256':row['sha256'],'size':img.stat().st_size,'expected_spec_ids':target['spec_ids'],'reserve_method':'POST','reserve_path':'/v1/appAssetLibraryImages','commit_method':'PATCH','commit_path':'/v1/appAssetLibraryImages/'+token,'processing_read_path':'/v1/appAssetLibraryImages/'+token,'width':dims[0],'height':dims[1],'reserve':reservation(inventory['library_id'],img.name,img.stat().st_size,review_ref), 'commit':{'data':{'type':'appAssetLibraryImages','id':token,'attributes':{'uploaded':True}}}}
        if token in unique:
            require(unique[token]['expected_spec_ids']==asset['expected_spec_ids'],'Same byte digest maps to incompatible specs')
        else: unique[token]=asset
        group['screens'].append((row['position'],ptoken)); placement_steps.append({'placeholder':ptoken,'method':'POST','path':'/v1/appAssetLibraryPlacements','body':placement(target['group'],token,loc['id'])})
    require(set(groups)=={(s,l) for s in slots for l in LOCALES},'Missing device/locale placement group')
    orders=[]; existing=[]
    for (slot,locale),g in sorted(groups.items()):
        items=sorted(g['screens']); require([p for p,_ in items]==list(range(1,len(items)+1)) and len(items)<=min(10,g['max_count']),'Missing/duplicate order or Apple group limit exceeded')
        loc=inventory['versions'][PLATFORM[slot][0]]['localizations'][locale]
        # Keep any existing placement, even when we do not own it. A future
        # protected job needs a separately reviewed reconcile/rollback snapshot.
        current=[p for p in loc['placements'] if p['placementGroup']==g['placement_group']]
        if current: existing.append({'slot':slot,'locale':locale,'placement_group':g['placement_group'],'count':len(current)})
        orders.append({'slot':slot,'locale':locale,'method':'POST','path':'/v1/appAssetLibraryPlacementOrderingRequests','readback_path':'/v1/appStoreVersionLocalizations/'+g['localization_id']+'/placements?filter[placementType]=APP_SCREENSHOT&filter[placementGroup]='+g['placement_group']+'&sort=placementGroupPosition&include=image','body':ordering(g['placement_group'],[t for _,t in items],g['localization_id'])})
    require(len({(g['localization_id'],g['placement_group']) for g in groups.values()})==len(groups),'Distinct native families resolved to same placement group')
    return {'schema':1,'dry_run_only':True,'execution_allowed':False,'credential_free':True,'platform_candidates':{p:{'source':c['source'],'build':c['build'],'release_version':c['release_version'],'candidate_receipt_sha256':manifest['candidates'][p]['sha256']} for p,c in candidates.items()}, 'app_id':APP_ID,'catalog_sha256':hashlib.sha256(json.dumps(catalog,sort_keys=True).encode()).hexdigest(), 'inventory_sha256':hashlib.sha256(json.dumps(inventory,sort_keys=True).encode()).hexdigest(),'existing_placement_reconcile_required':existing,
        'assets':list(unique.values()),'placements':placement_steps,'orders':orders,
        'required_execution_gates':['Protected immutable admission provenance and actual signed acceptance/parity verification','Re-read app/library, exact eligible attached build, editable versions, localizations, fresh asset catalog and existing placements','Reserve distinct approved JPEG by exact digest; use server-returned ranged uploadOperations only without JWT; commit uploaded alone','Poll image PREPARE_FOR_SUBMISSION or verified existing approved image; validate specId/dimensions and actual processed image; no placement before processing','No deletion, overwrite or duplicate insertion with existing placements until reviewed reconciliation and rollback','Read back exact placements in order, preserve other asset types, then independent release admission; this plan never submits']}


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('root',type=Path);p.add_argument('manifest',type=Path);p.add_argument('refdata',type=Path);p.add_argument('inventory',type=Path)
    p.add_argument('output',type=Path)
    a=p.parse_args(); require(not a.output.exists() and not a.output.is_symlink(),'Refuse overwrite')
    plan=make_plan(a.root, *(json.loads(f.read_text()) for f in (a.manifest,a.refdata,a.inventory)))
    with a.output.open('x') as f: json.dump(plan,f,indent=2); f.write('\n')
    print('Offline plan written; execution is disabled and no Store request was made.')


if __name__=='__main__':
    try: main()
    except (ValueError,KeyError,TypeError,OSError) as e: sys.exit(f'Asset placement plan rejected: {e}')
