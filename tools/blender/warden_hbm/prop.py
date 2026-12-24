# 메타휴먼 몸 비율: 뼈마다 '아래 뼈까지 거리'를 늘려(자식 머리 위치를 옮김) 몸 메시에 굽고, 머리 쪽 물체를 목 끝 따라 옮김
import bpy, sys, json, numpy as np
from mathutils import Vector, Matrix
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]; P=json.load(open(a[2]))
bpy.ops.wm.open_mainfile(filepath=src)
arm=bpy.data.objects['root.001']; body=bpy.data.objects['BodyMesh_9.001']
for pb in arm.pose.bones: pb.matrix_basis.identity()
bpy.context.view_layer.update()
L=P['len']; TH=P.get('thick',{})
rest={b.name:b.head_local.copy() for b in arm.data.bones}
new={}
for b in arm.data.bones:   # 부모가 먼저 나오는 차례
    if b.parent is None: new[b.name]=rest[b.name].copy(); continue
    f=L.get(b.parent.name,1.0)
    new[b.name]=new[b.parent.name]+(rest[b.name]-rest[b.parent.name])*f
FEET=min(new['ball_l'].z, new['ball_r'].z) - min(rest['ball_l'].z,rest['ball_r'].z)
for k in new: new[k].z-=FEET   # 발은 땅에
for b in arm.data.bones:
    pb=arm.pose.bones[b.name]
    M=pb.matrix.copy(); M.translation=new[b.name]
    if b.name in TH:   # 굵기: 뼈 방향에 수직으로만 줄임
        t=TH[b.name]; ch=[c for c in b.children if c.name in L or True]
        d=(b.children[0].head_local-b.head_local).normalized() if b.children else (b.tail_local-b.head_local).normalized()
        S=Matrix.Identity(3)*t + (1-t)*Matrix(((d.x*d.x,d.x*d.y,d.x*d.z),(d.y*d.x,d.y*d.y,d.y*d.z),(d.z*d.x,d.z*d.y,d.z*d.z)))
        R=M.to_3x3(); M=Matrix.Translation(new[b.name])@(S@R).to_4x4()
    pb.matrix=M; bpy.context.view_layer.update()
hb='head'; d=arm.matrix_world@arm.pose.bones[hb].head - arm.matrix_world@rest[hb]
print('HEAD MOVE',d,'FEET',FEET)
dg=bpy.context.evaluated_depsgraph_get(); ev=body.evaluated_get(dg); me=bpy.data.meshes.new_from_object(ev)
body.modifiers.clear(); body.data=me
moved=[]
# 얼굴 뼈대(같은 이름)도 같은 만큼 옮겨 얼굴 메시(목·가슴 윗부분 포함)를 굽힘
fa=bpy.data.objects['root']; fm=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
for pb in fa.pose.bones: pb.matrix_basis.identity()
bpy.context.view_layer.update()
AW=arm.matrix_world; FW=fa.matrix_world; FWi=FW.inverted()
for b in fa.data.bones:
    if b.name in new:
        disp=AW@new[b.name]-AW@rest[b.name]
        pb=fa.pose.bones[b.name]; M=pb.matrix.copy(); M.translation=FWi@(FW@b.head_local+disp); pb.matrix=M; bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get(); evf=fm.evaluated_get(dg); mf=bpy.data.meshes.new_from_object(evf)
fm.modifiers.clear(); fm.data=mf
for pb in fa.pose.bones: pb.matrix_basis.identity()
for o in bpy.data.objects:
    if o.parent is None and o.name.startswith(('Hair','Eyebrows','LockHair')):
        o.location+=d; moved.append(o.name)
for pb in arm.pose.bones: pb.matrix_basis.identity()
bpy.ops.wm.save_as_mainfile(filepath=dst)
fac=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
F=np.array([fac.matrix_world@v.co for v in fac.data.vertices]); B=np.array([body.matrix_world@v.co for v in body.data.vertices])
print('TOP',F[:,2].max(),'FEET',B[:,2].min(),'MOVED',len(moved))
