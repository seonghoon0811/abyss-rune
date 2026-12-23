import bpy,sys,math,os
from mathutils import Vector, Matrix
argv=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=argv[0])
sc=bpy.context.scene
for o in list(bpy.data.objects):
    if o.name.startswith('Icosphere'): bpy.data.objects.remove(o)
arm=[o for o in sc.objects if o.type=='ARMATURE'][0]
E=os.environ.get
# 1) 빛 받는 재질로 바꾸기(애니 무광 → 반실사)
HAIR_V=float(E('HAIR_V',0.45)); SKIN_T=E('SKIN_T','1.0,0.93,0.88')
for m in bpy.data.materials:
    if not m.use_nodes or '(Instance)' not in m.name: continue
    nt=m.node_tree; em=[n for n in nt.nodes if n.type=='EMISSION']
    if not em or not E('LIT'): continue
    kind=m.name.split('_')[-1].split(' ')[0]
    if kind not in ('SKIN','HAIR','CLOTH'): continue
    em=em[0]; src=em.inputs['Color'].links[0].from_socket if em.inputs['Color'].links else None
    b=nt.nodes.new('ShaderNodeBsdfPrincipled')
    col=src
    if kind=='HAIR' or kind=='SKIN':
        mx=nt.nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1.0
        if kind=='HAIR': mx.inputs[2].default_value=(HAIR_V,HAIR_V*0.9,HAIR_V*0.85,1)
        else: mx.inputs[2].default_value=(*[float(x) for x in SKIN_T.split(',')],1)
        if src: nt.links.new(src,mx.inputs[1])
        col=mx.outputs[0]
    if col: nt.links.new(col,b.inputs['Base Color'])
    if kind=='SKIN':
        b.inputs['Roughness'].default_value=0.5; b.inputs['Subsurface Weight'].default_value=0.25
        b.inputs['Subsurface Radius'].default_value=(1.0,0.35,0.2); b.inputs['Subsurface Scale'].default_value=0.03
    elif kind=='HAIR':
        b.inputs['Roughness'].default_value=0.32; b.inputs['Coat Weight'].default_value=0.3; b.inputs['Coat Roughness'].default_value=0.25
    else: b.inputs['Roughness'].default_value=0.7; b.inputs['Sheen Weight'].default_value=0.3
    for l in list(em.outputs[0].links): nt.links.new(b.outputs[0],l.to_socket)
# 2) 비율: 다리·목 길게, 머리 작게
def sc_b(n,v):
    pb=arm.pose.bones.get(n)
    if pb: pb.scale=v
for bn in arm.data.bones:
    if any(k in bn.name for k in ('LowerLeg','Foot','Toe','Neck','Head','UpperChest')) or bn.parent and 'Head' in bn.parent.name: pass
LEG=float(E('LEG',1.0)); NECK=float(E('NECK',1.0)); HEAD=float(E('HEAD',1.0))
if LEG!=1 or NECK!=1 or HEAD!=1:
    f0=min((arm.matrix_world@arm.pose.bones['J_Bip_%s_Foot'%s].head).z for s in 'LR')
    for sd in ('L','R'):
        for n in ('J_Bip_%s_LowerLeg','J_Bip_%s_Foot'): arm.data.bones[n%sd].inherit_scale='NONE' if 'Foot' in n else 'FULL'
        arm.data.bones['J_Bip_%s_Foot'%sd].inherit_scale='NONE'
        sc_b('J_Bip_%s_UpperLeg'%sd,(1,LEG,1)); arm.data.bones['J_Bip_%s_LowerLeg'%sd].inherit_scale='NONE'; sc_b('J_Bip_%s_LowerLeg'%sd,(1,LEG,1))
    arm.data.bones['J_Bip_C_Head'].inherit_scale='NONE'
    sc_b('J_Bip_C_Neck',(1,NECK,1)); sc_b('J_Bip_C_Head',(HEAD,HEAD,HEAD))
    bpy.context.view_layer.update()
    fz=min((arm.matrix_world@arm.pose.bones['J_Bip_%s_Foot'%s].head).z for s in 'LR')
    arm.location.z+= f0 - fz
bpy.context.view_layer.objects.active=arm
def down(up,lo,hand,sg):
    pb=arm.pose.bones[up]; lb=arm.pose.bones[lo]; hb=arm.pose.bones[hand]
    bpy.context.view_layer.update()
    h=arm.matrix_world@pb.head; e=arm.matrix_world@lb.head
    q=(e-h).normalized().rotation_difference(Vector((0.18*sg,0.02,-1)).normalized())
    M=Matrix.Translation(h)@q.to_matrix().to_4x4()@Matrix.Translation(-h)
    pb.matrix=arm.matrix_world.inverted()@M@arm.matrix_world@pb.matrix
    bpy.context.view_layer.update()
    h2=arm.matrix_world@lb.head; hd=arm.matrix_world@hb.head
    q2=(hd-h2).normalized().rotation_difference(Vector((0.08*sg,-0.15,-1)).normalized())
    M=Matrix.Translation(h2)@q2.to_matrix().to_4x4()@Matrix.Translation(-h2)
    lb.matrix=arm.matrix_world.inverted()@M@arm.matrix_world@lb.matrix
    bpy.context.view_layer.update()
down('J_Bip_L_UpperArm','J_Bip_L_LowerArm','J_Bip_L_Hand',1)
down('J_Bip_R_UpperArm','J_Bip_R_LowerArm','J_Bip_R_Hand',-1)
# 바닥·빛
bpy.ops.mesh.primitive_plane_add(size=30); fl=bpy.context.active_object
fm=bpy.data.materials.new('f'); fm.use_nodes=True; fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.02,0.022,0.028,1); fl.data.materials.append(fm)
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.03,0.04,0.06,1); sc.world=w
def light(n,loc,e,s,c,t=(0,0,1.3)):
    L=bpy.data.lights.new(n,'AREA'); L.energy=e; L.size=s; L.color=c
    o=bpy.data.objects.new(n,L); sc.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(t)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
light('key',(-1.5,-2.5,2.8),170,1.5,(1,0.95,0.9)); light('fill',(2,-2,1.5),60,2.5,(0.8,0.85,1))
light('rimL',(-1.5,2,2.4),400,0.8,(1,0.8,0.6)); light('rimR',(1.5,2,2.4),400,0.8,(0.7,0.8,1))
sc.render.engine='CYCLES'; sc.cycles.samples=int(os.environ.get('SPP',24)); sc.view_settings.view_transform='AgX'
cam=bpy.data.cameras.new('c'); c=bpy.data.objects.new('c',cam); sc.collection.objects.link(c); sc.camera=c
top=max((o.matrix_world@v.co).z for o in sc.objects if o.type=='MESH' and o.name in('Hair','Face') for v in o.data.vertices)
hz=top-0.12
for tag,res,lens,loc,tgt in (('full',(800,1200),50,(1.1,-3.6,1.1),(0,0,0.88)),('face',(800,1000),85,(0.35,-1.2,hz+0.02),(0,0,hz-0.05))):
    sc.render.resolution_x,sc.render.resolution_y=res; cam.lens=lens
    c.location=loc; c.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{argv[1]}_{tag}.png'; bpy.ops.render.render(write_still=True)
