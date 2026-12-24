# 파수꾼 2벌: 짧고 층 있는 차림 — 속옷(천) + 가죽 조끼 + 허리 아래 짧은 가죽 자락 넷(천 시뮬) + 겹판 어깨받이·팔받이(금속) + 장갑·장화(가죽) + 무릎 덮개 + 허리띠·가슴 띠 불씨 다섯 + 선 깃
import bpy, bmesh, sys, math, os, numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]
P=dict(HEM=0.24,COFF=0.010,SEED=3,SIM=1,SF=50,BEND=1.5,PAUL=1.0)
for s in a[2:]: k,v=s.split('='); P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=src)
body=bpy.data.objects['BodyMesh_9.001']; me=body.data; mw=body.matrix_world
names=[g.name for g in body.vertex_groups]
def cat(n):
    for k,c in (('toe','foot'),('ankle','calf'),('wrist','lowerarm'),('pinky','hand'),('ring_','hand'),('middle','hand'),('index','hand'),('thumb','hand'),('hand','hand'),('ball','foot'),('foot','foot'),('calf','calf'),('thigh','thigh'),('lowerarm','lowerarm'),('upperarm','upperarm'),('clavicle','torso'),('spine','torso'),('pelvis','torso'),('neck','neck'),('head','neck')):
        if n.startswith(k) or k in n: return c
    return 'torso'
cats=['hand','foot','calf','thigh','lowerarm','upperarm','torso','neck']; ci={c:i for i,c in enumerate(cats)}
gc=np.array([ci[cat(n)] for n in names]); NV=len(me.vertices); Wt=np.zeros((NV,len(cats)))
for v in me.vertices:
    for g in v.groups: Wt[v.index,gc[g.group]]+=g.weight
