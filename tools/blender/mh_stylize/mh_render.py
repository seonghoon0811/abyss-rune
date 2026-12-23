import bpy, sys, math, mathutils, bmesh
from mathutils import Vector
argv=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
src=argv[0]; out=argv[1]
bpy.ops.wm.open_mainfile(filepath=src)
sc=bpy.context.scene
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
body=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('BodyMesh')]
HIDE=('saliva','eyeshell','eyeEdge','cartilage','LOD','HiLOD')+(() if __import__('os').environ.get('TEX') else ('eyelashes',))
NOBROW=__import__('os').environ.get('NOBROW')
def mat(name,col,rough=0.5,sss=0.0):
    m=bpy.data.materials.new(name);m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1);b.inputs['Roughness'].default_value=rough
    if sss: b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(0.01,0.004,0.002)
    return m
SKIN=(0.80,0.62,0.53); BROW_H=float(__import__('os').environ.get('BROW_H','0.019'))
skin=mat('skin',SKIN,0.45,0.3); eye=bpy.data.materials.new('eye');eye.use_nodes=True
nt=eye.node_tree;b=nt.nodes['Principled BSDF'];b.inputs['Roughness'].default_value=0.08
uv=nt.nodes.new('ShaderNodeTexCoord');sep=nt.nodes.new('ShaderNodeSeparateXYZ');nt.links.new(uv.outputs['UV'],sep.inputs[0])
mx=nt.nodes.new('ShaderNodeMath');mx.operation='SUBTRACT';mx.inputs[1].default_value=0.5;nt.links.new(sep.outputs[0],mx.inputs[0])
my=nt.nodes.new('ShaderNodeMath');my.operation='SUBTRACT';my.inputs[1].default_value=0.5;nt.links.new(sep.outputs[1],my.inputs[0])
cm=nt.nodes.new('ShaderNodeCombineXYZ');nt.links.new(mx.outputs[0],cm.inputs[0]);nt.links.new(my.outputs[0],cm.inputs[1])
ln=nt.nodes.new('ShaderNodeVectorMath');ln.operation='LENGTH';nt.links.new(cm.outputs[0],ln.inputs[0])
ramp=nt.nodes.new('ShaderNodeValToRGB');nt.links.new(ln.outputs['Value'],ramp.inputs[0])
e=ramp.color_ramp.elements;e[0].position=0.0;e[0].color=(0.01,0.01,0.01,1);e[1].position=1.0;e[1].color=(0.85,0.83,0.8,1)
for pos,col in ((0.045,(0.01,0.01,0.01,1)),(0.06,(0.18,0.13,0.08,1)),(0.11,(0.28,0.22,0.14,1)),(0.125,(0.05,0.04,0.03,1)),(0.14,(0.85,0.83,0.8,1))):
    el=e.new(pos);el.color=col
nt.links.new(ramp.outputs[0],b.inputs['Base Color']); teeth=mat('teeth',(0.8,0.78,0.72),0.4); lash=mat('lash',(0.02,0.02,0.02),0.6)
inv=mat('inv',(0,0,0)); inv.node_tree.nodes.clear(); o=inv.node_tree.nodes.new('ShaderNodeOutputMaterial'); t=inv.node_tree.nodes.new('ShaderNodeBsdfTransparent'); inv.node_tree.links.new(t.outputs[0],o.inputs[0])
ORIG=[m.name for m in face.data.materials]
for i,m in enumerate(face.data.materials):
    n=m.name
    if any(h in n for h in HIDE): face.data.materials[i]=inv
    elif n.startswith('eye'+'L') or n.startswith('eyeR'): face.data.materials[i]=eye
    elif n.startswith('teeth'): face.data.materials[i]=teeth
    elif n.startswith('eyelashes'): face.data.materials[i]=lash
    else: face.data.materials[i]=skin
for b in body:
    for i in range(len(b.data.materials)): b.data.materials[i]=skin
# brows as vertex attribute
import numpy as np
n=len(face.data.vertices); co=np.empty(n*3); face.data.vertices.foreach_get('co',co); co=co.reshape(-1,3)
Mw=np.array(face.matrix_world); Wp=(np.c_[co,np.ones(n)]@Mw.T)[:,:3]
mi=np.empty(len(face.data.polygons),dtype=np.int32); face.data.polygons.foreach_get('material_index',mi)
vm=np.full(n,-1)
for p,m in zip(face.data.polygons,mi):
    for v in p.vertices:
        if vm[v]<0: vm[v]=m
