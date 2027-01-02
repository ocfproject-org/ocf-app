#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Project only reviewed ordinary guided runtime geometry and exact cue metadata.

No audio, narration, raw kit, browser execution, or network access. Explicit
source object must already exist in the isolated checkout. Output is staged
outside Git for the held native tvOS qualification; never an ordinary release.
"""
import argparse
import base64
import hashlib
import json
import math
import pathlib
import os
import shutil
import tempfile
import re
import struct
import subprocess
import sys

SOURCE = 'ba04111c766a362b9075165db6119d0afa85c87f'
PREVIOUS_SOURCE = '20f97a09b816f167647a574cba9b3d7e72f18d5f'
RING_SOURCE = 'e6ab991f6f7e77339f2645d4cd07ebf8e4290fce'
RECOVERED_RING_SOURCE = '0efa7a698eb68bc7c48fa24be1044db1a5a9fa8e'
ORIGINAL_RING_SOURCE = 'ef10646b1c5ca598677c5988609e955d74872234'
PINS = {
    'android/app/src/stillwater/assets/stillwater/index.html': 'bce79192db737491b77523112fbd0dfc012daf08c12e7b47591a38f1d126a773',
    'docs/third-party/stillwater/anchors.json': 'c54dcb6b59145918fe6132274b08863f2c00a0740768ed35ab24d62662d441a8',
    'lib/reviewed_preparation_cues.dart': '165a210c9e5f393091a8b5808b7b064912fe3113971e26c7ac48fe1b7d94e984',
    'assets/labs/poses/supine.webp': 'dff6b96fd7d2fc97d42c99f1b7f41ae98683c833946ae0eb6bc0e64a611e1081',
    'assets/labs/poses/seated.webp': '5bd6a26e9fe5f1ef6bb9ee71740ce0df23b6e632afba7bf7e1e54d420b09c058',
    'android/app/src/stillwater/assets/stillwater-paths/index.html': '0ef8fbdf70c0021f4c28a32ed061848efcc1b02af9894229ab06a1b049ba65f4',
    'docs/third-party/stillwater-paths/runtime-receipt.json': 'd58aa9ba0a16e70ef1e6528a84e20f84bf308b44d837fd87f97c878dd4214295',
    'lib/cosmic_art.dart': '4c32edf3f40747cf3d7d9da714da56c671e04c14d0da041d95bb08757ae68825',
    'assets/labs/cosmos/stars.webp': '9d971ee8787568f183edf8ce81e956e754f5fd10991fe5d81cf30993b253f880',
    'assets/labs/cosmos/nebula.webp': '28e9b7e2e94ef157304dca06343e9fb88b338249edec397aae891311365d15ff',
    'assets/labs/cosmos/lightTunnel.webp': 'f4e44847e492fbc1eecf8dd2c5c020e9ee659e5bcd490a8afb87a57d756c2c10',
    'lib/paths_copy.dart': '024c4e3c5ababba2e6b716dd6a47f720880607a431c69ba4fab4d2603ce75aa5',
    'assets/focus/official-beds.json': 'af1ca8e58820f9eea8cf774cb7118a95b3ff086447c652524d751b9403eb8d95',
    'assets/focus/farfield-presets.json': '06c1a08553ed599cc08c7951dd1780428361c2e7fb4e7d7970f92ea944607359',
    'assets/ambience/rain.flac': 'df1e6d350dd101459c99c73d18f8e1d2b3d36ca3e993f75d30ed725490c0dd4e',
    'lib/energy_ball_cycle.dart': '2387ed863352172e14b6d6c6145dd7e8c76a8694cd5326e0971d805fdef84835',
    'lib/energy_bar_audio.dart': 'bb58d26c142e575fec53374494594b586fe9d9fe7fc6e706e3a4f25d699bfe8d',
    'lib/audio_source_roles.dart': '863b625e8ed47d407e038df5c1358ca5fe7467fc6920cc4897ea980638f0b15a',
    'lib/engine.dart': '50a01e01d12d95681a8625f055bf4e4883b4d11b6231de1445de687cae0c816e',
    'lib/paths_model.dart': 'a7f5f638d609c4bcb17484574bf5ab45022aefdc324c2b69990ae3f919869302',
    'lib/preparation_art.dart': 'c573c46ae6cc6a90781d88bbeed358554e261aced3f25b6aa135f715e0fad62e',
    'lib/lightweight_art.dart': '674886ddf8d06c36d5d73f8e154e197bb1618ec7bfe82c51e60db26fbe67a844',
    'lib/guided_playback.dart': '7266767b561d63418ea607bb8b92f8c138e2bd9034f089f804de8f23b91d9c49',
    'lib/visual_recording_cues.dart': 'e8e0d820b8ef472b5e620bc85086887a3c6a111a7d6dcfb3699bdd193826a990',
    'android/app/src/stillwater/assets/stillwater-light-box/index.html': '4826431a67106b44db1de0187001afc1f6f6ed42fca7cc8549f390eaa9dbc952',
}
GLB = {'seated':'c25e336297509a004f09e385c21e17f6e83a5c025c4f8b8e56dbb2c7580762c6',
       'standing':'e5296ad0bbab26254aab420c6e5a936b6fb5e117987f320e1d5989932cc66c2b',
       'supine':'1661e3f7e5154fede2250224dcb5c1e52399d4118cf1da50a3dae100e750d23d'}
CATALOG_SHA = '5d1d98dbce529f7767251f1c03d1731b3ec678f3b444cd4a88256879675ce8ef'

def sha(data): return hashlib.sha256(data).hexdigest()
def need(ok, message):
    if not ok: raise ValueError(message)
def read_pin(repo, path):
    raw = subprocess.check_output(['git', '-C', str(repo), 'show', SOURCE+':'+path])
    need(sha(raw)==PINS[path], 'source pin mismatch: '+path)
    return raw

def source_distance(a, b):
    """Fixed binary64 operation order for the reviewed source sphere bounds.

    Python 3.10+ improved math.dist's norm rounding, changing one ULP of
    the original 3.9-reviewed supine camera radius. Retain the original
    explicit max-scaled norm for these finite three-dimensional vertices.
    Avoid sum() (float summation also changed in 3.12), hypot(), and fused
    operations: each multiply/add/divide below is individually rounded.
    """
    x, y, z = abs(a[0]-b[0]), abs(a[1]-b[1]), abs(a[2]-b[2])
    scale = max(x, y, z)
    if scale == 0.0:
        return 0.0
    x, y, z = x/scale, y/scale, z/scale
    return scale*math.sqrt((x*x+y*y)+z*z)


def project_mesh(raw, pose, sphere_center):
    need(sha(raw)==GLB[pose], 'pose hash')
    magic, version, size = struct.unpack_from('<4sII', raw)
    need((magic, version, size)==(b'glTF',2,len(raw)), 'GLB header')
    n, kind = struct.unpack_from('<I4s',raw,12)
    need(kind==b'JSON' and 20+n+8<=len(raw), 'GLB JSON')
    g=json.loads(raw[20:20+n]); off=20+n
    m, kind=struct.unpack_from('<I4s',raw,off)
    buf=raw[off+8:]
    need(kind==b'BIN\0' and len(buf)==m and len(g['buffers'])==1 and 'uri' not in g['buffers'][0], 'GLB BIN')
    # Reviewed poses contain four independent meshes with identity transforms.
    need(len(g['meshes'])==4 and len(g['scenes'])==1 and g['scenes'][0]['nodes']==[0] and not g.get('extensionsRequired'), 'mesh graph')
    nodes=g['nodes']; root=nodes[0]; need(root.get('children') and not set(root)&{'matrix','translation','rotation','scale'}, 'root transform')
    mesh_nodes=[x for x in nodes if 'mesh' in x]; need([x['mesh'] for x in mesh_nodes]==list(range(4)), 'mesh node order')
    need(all(not set(x)&{'matrix','translation','rotation','scale','skin','children'} for x in mesh_nodes), 'mesh transform')
    def accessor(i, typ, component):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; width=12 if typ=='VEC3' else 2
        count=a['count']; offset=v.get('byteOffset',0)+a.get('byteOffset',0)
        need(a['type']==typ and a['componentType']==component and not a.get('sparse') and not a.get('normalized') and v['buffer']==0 and v.get('byteStride',width)==width and 0<count<=300000 and 0<=offset<=len(buf)-count*width and a.get('byteOffset',0)+count*width<=v['byteLength'], 'accessor bounds')
        return {'offset':offset,'count':count}
    meshes=[]; limits=[]
    for i, mesh in enumerate(g['meshes']):
        need(len(mesh['primitives'])==1,'one primitive'); p=mesh['primitives'][0]; attrs=p['attributes']
        need(p.get('mode',4)==4 and set(attrs) in ({'POSITION','NORMAL'},{'POSITION','NORMAL','COLOR_0'}),'primitive shape')
        pos=accessor(attrs['POSITION'],'VEC3',5126); norm=accessor(attrs['NORMAL'],'VEC3',5126)
        colors=accessor(attrs['COLOR_0'],'VEC3',5126) if 'COLOR_0' in attrs else None
        idx=accessor(p['indices'],'SCALAR',5123)
        need(pos['count']==norm['count'] and (colors is None or colors['count']==pos['count']) and idx['count']%3==0,'geometry count')
        vals=struct.iter_unpack('<H',buf[idx['offset']:idx['offset']+idx['count']*2]); need(all(v[0]<pos['count'] for v in vals),'index bound')
        points=list(struct.iter_unpack('<fff',buf[pos['offset']:pos['offset']+pos['count']*12])); need(all(all(math.isfinite(v) for v in xyz) for xyz in points),'finite geometry')
        limits.extend(points)
        material=g['materials'][p['material']]['pbrMetallicRoughness']
        meshes.append({'name':mesh['name'],'position':pos,'normal':norm,'color':colors,'indices':idx,'material':material})
    lo=[min(x[i] for x in limits) for i in range(3)]; hi=[max(x[i] for x in limits) for i in range(3)]
    center=sphere_center
    bound=max(source_distance(x,center) for x in limits)
    return buf, {'glbSha':sha(raw),'bufferSha':sha(buf),'bufferBytes':len(buf),'meshes':meshes,'boundsMin':lo,'boundsMax':hi,'sphereBound':bound}

BOX_GROUPS = ['Body_shell','Body_lining','Body_gold','Body_shadow','Body_inset','Body_gem',
              'Lid_gold','Lid_shell','Lid_inset','Lid_shadow','Lid_gem','Lid_lining']
SYMBOLS = ['thought','concern','distraction','pain','physical','money','work','stress','fear','time','relationship','memory','expectations']
BOX_GLB = {'box':'bd9e1152168f6a22d16442158bf186ac28fe4be5eaf82f80174d3508d787dd5c',
           'tokens':'c3cad06e0987f357e7e79ab64fded1d503ffee5a935e6f9ca381b51b7ffbea41'}

def project_box_mesh(raw, name):
    need(sha(raw)==BOX_GLB[name], 'box source hash')
    magic, version, size = struct.unpack_from('<4sII',raw)
    need((magic,version,size)==(b'glTF',2,len(raw)), 'box GLB header')
    n, kind=struct.unpack_from('<I4s',raw,12)
    need(kind==b'JSON' and 20+n+8<=len(raw),'box JSON')
    g=json.loads(raw[20:20+n]); length,kind=struct.unpack_from('<I4s',raw,20+n); buf=raw[28+n:]
    need(kind==b'BIN\0' and length==len(buf) and len(g['buffers'])==1 and 'uri' not in g['buffers'][0],'box BIN')
    expected=BOX_GROUPS if name=='box' else SYMBOLS
    need([x['name'] for x in g['nodes']]==expected and len(g['meshes'])==len(expected),'box node identity')
    def accessor(i, typ, comp):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; width=12 if typ=='VEC3' else 2
        count=a['count']; off=v.get('byteOffset',0)+a.get('byteOffset',0)
        need(a['type']==typ and a['componentType']==comp and not a.get('sparse') and not a.get('normalized') and v['buffer']==0 and v.get('byteStride',width)==width and 0<count<=300000 and 0<=off<=len(buf)-count*width and a.get('byteOffset',0)+count*width<=v['byteLength'],'box accessor bounds')
        return {'offset':off,'count':count}
    groups=[]
    for i,node in enumerate(g['nodes']):
        need(node['mesh']==i and not set(node)&{'children','matrix','translation','rotation','scale','skin'},'box node transform')
        group=[]; points=[]
        for part in g['meshes'][i]['primitives']:
            attrs=part['attributes']; need(set(attrs)=={'POSITION','NORMAL'} and part.get('mode',4)==4,'box primitive')
            pos=accessor(attrs['POSITION'],'VEC3',5126); norm=accessor(attrs['NORMAL'],'VEC3',5126); idx=accessor(part['indices'],'SCALAR',5123)
            need(pos['count']==norm['count'] and idx['count']%3==0 and all(v[0]<pos['count'] for v in struct.iter_unpack('<H',buf[idx['offset']:idx['offset']+idx['count']*2])),'box indices')
            pts=list(struct.iter_unpack('<fff',buf[pos['offset']:pos['offset']+pos['count']*12]));need(all(all(math.isfinite(z) for z in v) for v in pts),'box points');points.extend(pts)
            material=g['materials'][part['material']]; group.append({'name':material['name'],'position':pos,'normal':norm,'color':None,'indices':idx,'material':material['pbrMetallicRoughness']})
        lo=[min(v[k] for v in points) for k in range(3)];hi=[max(v[k] for v in points) for k in range(3)]
        center=[(a+b)*.5 for a,b in zip(lo,hi)];extent=[b-a for a,b in zip(lo,hi)];need(max(extent)>0,'box degenerate')
        # Exact original chamber() resting token calculation at -0.65 rad.
        lowest=min(math.cos(.65)*(v[1]-center[1])+math.sin(.65)*(v[2]-center[2]) for v in points)
        rest=.498-.381*lowest/max(extent)
        groups.append({'id':node['name'],'center':center,'extent':extent,'rest':rest,'meshes':group})
    return buf,{'glbSha':sha(raw),'bufferSha':sha(buf),'bufferBytes':len(buf),'groups':groups}

def box_resources(raw):
    data=json.JSONDecoder().raw_decode(raw.decode()[raw.decode().index('const data={')+11:])[0]
    need(set(data)=={'box','tokens','noise'},'box source data map')
    text=raw.decode(); locales=json.JSONDecoder().raw_decode(text[text.index('const localeCatalog=')+len('const localeCatalog='):])[0]
    translated={}
    for lang,source_lang in [('en-US','en'),('es','es'),('pt-BR','pt'),('fr','fr'),('zh-Hans','zh')]:
        row=locales[source_lang]; translated[lang]={id:row['symbol_'+id] for id in SYMBOLS}
        translated[lang].update({k:row[k] for k in ['open_the_lid','close_the_lid','leave_here']})
    binaries={}; metadata={}
    for name in ['box','tokens']:
        binaries[name], metadata[name]=project_box_mesh(base64.b64decode(data[name],validate=True),name)
    metadata.update({'labels':translated,'defaultSymbols':['thought','distraction','money','stress']})
    return binaries,metadata

def project_personal_box(repo):
    text=read_pin(repo,'android/app/src/stillwater/assets/stillwater-light-box/index.html').decode()
    raw=text[text.index('const data=')+11:];assets,end=json.JSONDecoder().raw_decode(raw);guide=json.JSONDecoder().raw_decode(raw[raw.index('{',end):])[0]
    forms=guide['objects']['shapes'];need([f['id'] for f in forms]==['coin','card','stone','tag','cube','chat','list','wall','ember','night'],'exact original personal shape templates')
    coin=text[text.index('function makeCoin(){'):text.index('miniatures.personal=makeCoin();')]
    custom=text[text.index('function contour(spec){'):text.index('function motif(g,style,ink){')]
    helpers="const PI=Math.PI,TAU=2*PI,{sin,cos}=Math;const color=s=>s.match(/[a-f0-9]{2}/ig).map(c=>parseInt(c,16)/255);function geometry(v,n,f,name,rgb){return {positions:Array.from(v),normals:Array.from(n),indices:Array.from(f),name,rgb};}"
    source=helpers+coin+custom+'\n'+json.dumps(forms)+'.map(s=>({shape:s.id,model:s.id===\'coin\'?makeCoin():buildObject(s)}));'
    script="const vm=require('vm'),fs=require('fs');console.log(JSON.stringify(vm.runInNewContext(fs.readFileSync(0,'utf8'),{}, {timeout:10000})));"
    rows=json.loads(subprocess.check_output(['node','-e',script],input=source.encode(),timeout=20));buf=bytearray();groups=[]
    for row in rows:
        shape=row['shape'];model=row['model'];meshes=[];all_points=[]
        for part in model['parts']:
            pos=part['positions'];norm=part['normals'];idx=part['indices'];need(len(pos)==len(norm) and len(pos)%3==len(idx)%3==0,'personal shape topology')
            need(all(math.isfinite(v) for v in pos+norm) and all(0<=v<len(pos)//3 for v in idx),'personal exact vertices/indices')
            offsets=[]
            for data,fmt,count in [(pos,'f',len(pos)//3),(norm,'f',len(norm)//3),(idx,'H',len(idx))]:
                while len(buf)%4:buf.append(0)
                offsets.append({'offset':len(buf),'count':count});buf.extend(struct.pack('<'+fmt*len(data),*data))
            rgb=part['rgb'];metal='gold' in part['name'];meshes.append({'name':part['name'],'position':offsets[0],'normal':offsets[1],'color':None,'indices':offsets[2],'material':{'baseColorFactor':rgb+[1],'metallicFactor':0.95 if metal else 0.15,'roughnessFactor':0.22 if metal else 0.45}})
            all_points.extend(zip(pos[::3],pos[1::3],pos[2::3]))
        center=model['center'];extent=model['extent'];lowest=min(math.cos(.65)*(v[1]-center[1])+math.sin(.65)*(v[2]-center[2]) for v in all_points);rest=.498-.381*lowest/max(extent)
        groups.append({'id':shape,'center':center,'extent':extent,'rest':rest,'meshes':meshes})
    locales=json.JSONDecoder().raw_decode(text[text.index('const localeCatalog=')+len('const localeCatalog='):])[0]
    keys=['add_object','save_symbol','remove','reset','symbol_saved','design_loaded','max_objects','tray_full','personal_number','symbols_updated','surface','wood','marble','label','label_hint','symbol_color','choose_picture','picture','text_object','new_object','object_shape','text_on_object','use_label','duplicate','remove_picture','go_to_color','hex_label','saved_design','skin_0','skin_1','skin_2','skin_3','skin_4','skin_5']
    labels={dest:{k:locales[src][k] for k in keys if k in locales[src]} for dest,src in [('en-US','en'),('es','es'),('pt-BR','pt'),('fr','fr'),('zh-Hans','zh')]}
    noise=base64.b64decode(assets['noise'],validate=True);need(len(noise)==512*512*4,'exact source box finish field texture')
    # Synthetic-only tests of original private design importer, exercising v1
    # expectation insertion and source bounded text/image roles. No real saved
    # design files are read. Stub only UI and image decode; exact validation
    # and index migration execute from the reviewed source function.
    import_source=text[text.index("function validate(ok){"):text.index('function setupEditor(){')]
    png=lambda chunk,data:struct.pack('>I',len(data))+chunk+data+struct.pack('>I',__import__('zlib').crc32(chunk+data)&0xffffffff)
    tiny=b'\x89PNG\r\n\x1a\n'+png(b'IHDR',struct.pack('>IIBBBBB',1,1,8,6,0,0,0))+png(b'IDAT',__import__('zlib').compress(b'\x00\x48\x80\xc0\xff'))+png(b'IEND',b'')
    image='data:image/png;base64,'+base64.b64encode(tiny).decode()
    base=[{'id':k,'label':v,'color':None} for k,v in guide['symbols'].items()]
    paint={'title':'Synthetic fixture','shell':'#154862','metal':'#edb65d','inside':'#153c52','grain':'lapis','image':''}
    personal={'id':'personal','label':'Synthetic only','color':'#557799','shape':'night','inscription':'Synthetic','glyph':'✦','image':image}
    modern={'version':2,'paint':paint,'catalog':base+[personal],'chosen':[12,13]}
    legacy={'version':1,'paint':paint,'catalog':base[:12]+[{'id':'personal','label':'Synthetic legacy','color':None,'glyph':'✦'}],'chosen':[12]}
    invalid=json.loads(json.dumps(modern));invalid['chosen']=[13,13]
    invalid2=json.loads(json.dumps(modern));invalid2['catalog'][-1]['inscription']='bad\x01'
    future=json.loads(json.dumps(modern));future['catalog'][-1]['shape']='future-template'
    runner=r"""const vm=require('vm'),fs=require('fs');const q=JSON.parse(fs.readFileSync(0,'utf8'));const source=q.source+'\n(async()=>{const results=[];for(const design of samples){try{await importDesign(design);results.push({ids:catalog.map(x=>x.id),chosen:chosen.map(x=>catalog.indexOf(x)),shape:catalog.at(-1).shape||null})}catch(e){results.push(null)}}return results;})()';vm.runInNewContext(source,{samples:q.samples},{timeout:10000}).then(x=>console.log(JSON.stringify(x)));"""
    pre='const baseItems='+json.dumps(base)+';const legacyCount=12,trayCapacity=13,personalCapacity=12;let catalog=[],chosen=[],manualQueue=[];const thumbCache=new Map();const setPaint=()=>{}, discardStamps=()=>{}, setLid=()=>{}, objects=()=>{}, thumbnails=()=>{}, selectPanel=()=>{}, notify=()=>{}, tr=x=>x;async function decodeLocal(v){if(typeof v!=="string"||v.length>5000000||!/^data:image\/(webp|png);base64,[a-z0-9+/]+=*$/i.test(v))throw Error("invalid");return {image:v,picture:true};}\n'
    fixtures=[modern,legacy,invalid,invalid2,future]
    outputs=json.loads(subprocess.check_output(['node','-e',runner],input=json.dumps({'source':pre+import_source,'samples':fixtures}).encode(),timeout=20))
    need(outputs[0]['chosen']==[12,13] and outputs[1]['chosen']==[13] and outputs[1]['ids'][12]=='expectations' and outputs[2] is None and outputs[3] is None and outputs[4]['shape']=='future-template','exact original synthetic import contract')
    contract={'importSHA':sha(import_source.encode()),'fixtures':[{'input':json.dumps(x,ensure_ascii=False,separators=(',',':')),'expected':y} for x,y in zip(fixtures,outputs)]}
    return bytes(buf),noise,{'contract':contract,'noise':{'sha':sha(noise),'bytes':len(noise)},'groups':groups,'bufferBytes':len(buf),'bufferSha':sha(bytes(buf)),'templates':forms,'skins':guide['skins'],'suggestions':guide['objects']['suggestions'],'labels':labels,'legacyCount':12,'trayCapacity':13,'personalCapacity':12,'coinKernelSHA':sha(coin.encode()),'templateKernelSHA':sha(custom.encode())}

SYSTEMS = ['nerves','circulation','muscles-bones','organs-glands','combined']
SYSTEM_LABELS = ['Nerves · Blue','Circulation · Red','Muscles & bones · Orange','Organs & glands · Yellow','Combined · White']
BAR_CHINESE = {
 'arrive':['安定下来','从 Focus 10 开始。把注意力放在一只张开的手上。'],
 'point':['找到光点','想象掌心上方有一个白色光点。'],
 'line':['画一条线','让光轻轻向两个方向伸展。'],
 'form':['赋予深度','让光线变圆，直到感到一个圆柱形光体。'],
 'hold':['握住能量棒','将它拉近。感受它的温暖、重量或振动。'],
 'turn':['探索形状','缓慢转动能量棒。留意它的圆形两端和长度。'],
 'orange':['橙色','让能量棒充满橙光，再恢复白光。'],
 'yellow':['黄色','引入黄光。留意它的特质，再恢复白光。'],
 'green':['绿色','让能量棒发出绿光，然后恢复白光。'],
 'blue':['蓝色','选择鲜明的蓝光。让它重新化为白光。'],
 'red':['红色','探索清澈的红光，再将它恢复为白光。'],
 'switch':['切换光线','稳稳握住能量棒。将光调暗，然后以轻松的节奏重新点亮。'],
 'charge':['积聚能量','想象脉冲加快。让呼吸保持自己的节奏。'],
 'steady':['稳定白光','感受稳定的白光能量棒中流动的一股平滑电流。'],
 'release':['释放并观察','放开能量棒。稍稍后退，留意棒周围的光晕。'],
 'float':['随时可用','让它自由漂浮。记住需要时在哪里找到它。'],
}

def project_stillwater_modules(raw, anchor):
    # Execute only the exact source-pinned pure geometry/sample kernels.
    # No HTML, DOM, WebGL, network, filesystem functions, or user input.
    text=raw.decode()
    sysfn=text[text.index('function systemArt('):text.index('  return {lines,lights};\n}',text.index('function systemArt('))+len('  return {lines,lights};\n}')]
    ebfn=text[text.index('function createEnergyBar('):text.index('/* ENERGY_BAR_KERNEL_END */')]
    lesson=json.JSONDecoder().raw_decode(text[text.index('const ebOriginal=/* ENERGY_BAR_LESSON_BEGIN */')+len('const ebOriginal=/* ENERGY_BAR_LESSON_BEGIN */'):])[0]
    translations=json.JSONDecoder().raw_decode(text[text.index('const ebTranslations=')+len('const ebTranslations='):])[0]
    need(lesson['duration']==80 and len(lesson['cues'])==16,'energy bar source timeline')
    lex=text[text.index('const lex='):text.index('function t(s)',text.index('const lex='))]
    # 30 fps at source lesson time, both hands, all three poses and still/full.
    # The record layout is 27 native float32 components, exact input sample.
    driver= sysfn+'\n'+ebfn+'\n'+lex+"\n"+r"""