dom=Wt.argmax(1)
CO=np.array([mw@v.co for v in me.vertices]); NO=np.array([(mw.to_3x3()@v.normal).normalized() for v in me.vertices]); Z=CO[:,2]
def zq(c,q): return np.quantile(CO[dom==ci[c],2],q)
z_knee=zq('calf',0.98); z_ankle=zq('calf',0.0); z_hip=zq('thigh',0.98); z_neck=CO[dom==ci['torso'],2].max()-0.01; z_waist=z_hip+0.10
la=CO[dom==ci['lowerarm']]; ax_lo=np.abs(la[:,0])
ua=CO[dom==ci['upperarm']]; sh_z=ua[:,2].max()
print('Z knee %.3f hip %.3f waist %.3f neck %.3f shoulder %.3f'%(z_knee,z_hip,z_waist,z_neck,sh_z))
# ---------- 재질: 천 / 가죽 / 금속 / 불씨 ----------
def node_mat(name,col,kind,emit=None,col2=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; L=nt.links
    tc0=nt.nodes.new('ShaderNodeNewGeometry'); tc=type('T',(),{'outputs':{'Object':tc0.outputs['Position']}})()
    nz=nt.nodes.new('ShaderNodeTexNoise'); L.new(tc.outputs['Object'],nz.inputs['Vector'])
    bp=nt.nodes.new('ShaderNodeBump'); L.new(bp.outputs[0],b.inputs['Normal'])
    cr=nt.nodes.new('ShaderNodeMix'); cr.data_type='RGBA'; cr.inputs[6].default_value=(*col,1); cr.inputs[7].default_value=(*(col2 or [c*1.6 for c in col]),1)
    L.new(nz.outputs['Fac'],cr.inputs[0]); L.new(cr.outputs[2],b.inputs['Base Color'])
    rr=nt.nodes.new('ShaderNodeMapRange'); L.new(nz.outputs['Fac'],rr.inputs[0]); L.new(rr.outputs[0],b.inputs['Roughness'])
    if kind=='cloth':   # 고운 직물 결 + 거친 무광
        nz.inputs['Scale'].default_value=30; wv=nt.nodes.new('ShaderNodeTexWave'); wv.wave_type='BANDS'; wv.inputs['Scale'].default_value=900; L.new(tc.outputs['Object'],wv.inputs['Vector'])
        wv2=nt.nodes.new('ShaderNodeTexWave'); wv2.wave_type='BANDS'; wv2.bands_direction='Y'; wv2.inputs['Scale'].default_value=900; L.new(tc.outputs['Object'],wv2.inputs['Vector'])
        ad=nt.nodes.new('ShaderNodeMath'); ad.operation='ADD'; L.new(wv.outputs['Fac'],ad.inputs[0]); L.new(wv2.outputs['Fac'],ad.inputs[1]); L.new(ad.outputs[0],bp.inputs['Height'])
        bp.inputs['Strength'].default_value=0.25; bp.inputs['Distance'].default_value=0.0006; rr.inputs[3].default_value=0.78; rr.inputs[4].default_value=0.92
        b.inputs['Sheen Weight'].default_value=0.25; b.inputs['Sheen Tint'].default_value=(*[min(1,c*3) for c in col],1)
    elif kind in ('leather','brig'):   # 가죽 낟알 + 무광, 모서리 닳음
        nz.inputs['Scale'].default_value=12; vo=nt.nodes.new('ShaderNodeTexVoronoi'); vo.inputs['Scale'].default_value=260; L.new(tc.outputs['Object'],vo.inputs['Vector'])
        h=vo.outputs['Distance']
        if kind=='brig':   # 가로 판 이음 + 이음 위 징
            sep=nt.nodes.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Object'],sep.inputs[0])
            mz=nt.nodes.new('ShaderNodeMath'); mz.operation='MULTIPLY'; mz.inputs[1].default_value=1/0.055; L.new(sep.outputs[2],mz.inputs[0])
            fr=nt.nodes.new('ShaderNodeMath'); fr.operation='PINGPONG'; fr.inputs[1].default_value=0.5; L.new(mz.outputs[0],fr.inputs[0])
            sm=nt.nodes.new('ShaderNodeMapRange'); sm.inputs[1].default_value=0.0; sm.inputs[2].default_value=0.12; L.new(fr.outputs[0],sm.inputs[0])
            rv=nt.nodes.new('ShaderNodeTexVoronoi'); rv.inputs['Scale'].default_value=36; L.new(tc.outputs['Object'],rv.inputs['Vector'])
            rd=nt.nodes.new('ShaderNodeMapRange'); rd.inputs[1].default_value=0.0; rd.inputs[2].default_value=0.16; rd.inputs[3].default_value=1.0; rd.inputs[4].default_value=0.0; L.new(rv.outputs['Distance'],rd.inputs[0])
            rm=nt.nodes.new('ShaderNodeMath'); rm.operation='MULTIPLY'; L.new(rd.outputs[0],rm.inputs[0])
            inv=nt.nodes.new('ShaderNodeMath'); inv.operation='SUBTRACT'; inv.inputs[0].default_value=1; L.new(sm.outputs[0],inv.inputs[1]); L.new(inv.outputs[0],rm.inputs[1])
            hh=nt.nodes.new('ShaderNodeMath'); hh.operation='ADD'; L.new(sm.outputs[0],hh.inputs[0])
            hv=nt.nodes.new('ShaderNodeMath'); hv.operation='MULTIPLY'; hv.inputs[1].default_value=0.05; L.new(vo.outputs['Distance'],hv.inputs[0]); L.new(hv.outputs[0],hh.inputs[1])
            h2=nt.nodes.new('ShaderNodeMath'); h2.operation='ADD'; L.new(hh.outputs[0],h2.inputs[0]); L.new(rm.outputs[0],h2.inputs[1]); h=h2.outputs[0]
            bp.inputs['Distance'].default_value=0.003; bp.inputs['Strength'].default_value=0.7
            # 징은 금속 빛
            L.new(rm.outputs[0],b.inputs['Metallic'])
        else:
            bp.inputs['Strength'].default_value=0.18; bp.inputs['Distance'].default_value=0.0008
        L.new(h,bp.inputs['Height'])
        rr.inputs[3].default_value=0.55; rr.inputs[4].default_value=0.80
    elif kind=='metal':   # 어두운 합금: 금속, 긁힘, 거칠기 얼룩
        b.inputs['Metallic'].default_value=1.0; nz.inputs['Scale'].default_value=8; nz.inputs['Detail'].default_value=10
        sc_=nt.nodes.new('ShaderNodeTexWave'); sc_.inputs['Scale'].default_value=180; sc_.inputs['Distortion'].default_value=25; L.new(tc.outputs['Object'],sc_.inputs['Vector'])
        L.new(sc_.outputs['Fac'],bp.inputs['Height']); bp.inputs['Strength'].default_value=0.05; bp.inputs['Distance'].default_value=0.0004
        rr.inputs[3].default_value=0.38; rr.inputs[4].default_value=0.62
    if kind in ('leather','brig','metal'):
        ge=nt.nodes.new('ShaderNodeNewGeometry'); cr2=nt.nodes.new('ShaderNodeMapRange'); cr2.inputs[1].default_value=0.52; cr2.inputs[2].default_value=0.62
        L.new(ge.outputs['Pointiness'],cr2.inputs[0]); mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'
        L.new(cr2.outputs[0],mx.inputs[0]); L.new(cr.outputs[2],mx.inputs[6]); mx.inputs[7].default_value=(*[min(1,c*3.2+0.03) for c in col],1); L.new(mx.outputs[2],b.inputs['Base Color'])
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=8.0
    return m
M_UNDER=node_mat('cloth_under',(0.020,0.021,0.025),'cloth')
M_TABARD=node_mat('cloth_tabard',(0.045,0.016,0.010),'cloth',col2=(0.07,0.025,0.014))
M_BRIG=node_mat('brig',(0.030,0.018,0.012),'brig',col2=(0.06,0.036,0.022))
M_PANTS=node_mat('cloth_pants',(0.030,0.029,0.031),'cloth')
M_LEATH=node_mat('leather',(0.034,0.020,0.013),'leather',col2=(0.07,0.042,0.026))
M_LEATH2=node_mat('leather_dark',(0.016,0.012,0.010),'leather',col2=(0.035,0.025,0.02))
M_METAL=node_mat('alloy_dark',(0.085,0.082,0.08),'metal',col2=(0.20,0.19,0.18))
M_TRIM=node_mat('alloy_trim',(0.38,0.27,0.15),'metal',col2=(0.55,0.42,0.26))
M_EMBER=node_mat('ember',(0.05,0.02,0.01),'leather',emit=(1.0,0.33,0.08))
def piece(name,vsel,off,thick,mat,smooth=2,sub=1,lap=0,src=None):
    srcm=src.data if src else me; smw=src.matrix_world if src else mw
    bm=bmesh.new(); bm.from_mesh(srcm); keep=set(np.nonzero(vsel)[0].tolist())
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not all(v.index in keep for v in f.verts)],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    m2=bpy.data.meshes.new(name); bm.to_mesh(m2); bm.free()
    ob=bpy.data.objects.new(name,m2); bpy.context.scene.collection.objects.link(ob); ob.matrix_world=smw.copy()
    for p in m2.polygons: p.use_smooth=True
    m2.materials.append(mat); s=smw.to_scale()[0]
    if lap: ls=ob.modifiers.new('ls','LAPLACIANSMOOTH'); ls.iterations=lap; ls.lambda_factor=0.6; ls.use_volume_preserve=True
    if smooth: sm=ob.modifiers.new('sm','SMOOTH'); sm.iterations=smooth; sm.factor=0.6
    dp=ob.modifiers.new('off','DISPLACE'); dp.direction='NORMAL'; dp.strength=off/s; dp.mid_level=0
    so=ob.modifiers.new('so','SOLIDIFY'); so.thickness=thick/s; so.offset=1; so.use_even_offset=False; so.use_rim=True
    if sub: s_=ob.modifiers.new('sub','SUBSURF'); s_.levels=sub; s_.render_levels=sub
    return ob
