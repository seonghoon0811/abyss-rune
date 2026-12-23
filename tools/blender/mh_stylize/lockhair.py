"""긴 머리(어깨 길이, 뒤로 넘기고 얼굴 옆에 몇 가닥) — Blender 머리카락 곡선(Cycles 머리 셰이더). args: in.blend out.blend [k=v]"""
import bpy, sys, math, random, numpy as np
from mathutils import Vector, noise
argv=sys.argv[sys.argv.index('--')+1:]; src,dst=argv[0],argv[1]
P=dict(BANG=0.0, LEN=0.30, N=16000, G=420, PART=0.025, WAVE=0.006, VOL=0.006, FRONT=1.0, MEL=0.88, SEED=4)
for a in argv[2:]: k,v=a.split('='); P[k]=float(v)
rng=random.Random(int(P['SEED']))
bpy.ops.wm.open_mainfile(filepath=src)
for o in [o for o in bpy.data.objects if o.name.startswith('Hair_')]: bpy.data.objects.remove(o, do_unlink=True)
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
dg=bpy.context.evaluated_depsgraph_get(); ev=face.evaluated_get(dg); me=ev.to_mesh()
mats=[m.name for m in face.data.materials]
hv=set()
for p in me.polygons:
    if mats[p.material_index].startswith('head_shader') or mats[p.material_index]=='skin':
        hv.update(p.vertices)
W=np.array([tuple(face.matrix_world@me.vertices[i].co) for i in sorted(hv)])
eyes=[i for i,nm in enumerate(mats)]
# landmarks
zmax=W[:,2].max(); yfront=W[:,1].min()
eye_z=zmax-0.115
top=W[W[:,2]>eye_z-0.02]
cx,cy=0.0,top[:,1].mean()
cz=eye_z-0.005
rx=np.abs(top[:,0]).max(); ry=(top[:,1].max()-top[:,1].min())/2; cy=(top[:,1].max()+top[:,1].min())/2; rz=zmax-cz
C=Vector((cx,cy,cz)); R=Vector((rx,ry,rz))
print('HEAD',C,R,'eye_z',eye_z)
def ell(p):  # ellipsoid "distance" factor
    d=p-C; return math.sqrt((d.x/R.x)**2+(d.y/R.y)**2+(d.z/R.z)**2)
def push_out(p,off):
    d=p-C; f=ell(p)
    tgt=1.0+off/min(R)
    if f<tgt: p=C+d*(tgt/f)
    # 목·어깨: 목 원기둥 + 어깨 판
    nz=p.z
    if nz<cz-0.10:
        q=Vector((p.x,p.y-(cy+0.02),0)); r=q.length; nr=0.075 if nz>cz-0.20 else 0.2
        if nz<cz-0.21: nr=0.19+0.0*nz
        if r<nr: q=q*(nr/max(r,1e-4)); p=Vector((q.x,q.y+cy+0.02,p.z))
    return p
# 뿌리: 두피 위 점(머리털 선 = 이마 위, 귀 위, 뒤통수)
def on_scalp(u,v):
    # u: 앞(0)→뒤(1) 각, v: 좌우 -1..1
    th=u*math.pi*0.95+0.10      # 0=앞 이마, pi=뒤
    ph=v*math.pi*0.5
    d=Vector((math.sin(ph)*math.sin(th)*0.0+math.sin(ph), -math.cos(th)*math.cos(ph), math.sin(th)*math.cos(ph)*0.0+0.0))
    # 구면 좌표: 앞-위-뒤 고리(th)와 좌우(ph)
    x=math.sin(ph); yz=math.cos(ph)
    dirv=Vector((x, -math.cos(th)*yz, math.sin(th)*yz)).normalized()
    p=C+Vector((dirv.x*R.x,dirv.y*R.y,dirv.z*R.z))
    return p, dirv
roots=[]
while len(roots)<int(P['G']):
    u=rng.random(); v=rng.uniform(-1,1)
    p,d=on_scalp(u,v)
    hairline_z = eye_z+P.get('HLF',0.045) if p.y < cy-0.04 else eye_z-0.025   # 이마 위 / 옆·뒤
    if p.z<hairline_z: continue
    if p.y<cy-0.04 and p.z<hairline_z+0.015 and rng.random()>0.25+0.75*(p.z-hairline_z)/0.015: continue   # 머리선은 성기게
    if p.y<cy-0.03 and abs(p.x)>0.055 and p.z<eye_z+0.06: continue   # 관자놀이 비움
    if p.z<eye_z+P.get('SIDECUT',-1.0) and abs(p.x)>0.04: continue
    roots.append((p,d,u,v))
