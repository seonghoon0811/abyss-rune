"""파수꾼 한 벌 2차(실루엣 다시): 몸에 붙인 옷 + 긴 코트 자락 + 높은 깃 + 얇은 겹 어깨 + 잘록한 허리 + 장갑.
args: body.glb out_prefix [k=v]"""
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix
args=sys.argv[sys.argv.index('--')+1:]; SRC,OUT=args[0],args[1]
kv=dict(a.split('=') for a in args[2:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
body=[o for o in bpy.data.objects if o.type=='MESH' and len(o.data.vertices)>1000][0]
for o in list(bpy.data.objects):
    if o.type=='MESH' and o is not body: bpy.data.objects.remove(o)
names=[m.name for m in body.data.materials]
SHORT=int(kv.get('SHORT',0))
BB={b.name:(arm.matrix_world@b.head_local, arm.matrix_world@b.tail_local) for b in arm.data.bones}
bm=bmesh.new(); bm.from_mesh(body.data)
DL=bm.verts.layers.deform.active; GN={g.index:g.name for g in body.vertex_groups}
def gone(f):
    n=names[f.material_index]
    if n in ('hero_leather','hero_strap') and abs(f.calc_center_median().x)>0.3:
        dv=f.verts[0][DL]
        if dv and not GN[max(dv.items(),key=lambda kw:kw[1])[0]].startswith('lowerarm'): return False   # 손의 원래 가죽만 둠(손등 구멍 방지)
    if n in ('hero_cowl','hero_strap','hero_iron','hero_cloak'): return True
    if n=='hero_leather' and f.calc_center_median().z>0.62: return True   # 띠는 지우고 장화만
    if n=='hero_tunic' and f.calc_center_median().z<(BB['thigh_l'][0].z+0.06): return True
    if n=='hero_tunic' and SHORT:
        c=f.calc_center_median()
        for s_ in 'lr':
            h,t=BB['upperarm_'+s_]; d=t-h
            if (c-h).dot(d)/d.length_squared>0.42 and abs(c.x)>abs(h.x): return True
    return False
bmesh.ops.delete(bm,geom=[f for f in bm.faces if gone(f)],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.to_mesh(body.data); bm.free()
from mathutils.bvhtree import BVHTree
_sk=names.index('hero_mh_skin'); _me=body.data
_sf=[p for p in _me.polygons if p.material_index==_sk]
_bv=BVHTree.FromPolygons([v.co for v in _me.vertices],[p.vertices[:] for p in _sf])
_off={names.index('hero_tunic'):float(kv.get('TOFF',0.011)),names.index('hero_trousers'):float(kv.get('POFF',0.006))}
_vo={}
for p in _me.polygons:
    if p.material_index in _off:
        for i in p.vertices: _vo[i]=max(_vo.get(i,0),_off[p.material_index])
_skv={i for p in _sf for i in p.vertices}
_moved=0
for i,o_ in _vo.items():
    if i in _skv: continue
    v=_me.vertices[i]; hit=_bv.find_nearest(v.co)
    if hit[0] is None: continue
    d=(v.co-hit[0]).length
    if d>o_*1.05 and d<0.12:
        v.co=hit[0]+(v.co-hit[0]).normalized()*o_; _moved+=1
print('slim moved',_moved)
B={b.name:(arm.matrix_world@b.head_local, arm.matrix_world@b.tail_local) for b in arm.data.bones}
TX='/tmp/war/tex/'; RT='/home/user/abyss-rune/tools/blender/rune/tex/'
# ---------------- 재질 ----------------
def nm(name):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); return m,nt,nt.nodes.new('ShaderNodeOutputMaterial')
def img(nt,path,cs='Non-Color',vec=None,proj='FLAT'):
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(path); t.image.colorspace_settings.name=cs; t.projection=proj
    if proj=='BOX': t.projection_blend=0.3
    if vec is not None: nt.links.new(vec,t.inputs['Vector'])
    return t
def metal(name, base=(0.16,0.15,0.14), pattern=None, rough=0.36):
    """새긴 금속: 무늬 높이 → 홈은 어둡고 거칠게(때), 솟은 곳·모서리는 닳아 밝게"""
    m,nt,o=nm(name); b=nt.nodes.new('ShaderNodeBsdfPrincipled'); b.inputs['Metallic'].default_value=1.0
    uv=nt.nodes.new('ShaderNodeUVMap'); uv.uv_map='EUV'
    if pattern:
        h=img(nt,TX+pattern,vec=uv.outputs[0]); hv=h.outputs['Color']
    else:
        v=nt.nodes.new('ShaderNodeValue'); v.outputs[0].default_value=0.59; hv=v.outputs[0]
    # 잔 결(합금 스캔)
    tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(6,6,6)
    nt.links.new(tc.outputs['Object'],mp.inputs[0])
    al=img(nt,RT+'ancient_alloy_diff.jpg','sRGB',mp.outputs[0],'BOX')
    bw=nt.nodes.new('ShaderNodeRGBToBW'); nt.links.new(al.outputs['Color'],bw.inputs[0])
    # 홈 가림(높이 < 0.45 → 1)
    gr=nt.nodes.new('ShaderNodeMapRange'); gr.inputs['From Min'].default_value=0.5; gr.inputs['From Max'].default_value=0.32
    nt.links.new(hv,gr.inputs['Value'])
    # 닳음(곡률)
    geo=nt.nodes.new('ShaderNodeNewGeometry'); wr=nt.nodes.new('ShaderNodeMapRange'); wr.inputs['From Min'].default_value=0.53; wr.inputs['From Max'].default_value=0.6
    nt.links.new(geo.outputs['Pointiness'],wr.inputs['Value'])
    hi=nt.nodes.new('ShaderNodeMapRange'); hi.inputs['From Min'].default_value=0.62; hi.inputs['From Max'].default_value=0.85; nt.links.new(hv,hi.inputs['Value'])
    wear=nt.nodes.new('ShaderNodeMath'); wear.operation='MAXIMUM'; nt.links.new(wr.outputs[0],wear.inputs[0]); nt.links.new(hi.outputs[0],wear.inputs[1])
    # 색: 바탕 × 결 → 닳음 밝게 → 홈 어둡게
    c1=nt.nodes.new('ShaderNodeMix'); c1.data_type='RGBA'; c1.blend_type='MULTIPLY'; c1.inputs['Factor'].default_value=0.7
    c1.inputs[6].default_value=(*base,1); nt.links.new(al.outputs['Color'],c1.inputs[7])
    c2=nt.nodes.new('ShaderNodeMix'); c2.data_type='RGBA'; nt.links.new(wear.outputs[0],c2.inputs['Factor']); nt.links.new(c1.outputs[2],c2.inputs[6]); c2.inputs[7].default_value=(0.42,0.39,0.35,1)
    c3=nt.nodes.new('ShaderNodeMix'); c3.data_type='RGBA'; nt.links.new(gr.outputs[0],c3.inputs['Factor']); nt.links.new(c2.outputs[2],c3.inputs[6]); c3.inputs[7].default_value=(0.035,0.03,0.025,1)
    nt.links.new(c3.outputs[2],b.inputs['Base Color'])
    rr=nt.nodes.new('ShaderNodeMapRange'); rr.inputs['To Min'].default_value=rough-0.1; rr.inputs['To Max'].default_value=rough+0.14; nt.links.new(bw.outputs[0],rr.inputs['Value'])
    rg=nt.nodes.new('ShaderNodeMath'); rg.operation='MAXIMUM'; nt.links.new(rr.outputs[0],rg.inputs[0]); nt.links.new(gr.outputs[0],rg.inputs[1])
    rw=nt.nodes.new('ShaderNodeMix'); rw.inputs['Factor'].default_value=0.0; nt.links.new(wear.outputs[0],rw.inputs['Factor']); nt.links.new(rg.outputs[0],rw.inputs[2]); rw.inputs[3].default_value=0.22
    nt.links.new(rw.outputs[0],b.inputs['Roughness'])
    bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Distance'].default_value=0.004; bp.inputs['Strength'].default_value=1.0; nt.links.new(hv,bp.inputs['Height'])
    nn=nt.nodes.new('ShaderNodeNormalMap'); nn.inputs['Strength'].default_value=0.35
    an=img(nt,RT+'ancient_alloy_nor.jpg','Non-Color',mp.outputs[0],'BOX'); nt.links.new(an.outputs['Color'],nn.inputs['Color']); nt.links.new(nn.outputs[0],bp.inputs['Normal'])
    nt.links.new(bp.outputs[0],b.inputs['Normal'])
    nt.links.new(b.outputs[0],o.inputs[0]); return m
def leather(name,col,rough=0.55,scale=7,sheen=0.0):
    m,nt,o=nm(name); b=nt.nodes.new('ShaderNodeBsdfPrincipled')
    tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale,)*3; nt.links.new(tc.outputs['Object'],mp.inputs[0])
    st=img(nt,RT+'ancient_stone_diff.jpg','sRGB',mp.outputs[0],'BOX')
    bw=nt.nodes.new('ShaderNodeRGBToBW'); nt.links.new(st.outputs['Color'],bw.inputs[0])
    cr=nt.nodes.new('ShaderNodeMapRange'); cr.inputs['To Min'].default_value=0.55; cr.inputs['To Max'].default_value=1.35; nt.links.new(bw.outputs[0],cr.inputs['Value'])
    mul=nt.nodes.new('ShaderNodeVectorMath'); mul.operation='SCALE'; mul.inputs[0].default_value=col; nt.links.new(cr.outputs[0],mul.inputs['Scale'])
    nt.links.new(mul.outputs[0],b.inputs['Base Color'])
    rr=nt.nodes.new('ShaderNodeMapRange'); rr.inputs['To Min'].default_value=rough-0.15; rr.inputs['To Max'].default_value=rough+0.15; nt.links.new(bw.outputs[0],rr.inputs['Value']); nt.links.new(rr.outputs[0],b.inputs['Roughness'])
    nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=260; nz.inputs['Detail'].default_value=6; nz.inputs['Roughness'].default_value=0.7
    nt.links.new(tc.outputs['Object'],nz.inputs['Vector'])
    vo=nt.nodes.new('ShaderNodeTexVoronoi'); vo.feature='DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value=180; nt.links.new(tc.outputs['Object'],vo.inputs['Vector'])
    hh=nt.nodes.new('ShaderNodeMath'); hh.operation='MULTIPLY_ADD'; nt.links.new(vo.outputs['Distance'],hh.inputs[0]); hh.inputs[1].default_value=2.0; nt.links.new(nz.outputs['Fac'],hh.inputs[2])
    bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Distance'].default_value=0.0006; nt.links.new(hh.outputs[0],bp.inputs['Height']); nt.links.new(bp.outputs[0],b.inputs['Normal'])
    # 닳은 곳(곡률) 밝게
    geo=nt.nodes.new('ShaderNodeNewGeometry'); wr=nt.nodes.new('ShaderNodeMapRange'); wr.inputs['From Min'].default_value=0.5; wr.inputs['From Max'].default_value=0.58; wr.inputs['To Min'].default_value=1.0; wr.inputs['To Max'].default_value=1.6
    nt.links.new(geo.outputs['Pointiness'],wr.inputs['Value'])
    m2=nt.nodes.new('ShaderNodeVectorMath'); m2.operation='SCALE'; nt.links.new(mul.outputs[0],m2.inputs[0]); nt.links.new(wr.outputs[0],m2.inputs['Scale'])
    nt.links.new(m2.outputs[0],b.inputs['Base Color'])
    b.inputs['Sheen Weight'].default_value=sheen
    nt.links.new(b.outputs[0],o.inputs[0]); return m
M_CHEST=metal('w_chest',pattern='engrave_chest.png')
M_BAND=metal('w_band',pattern='engrave_band.png')
M_PLAIN=metal('w_plain',rough=0.38)
M_RIM=metal('w_rim',base=(0.36,0.35,0.33),rough=0.42)
M_LEA=leather('w_leather',(0.07,0.038,0.02),0.48,7,0.2)
M_LEA2=leather('w_leather_dk',(0.035,0.024,0.018),0.6,7,0.0)
M_CLOTH=leather('w_cloth',(0.03,0.029,0.03),0.8,14,0.5)
def quilt(name,col):
    m=leather(name,col,0.8,12,0.5); nt=m.node_tree
    b=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]; bp=[n for n in nt.nodes if n.type=='BUMP'][0]
    tc=[n for n in nt.nodes if n.type=='TEX_COORD'][0]
    wv=nt.nodes.new('ShaderNodeTexWave'); wv.wave_type='BANDS'; wv.bands_direction='Z'; wv.wave_profile='SIN'; wv.inputs['Scale'].default_value=20; wv.inputs['Distortion'].default_value=1.5; wv.inputs['Detail'].default_value=3
    nt.links.new(tc.outputs['Object'],wv.inputs['Vector'])
    pw=nt.nodes.new('ShaderNodeMath'); pw.operation='POWER'; pw.inputs[1].default_value=0.35; nt.links.new(wv.outputs['Fac'],pw.inputs[0])
    b2=nt.nodes.new('ShaderNodeBump'); b2.inputs['Distance'].default_value=0.004; b2.inputs['Strength'].default_value=0.5
    nt.links.new(pw.outputs[0],b2.inputs['Height']); nt.links.new(bp.outputs[0],b2.inputs['Normal']); nt.links.new(b2.outputs[0],b.inputs['Normal'])
    return m