nm=[m.name for m in face.data.materials]
def cen_of(pref): 
    ids=[i for i,x in enumerate(ORIG) if x.startswith(pref)]; return Wp[np.isin(vm,ids)].mean(0)

eL=cen_of('eyeLeft'); eR=cen_of('eyeRight')
B=np.zeros(n)
for e in (eL,eR):
    sg=np.sign(e[0]); u=(Wp[:,0]-e[0])*sg  # outward
    t=np.clip((u+0.016)/0.05,0,1)
    zc=e[2]+BROW_H+0.004*np.sin(t*np.pi*0.8)-0.003*t-0.003*(1-t)**2
    th=0.0065*(1-0.55*t)+0.0012
    inside=(u>-0.016)&(u<0.034)
    soft=np.clip(1-np.abs(Wp[:,2]-zc)/th,0,1)**0.7
    edge=np.clip((u+0.016)/0.006,0,1)*np.clip((0.034-u)/0.006,0,1)
    B=np.maximum(B,soft*edge*inside*(Wp[:,1]<e[1]+0.01))
B[np.isin(vm,[i for i,x in enumerate(ORIG) if not x.startswith('head_shader')])]=0
if NOBROW: B[:]=0
# makeup masks: lips, lid liner, blush
headm=np.isin(vm,[i for i,x in enumerate(ORIG) if x.startswith('head_shader')])
teethW=Wp[np.isin(vm,[i for i,x in enumerate(ORIG) if x.startswith('teeth')])]
mz=teethW[:,2].mean()+0.002; my=teethW[:,1].min()
LIP=np.clip(1-np.sqrt((Wp[:,0]/0.024)**2+((Wp[:,2]-mz)/0.011)**2),0,1)**0.6*(Wp[:,1]<my+0.002)*headm
LIN=np.zeros(n); BL=np.zeros(n)
for e,pref in ((eL,'eyeLeft'),(eR,'eyeRight')):
    rr=np.linalg.norm(Wp-e,axis=1)
    er=np.percentile(rr[np.isin(vm,[i for i,x in enumerate(ORIG) if x.startswith(pref)])],95)
    LIN=np.maximum(LIN,np.clip(1-np.abs(rr-er*1.02)/(er*float(__import__('os').environ.get('LINW','0.12'))),0,1)*((e[1]-Wp[:,1])>er*0.7)*(Wp[:,1]<e[1]-0.004)*headm*(Wp[:,2]>e[2]-0.004))
    BL=np.maximum(BL,np.exp(-(((Wp[:,0]-e[0]*1.25)/0.02)**2+((Wp[:,2]-(e[2]-0.035))/0.015)**2))*headm*(Wp[:,1]<e[1]))
for nmz,arr in (('lip',LIP),('lin',LIN),('bl',BL)):
    a2=face.data.color_attributes.new(nmz,'FLOAT_COLOR','POINT'); c2=np.repeat(arr[:,None],4,1); c2[:,3]=1; a2.data.foreach_set('color',c2.ravel())
at=face.data.color_attributes.new('brow','FLOAT_COLOR','POINT')
col=np.repeat(B[:,None],4,1); col[:,3]=1; at.data.foreach_set('color',col.ravel())
nt=skin.node_tree; bsdf=nt.nodes['Principled BSDF']
a=nt.nodes.new('ShaderNodeAttribute'); a.attribute_name='brow'
mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'
mx.inputs[6].default_value=(*SKIN,1); mx.inputs[7].default_value=(0.02,0.014,0.01,1)
nt.links.new(a.outputs['Fac'],mx.inputs[0])
last=mx.outputs[2]
HAS_SCALP='scalp' in face.data.color_attributes
for nmz,col,f in ((('scalp',(0.007,0.006,0.006),1.0),) if HAS_SCALP else ())+(('bl',(0.85,0.5,0.48),float(__import__('os').environ.get('BLUSH','0.35'))),('lip',(0.62,0.32,0.3),float(__import__('os').environ.get('LIPF','0.75'))),('lin',(0.05,0.03,0.025),float(__import__('os').environ.get('LINF','0.9')))):
    aa=nt.nodes.new('ShaderNodeAttribute'); aa.attribute_name=nmz
    mm=nt.nodes.new('ShaderNodeMath'); mm.operation='MULTIPLY'; mm.inputs[1].default_value=f; nt.links.new(aa.outputs['Fac'],mm.inputs[0])
    mxx=nt.nodes.new('ShaderNodeMix'); mxx.data_type='RGBA'; nt.links.new(mm.outputs[0],mxx.inputs[0]); nt.links.new(last,mxx.inputs[6]); mxx.inputs[7].default_value=(*col,1); last=mxx.outputs[2]
nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=180; nz.inputs['Detail'].default_value=4
mv=nt.nodes.new('ShaderNodeMix'); mv.data_type='RGBA'; mv.blend_type='OVERLAY'; mv.inputs[0].default_value=(0.0 if __import__('os').environ.get('PAINT') else 0.06)
nt.links.new(last,mv.inputs[6]); nt.links.new(nz.outputs['Color'],mv.inputs[7]); last=mv.outputs[2]
bmp=nt.nodes.new('ShaderNodeBump'); bmp.inputs['Strength'].default_value=0.04; bmp.inputs['Distance'].default_value=0.0005
nt.links.new(nz.outputs['Fac'],bmp.inputs['Height']); nt.links.new(bmp.outputs[0],bsdf.inputs['Normal'])
nt.links.new(last,bsdf.inputs['Base Color'])
if HAS_SCALP:
    sa=nt.nodes.new('ShaderNodeAttribute'); sa.attribute_name='scalp'
    inv=nt.nodes.new('ShaderNodeMath'); inv.operation='SUBTRACT'; inv.inputs[0].default_value=1; nt.links.new(sa.outputs['Fac'],inv.inputs[1])
    mspec=nt.nodes.new('ShaderNodeMath'); mspec.operation='MULTIPLY'; mspec.inputs[1].default_value=0.5; nt.links.new(inv.outputs[0],mspec.inputs[0]); nt.links.new(mspec.outputs[0],bsdf.inputs['Specular IOR Level'])
TEX=__import__('os').environ.get('TEX')
T=__import__('os').environ.get('TEXDIR','/tmp/sty/in/export/hero_m_tex/')
def timg(f,nc=False):
    i=bpy.data.images.load(T+f,check_existing=True)
    if nc: i.colorspace_settings.name='Non-Color'
    return i
def tex_skin(m,pre,makeup=True):
    nt=m.node_tree; b=nt.nodes['Principled BSDF']
    uvn=nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map='DiffuseUV'
    tc=nt.nodes.new('ShaderNodeTexImage'); tc.image=timg(pre+('_Basecolor_paint.png' if __import__('os').environ.get('PAINT') else '_Basecolor.png')); nt.links.new(uvn.outputs[0],tc.inputs[0])
    tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=timg(pre+'_Normal.png',True); nt.links.new(uvn.outputs[0],tn.inputs[0])
    ts=nt.nodes.new('ShaderNodeTexImage'); ts.image=timg(pre+'_SRMF.png',True); nt.links.new(uvn.outputs[0],ts.inputs[0])
    # DX->GL normal: invert G
    sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(tn.outputs[0],sp.inputs[0])
    iv=nt.nodes.new('ShaderNodeMath'); iv.operation='SUBTRACT'; iv.inputs[0].default_value=1; nt.links.new(sp.outputs[1],iv.inputs[1])
    cb=nt.nodes.new('ShaderNodeCombineColor'); nt.links.new(sp.outputs[0],cb.inputs[0]); nt.links.new(iv.outputs[0],cb.inputs[1]); nt.links.new(sp.outputs[2],cb.inputs[2])
    nm=nt.nodes.new('ShaderNodeNormalMap'); nm.uv_map='DiffuseUV'; nm.inputs['Strength'].default_value=NSTR; nt.links.new(cb.outputs[0],nm.inputs['Color'])
    nt.links.new(nm.outputs[0],b.inputs['Normal'])
    ss_=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(ts.outputs[0],ss_.inputs[0])
    rr=nt.nodes.new('ShaderNodeMapRange'); rr.inputs[3].default_value=RLO; rr.inputs[4].default_value=RHI; nt.links.new(ss_.outputs[1],rr.inputs[0]); nt.links.new(rr.outputs[0],b.inputs['Roughness'])
    if __import__('os').environ.get('PAINT'):
        nt.links.remove(b.inputs['Roughness'].links[0]); b.inputs['Roughness'].default_value=0.52
    # tone: slightly lift/brighten base (game beauty)
    hs=nt.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=SAT; hs.inputs['Value'].default_value=VAL; nt.links.new(tc.outputs[0],hs.inputs['Color'])
    return hs.outputs[0]
