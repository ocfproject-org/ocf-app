import base64,json,zlib,struct,hashlib,math
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parent
receipt=json.loads((ROOT/'receipt.json').read_text())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
for pose,info in receipt['poses'].items():
 p=ROOT/f'humanoid_{pose}.mesh.zlib'; assert sha(p)==info['sha256']
 code=base64.b64decode((ROOT/f'humanoid_{pose}.mesh.b64').read_text(),validate=False);assert code==p.read_bytes()
 r=zlib.decompress(code); n,f=struct.unpack_from('<II',r)
 assert n==info['vertices'] and f==info['triangles'] and len(r)==8+n*9+f*6
 assert n<20000 and f<30000
 v=np.frombuffer(r,dtype='<i2',offset=8,count=n*3).reshape(n,3).astype(float)/16000
 vn=np.frombuffer(r,dtype='i1',offset=8+n*6,count=n*3).reshape(n,3).astype(float)/127
 tri=np.frombuffer(r,dtype='<u2',offset=8+n*9,count=f*3).reshape(f,3)
 assert np.max(tri)<n
 assert np.allclose(v.min(0),info['bounds_min'],atol=4e-5)
 assert np.allclose(v.max(0),info['bounds_max'],atol=4e-5)
 norm=np.linalg.norm(vn,axis=1);assert np.all((norm>.96)&(norm<1.04))
 face_norm=np.cross(v[tri[:,1]]-v[tri[:,0]],v[tri[:,2]]-v[tri[:,0]])
 area=np.linalg.norm(face_norm,axis=1);nz=area>1e-10
 assert np.count_nonzero(~nz)<max(5,int(.0008*f))
 alignment=np.sum(face_norm*vn[tri].mean(axis=1),axis=1);assert np.mean(alignment[nz]>0)>.99
 glb=(ROOT/f'humanoid_{pose}.glb').read_bytes();assert glb[:4]==b'glTF' and struct.unpack_from('<II',glb,4)==(2,len(glb))
 jsize,typ=struct.unpack_from('<II',glb,12);assert typ==0x4E4F534A
 data=json.loads(glb[20:20+jsize]);assert len(data.get('images',[]))==0 and len(data.get('textures',[]))==0
 names={x['name']:x for x in data['nodes'] if x.get('name')}; ids=['root','sacral','solarPlexus','heart','throat','thirdEye','crown']
 for k in ids:
  anchor=info['anchors'][k];pos=np.array(anchor['position']);direction=np.array(anchor['direction']);assert abs(np.linalg.norm(direction)-1)<1e-6
  node=names['chakra.'+k];assert np.allclose(node['extras']['ocf_direction'],direction)
  # glTF conversion Blender +Z up to glTF +Y up: (x,z,-y).
  # Blender coordinate is (x,-OCF_y,z), so glTF anchor (x,z,y).
  expected=pos[[0,2,1]];assert np.allclose(node.get('translation',[0,0,0]),expected,atol=2e-6),(pose,k,node,expected)
  # every visual center is within reasonable surface/bounds tolerance.
  assert np.all(pos>=v.min(0)-.15) and np.all(pos<=v.max(0)+.15)
 for k in info['anchors']['rebal']:assert 'rebal.'+k in names
 for k in info['anchors']['livingBodyMap']:assert 'bodymap.'+k in names
 primitive_triangles=sum(data['accessors'][prim['indices']]['count']//3 for m in data['meshes'] for prim in m['primitives'])
 assert primitive_triangles==f,(pose,primitive_triangles,f)
 assert sha(ROOT/f'humanoid_{pose}.glb')==info['glb']['sha256']
 assert pose!='supine' or info['anchors']['crown']['position'][1]<info['anchors']['root']['position'][1]
 print(pose,'v',n,'tri',f,'compressed',len(code),'glb',len(glb),'degenerate',int(np.count_nonzero(~nz)),'normal agreement',round(float(np.mean(alignment[nz]>0)),5),'anchor nodes',len(names),'OK')
