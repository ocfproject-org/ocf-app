"""Deterministic posed and optimized CC0 humanoid assets for OCF Visual Labs.
Asset from MPFB: see ATTRIBUTION.md / pinned LICENSE.ASSETS.md.
No MakeHuman/MPFB addon code is used; this script consumes source geometry and rig data only.
"""
import bpy,bmesh, json, math, struct, zlib, base64, hashlib, os
from pathlib import Path
from mathutils import Vector,Matrix,Quaternion
from mathutils.bvhtree import BVHTree
from collections import defaultdict
ROOT=Path(__file__).resolve().parent
def vec(x):return Vector(x)
def clamp(x,a,b):return max(a,min(b,x))
def norm(v):return v.normalized()
def rot_X(a):return Matrix.Rotation(a,3,'X')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def clear():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for coll in bpy.data.collections: 
        if len(coll.objects)==0 and coll.users==0: bpy.data.collections.remove(coll)
def read_obj():
    verts=[];groups=defaultdict(list);name=None
    for line in (ROOT/'base.obj').read_text().splitlines():
        s=line.split()
        if not s:continue
        if s[0]=='v':
            # MPFB base OBJ is decimetres, +Y up, +Z front. Blender: metres, +Z up, -Y front.
            x,y,z=map(float,s[1:4]);verts.append(Vector((x*.1,-z*.1,y*.1)))
        if s[0]=='g':name=s[1]
        if s[0]=='f':groups[name].append(tuple(int(a.split('/')[0])-1 for a in s[1:]))
    return verts,groups
VERTS,GROUPS=read_obj()
RIG=json.loads((ROOT/'rig.game_engine.json').read_text())
WEIGHTS=json.loads((ROOT/'weights.game_engine.json').read_text())['weights']
# Original smooth surface for head & hands; opaque fitted full body clothes helper prevents genital/breast exposure.
# Keep slightly overlapping neck and wrist surfaces entirely covered by the suit and use a single material.
def skin_faces():
    result=[]
    for f in GROUPS['body']:
        p=sum((VERTS[i] for i in f),Vector())/len(f)
        # only head/neck and wrist/hand, never torso/pelvis/feet anatomy.
        if p.z>.575 or (abs(p.x)>.305 and p.z>.045 and p.z<.40):
            result.append(f)
    return result
SURFACES={'suit':GROUPS['helper-tights'],'head_hands':skin_faces(),'eyes':GROUPS['helper-l-eye']+GROUPS['helper-r-eye']}
# Smooth fitted fabric around hips and torso, preserving neck/wrists.
def smoothed_base_surface(name,faces):
    ids=sorted({i for f in faces for i in f}); pos={i:VERTS[i].copy() for i in ids}
    if name=='suit':
        nbr=defaultdict(set)
        for f in faces:
            for a,b in zip(f,f[1:]+f[:1]):nbr[a].add(b);nbr[b].add(a)
        # Gentle laplacian detail softening of cloth pelvis/chest, no flattening actual outer silhouette.
        for _ in range(4):
            old={i:p.copy() for i,p in pos.items()}
            for i,p in old.items():
                if abs(p.x)<.20 and -.20<p.z<.57:
                    avg=sum((old[j] for j in nbr[i]),Vector())/len(nbr[i])
                    pos[i]=p.lerp(avg,.21)
    return ids,pos