M_QUILT=quilt('w_quilt',(0.03,0.027,0.025))
def twill(name,col):
    m=leather(name,col,0.72,16,0.08); nt=m.node_tree
    b=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]; bp=[n for n in nt.nodes if n.type=='BUMP'][0]; tc=[n for n in nt.nodes if n.type=='TEX_COORD'][0]
    wv=nt.nodes.new('ShaderNodeTexWave'); wv.wave_type='BANDS'; wv.bands_direction='DIAGONAL'; wv.inputs['Scale'].default_value=420; nt.links.new(tc.outputs['Object'],wv.inputs['Vector'])
    b2=nt.nodes.new('ShaderNodeBump'); b2.inputs['Distance'].default_value=0.0004; nt.links.new(wv.outputs['Fac'],b2.inputs['Height']); nt.links.new(bp.outputs[0],b2.inputs['Normal']); nt.links.new(b2.outputs[0],b.inputs['Normal'])
    return m
M_COAT=twill('w_coat',(0.022,0.021,0.022))
M_COAT2=twill('w_coat_in',(0.05,0.018,0.012))
M_ALLOY=metal('w_alloy',base=(0.36,0.35,0.33),rough=0.42)
M_IRON=metal('w_iron',base=(0.07,0.07,0.075),pattern='engrave_band.png',rough=0.44)
M_CHEST=metal('w_chest',base=(0.07,0.07,0.075),pattern='engrave_chest.png',rough=0.42)
for i,n in enumerate(names):
    if n=='hero_tunic': body.data.materials[i]=M_COAT; body.data.materials.append(M_LEA)
    elif n=='hero_trousers': body.data.materials[i]=M_CLOTH
    elif n=='hero_leather': body.data.materials[i]=M_LEA2
