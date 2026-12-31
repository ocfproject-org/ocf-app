#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Synthetic-only OCF Labs->ordinary migration fixture and artifact audit.

No device, network, app files, credentials, build, or signer access. Only use
with a newly isolated disposable two-package QA profile. No user backups.
"""
import argparse
import base64
import copy
import hashlib
import io
import json
import os
from pathlib import Path
import re
import struct
import tempfile
import wave
import zlib

LABS_SOURCE = 'e087e8bd49fe42efd0a73740ace7cf31abdb8ba2'
RECEIVER_SOURCE = os.environ.get('OCF_MIGRATION_RECEIVER_SOURCE', 'c5ab9dd91b9a76af284619127d11f6d576ae97aa')
if not re.fullmatch(r'[0-9a-f]{40}', RECEIVER_SOURCE):
    raise ValueError('Exact receiver revision required')
LABS_PACKAGE = 'org.ocfproject.ocf.labs'
RECEIVER_PACKAGE = 'org.ocfproject.ocf.preview'
MARKER = 'QA migration marker'
DEST_MARKER = 'QA destination marker'
FORMAT = 'OCF disposable migration fixture v1'
MAGIC = b'OCFBK\0\1\0'
CAP = 16 * 1024 * 1024  # synthetic rehearsal only, NOT app production cap
INDEX_CAP = 2 * 1024 * 1024
MEDIA = re.compile(r'media/([a-f0-9]{64})\.(wav|flac|mp3)(\.json)?\Z')
SHA = re.compile(r'[a-f0-9]{64}\Z')
AUDIO_SCENES = ('energyBar','stillwater','focusFlight','conversionBox3D','paths')
PACING = ('energyBar','stillwater','cueExample','energyBall','rebal','centers','conversionBox','focusFlight','conversionBox3D')
SLOTS = set(('energyBall','conversionBox','rebal','centers','stillwater','paths','motion.box','motion.trip')) | {f'pacing.{x}' for x in PACING} | {f'audio.{x}' for x in AUDIO_SCENES}
OTHER = {'appearance-v1.txt','welcome-v1-dismissed','saved-mix.json','session-timeline.json','personal-accepted-takes.json','website-library.json','reminder-setup-v1.json'}
SYMBOLS = ('thought','concern','distraction','pain','physical','money','work','stress','fear','time','relationship','memory','expectations')


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def sha(b):
    return hashlib.sha256(b).hexdigest()


def js(obj):
    return json.dumps(obj, ensure_ascii=False, separators=(',',':')).encode('utf-8')


def read_json(raw):
    def unique(pairs):
        obj = {}
        for key, value in pairs:
            require(key not in obj, 'Duplicate JSON key')
            obj[key] = value
        return obj
    return json.loads(raw, object_pairs_hook=unique, parse_constant=lambda _: (_ for _ in ()).throw(ValueError('Nonfinite JSON')))


def bounded(path, cap=CAP):
    path = Path(path)
    require(path.is_file() and not path.is_symlink() and 0 < path.stat().st_size <= cap, 'Expected regular bounded synthetic artifact')
    data = path.read_bytes()
    require(0 < len(data) <= cap, 'Artifact bounds')
    return data


def waveform(index, frames):
    # Original deterministic, short, quiet non-musical alternating pulses.
    # No speech, song, official cue, or audio sourced from outside this file.
    out = io.BytesIO()
    with wave.open(out,'wb') as wav:
        wav.setparams((2,2,48000,0,'NONE','not compressed'))
        pcm = bytearray(frames * 4)
        for i in range(frames):
            pulse = (i % (8000+300*index)) < (900+30*index)
            left = (1 if (i//(47+13*index))%2 else -1)*(230+17*index) if pulse else 0
            right = (1 if (i//(61+17*index))%2 else -1)*(180+11*index) if pulse else 0
            struct.pack_into('<hh',pcm,i*4,left,right)
        wav.writeframes(pcm)
    return out.getvalue()


def chart_png():
    # Original synthetic checkerboard; no personal or external picture.
    w,h=32,32
    raw=b''.join(b'\0'+b''.join(bytes((30,170,215) if ((x//4)^(y//4))&1 else (225,85,35)) for x in range(w)) for y in range(h))
    def chunk(kind,data):
        return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>2I5B',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')


def media_record(name, index, role, origin=None):
    frames=48000+2400*index
    raw=waveform(index,frames)
    meta={'sha256':sha(raw),'format':'wav','title':'OCF QA migration '+name,'role':role,'seconds':frames/48000,'note':'Disposable synthetic pulse fixture; not speech or music.'}
    if origin: meta['origin']=origin
    key=meta['sha256']+'.wav'
    return key,raw,meta


def take(prompt, audio):
    wording='Synthetic QA wording marker '+prompt+'; this fixture is not recorded speech.'
    return {'resource':'hplus.qa.migration.'+prompt,'locale':'en-US','sourceRevision':sha(('OCF synthetic source revision '+prompt).encode()),'wordingRevision':sha(wording.encode()),'audio':audio,'wording':wording}


def payload(media, takes):
    result={}
    for key,raw,metadata in media.values():
        result['media/'+key]=raw
        result['media/'+key+'.json']=js(metadata)
    result['personal-accepted-takes.json']=js({'schemaVersion':1,'takes':takes})
    return result


def archive(files):
    rows=[{'path':name,'bytes':len(data),'sha256':sha(data)} for name,data in sorted(files.items())]
    index=js({'format':'ocf-native-backup','version':1,'files':rows})
    require(len(index)<=INDEX_CAP,'Fixture index bounds')
    out=MAGIC+struct.pack('<I',len(index))+index+b''.join(files[r['path']] for r in rows)
    require(len(out)<=CAP,'Fixture archive bounds')
    return out


def fixture(out):
    out=Path(out)
    require(not out.exists(),'Use new private fixture folder')
    out.mkdir(mode=0o700,parents=False)
    source={
        'bed':media_record('bed',1,'signalBed'),
        'narration':media_record('narration',2,'narration','excerpt'),
        'ambience':media_record('ambience',3,'ambience'),
        'collision_media':media_record('media collision source',4,'ambience'),
        'take_explicit':media_record('explicit take',5,'narration','templateTake'),
        'take_legacy':media_record('legacy indexed take',6,'narration'),
        'take_conflicting':media_record('source conflicting take',7,'narration','templateTake'),
    }
    key,raw,meta=source['collision_media']
    dest={'collision_media':(key,raw,meta|{'title':'OCF QA migration media collision destination','role':'signalBed'}),
          'take_conflicting_dest':media_record('destination conflicting take',8,'narration','templateTake')}
    source_takes=[take('explicit',source['take_explicit'][0]),take('legacy',source['take_legacy'][0]),take('collision',source['take_conflicting'][0])]
    dest_takes=[take('collision',dest['take_conflicting_dest'][0])]
    src=archive(payload(source,source_takes)); dst=archive(payload(dest,dest_takes))
    png=chart_png()
    for name,data in [('labs-seed.ocfbackup',src),('ordinary-collision-seed.ocfbackup',dst),('qa-box-marker.png',png)]:
        (out/name).write_bytes(data); (out/name).chmod(0o600)
    def recorded(media):
        return {key:{'metadata':metadata,'payload_sha256':sha(raw),'sidecar_sha256':sha(js(metadata))} for key,raw,metadata in media.values()}
    src_records,dst_records=recorded(source),recorded(dest)
    receipt={'format':FORMAT,'source_revision':LABS_SOURCE,'receiver_revision':RECEIVER_SOURCE,'packages':[LABS_PACKAGE,RECEIVER_PACKAGE],
             'source_media':src_records,'destination_before_media':dst_records,'destination_after_media':src_records|dst_records,
             'source_takes':source_takes,'destination_before_takes':dest_takes,'destination_after_takes':source_takes[:2]+dest_takes,
             'selected_keys':{k:source[k][0] for k in ('bed','narration','ambience')},
             'fixture_sha256':{'labs-seed.ocfbackup':sha(src),'ordinary-collision-seed.ocfbackup':sha(dst),'qa-box-marker.png':sha(png)},
             'marker':MARKER,'note':'Synthetic only; accepted take rows test exact metadata, not speech alignment or actual accepted prompt.'}
    (out/'fixture-receipt.json').write_bytes(js(receipt));(out/'fixture-receipt.json').chmod(0o600)
    return receipt


def receipt(path):
    data=read_json(bounded(path,INDEX_CAP))
    require(data.get('format')==FORMAT and data.get('source_revision')==LABS_SOURCE and data.get('receiver_revision')==RECEIVER_SOURCE and data.get('packages')==[LABS_PACKAGE,RECEIVER_PACKAGE] and data.get('marker')==MARKER,'Unexpected fixture/source/package receipt')
    return data


def parse_backup(path, r):
    raw=bounded(path)
    require(raw[:8]==MAGIC and len(raw)>=12,'Not an OCF native backup v1')
    n=struct.unpack_from('<I',raw,8)[0]
    require(0<n<=INDEX_CAP and 12+n<=len(raw),'Invalid inventory length')
    index=read_json(raw[12:12+n]);require(set(index)=={'format','version','files'} and index['format']=='ocf-native-backup' and type(index['version']) is int and index['version']==1 and isinstance(index['files'],list),'Invalid inventory')
    allowed=set(r['source_media'])|set(r['destination_before_media'])
    files={}; cursor=12+n
    for row in index['files']:
        require(isinstance(row,dict) and set(row)=={'path','bytes','sha256'},'Invalid inventory row')
        name,size,digest=row['path'],row['bytes'],row['sha256']; match=MEDIA.fullmatch(name) if isinstance(name,str) else None
        # Fresh synthetic fixture: no actual arbitrary session pack, backup or audio.
        safe=bool(match and f'{match[1]}.{match[2]}' in allowed) or name in OTHER or bool(isinstance(name,str) and re.fullmatch(r'smart-play-settings/(?:asset-[a-f0-9]{64}|default-v1)\.json',name))
        require(safe and name not in files and type(size) is int and (size>0 or name=='welcome-v1-dismissed' and size==0) and size<=CAP and isinstance(digest,str) and SHA.fullmatch(digest),'Unknown/duplicate/non-synthetic payload')
        require(cursor+size<=len(raw),'Truncated payload'); data=raw[cursor:cursor+size];cursor+=size
        require(sha(data)==digest,'Payload hash mismatch');files[name]=data
        if match and not match[3]:require(digest==match[1],'Managed audio hash mismatch')
    require(cursor==len(raw),'Trailing backup bytes')
    media={}
    for name,data in files.items():
        match=MEDIA.fullmatch(name)
        if not match or match[3]:continue
        key=f'{match[1]}.{match[2]}'
        require(name+'.json' in files,'Missing media sidecar')
        sidecar=files[name+'.json'];meta=read_json(sidecar)
        require(meta.get('sha256')==match[1] and meta.get('format')==match[2],'Sidecar identity mismatch')
        media[key]={'metadata':meta,'payload_sha256':sha(data),'sidecar_sha256':sha(sidecar)}
    require(all(not MEDIA.fullmatch(n) or not MEDIA.fullmatch(n)[3] or n[:-5] in files for n in files),'Orphan sidecar')
    takes=read_json(files.get('personal-accepted-takes.json',b'{"schemaVersion":1,"takes":[]}'))
    require(set(takes)=={'schemaVersion','takes'} and takes['schemaVersion']==1 and isinstance(takes['takes'],list),'Invalid takes index')
    return media,takes['takes']


def take_rows(rows):
    out={}
    for row in rows:
        require(isinstance(row,dict) and set(row)=={'resource','locale','sourceRevision','wordingRevision','audio','wording'} and sha(row['wording'].encode())==row['wordingRevision'],'Exact take provenance invalid')
        key=tuple(row[k] for k in ('resource','locale','sourceRevision','wordingRevision'))
        require(key not in out,'Duplicate accepted prompt');out[key]=row
    return out


def audit_backup(path,r,phase):
    media,takes=parse_backup(path,r)
    expected='source' if phase in ('labs-seed','labs-export','labs-post') else ('destination_before' if phase=='ordinary-before' else 'destination_after')
    require(media==r[expected+'_media'],'Managed raw hash/extension/sidecar/role/origin collision mismatch')
    require(take_rows(takes)==take_rows(r[expected+'_takes']),'Accepted take provenance or destination collision mismatch')
    return {'phase':phase,'media_count':len(media),'take_count':len(takes),'archive_sha256':sha(bounded(path)),'verified':True}


def prefs(path):
    data=read_json(bounded(path,128*1024))
    require(set(data)=={'format','version','preferences'} and data['format']=='ocf-guided-preferences' and data['version']==1 and isinstance(data['preferences'],dict) and set(data['preferences'])<=SLOTS,'Unexpected guided wire schema')
    return data['preferences']


def audit_preferences(r,source,before,after,cold,labs_post):
    src,pre,out,reopened,old=map(prefs,(source,before,after,cold,labs_post))
    require(set(src)==SLOTS,'Full 22 actual source records required for full-scope proof')
    require('energyBall' in pre and pre['energyBall']!=src['energyBall'],'Expected deliberate destination appearance collision')
    require(not any(k.startswith('audio.') for k in pre),'Missing-media-first precondition: destination must not already have audio preferences')
    for scene in AUDIO_SCENES:
        item=src['audio.'+scene]
        require(item.get('schema')==2 and all(item.get(k)==v for k,v in r['selected_keys'].items()),'Source audio choice missing or wrong exact managed identity')
        gains=[item.get(k) for k in ('bedGain','narrationGain','ambienceGain')]
        require(all(type(v) in (int,float) and 0<=v<=1 for v in gains) and len(set(gains))==3 and all(abs(v-default)>.02 for v,default in zip(gains,(.65,1,.25))) and type(item.get('masterGain')) in (int,float) and 0<item['masterGain']<1,'Distinct nondefault independent source and overall gains required')
    expected=src|pre  # destination preexisting owns conflicts
    for name,value in expected.items():require(out.get(name)==value and reopened.get(name)==value,'Non-destructive reviewed import/cold restore mismatch: '+name)
    require(old==src,'Old Labs preference data changed')
    return {'source_records':len(src),'preexisting_records':len(pre),'required_audio_records':len(AUDIO_SCENES),'verified':True,'note':'Only artifact equality; actual review, playback and UI receipts are separately mandatory'}


def picture_hashes(design):
    r={}
    def visit(value,path):
        if isinstance(value,dict):
            for key,item in value.items():visit(item,path+(key,))
        elif isinstance(value,list):
            for i,item in enumerate(value):visit(item,path+(i,))
        elif isinstance(value,str) and value.startswith('data:'):
            prefix,encoded=value.split(',',1);require(prefix in ('data:image/png;base64','data:image/webp;base64'),'Invalid design raster URI')
            raw=base64.b64decode(encoded,validate=True);require(0<len(raw)<=3*1024*1024 and (raw.startswith(b'\x89PNG\r\n\x1a\n') if prefix.startswith('data:image/png') else raw[:4]==b'RIFF' and raw[8:12]==b'WEBP'),'Invalid design raster bytes')
            r['/'.join(map(str,path))]=sha(raw)
    visit(design,());return r


def design(path,marker=MARKER,require_picture=True):
    data=read_json(bounded(path))
    require(set(data)=={'version','paint','catalog','chosen'} and data['version']==2 and isinstance(data['catalog'],list),'Expected actual v2 Box design')
    require(len(data['catalog'])>len(SYMBOLS),'Expected synthetic custom picture object')
    markers=[(i,item) for i,item in enumerate(data['catalog']) if isinstance(item,dict) and (item.get('label')==marker or item.get('inscription')==marker)]
    require(len(markers)==1 and markers[0][0] in data['chosen'],'Expected chosen synthetic marked object')
    hashes=picture_hashes(data)
    if require_picture:require(markers[0][1].get('image') and hashes,'No synthetic picture in design')
    return data,hashes


def audit_box(source,after,cold,labs_post):
    src,hashes=design(source)
    for p in (after,cold,labs_post):
        other,h=design(p);require(other==src and h==hashes,'Box design/picture changed, or source not preserved')
    return {'picture_count':len(hashes),'picture_sha256':hashes,'verified':True,'note':'Compare actual exported source picture, not original PNG (native re-encoding is expected)'}


def box_diagnostic(source, observed):
    """Do not convert re-encoding differences into a pass. Report actual
    structural and decoded synthetic pixel differences for a later decision."""
    src,src_hash=design(source); dst,dst_hash=design(observed)
    def structure(value, rasters, path=()):
        if isinstance(value,dict):return {k:structure(v,rasters,path+(k,)) for k,v in value.items()}
        if isinstance(value,list):return [structure(v,rasters,path+(i,)) for i,v in enumerate(value)]
        if isinstance(value,str) and value.startswith('data:image/'):
            rasters['/'.join(map(str,path))]=base64.b64decode(value.split(',',1)[1],validate=True)
            return '<raster>'
        return value
    aa={};bb={}; structural=structure(src,aa)==structure(dst,bb)
    result={'exact_logical_design_equal':src==dst,'structure_without_raster_encoding_equal':structural,
            'exact_raster_digests_equal':src_hash==dst_hash,'source_raster_sha256':src_hash,'observed_raster_sha256':dst_hash,
            'pixel_diagnostic':{},'admission':'DIAGNOSTIC_ONLY; no tolerance or pass for changed pictures'}
    try:
        from PIL import Image, ImageChops, ImageStat
    except ImportError:
        result['pixel_diagnostic']='Pillow unavailable; no decoded pixel claim';return result
    for key in sorted(set(aa)&set(bb)):
        a=Image.open(io.BytesIO(aa[key]));b=Image.open(io.BytesIO(bb[key]))
        require(max(a.size)<=1024 and max(b.size)<=1024,'Synthetic raster dimension bound')
        a=a.convert('RGBA');b=b.convert('RGBA');row={'source_size':a.size,'observed_size':b.size,'source_rgba_sha256':sha(a.tobytes()),'observed_rgba_sha256':sha(b.tobytes())}
        if a.size==b.size:
            diff=ImageChops.difference(a,b); stats=ImageStat.Stat(diff)
            row|={'exact_pixels_equal':a.tobytes()==b.tobytes(),'mean_abs_channel_difference':stats.mean,'max_abs_channel_difference':[hi for _,hi in stats.extrema]}
        result['pixel_diagnostic'][key]=row
    return result


def audit_box_preserved(before, preserved):
    original, hashes = design(before, DEST_MARKER, require_picture=False)
    after, other = design(preserved, DEST_MARKER, require_picture=False)
    require(original==after and hashes==other,'Separate destination Box design overwritten implicitly')
    return {'destination_box_collision_preserved':True,'note':'Compare before/after automatic preference+backup transfer, prior to explicit source design import'}


def selftest(template):
    with tempfile.TemporaryDirectory(prefix='ocf-migration-fixture-selftest-') as tmp:
        root=Path(tmp);r=fixture(root/'seed');r=receipt(root/'seed/fixture-receipt.json')
        assert audit_backup(root/'seed/labs-seed.ocfbackup',r,'labs-seed')['media_count']==7
        assert audit_backup(root/'seed/ordinary-collision-seed.ocfbackup',r,'ordinary-before')['take_count']==1
        # Offline fixture audit logic only: build expected union from wire bytes.
        a=bounded(root/'seed/labs-seed.ocfbackup');b=bounded(root/'seed/ordinary-collision-seed.ocfbackup')
        def wire(raw):
            n=struct.unpack_from('<I',raw,8)[0];i=read_json(raw[12:12+n]);p=12+n;out={}
            for x in i['files']:out[x['path']]=raw[p:p+x['bytes']];p+=x['bytes']
            return out
        merged=wire(a)|wire(b);merged['personal-accepted-takes.json']=js({'schemaVersion':1,'takes':r['destination_after_takes']})
        post=root/'expected-post.ocfbackup';post.write_bytes(archive(merged));assert audit_backup(post,r,'ordinary-post')['take_count']==3
        broken=root/'bad.ocfbackup';broken.write_bytes(a[:-1]+bytes([a[-1]^1]))
        try:audit_backup(broken,r,'labs-export');raise AssertionError('Corruption not rejected')
        except ValueError:pass
        # Wrong source archive cannot pass as receiver or hide a collision.
        try:audit_backup(root/'seed/labs-seed.ocfbackup',r,'ordinary-post');raise AssertionError('Wrong phase accepted')
        except ValueError:pass
        # Reuse exact previous source-only synthetic 22-slot wire fixture.
        src=read_json(bounded(template,128*1024));require(set(src['preferences'])==SLOTS,'Prior fixture not 22 slots')
        for scene in AUDIO_SCENES:src['preferences']['audio.'+scene].update(r['selected_keys']|{'bedGain':.31,'narrationGain':.72,'ambienceGain':.19,'masterGain':.64})
        before=copy.deepcopy(src);before['preferences']={'energyBall':copy.deepcopy(src['preferences']['energyBall'])};before['preferences']['energyBall']['motion']=not before['preferences']['energyBall']['motion']
        after=copy.deepcopy(src);after['preferences'].update(before['preferences'])
        for n,v in [('source',src),('before',before),('after',after)]: (root/(n+'.json')).write_bytes(js(v))
        assert audit_preferences(r,root/'source.json',root/'before.json',root/'after.json',root/'after.json',root/'source.json')['source_records']==22
        try:audit_preferences(r,root/'source.json',root/'before.json',root/'source.json',root/'source.json',root/'source.json');raise AssertionError('Preference collision not rejected')
        except ValueError:pass
        # Pure synthetic audit fixture, not a claim app imported this design.
        image='data:image/png;base64,'+base64.b64encode(chart_png()).decode()
        stub={'version':2,'paint':{'shell':'#112233','metal':'#445566','inside':'#778899','grain':'wood','image':'','title':'QA'},'catalog':[{'id':s,'label':s,'color':'#123456'} for s in SYMBOLS]+[{'id':'personal','label':MARKER,'color':'#22aacc','glyph':'','image':image,'shape':'card','inscription':MARKER}],'chosen':[len(SYMBOLS)]}
        box=root/'box.json';box.write_bytes(js(stub));assert audit_box(box,box,box,box)['picture_count']==1
        assert box_diagnostic(box,box)['exact_logical_design_equal']
        sentinel=copy.deepcopy(stub);sentinel['catalog'][-1].update({'label':DEST_MARKER,'inscription':DEST_MARKER,'image':''});sent=root/'ordinary-box-sentinel.json';sent.write_bytes(js(sentinel));assert audit_box_preserved(sent,sent)['destination_box_collision_preserved']
        try:audit_box_preserved(sent,box);raise AssertionError('Implicit Box collision not rejected')
        except ValueError:pass
        changed=copy.deepcopy(stub);changed['catalog'][-1]['image']='';bad=root/'box-bad.json';bad.write_bytes(js(changed))
        try:audit_box(box,bad,box,box);raise AssertionError('Missing picture accepted')
        except ValueError:pass
    return {'synthetic_fixture_and_audit_selftest':'PASS','scope':'offline wire/hash/collision/picture comparisons only; no actual app install/playback'}


def main():
    ap=argparse.ArgumentParser(description=__doc__);sub=ap.add_subparsers(dest='op',required=True)
    p=sub.add_parser('fixture');p.add_argument('out')
    p=sub.add_parser('audit-backup');p.add_argument('receipt');p.add_argument('phase',choices=['labs-seed','labs-export','labs-post','ordinary-before','ordinary-post']);p.add_argument('archive')
    p=sub.add_parser('audit-preferences');p.add_argument('receipt');p.add_argument('source');p.add_argument('before');p.add_argument('after');p.add_argument('cold');p.add_argument('labs_post')
    p=sub.add_parser('audit-box');p.add_argument('source');p.add_argument('after');p.add_argument('cold');p.add_argument('labs_post')
    p=sub.add_parser('audit-box-preserved');p.add_argument('before');p.add_argument('preserved')
    p=sub.add_parser('box-diagnostic');p.add_argument('source');p.add_argument('observed')
    p=sub.add_parser('selftest');p.add_argument('prior_synthetic_template')
    a=ap.parse_args()
    if a.op=='fixture':result=fixture(a.out)
    elif a.op=='audit-backup':result=audit_backup(a.archive,receipt(a.receipt),a.phase)
    elif a.op=='audit-preferences':result=audit_preferences(receipt(a.receipt),a.source,a.before,a.after,a.cold,a.labs_post)
    elif a.op=='audit-box':result=audit_box(a.source,a.after,a.cold,a.labs_post)
    elif a.op=='audit-box-preserved':result=audit_box_preserved(a.before,a.preserved)
    elif a.op=='box-diagnostic':result=box_diagnostic(a.source,a.observed)
    else:result=selftest(a.prior_synthetic_template)
    print(json.dumps(result,ensure_ascii=False,indent=2))

if __name__=='__main__':main()