# World directions on explicit major bones; all remaining rig bones inherit pose rotations.
# This leaves face/hand/shoulder detail, rather than merging primitive limbs.
DIRECTIONS={
 'standing': {
  'upperarm':(.055,-.012,-.239), 'lowerarm':(.012,-.028,-.228),'hand':(-.005,-.025,-.095),
  'thigh':(.012,-.008,-.392),'calf':(.010,.014,-.407),'foot':(.035,-.116,-.060),
 },
 'supine': {
  'upperarm':(.10,-.015,-.218), 'lowerarm':(.025,-.025,-.224),'hand':(.008,-.012,-.090),
  'thigh':(.030,-.010,-.392),'calf':(.006,.010,-.407),'foot':(.037,-.107,-.069),
 },
 'seated': {
  'upperarm':(.040,-.036,-.233), 'lowerarm':(.032,-.119,-.201),'hand':(.075,-.050,-.035),
  'thigh':(.269,-.237,-.173), 'calf':(-.343,-.173,-.089),'foot':(-.114,-.057,-.012),
 },
}
# Asymmetrical calf fold to avoid identical ankles/shins intersecting.
RIGHT_SEATED={'thigh':(.257,-.214,-.198),'calf':(-.286,-.268,-.094),'foot':(-.109,-.061,-.022)}
def major_direction(key,pose):
    if not key.endswith(('_l','_r')):return None
    side=key[-1]; stem=key[:-2]
    d=DIRECTIONS[pose].get(stem)
    if pose=='seated' and side=='r':d=RIGHT_SEATED.get(stem,d)
    if d is None:return None
    d=Vector(d)
    if side=='r':d.x=-d.x
    return d
def make_transforms(pose):
    transforms={}
    def do(k):
        if k in transforms:return transforms[k]
        r=RIG[k]; parent=r['parent']; H=vec(r['head']['default_position']); T=vec(r['tail']['default_position'])
        if parent:
            pr=do(parent); ph=vec(RIG[parent]['head']['default_position'])
            hp=pr[0]+pr[1]@(H-ph); R=pr[1].copy()
        else:hp=H.copy();R=Matrix.Identity(3)
        target=major_direction(k,pose)
        if target is not None:
            ref=R@(T-H)
            R=ref.normalized().rotation_difference(target.normalized()).to_matrix()@R
            # Orient sole in the floor plane, avoiding severe foot roll after thigh folding.
            if k.startswith('foot_') and pose=='seated':
                front=norm(target); rest=norm(T-H)
                def frame(f):
                    # Up vector perpendicular to foot forward.
                    up=Vector((0,0,1)); z=norm(up-f*up.dot(f)); x=norm(f.cross(z))
                    return Matrix((x,f,z)).transposed()
                R=frame(front)@frame(rest).transposed()
        transforms[k]=(hp,R)
        return transforms[k]
    for k in RIG:do(k)
    return transforms
def mat(name,color,metallic=.20,rough=.39):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Metallic'].default_value=metallic;p.inputs['Roughness'].default_value=rough
    return m
