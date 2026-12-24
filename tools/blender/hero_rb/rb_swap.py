# 게임 주인공 몸(hero_mh 계열 glb)의 머리를 Rocketbox 머리(손으로 만든 얼굴·머리카락, MIT)로 바꿔 끼워 glb로 내보냄
#   bpy -- 몸.glb 출력.glb  (환경: TEXDIR 다시 칠한 그림 폴더, HOOK 머리 모양 스크립트, HS 머리 배율, RB 아바타 이름)
import bpy, os, sys, numpy as np, glob
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]
RBN=os.environ.get('RB','Male_Adult_10'); R='/tmp/rb/rbx/Assets/Avatars/Adults/'+RBN; HS=float(os.environ.get('HS','1.0'))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; body=[o for o in bpy.data.objects if o.type=='MESH' and o.parent==arm][0]
for o in [o for o in bpy.data.objects if o.name.startswith('Icosphere')]: bpy.data.objects.remove(o)
B=np.array([body.matrix_world@v.co for v in body.data.vertices]); mats=[m.name for m in body.data.materials]
pm=np.array([p.material_index for p in body.data.polygons])
def mverts(name):
    i=mats.index(name); s=set()
    for p in body.data.polygons:
        if p.material_index==i: s.update(p.vertices)
    return np.array(sorted(s))
ge=B[mverts('hero_mh_eyes')]; gL=ge[ge[:,0]>0].mean(0); gR=ge[ge[:,0]<0].mean(0); gmid=(gL+gR)/2; gipd=np.linalg.norm(gL-gR)
hb=arm.data.bones['Head']; nb=arm.data.bones['neck_01']; zH=(arm.matrix_world@hb.head_local).z; zN=(arm.matrix_world@nb.head_local).z
print('GAME eyes',gmid.round(3),'ipd',round(gipd,4),'zHead',round(zH,3),'zNeck',round(zN,3))
# --- Rocketbox 머리 ---
before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f'{R}/Export/{RBN}.fbx'); new=[o for o in bpy.data.objects if o not in before]
if os.environ.get('HOOK'): exec(open(os.environ['HOOK']).read())
exec(open('/tmp/rb/rbmat.py').read())
rbm=[o for o in new if o.type=='MESH'][0]; rba=[o for o in new if o.type=='ARMATURE'][0]
me=rbm.data; RV=np.array([rbm.matrix_world@v.co for v in me.vertices]); uv=np.zeros((len(RV),2))
for l in me.loops: uv[l.vertex_index]=me.uv_layers[0].data[l.index].uv
rmn=[m.name.lower() for m in me.materials]
eye=(uv[:,0]>0.18)&(uv[:,0]<0.37)&(uv[:,1]<0.17)&(RV[:,2]>RV[:,2].max()-0.3)
E=RV[eye]; rL=E[E[:,0]>0].mean(0); rR=E[E[:,0]<0].mean(0); rmid=(rL+rR)/2; ripd=np.linalg.norm(rL-rR)
rneck=(rba.matrix_world@rba.data.bones['Bip01 Neck'].head_local).z
s=gipd/ripd*HS; print('RB ipd',round(ripd,4),'scale',round(s,3))
# 머리·머리카락 면만 남기고, 목은 RB 목뿌리보다 2cm 위까지
keepmat={i for i,n in enumerate(rmn) if 'head' in n or 'opacity' in n}
import bmesh
bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
cut=rneck+0.0
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index not in keepmat or all((rbm.matrix_world@v.co).z<cut for v in f.verts)],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
nm=bpy.data.meshes.new('Hero_RBHead'); bm.to_mesh(nm); bm.free()
# 세계 좌표로 옮겨 배율·자리 맞춤(눈 가운데를 맞춤)
mw=rbm.matrix_world.copy()
for v in nm.vertices: v.co=Vector(((np.array(mw@v.co)-rmid)*s+gmid).tolist())
for m in me.materials: nm.materials.append(m)
ho=bpy.data.objects.new('Hero_RBHead',nm); bpy.context.scene.collection.objects.link(ho)
for p in nm.polygons: p.use_smooth=True
# 무게: 목 아래쪽은 neck_01, 위는 Head
gH=ho.vertex_groups.new(name='Head'); gN=ho.vertex_groups.new(name='neck_01')
for v in nm.vertices:
    t=float(np.clip((v.co.z-zN)/max(zH-zN,1e-3),0,1))
    if t>0: gH.add([v.index],t,'REPLACE')
    if t<1: gN.add([v.index],1-t,'REPLACE')
ho.parent=arm; md=ho.modifiers.new('Armature','ARMATURE'); md.object=arm
hair=bpy.data.objects.get('HairM1')
if hair:
    hmw=hair.matrix_world.copy(); hair.matrix_world=__import__('mathutils').Matrix.Identity(4)
    for v in hair.data.vertices: v.co=Vector(((np.array(hmw@v.co)-rmid)*s+gmid).tolist())
    g=hair.vertex_groups.new(name='Head'); g.add(list(range(len(hair.data.vertices))),1.0,'REPLACE')
    hair.parent=arm; hm_=hair.modifiers.new('Armature','ARMATURE'); hm_.object=arm
    hair.name='Hero_HairM1'
    # 게임(glTF): 알파 자르기(MASK)로 내보내게 알파를 0.45 문턱으로
    for m in hair.data.materials:
        nt=m.node_tree; b=nt.nodes['Principled BSDF']; lk=[l for l in nt.links if l.to_socket==b.inputs['Alpha']]
        if lk:
            fs=lk[0].from_socket; mt=nt.nodes.new('ShaderNodeMath'); mt.operation='ROUND'
            nt.links.new(fs,mt.inputs[0]); nt.links.new(mt.outputs[0],b.inputs['Alpha'])
HV=np.array([v.co for v in nm.vertices]); print('RB head z',HV[:,2].min().round(3),HV[:,2].max().round(3))
# --- 게임 머리 지움: 눈·머리카락 재질, 목 가운데 위 살갗 ---
zc=zN+(zH-zN)*float(os.environ.get('CUT','0.55'))
bm=bmesh.new(); bm.from_mesh(body.data); mw=body.matrix_world
drop={mats.index(n) for n in ('hero_mh_eyes','hero_mh_hair') if n in mats}; skin=mats.index('hero_mh_skin')
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in drop or (f.material_index==skin and all((mw@v.co).z>zc for v in f.verts))],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.to_mesh(body.data); bm.free()
for o in new: 
    if o.name in bpy.data.objects: bpy.data.objects.remove(o)
# 머리카락 판: 알파 자르기(Godot에서 alpha scissor)
for m in nm.materials:
    if 'opacity' in m.name.lower():
        m.surface_render_method='DITHERED' if hasattr(m,'surface_render_method') else None
if os.environ.get('HOOK2'): exec(open(os.environ['HOOK2']).read())
bpy.ops.wm.save_as_mainfile(filepath=dst.replace('.glb','.blend'))
for o in bpy.context.selected_objects: o.select_set(False)
bpy.ops.export_scene.gltf(filepath=dst,export_format='GLB',export_animations=False,export_yup=True,export_image_format='JPEG')
print('SWAP OK')