# ---------- 속옷(천): 몸통·긴 소매, 바지 ----------
wrist_cut=np.quantile(ax_lo,0.80)
under=((dom==ci['torso'])&(Z>z_waist-0.10))|(dom==ci['upperarm'])|((dom==ci['lowerarm'])&(np.abs(CO[:,0])<wrist_cut))
piece('Out_under',under,0.006,0.002,M_UNDER,smooth=1)
pants=(dom==ci['thigh'])|((dom==ci['torso'])&(Z<z_waist+0.02))|((dom==ci['calf'])&(Z>z_ankle+0.05))
piece('Out_pants',pants,0.004,0.002,M_PANTS)
# ---------- 가죽 조끼: 몸통만, 어깨 아래까지 ----------
vest=(dom==ci['torso'])&(Z>z_waist-0.07)&(Z<z_neck-0.02)&~((np.abs(CO[:,0])>0.16)&(Z>sh_z-0.06))
vo_=piece('Out_vest',vest,0.011,0.007,M_BRIG,smooth=0,lap=20); vo_.data.materials.append(M_TRIM); vo_.modifiers['so'].material_offset_rim=1
# ---------- 어깨 덮개(짧은 가죽 망토 깃): 목 둘레~어깨 윗면, 살갗 비침 막음 ----------
fmo=bpy.data.objects.get('FaceMesh_8.001')
FW=np.array([fmo.matrix_world@v.co for v in fmo.data.vertices])
fsel=(FW[:,2]>z_neck-0.05)&(FW[:,2]<z_neck+0.075)&~((np.abs(FW[:,0])<0.075)&(FW[:,2]>z_neck+0.005))
piece('Out_under_top',fsel,0.006,0.002,M_UNDER,smooth=1,src=fmo)
mo=piece('Out_mantle',fsel,0.018,0.005,M_LEATH2,smooth=2,lap=10,src=fmo); mo.data.materials.append(M_TRIM); mo.modifiers['so'].material_offset_rim=1
# ---------- 장갑(가죽) ----------
glove=(dom==ci['hand'])|((dom==ci['lowerarm'])&(np.abs(CO[:,0])>np.quantile(ax_lo,0.88)))
piece('Out_gloves',glove,0.0025,0.0015,M_LEATH2,smooth=0)
# ---------- 팔받이(가죽 + 금속판): 아래팔 바깥 ----------
brace=(dom==ci['lowerarm'])&(np.abs(CO[:,0])>np.quantile(ax_lo,0.45))&(np.abs(CO[:,0])<np.quantile(ax_lo,0.86))
piece('Out_bracer',brace,0.010,0.003,M_LEATH,smooth=1)
braceM=brace&(CO[:,2]>np.median(CO[brace,2])-0.005)   # 위쪽(바깥) 절반 금속판
piece('Out_bracerplate',braceM,0.016,0.003,M_METAL,smooth=2)
# ---------- 어깨받이: 어깨 둥근 면을 위에서 아래로 세 겹 판 ----------
for sgn in (1,-1):
    sel_sh=((dom==ci['upperarm'])|(dom==ci['torso']))&(np.sign(CO[:,0])==sgn)&(np.abs(CO[:,0])>0.12)&(Z>sh_z-0.17)
    zt=CO[sel_sh,2].max()
    for k in range(4):
        z_hi=zt-0.038*k+0.012; z_lo=zt-0.038*k-0.07
        band=sel_sh&(Z<z_hi)&(Z>z_lo)
        if k>0: band=band&(np.abs(CO[:,0])>0.16)
        o=piece(f'Out_paul{sgn}_{k}',band,(0.030-0.005*k)*P['PAUL'],0.005,M_METAL,smooth=3)
        # 판 끝을 금빛 테로
        o.data.materials.append(M_TRIM); so=o.modifiers['so']; so.material_offset_rim=1