# 튜닉 허리 아래는 가죽 치마
_zb=[b for b in arm.data.bones if b.name=='thigh_l'][0]; _zh=(arm.matrix_world@_zb.head_local).z+0.05
_ti=names.index('hero_tunic'); _li=len(body.data.materials)-1
for p in body.data.polygons:
    if p.material_index==_ti and (body.matrix_world@p.center).z<_zh: p.material_index=_li
names=names+['hero_tunic']
# 치마를 판으로 가름(틈 6개) — 톱니가 나서 기본 끔
_bm=bmesh.new(); _bm.from_mesh(body.data); _ys=[]
_cut=[]
for f in _bm.faces:
    if not int(kv.get('SLITS',0)) or f.material_index!=_li: continue
    c=f.calc_center_median()
    if c.z>_zh-0.11: continue
    a=math.degrees(math.atan2(c.y-0.03,c.x))
    for a0 in (-125,-55,0,55,125,180,-180):
        if abs(a-a0)<5.5: _cut.append(f); break
bmesh.ops.delete(_bm,geom=_cut,context='FACES'); _bm.to_mesh(body.data); _bm.free()
# ---------------- 도구 ----------------
vg={g.index:g.name for g in body.vertex_groups}
def dom(i):
    v=body.data.vertices[i]
    return vg[max(v.groups,key=lambda g:g.weight).group] if v.groups else None
