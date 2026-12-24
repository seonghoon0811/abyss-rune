# rb_swap 안에서(내보내기 전에) 실행: 게임 몸에 크고 모난 어깨받이(테두리 밝은 금속) + 긴 앞·뒤 천 자락·옆 가죽 자락을 붙이고
# 뼈 무게를 단순하게 줌(어깨받이 = 쇄골→위팔, 자락 = 골반→허벅지). 얼굴 살 재질은 거칠기 고정(내보낸 뒤 젖은 듯 번들거림 막기).
import bpy, bmesh, numpy as np, math, os
from mathutils import Vector
P=dict(PS=float(os.environ.get('PS','1.0')), FL=float(os.environ.get('FL','0.50')))
def mat(name,col,metal,rough):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough; return m
M_PL=mat('hero_pauldron_steel',(0.50,0.50,0.53),0.9,0.32); M_TR=mat('hero_trim',(0.42,0.33,0.21),0.9,0.38)
def tinted(src,name,col):
    sm=bpy.data.materials.get(src)
    if sm is None: return mat(name,col,0.0,0.85)
    m=sm.copy(); m.name=name; nt=m.node_tree; b=nt.nodes.get('Principled BSDF')
    lk=[l for l in nt.links if l.to_socket==b.inputs['Base Color']]
    if lk:
        fs=lk[0].from_socket; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs['Factor'].default_value=1.0
        nt.links.new(fs,mx.inputs[6]); mx.inputs[7].default_value=(*col,1); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    return m
M_TB=tinted('hero_cloak','hero_tabard_red',(0.85,0.22,0.16)); M_LF=bpy.data.materials.get('hero_leather') or mat('hero_flapleather',(0.09,0.06,0.045),0.0,0.7)
# 어깨 위 망토 깃(hero_cowl)은 목둘레만 남김 → 어깨받이가 그 자리에 앉음
CX=float(os.environ.get('CX','0.16'))
if 'hero_cowl' in [m.name for m in body.data.materials]:
    ci=[m.name for m in body.data.materials].index('hero_cowl'); bm=bmesh.new(); bm.from_mesh(body.data); mw_=body.matrix_world
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index==ci and any(abs((mw_@v.co).x)>CX for v in f.verts)],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.to_mesh(body.data); bm.free()
BV=np.array([body.matrix_world@v.co for v in body.data.vertices])
for o in [o for o in bpy.data.objects if o.type=='MESH' and o.parent==arm and o!=body]:
    BV=np.vstack([BV,np.array([o.matrix_world@v.co for v in o.data.vertices])])
def bw(n): return arm.matrix_world@arm.data.bones[n].head_local
objs=[]
def finish(name,verts,faces,mats_idx,ml,wfun):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts],[],faces)
    for m in ml: me.materials.append(m)
    for p,mi in zip(me.polygons,mats_idx): p.material_index=mi
    uvl=me.uv_layers.new(name='UVMap')
    for p_ in me.polygons:
        for li in p_.loop_indices:
            co=me.vertices[me.loops[li].vertex_index].co; uvl.data[li].uv=((co.x+co.y)*2.0,co.z*2.0)
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    sd=o.modifiers.new('s','SOLIDIFY'); sd.thickness=0.007; sd.offset=1.0
    bpy.context.view_layer.objects.active=o
    with bpy.context.temp_override(object=o,active_object=o): bpy.ops.object.modifier_apply(modifier='s')
    W=wfun(np.array([v.co for v in o.data.vertices]))
    for bn in W:
        g=o.vertex_groups.new(name=bn)
        for i,w in enumerate(W[bn]):
            if w>1e-3: g.add([i],float(w),'REPLACE')
    objs.append(o)