# ---------- 허리 아래 짧은 가죽 자락: 앞·뒤·양옆 넷 (천 시뮬) ----------
sel=(Z>z_waist-0.03)&(Z<z_waist+0.03)&(dom==ci['torso'])
hip=CO[(Z>z_hip-0.05)&(Z<z_hip+0.05)&((dom==ci['torso'])|(dom==ci['thigh']))]
cy=hip[:,1].mean(); rx=np.abs(hip[:,0]).max()+0.025; ry=(hip[:,1].max()-hip[:,1].min())/2+0.025
w=CO[sel]; wrx=np.abs(w[:,0]).max()+0.022; wry=(w[:,1].max()-w[:,1].min())/2+0.022; wcy=(w[:,1].max()+w[:,1].min())/2
z0=z_waist-0.03; z1=z0-P['HEM']
panels=[(0,0.46),(math.pi/2,0.40),(math.pi,0.52),(3*math.pi/2,0.40)]   # 가운데 각, 반폭(rad)
rng=np.random.default_rng(int(P['SEED'])); NR=18; NT=28
for pi_,(c0,hw) in enumerate(panels):
    bm=bmesh.new(); rows=[]
    L_=P['HEM']*(1.25 if pi_==2 else (1.1 if pi_==0 else 0.95))
    for k in range(NR+1):
        t=k/NR; z=z0-L_*t
        th_hip=min(1.0,(z0-z)/(z0-z_hip+1e-6))
        ax=wrx+(rx-wrx)*min(1,th_hip)+0.03*t; ay=wry+(ry-wry)*min(1,th_hip)+0.02*t; yc=wcy+(cy-wcy)*min(1,th_hip)
        row=[]
        for j in range(NT+1):
            th=c0-hw+2*hw*j/NT
            x=math.sin(th)*ax; y=yc-math.cos(th)*ay
            row.append(bm.verts.new((x,y,z)))
        rows.append(row)
    for k in range(NR):
        for j in range(NT): bm.faces.new((rows[k][j],rows[k][j+1],rows[k+1][j+1],rows[k+1][j]))
    for f in bm.faces:
        c_=f.calc_center_median()
        if f.normal.dot(Vector((c_.x,c_.y-cy,0)))<0: f.normal_flip()
    ms=bpy.data.meshes.new(f'Out_flap{pi_}'); bm.to_mesh(ms); bm.free()
    fl=bpy.data.objects.new(f'Out_flap{pi_}',ms); bpy.context.scene.collection.objects.link(fl)
    for p in ms.polygons: p.use_smooth=True
    ms.materials.append(M_LEATH); ms.materials.append(M_LEATH2); ms.materials.append(M_TRIM)
    if P['SIM']:
        vg=fl.vertex_groups.new(name='pin'); vg.add(list(range((NT+1)*2)),1.0,'REPLACE')
        if not body.modifiers.get('col'):
            body.modifiers.new('col','COLLISION'); body.collision.thickness_outer=0.012; body.collision.cloth_friction=5
        cl=fl.modifiers.new('cloth','CLOTH'); cs=cl.settings; cs.vertex_group_mass='pin'; cs.quality=8; cs.mass=0.6
        cs.tension_stiffness=60; cs.compression_stiffness=60; cs.shear_stiffness=30; cs.bending_stiffness=P['BEND']; cs.air_damping=2
        cl.collision_settings.distance_min=0.006
        sc=bpy.context.scene; sc.frame_start=1; sc.frame_end=int(P['SF']); cl.point_cache.frame_end=sc.frame_end
        for f in range(1,sc.frame_end+1): sc.frame_set(f)
        dg=bpy.context.evaluated_depsgraph_get(); m3=bpy.data.meshes.new_from_object(fl.evaluated_get(dg)); fl.modifiers.clear(); fl.data=m3; sc.frame_set(1)
    for p_ in fl.data.polygons:
        kk=p_.index//NT; jj=p_.index%NT
        if kk>=NR-1 or jj<1 or jj>=NT-1: p_.material_index=2
    so=fl.modifiers.new('so','SOLIDIFY'); so.thickness=0.005; so.offset=-1; so.material_offset=1; so.material_offset_rim=2; so.use_rim=True
    s_=fl.modifiers.new('sub','SUBSURF'); s_.levels=1; s_.render_levels=1