const input=JSON.parse(require('fs').readFileSync(0,'utf8'));
const lessons=createEnergyBar(input.lesson), systems={}, chunks=[], fields=['center','axis','up','forward','half','radius','color','power','live','accel','form','stretch','release','stream','cameraMix','t','index'];
let offset=0;const records={};
for(const name of ['seated','standing','supine']){
 const pose=input.poses[name];systems[name]={};
 for(const mode of input.systems)systems[name][mode]=systemArt(pose.points,pose.frame,mode);
 for(const hand of ['left','right'])for(const still of [false,true]){
  const chunk=Buffer.alloc(2401*27*4);let k=0;
  for(let frame=0;frame<=2400;frame++){
   const row=lessons.sample(frame/30,pose.points,pose.frame,hand,still);
   const values=fields.flatMap(x=>row[x]); if(values.length!==27||!values.every(Number.isFinite))throw new Error('invalid sample');
   values.forEach(v=>{chunk.writeFloatLE(v,k);k+=4;});
  }
  const id=name+':'+hand+':'+(still?'still':'motion');records[id]={offset,frames:2401,stride:108};offset+=chunk.length;chunks.push(chunk);
 }
}
const labels={};const phrases=input.phrases;
for(const lang of ['en','es','pt','fr'])labels[lang]=Object.fromEntries(phrases.map(x=>[x,lex[lang]?.[x]||x]));
const mesh=lessons.mesh();console.log(JSON.stringify({systems,labels,records,samples:Buffer.concat(chunks).toString('base64'), mesh:{pos:Array.from(mesh.pos),normal:Array.from(mesh.normal),indices:Array.from(mesh.faces)}}));
"""
    phrases=SYSTEM_LABELS+[anchor['poses']['seated']['points'][id]['label'] for id in anchor['poses']['seated']['points'] if id.startswith('chakra-')]
    obj=json.loads(subprocess.check_output(['node','-e',driver],input=json.dumps({'poses':anchor['poses'],'systems':SYSTEMS,'lesson':lesson,'phrases':phrases}).encode(),timeout=25))
    samples=base64.b64decode(obj['samples'],validate=True);need(len(samples)==12*2401*108 and len(obj['records'])==12,'energy bar sample count')
    need(set(obj['systems'])==set(GLB) and all(set(x)==set(SYSTEMS) for x in obj['systems'].values()),'body map set')
    bodies={f'Systems-{pose}-{mode}.json':(json.dumps(data,sort_keys=True,separators=(',',':'))+'\n').encode() for pose,modes in obj['systems'].items() for mode,data in modes.items()}
    labels={'en-US':obj['labels']['en'],'es':obj['labels']['es'],'pt-BR':obj['labels']['pt'],'fr':obj['labels']['fr'],
            'zh-Hans':dict(zip(phrases,['神经 · 蓝色','循环 · 红色','肌肉与骨骼 · 橙色','器官与腺体 · 黄色','综合 · 白色','根轮','脐轮','太阳神经丛轮','心轮','喉轮','眉心轮','顶轮']))}
    localized={'en-US':{c['id']:[c['title'],c['text']] for c in lesson['cues']}, 'es':translations['es'],'pt-BR':translations['pt'],'fr':translations['fr'],'zh-Hans':BAR_CHINESE}
    need(all(set(v)=={c['id'] for c in lesson['cues']} for v in localized.values()),'energy bar localized cue set')
    return bodies,samples,{'systems':{name:{'sha':sha(data),'bytes':len(data)} for name,data in bodies.items()},'labels':labels,
          'barSha':sha(samples),'barBytes':len(samples),'barRecords':obj['records'],'barLesson':lesson,'barCopy':localized,'barMesh':obj['mesh']}

def cues(raw, catalog):
    receipt=re.search(rb"reviewedPreparationCueReceiptSha = '([0-9a-f]{64})'",raw)[1].decode()
    groups=[json.loads(x) for x in re.findall(rb"r'''(.*?)'''",raw,re.S)]
    need(len(groups)==178,'source cue group count')
    index={}
    for group in groups:
        need(set(group)=={'assets','manifest','cues'} and len(group['assets'])==2,'cue group shape')
        for ident,digest,duration in group['assets']:
            need(ident not in index and re.fullmatch('asset-[0-9a-f]{64}',ident) and re.fullmatch('[0-9a-f]{64}',digest),'cue asset')
            last=0
            for c in group['cues']:
                need(set(c)=={'scene','phase','startMs','endMs'} and last<=c['startMs']<c['endMs']<=duration,'cue bounds')
                last=c['endMs']
            index[ident]={'assetId':ident,'assetSha':digest,'publicationManifestSha':group['manifest'],'durationMs':duration,'sourceCueReceiptSha':receipt,'cues':group['cues']}
    output=[]
    for row in catalog['recordings']:
        record=index.get(row['id']); need(record is not None,'missing cue identity')
        need((record['assetSha'],record['publicationManifestSha'],record['durationMs'])==(row['sha256'],row['manifestSHA256'],round(row['duration']*1000)), 'exact encoding mismatch')
        output.append(record)
    need(len(output)==60 and len({r['assetId'] for r in output})==60,'exact TV catalog shape')
    return output

def project_paths(repo):
    text=read_pin(repo,'android/app/src/stillwater/assets/stillwater-paths/index.html').decode()
    receipt=json.loads(read_pin(repo,'docs/third-party/stillwater-paths/runtime-receipt.json'))
    need(receipt['runtime_html_sha256']==sha(text.encode()),'Paths receipt runtime pin')
    raw=text[text.index('const data=')+11:]; data,n=json.JSONDecoder().raw_decode(raw)
    guide=json.JSONDecoder().raw_decode(raw[raw.index('{',n):])[0]
    noise=base64.b64decode(data['noise'],validate=True)
    need(len(noise)==512*512*4 and sha(noise)==receipt['noise_sha256'],'Paths field noise exact')
    need(set(guide['scenes'])==set(data['tiles'])=={'surf','beach','forest','meadow','cave','passage','falls','aurora'},'Paths scene identities')
    start=text.index('const renderSky=(()=>{'); end=text.index('})();',start)+5
    shader_sha=sha(text[start:end].encode())
    need(shader_sha=='b57f658598111c748e6636cecb132232ef02c5f44852337314ec80191600879e','Paths sky source kernel')
    # Preserve authoring contract for unsupported families, never stage tiles as substitutes.
    return noise,{'noise':{'sha':sha(noise),'bytes':len(noise)},'skyKernelSHA':shader_sha,'guide':guide,'unsupportedScenes':sorted(set(guide['scenes'])-{'aurora','cave','passage','falls','surf','beach','forest','meadow'})}

def falls_metal(source):
    # Mechanical shader adaptation of the two exact source programs to MSL.
    # Preserve all formulas, shading branches, field sampling, blend order, and
    # source vertices. Only ABI, GL->Metal clip Z, and language spelling differ.
    vertex=re.search(r'const vsrc=`(.*?)`;',source,re.S)[1]
    common=re.search(r'const common=`(.*?)`;',source,re.S)[1]
    backdrop=re.search(r'const backdrop=program\(quadVS,common\+`(.*?)`\);',source,re.S)[1]
    opaque=re.search(r'const opaque=program\(vsrc,common\+`(.*?)`\);',source,re.S)[1]
    def body(x): return x[x.index('void main(){')+len('void main(){'):x.rindex('}')]
    common=common[common.index(' const float kTau'):]
    common=common.replace('const float kTau','constant float kTau').replace('vec3 tone(float x){','vec3 tone(float x,constant FallsUniform& u){').replace('vec3 fog(){','vec3 fog(constant FallsUniform& u){')
    def lang(x):
        # Source matrix rotations are column-major in both GLSL and Metal.
        x=re.sub(r'\bmat2\(cos\((pitch|yaw)\),-sin\(\1\),sin\(\1\),cos\(\1\)\)',lambda m:f'float2x2(float2(cos({m[1]}),-sin({m[1]})),float2(sin({m[1]}),cos({m[1]})))',x)
        x=x.replace('mat2(c,s,-s,c)','float2x2(float2(c,s),float2(-s,c))')
        for a,b in [('vec2','float2'),('vec3','float3'),('vec4','float4'),('dFdx','dfdx'),('dFdy','dfdy'),('mod','glmod')]:x=re.sub(r'\b'+a+r'\b',b,x)
        x=x.replace('texture(texCloud,','field.sample(texSampler,')
        return x
    v=lang(body(vertex)).replace('gl_Position=','out.position=').replace('p=float3(q.xy,q.z+travel);base=tint;st=uv;kind=meta.x;light=meta.z;','out.p=float3(q.xy,q.z+travel);out.base=tint;out.st=uv;out.kind=meta.x;out.light=meta.z;')
    need('out.p=' in v,'falls vertex translation target')
    b=lang(body(backdrop)).replace('frag=','return ' ).replace('fog()','fog(u)')
    o=lang(body(opaque));o=o.replace('frag=','return ').replace(';return;',';').replace('fog()','fog(u)')
    o=o.replace('tone(.5)','tone(.5,u)').replace('tone(walk>.5?x:.5+p.x/6.0)','tone(walk>.5?x:.5+p.x/6.0,u)').replace('tone(u);','tone(uShade,u);').replace('float u=(p.x-fallX+waver)','float uShade=(p.x-fallX+waver)').replace('abs(u-.5)','abs(uShade-.5)')
    # GLSL local variable named u in water branch is distinct from uniform ABI.
    need('tone(uShade,u)' in o and 'frag=' not in o+b,'falls fragment translation target')
    head="""#include <metal_stdlib>
