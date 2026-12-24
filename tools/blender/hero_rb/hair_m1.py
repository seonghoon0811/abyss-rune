# m1 머리 모양 카드 머리카락: 앞은 위로 크게 솟아 뒤·옆으로 넘기고, 앞머리 몇 다발이 이마로 내려옴, 옆·뒤는 짧게.
# HOOK 안에서(geo 다음) 실행 — new(가져온 RB 물체) 기준. 결과 물체 'HairM1'. 환경 HAIR="k=v,..."
import bpy, bmesh, numpy as np, math, random, os
from mathutils import Vector, noise
HP=dict(N=420,SEED=7,LIFT=0.038,VOL=0.022,FR=5,PARTX=0.028,WID=0.026,SEG=9,DEL=1,SIDE=1.0)
for kv in os.environ.get('HAIR','').split(','):
    if '=' in kv: k,v=kv.split('='); HP[k]=float(v)
rng=np.random.default_rng(int(HP['SEED']))
hm=[o for o in (globals().get('new') or bpy.data.objects) if o.type=='MESH'][0]
me=hm.data; mw=hm.matrix_world
V=np.array([mw@v.co for v in me.vertices])
# 원래 카드 머리카락 지움
if HP['DEL']:
    hid=[i for i,m in enumerate(me.materials) if m and 'opacity' in m.name.lower()]
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in hid],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.to_mesh(me); bm.free()
    V=np.array([mw@v.co for v in me.vertices])
dsgn=-1   # 얼굴 = -y
EZ=ez if 'ez' in globals() and ez else V[:,2].max()-0.11
top=V[V[:,2]>EZ+0.0]
HC=np.array([0.0,(top[:,1].max()+top[:,1].min())/2,EZ-0.01]); HR=np.array([np.abs(top[:,0]).max(),(top[:,1].max()-top[:,1].min())/2,V[:,2].max()-HC[2]])
print('HAIR head HC',HC.round(3),'HR',HR.round(3))
def ell(p): d=(p-HC)/HR; return np.sqrt((d**2).sum(-1))
from mathutils.bvhtree import BVHTree
_bm=bmesh.new(); _bm.from_mesh(me); _bm.transform(mw); _BVH=BVHTree.FromBMesh(_bm)
def surf(p,off):   # 실제 머리 표면 밖 off 거리 이상으로
    hit,nn,_,dist=_BVH.find_nearest(Vector(p.tolist()))
    if hit is None: return p
    hit=np.array(hit); nn=np.array(nn); dd=np.dot(p-hit,nn)
    return p+nn*(off-dd) if dd<off else p
def nrm(p): g=(p-HC)/HR**2; return g/np.linalg.norm(g)
# 뿌리 위치: 타원체 위 고르게, 머리선 위만
def hairline_ok(p):
    d=(p-HC)/HR; front=-d[1]; side=abs(d[0])
    zf=EZ+0.05-0.012*side*2       # 앞 머리선
    if front>0.55: return p[2]>zf+0.005*(1-front)
    if front>0.0: return p[2]>EZ+0.012+0.02*front   # 관자·옆(귀 위)
    return p[2]>EZ-0.075-0.02*min(1,-front)          # 뒤(목덜미)
# 뿌리 = 얼굴 그림에서 검게 칠한 머리 덮개 위의 정점(살갗 위에는 안 남)
from PIL import Image as _PI
_tx=np.array(_PI.open(os.environ.get('TEXDIR','/tmp/rb/t14')+'/m024_head_color.png').convert('L')).astype(np.float32)
_uv=np.zeros((len(V),2))
for l in me.loops: _uv[l.vertex_index]=me.uv_layers[0].data[l.index].uv
_hx=(_uv[:,0]*(_tx.shape[1]-1)).astype(int).clip(0,_tx.shape[1]-1); _hy=((1-_uv[:,1])*(_tx.shape[0]-1)).astype(int).clip(0,_tx.shape[0]-1)
cap=(_tx[_hy,_hx]<45)&(V[:,2]>EZ-0.09)&((V[:,2]>EZ+0.03)|(V[:,1]>HC[1]-0.02))
# 머리선에서 1cm 안쪽만(가장자리 정점 빼기)
from mathutils.kdtree import KDTree as _KD
skin=V[(~cap)&(V[:,2]>EZ-0.09)]; _kd=_KD(len(skin))
for i,q in enumerate(skin): _kd.insert(Vector(q.tolist()),i)
_kd.balance(); dd=np.array([_kd.find(Vector(q.tolist()))[2] for q in V[cap]]); CV=V[cap][dd>float(HP.get('EDGE',0.008))]
print('HAIR cap verts',int(cap.sum()),'roots pool',len(CV))
roots=[]
for i in rng.choice(len(CV),int(HP['N']),replace=len(CV)<int(HP['N'])):
    roots.append(surf(CV[i]+rng.normal(size=3)*0.004,0.001))
