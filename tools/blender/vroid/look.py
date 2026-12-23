import bpy,sys,math,os
from mathutils import Vector, Matrix
argv=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=argv[0])
sc=bpy.context.scene
for o in list(bpy.data.objects):
    if o.name.startswith('Icosphere'): bpy.data.objects.remove(o)
arm=[o for o in sc.objects if o.type=='ARMATURE'][0]
if os.environ.get('NO_AHOGE'):
    import bmesh
    for h in [o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('Hair')]:
        bm=bmesh.new(); bm.from_mesh(h.data); bm.verts.ensure_lookup_table()
        top=max((h.matrix_world@v.co).z for v in bm.verts); seen=set(); kill=[]
        for v in bm.verts:
            if v.index in seen: continue
            st=[v]; comp=[]; seen.add(v.index)
            while st:
                a=st.pop(); comp.append(a)
                for e in a.link_edges:
                    b=e.other_vert(a)
                    if b.index not in seen: seen.add(b.index); st.append(b)
            zs=[(h.matrix_world@x.co).z for x in comp]
            if max(zs)>top-0.008 and max(zs)-min(zs)<0.03: kill+=comp
        bmesh.ops.delete(bm,geom=kill,context='VERTS'); bm.to_mesh(h.data); bm.free()
E=os.environ.get
for m in bpy.data.materials:
    for mk,ek in (('EyeWhite','WHITE_K'),('EyeIris','IRIS_K')):
        if mk in m.name and E(ek):
            for n in m.node_tree.nodes:
                if n.type=='EMISSION': n.inputs['Strength'].default_value=float(E(ek))
for key,mk in (('IRIS_TEX','EyeIris'),('HL_TEX','EyeHighlight')):
    if E(key):
        img=bpy.data.images.load(E(key))
        for m in bpy.data.materials:
            if mk in m.name:
                for n in m.node_tree.nodes:
                    if n.type=='TEX_IMAGE': n.image=img
# 1) 빛 받는 재질로 바꾸기(애니 무광 → 반실사)
HAIR_V=float(E('HAIR_V',0.45)); SKIN_T=E('SKIN_T','1.0,0.93,0.88')
for m in bpy.data.materials:
    if not m.use_nodes or '(Instance)' not in m.name: continue
    nt=m.node_tree; em=[n for n in nt.nodes if n.type=='EMISSION']
    if not em or not E('LIT'): continue
    kind=m.name.split('_')[-1].split(' ')[0]
    if 'FaceMouth' in m.name and E('MOUTH_LIT'): kind='SKIN'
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
        SF=float(E('SKIN_FLAT',0))
        if kind=='SKIN' and SF>0:
            m2=nt.nodes.new('ShaderNodeMixRGB'); m2.inputs[0].default_value=SF
            nt.links.new(col,m2.inputs[1]); m2.inputs[2].default_value=(*[float(x) for x in E('SKIN_C','0.78,0.6,0.5').split(',')],1)
            col=m2.outputs[0]
        if kind=='SKIN' and E('LIP'):
            at=nt.nodes.new('ShaderNodeAttribute'); at.attribute_name='lip'
            m3=nt.nodes.new('ShaderNodeMixRGB'); nt.links.new(at.outputs['Fac'],m3.inputs[0]); nt.links.new(col,m3.inputs[1])
            m3.inputs[2].default_value=(*[float(x) for x in E('LIP_C','0.55,0.25,0.22').split(',')],1); col=m3.outputs[0]
    if col: nt.links.new(col,b.inputs['Base Color'])
    if kind=='SKIN':
        b.inputs['Roughness'].default_value=0.5; b.inputs['Subsurface Weight'].default_value=float(E('SSS',0.25)); b.subsurface_method=E('SSS_M','RANDOM_WALK')
        b.inputs['Subsurface Radius'].default_value=(1.0,0.35,0.2); b.inputs['Subsurface Scale'].default_value=0.03
    elif kind=='HAIR':
        b.inputs['Roughness'].default_value=float(E('HAIR_R',0.32)); b.inputs['Coat Weight'].default_value=float(E('HAIR_COAT',0.3)); b.inputs['Coat Roughness'].default_value=0.25
        b.inputs['Specular IOR Level'].default_value=float(E('HAIR_SPEC',0.5)); b.inputs['Anisotropic'].default_value=float(E('HAIR_ANI',0))
    else: b.inputs['Roughness'].default_value=0.7; b.inputs['Sheen Weight'].default_value=0.3
    for l in list(em.outputs[0].links): nt.links.new(b.outputs[0],l.to_socket)
