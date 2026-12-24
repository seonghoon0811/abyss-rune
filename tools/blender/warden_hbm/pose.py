# w3(옷 입은 새 몸)에 게임 동작(hero_m.glb 같은 이름 뼈)을 옮겨 한 장면으로 굳히고 대검을 오른손에 쥐어 저장
import bpy, sys, math
from mathutils import Matrix, Vector
a=sys.argv[sys.argv.index('--')+1:]; src,dst,act,fr=a[0],a[1],a[2],float(a[3]); glb=a[4] if len(a)>4 else '/tmp/body/hero_m_k6.glb'
bpy.ops.wm.open_mainfile(filepath=src)
sc=bpy.context.scene; T=bpy.data.objects['root.001']; body=bpy.data.objects['BodyMesh_9.001']
def act_on(o):
    for x in bpy.context.selected_objects: x.select_set(False)
    bpy.context.view_layer.objects.active=o; o.select_set(True)
# --- 살갗: 몸, 목(얼굴 뼈대는 같은 이름 뼈를 따라감) ---
md=body.modifiers.new('arm','ARMATURE'); md.object=T
fm=bpy.data.objects['FaceMesh_8.001']; FR=bpy.data.objects['root']
md=fm.modifiers.new('arm','ARMATURE'); md.object=FR
for pb in FR.pose.bones:
    if pb.name in T.pose.bones:
        c=pb.constraints.new('COPY_TRANSFORMS'); c.target=T; c.subtarget=pb.name
# --- 무게 원본 = 몸 + 목·어깨 메시를 세계 좌표로 합친 것(몸 메시 어깨 윗면은 뚫려 있고 목·어깨 메시가 덮음) ---
import bmesh
def world_copy(o):
    m=o.data.copy(); m.transform(o.matrix_world); c=bpy.data.objects.new(o.name+'_ws',m); bpy.context.scene.collection.objects.link(c)
    for g in o.vertex_groups: c.vertex_groups.new(name=g.name)
    return c
b1=world_copy(body); f1=world_copy(fm)
for x in bpy.context.selected_objects: x.select_set(False)
b1.select_set(True); f1.select_set(True); bpy.context.view_layer.objects.active=b1
with bpy.context.temp_override(active_object=b1,selected_editable_objects=[b1,f1]): bpy.ops.object.join()
WSRC=b1; WSRC.hide_render=True
# --- 옷: 몸 무게를 옮겨 받고 뼈대를 따름 ---
for o in [o for o in bpy.data.objects if o.name.startswith('Out_') and o.type=='MESH']:
    act_on(o)
    dt=o.modifiers.new('dt','DATA_TRANSFER'); dt.object=WSRC; dt.use_vert_data=True; dt.data_types_verts={'VGROUP_WEIGHTS'}; dt.vert_mapping='POLYINTERP_NEAREST'
    dt.layers_vgroup_select_src='ALL'; dt.layers_vgroup_select_dst='NAME'
    with bpy.context.temp_override(object=o,active_object=o): bpy.ops.object.datalayout_transfer(modifier='dt')
    with bpy.context.temp_override(object=o,active_object=o):
        bpy.ops.object.modifier_move_to_index(modifier='dt',index=0); bpy.ops.object.modifier_apply(modifier='dt')
    m2=o.modifiers.new('arm','ARMATURE'); m2.object=T
    with bpy.context.temp_override(object=o,active_object=o): bpy.ops.object.modifier_move_to_index(modifier='arm',index=0)
bpy.data.objects.remove(WSRC)
# --- 머리: head 뼈에 붙임 ---
hb=T.data.bones['head']; Mh=T.matrix_world@hb.matrix_local
for o in bpy.data.objects:
    if o.name.startswith(('FaceMesh_hb','GEO-head','Hair_m1','HairCards')):
        mw=o.matrix_world.copy(); o.parent=T; o.parent_type='BONE'; o.parent_bone='head'
        o.matrix_parent_inverse=(T.matrix_world@hb.matrix_local@Matrix.Translation((0,hb.length,0))).inverted(); o.matrix_world=mw