roots=np.array(roots)
partx=HP['PARTX']*HP['SIDE']   # 가르마 = 화면 왼쪽(캐릭터 오른쪽) +x? → 얼굴 -y에서 화면 왼쪽은 +x
def flow(p,first):
    d=(p-HC)/HR; n=nrm(p); front=-d[1]
    if front>0.2: sink=HC+np.array([-0.6*HR[0]*HP['SIDE'],0.5*HR[1],1.25*HR[2]])   # 앞·위: 뒤 옆으로 쓸어 넘김
    elif front>-0.35: sink=HC+np.array([np.sign(d[0])*0.3*HR[0],1.1*HR[1],-0.55*HR[2]])
    else: sink=HC+np.array([d[0]*0.6*HR[0],0.7*HR[1],-1.4*HR[2]])
    dirv=sink-p; dirv=dirv-n*np.dot(dirv,n); return dirv/(np.linalg.norm(dirv)+1e-9)
cards=[]
for k,p0 in enumerate(roots):
    d=(p0-HC)/HR; front=-d[1]
    L=(0.15 if front>0.3 else 0.10 if front>-0.3 else 0.06)*rng.uniform(0.8,1.15)
    if abs(d[0])>0.6 and d[2]<0.55 and front>-0.5: L*=0.55   # 옆은 짧게
    lift=HP['LIFT']*max(0,(front-0.3)/0.7)**0.8*(1.0 if p0[0]*HP['SIDE']<partx+0.02 else 0.55)
    vol=HP['VOL']*(0.5+0.5*max(0,d[2]))*(0.25 if abs(d[0])>0.6 and d[2]<0.55 else 1.0)
    pts=[]; p=p0.copy()
    seg=int(HP['SEG']); step=L/seg
    for i in range(seg+1):
        t=i/seg
        off=0.003+vol*math.sin(min(1,t*1.6)*math.pi/2)
        q=surf(p,off) if i>0 else surf(p,0.002)
        q=q+np.array([0,0.25*lift*math.sin(min(1,t*1.5)*math.pi/2),lift*math.sin(min(1,t*1.5)*math.pi/2)*(1-0.55*t)])
        pts.append(q)
        p=p+flow(p,i==0)*step
    pts=np.array(pts)
    for _ in range(3): pts[1:-1]=(pts[:-2]+2*pts[1:-1]+pts[2:])/4
    pts=[surf(q,0.002) for q in pts]
    w=HP['WID']*rng.uniform(0.85,1.15)
    if False: print('DBG root',p0.round(3),'front',round(front,2),'pts',[tuple(x.round(3)) for x in pts[::3]])
    cards.append((np.array(pts),w,0))
# 앞머리 다발: 정수리 앞 가르마 반대쪽에서 이마로 내려옴
for f in range(int(HP['FR'])):
    x0=-HP['SIDE']*(0.006+0.01*f)+rng.uniform(-0.004,0.004)
    p0=surf(np.array([x0,HC[1]-HR[1]*0.55,HC[2]+HR[2]*0.78]),0.0)
    pts=[]; seg=int(HP['SEG'])
    for i in range(seg+1):
        t=i/seg
        a=t*1.0
        q=p0+np.array([-HP['SIDE']*0.014*t+0.003*math.sin(t*3+f), -0.018*math.sin(min(1,t*1.4)*math.pi/2), HP['LIFT']*0.35*math.sin(min(1,t*1.8)*math.pi)-0.08*t**1.5])
        q=surf(q,0.004+0.010*(1-t))
        pts.append(q)
    pts=np.array(pts)
    for _ in range(3): pts[1:-1]=(pts[:-2]+2*pts[1:-1]+pts[2:])/4
    cards.append((pts,HP['WID']*0.55,1))