# 1b) 얼굴 손질: 눈 작게, 코 세우기
def face_fix():
    f=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('Face')]
    if not f: return
    f=f[0]; me=f.data; mw=f.matrix_world; inv=mw.inverted()
    names={i:m.name for i,m in enumerate(me.materials)}
    part={}
    for p in me.polygons:
        for v in p.vertices: part.setdefault(v,set()).add(names[p.material_index])
    kb=me.shape_keys.key_blocks if me.shape_keys else None
    keys=list(kb) if kb else []
    EX,EZ=float(E('EYE_X',1)),float(E('EYE_Z',1)); NOSE=float(E('NOSE',0)); EYE_IN=float(E('EYE_IN',0))
    # 눈 조각 중심(좌·우)
    eyes=[v for v,ps in part.items() if any(k in n for n in ps for k in ('EyeIris','EyeWhite','EyeHighlight','FaceEyeline'))]
    cen={}
    for sd in (-1,1):
        vs=[mw@me.vertices[v].co for v in eyes if (mw@me.vertices[v].co).x*sd>0]
        if vs: cen[sd]=sum(vs,Vector())/len(vs)
    def move(v,fn):
        for k in keys:
            w=mw@k.data[v].co; k.data[v].co=inv@fn(w)
        me.vertices[v].co=inv@fn(mw@me.vertices[v].co)
    for v in eyes:
        w=mw@me.vertices[v].co; sd=1 if w.x>0 else -1; c=cen[sd]
        move(v,lambda q,c=c,sd=sd: Vector((c.x-sd*EYE_IN+(q.x-c.x)*EX, q.y, c.z+(q.z-c.z)*EZ)))
    IR=float(E('IRIS',1))
    if IR!=1:
        iv=[v for v,ps in part.items() if any(k in n for n in ps for k in ('EyeIris','EyeHighlight'))]
        for sd in (-1,1):
            vs=[v for v in iv if (mw@me.vertices[v].co).x*sd>0]
            c=sum((mw@me.vertices[v].co for v in vs),Vector())/len(vs)
            for v in vs: move(v,lambda q,c=c: Vector((c.x+(q.x-c.x)*IR,q.y,c.z+(q.z-c.z)*IR)))
    if NOSE:
        tipz=float(E('NOSE_Z',1.566)); topz=cen[1].z+0.002
        for v,ps in part.items():
            if not any('Face_00_SKIN' in n for n in ps): continue
            w=mw@me.vertices[v].co
            if w.y>-0.02: continue
            gx=math.exp(-(w.x/float(E('NOSE_W',0.010)))**2)
            if w.z>=tipz: pz=max(0,1-(w.z-tipz)/(topz-tipz))**1.3*0.75+ (0.25 if w.z-tipz<0.006 else 0)*(1-(w.z-tipz)/0.006 if w.z-tipz<0.006 else 0)
            else: pz=max(0,1-(tipz-w.z)/0.010)**2
            d=NOSE*gx*pz
            if d>1e-5: move(v,lambda q,d=d: Vector((q.x,q.y-d,q.z)))