using namespace metal;
struct FallsUniform {float4 a,b,c,d,e;};
struct QuadOut{float4 position [[position]];float2 clip;};
struct FallsIn{packed_float3 a,tint;packed_float4 meta;packed_float2 uv;};
struct FallsOut{float4 position [[position]];float3 p,base;float2 st;float kind,light;};
constexpr sampler texSampler(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
float glmod(float x,float y){return x-y*floor(x/y);}
float3 glmod(float3 x,float y){return x-y*floor(x/y);}
vertex QuadOut fallsQuad(uint id [[vertex_id]]){float2 clip=float2((id<<1)&2,id&2)*2.-1.;return {float4(clip,0,1),clip};}
#define travel u.a.x
#define time u.a.y
#define aspect u.a.z
#define yaw u.a.w
#define pitch u.b.x
#define fov u.b.y
#define walk u.b.z
#define camH u.b.w
#define camX u.c.x
#define wrap u.c.y
#define prism u.c.z
#define amount u.c.w
#define crossing u.d.x
#define dye u.e.xyz
"""
    # Rename GLSL local variables when they collide with the explicit uniform reference.
    v=v.replace('float dz=glmod','float dz=glmod')
    result=head+lang(common)+'\nvertex FallsOut fallsVertex(uint id [[vertex_id]],device const FallsIn *verts [[buffer(0)]],constant FallsUniform& u [[buffer(1)]]){FallsOut out;float3 a=verts[id].a,tint=verts[id].tint;float4 meta=verts[id].meta;float2 uv=verts[id].uv;'+v+'\nout.position.z=(out.position.z+out.position.w)*.5;return out;}\n'
    result+='fragment float4 fallsBackdrop(QuadOut v [[stage_in]],constant FallsUniform& u [[buffer(0)]],texture2d<float> field [[texture(0)]]){float2 clip=v.clip;'+b+'}\n'
    result+='float sat(float x){return clamp(x,0.,1.); }\nfragment float4 fallsOpaque(FallsOut v [[stage_in]],constant FallsUniform& u [[buffer(0)]],texture2d<float> field [[texture(0)]]){float3 p=v.p,base=v.base;float2 st=v.st;float kind=v.kind,light=v.light;'+o+'}\n'
    # Macro uniform names must not shadow source locals. Source shader uses
    # only the renamed water branch u, and local shadowing of uniform time is absent.
    need('mat2(' not in result and 'texture(texCloud' not in result and 'gl_Position' not in result and 'frag=' not in result,'falls language translation residual')
    return result.encode()

def project_falls(repo):
    # Pure geometry builder from exact source runtime. Strip only WebGL upload
    # and culling tail; capture unchanged Float32Array layers in source order.
    raw=read_pin(repo,'android/app/src/stillwater/assets/stillwater-paths/index.html').decode()
    start=raw.index('const renderFalls=(()=>{');end=raw.index('// One coastal world',start)
    source=raw[start:end];need(sha(source.encode())=='560027cca9cfcc995d0c216004df077e86a2c554be6e179bf6c990342c3e5e6d','exact falls kernel')
    helpers=raw[raw.index('const PI=Math.PI'):raw.index('function binary(str)')]+raw[raw.index('function rng(seed)'):raw.index('// Column vectors')]
    build=source[source.index(' const trail='):source.index('   return layer.map(arr=>{')]+ '\n return layer.map(arr=>new Float32Array(arr));\n }\n'
    script="const vm=require('vm'),fs=require('fs');const input=JSON.parse(fs.readFileSync(0,'utf8'));const layers=vm.runInNewContext(input.source,{}, {timeout:30000});const result=[];for(let i=0;i<layers.length;i++){const a=layers[i];fs.writeFileSync(input.dir+'/'+i+'.bin',Buffer.from(a.buffer));result.push(a.length/12)};console.log(JSON.stringify(result));"
    files={};meta={}
    for name in ('cave','passage','falls'):
        with tempfile.TemporaryDirectory(prefix='ocf-source-falls-') as scratch:
            request={'dir':scratch,'source':helpers+build+'build('+json.dumps(name)+')'}
            counts=json.loads(subprocess.check_output(['node','-e',script],input=json.dumps(request).encode(),timeout=40))
            need(len(counts)==3 and all(isinstance(x,int) and 0<x<2_000_000 and x%3==0 for x in counts),'exact falls layer counts')
            layers=[]
            for i,count in enumerate(counts):
                data=(pathlib.Path(scratch)/f'{i}.bin').read_bytes();need(len(data)==count*48,'falls stride')
                need(all(math.isfinite(v[0]) for v in struct.iter_unpack('<f',data)),'falls finite source geometry')
                file=f'Paths-{name}-{i}.bin';files[file]=data;layers.append({'file':file,'sha':sha(data),'bytes':len(data),'vertices':count})
            meta[name]=layers
    # Actual GLSL shader bodies preserved for auditable Metal translation; not
    # staged as executable source until native renderer consumes them.
    shader=falls_metal(source);files['Paths-Falls.metal']=shader
    return files,{'sourceSHA':sha(source.encode()),'shader':{'sha':sha(shader),'bytes':len(shader)},'scenes':meta}

def sea_metal(source):
    shared=re.search(r'const shared=`(.*?)`;',source,re.S)[1]
    sky=re.search(r'const sky=program\(quadVS,shared\+`(.*?)`\);',source,re.S)[1]
    surface=re.search(r'const surface=program\(shared\+`(.*?)`,shared\+`(.*?)`\);',source,re.S)
    flora=re.search(r'const flora=program\(shared\+`(.*?)`,`(.*?)`\);',source,re.S)
    contact=re.search(r'const contact=program\(shared\+`(.*?)`,`(.*?)`\);',source,re.S)
    def args(text,name,declaration,call):
        # Scan balanced parentheses so nested source expressions remain intact.
        starts=list(re.finditer(r'\b'+name+r'\(',text))
        for match in reversed(starts):
            k=match.end();depth=1
            while depth:
                if text[k]=='(':depth+=1
                if text[k]==')':depth-=1
                k+=1
            definition=text[k:].lstrip().startswith('{')
            text=text[:k-1]+(declaration if definition else call)+text[k-1:]
        return text
    def lang(x):
        for n,a,b in [('aura',',constant SeaUniform& u',',u'),('projectPoint',',constant SeaUniform& u',',u'),('skyLight',',constant SeaUniform& u',',u'),('heavens',',constant SeaUniform& u,texture2d<float> noiseTex',',u,noiseTex'),('bird',',constant SeaUniform& u',',u'),('swell',',texture2d<float> noiseTex',',noiseTex'),('sand',',constant SeaUniform& u,texture2d<float> noiseTex',',u,noiseTex')]: x=args(x,n,a,b)
        for a,b in [('vec2','float2'),('vec3','float3'),('vec4','float4'),('atan','atan2')]:x=re.sub(r'\b'+a+r'\b',b,x)
        x=x.replace('texture(texField,','noiseTex.sample(texSampler,').replace('out float height','thread float& height').replace('out float comb','thread float& comb')
        return x
    shared=shared[shared.index('const vec3 zenith'):].replace('const vec3','constant vec3');shared=re.sub(r'vec4 at\(vec2 uv\)\{[^}]+\}','',shared)
    def split(x):
        i=x.index('void main(){');j=x.rindex('}');prefix=x[:i]
        prefix=re.sub(r'^\s*(?:layout\(location=\d+\)\s+)?(?:in|out)\s+\w+\s+\w+\s*;', '',prefix,flags=re.M)
        return lang(prefix),lang(x[i+len('void main(){'):j])
    header="""#include <metal_stdlib>
using namespace metal;
struct SeaUniform {float4 a,b,c,d,e,f,g,h;};
struct SeaQuad{float4 position [[position]];float2 clip;};
struct SeaSurface{float4 position [[position]];float3 point;float4 info;float3 detail;};
struct SeaFloraIn{packed_float3 position,albedo;float wind;};
struct SeaFlora{float4 position [[position]];float3 paint;};
struct SeaContactIn{packed_float2 p;packed_float3 patchUV;};
struct SeaContact{float4 position [[position]];float3 falloff;};
constexpr sampler texSampler(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
#define eye u.a.xyz
#define front u.b.xyz
#define rightDir u.c.xyz
#define upDir u.d.xyz
#define sunDir u.e.xyz
#define tint u.f.xyz
#define halfView u.g.xy
#define clock u.g.z
#define energy u.g.w
#define at(uv) noiseTex.sample(texSampler,(uv),level(0.0))
vertex SeaQuad seaQuad(uint id [[vertex_id]]){float2 clip=float2((id<<1)&2,id&2)*2.-1.;return {float4(clip,0,1),clip};}
"""
    result=header+lang(shared)+'\n'
    q,b=split(sky);result+=q+'\nfragment float4 seaSky(SeaQuad v [[stage_in]],constant SeaUniform& u [[buffer(0)]],texture2d<float> noiseTex [[texture(0)]]){float2 clip=v.clip;'+b.replace('frag=','return ')+'}\n'
    q,b=split(surface[1]);b=b.replace('point=','out.point=').replace('info=','out.info=').replace('detail=','out.detail=').replace('gl_Position=projectPoint(point,u)','out.position=projectPoint(out.point,u)');result+=q+'\nvertex SeaSurface seaSurfaceVertex(uint id [[vertex_id]],device const packed_float2 *coords [[buffer(0)]],constant SeaUniform& u [[buffer(1)]],texture2d<float> noiseTex [[texture(0)]]){SeaSurface out;float2 coord=coords[id];'+b+'out.position.z=(out.position.z+out.position.w)*.5;return out;}\n'
    q,b=split(surface[2]);result+=q+'\nfragment float4 seaSurfaceFragment(SeaSurface v [[stage_in]],constant SeaUniform& u [[buffer(0)]],texture2d<float> noiseTex [[texture(0)]]){float3 point=v.point;float4 info=v.info;float3 detail=v.detail;'+b.replace('frag=','return ')+'}\n'
    q,b=split(flora[1]);b=b.replace('paint=','out.paint=').replace('gl_Position=','out.position=');result+=q+'\nvertex SeaFlora seaFloraVertex(uint id [[vertex_id]],device const SeaFloraIn *verts [[buffer(0)]],constant SeaUniform& u [[buffer(1)]]){SeaFlora out;float3 position=verts[id].position,albedo=verts[id].albedo;float wind=verts[id].wind;'+b+'out.position.z=(out.position.z+out.position.w)*.5;return out;}\n'
    q,b=split(flora[2]);result+=q+'\nfragment float4 seaFloraFragment(SeaFlora v [[stage_in]]){float3 paint=v.paint;'+b.replace('frag=','return ')+'}\n'
    q,b=split(contact[1]);b=b.replace('gl_Position=','out.position=').replace('falloff=','out.falloff=').replace('falloff.z','out.falloff.z');result+=q+'\nvertex SeaContact seaContactVertex(uint id [[vertex_id]],device const SeaContactIn *verts [[buffer(0)]],constant SeaUniform& u [[buffer(1)]],texture2d<float> noiseTex [[texture(0)]]){SeaContact out;float2 p=verts[id].p;float3 patchUV=verts[id].patchUV;'+b+'out.position.z=(out.position.z+out.position.w)*.5;return out;}\n'
    q,b=split(contact[2]);result+=q+'\nfragment float4 seaContactFragment(SeaContact v [[stage_in]]){float3 falloff=v.falloff;'+b.replace('frag=','return ')+'}\n'
    need(all(x not in result for x in ('gl_Position','frag=','texture(texField','layout(location','out float','in vec')),'sea translation residual')
    return result.encode()

def project_sea(repo):
    raw=read_pin(repo,'android/app/src/stillwater/assets/stillwater-paths/index.html').decode();source=raw[raw.index('const renderSea=(()=>{'):raw.index('// Two repeating')]
    need(sha(source.encode())=='7d2c8b30c096b25f470cb7db1d3662568105c8e5bafe76d0f9320333c6b90971','exact coastal kernel')
    helpers=raw[raw.index('const PI=Math.PI'):raw.index('function binary(str)')]+raw[raw.index('function rng(seed)'):raw.index('// Column vectors')]
    builder=source[source.index('  function buildCoast(index){'):source.index('    const shadeVAO=')]
    builder=helpers+'\nconst segmentLength=21;function sqJS(x){return x*x;}\n'+builder+'return {flora:new Float32Array(out),shade:new Float32Array(blobs),distant};}\n'
    # Portable non-networked runtime wrapper, exact original byte buffers and
    # segment index. Base64 only transports typed arrays to native host.
    b64="""const chars='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
function base64(f){const a=new Uint8Array(f.buffer,f.byteOffset,f.byteLength),o=[];for(let i=0;i<a.length;i+=3){const n=(a[i]<<16)|((a[i+1]||0)<<8)|(a[i+2]||0);o.push(chars[(n>>>18)&63]+chars[(n>>>12)&63]+(i+1<a.length?chars[(n>>>6)&63]:'=')+(i+2<a.length?chars[n&63]:'='));}return o.join('');}
function coast(index){if(!Number.isInteger(index)||index< -1||index>1000)throw Error('coast segment bounds');const s=buildCoast(index);return JSON.stringify({flora:base64(s.flora),shade:base64(s.shade),distant:s.distant,count:s.flora.length/7,patches:s.shade.length/5});}
"""
    script=(builder+b64).encode();shader=sea_metal(source)
    # Exact authored grid topology, same loop and Float32/UInt16 ABI.
    nx,nz=170,188;uv=[];indices=[]
    for y in range(nz+1):
        for x in range(nx+1):
            uv.extend((x*2/nx-1,y/nz))
            if x<nx and y<nz:
                i=y*(nx+1)+x;indices.extend((i,i+1,i+nx+1,i+1,i+nx+2,i+nx+1))
    files={'Paths-Sea.metal':shader,'Paths-Coast.js':script,'Paths-SeaGrid.bin':struct.pack('<'+'f'*len(uv),*uv),'Paths-SeaIndex.bin':struct.pack('<'+'H'*len(indices),*indices)}
    # Verify actual original source seed generation at beginning/revisit and
    # late world index without building hundreds of groups or invoking WebGL.
    probe="const vm=require('vm'),fs=require('fs');const q=JSON.parse(fs.readFileSync(0,'utf8'));const result=vm.runInNewContext(q.source+'\\n['+q.groups.map(i=>'coast('+i+')').join(',')+']',{}, {timeout:20000});console.log(JSON.stringify(result));"
    values=json.loads(subprocess.check_output(['node','-e',probe],input=json.dumps({'source':script.decode(),'groups':[-1,0,137,0]}).encode(),timeout=30))
    snapshots={}
    for index,value in zip([-1,0,137,0],values):
        row=json.loads(value);flora=base64.b64decode(row['flora'],validate=True);shade=base64.b64decode(row['shade'],validate=True)
        need(len(flora)==row['count']*28 and len(shade)==row['patches']*20 and 0<row['distant']<=row['count'] and row['count']%3==row['patches']%3==0,'coast exact segment geometry')
        proof={'count':row['count'],'patches':row['patches'],'distant':row['distant'],'floraSHA':sha(flora),'shadeSHA':sha(shade)}
        need(str(index) not in snapshots or snapshots[str(index)]==proof,'coast seed revisit determinism');snapshots[str(index)]=proof
    meta={'sourceSHA':sha(source.encode()),'files':{k:{'sha':sha(v),'bytes':len(v)} for k,v in files.items()},'vertices':len(uv)//2,'indices':len(indices),'samples':snapshots}
    return files,meta

def woods_metal(source):
    atmosphere=re.search(r'const atmosphere=`(.*?)`;',source,re.S)[1]
    horizon=re.search(r'horizon=program\(quadVS,atmosphere\+`(.*?)`\);',source,re.S)[1]
    surface=re.search(r'surface=program\(atmosphere\+`(.*?)`,atmosphere\+`(.*?)`\);',source,re.S)
    motes=re.search(r'motes=program\(atmosphere\+`(.*?)`,atmosphere\+`(.*?)`\);',source,re.S)
    glow=re.search(r'glow=program\(quadVS,atmosphere\+`(.*?)`\);',source,re.S)[1]
    def args(text,name,declaration,call):
        for match in reversed(list(re.finditer(r'\b'+name+r'\(',text))):
            k=match.end();depth=1
            while depth:
                if text[k]=='(':depth+=1
                if text[k]==')':depth-=1
                k+=1
            definition=text[k:].lstrip().startswith('{');text=text[:k-1]+(declaration if definition else call)+text[k-1:]
        return text
    def lang(x):
        x=x.replace('sun()','sun(u)').replace('vec3 sun(u){','vec3 sun(constant WoodsUniform& u){')
        for n,a,b in [('viewRay',',constant WoodsUniform& u',',u'),('hue',',constant WoodsUniform& u',',u'),('mist',',constant WoodsUniform& u',',u'),('ridge',',texture2d<float> noiseTex',',noiseTex')]:x=args(x,n,a,b)
        x=re.sub(r'\bmat2\(([^,]+),([^,]+),([^,]+),([^\)]+)\)',r'float2x2(float2(\1,\2),float2(\3,\4))',x)
        for a,b in [('vec2','float2'),('vec3','float3'),('vec4','float4'),('atan','atan2'),('mod','glmod')]:x=re.sub(r'\b'+a+r'\b',b,x)
        x=x.replace('texture(texNoise,','noiseTex.sample(texSampler,').replace('texture(texPlant,(tile+uv)*.25,-.42)','plantTex.sample(texSampler,(tile+uv)*.25,bias(-.42))').replace('discard;','discard_fragment();')
        return x
    def split(x):
        i=x.index('void main(){');j=x.rindex('}');prefix=x[:i]
        prefix=re.sub(r'(?:layout\(location=\d+\)\s+)?\b(?:in|out|uniform)\s+\w+\s+[^;]+;', '',prefix)
        return lang(prefix),lang(x[i+len('void main(){'):j])
    header="""#include <metal_stdlib>
using namespace metal;
struct WoodsUniform {float4 a,b,c,d,e;};
struct WoodsQuad {float4 position [[position]];float2 clip;};
struct WoodsIn {packed_float3 point,info;packed_float2 paint;};
struct WoodsOut {float4 position [[position]];float3 coords,infoOut,shade,ray;float fade;};
struct WoodsMote {float4 position [[position]];float size [[point_size]];float amount;};
constexpr sampler texSampler(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
float glmod(float x,float y){return x-y*floor(x/y);}
#define field u.a.x
#define clock u.a.y
#define aspect u.a.z
#define focus u.a.w
#define energy u.b.x
#define alphaCut u.b.y
#define offset u.b.z
#define range u.b.w
#define eye u.c.xyz
#define tint u.d.xyz
#define pixels u.d.w
#define head u.e
vertex WoodsQuad woodsQuad(uint id [[vertex_id]]){float2 clip=float2((id<<1)&2,id&2)*2.-1.;return {float4(clip,0,1),clip};}
"""
    a=atmosphere[atmosphere.index('    vec3 viewRay'):];result=header+lang(a)+'\n'
    q,b=split(horizon);result+=q+'\nfragment float4 woodsHorizon(WoodsQuad v [[stage_in]],constant WoodsUniform& u [[buffer(0)]],texture2d<float> noiseTex [[texture(0)]]){float2 clip=v.clip;'+b.replace('frag=','return ')+'}\n'
    q,b=split(surface[1]);b=b.replace('coords=','out.coords=').replace('infoOut=','out.infoOut=').replace('shade=','out.shade=').replace('ray=','out.ray=').replace('fade=','out.fade=').replace('gl_Position=','out.position=');result+=q+'\nvertex WoodsOut woodsSurfaceVertex(uint id [[vertex_id]],device const WoodsIn *verts [[buffer(0)]],constant WoodsUniform& u [[buffer(1)]]){WoodsOut out;float3 point=verts[id].point,info=verts[id].info;float2 paint=verts[id].paint;'+b+'out.position.z=(out.position.z+out.position.w)*.5;return out;}\n'
    q,b=split(surface[2]);result+=q+'\nfragment float4 woodsSurfaceFragment(WoodsOut v [[stage_in]],constant WoodsUniform& u [[buffer(0)]],texture2d<float> noiseTex [[texture(0)]],texture2d<float> plantTex [[texture(1)]]){float3 coords=v.coords,infoOut=v.infoOut,shade=v.shade,ray=v.ray;float fade=v.fade;'+b.replace('frag=','return ')+'}\n'
    q,b=split(motes[1]);b=b.replace('gl_VertexID','id').replace('amount=','out.amount=').replace('gl_Position=','out.position=').replace('gl_PointSize=','out.size=');result+=q+'\nvertex WoodsMote woodsMoteVertex(uint id [[vertex_id]],constant WoodsUniform& u [[buffer(1)]]){WoodsMote out;'+b+'out.position.z=(out.position.z+out.position.w)*.5;return out;}\n'
    q,b=split(motes[2]);result+=q+'\nfragment float4 woodsMoteFragment(WoodsMote v [[stage_in]],float2 pointCoord [[point_coord]],constant WoodsUniform& u [[buffer(0)]]){float amount=v.amount;'+b.replace('gl_PointCoord','pointCoord').replace('frag=','return ')+'}\n'
    q,b=split(glow);result+=q+'\nfragment float4 woodsGlow(WoodsQuad v [[stage_in]],constant WoodsUniform& u [[buffer(0)]],texture2d<float> noiseTex [[texture(0)]]){float2 clip=v.clip;'+b.replace('frag=','return ')+'}\n'
    need(all(x not in result for x in ('gl_Position','gl_PointSize','gl_VertexID','gl_PointCoord','frag=','texture(texNoise','texture(texPlant','layout(location','uniform float','mat2(','out float4 frag')),'woods shader residual')
    return result.encode()

def project_woods(repo):
    raw=read_pin(repo,'android/app/src/stillwater/assets/stillwater-paths/index.html').decode();source=raw[raw.index('const renderWoods = (() => {'):raw.index('// An alpine lake')]
    need(sha(source.encode())=='a1d59a131ebb6b34b6c1bc29d74915f6a440ad1a8598f80b1f5a67ad6d4ea4b0','exact woods kernel')
    helpers=raw[raw.index('const PI=Math.PI'):raw.index('function binary(str)')]+raw[raw.index('function rng(seed)'):raw.index('// Column vectors')]
    atlas=source[source.index('    const random=rng(25055);'):source.index('    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);')]
    capture="const calls=[];const ctx={};for(const n of ['beginPath','ellipse','fill','stroke','moveTo','lineTo','quadraticCurveTo','save','restore','translate','scale','rect','clip'])ctx[n]=(...a)=>calls.push([n,...a]);for(const n of ['fillStyle','strokeStyle','lineWidth'])Object.defineProperty(ctx,n,{set:v=>calls.push([n,v])});"
    script="const fs=require('fs'),vm=require('vm');const input=JSON.parse(fs.readFileSync(0,'utf8'));console.log(JSON.stringify(vm.runInNewContext(input.source,{}, {timeout:20000})));"
    calls=json.loads(subprocess.check_output(['node','-e',script],input=json.dumps({'source':helpers+capture+'const n=384;'+atlas+'calls;'}).encode(),timeout=30))
    need(len(calls)>10000 and len(calls)<300000,'authored atlas operation count')
    atlasData=(json.dumps(calls,separators=(',',':'))+'\n').encode()
    geometry=source[source.index('  function center(z)'):source.index('      const vao=gl.createVertexArray();',source.index('  function bake(field)'))]+ '\nreturn {bytes,offsets,range:[field?123:67,45,18][i],near:[20,12,4][i]};});}\n'
    prep=helpers+'\nconst length=192,wave=TAU/length,section=4;'+geometry
    capture="const vm=require('vm'),fs=require('fs');const q=JSON.parse(fs.readFileSync(0,'utf8'));const batch=vm.runInNewContext(q.source,{}, {timeout:30000});const result=[];for(let i=0;i<batch.length;i++){const b=batch[i];fs.writeFileSync(q.dir+'/'+i+'.bin',Buffer.from(b.bytes.buffer));result.push({offsets:b.offsets,range:b.range,near:b.near})};console.log(JSON.stringify(result));"
    files={'Paths-Woods.metal':woods_metal(source),'Paths-WoodsAtlas.json':atlasData};meta={}
    for name,field in [('forest',False),('meadow',True)]:
        with tempfile.TemporaryDirectory(prefix='ocf-source-woods-') as scratch:
            req={'dir':scratch,'source':prep+'bake('+str(field).lower()+')'}
            rows=json.loads(subprocess.check_output(['node','-e',capture],input=json.dumps(req).encode(),timeout=40))
            need(len(rows)==3,'woods source layers');layers=[]
            for i,row in enumerate(rows):
                data=(pathlib.Path(scratch)/f'{i}.bin').read_bytes();count=row['offsets'][-1]
                need(0<count<5_000_000 and count%3==0 and len(data)==count*32 and len(row['offsets'])==49 and row['offsets']==sorted(row['offsets']),'woods exact 192m section geometry')
                need(all(math.isfinite(v[0]) for v in struct.iter_unpack('<f',data)),'woods finite source geometry')
                f=f'Paths-{name}-{i}.bin';files[f]=data;layers.append({'file':f,'sha':sha(data),'bytes':len(data),'vertices':count,**row})
            meta[name]=layers
    return files,{'sourceSHA':sha(source.encode()),'shader':{'sha':sha(files['Paths-Woods.metal']),'bytes':len(files['Paths-Woods.metal'])},'atlas':{'sha':sha(atlasData),'bytes':len(atlasData),'operations':len(calls)},'scenes':meta}

COSMOS_SEEDS={'stars':7331,'nebula':3017,'lightTunnel':9135}
def project_cosmos(repo,dart=None):
    # Execute only the original exact seeded geometry constructors from the
    # approved Dart runtime using the already installed pinned SDK. No packages,
    # private design source, Flutter UI, network, or alternative PRNG.
    dart=dart or os.getenv('OCF_GUIDED_DART') or shutil.which('dart') or str(pathlib.Path.home()/'.local/opt/ocf-m1/flutter-3.50.1/bin/cache/dart-sdk/bin/dart')
    version=subprocess.check_output([dart,'--version'],stderr=subprocess.STDOUT).decode()
    need(version.startswith('Dart SDK version: 3.14.0 (stable)'),'exact Dart SDK for seeded geometry')
    raw=read_pin(repo,'lib/cosmic_art.dart').decode()
    source=raw[raw.index('class _Dust {'):raw.index('// Share a normalized tapered flare')]
    colors=raw[raw.index('const _ice ='):raw.index('/// Original procedurally rendered color fields')]
    script="""import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:convert';
class Color {const Color(this.argb);final int argb;static Color? lerp(Color a,Color b,double t)=>throw UnsupportedError('Only exact base colors are projected');}
class Colors {static const white=Color(0xffffffff);}
"""+colors+source+"""
void main(){for(final seed in [7331,3017,9135]){final f=_Field(seed);print(jsonEncode({'seed':seed,'dust':f.dust.map((d)=>{'points':d.points,'size':d.size,'argb':d.color.argb}).toList(),'stars':f.stars.map((s)=>{'x':s.x,'y':s.y,'initial':s.initial,'rate':s.rate,'intensity':s.intensity,'argb':s.hue.argb}).toList()}));}}
"""
    with tempfile.TemporaryDirectory(prefix='ocf-source-cosmos-') as scratch:
        script_file=pathlib.Path(scratch)/'projection.dart';script_file.write_text(script)
        out=subprocess.check_output([dart,str(script_file)],cwd=scratch,timeout=30).decode().splitlines()
    fields={json.loads(x)['seed']:json.loads(x) for x in out}
    need(set(fields)==set(COSMOS_SEEDS.values()),'cosmic field seeds')
    files={};meta={}
    for name,seed in COSMOS_SEEDS.items():
        plate=read_pin(repo,f'assets/labs/cosmos/{name}.webp');need(plate[:4]==b'RIFF' and plate[8:12]==b'WEBP','approved cosmos plate')
        field=fields[seed];need([len(d['points']) for d in field['dust']]==[2660,880,440] and len(field['stars'])==385,'exact seeded cosmic geometry counts')
        # Fixed small typed binary layout, not megabytes of JSON per frame.
        b=struct.pack('<I',seed)
        for d in field['dust']:
            b+=struct.pack('<IfI',len(d['points'])//2,d['size'],d['argb'])+struct.pack('<'+'f'*len(d['points']),*d['points'])
        b+=struct.pack('<I',len(field['stars']))
        for z in field['stars']: b+=struct.pack('<5dI',*(z[k] for k in ('x','y','initial','rate','intensity')),z['argb'])
        p=f'Cosmos-{name}.webp';g=f'Cosmos-{name}.bin';files[p]=plate;files[g]=b
        meta[name]={'seed':seed,'plate':{'sha':sha(plate),'bytes':len(plate)},'geometry':{'sha':sha(b),'bytes':len(b)}}
    return files,meta

def project_paths_copy(repo,dart=None):
    dart=dart or os.getenv('OCF_GUIDED_DART') or shutil.which('dart') or str(pathlib.Path.home()/'.local/opt/ocf-m1/flutter-3.50.1/bin/cache/dart-sdk/bin/dart')
    raw=read_pin(repo,'lib/paths_copy.dart').decode();table=raw[raw.index('typedef _Words'):raw.index('String pathsCopy(')]
    script="import 'dart:convert';\n"+table+"\nvoid main(){print(jsonEncode(pathsWords.map((key,w)=>MapEntry(key,[w.$1,w.$2,w.$3,w.$4,w.$5]))));}"
    with tempfile.TemporaryDirectory(prefix='ocf-source-paths-copy-') as scratch:
        f=pathlib.Path(scratch)/'project.dart';f.write_text(script);words=json.loads(subprocess.check_output([dart,str(f)],cwd=scratch,timeout=30))
    need(all(len(v)==5 and all(isinstance(x,str) and x for x in v) for v in words.values()),'complete five locale source copy')
    return words

def project_relaxation_ring(repo,dart=None):
    def source(commit,path,expected):
        data=subprocess.check_output(['git','-C',str(repo),'show',commit+':'+path]);need(sha(data)==expected,'restored original ring source pin');return data
    restored=source(RING_SOURCE,'lib/preparation_art.dart','fa74ada5aa466278e5b5b0506fb41cf0af44aa128f35adb2cc19585bfd2c695e').decode()
    original_painter_sha='678eef2d1d277220c07d2661ca8a78e1ad2a6fc0d6fa6f1ee31458134c1e107e'
    clock=source(RING_SOURCE,'lib/guided_playback.dart','5e641cbe181a97cb2960235b382be198b4251f19bba0e0bc0932682e34c71237').decode()
    need("ValueKey(('guided-prep-$slot', cue!.startFrame))" in clock,'actual per-cue clock reanchor')
    def unwind(s):return s[s.index('  void unwind('):s.index('  /// Concentric sound fronts',s.index('  void unwind('))]
    # Original pre-.30 and local recovered commit objects are not reachable on
    # the remote. This exact source-only function fixture was verified against
    # the local original commit before staging. No media or private design.
    fixture=base64.b64decode((repo/'tvos/product/Tests/Guided/fixtures/original-relaxation-unwind.dart.b64').read_bytes().replace(b'\n',b''),validate=True)
    need(sha(fixture)=='d86f689fc4de9a53339c3ba014ffab300a9d888f9b18c2d4639eebc4463dc993','verified original source function fixture')
    a,b=fixture.decode(),unwind(restored)
    if subprocess.run(['git','-C',str(repo),'cat-file','-e',ORIGINAL_RING_SOURCE+':lib/preparation_art.dart'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode==0:
        historical=source(ORIGINAL_RING_SOURCE,'lib/preparation_art.dart',original_painter_sha).decode();need(unwind(historical)==a,'original fixture matches locally available exact source')
    motion_start='    // First draw the far arcs behind the body'
    need(a[a.index(motion_start):]==b[b.index(motion_start):],'exact original ring arc/waves/sparks unchanged')
    original_motion_sha=sha(a[a.index(motion_start):].encode())
    settle_sha=sha(restored[restored.index('  void settle(double ease)'):restored.index('  /// Original Labs ring visual')].encode())
    resonate_sha=sha(restored[restored.index('  void resonate()'):restored.index('  /// A portal recedes')].encode())
    threshold_sha=sha(restored[restored.index('  void threshold('):].encode())
    need((settle_sha,resonate_sha,threshold_sha)==('c0a50f1b3a316a4e49a77b6377c5817502cea35bd688eb29d3d35d7a7f2117c9','f6814fbe20a6cd8b3782250dce4e7cb6070d7cb95231b93b2b1744fec20fc4d5','8e6126acbf221026d41f09b080519c5fc645fa2c9116dd3462e406e3110f24df'),'previously verified original preparation method digests unchanged')
    need(a[a.index('    final reach ='):a.index(motion_start)]==b[b.index('    final reach ='):b.index('    if (depth == null)')],'exact original full-body enclosure unchanged')
    depths={k:float(v) for k,v in re.findall(r"'(relax-[^']+)' => (\d+\.0),",b)}
    need(depths=={'relax-face':70,'relax-jaw-neck':138,'relax-shoulders':190,'relax-arms':363,'relax-chest':238,'relax-abdomen-back':368,'relax-hips-thighs':565,'relax-lower-legs-feet':839},'exact recovered depth grouping')
    need("_ => null" in b and 'if (depth == null)' in b,'neutral whole-body overview')
    plate=source(RING_SOURCE,'assets/labs/poses/supine.webp',PINS['assets/labs/poses/supine.webp'])
    need(plate==read_pin(repo,'assets/labs/poses/supine.webp'),'exact restored supine runtime plate')
    # Run the actual verified restored and original unwind methods against a
    # private trace canvas (no Flutter/GPU or alternate drawing). Exact motions
    # can be compared with target-native geometry tests without guessing art.
    dart=dart or os.getenv('OCF_GUIDED_DART') or shutil.which('dart') or str(pathlib.Path.home()/'.local/opt/ocf-m1/flutter-3.50.1/bin/cache/dart-sdk/bin/dart')
    swell=restored[restored.index('  double get swell {'):restored.index('  void glow(')]
    ease=restored[restored.index('double _ease(double fraction)'):restored.index('Paint _line(')]
    stubs="""import 'dart:math' as math;
import 'dart:convert';
class Offset {const Offset(this.dx,this.dy);final double dx,dy;}
class Size {const Size(this.width,this.height);final double width,height;double get longestSide=>math.max(width,height);}
class Rect {const Rect.fromCenter({required this.center,required this.width,required this.height});final Offset center;final double width,height;}
class Color {const Color(this.name);final String name;}
const _aqua=Color('aqua'),_mint=Color('mint'),_navy=Color('navy'),_ivory=Color('ivory'),_honey=Color('honey');
List<Object> _line(Color c,double alpha,double width)=>[c.name,alpha,width];
double lerpDouble(double a,double b,double t)=>a+(b-a)*t;
class Canvas {final trace=<List<Object>>[];void save(){}void restore(){}void rotate(double n){}void scale(double n){}void translate(double x,double y){}
void drawOval(Rect r,List<Object> ink)=>trace.add(['oval',r.center.dx,r.center.dy,r.width,r.height,...ink]);
void drawArc(Rect r,double start,double sweep,bool center,List<Object> ink)=>trace.add(['arc',r.center.dx,r.center.dy,r.width,r.height,start,sweep,...ink]);}
class Rest{const Rest();void draw(Canvas c)=>c.trace.add(['body']);Offset at(int i)=>const Offset(-1,230);}
const _resting=Rest();
"""
    def stage(name,method):
        return f'class {name} {{ {name}(this.t);final double t;final c=Canvas();final size=const Size(1777.7777777777778,1000);'+swell+"void glow(Offset at,double r,Color color,double intensity,{double aspect=1})=>c.trace.add(['glow',at.dx,at.dy,r,color.name,intensity,aspect]);void spark(Offset at,double r,Color color,double opacity)=>c.trace.add(['spark',at.dx,at.dy,r,color.name,opacity]);"+method.replace('ui.lerpDouble','lerpDouble')+'}\n'
    script=stubs+ease+stage('Restored',b)+stage('Original',a)+"""
void main(){final depths={'relax-face':70.0,'relax-jaw-neck':138.0,'relax-shoulders':190.0,'relax-arms':363.0,'relax-chest':238.0,'relax-abdomen-back':368.0,'relax-hips-thighs':565.0,'relax-lower-legs-feet':839.0};final landmarks=[47.0,120.0,192.0,257.0,329.0,386.0,464.0,560.0,719.0,862.0,958.0];for(final t in [0.0,1.0,4.5,10.8]){for(final e in depths.entries){final i=landmarks.indexWhere((v)=>v>=e.value)-1;final progress=(i+(e.value-landmarks[i])/(landmarks[i+1]-landmarks[i]))/(landmarks.length-1);final orig=Original(t);orig.unwind(progress);final restored=Restored(t);restored.unwind(.5,recordingPhase:e.key);print(jsonEncode({'phase':e.key,'time':t,'original':orig.c.trace,'restored':restored.c.trace}));}final overview=Restored(t);overview.unwind(.5,recordingPhase:'relax-overview');print(jsonEncode({'phase':'relax-overview','time':t,'restored':overview.c.trace}));}}
"""
    with tempfile.TemporaryDirectory(prefix='ocf-source-ring-') as scratch:
        file=pathlib.Path(scratch)/'trace.dart';file.write_text(script);rows=[json.loads(x) for x in subprocess.check_output([dart,str(file)],cwd=scratch,timeout=30).decode().splitlines()]
    trace=[]
    for row in rows:
        a=row.get('original');b=row['restored']
        if a is not None:
            need(len(a)==len(b),'original exact ring trace length')
            for x,y in zip(a,b):
                need(len(x)==len(y) and all(abs(i-j)<1e-7 if isinstance(i,(int,float)) and isinstance(j,(int,float)) else i==j for i,j in zip(x,y)),'original exact ring trace geometry')
        arcs=[x for x in b if x[0]=='arc'];ovals=[x for x in b if x[0]=='oval'];sparks=[x for x in b if x[0]=='spark']
        need(len(ovals)==3 and len(arcs)==(0 if row['phase']=='relax-overview' else 10),'actual original arc grouping')
        trace.append({'phase':row['phase'],'time':row['time'],'reach':ovals[0][3]/2,'waveHeights':[x[4] for x in arcs[:5]],'waveDepths':[x[2] for x in arcs[:5]],'spiralSparks':len(sparks)})
    need(len(trace)==36,'complete original ring trace matrix')
    meta={'trace':trace,'settleSHA':settle_sha,'resonateSHA':resonate_sha,'thresholdSHA':threshold_sha,'source':RING_SOURCE,'recoveredSource':RECOVERED_RING_SOURCE,'original':ORIGINAL_RING_SOURCE,'originalFixtureSHA':sha(fixture),'painterSHA':sha(restored.encode()),'originalPainterSHA':original_painter_sha,'clockSHA':sha(clock.encode()),'originalMotionSHA':original_motion_sha,'depths':depths,'plate':{'sha':sha(plate),'bytes':len(plate)}}
    return plate,meta

def project(repo, output, dart=None):
    need(not output.exists(),'refuse existing output')
    raw=read_pin(repo, next(iter(PINS)))
    assets=json.loads(re.search(rb'<script id="assets" type="application/json">(.*?)</script>',raw,re.S)[1])
    need(set(assets)==set(GLB),'pose asset set')
    anchor=json.loads(read_pin(repo,'docs/third-party/stillwater/anchors.json'))
    cat=(repo/'tvos/product/Resources/Recordings.json').read_bytes(); need(sha(cat)==CATALOG_SHA,'catalog pin')
    cue=cues(read_pin(repo,'lib/reviewed_preparation_cues.dart'),json.loads(cat))
    # Read the second reviewed source as a provenance gate; ordinary Dart
    # prioritizes exact preparation records whenever present, as all 60 are.
    read_pin(repo,'lib/visual_recording_cues.dart')
    payloads={}; meta={}
    for pose, data in assets.items():
        a=anchor['poses'][pose]; need(len(a['points'])==63,'anchor cardinality')
        payloads[pose], meta[pose]=project_mesh(base64.b64decode(data,validate=True),pose,a['points']['energy-ball-center']['position'])
        meta[pose].update(a)
    box_payloads, box_meta=box_resources(read_pin(repo,'android/app/src/stillwater/assets/stillwater-light-box/index.html'))
    systems, bar_samples, modules=project_stillwater_modules(raw,anchor)
    plate=read_pin(repo,'assets/labs/poses/seated.webp')
    for p in ('lib/preparation_art.dart','lib/lightweight_art.dart','lib/guided_playback.dart'): read_pin(repo,p)
    need(plate[:4]==b'RIFF' and plate[8:12]==b'WEBP','reviewed seated plate')
    noise,paths=project_paths(repo)
    cosmos_files,cosmos=project_cosmos(repo,dart)
    falls_files,falls=project_falls(repo)
    sea_files,sea=project_sea(repo)
    woods_files,woods=project_woods(repo)
    read_pin(repo,'lib/paths_model.dart')
    # The approved sanitized regular shared source is the active provenance;
    # all the previous held draft source inputs are the same exact bytes.
    for name,digest in PINS.items():
        old=subprocess.check_output(['git','-C',str(repo),'show',PREVIOUS_SOURCE+':'+name]);need(sha(old)==digest,'previous reviewed source mismatch: '+name)
    current_overrides={'lib/preparation_art.dart':'fa74ada5aa466278e5b5b0506fb41cf0af44aa128f35adb2cc19585bfd2c695e','lib/guided_playback.dart':'5e641cbe181a97cb2960235b382be198b4251f19bba0e0bc0932682e34c71237'}
    for name,digest in PINS.items():
        current=subprocess.check_output(['git','-C',str(repo),'show',RING_SOURCE+':'+name]);need(sha(current)==current_overrides.get(name,digest),'current regular source contract mismatch: '+name)
    paths['copy']=project_paths_copy(repo,dart)
    supine,ring=project_relaxation_ring(repo,dart)
    audio=[]
    for row in json.loads(read_pin(repo,'assets/focus/official-beds.json'))['beds']:
        audio.append({'key':row['sha256']+'.flac','title':f"Focus {row['level']} · Farfield",'role':'signalBed','sha':row['sha256'],'bytes':row['bytes'],'seconds':row['seconds'],'origin':'official'})
    for row in json.loads(read_pin(repo,'assets/focus/farfield-presets.json'))['presets']:
        audio.append({'key':row['sha256']+'.flac','title':row['title']+' · Farfield','role':'signalBed','sha':row['sha256'],'bytes':row['bytes'],'seconds':row['seconds'],'origin':'official'})
    rain=read_pin(repo,'assets/ambience/rain.flac');need(len(rain)==1198252,'existing bundled rain source')
    audio.append({'key':sha(rain)+'.flac','title':'Rain','role':'ambience','sha':sha(rain),'bytes':len(rain),'seconds':12,'origin':'bundledRain'})
    for name in ('lib/energy_bar_audio.dart','lib/audio_source_roles.dart','lib/engine.dart'):read_pin(repo,name)
    need(len(audio)==18 and len({r['key'] for r in audio})==18,'exact source visual audio metadata')
    personal_box,box_noise,personal_meta=project_personal_box(repo)
    result={'schema':16,'currentRegularSource':RING_SOURCE,'personalBox':personal_meta,'visualAudio':audio,'relaxationRing':ring,'previousSource':PREVIOUS_SOURCE,'woods':woods,'sea':sea,'falls':falls,'cosmos':cosmos,'paths':paths,'preparationPlate':{'sha':sha(plate),'bytes':len(plate)},'source':SOURCE,'sourceHashes':PINS,'catalogSha':CATALOG_SHA,'poses':meta,'cueRecords':cue,'box':box_meta,'modules':modules}
    output.mkdir(parents=True)
    for pose, data in {**payloads,**box_payloads}.items(): (output/(pose+'.bin')).write_bytes(data)
    for filename,data in systems.items(): (output/filename).write_bytes(data)
    (output/'EnergyBar.bin').write_bytes(bar_samples)
    (output/'PreparationSeated.webp').write_bytes(plate)
    (output/'PreparationSupine.webp').write_bytes(supine)
    (output/'PersonalBox.bin').write_bytes(personal_box)
    (output/'BoxNoise.rgba').write_bytes(box_noise)
    (output/'PathsNoise.rgba').write_bytes(noise)
    for name,data in {**cosmos_files,**falls_files,**sea_files,**woods_files}.items(): (output/name).write_bytes(data)
    manifest=(json.dumps(result,ensure_ascii=False,sort_keys=True,separators=(',',':'))+'\n').encode()
    (output/'Manifest.json').write_bytes(manifest)
    # Bounded public-safe fingerprints of exact projected runtime members only.
    # No source geometry, cue text, recording bytes or environment paths.
    members={p.name:{'bytes':p.stat().st_size,'sha':sha(p.read_bytes())} for p in sorted(output.iterdir())}
    print(json.dumps({'pythonVersion':'.'.join(str(v) for v in sys.version_info[:3]),'members':members,'manifestSha':sha(manifest),'bytes':len(manifest),'records':len(cue),'phaseCount':sum(len(r['cues']) for r in cue),'boxGroups':len(box_meta['box']['groups']),'symbols':len(box_meta['tokens']['groups']),'bodyMapLines':{k:len(json.loads(v)['lines']) for k,v in systems.items()},'barFrames':12*2401,'poses':{k:{'bytes':len(v),'sha':sha(v),'triangles':sum(m['indices']['count']//3 for m in meta[k]['meshes'])} for k,v in payloads.items()}},sort_keys=True))

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__); ap.add_argument('--repo',type=pathlib.Path,required=True); ap.add_argument('--output',type=pathlib.Path,required=True); ap.add_argument('--dart',help='Existing Dart 3.14.0 SDK executable'); x=ap.parse_args(); project(x.repo.resolve(),x.output.resolve(),x.dart)