# 메시 짓기
verts=[];faces=[];uvs=[]
for pts,w,kind in cards:
    base=len(verts); n_=len(pts)
    for i,q in enumerate(pts):
        t=i/(n_-1); tan=pts[min(i+1,n_-1)]-pts[max(i-1,0)]; tan/=np.linalg.norm(tan)+1e-9
        nn=nrm(q); side=np.cross(tan,nn); side/=np.linalg.norm(side)+1e-9
        ww=w*(0.35+0.65*min(1,t/0.22))*(1-0.65*t**1.4)
        verts+= [tuple(q-side*ww/2), tuple(q+side*ww/2)]
        u0=rng.uniform(0,0.75) if i==0 else uvs[base*1][0] if False else None
    u0=rng.integers(0,4)*0.25
    for i in range(n_):
        t=i/(n_-1); uvs+=[(u0,t),(u0+0.25,t)]
    for i in range(n_-1):
        a=base+2*i; faces.append((a,a+1,a+3,a+2))
mesh=bpy.data.meshes.new('HairM1'); mesh.from_pydata(verts,[],faces)
ul=mesh.uv_layers.new(name='UVMap')
for p_ in mesh.polygons:
    for li in p_.loop_indices: ul.data[li].uv=uvs[mesh.loops[li].vertex_index]
for p_ in mesh.polygons: p_.use_smooth=True
ho=bpy.data.objects.new('HairM1',mesh); bpy.context.scene.collection.objects.link(ho)
# 가닥 알파 그림(4칸 변형)
TP='/tmp/rb/hair/strand7.png'
if not os.path.exists(TP):
    from PIL import Image as PI
    Wt,Ht=512,1024; A=np.zeros((Ht,Wt),np.float32); Cc=np.zeros((Ht,Wt),np.float32)
    r2=np.random.default_rng(5); yy=np.arange(Ht)[:,None]
    for c in range(4):
        x0=c*128
        for s_ in range(34):   # 잔다발: 폭 3~9칸, 끝이 엇갈림, 다발마다 밝기 다름
            xc=x0+r2.uniform(8,120); wv=r2.uniform(2.5,7); L=r2.uniform(0.55,1.0)*Ht; br=r2.uniform(0.55,1.25)
            ph=r2.uniform(0,6); amp=r2.uniform(0.5,3)
            xs=np.arange(x0,x0+128)[None,:]
            cx_=xc+np.sin(yy/Ht*3+ph)*amp
            taper=np.clip(1-yy/L,0,1)**0.6
            d=np.abs(xs-cx_)/(wv*np.maximum(taper,0.15))
            a=np.clip(1-d,0,1)**0.7*(yy<L)*np.clip(yy/(Ht*0.08),0,1)
            fine=0.75+0.25*np.sin(xs*2.7+ph*7)
            A[:,x0:x0+128]=np.maximum(A[:,x0:x0+128],a*0.95)
            Cc[:,x0:x0+128]=np.where(a>0.05,np.maximum(Cc[:,x0:x0+128],br*fine*(0.7+0.3*(1-d.clip(0,1)))),Cc[:,x0:x0+128])
    sheen=0.10*np.exp(-((yy/Ht-0.35)/0.12)**2)   # 윗부분에 빛 띠
    col=np.stack([0.05+0.06*Cc+sheen*Cc,0.047+0.055*Cc+sheen*Cc,0.047+0.052*Cc+sheen*Cc*1.05],-1)
    img=np.concatenate([col,A[...,None]],-1)
    PI.fromarray((img*255).clip(0,255).astype(np.uint8)[::-1]).save(TP)
m=bpy.data.materials.new('hair_m1'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
it=nt.nodes.new('ShaderNodeTexImage'); it.image=bpy.data.images.load(TP)
nt.links.new(it.outputs['Color'],b.inputs['Base Color']); nt.links.new(it.outputs['Alpha'],b.inputs['Alpha'])
b.inputs['Roughness'].default_value=0.58
if 'Specular IOR Level' in b.inputs: b.inputs['Specular IOR Level'].default_value=0.15
if 'Coat Weight' in b.inputs: pass
if hasattr(m,'surface_render_method'): m.surface_render_method='DITHERED'
m.use_backface_culling=False
mesh.materials.append(m)
print('HAIR cards',len(cards),'verts',len(verts))
