# 파수꾼 한 벌(새 비율 메타휴먼 몸 위): 몸에 붙은 바지·장화·장갑 + 긴 외투(몸통·소매 껍데기 + 허리 아래 펼친 자락, 앞 트임) + 허리띠 + 불씨 다섯 가슴 띠 + 선 깃
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector, noise
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]
P=dict(HEM=0.40,FLARE=0.55,FOLD=0.012,NF=11,GAP=14,GAPB=26,BOOT=0.10,COFF=0.013,SEED=3)
for s in a[2:]: k,v=s.split('='); P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=src)
body=bpy.data.objects['BodyMesh_9.001']; me=body.data; mw=body.matrix_world
names=[g.name for g in body.vertex_groups]
def cat(n):
    for k,c in (('toe','foot'),('ankle','calf'),('wrist','lowerarm'),('pinky','hand'),('ring_','hand'),('middle','hand'),('index','hand'),('thumb','hand'),('hand','hand'),('bigtoe','foot'),('littletoe','foot'),('ball','foot'),('foot','foot'),('calf','calf'),('thigh','thigh'),('lowerarm','lowerarm'),('upperarm','upperarm'),('clavicle','torso'),('spine','torso'),('pelvis','torso'),('neck','neck'),('head','neck')):
        if n.startswith(k) or k in n: return c
    return 'torso'
cats=['hand','foot','calf','thigh','lowerarm','upperarm','torso','neck']; ci={c:i for i,c in enumerate(cats)}
gc=np.array([ci[cat(n)] for n in names])
NV=len(me.vertices); Wt=np.zeros((NV,len(cats)))
for v in me.vertices:
    for g in v.groups: Wt[v.index,gc[g.group]]+=g.weight
dom=Wt.argmax(1)
CO=np.array([mw@v.co for v in me.vertices]); NO=np.array([(mw.to_3x3()@v.normal).normalized() for v in me.vertices])
print({c:int((dom==ci[c]).sum()) for c in cats})
def zq(c,q): return np.quantile(CO[dom==ci[c],2],q)
z_knee=zq('calf',0.98); z_ankle=zq('calf',0.0); z_hip=zq('thigh',0.98); z_neck=CO[dom==ci['torso'],2].max()-0.01
z_waist=z_hip+0.10
print('Z knee',z_knee,'hip',z_hip,'waist',z_waist,'neck',z_neck)
def piece(name,vsel,off,thick,mat,smooth=2,sub=1):
    bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    keep=set(np.nonzero(vsel)[0].tolist())
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not all(v.index in keep for v in f.verts)],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    for v in bm.verts:
        i=v.index
    m2=bpy.data.meshes.new(name); bm.to_mesh(m2); bm.free()
    ob=bpy.data.objects.new(name,m2); bpy.context.scene.collection.objects.link(ob); ob.matrix_world=mw.copy()
    for p in m2.polygons: p.use_smooth=True
    m2.materials.clear(); m2.materials.append(mat)
    if smooth:
        sm=ob.modifiers.new('sm','SMOOTH'); sm.iterations=smooth; sm.factor=0.6
    dp=ob.modifiers.new('off','DISPLACE'); dp.direction='NORMAL'; dp.strength=off/ mw.to_scale()[0]; dp.mid_level=0
    so=ob.modifiers.new('so','SOLIDIFY'); so.thickness=thick/mw.to_scale()[0]; so.offset=1; so.use_even_offset=False; so.use_rim=True
    if sub: s_=ob.modifiers.new('sub','SUBSURF'); s_.levels=sub; s_.render_levels=sub
    return ob