def activate(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def create_rig(pose,transforms):
    a=bpy.data.armatures.new('CC0 game skeleton'); obj=bpy.data.objects.new('Pose',a)
    bpy.context.collection.objects.link(obj);activate(obj);bpy.ops.object.mode_set(mode='EDIT')
    for k,r in RIG.items():
        b=a.edit_bones.new(k); b.head=vec(r['head']['default_position']);b.tail=vec(r['tail']['default_position']);b.roll=r['roll']
    for k,r in RIG.items():
        if r['parent']:a.edit_bones[k].parent=a.edit_bones[r['parent']]
    bpy.ops.object.mode_set(mode='POSE')
    # Assign global matrices in topological order; matrices are original rest basis rotated and translated.
    done=set()
    def setbone(k):
        if k in done:return
        r=RIG[k]
        if r['parent']:setbone(r['parent'])
        b=obj.pose.bones[k]; hp,R=transforms[k]; basis=b.bone.matrix_local.to_3x3()
        M=(R@basis).to_4x4();M.translation=hp;b.matrix=M
        bpy.context.view_layer.update();done.add(k)
    for k in RIG:setbone(k)
    bpy.ops.object.mode_set(mode='OBJECT');return obj
def create_surface(name,faces,rig,material):
    ids,positions=smoothed_base_surface(name,faces);index={i:j for j,i in enumerate(ids)}
    m=bpy.data.meshes.new(name);m.from_pydata([positions[i] for i in ids],[],[[index[i] for i in f] for f in faces]);m.update()
    obj=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(obj)
    m.materials.append(material)
    for poly in m.polygons:poly.use_smooth=True
    for b,items in WEIGHTS.items():
        group=obj.vertex_groups.new(name=b)
        for i,w in items:
            if i in index and w>0:group.add([index[i]],w,'REPLACE')
    mod=obj.modifiers.new('Preserve-volume pose','ARMATURE');mod.object=rig;mod.use_deform_preserve_volume=True
    activate(obj);bpy.ops.object.modifier_apply(modifier=mod.name)
    # Blender's subdivision smooths the fitted suit, then bounded decimation keeps the mobile mesh practical.
    if name=='suit':
        sub=obj.modifiers.new('Smooth fabric','SUBSURF');sub.levels=1;sub.render_levels=1
        bpy.ops.object.modifier_apply(modifier=sub.name)
        dec=obj.modifiers.new('Mobile budget','DECIMATE');dec.ratio=.43
        bpy.ops.object.modifier_apply(modifier=dec.name)
    # Remove isolated edges, make winding consistent and triangulate.
    bm=bmesh.new();bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(m);bm.free();m.update()
    for poly in m.polygons:poly.use_smooth=True
    return obj
# transform to shared OCF body local X right, +Y front,+Z up, units normalized to standing height 2.065.
# actual base crown z=.84913, longest low feet z=-.82; fixed scale and shift preserve all poses.
SCALE=1.23; SHIFT_Z=-.075
def ocf(p,pose):
    q=Vector((p.x*SCALE,-p.y*SCALE,p.z*SCALE+SHIFT_Z))
    if pose=='supine':q=rot_X(math.pi/2)@q
    return q
def ocf_direction(p,pose):
    q=Vector((p.x,-p.y,p.z))
    if pose=='supine':q=rot_X(math.pi/2)@q
    return q.normalized()
def write_mesh(meshes,pose):
    # We keep skin and suit separate disconnected surfaces but all output as one mesh, one neutral material.
    allv=[];alln=[];faces=[]
    for obj in meshes:
        bpy.context.view_layer.update();m=obj.data
        # vertex normal is Blender's computed smooth normal.
        start=len(allv)
        allv.extend(ocf(v.co,pose) for v in m.vertices)
        alln.extend(ocf_direction(v.normal,pose) for v in m.vertices)
        for f in m.polygons:
            # reflection of y coordinate changes handedness: reverse winding.
            a,b,c=map(lambda i:i+start,f.vertices);faces.append((a,c,b))
    assert len(allv)<20000 and len(faces)<30000,(len(allv),len(faces))
    # uint32 counts; signed int16 x,y,z at 16000; signed int8 normal x,y,z at 127; uint16 triangles.
    raw=bytearray(struct.pack('<II',len(allv),len(faces)))
    for v in allv:raw.extend(struct.pack('<hhh',*(round(x*16000) for x in v)))
    for v in alln:raw.extend(struct.pack('<bbb',*(clamp(round(x*127),-127,127) for x in v)))
    for f in faces:raw.extend(struct.pack('<HHH',*f))
    out=ROOT/('humanoid_'+pose+'.mesh.zlib');out.write_bytes(zlib.compress(raw,9))
    (ROOT/('humanoid_'+pose+'.mesh.b64')).write_text(base64.b64encode(out.read_bytes()).decode()+'\n')
    # Metadata and actual bounds. The outer surface is the posed clothing, not a bare torso.
    lo=[min(v[k] for v in allv) for k in range(3)];hi=[max(v[k] for v in allv) for k in range(3)]
    return {'vertices':len(allv),'triangles':len(faces),'bytes':out.stat().st_size,'sha256':sha(out),'bounds_min':lo,'bounds_max':hi}
# Chakra point convention: visually placed practice points, not claimed anatomy.
ANCHOR={
 'root':(0,-.012,-.064),'sacral':(0,-.104,.075),'solarPlexus':(0,-.105,.267),
 'heart':(0,-.099,.431),'throat':(0,-.058,.615),'thirdEye':(0,-.106,.755),'crown':(0,-.022,.854)
}
ANCHOR_DIRECTION={k:(0,-1,0) for k in ANCHOR};ANCHOR_DIRECTION['root']=(0,0,-1);ANCHOR_DIRECTION['crown']=(0,0,1)
def anchors(pose,transforms,objs):
    r=dict()
    # Trace the front/top/bottom surface so luminous vortices begin just outside
    # fitted clothing in each actual pose. Internal seeds are independent.
    vv=[];ff=[]
    for o in objs:
        n=len(vv);vv.extend(v.co.copy() for v in o.data.vertices);ff.extend([n+i for i in f.vertices] for f in o.data.polygons)
    tree=BVHTree.FromPolygons(vv,ff,all_triangles=True)
    for k,p in ANCHOR.items():
        p=Vector(p);d=Vector(ANCHOR_DIRECTION[k])
        if k=='root':
            # A projection along the body's centerline below the pelvis; no
            # lower-leg intersection in cross-legged seated pose.
            origin=Vector((0,-.012,.07)); loc,_,_,_=tree.ray_cast(origin,d,.31)
        elif k=='crown':
            origin=Vector((0,-.022,1.05));loc,_,_,_=tree.ray_cast(origin,-d,.30)
        else:
            origin=Vector((p.x,-.50,p.z));loc,_,_,_=tree.ray_cast(origin,-d,.60)
        surf=loc+d*.006 if loc is not None else p
        r[k]={'position':list(ocf(surf,pose)),'internal_position':list(ocf(p,pose)),'direction':list(ocf_direction(d,pose))}
    def bonepoint(k,p):
        h,R=transforms[k];rest=vec(RIG[k]['head']['default_position']);return h+R@(Vector(p)-rest)
    # Posed soles/foot centers map the dynamic torus's bottom return; center preserves seated fold.
    l=bonepoint('foot_l',(.186,-.10,-.807))
    rr=bonepoint('foot_r',(-.186,-.10,-.807))
    r['rebal']={'crown':r['crown']['position'],'sole_left':list(ocf(l,pose)),'sole_right':list(ocf(rr,pose)),'return_center':list(ocf((l+rr)*.5,pose)), 'heart_center':r['heart']['position']}
    # Named Living Body Map landmarks not medically diagnostic.
    r['livingBodyMap']={k:list(ocf(transforms[k][0],pose)) for k in ['head','neck_01','pelvis','spine_01','spine_02','spine_03','clavicle_l','clavicle_r','upperarm_l','upperarm_r','lowerarm_l','lowerarm_r','hand_l','hand_r','thigh_l','thigh_r','calf_l','calf_r','foot_l','foot_r']}
    return r
def setup_render(pose,objs):
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=12;sc.cycles.use_denoising=True
    sc.render.threads_mode='FIXED';sc.render.threads=1;sc.render.resolution_x=640;sc.render.resolution_y=640;sc.render.resolution_percentage=100
    sc.world.use_nodes=True
    sc.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.013,.018,.037,1)
    sc.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.42
    sc.world.color=(.023,.03,.047)
    # actual posed 3D geometry camera, not orthographic silhouette.
    lo=[min(v.co[k] for o in objs for v in o.data.vertices) for k in range(3)]
    hi=[max(v.co[k] for o in objs for v in o.data.vertices) for k in range(3)]
    center=Vector([(a+b)*.5 for a,b in zip(lo,hi)])
    if pose=='supine':
        for o in objs:o.rotation_euler.x=-math.pi/2
        center=rot_X(-math.pi/2)@center
        camera=center+Vector((2.3,-3.0,3.4));ortho=2.2
    elif pose=='seated':camera=center+Vector((1.30,-4.2,1.45));ortho=1.48
    else:camera=center+Vector((1.0,-4.2,.55));ortho=1.93
    bpy.ops.object.camera_add(location=camera);cam=bpy.context.object
    cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=ortho;sc.camera=cam
    def area(name,loc,col,power,size):
        bpy.ops.object.light_add(type='AREA',location=center+Vector(loc));o=bpy.context.object;o.name=name;o.data.color=col;o.data.energy=power;o.data.shape='DISK';o.data.size=size;o.rotation_euler=(center-o.location).to_track_quat('-Z','Y').to_euler()
    area('Key cyan-soft',(-3,-4,5),(.65,.87,1.0),700,4)
    area('Fill violet',(3,-2,2),(.62,.58,1),380,3)
    area('Rim teal',(0,3,2.4),(.35,1,.88),850,3)
    sc.view_settings.view_transform='AgX'
    sc.render.image_settings.file_format='PNG';sc.render.filepath=str(ROOT/('humanoid_'+pose+'.png'))
    bpy.ops.render.render(write_still=True)