if body.modifiers.get('col'): body.modifiers.remove(body.modifiers['col'])
# ---------- 장화(가죽) + 무릎 덮개(금속) ----------
def loft(name,slices,mat,n=48,pw=2.6):
    bm=bmesh.new(); rows=[]
    for (c,ax,ay,z,axis) in slices:
        row=[]
        for j in range(n):
            t=2*math.pi*j/n; cs_=math.cos(t); sn=math.sin(t); sx=math.copysign(abs(sn)**(2/pw),sn); sy=math.copysign(abs(cs_)**(2/pw),cs_)
            p=Vector((c[0]+sx*ax,c[1]+sy*ay,z)) if axis=='z' else Vector((c[0]+sx*ax,z,c[1]+sy*ay)); row.append(bm.verts.new(p))
        rows.append(row)
    for k in range(len(rows)-1):
        for j in range(n): bm.faces.new((rows[k][j],rows[k][(j+1)%n],rows[k+1][(j+1)%n],rows[k+1][j]))
    bm.faces.new(rows[-1][::-1]); bm.faces.new(rows[0]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    mm=bpy.data.meshes.new(name); bm.to_mesh(mm); bm.free(); o=bpy.data.objects.new(name,mm); bpy.context.scene.collection.objects.link(o)
    for p in mm.polygons: p.use_smooth=True
    mm.materials.append(mat); s_=o.modifiers.new('sub','SUBSURF'); s_.levels=2; s_.render_levels=2
    return o
z_btop=z_knee-0.05
for sgn in (1,-1):
    leg=(np.sign(CO[:,0])==sgn); sl=[]
    for z in np.linspace(z_ankle+0.02,z_btop,14):
        q=CO[leg&(np.abs(Z-z)<0.012)&((dom==ci['calf'])|(dom==ci['foot']))]
        if len(q)<6: continue
        c=((q[:,0].max()+q[:,0].min())/2,(q[:,1].max()+q[:,1].min())/2); sl.append((c,(q[:,0].max()-q[:,0].min())/2+0.011,(q[:,1].max()-q[:,1].min())/2+0.011,z,'z'))
    c,ax,ay,z,_=sl[-1]; sl.append((c,ax+0.008,ay+0.008,z+0.015,'z')); loft(f'Out_bootshaft{sgn}',sl,M_LEATH)
    ft=CO[leg&(dom==ci['foot'])]; y0,y1=ft[:,1].min()-0.012,ft[:,1].max()+0.008; fl_=[]
    for y in np.linspace(y1,y0,16):
        q=ft[np.abs(ft[:,1]-y)<0.01]
        if len(q)<4: continue
        hi=q[:,2].max()+0.010; fl_.append((((q[:,0].max()+q[:,0].min())/2,hi/2),(q[:,0].max()-q[:,0].min())/2+0.011,hi/2,y,'y'))
    c,ax,ay,y,_=fl_[-1]; fl_.append(((c[0],c[1]*0.85),ax*0.6,ay*0.55,y-0.012,'y')); c,ax,ay,y,_=fl_[0]; fl_.insert(0,((c[0],c[1]),ax*0.8,ay*0.9,y+0.008,'y'))
    loft(f'Out_bootfoot{sgn}',fl_,M_LEATH2,pw=3.2)
    kn=CO[leg&(np.abs(Z-z_knee)<0.03)]; kc=Vector((kn[:,0].mean(),kn[:,1].min()-0.004,z_knee-0.01))
    lc=CO[leg&(np.abs(Z-z_knee)<0.08)]; lcy=(lc[:,1].max()+lc[:,1].min())/2
    for kk,(a_,b_,o_) in enumerate(((-0.065,0.035,0.022),(0.03,0.075,0.016),(-0.11,-0.06,0.016))):
        ks=leg&((dom==ci['calf'])|(dom==ci['thigh']))&(Z>z_knee+a_)&(Z<z_knee+b_)&(CO[:,1]<lcy-0.005)
        o=piece(f'Out_knee{sgn}_{kk}',ks,o_,0.004,M_METAL,smooth=3); o.data.materials.append(M_TRIM); o.modifiers['so'].material_offset_rim=1
def ring(name,z,rx_,ry_,yc_,w_,th,m,n=96,flare=0.0):
    bm=bmesh.new(); r0=[];r1=[]
    for j in range(n):
        t=2*math.pi*j/n; r0.append(bm.verts.new((math.sin(t)*(rx_+flare),yc_-math.cos(t)*(ry_+flare*0.8),z-w_/2))); r1.append(bm.verts.new((math.sin(t)*rx_,yc_-math.cos(t)*ry_,z+w_/2)))
    for j in range(n): bm.faces.new((r0[j],r0[(j+1)%n],r1[(j+1)%n],r1[j]))
    mm=bpy.data.meshes.new(name); bm.to_mesh(mm); bm.free(); o=bpy.data.objects.new(name,mm); bpy.context.scene.collection.objects.link(o)
    for p in mm.polygons: p.use_smooth=True
    mm.materials.append(m); so=o.modifiers.new('so','SOLIDIFY'); so.thickness=th; so.offset=1; return o
# ---------- 장화 접힌 목 + 끈 둘 ----------
for sgn in (1,-1):
    leg=(np.sign(CO[:,0])==sgn)
    for zz,fl_,w_,m_ in ((z_btop+0.005,0.022,0.055,M_LEATH),(z_btop-0.12,0.004,0.022,M_LEATH2),(z_ankle+0.12,0.004,0.022,M_LEATH2)):
        q=CO[leg&(np.abs(Z-zz)<0.015)]
        cx=(q[:,0].max()+q[:,0].min())/2; cy_=(q[:,1].max()+q[:,1].min())/2
        r=ring(f'Out_bootring{sgn}_{zz:.2f}',zz,(q[:,0].max()-q[:,0].min())/2+0.014,(q[:,1].max()-q[:,1].min())/2+0.014,cy_,w_,0.005,m_,flare=fl_); r.location.x=cx
        if fl_<0.01:
            bpy.ops.mesh.primitive_cube_add(size=1,location=(cx+sgn*((q[:,0].max()-q[:,0].min())/2+0.02),cy_,zz)); bk=bpy.context.object; bk.name=f'Out_bootbuckle{sgn}_{zz:.2f}'; bk.scale=(0.006,0.024,0.026); bk.data.materials.append(M_TRIM)
# ---------- 앞뒤 긴 천 자락(무릎 위까지, 뒤가 더 김) ----------
for pi_,(c0,hw,LL) in enumerate(((0,0.50,z0-z_knee-0.10),(math.pi,0.70,z0-z_knee+0.02))):
    bm=bmesh.new(); rows=[]; NR2=24; NT2=20
    for k in range(NR2+1):
        t=k/NR2; z=z0-0.01-LL*t; th_hip=min(1.0,(z0-z)/(z0-z_hip+1e-6))
        ax=wrx-0.004+(rx-wrx)*th_hip+0.05*t; ay=wry-0.004+(ry-wry)*th_hip+0.04*t; yc=wcy+(cy-wcy)*th_hip
        row=[bm.verts.new((math.sin(c0-hw+2*hw*j/NT2)*ax,yc-math.cos(c0-hw+2*hw*j/NT2)*ay,z)) for j in range(NT2+1)]; rows.append(row)
    for k in range(NR2):
        for j in range(NT2): bm.faces.new((rows[k][j],rows[k][j+1],rows[k+1][j+1],rows[k+1][j]))
    for f in bm.faces:
        c_=f.calc_center_median()
        if f.normal.dot(Vector((c_.x,c_.y-cy,0)))<0: f.normal_flip()
    ms=bpy.data.meshes.new(f'Out_tabard{pi_}'); bm.to_mesh(ms); bm.free(); tb=bpy.data.objects.new(f'Out_tabard{pi_}',ms); bpy.context.scene.collection.objects.link(tb)
    for p in ms.polygons: p.use_smooth=True
    ms.materials.append(M_TABARD); ms.materials.append(M_EMBER if False else M_TRIM)
    if P['SIM']:
        vg=tb.vertex_groups.new(name='pin'); vg.add(list(range((NT2+1)*2)),1.0,'REPLACE')
        body.modifiers.new('col','COLLISION'); body.collision.thickness_outer=0.012
        cl=tb.modifiers.new('cloth','CLOTH'); cs=cl.settings; cs.vertex_group_mass='pin'; cs.quality=8; cs.mass=0.3; cs.bending_stiffness=0.3; cs.air_damping=2
        sc=bpy.context.scene; sc.frame_end=int(P['SF']); cl.point_cache.frame_end=sc.frame_end
        for f in range(1,sc.frame_end+1): sc.frame_set(f)
        dg=bpy.context.evaluated_depsgraph_get(); m3=bpy.data.meshes.new_from_object(tb.evaluated_get(dg)); tb.modifiers.clear(); tb.data=m3; sc.frame_set(1)
        body.modifiers.remove(body.modifiers['col'])
    for p_ in tb.data.polygons:
        if p_.index//NT2>=NR2-2: p_.material_index=1
    so=tb.modifiers.new('so','SOLIDIFY'); so.thickness=0.003; so.offset=-1; so.use_rim=True
    s_=tb.modifiers.new('sub','SUBSURF'); s_.levels=1; s_.render_levels=1
# ---------- 허리띠·버클 ----------
ring('Out_belt',z0+0.01,wrx+0.004,wry+0.004,wcy,0.05,0.006,M_LEATH2)
bpy.ops.mesh.primitive_cube_add(size=1,location=(0,wcy-wry-0.012,z0+0.01)); b_=bpy.context.object; b_.name='Out_buckle'; b_.scale=(0.055,0.010,0.045); b_.data.materials.append(M_TRIM)
bv=b_.modifiers.new('bv','BEVEL'); bv.width=0.005; bv.segments=2
bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,radius=0.011,location=(0,wcy-wry-0.019,z0+0.01)); e=bpy.context.object; e.name='Out_buckle_ember'; e.scale=(1,0.5,1); e.data.materials.append(M_EMBER)
for k,ang in enumerate((1.1,-1.1,2.0)):
    px=math.sin(ang)*(wrx+0.03); py=wcy-math.cos(ang)*(wry+0.03)
    bpy.ops.mesh.primitive_cube_add(size=1,location=(px,py,z0-0.02),rotation=(0,0,-ang)); pu=bpy.context.object; pu.name=f'Out_pouch{k}'; pu.scale=(0.075,0.035,0.075)
    pu.data.materials.append(M_LEATH); bv=pu.modifiers.new('bv','BEVEL'); bv.width=0.012; bv.segments=3
    bpy.ops.mesh.primitive_cube_add(size=1,location=(px-math.sin(ang)*0.004,py+math.cos(ang)*0.004-0.0,z0+0.005),rotation=(0,0,-ang)); fl2=bpy.context.object; fl2.name=f'Out_pouchlid{k}'; fl2.scale=(0.08,0.04,0.03)
    fl2.data.materials.append(M_LEATH2); bv=fl2.modifiers.new('bv','BEVEL'); bv.width=0.008; bv.segments=2
