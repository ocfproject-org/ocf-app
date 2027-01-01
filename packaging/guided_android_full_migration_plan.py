#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact source-derived 22-slot synthetic migration plan/audit, no device I/O."""
import re
from guided_android_migration_fixture import SLOTS,AUDIO_SCENES,PACING,audit_preferences

# All actual wire objects must be exported from the installed source. These
# are intended UI choices, not prefilled preference JSON or private files.
PACE={
 'energyBar':(5,False),'stillwater':(15,False),'cueExample':(20,False),
 'energyBall':(30,False),'rebal':(5,True),'centers':(15,True),
 'conversionBox':(20,True),'focusFlight':(30,True),'conversionBox3D':(7,False),
}
AUDIO={ # bed, narration, ambience, overall, duration in minutes
 'energyBar':(.31,.72,.19,.64,5),'stillwater':(.42,.81,.34,.72,4),
 'focusFlight':(.36,.76,.16,.68,6),'conversionBox3D':(.48,.84,.31,.75,8),
 'paths':(.54,.69,.38,.79,9),
}
ROUTE={'energyBar':'Learn Energy Bar Tool · Focus 10','stillwater':'Energy Ball / REBAL guided practice','focusFlight':'Focus 15 → 21','conversionBox3D':'Energy Conversion Box','paths':'Paths · Guided backgrounds','energyBall':'Energy Ball','conversionBox':'Energy Conversion Box','rebal':'REBAL circulation','centers':'Seven chakra centers','cueExample':'Seven chakra centers'}
NAMES={'energyBar':'Energy Bar Tool','stillwater':'Detailed 3D','cueExample':'Cue example','energyBall':'Energy Ball','rebal':'REBAL','centers':'Seven chakra centers','conversionBox':'Energy Conversion Box','focusFlight':'Focus 15 → 21','conversionBox3D':'Detailed conversion box','paths':'Paths','box':'Energy Conversion Box','trip':'Focus 15 → 21'}
MISSING='Audio missing or has another role. Add eligible audio, then review again.'
NEW='New preference';EXISTING='Existing preference kept';IDENTICAL='Already identical'
GAINS=('bedGain','narrationGain','ambienceGain','masterGain')

def row_label(slot):
    assert slot in SLOTS
    parts=slot.split('.');cat={'pacing':'Pacing','audio':'Audio choices','motion':'Motion'}.get(parts[0],'Appearance / scene')
    return NAMES[parts[-1]]+' · '+cat

def expected_review(src,dest,restored):
    assert set(src)==SLOTS and set(dest)<=SLOTS and not any(k.startswith('audio.') for k in dest)
    assert src['energyBall']!=dest['energyBall'],'No actual appearance collision'
    out={}
    for slot,value in src.items():
        if slot in dest:state=IDENTICAL if dest[slot]==value else EXISTING
        elif slot.startswith('audio.') and not restored:state=MISSING
        else:state=NEW
        out[slot]={'label':row_label(slot),'state':state,'enabled':state==NEW,'checked':state==NEW}
    assert len({v['label'] for v in out.values()})==22
    assert out['energyBall']['state']==EXISTING
    assert sum(v['state']==MISSING for v in out.values())==(0 if restored else 5)
    return out

def audit_source(src,r):
    assert set(src)==SLOTS,'Full actual source export required; no reconstructed missing slot'
    assert set(PACE)==set(PACING) and set(AUDIO)==set(AUDIO_SCENES)
    for k,(minutes,loop) in PACE.items():assert src['pacing.'+k]=={'schema':1,'seconds':minutes*60,'loop':loop},('Actual pacing mismatch',k)
    for k in ('box','trip'):assert src['motion.'+k]=={'schema':1,'reduce':True},('Actual motion mismatch',k)
    for key,val in {'color':'lilac','size':'open'}.items():assert src['energyBall'][key]==val
    for key,val in {'style':'stoneCoffer','material':'metal'}.items():assert src['conversionBox'][key]==val
    assert src['rebal']['direction']=='leftToRight';assert src['centers']['mode']=='progressive';assert src['stillwater']['pose']=='standing'
    paths=src['paths'];assert paths['schema']=='ocf-paths-private-v1';m=paths['map'];assert m['last']=='free' and m['duration']==300 and m['views']['free']['id']=='forest' and m['pins']['prep']['id']=='forest'
    assert 'focus.10' in paths['off'] and paths['foreground'].get('part.energy-ball')=='forest','Actual background/foreground assignment not retained'
    for key,targets in AUDIO.items():
        item=src['audio.'+key];assert item['schema']==2 and all(item.get(k)==v for k,v in r['selected_keys'].items()),('Actual managed identity mismatch',key)
        for field,target in zip(GAINS,targets):assert type(item.get(field)) in (int,float) and abs(item[field]-target)<=.07,('Actual independent UI gain mismatch',key,field,item.get(field))
        assert len({item[x] for x in GAINS[:3]})==3 and all(abs(item[x]-d)>.02 for x,d in zip(GAINS,(.65,1,.25,0)))
        assert 0<item['masterGain']<1 and item['durationSeconds']==targets[4]*60,('Actual audio duration mismatch',key)
    return {'all_actual_slots':len(src),'all_audio_scenes':len(AUDIO),'pacing_slots':len(PACE),'actual_source_plan_verified':True}

def audit_destination_pre(src,pre):
    assert 'energyBall' in pre and pre['energyBall']['color']=='white' and pre['energyBall']['size']=='close'
    return expected_review(src,pre,False)
