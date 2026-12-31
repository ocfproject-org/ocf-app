// SPDX-License-Identifier: Apache-2.0
// App-owned fixed bridge for the three audited, immutable WebGL documents.
// Native hosts may invoke this closed data protocol, never arbitrary script,
// URL, filesystem path, or file access. Existing OCF renderer functions own
// rendering; the bridge owns only input bounds and command dispatch.
(() => {
  'use strict';
  const one = (v,x) => typeof v === 'string' && x.includes(v);
  const num = (v,min,max) => typeof v === 'number' && Number.isFinite(v) && v >= min && v <= max;
  const bool = v => typeof v === 'boolean';
  const obj = v => v !== null && typeof v === 'object' && !Array.isArray(v);
  const keys = (v,x) => obj(v) && Object.keys(v).length === x.length && x.every(k => Object.prototype.hasOwnProperty.call(v,k));
  const parse = (v,max) => {
    if(typeof v !== 'string' || v.length > max) return null;
    try { return JSON.parse(v); } catch (_) { return null; }
  };
  const poses=['seated','standing','supine'], fields=['off','rebal','sphere'];
  const systems=['off','nerves','circulation','muscles-bones','organs-glands','combined'];
  const chakras=['chakra-root','chakra-sacral','chakra-solar-plexus','chakra-heart','chakra-throat','chakra-third-eye','chakra-crown'];
  const paired=['hip','knee','ankle','foot','thigh','calf','shoulder','elbow','wrist','palm','upper-arm','forearm','lung','kidney','adrenal','temple','ear'];
  const central=['brain','brow','jaw','neck','thyroid','sternum','heart','upper-spine','mid-spine','lower-spine','navel','pelvis','abdomen','liver','stomach','intestines','pituitary'];
  const regions=['all',...central.map(x=>'body-'+x),...['left','right'].flatMap(side=>paired.map(x=>'body-'+side+'-'+x))];
  const hex=v=>typeof v==='string'&&/^#[0-9a-fA-F]{6}$/.test(v);
  function appearance(raw){
    const v=parse(raw,8192);
    return keys(v,['pose','field','expansion','chakra','system','labels','overlay','clockwise','speed','tint','quality','region']) &&
      one(v.pose,poses)&&one(v.field,fields)&&num(v.expansion,0,1)&&one(v.chakra,['off','all',...chakras])&&one(v.system,systems)&&
      bool(v.labels)&&bool(v.overlay)&&bool(v.clockwise)&&num(v.speed,.5,1.5)&&one(v.tint,['multi','white','lilac','gold','blue','green'])&&
      one(v.quality,['auto','full','balanced'])&&one(v.region,regions) ? v : null;
  }
  function frame(raw){
    const v=parse(raw,8192);
    const original=['position_ms','pose','field','expansion','overlay','selected','system','labels','region','centers','reducedMotion'];
    const live=[...original,'motion_ms','playing'];
    if(!(keys(v,original)||keys(v,live)) || (keys(v,live)&&(!num(v.motion_ms,0,86400000)||!bool(v.playing))))return null;
    return num(v.position_ms,0,86400000)&&one(v.pose,poses)&&one(v.field,fields)&&num(v.expansion,0,1)&&bool(v.overlay)&&
      one(v.selected,chakras)&&one(v.system,systems)&&bool(v.labels)&&one(v.region,regions)&&bool(v.reducedMotion)&&
      Array.isArray(v.centers)&&v.centers.length===7&&new Set(v.centers.map(c=>c&&c.id)).size===7&&
      v.centers.every(c=>keys(c,['id','strength','color','elapsed_ms'])&&one(c.id,chakras)&&num(c.strength,0,1)&&hex(c.color)&&num(c.elapsed_ms,0,86400000))?v:null;
  }
  const slots=['part.body-comfort','part.preparation','part.relaxation','part.resonant-tuning','part.energy-ball','part.focus-ten',
    ...Array.from({length:49},(_,i)=>'focus.'+(i+1)),'free'];
  const scenes=['surf','beach','forest','meadow','cave','passage','falls','aurora'];
  const colors=['natural','follow','custom','rainbow','red','orange','gold','yellow','green','aqua','blue','indigo','violet','rose','white'];
  function pathView(v){
    return keys(v,['id','speed','flow','light','hex'])&&one(v.id,scenes)&&num(v.speed,0,1.6)&&num(v.flow,0,1.5)&&
      one(v.light,colors)&&(v.light!=='rainbow'||one(v.id,['falls','passage','cave','aurora']))&&hex(v.hex);
  }
  function pathMap(raw){
    const v=parse(raw,65536);
    if(!keys(v,['version','last','duration','loop','sway','reduced','guide','resolution','weights','pins','views'])||
      v.version!==1||!one(v.last,[...slots,'prep','journey'])||!num(v.duration,15,10800)||
      !one(v.resolution,['eco','normal','high'])||!['loop','sway','reduced','guide'].every(k=>bool(v[k]))||
      !Array.isArray(v.weights)||v.weights.length!==6||!v.weights.every(w=>Number.isInteger(w)&&num(w,1,999))||
      !keys(v.pins,['prep','focus'])||!['prep','focus'].every(k=>v.pins[k]===null||pathView(v.pins[k]))||
      !obj(v.views)||!Object.entries(v.views).every(([k,item])=>one(k,slots)&&pathView(item)))return null;
    return v;
  }
  let scene=null, mode=null, suspended=false, hidden=false, initialized=false;
  function init(raw){
    if(initialized||!keys(raw,['viewType','creationParams']))return false;
    const p=raw.creationParams;
    if(!obj(p))return false;
    const locale=one(p.locale,['en','es','pt','fr','zh'])?p.locale:'en';
    if(raw.viewType==='org.ocfproject.ocf.labs/stillwater'){
      if(!Object.keys(p).every(k=>one(k,['locale','mode']))||(p.mode!==undefined&&p.mode!=='energyBar')||!window.OCF)return false;
      scene='model';mode=p.mode==='energyBar'?'energyBar':'model';
      const t=mode==='energyBar'?{en:'Learn Energy Bar Tool',es:'Aprende la barra de energía',pt:'Aprenda a barra de energia',fr:'Apprendre la barre d’énergie',zh:'学习能量棒工具'}:
        {en:'Detailed 3D',es:'3D detallado',pt:'3D detalhado',fr:'3D détaillée',zh:'精细 3D'};
      document.title=t[locale];const brand=document.querySelector('header .brand');if(brand)brand.style.setProperty('display','none','important');
      window.OCF.locale(locale==='zh'?'en':locale);
      if(mode==='energyBar')window.OCF.energyBarMode();
    }else if(raw.viewType==='org.ocfproject.ocf.labs/light-and-box'){
      if(!Object.keys(p).every(k=>one(k,['locale','mode']))||!one(p.mode,['trip','box'])||!window.OCFLightBox)return false;
      scene='box';mode=p.mode;
      if(!window.OCFLightBox.init(mode,locale))return false;
    }else if(raw.viewType==='org.ocfproject.ocf.labs/paths'){
      if(!keys(p,['map','slot','seconds'])||!one(p.slot,slots)||!num(p.seconds,0,1e7)||!window.OCFPathsHost)return false;
      const m=pathMap(p.map);if(!m||!window.OCFPathsHost.init(m,p.slot,p.seconds))return false;
      scene='paths';mode='paths';
    }else return false;
    initialized=true;return true;
  }
  function ready(){
    if(scene==='model')return Boolean(window.OCF.status().ready&&(mode!=='energyBar'||window.OCF.status().energyBar));
    if(scene==='box')return Boolean(window.OCFLightBox.status().ready);
    return Boolean(window.OCFPathsHost.ready());
  }
  function pause(){
    if(scene==='model')window.OCF.set({play:false});
    else if(scene==='box')window.OCFLightBox.pause();
    else window.OCFPathsHost.pause();
    return true;
  }
  function model(method,p){
    const m=window.OCF;
    switch(method){
      case 'appearance':{const a=appearance(p);if(!a)return false;m.set(a);return true;}
      case 'frame':{const a=frame(p);if(!a)return false;if(suspended||hidden){if(Object.hasOwn(a,'playing'))a.playing=false;}m.frame(a);return true;}
      case 'presentationFullscreen':{
        if(!bool(p))return false;const id='ocf-native-presentation';let style=document.getElementById(id);
        if(p&&!style){style=document.createElement('style');style.id=id;style.textContent='header,aside,.toolbar,#ebLesson > :not(#ebCue):not(#ebCaption){display:none!important} main{display:block!important;min-height:100dvh!important} section{height:100dvh!important} #stage{min-height:0!important;flex:1!important} #ebLesson:not([hidden]){padding:8px!important;max-height:30dvh!important;overflow:auto!important}';document.head.appendChild(style);}
        else if(!p&&style)style.remove();return true;
      }
      case 'lessonPosition':return mode==='energyBar'&&num(p,0,3600000)&&Boolean(m.lessonPosition(p));
      case 'lessonReducedMotion':return mode==='energyBar'&&bool(p)&&Boolean(m.lessonReducedMotion(p));
      case 'lessonGuided':return mode==='energyBar'&&bool(p)&&Boolean(m.lessonGuided(p));
      case 'lessonOptions':{const a=parse(p,256);return mode==='energyBar'&&keys(a,['closeup','hidden','left','reduce'])&&Object.values(a).every(bool)&&Boolean(m.lessonOptions(a));}
      case 'lessonTiming':{const a=parse(p,2048);return mode==='energyBar'&&keys(a,['duration','starts','resets'])&&num(a.duration,16,3600)&&
        Array.isArray(a.starts)&&a.starts.length===16&&a.starts.every(t=>num(t,0,3600))&&Array.isArray(a.resets)&&a.resets.length===5&&a.resets.every(t=>num(t,0,3600))&&Boolean(m.lessonTiming(a));}
      case 'snapshot':return p===null?JSON.stringify(m.snapshot()):null;
      case 'status':return p===null?JSON.stringify(m.status()):null;
      case 'manual':if(p!==null)return false;m.manual();return true;
      case 'hide':if(!bool(p))return false;hidden=p;if(hidden)pause();return true;
      default:return false;
    }
  }
  function box(method,p){
    const b=window.OCFLightBox;
    switch(method){
      case 'status':return p===null?JSON.stringify({...b.status(),pickerActive:false}):null;
      case 'duration':return num(p,15,3600)&&Boolean(b.duration(p));
      case 'position':return num(p,0,3600)&&Boolean(b.position(p));
      case 'loop':return bool(p)&&Boolean(b.loop(p));
      case 'motion':return bool(p)&&Boolean(b.motion(p));
      case 'presentationFullscreen':return bool(p)&&Boolean(b.presentationFullscreen(p));
      case 'step':return (p===1||p===-1)&&Boolean(b.step(p));
      case 'focus':return keys(p,['level','progress'])&&Number.isInteger(p.level)&&num(p.level,15,21)&&num(p.progress,0,1)&&Boolean(b.focus(p.level,p.progress));
      case 'play':return p===null&&!suspended&&Boolean(b.play());
      case 'resetCamera':return p===null&&Boolean(b.resetCamera());
      // Document commands are exposed solely to the active native host. No
      // paths or picker inputs enter the viewer; data chunks are bounded and
      // the host's document service must validate/re-encode before transfer.
      case 'takeRequest':return p===null&&mode==='box'&&!suspended?b.takeRequest():null;
      case 'snapshotDesign':return p===null&&mode==='box'?b.snapshotDesign():null;
      case 'designChunk':{
        if(mode!=='box'||!keys(p,['offset','size'])||!Number.isInteger(p.offset)||!num(p.offset,0,16777216)||!Number.isInteger(p.size)||!num(p.size,1,24576))return null;
        const chunk=b.designChunk(p.offset,p.size);
        // Never return a standalone UTF-16 high surrogate across a native
        // JSON codec. The host advances by the actual returned length.
        if(chunk.length&&/[\uD800-\uDBFF]$/.test(chunk))return chunk.slice(0,-1);
        return chunk;
      }
      case 'clearSnapshot':return p===null&&mode==='box'&&b.clearSnapshot();
      case 'receiveStart':return mode==='box'&&one(p,['design','picture','texture'])&&b.receiveStart(p);
      case 'receiveChunk':return mode==='box'&&typeof p==='string'&&p.length<=24576&&b.receiveChunk(p);
      case 'receiveFinish':return p===null&&mode==='box'&&b.receiveFinish();
      case 'receiveResult':return p===null&&mode==='box'?b.receiveResult():null;
      case 'operationDone':return mode==='box'&&keys(p,['ok','message'])&&bool(p.ok)&&one(p.message,['private_saved','private_restored','design_save_failed','design_unsupported','no_private_design','no_file','choose_supported','picture_loaded','design_imported','picker_failed','no_export','exported','export_failed','load_failed','load_timeout','unsupported_operation'])&&b.operationDone(p.ok,p.message);
      default:return false;
    }
  }
  function paths(method,p){
    const v=window.OCFPathsHost;
    switch(method){
      case 'setMap':{const m=pathMap(p);return !!m&&Boolean(v.setMap(m));}
      case 'sync':return keys(p,['slot','seconds','running'])&&one(p.slot,slots)&&num(p.seconds,0,1e7)&&bool(p.running)&&Boolean(v.sync(p.slot,p.seconds,p.running&&!suspended));
      case 'state':return p===null?JSON.stringify(v.state()):null;
      case 'resetCamera':return p===null&&Boolean(v.resetCamera());
      default:return false;
    }
  }
  let offlineProof="not-started";
  window.__ocfDesktopHost=Object.freeze({
    initialize: init,
    invoke(method,p=null){
      try{
        if(!initialized||typeof method!=='string')return false;
        if(method==='ready')return p===null&&ready();
        // One immutable synthetic, reserved invalid origin; no caller-supplied URI.
        // The CSP blocks connect-src before any network request.
        if(method==='proofOfflineStart'){
          if(p!==null||offlineProof!=="not-started")return false;
          offlineProof="pending";
          fetch("https://guided.ocf.invalid/proof-denied",{credentials:"omit",cache:"no-store"})
            .then(()=>offlineProof="unexpected-response",()=>offlineProof="rejected");
          return true;
        }
        if(method==='proofOfflineResult')return p===null?offlineProof:null;
        if(method==='suspend'){if(p!==null)return false;suspended=true;return pause();}
        if(method==='resume'){if(p!==null)return false;suspended=false;return true;}
        if(method==='pause')return p===null&&pause();
        if(!ready())return false;
        return scene==='model'?model(method,p):scene==='box'?box(method,p):paths(method,p);
      }catch(_){return false;}
    }
  });
})();
