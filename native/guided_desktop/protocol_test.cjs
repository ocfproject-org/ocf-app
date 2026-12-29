// SPDX-License-Identifier: Apache-2.0
'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const crypto=require('node:crypto');
const root=path.resolve(__dirname,'../..');
const bridge=fs.readFileSync(path.join(__dirname,'protocol.js'),'utf8');
const sceneBase='org.ocfproject.ocf.labs/';
function model(){
 const calls=[];const f=name=>(...a)=>{calls.push([name,...a]);return true;};
 const runtime={status:()=>({ready:true,energyBar:true}),set:f('set'),frame:f('frame'),locale:f('locale'),energyBarMode:f('energyBar'),manual:f('manual'),snapshot:()=>({pose:'seated'}),
    lessonPosition:f('lessonPosition'),lessonReducedMotion:f('lessonReducedMotion'),lessonTiming:f('lessonTiming'),lessonOptions:f('lessonOptions'),lessonGuided:f('lessonGuided')};
 return [runtime,calls];
}
function bridgeHost(api){
 const document={title:'',querySelector:()=>null,getElementById:()=>null,createElement:()=>({}),head:{appendChild:()=>{}}};
 const window={...api};
 vm.runInNewContext(bridge,{window,document});
 return window.__ocfDesktopHost;
}
function host(type,params,api){
 const h=bridgeHost(api);
 assert.equal(h.initialize({viewType:sceneBase+type,creationParams:params}),true);
 assert.equal(h.initialize({viewType:sceneBase+type,creationParams:params}),false);
 return h;
}
{
 const [m,calls]=model(),h=host('stillwater',{locale:'es',mode:'energyBar'},{OCF:m});
 const appearance={pose:'seated',field:'sphere',expansion:.5,chakra:'all',system:'off',labels:true,overlay:false,clockwise:false,speed:1,tint:'multi',quality:'full',region:'body-left-temple'};
 assert.equal(h.invoke('appearance',JSON.stringify(appearance)),true);
 assert.equal(h.invoke('appearance',JSON.stringify({...appearance,path:'file:///secret'})),false);
 assert.equal(h.invoke('appearance',JSON.stringify({...appearance,speed:2})),false);
 const ids=['root','sacral','solar-plexus','heart','throat','third-eye','crown'].map(x=>'chakra-'+x);
 const frame={position_ms:1,motion_ms:1,playing:true,pose:'standing',field:'rebal',expansion:.25,overlay:true,selected:ids[0],system:'combined',labels:true,region:'all',
   reducedMotion:false,centers:ids.map(id=>({id,strength:1,color:'#12ab34',elapsed_ms:0}))};
 assert.equal(h.invoke('frame',JSON.stringify(frame)),true);
 assert.equal(h.invoke('frame',JSON.stringify({...frame,centers:[...frame.centers.slice(0,6),frame.centers[0]]})),false);
 assert.equal(h.invoke('suspend'),true);
 assert.equal(h.invoke('frame',JSON.stringify(frame)),true);
 assert.equal(calls.at(-1)[1].playing,false);
 assert.equal(h.invoke('resume'),true);
 assert.equal(h.invoke('frame',JSON.stringify(frame)),true);
 assert.equal(calls.at(-1)[1].playing,true);
 assert.equal(h.invoke('lessonPosition',3600001),false);
 assert.equal(h.invoke('lessonPosition',200),true);
 assert.equal(h.invoke('lessonOptions',JSON.stringify({closeup:true,hidden:false,left:true,reduce:false})),true);
 assert.equal(h.invoke('lessonOptions',JSON.stringify({closeup:true,hidden:false,left:true,reduce:'false'})),false);
 assert.equal(h.invoke('eval','alert(1)'),false);
 assert.equal(h.invoke('receiveChunk','secret'),false);
}
{
 const calls=[];
 const b={init:()=>true,status:()=>({ready:true}),duration:n=>(calls.push(n),true),position:()=>true,
  pause:()=>true,play:()=>true,step:()=>true,loop:()=>true,motion:()=>true,focus:()=>true,resetCamera:()=>true,presentationFullscreen:()=>true,
  snapshotDesign:()=>4,designChunk:(offset,size)=>'A💙B'.slice(offset,offset+size),clearSnapshot:()=>true,
  takeRequest:()=>null,receiveStart:()=>true,receiveChunk:()=>true,receiveFinish:()=>true,receiveResult:()=>'ok',operationDone:()=>true};
 const h=host('light-and-box',{locale:'en',mode:'box'},{OCFLightBox:b});
 assert.equal(h.invoke('duration',14),false);assert.equal(h.invoke('duration',600),true);
 assert.equal(h.invoke('step',2),false);assert.equal(h.invoke('step',-1),true);
 assert.equal(h.invoke('focus',{level:20,progress:.5}),true);
 assert.equal(h.invoke('focus',{level:21,progress:2}),false);
 assert.equal(h.invoke('receiveStart','file:///secret'),false);
 assert.equal(h.invoke('receiveStart','design'),true);
 assert.equal(h.invoke('receiveChunk','a'.repeat(24577)),false);
 assert.equal(h.invoke('designChunk',{offset:0,size:2}),'A');
 assert.equal(h.invoke('designChunk',{offset:1,size:2}),'💙');
 assert.equal(h.invoke('operationDone',{ok:true,message:'private_saved'}),true);
 assert.equal(h.invoke('operationDone',{ok:true,message:'<script>'}),false);
 assert.equal(h.invoke('suspend'),true);assert.equal(h.invoke('play'),false);
}
{
 const calls=[];
 const p={init:()=>true,ready:()=>true,state:()=>({}),setMap:()=>true,sync:(...args)=>(calls.push(args),true),pause:()=>true,resetCamera:()=>true};
 const view={id:'falls',speed:1,flow:1,light:'rainbow',hex:'#abcdef'};
 const map={version:1,last:'free',duration:120,loop:false,sway:true,reduced:false,guide:true,resolution:'high',weights:[1,1,1,1,1,1],pins:{prep:null,focus:null},views:{free:view}};
 // Reproduce the observed old proof defect: an object fails before kit init.
 let oldCalls=0;
 const old=bridgeHost({OCFPathsHost:{init:()=>{oldCalls++;return true;}}});
 assert.equal(old.initialize({viewType:sceneBase+'paths',creationParams:{map,slot:'free',seconds:0}}),false);
 assert.equal(oldCalls,0);
 const h=host('paths',{map:JSON.stringify(map),slot:'free',seconds:0},{OCFPathsHost:p});
 assert.equal(h.invoke('setMap',JSON.stringify(map)),true);
 assert.equal(h.invoke('setMap',JSON.stringify({...map,views:{free:{...view,id:'https://example.com'}}})),false);
 assert.equal(h.invoke('sync',{slot:'focus.49',seconds:123,running:true}),true);
 assert.equal(h.invoke('suspend'),true);
 assert.equal(h.invoke('sync',{slot:'free',seconds:124,running:true}),true);
 assert.equal(calls.at(-1)[2],false);
 assert.equal(h.invoke('sync',{slot:'focus.50',seconds:0,running:false}),false);
}
if(process.argv[2]==='--actual-proof-paths'){
 // stdin is emitted by the pure-Dart test of the actual proof scene list.
 // Run the unchanged real bridge on that exact creation payload.
 const params=JSON.parse(fs.readFileSync(0,'utf8'));
 assert.equal(typeof params.map,'string');
 let calls=0;
 const p={init:(map,slot,seconds)=>{
   calls++;
   assert.deepEqual(JSON.parse(JSON.stringify(map)),JSON.parse(params.map));
   assert.equal(slot,'free');assert.equal(seconds,0);return true;
 }};
 const old=bridgeHost({OCFPathsHost:p});
 assert.equal(old.initialize({viewType:sceneBase+'paths',
   creationParams:{...params,map:JSON.parse(params.map)}}),false);
 assert.equal(calls,0);
 host('paths',params,{OCFPathsHost:p});
 assert.equal(calls,1);
}
for(const scene of ['stillwater','stillwater-light-box','stillwater-paths']){
 const raw=fs.readFileSync(path.join(root,'android/app/src/stillwater/assets',scene,'index.html'));
 const receipt=JSON.parse(fs.readFileSync(path.join(root,'docs/third-party',scene,'runtime-receipt.json'),'utf8'));
 assert.equal(crypto.createHash('sha256').update(raw).digest('hex'),receipt.runtime_html_sha256);
 assert.ok(raw.length>2_000_000,'must be the full reviewed runtime');
}
console.log('Desktop bridge closed schemas, command semantics, UTF-16 boundaries and three exact runtime receipts passed');