def export_glb(pose,objs,anchor_data):
    # Use the same normalized geometry and translation as the portable mesh.
    # OCF +Y front is reflected from Blender -Y front; glTF export then converts Z-up to Y-up.
    for o in objs:
        o.scale=(SCALE,)*3
        o.location=rot_X(-math.pi/2)@Vector((0,0,SHIFT_Z)) if pose=='supine' else Vector((0,0,SHIFT_Z))
    def to_blender(p):return Vector((p[0],-p[1],p[2]))
    empty=[]
    def landmark(name,p,direction=None):
        o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.location=to_blender(p);o.empty_display_size=.025
        if direction is not None:o['ocf_direction']=[float(x) for x in direction]
        empty.append(o)
    for k in ANCHOR:landmark('chakra.'+k,anchor_data[k]['position'],anchor_data[k]['direction'])
    for k,p in anchor_data['rebal'].items():landmark('rebal.'+k,p)
    for k,p in anchor_data['livingBodyMap'].items():landmark('bodymap.'+k,p)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs+empty:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    # Native GLB coordinate conversion from Blender Z-up to glTF Y-up; mesh facing camera as above.
    out=ROOT/('humanoid_'+pose+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_materials='EXPORT',export_texcoords=False,export_normals=True,export_tangents=False,export_animations=False,export_extras=True)
    return {'bytes':out.stat().st_size,'sha256':sha(out)}