def resample(pts,frac):
    L=[0.0]
    for i in range(1,len(pts)): L.append(L[-1]+(pts[i]-pts[i-1]).length)
    tot=L[-1]*frac; out=[]
    for k in range(len(pts)):
        t=tot*k/(len(pts)-1); j=1
        while j<len(L)-1 and L[j]<t: j+=1
        f=(t-L[j-1])/max(L[j]-L[j-1],1e-6); out.append(pts[j-1].lerp(pts[j],min(max(f,0),1)))
    return out
def guide(p0,d,u,v,L):
    side=1 if p0.x>=P['PART'] else -1
    out=(p0-C).normalized()
    front=p0.y<cy-0.03
    bang = front and p0.z<eye_z+0.095 and rng.random()<P['BANG']
    framing = (not bang) and front and abs(p0.x)>0.035 and rng.random()<0.35*P['FRONT']
    FLAGS.append((framing+2*bang, side))
    if bang:
        sw=-1 if P['PART']>=0 else 1   # 가르마 반대쪽으로 쓸어 넘김
        NS=24; L=L*rng.uniform(0.9,1.15); seg=L/NS; p=p0.copy(); pts=[p.copy()]
        vel=Vector((sw*0.3,-0.75,-0.2)).normalized()*seg*0.5
        zend=eye_z+rng.uniform(0.008,0.04)+0.03*max(0,abs(p0.x)-0.03)/0.04
        for i in range(NS*2):
            o_=(p-C).normalized()
            v_=vel.normalized()+Vector((sw*0.12,0,-0.16-0.02*i))
            if ell(p)<1.3: v_=v_-o_*min(0.0,v_.dot(o_))
            vel=v_.normalized()*seg*0.5; p=p+vel
            p=push_out(p,0.004+0.003*min(1,i/6))
            pts.append(p.copy())
            if abs(p.x)<0.07 and p.y<cy-0.02 and p.z<zend: break
        # 고른 간격 NS+1 점으로
        Lc=[0.0]
        for k in range(1,len(pts)): Lc.append(Lc[-1]+(pts[k]-pts[k-1]).length)
        out=[]
        for k in range(NS+1):
            t=Lc[-1]*k/NS; j=1
            while j<len(Lc)-1 and Lc[j]<t: j+=1
            f=(t-Lc[j-1])/max(Lc[j]-Lc[j-1],1e-6); out.append(pts[j-1].lerp(pts[j],min(max(f,0),1)))
        return out

    # 가르마에서 옆·뒤로 빗은 방향(두피에 붙여)
    SK=P.get('SK',0.45); sk=0.9 if framing else (SK if u<0.35 else SK*max(0.0,1-(u-0.35)/0.3))
    comb=Vector((side*sk, (0.2 if framing else 0.9), (P.get('UPF',0.15)) if front else -0.2))
    t=(comb-out*comb.dot(out)).normalized()
    NS=24; seg=L/NS; p=p0.copy(); vel=t*seg; pts=[p.copy()]
    for i in range(NS):
        o_=(p-C).normalized()
        gk=(0.05+0.09*i)*P.get('GRAV',1.0)
        g=Vector((0,0,-1))*gk
        if framing: g+=Vector((side*0.06,-0.04,0))
        v_=vel.normalized()+g
        # 머리 둘레에서는 두피를 따라(바깥 성분 제거)
        if ell(p)<1.35:
            v_=v_-o_*min(0.0,v_.dot(o_))
        vel=v_.normalized()*seg
        p=p+vel
        if i>NS*0.45:
            w=noise.noise(Vector((p0.x*25,p0.y*25,i*0.45)))*P['WAVE']
            p=p+Vector((w,w*0.6,0))
        NW=P.get('NARROW',0.0)
        if NW>0 and p.z<eye_z-0.02:
            k_=min(1.0,(eye_z-0.02-p.z)/0.12)*NW; p=Vector((C.x+(p.x-C.x)*(1-k_),p.y,p.z))
        p=push_out(p,P['VOL']*min(1,(i+1)/4)+P.get('LIFT',0.0)*max(0.0,1-u/0.6)*max(0.0,min(1.0,(0.6-abs(v))/0.25))*min(1,max(0,i-1)/6)*max(0.0,1-i/(NS*0.9)))
        if framing:   # 얼굴 앞으로 넘어오지 않게: 눈 바깥 선보다 옆으로
            lim=0.058+0.0*(i)
            if abs(p.x)<lim and p.y<cy-0.02: p.x=side*lim
        pts.append(p.copy())
    return resample(pts, rng.uniform(0.82,1.0))