# ---------- 재질 ----------
def mat(name,col,rough,metal=0.0,bump=0.25,scale=60.0,sheen=0.0,emit=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    tc=nt.nodes.new('ShaderNodeTexCoord'); nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=scale; nz.inputs['Detail'].default_value=6
    nt.links.new(tc.outputs['Object'],nz.inputs['Vector'])
    wv=nt.nodes.new('ShaderNodeTexWave'); wv.inputs['Scale'].default_value=scale*4; wv.inputs['Distortion'].default_value=2; nt.links.new(tc.outputs['Object'],wv.inputs['Vector'])
    mx_=nt.nodes.new('ShaderNodeMath'); mx_.operation='MULTIPLY_ADD'; mx_.inputs[1].default_value=0.35; nt.links.new(wv.outputs['Fac'],mx_.inputs[0]); nt.links.new(nz.outputs['Fac'],mx_.inputs[2])
    bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=0.002; nt.links.new(mx_.outputs[0],bp.inputs['Height']); nt.links.new(bp.outputs[0],b.inputs['Normal'])
    rr=nt.nodes.new('ShaderNodeMapRange'); rr.inputs[3].default_value=rough*0.8; rr.inputs[4].default_value=min(1,rough*1.2); nt.links.new(nz.outputs['Fac'],rr.inputs[0]); nt.links.new(rr.outputs[0],b.inputs['Roughness'])
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=6.0
    return m
M_COAT=mat('coat',(0.030,0.028,0.027),0.62,bump=0.15,scale=140,sheen=0.3)
M_COAT_IN=mat('coat_in',(0.045,0.020,0.016),0.7,bump=0.1)
M_PANTS=mat('pants',(0.028,0.026,0.025),0.8,bump=0.2,scale=200,sheen=0.4)
M_BOOT=mat('boot',(0.040,0.026,0.018),0.42,bump=0.3,scale=50)
M_GLOVE=mat('glove',(0.020,0.018,0.017),0.45,bump=0.2,scale=80)
M_BELT=mat('belt',(0.060,0.036,0.022),0.5,bump=0.4,scale=40)
M_ALLOY=mat('alloy',(0.36,0.34,0.31),0.38,metal=1.0,bump=0.1,scale=30)
M_EMBER=mat('ember',(0.05,0.02,0.01),0.5,emit=(1.0,0.33,0.08))
# ---------- 몸에 붙는 것 ----------
Z=CO[:,2]
pants=((dom==ci['thigh'])|((dom==ci['torso'])&(Z<z_waist+0.02))|((dom==ci['calf'])&(Z>z_ankle+P['BOOT']+0.25)))
ob_p=piece('W_pants',pants|((dom==ci['calf'])&(Z>z_ankle+0.05)),0.004,0.002,M_PANTS)
def loft(name,slices,mat,n=48,pw=2.6):
    bm=bmesh.new(); rows=[]
    for (c,ax,ay,z,axis) in slices:
        row=[]
        for j in range(n):
            t=2*math.pi*j/n; cs_=math.cos(t); sn=math.sin(t)
            sx=math.copysign(abs(sn)**(2/pw),sn); sy=math.copysign(abs(cs_)**(2/pw),cs_)
            if axis=='z': p=Vector((c[0]+sx*ax,c[1]+sy*ay,z))
            else: p=Vector((c[0]+sx*ax,z,c[1]+sy*ay))
            row.append(bm.verts.new(p))
        rows.append(row)
    for k in range(len(rows)-1):
        for j in range(n): bm.faces.new((rows[k][j],rows[k][(j+1)%n],rows[k+1][(j+1)%n],rows[k+1][j]))
    bm.faces.new(rows[-1][::-1] if True else rows[-1]); bm.faces.new(rows[0])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    mm=bpy.data.meshes.new(name); bm.to_mesh(mm); bm.free(); o=bpy.data.objects.new(name,mm); bpy.context.scene.collection.objects.link(o)
    for p in mm.polygons: p.use_smooth=True
    mm.materials.append(mat); s_=o.modifiers.new('sub','SUBSURF'); s_.levels=2; s_.render_levels=2
    return o
z_btop=z_knee-0.06
for sgn in (1,-1):
    leg=(np.sign(CO[:,0])==sgn)
    sl=[]
    for z in np.linspace(z_ankle+0.02,z_btop,14):
        m_=leg&(np.abs(Z-z)<0.012)&((dom==ci['calf'])|(dom==ci['foot']))
        q=CO[m_]
        if len(q)<6: continue
        c=((q[:,0].max()+q[:,0].min())/2,(q[:,1].max()+q[:,1].min())/2)
        sl.append((c,(q[:,0].max()-q[:,0].min())/2+0.011,(q[:,1].max()-q[:,1].min())/2+0.011,z,'z'))
    # 위 끝 살짝 벌어짐
    c,ax,ay,z,_=sl[-1]; sl.append((c,ax+0.008,ay+0.008,z+0.015,'z'))
    loft(f'W_bootshaft{sgn}',sl,M_BOOT)
    ft=CO[leg&(dom==ci['foot'])]
    y0,y1=ft[:,1].min()-0.012,ft[:,1].max()+0.008
    fl=[]
    for y in np.linspace(y1,y0,16):
        q=ft[np.abs(ft[:,1]-y)<0.01]
        if len(q)<4: continue
        hi=q[:,2].max()+0.010; lo=0.0
        fl.append(((((q[:,0].max()+q[:,0].min())/2)),(hi+lo)/2),)
        fl[-1]=((fl[-1][0],(hi+lo)/2),(q[:,0].max()-q[:,0].min())/2+0.011,(hi-lo)/2,y,'y')
    # 앞코 둥글게 닫기
    c,ax,ay,y,_=fl[-1]; fl.append(((c[0],c[1]*0.85),ax*0.6,ay*0.55,y-0.012,'y'))
    c,ax,ay,y,_=fl[0]; fl.insert(0,((c[0],c[1]),ax*0.8,ay*0.9,y+0.008,'y'))
    loft(f'W_bootfoot{sgn}',fl,M_BOOT,pw=3.2)
    # 장화 위 테
glove=(dom==ci['hand'])|((dom==ci['lowerarm'])&(np.abs(CO[:,0])>np.quantile(np.abs(CO[dom==ci['lowerarm'],0]),0.80)))
ob_g=piece('W_gloves',glove,0.0025,0.0015,M_GLOVE,smooth=0)
coat=((dom==ci['torso'])&(Z>z_waist-0.06))|(dom==ci['upperarm'])|((dom==ci['lowerarm'])&(np.abs(CO[:,0])<np.quantile(np.abs(CO[dom==ci['lowerarm'],0]),0.86)))
ob_c=piece('W_coat',coat,P['COFF'],0.004,M_COAT,smooth=0)
ls=ob_c.modifiers.new('ls','LAPLACIANSMOOTH'); ls.iterations=int(P.get('CSM',25)); ls.lambda_factor=0.6; ls.use_volume_preserve=True; ob_c.modifiers.move(len(ob_c.modifiers)-1,0)
# ---------- 외투 자락(허리 아래) ----------
rng=np.random.default_rng(int(P['SEED']))
sel=(Z>z_waist-0.03)&(Z<z_waist+0.03)&(dom==ci['torso'])
hip=CO[(Z>z_hip-0.05)&(Z<z_hip+0.05)&((dom==ci['torso'])|(dom==ci['thigh']))]
cx,cy=0.0,hip[:,1].mean(); rx=np.abs(hip[:,0]).max()+0.02; ry=(hip[:,1].max()-hip[:,1].min())/2+0.02
w=CO[sel]; wrx=np.abs(w[:,0]).max()+P['COFF']+0.006; wry=(w[:,1].max()-w[:,1].min())/2+P['COFF']+0.006; wcy=(w[:,1].max()+w[:,1].min())/2
z0=z_waist-0.02; z1=z_knee-P['HEM']*(z_knee-z_ankle)
NR=40; NT=180
ph=rng.uniform(0,6.28,4)
bm=bmesh.new(); rows=[]
for k in range(NR+1):
    t=k/NR; z=z0+(z1-z0)*t
    th_hip=min(1.0,(z0-z)/(z0-z_hip+1e-6))
    ax=wrx+(rx-wrx)*min(1,th_hip)+P['FLARE']*0.12*max(0,t-0.15)**1.2
    ay=wry+(ry-wry)*min(1,th_hip)+P['FLARE']*0.07*max(0,t-0.15)**1.2
    yc=wcy+(cy-wcy)*min(1,th_hip)
    gap=math.radians(P['GAP']+32*t**1.5)       # 앞 트임: 아래로 갈수록 넓게
    gb=math.radians(P['GAPB'])*max(0,(t-0.35)/0.65)    # 뒤 트임: 엉덩이 아래부터
    row=[]
    for j in range(NT+1):
        u=j/NT; th=gap+(2*math.pi-2*gap)*u     # 0 = 앞(-y)
        A=P['FOLD']*(0.2+t)*(math.sin(P['NF']*th+ph[0])+0.5*math.sin(2.3*P['NF']*th+ph[1]))
        x=math.sin(th)*(ax+A); y=yc-math.cos(th)*(ay+A*0.8)
        # 뒤 트임: 가운데 뒤에서 살짝 벌어짐
        dth=abs(th-math.pi)
        if gb>0 and dth<gb: x+= (1 if th>math.pi else -1)*0.008*(1-dth/gb)*t; y+=0.004*t
        row.append(bm.verts.new((x,y,z)))
    rows.append(row)
for k in range(NR):
    for j in range(NT):
        if abs(((gap_:=0) or 0))>0: pass
        f=bm.faces.new((rows[k][j],rows[k][j+1],rows[k+1][j+1],rows[k+1][j]))
# 뒤 트임은 면을 지워서
for k in range(NR):
    t=(k+0.5)/NR
    if t>0.38:
        for j in (NT//2-1,NT//2):
            pass
bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
for f in bm.faces:
    c_=f.calc_center_median()
    if f.normal.dot(Vector((c_.x,c_.y-cy,0)))<0: f.normal_flip()
ms=bpy.data.meshes.new('W_skirt'); bm.to_mesh(ms); bm.free()
sk=bpy.data.objects.new('W_skirt',ms); bpy.context.scene.collection.objects.link(sk)
for p in ms.polygons: p.use_smooth=True
ms.materials.append(M_COAT); ms.materials.append(M_COAT_IN); ms.materials.append(M_BELT)
for p_ in ms.polygons:
    kk=p_.index//NT; jj=p_.index%NT
    if kk>=NR-2 or jj<2 or jj>=NT-2: p_.material_index=2
so=sk.modifiers.new('so','SOLIDIFY'); so.thickness=0.005; so.offset=-1; so.material_offset=1; so.material_offset_rim=2; so.use_rim=True
s_=sk.modifiers.new('sub','SUBSURF'); s_.levels=1; s_.render_levels=1
# 다리 안 뚫게: 다리 세로선과 겹치면 밖으로
# ---------- 허리띠 ----------
def ring(name,z,rx_,ry_,yc_,w,th,m,n=96,flare=0.0,yb=None):
    bm=bmesh.new(); r0=[];r1=[]
    for j in range(n):
        t=2*math.pi*j/n; x=math.sin(t)*rx_; y=yc_-math.cos(t)*ry_
        xb=math.sin(t)*(rx_+flare); ybb=(yc_ if yb is None else yb)-math.cos(t)*(ry_+flare*0.8)
        r0.append(bm.verts.new((xb,ybb,z-w/2))); r1.append(bm.verts.new((x,y,z+w/2)))
    for j in range(n): bm.faces.new((r0[j],r0[(j+1)%n],r1[(j+1)%n],r1[j]))
    mm=bpy.data.meshes.new(name); bm.to_mesh(mm); bm.free(); o=bpy.data.objects.new(name,mm); bpy.context.scene.collection.objects.link(o)
    for p in mm.polygons: p.use_smooth=True
    mm.materials.append(m); so=o.modifiers.new('so','SOLIDIFY'); so.thickness=th; so.offset=1
    return o
ring('W_belt',z0+0.005,wrx+0.005,wry+0.005,wcy,0.045,0.006,M_BELT)
bk=bpy.ops.mesh.primitive_cube_add(size=1,location=(0,wcy-wry-0.012,z0+0.005)); b_=bpy.context.object; b_.name='W_buckle'; b_.scale=(0.05,0.008,0.04); b_.data.materials.append(M_ALLOY)
bv=b_.modifiers.new('bv','BEVEL'); bv.width=0.004; bv.segments=2
# ---------- 가슴 띠(왼어깨→오른허리) + 불씨 다섯 ----------
cs=CO[(dom==ci['torso'])&(Z>z_waist)&(Z<z_neck)]
def surf(p,off):
    d=np.linalg.norm(CO-p,axis=1); i=d.argmin(); return Vector(CO[i])+Vector(NO[i])*off
pA=np.array([0.10,cs[:,1].min()+0.03,z_neck-0.03]); pB=np.array([-0.13,wcy-wry,z0+0.04])
pts=[]
for k in range(41):
    t=k/40; p=pA*(1-t)+pB*t; p[1]=cs[:,1].min()-0.05
    # 앞면에 붙임: 같은 x,z의 앞쪽 몸 점
    m_=(np.abs(CO[:,0]-p[0])<0.012)&(np.abs(CO[:,2]-p[2])<0.012)&(CO[:,1]<cy)&(dom==ci['torso'])
    if m_.sum()==0: continue
    i=np.nonzero(m_)[0][CO[m_,1].argmin()]
    pts.append(Vector(CO[i])+Vector(NO[i])*(P['COFF']+0.010))
import copy
for _ in range(6):
    pts=[pts[0]]+[(pts[i-1]+pts[i]*2+pts[i+1])/4 for i in range(1,len(pts)-1)]+[pts[-1]]
pts=[p+Vector((0,-0.006,0)) for p in pts]
bm=bmesh.new(); prev=None
for k,p in enumerate(pts):
    tg=(pts[min(k+1,len(pts)-1)]-pts[max(k-1,0)]).normalized(); sd=tg.cross(Vector((0,-1,0))).normalized()*0.019
    v0=bm.verts.new(p-sd); v1=bm.verts.new(p+sd)
    if prev: bm.faces.new((prev[0],prev[1],v1,v0))
    prev=(v0,v1)
ms=bpy.data.meshes.new('W_strap'); bm.to_mesh(ms); bm.free(); st=bpy.data.objects.new('W_strap',ms); bpy.context.scene.collection.objects.link(st)
for p in ms.polygons: p.use_smooth=True
ms.materials.append(M_BELT); so=st.modifiers.new('so','SOLIDIFY'); so.thickness=0.004; so.offset=1
for k in range(5):
    p=pts[int(len(pts)*(0.18+0.13*k))]
    bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=0.011,depth=0.006,location=p+Vector((0,-0.004,0)),rotation=(math.pi/2,0,0)); s1=bpy.context.object; s1.name=f'W_socket{k}'; s1.data.materials.append(M_ALLOY)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,radius=0.0065,location=p+Vector((0,-0.0075,0))); e1=bpy.context.object; e1.name=f'W_ember{k}'; e1.scale=(1,0.5,1); e1.data.materials.append(M_EMBER if k<3 else M_ALLOY)