def main():
    receipt={'schema':'ocf-humanoid-mesh-v1','asset_source':'https://github.com/makehumancommunity/mpfb2/tree/30c159e4632ce72a6c0c6ec9650987cf432608cc','license':'CC0-1.0','coordinates':'+X right,+Y front,+Z up; supine +Y maps +Z, +Z maps -Y; normalized unit scale1.23 and z shift -0.075','poses':{}}
    for pose in ('standing','seated','supine'):
        clear()
        transforms=make_transforms(pose);rig=create_rig(pose,transforms)
        material=mat('Meditation neutral satin blue',(.15,.40,.53),.25,.38)
        objs=[create_surface(n,f,rig,material) for n,f in SURFACES.items()]
        bpy.data.objects.remove(rig,do_unlink=True)
        receipt['poses'][pose]=write_mesh(objs,pose)
        receipt['poses'][pose]['anchors']=anchors(pose,transforms,objs)
        # Render sets rotation for supine in Blender coordinate frame before GLB export.
        setup_render(pose,objs);receipt['poses'][pose]['glb']=export_glb(pose,objs,receipt['poses'][pose]['anchors']);receipt['poses'][pose]['png_sha256']=sha(ROOT/('humanoid_'+pose+'.png'))
        print('OCF_POSE',pose,receipt['poses'][pose]['vertices'],receipt['poses'][pose]['triangles'],receipt['poses'][pose]['bytes'],flush=True)
    (ROOT/'receipt.json').write_text(json.dumps(receipt,indent=2,sort_keys=True)+'\n')
main()