# --- 어깨받이: 위팔 축을 감는 모난 겹판 4장 + 맨 위 덮개, 아래 가장자리에 밝은 테두리 ---
for sx in (1,-1):
    sh=bw('upperarm_l' if sx>0 else 'upperarm_r'); ax=np.array([sh.x,sh.y,sh.z])
    V=[];F=[];MI=[]
    NS=6; A0,A1=math.radians(-100),math.radians(95)
    lames=[(0.140,0.085,0.020,0.0),(0.200,0.062,0.014,0.12),(0.240,0.056,0.011,0.24),(0.276,0.050,0.008,0.36)]
    for k,(x0,wd,mg,dr) in enumerate(lames):
        x0*=1.0; xa,xb=x0*sx,(x0+wd*P['PS'])*sx
        sl=BV[(np.abs(BV[:,0])>min(abs(xa),abs(xb))-0.02)&(np.abs(BV[:,0])<max(abs(xa),abs(xb))+0.02)&(BV[:,2]>ax[2]-0.06)]
        rr=np.hypot(sl[:,1]-ax[1],sl[:,2]-ax[2]); r=float(np.clip(np.percentile(rr[rr<0.17],95)+mg,0.08,0.13 if k==0 else 0.122))
        r*=P['PS']**0.5; print('lame',sx,k,round(r,3))
        base=len(V)
        for j in range(NS+1):
            a=A0+(A1-A0)*j/NS
            for xi,(xx,dz) in enumerate(((xa,0.0),(xb,-dr*0.10))):
                rad=r+(0.022 if xi==1 else 0)
                V.append((xx, ax[1]+math.sin(a)*rad, ax[2]+math.cos(a)*rad+dz))
        for j in range(NS):
            i=base+j*2; F.append((i,i+2,i+3,i+1)); MI.append(0)
        # 바깥 가장자리 테두리 띠
        tb=len(V)
        for j in range(NS+1):
            a=A0+(A1-A0)*j/NS; rad=r+0.025
            for xx in (xb-0.007*sx, xb+0.003*sx):
                V.append((xx, ax[1]+math.sin(a)*rad, ax[2]+math.cos(a)*rad-dr*0.10))
        for j in range(NS):
            i=tb+j*2; F.append((i,i+2,i+3,i+1)); MI.append(1)
    def wf(X,sx=sx):
        t=np.clip((np.abs(X[:,0])-0.15)/0.10,0,1)
        return {('upperarm_l' if sx>0 else 'upperarm_r'):t, ('clavicle_l' if sx>0 else 'clavicle_r'):1-t}
    finish('Hero_Pauldron_'+('l' if sx>0 else 'r'),V,F,MI,[M_PL,M_TR],wf)