# ---------- 선 깃 ----------
_fm=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
_F=np.array([_fm.matrix_world@v.co for v in _fm.data.vertices]); nk=_F[(_F[:,2]>z_neck+0.04)&(_F[:,2]<z_neck+0.07)&(np.abs(_F[:,0])<0.065)]
ncy=nk[:,1].mean(); nrx=np.abs(nk[:,0]).max()+0.016; nry=(nk[:,1].max()-nk[:,1].min())/2+0.016
c=ring('W_collar',z_neck+0.02,nrx+0.006,nry+0.006,ncy,0.075,0.004,M_COAT,n=96,flare=0.05,yb=ncy+0.005)
s_=c.modifiers.new('sub','SUBSURF'); s_.levels=2
fm=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
bmf=bmesh.new(); bmf.from_mesh(fm.data); fmw=fm.matrix_world
bmesh.ops.delete(bmf,geom=[f for f in bmf.faces if (lambda c_:(c_.z<z_neck-0.035) or (abs(c_.x)>0.07 and c_.z<z_neck+0.035))(fmw@f.calc_center_median())],context='FACES'); bmf.to_mesh(fm.data); bmf.free()
# 앞 여밈 띠(깃~허리띠)
fr=[i for i in range(NV) if dom[i]==ci['torso'] and abs(CO[i,0])<0.006 and CO[i,1]<cy and z_waist<CO[i,2]<z_neck]
fr=sorted(fr,key=lambda i:CO[i,2])
bm=bmesh.new(); prev=None
for i in fr[::2]:
    p=Vector(CO[i])+Vector(NO[i])*(P['COFF']+0.012); v0=bm.verts.new(p+Vector((-0.012,0,0))); v1=bm.verts.new(p+Vector((0.012,0,0)))
    if prev: bm.faces.new((prev[0],prev[1],v1,v0))
    prev=(v0,v1)
mf_=bpy.data.meshes.new('W_placket'); bm.to_mesh(mf_); bm.free(); pl=bpy.data.objects.new('W_placket',mf_); bpy.context.scene.collection.objects.link(pl); mf_.materials.append(M_BELT)
for p in mf_.polygons: p.use_smooth=True
so=pl.modifiers.new('so','SOLIDIFY'); so.thickness=0.003; so.offset=1
bpy.ops.wm.save_as_mainfile(filepath=dst); print('OUTFIT OK')
