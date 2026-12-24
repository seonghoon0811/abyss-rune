# w1(메타휴먼 몸, 새 비율)에서 기본형 머리를 빼고 Rocketbox 머리(다시 칠한 것)를 눈 자리·눈 사이로 맞춰 얹음 → w1rb.blend
import bpy, os, sys, numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]
RBN=os.environ.get('RB','Male_Adult_10'); R='/tmp/rb/rbx/Assets/Avatars/Adults/'+RBN; HS=float(os.environ.get('HS','1.0'))
bpy.ops.wm.open_mainfile(filepath=src)
scl=[o for o in bpy.data.objects if 'sclera' in o.name]
C=[np.mean([o.matrix_world@v.co for v in o.data.vertices],0) for o in scl]; gL,gR=sorted(C,key=lambda c:-c[0]); gmid=(gL+gR)/2; gipd=np.linalg.norm(gL-gR)
for o in [o for o in bpy.data.objects if o.name.startswith(('FaceMesh_hb','GEO-head','Hair_m1','HairCards'))]: bpy.data.objects.remove(o)
before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f'{R}/Export/{RBN}.fbx'); new=[o for o in bpy.data.objects if o not in before]
if os.environ.get('HOOK'): exec(open(os.environ['HOOK']).read())
exec(open('/tmp/rb/rbmat.py').read())
rbm=[o for o in new if o.type=='MESH'][0]; rba=[o for o in new if o.type=='ARMATURE'][0]
me=rbm.data; RV=np.array([rbm.matrix_world@v.co for v in me.vertices]); uv=np.zeros((len(RV),2))
for l in me.loops: uv[l.vertex_index]=me.uv_layers[0].data[l.index].uv
eye=(uv[:,0]>0.18)&(uv[:,0]<0.37)&(uv[:,1]<0.17)&(RV[:,2]>RV[:,2].max()-0.3)
E=RV[eye]; rL=E[E[:,0]>0].mean(0); rR=E[E[:,0]<0].mean(0); rmid=(rL+rR)/2; ripd=np.linalg.norm(rL-rR)
rneck=(rba.matrix_world@rba.data.bones['Bip01 Neck'].head_local).z
s=gipd/ripd*HS; print('ipd game',round(gipd,4),'rb',round(ripd,4),'s',round(s,3))
rmn=[m.name.lower() for m in me.materials]; keep={i for i,n in enumerate(rmn) if 'head' in n or 'opacity' in n}
import bmesh
bm=bmesh.new(); bm.from_mesh(me)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index not in keep or all((rbm.matrix_world@v.co).z<rneck for v in f.verts)],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
nm=bpy.data.meshes.new('RBHead'); bm.to_mesh(nm); bm.free(); mw=rbm.matrix_world.copy()
for v in nm.vertices: v.co=Vector(((np.array(mw@v.co)-rmid)*s+gmid).tolist())
for m in me.materials: nm.materials.append(m)
ho=bpy.data.objects.new('RBHead',nm); bpy.context.scene.collection.objects.link(ho)
for p in nm.polygons: p.use_smooth=True
for o in new:
    if o.name in bpy.data.objects: bpy.data.objects.remove(o)
# 메타휴먼 목 메시(FaceMesh_8.001)의 목·머리 부분은 RB 목이 대신함 → 어깨 아래만 남김
fm=bpy.data.objects.get('FaceMesh_8.001'); HV=np.array([v.co for v in nm.vertices]); zlo=HV[:,2].min()
if fm:
    bm=bmesh.new(); bm.from_mesh(fm.data); fw=fm.matrix_world
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if (fw@v.co).z>zlo+0.03],context='VERTS'); bm.to_mesh(fm.data); bm.free()
print('RB head z',round(zlo,3),round(HV[:,2].max(),3))
bpy.ops.wm.save_as_mainfile(filepath=dst); print('ASM OK')