SKIN=names.index('hero_mh_skin') if 'hero_mh_skin' in names else -1
def shell(name,pick,off,thick,mat,rim=M_RIM,uvf=None,subd=1,relax=8,mats_from=('hero_mh_skin','hero_tunic'),smooth=3,ridge=0.0,trim=0.0,rivet=0.0):
    me=body.data; okm={i for i,n in enumerate(names) if n in mats_from}
    sel=[p for p in me.polygons if p.material_index in okm and pick(p)]
    if not sel: print('EMPTY',name); return None
    bm=bmesh.new(); vmap={}
    for p in sel:
        vs=[]
        for i in p.vertices:
            if i not in vmap:
                v=me.vertices[i]; vmap[i]=bm.verts.new(v.co+v.normal*off)
            vs.append(vmap[i])
        try: bm.faces.new(vs)
        except ValueError: pass
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=0.004)
    # 섬 정리
    seen=set(); isl=[]
    for f in bm.faces:
        if f in seen: continue
        st=[f]; cur=[]; seen.add(f)
        while st:
            g=st.pop(); cur.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen: seen.add(h); st.append(h)
        isl.append(cur)
    big=max(len(c) for c in isl)
    bmesh.ops.delete(bm,geom=[f for c in isl if len(c)<big*0.2 for f in c],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    # 안쪽도 매끈하게(몸 잔주름 지움)
    for _ in range(smooth): bmesh.ops.smooth_vert(bm,verts=[v for v in bm.verts if not v.is_boundary],factor=0.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
    if smooth>3:  # 편 만큼 줄어든 부피를 바깥으로 되돌림
        bm.normal_update()
        for v in bm.verts: v.co+=v.normal*off*0.35
    if ridge:
        for v in bm.verts:
            if v.co.y<0.05: v.co.y-=ridge*math.exp(-(v.co.x/0.03)**2)
    for _ in range(relax):
        np_={}
        for v in bm.verts:
            if not v.is_boundary: continue
            nb=[e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb)==2: np_[v]=v.co*0.4+(nb[0].co+nb[1].co)*0.3
        for v,c in np_.items(): v.co=c
    subd=min(subd,int(kv.get('SUBD',1)))
    if subd: bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=subd,use_grid_fill=True,smooth=1.0)
    mesh=bpy.data.meshes.new(name); bm.to_mesh(mesh); bm.free()
    ob=bpy.data.objects.new(name,mesh); bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world=body.matrix_world.copy()
    mesh.materials.append(mat); mesh.materials.append(rim)
    if uvf: set_uv(ob,uvf)
    if trim: add_trim(ob,trim,rivet,thick)
    finish(ob,thick)
    return ob
TRIMS=[]
def add_trim(ob,r,rivet,thick):
    me=ob.data; bm=bmesh.new(); bm.from_mesh(me); bm.normal_update()
    bnd=[e for e in bm.edges if e.is_boundary]
    # 가장자리 고리들
    left=set(bnd); loops=[]
    while left:
        e=left.pop(); chain=[e.verts[0],e.verts[1]]
        grow=True
        while grow:
            grow=False
            for e2 in list(left):
                if chain[-1] in e2.verts:
                    chain.append(e2.other_vert(chain[-1])); left.discard(e2); grow=True; break
        loops.append(chain)
    for ch in loops:
        if len(ch)<6: continue
        pts=[ob.matrix_world@(v.co+v.normal*(thick*0.75)) for v in ch]
        cd=bpy.data.curves.new(ob.name+'_trim','CURVE'); cd.dimensions='3D'; cd.bevel_depth=r; cd.bevel_resolution=int(kv.get('TRES',2))
        sp=cd.splines.new('POLY'); sp.points.add(len(pts)-1)
        for p,c in zip(sp.points,pts): p.co=(*c,1)
        sp.use_cyclic_u=(ch[0]==ch[-1])
        co=bpy.data.objects.new(ob.name+'_trim',cd); bpy.context.scene.collection.objects.link(co)
        cd.materials.append(M_RIM); TRIMS.append(co)
        if rivet:
            acc=0.0; last=pts[0]
            for p in pts[1:]:
                acc+=(p-last).length; last=p
                if acc>rivet:
                    acc=0.0; bpy.ops.mesh.primitive_uv_sphere_add(radius=0.006,segments=int(kv.get('RSEG',10)),ring_count=int(kv.get('RRING',6)),location=p)
                    rv=bpy.context.active_object; rv.data.materials.append(M_RIM); TRIMS.append(rv)
    bm.free()
def set_uv(ob,f):
    me=ob.data; uvl=me.uv_layers.new(name='EUV')
    for l in me.loops: uvl.data[l.index].uv=f(ob.matrix_world@me.vertices[l.vertex_index].co)
def finish(ob,thick,bev=0.0025):
    so=ob.modifiers.new('t','SOLIDIFY'); so.thickness=thick; so.offset=1.0; so.use_rim=True; so.material_offset_rim=1; so.use_even_offset=False; so.use_quality_normals=True
    bv=ob.modifiers.new('b','BEVEL'); bv.width=bev; bv.segments=int(kv.get('BSEG',2)); bv.limit_method='ANGLE'; bv.harden_normals=False
    for p in ob.data.polygons: p.use_smooth=True
    if 'EUV' not in ob.data.uv_layers: ob.data.uv_layers.new(name='EUV')
def wc(p): return body.matrix_world@p.center
zhip=B['thigh_l'][0].z; zneck=B['neck_01'][0].z; zsh=B['upperarm_l'][0].z; zs3=B['spine_03'][0].z; zs2=B['spine_02'][0].z
TORSO={'spine_01','spine_02','spine_03','pelvis','clavicle_l','clavicle_r','neck_01'}
print('Z hip',zhip,'s2',zs2,'s3',zs3,'sh',zsh,'neck',zneck)
# 가슴판: 명치 아래 조금 ~ 목 아래, 앞뒤
print('Z hip',zhip,'s2',zs2,'s3',zs3,'sh',zsh,'neck',zneck)
zc0=zs2+0.02
pieces=[]; pieces_skin=[]
ARMS=set()
for s_ in 'lr':
    ARMS|={'upperarm_'+s_,'lowerarm_'+s_,'hand_'+s_}|{g for g in vg.values() if g.endswith('_'+s_) and any(k in g for k in ('index','middle','ring','pinky','thumb'))}
def girth2(z,band=0.015,excl=ARMS):
    xs=[];ys=[]
    for v in body.data.vertices:
        c=body.matrix_world@v.co
        if abs(c.z-z)<band and dom(v.index) not in excl: xs.append(abs(c.x)); ys.append(c.y)
    return (max(xs),min(ys),max(ys)) if xs else (0.1,-0.1,0.1)
# 1) 가슴판: 가슴 윗부분만, 얇게, 가운데 등줄 + 흰 합금 테
zp0=zs2+0.03
chest_uv=lambda c: ((c.x+0.21)/0.42, (c.z-(zc0-0.02))/0.42)
def pick_chest(p):
    c=wc(p); d=dom(p.vertices[0])
    if d not in TORSO or c.z<zp0 or c.z>zneck-0.035: return False
    if abs(c.x)>0.16 or c.y>0.03: return False
    if c.z>zsh-0.04 and abs(c.x)>0.12: return False
    return True
chest=shell('chest',pick_chest,0.015,0.005,M_CHEST,rim=M_ALLOY,uvf=chest_uv,mats_from=('hero_tunic',),smooth=int(kv.get('SM',30)),ridge=0.008,trim=0.0035,rivet=0.0)
# 2) 허리 조임 가죽(코르셋 띠) — 잘록하게
def pick_cor(p):
    c=wc(p); d=dom(p.vertices[0])
    return d in TORSO and zhip+0.05<c.z<zs2+0.04
cors=shell('corset',pick_cor,0.005,0.005,M_LEA2,rim=M_ALLOY,mats_from=('hero_tunic',),smooth=10,trim=0.0025)
# 3) 높은 깃(앞이 트인 둥근 깃, 위로 벌어짐)
def collar_mesh():
    nh=B['neck_01'][0]; cy=nh.y+0.008; rx=float(kv.get('CRX',0.072)); ry=float(kv.get('CRY',0.078))
    bm=bmesh.new(); U,V=40,6; g=[]
    for j in range(V+1):
        t=j/V; z=zneck-0.05+float(kv.get('CH',0.115))*t; fl=1.0+0.18*t**1.5
        row=[]
        for i in range(U+1):
            a=math.radians(-90+float(kv.get('CGAP',6)))+math.radians(360-2*float(kv.get('CGAP',6)))*i/U
            row.append(bm.verts.new((rx*fl*math.cos(a),cy+ry*fl*math.sin(a)+0.012*t,z)))
        g.append(row)
    for j in range(V):
        for i in range(U): bm.faces.new((g[j][i],g[j][i+1],g[j+1][i+1],g[j+1][i]))
    bm.normal_update()
    if sum(f.normal.dot(Vector((f.calc_center_median().x,f.calc_center_median().y-cy,0))) for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    me=bpy.data.meshes.new('collar'); bm.to_mesh(me); bm.free(); ob=bpy.data.objects.new('collar',me); bpy.context.scene.collection.objects.link(ob)
    me.materials.append(M_COAT); me.materials.append(M_ALLOY)
    add_trim(ob,0.003,0,0.004); finish(ob,0.004,0.0015); return ob
collar=collar_mesh()
# 4) 얇은 겹 어깨: 어깨 살에 붙게(세 장), 흰 합금 테
def lame_band(name,h,ax,t0,t1,r0,r1,th0,th1,ridge=0.004,U=None,V=None,mat=None,trim=0.0025):
    U=U or int(kv.get('LU',36)); V=V or max(3,int(kv.get('LV',8))//2)
    up=Vector((0,0,1)); up=(up-ax*up.dot(ax)).normalized(); fw=ax.cross(up).normalized()
    bm=bmesh.new(); g=[]
    for j in range(V+1):
        f=j/V; t=t0+(t1-t0)*f; r=r0+(r1-r0)*f; row=[]
        for i in range(U+1):
            th=th0+(th1-th0)*i/U
            rr=r+ridge*math.exp(-(th/0.18)**2)
            row.append(bm.verts.new(h+ax*t+(up*math.cos(th)+fw*math.sin(th))*rr))
        g.append(row)
    for j in range(V):
        for i in range(U): bm.faces.new((g[j][i],g[j][i+1],g[j+1][i+1],g[j+1][i]))
    bm.normal_update()
    if sum(f.normal.dot(f.calc_center_median()-(h+ax*(f.calc_center_median()-h).dot(ax))) for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat or M_IRON); me.materials.append(M_ALLOY)
    uvl=me.uv_layers.new(name='EUV')
    for l in me.loops:
        i=l.vertex_index; uvl.data[l.index].uv=((i%(U+1))/U*3.0,(i//(U+1))/V*0.45)
    if trim: add_trim(ob,trim,0,0.004)
    finish(ob,0.004,0.0015); return ob
for s,sg in (('l',1),('r',-1)):
    h,t=B['upperarm_'+s]; d=t-h; L2=d.length; dn=d.normalized()
    for k,(f0,f1,off,zc) in enumerate(((-0.28,0.2,0.016,-0.035),(0.12,0.4,0.022,-0.02))):
        def pp(p,h=h,dn=dn,L2=L2,s=s,f0=f0,f1=f1,zc=zc):
            c=wc(p); f=(c-h).dot(dn)/L2
            return dom(p.vertices[0]) in ('upperarm_'+s,'clavicle_'+s,'spine_03') and f0<f<f1 and c.z>h.z+zc and abs(c.x)>0.1
        o_=shell(f'paul_{s}{k}',pp,off,0.005,M_IRON,rim=M_ALLOY,uvf=lambda c,h=h:(math.atan2(c.y,c.z-h.z)/math.pi,(c.x-h.x)*4),relax=6,mats_from=('hero_tunic',),smooth=12,trim=0.003,rivet=0.035)
        if o_: pieces_skin.append(o_)
# 5) 팔목(얇게 붙은 판) + 장갑
for s in 'lr':
    h,t=B['lowerarm_'+s]; d=t-h; L2=d.length; dn=d.normalized()
    def pb(p,h=h,dn=dn,L2=L2,s=s):
        c=wc(p); f=(c-h).dot(dn)/L2
        return dom(p.vertices[0]) in ('lowerarm_'+s,'hand_'+s) and 0.45<f<1.04
    br=shell('brac_'+s,pb,0.006,0.004,M_IRON,rim=M_ALLOY,uvf=lambda c,h=h,dn=dn:(math.atan2(c.y,c.z-h.z)/math.pi,(c-h).dot(dn)*3),relax=4,mats_from=('hero_tunic','hero_mh_skin'),trim=0.0022)
    if br: pieces_skin.append(br)
    HAND={'hand_'+s}|{g for g in vg.values() if g.endswith('_'+s) and any(k in g for k in ('index','middle','ring','pinky','thumb'))}
    def pg(p,HAND=HAND,h=h,dn=dn,L2=L2,s=s):
        if dom(p.vertices[0]) in HAND: return True
        c=wc(p); return dom(p.vertices[0])=='lowerarm_'+s and (c-h).dot(dn)/L2>0.86
    gl=shell('glove_'+s,pg,0.0035,0.0015,M_LEA2,rim=M_LEA2,relax=0,subd=0,mats_from=('hero_mh_skin','hero_tunic','hero_leather','hero_strap'),smooth=0)
    if gl: pieces_skin.append(gl)
    for j in range(5):
        z0=0.22+0.06*j
        def pl(p,z0=z0,s=s):
            c=wc(p); return (c.x>0)==(s=='l') and z0<c.z<z0+0.014
        o_=shell(f'lace_{s}{j}',pl,0.004,0.003,M_LEA,M_LEA,subd=1,relax=2,mats_from=('hero_leather',))
        if o_: pieces_skin.append(o_)
# 6) 허리띠 하나 + 합금 버클
zb1=zhip+0.06; gx,gy0,gy1=girth2(zb1)
def ring_belt(name,z,rx,ry,w,mat,tilt=0.0,yoff=0.0):
    bm=bmesh.new(); seg=64; g=[]
    for j in (0,1):
        row=[]
        for i in range(seg):
            a=2*math.pi*i/seg; x=math.cos(a)*rx; y=math.sin(a)*ry+yoff
            row.append(bm.verts.new((x,y,z+(j-0.5)*w+tilt*x)))
        g.append(row)
    for i in range(seg): bm.faces.new((g[0][i],g[0][(i+1)%seg],g[1][(i+1)%seg],g[1][i]))
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); ob=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat); me.materials.append(mat); finish(ob,0.005,0.0015); return ob
pieces.append((ring_belt('belt1',zb1,gx+0.014,(gy1-gy0)/2+0.014,0.035,M_LEA,yoff=(gy0+gy1)/2),'pelvis'))
bpy.ops.mesh.primitive_cube_add(size=1,location=(0,gy0-0.016,zb1)); bk=bpy.context.active_object; bk.scale=(0.045,0.008,0.045)
bpy.ops.object.transform_apply(scale=True); bk.data.materials.append(M_ALLOY); bk.data.materials.append(M_ALLOY); finish(bk,0.0,0.004); bk.modifiers.remove(bk.modifiers['t'])
pieces.append((bk,'pelvis'))
# 7) 긴 코트 자락: 앞이 트이고 옆·뒤가 갈라져 흐름, 흰 합금 테두리
def coat_skirt():
    ztop=zhip+0.075; zbot=float(kv.get('CZB',0.36)); V=int(kv.get('CV',40))
    rows=[]; prev=None
    for j in range(V+1):
        t=j/V; z=ztop+(zbot-ztop)*t
        gx_,f_,b_=girth2(z,0.02)
        if prev:
            gx_=max(gx_,prev[0]); f_=min(f_,prev[1]); b_=max(b_,prev[2])
        prev=(gx_,f_,b_); rows.append((t,z,gx_,f_,b_))
    obs=[]
    CUT=[0,180,270]   # 옆(왼)·옆(오른)·앞 — 뒤는 한 장
    def gap(c,t):
        if c==270: return 4+20*t**1.2
        if c==90: return 0.0 if t<0.45 else 3+5*(t-0.45)/0.55
        return 0.0 if t<0.3 else 2.5+6*(t-0.3)/0.7
    NC=len(CUT)
    for k in range(NC):
        c0,c1=CUT[k],CUT[(k+1)%NC]+(360 if k==NC-1 else 0)
        bm=bmesh.new(); g=[]; U=int(kv.get('CU',30))*(2 if c1-c0>=180 else 1)
        for (t,z,gx_,f_,b_) in rows:
            m=0.022+0.012*t
            FL=float(kv.get('CFL',1.0)); rx=gx_+m+0.07*FL*t**1.1; cy=(f_+b_)/2; ry=(b_-f_)/2+m+0.05*FL*t**1.1
            a0=c0+gap(c0,t); a1=c1-gap(CUT[(k+1)%NC],t)
            row=[]
            for i in range(U+1):
                a=math.radians(a0+(a1-a0)*i/U)
                fold=1+0.035*t*math.sin(a*7+1.3)
                row.append(bm.verts.new((rx*fold*math.cos(a),cy+ry*fold*math.sin(a),z+0.012*t*math.sin(a*5))))
            g.append(row)
        for j in range(len(rows)-1):
            for i in range(U): bm.faces.new((g[j][i],g[j][i+1],g[j+1][i+1],g[j+1][i]))
        bm.normal_update()
        if sum(f.normal.dot(Vector((f.calc_center_median().x,f.calc_center_median().y,0))) for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
        me=bpy.data.meshes.new(f'coat{k}'); bm.to_mesh(me); bm.free(); ob=bpy.data.objects.new(f'coat{k}',me); bpy.context.scene.collection.objects.link(ob)
        me.materials.append(M_COAT); me.materials.append(M_ALLOY)
        if int(kv.get('CLOTH',1)):
            pg=ob.vertex_groups.new(name='pin'); pg.add([v.index for v in me.vertices if v.co.z>ztop-0.03],1.0,'REPLACE')
            cm=ob.modifiers.new('cloth','CLOTH'); cs=cm.settings; cs.vertex_group_mass='pin'; cs.quality=6; cs.mass=0.25
            cs.tension_stiffness=12; cs.compression_stiffness=12; cs.bending_stiffness=float(kv.get('CBEND',0.6)); cs.shear_stiffness=6
            cm.collision_settings.distance_min=0.006; cm.collision_settings.use_self_collision=False
            CLOTHS.append(ob)
        else:
            add_trim(ob,0.0018,0,0.004); finish(ob,0.004,0.0015)
        # 안감은 짙은 적갈색
        obs.append(ob)
    return obs
CLOTHS=[]
if int(kv.get('CLOTH',1)):
    col=body.modifiers.new('col','COLLISION'); body.collision.thickness_outer=0.008
coat=coat_skirt()
if CLOTHS:
    sc0=bpy.context.scene; sc0.frame_start=1; sc0.frame_end=int(kv.get('CF',40))
    for o in CLOTHS: o.modifiers['cloth'].point_cache.frame_end=sc0.frame_end
    for f in range(1,sc0.frame_end+1): sc0.frame_set(f)
    dg_=bpy.context.evaluated_depsgraph_get()
    for o in CLOTHS:
        nm_=bpy.data.meshes.new_from_object(o.evaluated_get(dg_)); o.modifiers.clear(); old=o.data; o.data=nm_
        for v in o.vertex_groups[:]: o.vertex_groups.remove(v)
        for p in o.data.polygons: p.use_smooth=True
        sd=o.modifiers.new('sub','SUBSURF'); sd.levels=1; sd.render_levels=1
        with bpy.context.temp_override(object=o,active_object=o): bpy.ops.object.modifier_apply(modifier='sub')
        add_trim(o,0.0018,0,0.004); finish(o,0.004,0.0015)
    sc0.frame_set(1)
    body.modifiers.remove(body.modifiers['col'])
pieces_skin+=coat+[chest,cors,collar]

# ---------------- 뼈에 붙이기 ----------------
def bind_rigid(ob,bone):
    ob.parent=arm
    g=ob.vertex_groups.new(name=bone); g.add(list(range(len(ob.data.vertices))),1.0,'REPLACE')
    am=ob.modifiers.new('arm','ARMATURE'); am.object=arm
def bind_skin(ob):
    ob.parent=arm
    dt=ob.modifiers.new('dt','DATA_TRANSFER'); dt.object=body; dt.use_vert_data=True; dt.data_types_verts={'VGROUP_WEIGHTS'}
    dt.vert_mapping='NEAREST'; dt.layers_vgroup_select_src='ALL'; dt.layers_vgroup_select_dst='NAME'
    with bpy.context.temp_override(object=ob,active_object=ob): bpy.ops.object.datalayout_transfer(modifier='dt')
    with bpy.context.temp_override(object=ob,active_object=ob): bpy.ops.object.modifier_apply(modifier='dt')
    am=ob.modifiers.new('arm','ARMATURE'); am.object=arm
    with bpy.context.temp_override(object=ob,active_object=ob): bpy.ops.object.modifier_move_to_index(modifier='arm',index=0)
bpy.ops.object.select_all(action='DESELECT')
for t in TRIMS:
    t.select_set(True)
bpy.context.view_layer.objects.active=TRIMS[0]
bpy.ops.object.convert(target='MESH'); bpy.ops.object.join(); trims=bpy.context.active_object; trims.name='trims'
for p in trims.data.polygons: p.use_smooth=True
for o in [trims]+pieces_skin: bind_skin(o)
for o,b in pieces: bind_rigid(o,b)
# ---------------- 자세 ----------------
bpy.context.view_layer.update()
POSE=kv.get('POSE','stand')
for side,sg in (('l',1),('r',-1)):
    pb=arm.pose.bones['upperarm_'+side]; lb=arm.pose.bones['lowerarm_'+side]
    h=pb.head.copy(); e=lb.head.copy()
    q=(e-h).normalized().rotation_difference(Vector((0.3*sg,0.05,-1)).normalized())
    pb.matrix=Matrix.Translation(h)@q.to_matrix().to_4x4()@Matrix.Translation(-h)@pb.matrix; bpy.context.view_layer.update()
    h2=lb.head.copy(); hd=arm.pose.bones['hand_'+side].head.copy()
    q2=(hd-h2).normalized().rotation_difference(Vector((0.12*sg,-0.25,-1)).normalized())
    lb.matrix=Matrix.Translation(h2)@q2.to_matrix().to_4x4()@Matrix.Translation(-h2)@lb.matrix; bpy.context.view_layer.update()
act=bpy.data.actions.new('stand'); arm.animation_data_create(); arm.animation_data.action=act
for pb in arm.pose.bones:
    pb.keyframe_insert('rotation_quaternion',frame=1); pb.keyframe_insert('location',frame=1)
# ---------------- 무대 ----------------
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=int(kv.get('S',64)); sc.cycles.use_denoising=True
sc.view_settings.view_transform='Khronos PBR Neutral'; sc.view_settings.look='None'
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.012,0.012,0.015,1)
def L(name,loc,e,col,size,tgt=(0,0,1.1)):
    l=bpy.data.lights.new(name,'AREA'); l.energy=e; l.color=col; l.size=size; o=bpy.data.objects.new(name,l); sc.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
L('key',(-2.0,-2.6,2.8),420,(1.0,0.9,0.78),1.6)
L('fill',(2.4,-2.2,1.4),90,(0.7,0.78,1.0),3.0)
L('rim_l',(-1.6,2.2,2.2),140,(1.0,0.75,0.5),1.0)
L('rim_r',(1.8,2.0,1.8),110,(0.75,0.82,1.0),1.0)
bpy.ops.mesh.primitive_plane_add(size=10); fl=bpy.context.active_object; fl.data.materials.append(leather('floor',(0.03,0.03,0.03),0.7,2.5))
cam=bpy.data.cameras.new('c'); cam.lens=int(kv.get('LENS',60)); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
sc.render.resolution_x=int(kv.get('W',720)); sc.render.resolution_y=int(kv.get('H',1080))
views=kv.get('V','front:0,q:30,back:180,close:20').split(',')
for vw in views:
    tag,ang=vw.split(':'); a=math.radians(float(ang)); D=4.4; tz=0.98; cz=1.12
    if tag=='close': D=1.7; tz=1.42; cz=1.5
    co.location=(math.sin(a)*D,-math.cos(a)*D,cz); co.rotation_euler=(Vector((0,0,tz))-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{OUT}_{tag}.png'; bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT+'.blend')
print('DONE')