# --- 긴 앞·뒤 천 자락(골반 띠에서 무릎 아래까지), 옆 가죽 자락 ---
zt=1.02; zb=zt-0.52*(P['FL']/0.5)
def tabard(name,side,xc,w0,w1,wfun,split=0.0,inner=None):
    # split: 아래쪽 몇 할을 가운데로 갈라 두 갈래(혀)로 — 붉은 바지처럼 읽히지 않게. inner: 안쪽 가장자리 x를 고정(두 자락 사이 틈)
    rows=10; NC=7; V=[];F=[];MI=[]; prev=None; xcs=[]
    for i in range(rows+1):
        t=i/rows; z=zt+(zb-zt)*t; w=w0+(w1-w0)*t
        c=xc if inner is None else (inner+w)*np.sign(xc)
        xcs.append(c)
        band=BV[(np.abs(BV[:,2]-z)<0.03)&(np.abs(BV[:,0]-c)<w+0.03)]
        if len(band)==0: band=BV[(np.abs(BV[:,2]-zt)<0.03)&(np.abs(BV[:,0]-c)<w+0.03)]
        ys=band[:,1].min()-0.022 if side<0 else band[:,1].max()+0.022
        if prev is not None: ys=min(ys,prev) if side<0 else max(ys,prev)
        prev=ys
        for k,xx in enumerate(np.linspace(-w,w,NC)):
            zz=z
            if split>0 and i==rows: zz=z+(zt-zb)*0.06*(1-abs(xx/w))  # 갈래 끝을 살짝 둥글게(가운데 짧게)
            V.append((c+xx,ys+side*0.010*(xx/w)**2,zz))
    gap=set()
    if split>0: gap={NC//2-1,NC//2}
    for i in range(rows):
        lower=(i+1)/rows>1-split
        for j in range(NC-1):
            if lower and j in gap: continue
            a=i*NC+j; F.append((a,a+1,a+NC+1,a+NC)); MI.append(0)
    hb=len(V)
    for dz in (0.03,-0.002):
        for j in range(NC): x,y,_=V[rows*NC+j]; V.append((x,y+side*0.004,zb+dz))
    for j in range(NC-1):
        if split>0 and j in gap: continue
        F.append((hb+j,hb+j+1,hb+j+NC+1,hb+j+NC)); MI.append(1)
    finish(name,V,F,MI,[M_TB,M_TR],wfun)
def wl(X): t=np.clip((zt-X[:,2])/(zt-zb),0,1); return {'pelvis':1-0.55*t,'thigh_l':0.55*t}
def wr(X): t=np.clip((zt-X[:,2])/(zt-zb),0,1); return {'pelvis':1-0.55*t,'thigh_r':0.55*t}
def wb(X): t=np.clip((zt-X[:,2])/(zt-zb),0,1); return {'pelvis':1-0.4*t,'thigh_l':0.2*t,'thigh_r':0.2*t}
TW=float(os.environ.get('TW','1.35'))  # 앞 자락 너비 배율(6판 = 1.0)
xc_=0.055+0.045*(TW-1)*0.5
SPL=float(os.environ.get('SPLIT','0.45')); INN=float(os.environ.get('INNER','0.010'))
tabard('Hero_Tabard_fl',-1,xc_,0.045*TW,0.055*TW,wl,SPL,INN); tabard('Hero_Tabard_fr',-1,-xc_,0.045*TW,0.055*TW,wr,SPL,INN)
tabard('Hero_Tabard_b',1,0.0,0.12*min(TW,1.2),0.15*min(TW,1.2),wb,SPL*0.8)
for sx in (1,-1):
    V=[];F=[];MI=[]; zs=0.98; ze=0.70
    for i in range(7):
        t=i/6; z=zs+(ze-zs)*t
        band=BV[(np.abs(BV[:,2]-z)<0.03)&(BV[:,0]*sx>0.05)]
        xo=np.abs(band[:,0]).max()+0.02 if len(band) else 0.2
        if i>0: xo=max(xo,prev)
        prev=xo
        for yy in np.linspace(-0.07,0.06,4): V.append((sx*xo,yy+0.02,z))
    for i in range(6):
        for j in range(3): a=i*4+j; F.append((a,a+1,a+5,a+4)); MI.append(0)
    def wf(X,sx=sx):
        t=np.clip((zs-X[:,2])/(zs-ze),0,1); return {'pelvis':1-0.7*t,('thigh_l' if sx>0 else 'thigh_r'):0.7*t}
    finish('Hero_SideFlap_'+('l' if sx>0 else 'r'),V,F,MI,[M_LF,M_TR],wf)
for o in objs:
    o.parent=arm; md=o.modifiers.new('Armature','ARMATURE'); md.object=arm
    for p in o.data.polygons: p.use_smooth=False
# 얼굴 살·머리카락 재질: 거칠기 고정
for m in bpy.data.materials:
    if m.node_tree and ('head' in m.name.lower() or 'body' in m.name.lower()) and 'hero' not in m.name.lower():
        b=m.node_tree.nodes.get('Principled BSDF')
        if b:
            for l in list(b.inputs['Roughness'].links): m.node_tree.links.remove(l)
            b.inputs['Roughness'].default_value=0.62
            if 'Specular IOR Level' in b.inputs:
                for l in list(b.inputs['Specular IOR Level'].links): m.node_tree.links.remove(l)
                b.inputs['Specular IOR Level'].default_value=0.3
# DARKEN: 몸 옷을 어둡게 해 밝은 쇠 어깨받이·붉은 자락과 밝고 어두운 면을 크게 나눔(바닥 회갈색과도 갈림)
for nm_,k_ in (('hero_tunic',0.45),('hero_trousers',0.5),('hero_cowl',0.6),('hero_cloak',0.6)):
    m_=bpy.data.materials.get(nm_)
    if not m_: continue
    nt=m_.node_tree; b=nt.nodes.get('Principled BSDF'); lk=[l for l in nt.links if l.to_socket==b.inputs['Base Color']]
    if lk:
        fs=lk[0].from_socket; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs['Factor'].default_value=1.0
        nt.links.new(fs,mx.inputs[6]); mx.inputs[7].default_value=(k_,k_,k_*1.02,1); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
print('GEAR OK',[o.name for o in objs])