# ---------- 가슴 띠 + 불씨 다섯 ----------
cs=CO[(dom==ci['torso'])&(Z>z_waist)&(Z<z_neck)]
pA=np.array([0.11,0,z_neck-0.04]); pB=np.array([-0.14,0,z0+0.05]); pts=[]
for k in range(41):
    t=k/40; p=pA*(1-t)+pB*t
    m_=(np.abs(CO[:,0]-p[0])<0.012)&(np.abs(CO[:,2]-p[2])<0.012)&(CO[:,1]<cy)&(dom==ci['torso'])
    if m_.sum()==0: continue
    i=np.nonzero(m_)[0][CO[m_,1].argmin()]; pts.append(Vector(CO[i])+Vector(NO[i])*0.022)
for _ in range(6): pts=[pts[0]]+[(pts[i-1]+pts[i]*2+pts[i+1])/4 for i in range(1,len(pts)-1)]+[pts[-1]]
bm=bmesh.new(); prev=None
for k,p in enumerate(pts):
    tg=(pts[min(k+1,len(pts)-1)]-pts[max(k-1,0)]).normalized(); sd=tg.cross(Vector((0,-1,0))).normalized()*0.02
    v0=bm.verts.new(p-sd); v1=bm.verts.new(p+sd)
    if prev: bm.faces.new((prev[0],prev[1],v1,v0))
    prev=(v0,v1)
