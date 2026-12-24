# m1 머리(위로 세워 한쪽으로 넘긴 짧은 머리)를 두피 위 가닥으로 키움. args: in.blend out.blend
# env: N(뿌리 수) CH(뿌리마다 곁가닥) H(앞 볼륨 높이) SW(옆으로 넘김) LEN SEED
import bpy, sys, os, numpy as np, mathutils
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
E=lambda k,d: float(os.environ.get(k,d))
N=int(E('N',2200)); CH=int(E('CH',10)); H=E('H',0.030); SW=E('SW',0.55); LEN=E('LEN',1.0); rng=np.random.default_rng(int(E('SEED',7)))
h=bpy.data.objects['FaceMesh_hb']; dg=bpy.context.evaluated_depsgraph_get()
me=h.data; M=h.matrix_world
V=np.array([M@v.co for v in me.vertices]); F=[list(p.vertices) for p in me.polygons]
bvh=BVHTree.FromPolygons([mathutils.Vector(v) for v in V],F)
def hz(x,y):
    z=np.interp(y,[-0.17,-0.13,-0.10,-0.075,-0.05,0.0,0.03,0.08],[float(os.environ.get("HL","0.845")),float(os.environ.get("HL","0.845"))-0.005,0.81,0.775,0.76,0.75,0.70,0.665])
    z=z-0.006*np.clip(1-np.abs(x)/0.03,0,1)*(y<-0.11)   # 이마 가운데 살짝 내려온 M자
    z=np.where(y<-0.04,np.minimum(z,0.845-1.1*np.clip(np.abs(x)-0.045,0,None)),z)
    ear=(np.abs(x)>0.10)&(y>-0.06)&(y<0.0)
    return np.where(ear,np.maximum(z,0.79),z)
# 면 넓이로 뿌리 뽑기
tri=[]; 
for p in me.polygons:
    vs=p.vertices
    for k in range(1,len(vs)-1): tri.append((vs[0],vs[k],vs[k+1]))
tri=np.array(tri); A=V[tri]; cen=A.mean(1)
ok=cen[:,2]>hz(cen[:,0],cen[:,1]); A=A[ok]
ar=np.linalg.norm(np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]),axis=1); pick=rng.choice(len(A),N,p=ar/ar.sum())
u=rng.random((N,2)); m=u.sum(1)>1; u[m]=1-u[m]
R=A[pick,0]+u[:,:1]*(A[pick,1]-A[pick,0])+u[:,1:]*(A[pick,2]-A[pick,0])
def surf(p):
    loc,n,i,d=bvh.find_nearest(mathutils.Vector(p)); return np.array(loc),np.array(n)
C=np.array([0,-0.03,0.74])
def field(p,n,front,t=0.0):
    # 위·앞: 뒤로(+y) 가며 한쪽(-x)으로 넘김. 옆·뒤: 아래·뒤로
    side=np.abs(p[0])>0.075 and p[2]<0.84
    if p[1]>0.03 or (side and not front): d=np.array([np.sign(p[0])*0.15,0.45,-1.0])
    elif side: d=np.array([np.sign(p[0])*0.1,1.0,-0.9])
    else:
        fr=float(os.environ.get('FWD','0.8'))*max(0.0,1-t/0.25)*(p[1]<-0.06)
        d=np.array([-SW*(0.25+1.3*t),1.0-0.5*t-fr*1.8,0.30-0.8*t+fr*1.2])
    d=d-np.dot(d,n)*n; return d/(np.linalg.norm(d)+1e-9)
strands=[]
for r in R:
    p,n=surf(r); front=p[1]<-0.04
    top=(np.abs(p[0])<0.09) and p[2]>0.80
    L=(0.15 if top else (0.035 if np.abs(p[0])>0.07 else 0.07))*LEN*rng.uniform(0.85,1.1)
    # 앞머리 높이: 앞일수록 크게, 옆·뒤는 낮게
    cw=float(os.environ.get('CW','0.105')) if p[0]<0 else float(os.environ.get('CWR','0.075')); cf=np.clip(1-(abs(p[0]+0.015)/cw)**2,0,1)
    hh=(H*np.clip((0.01-p[1])/0.15,0,1)**1.2*cf+0.003 if top else 0.0025)
    ldir=n*(0.35+0.8*min(abs(p[0])/0.08,1))+np.array([0,0,1.0])*(0.8 if top else 0.0); ldir=ldir/np.linalg.norm(ldir) if top else None
    S=24; step=L/S; pts=[]; q=p.copy(); s_n=n
    for s in range(S+1):
        t=s/S
        lift=hh*np.sin(np.pi*min(t*1.8,1.0)*0.5)**0.7*(1-float(os.environ.get('TAPER','0.35'))*t)+0.0015
        pts.append(q+(ldir if ldir is not None else s_n)*lift)
        d=field(q,s_n,front,t)
        q2=q+d*step; q,s_n=surf(q2)
        # 두피 밖으로 바깥쪽 유지
    strands.append(np.array(pts))