guides=[]; FLAGS=[]
for p,d,u,v in roots:
    L=P['LEN']*rng.uniform(0.75,1.1)*(0.75 if p.y<cy-0.04 else 1.0)*(P.get('SIDEL',1.0) if abs(v)>0.55 else 1.0)*(P.get('BACKL',1.0) if u>0.6 else 1.0)
    if p.y<cy-0.04 and p.z<eye_z+0.095: L=max(L,P.get('BLEN',0.13))
    guides.append(guide(p+(p-C).normalized()*0.001,d,u,v,L))
G=np.array([[tuple(q) for q in g] for g in guides])  # (G,25,3)
roots_np=G[:,0,:]

# ---------- 굵은 다발(얇은 판) 머리: 안내선마다 끝이 뾰족한 휘어진 띠 ----------
import bmesh
bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
NP=G.shape[1]; WR=P.get('LW',0.013); K3=5
rngn=np.random.default_rng(int(P['SEED']))
order=np.argsort(-G[:,0,1])   # 뒤쪽 먼저(겹침 순서 영향 없음, 높이만 다르게)
for gi_ in range(len(G)):
    g=[Vector(q) for q in G[gi_]]
    lay=rngn.uniform(0.0,1.0); off=P.get('LOFF',0.004)*lay
    w0=WR*rngn.uniform(0.75,1.25)
    rows=[]
    for k in range(NP):
        t=k/(NP-1); p=g[k]
        tg=(g[min(k+1,NP-1)]-g[max(k-1,0)]).normalized()
        nrm=(p-C).normalized(); sd=tg.cross(nrm).normalized(); nrm=sd.cross(tg).normalized()
        w=w0*(min(1,0.55+t*4))*(1-t)**0.85+0.0004
        pc=p+nrm*(off*(1-0.5*t))
        row=[]
        for j in range(K3):
            a=(j/(K3-1))*2-1
            q=pc+sd*(a*w/2)-nrm*(0.0018*w/WR*(a*a))
            row.append(bm.verts.new(q))
        rows.append(row)
    for k in range(NP-1):
        for j in range(K3-1):
            f=bm.faces.new((rows[k][j],rows[k][j+1],rows[k+1][j+1],rows[k+1][j]))
            for lp,(uu,vv) in zip(f.loops,((j/(K3-1),k/(NP-1)),((j+1)/(K3-1),k/(NP-1)),((j+1)/(K3-1),(k+1)/(NP-1)),(j/(K3-1),(k+1)/(NP-1)))):
                lp[uvl].uv=(uu,vv)
bm.normal_update()
for f in bm.faces:
    c=f.calc_center_median()
    if f.normal.dot(c-C)<0: f.normal_flip()