ms=bpy.data.meshes.new('Out_strap'); bm.to_mesh(ms); bm.free(); st=bpy.data.objects.new('Out_strap',ms); bpy.context.scene.collection.objects.link(st)
for p in ms.polygons: p.use_smooth=True
ms.materials.append(M_LEATH2); so=st.modifiers.new('so','SOLIDIFY'); so.thickness=0.004; so.offset=1
for k in range(5):
    p=pts[int(len(pts)*(0.18+0.13*k))]
    bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=0.012,depth=0.006,location=p+Vector((0,-0.004,0)),rotation=(math.pi/2,0,0)); s1=bpy.context.object; s1.name=f'Out_socket{k}'; s1.data.materials.append(M_TRIM)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,radius=0.007,location=p+Vector((0,-0.008,0))); e1=bpy.context.object; e1.name=f'Out_ember{k}'; e1.scale=(1,0.5,1); e1.data.materials.append(M_EMBER if k<3 else M_METAL)
# ---------- 선 깃(속옷 천) ----------
nm=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh_8')]
if nm:
    F_=np.array([nm[0].matrix_world@v.co for v in nm[0].data.vertices]); nk=F_[(F_[:,2]>z_neck+0.03)&(F_[:,2]<z_neck+0.06)&(np.abs(F_[:,0])<0.07)]
    ncy=nk[:,1].mean(); nrx=np.abs(nk[:,0]).max()+0.010; nry=(nk[:,1].max()-nk[:,1].min())/2+0.010
    c=ring('Out_collar',z_neck+0.03,nrx,nry,ncy,0.06,0.004,M_LEATH,flare=0.025); s_=c.modifiers.new('sub','SUBSURF'); s_.levels=2
fmo=bpy.data.objects.get('FaceMesh_8.001')
if fmo:   # 얼굴 바탕 메시의 어깨·가슴 살갗이 옷 위로 비치던 것: 목 아래는 지움(몸 목과 겹치는 데까지만 남김)
    bm=bmesh.new(); bm.from_mesh(fmo.data); fw=fmo.matrix_world
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if (fw@v.co).z<z_neck-0.025],context='VERTS'); bm.to_mesh(fmo.data); bm.free()
bpy.ops.wm.save_as_mainfile(filepath=dst); print('OUTFIT2 OK')
