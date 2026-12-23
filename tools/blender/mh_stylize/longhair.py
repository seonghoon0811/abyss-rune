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
# 머리카락 곡선: 이웃 안내선 섞어 가닥 만들기
N=int(P['N']); NP=G.shape[1]
curves=bpy.data.hair_curves.new('LongHair') if hasattr(bpy.data,'hair_curves') else bpy.data.curves.new('LongHair','CURVES')
cv=curves
cv.add_curves([NP]*N)
pos=np.zeros((N,NP,3),dtype=np.float32); gi=[]
for n in range(N):
    i=rng.randrange(len(G)); gi.append(i); d2=((roots_np-roots_np[i])**2).sum(1)
    same=np.array([FLAGS[j]==FLAGS[i] for j in range(len(G))]); d2=np.where(same,d2,1e9); nb=np.argsort(d2)[:3]
    w=np.array([rng.random() for _ in nb]); w/=w.sum()
    s=(G[nb]*w[:,None,None]).sum(0)
    jit=np.array([rng.gauss(0,1) for _ in range(3)])*0.004
    tail=np.linspace(0,1,NP)[:,None]
    CL=P.get('CLUMP',0.0)
    if CL>0: s=G[i]+(s-G[i])*(1-CL*tail**0.8)   # 다발: 끝으로 갈수록 한 안내선으로 모임
    s=s+jit*(0.3+tail)*(1-0.8*CL)+np.array([rng.gauss(0,1),rng.gauss(0,1),0])*0.006*tail**2*(1-0.9*CL)
    pos[n]=s
# 얼굴 앞·몸 속으로 들어간 점 밀어내기
from mathutils.bvhtree import BVHTree
bodies=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('BodyMesh')]
trees=[]
for b in bodies:
    eb=b.evaluated_get(dg); mb=eb.to_mesh(); mb.transform(b.matrix_world)
    trees.append(BVHTree.FromPolygons([tuple(v.co) for v in mb.vertices],[tuple(p.vertices) for p in mb.polygons]))
for n in range(N):
    for k in range(1,NP):
        q=Vector(pos[n,k])
        if FLAGS[gi[n]][0]<2 and q.y<cy-0.025 and abs(q.x)<0.062 and q.z<eye_z+0.035:
            q.x=math.copysign(0.062,q.x if q.x!=0 else 1)
        for t in trees:
            loc,nrm,_,dist=t.find_nearest(q)
            if loc is not None and dist<0.03 and (q-loc).dot(nrm)<0.004: q=loc+nrm*0.004
        pos[n,k]=q
cv.attributes['position'].data.foreach_set('vector',pos.reshape(-1))
_t=np.linspace(0,1,NP); rad=np.tile(P.get('RAD',0.00045)*np.minimum(1,0.35+_t*5)*(1-_t*0.75),N).astype(np.float32)
if 'radius' not in cv.attributes: cv.attributes.new('radius','FLOAT','POINT')
cv.attributes['radius'].data.foreach_set('value',rad)
ob=bpy.data.objects.new('LongHair',cv); bpy.context.scene.collection.objects.link(ob)
m=bpy.data.materials.new('longhair'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear()
o=nt.nodes.new('ShaderNodeOutputMaterial'); h=nt.nodes.new('ShaderNodeBsdfHairPrincipled')
h.parametrization='MELANIN'
h.inputs['Melanin'].default_value=P['MEL']; h.inputs['Melanin Redness'].default_value=0.35
h.inputs['Roughness'].default_value=P.get('HR',0.28); h.inputs['Radial Roughness'].default_value=0.4; h.inputs['Coat'].default_value=P.get('HCOAT',0.1)
nt.links.new(h.outputs[0],o.inputs[0]); cv.materials.append(m)
bpy.ops.wm.save_as_mainfile(filepath=dst)
print('LONGHAIR', N, len(G))