NSTR=float(__import__('os').environ.get('NSTR','0.5')); RLO=0.38; RHI=0.62; SAT=float(__import__('os').environ.get('SAT','0.95')); VAL=float(__import__('os').environ.get('VAL','1.08'))
if TEX:
    base=tex_skin(skin,'Head')
    nt=skin.node_tree
    for n in nt.nodes:
        if n.type=='MIX' and n.data_type=='RGBA' and n.inputs[6].is_linked==False and n.inputs[0].is_linked:
            nt.links.new(base,n.inputs[6])  # brow mix gets texture as A
    for l in list(nt.links):
        if l.to_node.type=='BUMP' or (l.to_socket.name=='Normal' and l.from_node.type=='BUMP'): nt.links.remove(l)
    bskin=mat('bskin',SKIN,0.5,0.3); 
    bb=tex_skin(bskin,'Body'); nt2=bskin.node_tree; nt2.links.new(bb,nt2.nodes['Principled BSDF'].inputs['Base Color'])
    for bo in body:
        for i in range(len(bo.data.materials)): bo.data.materials[i]=bskin
    # eyes
    for nmn in ('eye',):
        em=bpy.data.materials[nmn]; ent=em.node_tree; eb=ent.nodes['Principled BSDF']
        t=ent.nodes.new('ShaderNodeTexImage'); t.image=timg('Eyes_Color_paint.png' if __import__('os').environ.get('PAINT') else 'Eyes_Color.png'); u=ent.nodes.new('ShaderNodeUVMap'); u.uv_map='DiffuseUV'; ent.links.new(u.outputs[0],t.inputs[0]); ent.links.new(t.outputs[0],eb.inputs['Base Color'])
        if __import__('os').environ.get('EYESHADE'):   # 윗눈꺼풀 그늘
            _ez=float((eL[2]+eR[2])/2); _g=ent.nodes.new('ShaderNodeNewGeometry'); _sz=ent.nodes.new('ShaderNodeSeparateXYZ'); ent.links.new(_g.outputs['Position'],_sz.inputs[0])
            _mr=ent.nodes.new('ShaderNodeMapRange'); _mr.inputs[1].default_value=_ez-0.001; _mr.inputs[2].default_value=_ez+0.007; _mr.inputs[3].default_value=1.0; _mr.inputs[4].default_value=float(__import__('os').environ.get('EYESHADE')); ent.links.new(_sz.outputs[2],_mr.inputs[0])
            _mm=ent.nodes.new('ShaderNodeMix'); _mm.data_type='RGBA'; _mm.blend_type='MULTIPLY'; _mm.inputs[0].default_value=1.0; ent.links.new(t.outputs[0],_mm.inputs[6])
            _cc=ent.nodes.new('ShaderNodeCombineColor'); [ent.links.new(_mr.outputs[0],_cc.inputs[i]) for i in range(3)]; ent.links.new(_cc.outputs[0],_mm.inputs[7]); ent.links.new(_mm.outputs[2],eb.inputs['Base Color'])
    # lashes
    if __import__('os').environ.get('NOLOWLASH'):
        import bmesh as _bm
        for _ob in [o for o in bpy.data.objects if o.type=='MESH']:
            _ids=[i for i,mm in enumerate(_ob.data.materials) if mm and mm.name=='lash']
            if not _ids: continue
            _b=_bm.new(); _b.from_mesh(_ob.data); _mw=_ob.matrix_world
            _k=[f for f in _b.faces if f.material_index in _ids and (_mw@f.calc_center_median()).z < (eL[2] if (_mw@f.calc_center_median()).x*eL[0]>0 else eR[2])]
            _bm.ops.delete(_b,geom=_k,context='FACES'); _b.to_mesh(_ob.data); _b.free()
    lm=bpy.data.materials['lash']; lnt=lm.node_tree; lb=lnt.nodes['Principled BSDF']
    t=lnt.nodes.new('ShaderNodeTexImage'); t.image=timg('Eyelashes_Color.png'); u=lnt.nodes.new('ShaderNodeUVMap'); u.uv_map='DiffuseUV'; lnt.links.new(u.outputs[0],t.inputs[0])
    _la=lnt.nodes.new('ShaderNodeMath'); _la.operation='MULTIPLY'; _la.use_clamp=True; _la.inputs[1].default_value=float(__import__('os').environ.get('LASH','1')); lnt.links.new(t.outputs['Alpha'],_la.inputs[0]); lnt.links.new(_la.outputs[0],lb.inputs['Alpha']); lb.inputs['Base Color'].default_value=(0.01,0.008,0.008,1)
    tm=bpy.data.materials['teeth']; tnt=tm.node_tree; t=tnt.nodes.new('ShaderNodeTexImage'); t.image=timg('Teeth_Color.png'); u=tnt.nodes.new('ShaderNodeUVMap'); u.uv_map='DiffuseUV'; tnt.links.new(u.outputs[0],t.inputs[0]); tnt.links.new(t.outputs[0],tnt.nodes['Principled BSDF'].inputs['Base Color'])
