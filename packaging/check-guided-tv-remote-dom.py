#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Offline source-only DOM remote regression; no actual Android/TV claim."""
import argparse
import pathlib
import re
import subprocess
import tempfile

ROOT=pathlib.Path(__file__).resolve().parents[1]
KOTLIN=ROOT/'android/app/src/stillwater/kotlin/org/ocfproject/ocf/preview/GuidedTvRemote.kt'


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--browser',required=True,help='Explicit local Chromium-compatible executable; disposable headless profile only')
    args=p.parse_args()
    script=KOTLIN.read_text().split('internal const val GUIDED_TV_SCRIPT = """',1)[1].split('"""',1)[0]
    subprocess.run(['node','--check'],input=script,text=True,check=True)
    fixture='''<!doctype html><meta charset="utf-8"><style>body{margin:30px}section{height:170px;overflow:auto}button,input,select{display:block; margin:7px}canvas{width:300px;height:140px;background:#123}</style>
<button id="first">Posture</button><button id="hidden" hidden>Hidden</button><button id="disabled" disabled>Disabled</button>
<input id="range" type="range" min="0" max="100" step="1" value="50"><select id="choice"><option>Off</option><option disabled>Unavailable</option><option>REBAL</option></select>
<input id="text" type="text" value="ABC"><section><button id="picture">Choose picture</button><div style="height:400px"></div><button id="export">Export design</button></section><canvas></canvas><div id="receipt">FAIL</div><script>
const factory=__SCRIPT__; const labels=['Exit','Rotate','Pointer','Zoom','Back'];
const check=(v,m)=>{if(!v)throw new Error(m);};
const selected=()=>document.querySelector('[data-ocf-tv-active]');
const go=(k,r=0)=>window.OCFGuidedTv.key(k,r);
const focusId=id=>{for(let i=0;i<30&&selected()?.id!==id;i++)go('down');check(selected()?.id===id,'unreachable '+id);};
setTimeout(()=>{try{
 check(factory(labels,true),'enter');check(selected().textContent==='Exit','initial exit');
 focusId('first');const firstAction=go('select');check(firstAction.action==='tap','real posture button '+JSON.stringify(firstAction)+' '+JSON.stringify(selected().getBoundingClientRect())+' viewport '+innerWidth+','+innerHeight);
 go('down');check(selected().id==='range','skip disabled/hidden');go('right');check(document.querySelector('#range').value==='51','range exact fine step');go('down');check(selected().id==='choice','Down escapes range');go('right');check(document.querySelector('#choice').selectedIndex===2,'select skips disabled');go('up');check(selected().id==='range','Up escapes select');
 focusId('text');go('left');go('down');check(selected().id==='picture','Down escapes text');check(go('select').action==='tap','picture actual click action');focusId('export');check(go('select').action==='tap','scroll to actual design export');
 // Dynamically exposed renderer controls are included, not a reduced static list.
 const dynamic=document.createElement('button');dynamic.id='dynamic';dynamic.textContent='Dynamic appearance';document.body.appendChild(dynamic);focusId('dynamic');check(go('select').action==='tap','dynamic control reachable');
 // Host's separate virtual camera drag and pointer return bounded native gestures.
 for(let i=0;i<30&&selected()?.dataset.ocfTvMode!=='drag';i++)go('down');check(selected().dataset.ocfTvMode==='drag','camera entry');go('select');const drag=go('right');check(drag.action==='drag'&&[drag.x,drag.y,drag.endX,drag.endY].every(n=>n>=0&&n<=1),'bounded real gesture');go('back');check(selected().textContent==='Exit','Back restores control focus');
 for(let i=0;i<20&&selected()?.dataset.ocfTvMode!=='pointer';i++)go('down');go('select');go('left');const tap=go('select');check(tap.action==='tap'&&tap.x>=0&&tap.x<=1,'pointer tap');go('back');
 let zoomed=false;document.querySelector('canvas').addEventListener('wheel',()=>zoomed=true);for(let i=0;i<20&&selected()?.dataset.ocfTvMode!=='zoom';i++)go('down');go('select');go('right');check(zoomed,'existing renderer wheel call');go('back');check(go('back').action==='exit','explicit exit');window.OCFGuidedTv.close();check(!document.querySelector('#ocf-tv-remote')&&!document.querySelector('[data-ocf-tv-active]'),'cleanup');
 factory(labels,false);check(document.querySelector('[data-ocf-tv-mode="zoom"]').hidden,'Paths no unsupported zoom');window.OCFGuidedTv.close();document.querySelector('#receipt').textContent='PASS: offline source-only DOM D-pad controls';
}catch(e){document.querySelector('#receipt').textContent='FAIL: '+e.message;}},50);
</script>'''.replace('__SCRIPT__',script)
    with tempfile.TemporaryDirectory(prefix='ocf-guided-tv-dom-') as temp:
        base=pathlib.Path(temp);page=base/'fixture.html';page.write_text(fixture)
        # No user profile, network, GPU, or visible desktop. The input is this
        # freshly authored synthetic self-contained fixture only.
        cmd=[args.browser,'--headless=new','--window-size=1280,720','--virtual-time-budget=1000','--disable-gpu','--disable-background-networking','--disable-component-update','--disable-sync','--no-first-run','--no-default-browser-check','--host-resolver-rules=MAP * ~NOTFOUND','--user-data-dir='+str(base/'profile'),'--dump-dom',page.as_uri()]
        res=subprocess.run(cmd,capture_output=True,text=True,timeout=30,check=True)
    receipt=re.search(r'<div id="receipt">([^<]+)</div>',res.stdout)
    if not receipt or not receipt.group(1).startswith('PASS:'):
        raise SystemExit(receipt.group(1) if receipt else 'No DOM receipt')
    print(receipt.group(1))

if __name__=='__main__':main()