bpy.context.view_layer.update()
# --- 동작 가져오기 ---
before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=glb); new=[o for o in bpy.data.objects if o not in before]
S=[o for o in new if o.type=='ARMATURE'][0]
for o in new:
    if o.type=='MESH': o.hide_render=True; o.hide_viewport=True
S.animation_data_create(); S.animation_data.action=bpy.data.actions[act]
r=S.animation_data.action.frame_range; f=r[0]+(r[1]-r[0])*fr; sc.frame_set(int(f),subframe=f-int(f)); bpy.context.view_layer.update()
print('ACT',act,'range',tuple(r),'frame',f)
def rot3(m): return m.to_3x3().normalized()
sp=S.data.bones['pelvis']; tp=T.data.bones['pelvis']
hs=(S.matrix_world@sp.matrix_local).translation.z; ht=(T.matrix_world@tp.matrix_local).translation.z; kh=ht/max(hs,1e-6)
order=[b for b in T.data.bones]  # 부모 먼저(차례대로 저장됨)
for b in order:
    if b.name not in S.pose.bones: continue
    sb=S.data.bones[b.name]; spb=S.pose.bones[b.name]; tpb=T.pose.bones[b.name]
    Rs_rest=rot3(S.matrix_world@sb.matrix_local); Rs_pose=rot3(S.matrix_world@spb.matrix)
    Rt_rest=rot3(T.matrix_world@b.matrix_local); Rt=Rs_pose@Rs_rest.inverted()@Rt_rest
    cur=T.matrix_world@tpb.matrix
    if b.name=='pelvis':
        d=(S.matrix_world@spb.matrix).translation-(S.matrix_world@sb.matrix_local).translation
        pos=(T.matrix_world@b.matrix_local).translation+d*kh
    else: pos=cur.translation
    sc_=T.matrix_world.to_scale(); W=Matrix.Translation(pos)@Rt.to_4x4()
    tpb.matrix=T.matrix_world.inverted()@W@Matrix.Diagonal((*sc_,1))
    bpy.context.view_layer.update()
S.hide_render=True
# --- 대검 ---
def P(n): return T.matrix_world@T.pose.bones[n].head
hand=P('hand_r'); bl=(P('index_01_r')-P('pinky_01_r')).normalized(); fi=(P('middle_01_r')-hand).normalized()
wd=(fi-bl*fi.dot(bl)).normalized(); fl=wd.cross(bl).normalized(); palm=hand+(P('middle_01_r')-hand)*0.62-fl*0.035
before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/tmp/body/weapons/game/assets/weapons/greatsword.glb'); sw=[o for o in bpy.data.objects if o not in before]
root=[o for o in sw if o.parent is None]
M=Matrix((wd,-fl,bl)).transposed().to_4x4(); M.translation=palm-bl*0.1
if len(a)>5 and a[5]=='back':   # 달리기: 게임은 어깨에 메는 보정(StanceIK)이 따로 있어, 여기선 등에 비스듬히 멤
    sp5=T.pose.bones['spine_05']; Ms=T.matrix_world@sp5.matrix; up=(Ms.to_3x3()@Vector((0,1,0))).normalized(); bk=Vector((0,1,0)); bk=(Ms.to_3x3().normalized()@Vector((0,0,-1))).normalized() if False else Vector((0,0.0,0))
    chest=T.matrix_world@sp5.head; fwd=-(T.matrix_world.to_3x3().normalized()@ (T.pose.bones['spine_05'].matrix.to_3x3().normalized()@Vector((0,0,1)))).normalized()
    bl2=Vector((0.55,0,-1)).normalized(); wd2=Vector((0,1,0)); fl2=wd2.cross(bl2).normalized()
    M=Matrix((wd2,-fl2,bl2)).transposed().to_4x4(); M.translation=chest+Vector((0,0.17,0.10))-bl2*0.55
for o in root: o.matrix_world=M@o.matrix_world
# 굳히기: 뼈대 따르는 것들 그대로 두고 저장
bpy.ops.wm.save_as_mainfile(filepath=dst); print('POSE OK')