me2=bpy.data.meshes.new('LockHair'); bm.to_mesh(me2); bm.free()
for p_ in me2.polygons: p_.use_smooth=True
ob=bpy.data.objects.new('LockHair',me2); bpy.context.scene.collection.objects.link(ob)
m=bpy.data.materials.new('lockhair'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
m.use_backface_culling=False
uvn=nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map='UVMap'; sp=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(uvn.outputs[0],sp.inputs[0])
# 결: 가로(U)로 촘촘한 줄무늬 잡음
nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=1.0; nz.inputs['Detail'].default_value=2
cm=nt.nodes.new('ShaderNodeCombineXYZ'); mu=nt.nodes.new('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=900; nt.links.new(sp.outputs[0],mu.inputs[0]); nt.links.new(mu.outputs[0],cm.inputs[0]); mv=nt.nodes.new('ShaderNodeMath'); mv.operation='MULTIPLY'; mv.inputs[1].default_value=2.0; nt.links.new(sp.outputs[1],mv.inputs[0]); nt.links.new(mv.outputs[0],cm.inputs[1]); nt.links.new(cm.outputs[0],nz.inputs['Vector'])
rp=nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(nz.outputs['Fac'],rp.inputs[0])
e=rp.color_ramp.elements; e[0].position=0.35; e[0].color=(0.006,0.005,0.006,1); e[1].position=0.75; e[1].color=(0.03,0.026,0.028,1)
# 뿌리 쪽 더 어둡게
rr=nt.nodes.new('ShaderNodeMapRange'); rr.inputs[1].default_value=0.0; rr.inputs[2].default_value=0.25; rr.inputs[3].default_value=0.4; rr.inputs[4].default_value=1.0; nt.links.new(sp.outputs[1],rr.inputs[0])
mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1.0; nt.links.new(rp.outputs[0],mx.inputs[6]); cc=nt.nodes.new('ShaderNodeCombineColor'); [nt.links.new(rr.outputs[0],cc.inputs[i]) for i in range(3)]; nt.links.new(cc.outputs[0],mx.inputs[7])
nt.links.new(mx.outputs[2],b.inputs['Base Color'])
b.inputs['Roughness'].default_value=P.get('HR',0.32); b.inputs['Specular IOR Level'].default_value=P.get('HSPEC',0.5)
try:
    b.inputs['Anisotropic'].default_value=0.85
    tn=nt.nodes.new('ShaderNodeTangent'); tn.direction_type='UV_MAP'; tn.uv_map='UVMap'; nt.links.new(tn.outputs[0],b.inputs['Tangent'])
    b.inputs['Anisotropic Rotation'].default_value=0.25
except Exception as ex: print('aniso',ex)
b.inputs['Coat Weight'].default_value=P.get('HCOAT',0.08); b.inputs['Coat Roughness'].default_value=0.35
if P.get('CARD',0):
    ti=nt.nodes.new('ShaderNodeTexImage'); ti.image=bpy.data.images.load('/tmp/fx/strands.png'); nt.links.new(uvn.outputs[0],ti.inputs[0])
    nt.links.new(ti.outputs['Alpha'],b.inputs['Alpha'])
    m2=nt.nodes.new('ShaderNodeMix'); m2.data_type='RGBA'; m2.blend_type='MULTIPLY'; m2.inputs[0].default_value=1.0; nt.links.new(mx.outputs[2],m2.inputs[6]); nt.links.new(ti.outputs[0],m2.inputs[7]); nt.links.new(m2.outputs[2],b.inputs['Base Color'])
    m.blend_method='HASHED' if hasattr(m,'blend_method') else None
me2.materials.append(m)
# 두피: 다발 밑 + 옆 짧게 깎은 곳(짙은 회색)
from mathutils import kdtree
hv=[v.co for v in me2.vertices]; kh=kdtree.KDTree(len(hv))
for i,p_ in enumerate(hv): kh.insert(p_,i)
kh.balance()
fw=[face.matrix_world@v.co for v in face.data.vertices]
sc=[]
for p_ in fw:
    a1=min(1.0,max(0.0,2.0*(1-kh.find(p_)[2]/0.02)))*min(1.0,max(0.0,(p_.z-(eye_z+P.get('HLF',0.045)+0.012))/0.012))
    a2=P.get('STUB',0.8)*min(1.0,max(0.0,(p_.z-(eye_z-0.045))/0.015))*min(1.0,max(0.0,(p_.y-(cy-0.045))/0.025))*(1.0 if ell(p_)<1.07 else 0.0)
    sc.append(max(a1,a2))
if 'scalp' in face.data.color_attributes: face.data.color_attributes.remove(face.data.color_attributes['scalp'])
at=face.data.color_attributes.new('scalp','FLOAT_COLOR','POINT'); cc_=np.repeat(np.array(sc)[:,None],4,1); cc_[:,3]=1; at.data.foreach_set('color',cc_.ravel())
bpy.ops.wm.save_as_mainfile(filepath=dst)
print('LOCKHAIR', len(G))