vs=[face.matrix_world@v.co for v in face.data.vertices]
zs=[v.z for v in vs]; ztop=max(zs)
c=Vector((0,0,0)); 
cen=Vector((0,(min(v.y for v in vs)+max(v.y for v in vs))/2, ztop-0.12))
if __import__('os').environ.get('CENZ'): cen.z=float(__import__('os').environ['CENZ'])
sc.render.engine='CYCLES'; sc.cycles.samples=int(argv[2]) if len(argv)>2 else 24; sc.cycles.device='CPU'; sc.cycles.transparent_max_bounces=128; sc.cycles.max_bounces=16
sc.render.resolution_x=int(__import__('os').environ.get('RX','600')); sc.render.resolution_y=int(__import__('os').environ.get('RY','700'))
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True
w.node_tree.nodes['Background'].inputs[0].default_value=(0.32,0.32,0.34,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.18
sc.view_settings.view_transform='AgX'
try: sc.view_settings.look='AgX - Medium High Contrast'
except Exception as ex: print('look',ex)
LS=float(__import__('os').environ.get('LSCALE','1'))
def light(name,loc,energy,size):
    loc=tuple(cen[i]+(loc[i]-cen[i])*LS for i in range(3)); energy*=LS*LS; size*=LS
    l=bpy.data.lights.new(name,'AREA'); l.energy=energy; l.size=size
    ob=bpy.data.objects.new(name,l); sc.collection.objects.link(ob); ob.location=loc
    d=cen-Vector(loc); ob.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
FWD=-1  # face looks to -Y
light('key',(cen.x-0.55,cen.y+FWD*0.75,cen.z+0.55),float(__import__('os').environ.get('LKEY','30')),0.6)
light('fill',(cen.x+0.7,cen.y+FWD*0.6,cen.z+0.0),float(__import__('os').environ.get('LFILL','4')),1.2)
light('rim',(cen.x+0.3,cen.y-FWD*0.8,cen.z+0.5),30,0.5)
light('front',(cen.x+0.05,cen.y+FWD*1.0,cen.z+0.15),float(__import__('os').environ.get('LFRONT','10')),1.5)
if __import__('os').environ.get('WARDEN'):
    import sys as _s; _s.path.insert(0,'/tmp/sty'); import warden_shot as WS
    sc.cycles.samples=int(argv[2]) if len(argv)>2 else 24
    WS.build(sc, face, eL, eR, out, sc.cycles.samples); raise SystemExit
if __import__('os').environ.get('SELECT'):
    import sys as _s; _s.path.insert(0,'/tmp/sty'); import select_shot as SS
    if __import__('os').environ.get('OUTFIT'):
        import outfit_shot as OS; hz=OS.build(sc, face, float((eL[2]+eR[2])/2), eL)
    else: SS.build(sc, face, float((eL[2]+eR[2])/2), eL); hz=1.45
    SS.stage(sc, cen)
    sc.cycles.samples=int(argv[2]) if len(argv)>2 else 24
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
    for tag,res,lens,loc,tgt in (('sel',(900,1350),55,(1.25,-3.6,1.25),(0,0,0.98)),('selclose',(900,1100),70,(0.55,-1.9,hz+0.02),(0,0,hz-0.13)),('game',(1920,1080),'fov38',(-9.328,-9.328,19.740),(0,0,0.9))):
        sc.render.resolution_x,sc.render.resolution_y=res
        if lens=='fov38': cam.sensor_fit='VERTICAL'; cam.angle_y=math.radians(38)
        else: cam.sensor_fit='AUTO'; cam.lens=lens
        co.location=loc; co.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=f'{out}_{tag}.png'; bpy.ops.render.render(write_still=True)
    raise SystemExit
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
VIEWS=(('front',0),('34',35),('side',90)) if len(argv)<4 else tuple((v,{'front':0,'34':35,'side':90}[v]) for v in argv[3].split(','))
for tag,ang in VIEWS:
    a=math.radians(ang); dist=float(__import__('os').environ.get('DIST','1.0'))
    co.location=(cen.x+math.sin(a)*dist, cen.y+FWD*math.cos(a)*dist, cen.z+0.01)
    co.rotation_euler=(cen-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_{tag}.png'; bpy.ops.render.render(write_still=True)
print('CEN',cen)