# 곁가닥: 뿌리 주변에 흩고 끝으로 갈수록 모임(뭉침)
allc=[]
for P in strands:
    n=P[1]-P[0]; 
    T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9
    up=np.cross(T,np.array([0,0,1.0])); up/=np.linalg.norm(up,axis=1,keepdims=True)+1e-9
    nv=np.cross(up,T)
    ph=rng.uniform(0,6.28)
    allc.append((P,0.00012))
    for c in range(CH):
        o=rng.normal(0,1,2)*float(os.environ.get('SPREAD','0.0035')); t=np.linspace(0,1,len(P))[:,None]
        clump=(1-0.85*t**0.6)
        WV=float(os.environ.get('WAVE','0.0'))
        wav=np.sin(t*np.pi*2.2+ph)*WV*t
        Q=P+(up*o[0]+nv*o[1]*0.5)*clump+up*wav
        k=rng.uniform(0.82,1.0); n_=max(4,int(len(P)*k)); allc.append((Q[:n_],0.0001))
if os.environ.get('CARDS'):
    # 게임 방식: 굵은 다발 판(뿌리에서 넓고 끝으로 좁게) + 결 그림
    import bmesh
    CW_=float(os.environ.get('CARDW','0.014')); bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
    for si,P in enumerate(strands):
        T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9
        _,n0=surf(P[0]); B=np.cross(T,n0); B/=np.linalg.norm(B,axis=1,keepdims=True)+1e-9
        t=np.linspace(0,1,len(P))[:,None]; w=CW_*rng.uniform(0.7,1.3)*(1-0.55*t)
        u0=rng.integers(0,4)/4.0
        Lv=[bm.verts.new(p-b*ww) for p,b,ww in zip(P,B,w[:,0])]; Rv=[bm.verts.new(p+b*ww) for p,b,ww in zip(P,B,w[:,0])]
        for i in range(len(P)-1):
            f=bm.faces.new((Lv[i],Rv[i],Rv[i+1],Lv[i+1]))
            vv=[i/(len(P)-1),i/(len(P)-1),(i+1)/(len(P)-1),(i+1)/(len(P)-1)]; uu=[0,1,1,0]
            for lp,uv_,vv_ in zip(f.loops,uu,vv): lp[uvl].uv=(uv_,vv_)
    cm=bpy.data.meshes.new('HairCards_m1'); bm.to_mesh(cm); bm.free()
    ob=bpy.data.objects.new('HairCards_m1',cm); bpy.context.scene.collection.objects.link(ob)
    sc=np.clip((V[:,2]-hz(V[:,0],V[:,1]))/0.008,0,1).astype(np.float32)
    at=me.attributes.get('scalp') or me.attributes.new('scalp','FLOAT','POINT'); at.data.foreach_set('value',sc)
    print('CARDS',len(strands),len(cm.polygons)); bpy.ops.wm.save_as_mainfile(filepath=a[1]); sys.exit(0)
cv=bpy.data.hair_curves.new('Hair_m1') if hasattr(bpy.data,'hair_curves') else None
cv.add_curves([len(P) for P,_ in allc])
pos=np.concatenate([P for P,_ in allc]); cv.attributes['position'].data.foreach_set('vector',pos.ravel().astype(np.float32))
rad=np.concatenate([np.linspace(r,r*0.25,len(P)) for P,r in allc]).astype(np.float32)
ra=cv.attributes.get('radius') or cv.attributes.new('radius','FLOAT','POINT'); ra.data.foreach_set('value',rad)
ob=bpy.data.objects.new('Hair_m1',cv); bpy.context.scene.collection.objects.link(ob)
# 두피 색 칠할 자리 표시(점 속성)
sc=np.clip((V[:,2]-hz(V[:,0],V[:,1]))/0.008,0,1).astype(np.float32)
at=me.attributes.get('scalp') or me.attributes.new('scalp','FLOAT','POINT'); at.data.foreach_set('value',sc)
print('HAIR',len(allc),'strands',len(pos),'pts')
bpy.ops.wm.save_as_mainfile(filepath=a[1])