if E('FACEFIX'): face_fix()
def jaw_lip():
    JAW=float(E('JAW',0)); CH=float(E('CHIN_UP',0))
    for o in bpy.data.objects:
        if o.type!='MESH' or not (o.name.startswith('Face') or o.name.startswith('Body')): continue
        me=o.data; mw=o.matrix_world; inv=mw.inverted()
        kb=list(me.shape_keys.key_blocks) if me.shape_keys else []
        def fn(q):
            if q.y>0.0 or q.z>1.536 or q.z<1.47: return q
            t=min(1,max(0,(1.536-q.z)/0.03)); t=t*t*(3-2*t)
            fy=min(1,max(0,-q.y/0.04))
            if q.z<1.5: t*=max(0,(q.z-1.47)/0.03)
            g=math.exp(-(q.x/0.025)**2)
            return Vector((q.x*(1+JAW*t*fy), q.y, q.z+CH*t*g*fy))
        BR=float(E('BROW',0)); CK=float(E('CHEEK',0))
        if (BR or CK) and o.name.startswith('Face'):
            parts={}
            names=[m.name for m in me.materials]
            for p in me.polygons:
                for vi in p.vertices: parts.setdefault(vi,set()).add(names[p.material_index])
            for v in me.vertices:
                if not any('Face_00_SKIN' in n for n in parts.get(v.index,())): continue
                def f2(q):
                    if q.y>-0.01: return q
                    fy=min(1,-q.y/0.05)
                    gb=math.exp(-((q.z-float(E('BROW_Z',1.636)))/0.008)**2)*math.exp(-((abs(q.x)-0.035)/0.028)**2)
                    gc=math.exp(-((q.z-1.58)/0.014)**2)*math.exp(-((abs(q.x)-0.058)/0.016)**2)
                    return Vector((q.x+math.copysign(CK*gc*0.6,q.x), q.y-(BR*gb+CK*gc)*fy, q.z))
                w=mw@v.co; n=f2(w)
                if (n-w).length>1e-6:
                    v.co=inv@n
                    for k in kb: k.data[v.index].co=inv@f2(mw@k.data[v.index].co)
        if JAW or CH:
            for v in me.vertices:
                w=mw@v.co; n=fn(w)
                if n!=w:
                    v.co=inv@n
                    for k in kb: k.data[v.index].co=inv@fn(mw@k.data[v.index].co)
        if E('LIP') and o.name.startswith('Face'):
            at=me.attributes.new('lip','FLOAT','POINT')
            mi=[i for i,m in enumerate(me.materials) if 'FaceMouth' in m.name][0]
            mv=set(vi for p in me.polygons if p.material_index==mi for vi in p.vertices)
            zs=[(mw@me.vertices[vi].co).z for vi in mv]; mz=(min(zs)+max(zs))/2+float(E('LIP_DZ',0))
            xs=[abs((mw@me.vertices[vi].co).x) for vi in mv]; lw=max(xs)*float(E('LIP_WK',0.65))
            for v in me.vertices:
                w=mw@v.co
                if w.y>-0.02: continue
                dz=w.z-mz
                h=0.0042 if dz>0 else 0.0062
                r=(w.x/lw)**2+(dz/h)**2
                at.data[v.index].value=max(0,min(1,(1-r)*2.2))*float(E('LIP',0.6))
jaw_lip()
if E('NORM'):
    for o in bpy.data.objects:
        if o.type=='MESH' and (o.name.startswith('Face') or o.name.startswith('Body')):
            bpy.context.view_layer.objects.active=o
            with bpy.context.temp_override(object=o,active_object=o):
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
            for p in o.data.polygons: p.use_smooth=True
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
SH=float(E('SHOULDER',0))
if SH:
    for nm,sd in (('J_Bip_L_Shoulder',1),('J_Bip_R_Shoulder',-1)):
        pb=arm.pose.bones[nm]; bpy.context.view_layer.update()
        wm=arm.matrix_world@pb.matrix
        x=1 if (arm.matrix_world@arm.pose.bones['J_Bip_L_UpperArm'].head).x>0 else -1
        pb.matrix=arm.matrix_world.inverted()@Matrix.Translation((sd*x*SH,0,0))@wm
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
K=float(E('KEY',170)); light('key',tuple(float(x) for x in E('KEYPOS','-1.5,-2.5,2.8').split(',')),K,1.5,(1,0.95,0.9)); light('fill',(2,-2,1.5),K*0.35,2.5,(0.8,0.85,1))
R=float(E('RIM',400)); light('rimL',(-1.5,2,2.4),R,0.8,(1,0.8,0.6)); light('rimR',(1.5,2,2.4),R,0.8,(0.7,0.8,1))
sc.render.engine='CYCLES'; sc.cycles.samples=int(os.environ.get('SPP',24)); sc.view_settings.view_transform='AgX'
cam=bpy.data.cameras.new('c'); c=bpy.data.objects.new('c',cam); sc.collection.objects.link(c); sc.camera=c
top=max((o.matrix_world@v.co).z for o in sc.objects if o.type=='MESH' and o.name in('Hair','Face') for v in o.data.vertices)
hz=top-0.12
for tag,res,lens,loc,tgt in (('full',(800,1200),50,(1.1,-3.6,1.1),(0,0,0.88)),('face',(800,1000),85,(0.35,-1.2,hz+0.02),(0,0,hz-0.05)),('head',(700,700),85,(0.18,-0.8,hz-0.01),(0,0,hz-0.03))):
    if E('ONLY') and tag not in E('ONLY').split(','): continue
    sc.render.resolution_x,sc.render.resolution_y=res; cam.lens=lens
    c.location=loc; c.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{argv[1]}_{tag}.png'; bpy.ops.render.render(write_still=True)
