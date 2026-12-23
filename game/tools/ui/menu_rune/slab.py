"""메뉴 룬 돌판: 깨진 검은 돌판 + 틈 속 결정 + 깊게 새긴 문양(홈 바닥만 빛).
python slab.py out glyph.png R G B [LIT=1] [SEED=1] [RES=384]"""
import bpy, bmesh, sys, math, random
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:]
OUT,GLY=a[0],a[1]; COL=(float(a[2]),float(a[3]),float(a[4]))
kv=dict(x.split('=') for x in a[5:])
LIT=float(kv.get('LIT',1)); SEED=int(kv.get('SEED',1)); RES=int(kv.get('RES',384))
random.seed(SEED)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
# ---- 판 모양: 길쭉한 깨진 육각
bm=bmesh.new(); n=9; pts=[]
for i in range(n):
    t=i/n*math.tau+random.uniform(-.18,.18)
    rx,rz=0.78,1.08
    r=random.uniform(.84,1.04)
    pts.append(bm.verts.new((math.sin(t)*rx*r,0,math.cos(t)*rz*r)))
f=bm.faces.new(pts)
ex=bmesh.ops.extrude_face_region(bm,geom=[f]); 
for v in [g for g in ex['geom'] if isinstance(g,bmesh.types.BMVert)]: v.co.y+=0.36
bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
bmc=bm.copy()
for i in range(int(kv.get('CUTS',14))):
    t=random.uniform(0,math.tau); ny=random.choice((-1,1))*random.uniform(.5,1.4)
    no=Vector((math.sin(t),ny,math.cos(t))).normalized()
    mx=max(v.co.dot(no) for v in bm.verts)
    d=mx-random.uniform(.05,.16)
    geom=bm.verts[:]+bm.edges[:]+bm.faces[:]
    bmesh.ops.bisect_plane(bm,geom=geom,plane_co=no*d,plane_no=no,clear_outer=True)
    bnd=[e for e in bm.edges if e.is_boundary]
    if bnd: bmesh.ops.holes_fill(bm,edges=bnd)
# 한 모서리를 깊게 떼어 속 결정이 드러나게
tb=random.uniform(0,math.tau); nob=Vector((math.sin(tb),-random.uniform(.5,.9),math.cos(tb))).normalized()
mx=max(v.co.dot(nob) for v in bm.verts)
bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=nob*(mx-float(kv.get('BITE',0.30))),plane_no=nob,clear_outer=True)
bnd=[e for e in bm.edges if e.is_boundary]
if bnd: bmesh.ops.holes_fill(bm,edges=bnd)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
# 결정 몸: 조금 작게, 자잘한 면으로
bmesh.ops.scale(bmc,vec=(0.9,0.66,0.9),verts=bmc.verts,space=__import__("mathutils").Matrix.Translation((0,-0.18,0)))
for i in range(34):
    t=random.uniform(0,math.tau); no=Vector((math.sin(t),random.uniform(-2.6,2.6),math.cos(t))).normalized()
    mx2=max(v.co.dot(no) for v in bmc.verts)
    bmesh.ops.bisect_plane(bmc,geom=bmc.verts[:]+bmc.edges[:]+bmc.faces[:],plane_co=no*(mx2-random.uniform(.02,.08)),plane_no=no,clear_outer=True)
    bnd=[e for e in bmc.edges if e.is_boundary]
    if bnd: bmesh.ops.holes_fill(bmc,edges=bnd)
bmesh.ops.recalc_face_normals(bmc,faces=bmc.faces[:])
mec=bpy.data.meshes.new('core'); bmc.to_mesh(mec); core=bpy.data.objects.new('core',mec); sc.collection.objects.link(core)
core.location.y=0.0
me=bpy.data.meshes.new('slab'); bm.to_mesh(me); ob=bpy.data.objects.new('slab',me); sc.collection.objects.link(ob)
ob.location.y=-0.18
# ---- 재질
m=bpy.data.materials.new('stone'); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; Lk=nt.links; N.clear()
out=N.new('ShaderNodeOutputMaterial'); bs=N.new('ShaderNodeBsdfPrincipled')
tc=N.new('ShaderNodeTexCoord')
nz=N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=7; nz.inputs['Detail'].default_value=8
nz2=N.new('ShaderNodeTexNoise'); nz2.inputs['Scale'].default_value=14; nz2.inputs['Detail'].default_value=6
vor=N.new('ShaderNodeTexVoronoi'); vor.feature='DISTANCE_TO_EDGE'; vor.inputs['Scale'].default_value=3.2
for t in (nz,nz2,vor): Lk.new(tc.outputs['Object'],t.inputs['Vector'])
ramp=N.new('ShaderNodeValToRGB'); e=ramp.color_ramp.elements
e[0].position=.3; e[0].color=(0.018,0.017,0.017,1); e[1].position=.75; e[1].color=(0.075,0.07,0.066,1)
Lk.new(nz.outputs['Fac'],ramp.inputs['Fac'])
# 문양 마스크: 앞면(-Y) 투영
mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1/1.5,1,1/1.5); mp.inputs['Location'].default_value=(.5,0,.5)
Lk.new(tc.outputs['Object'],mp.inputs['Vector'])
sx=N.new('ShaderNodeSeparateXYZ'); Lk.new(mp.outputs['Vector'],sx.inputs['Vector'])
cb=N.new('ShaderNodeCombineXYZ'); Lk.new(sx.outputs['X'],cb.inputs['X']); Lk.new(sx.outputs['Z'],cb.inputs['Y'])
img=N.new('ShaderNodeTexImage'); img.image=bpy.data.images.load(GLY); img.extension='CLIP'; img.image.colorspace_settings.name='Non-Color'
Lk.new(cb.outputs['Vector'],img.inputs['Vector'])
geo=N.new('ShaderNodeNewGeometry'); front=N.new('ShaderNodeSeparateXYZ'); Lk.new(geo.outputs['Normal'],front.inputs['Vector'])
fm=N.new('ShaderNodeMapRange'); fm.inputs['From Min'].default_value=-0.55; fm.inputs['From Max'].default_value=-0.85
Lk.new(front.outputs['Y'],fm.inputs['Value'])
gm=N.new('ShaderNodeMath'); gm.operation='MULTIPLY'; Lk.new(img.outputs['Color'],gm.inputs[0]); Lk.new(fm.outputs['Result'],gm.inputs[1])
# 금(crack): 보로노이 가장자리 가는 선
ck=N.new('ShaderNodeMapRange'); ck.inputs['From Min'].default_value=0.018; ck.inputs['From Max'].default_value=0.0
Lk.new(vor.outputs['Distance'],ck.inputs['Value'])
ckn=N.new('ShaderNodeMath'); ckn.operation='MULTIPLY'; Lk.new(ck.outputs['Result'],ckn.inputs[0])
ckm=N.new('ShaderNodeMapRange'); ckm.inputs['From Min'].default_value=0.66; ckm.inputs['From Max'].default_value=0.74
Lk.new(nz.outputs['Fac'],ckm.inputs['Value']); Lk.new(ckm.outputs['Result'],ckn.inputs[1])
# 높이: 홈은 파이고 금도 파임
h=N.new('ShaderNodeMath'); h.operation='MULTIPLY_ADD'; h.inputs[1].default_value=-0.9
Lk.new(gm.outputs['Value'],h.inputs[0])
h2=N.new('ShaderNodeMath'); h2.operation='ADD'; Lk.new(nz2.outputs['Fac'],h2.inputs[0]); Lk.new(h.outputs['Value'],h2.inputs[1])
h3=N.new('ShaderNodeMath'); h3.operation='MULTIPLY_ADD'; h3.inputs[1].default_value=-0.6
Lk.new(ckn.outputs['Value'],h3.inputs[0]); Lk.new(h2.outputs['Value'],h3.inputs[2])
Lk.new(h2.outputs['Value'],h.inputs[2]) if False else None
h.inputs[2].default_value=0
bump=N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=0.7; bump.inputs['Distance'].default_value=0.07
Lk.new(h3.outputs['Value'],bump.inputs['Height']); Lk.new(bump.outputs['Normal'],bs.inputs['Normal'])
# 홈 바닥만 빛: 마스크^3
pw=N.new('ShaderNodeMath'); pw.operation='POWER'; pw.inputs[1].default_value=5.0; Lk.new(gm.outputs['Value'],pw.inputs[0])
# 홈 벽(입술): 마스크 0.15~0.6 은 색 묻은 어두운 결정색
lip=N.new('ShaderNodeMapRange'); lip.inputs['From Min'].default_value=0.05; lip.inputs['From Max'].default_value=0.6; Lk.new(gm.outputs['Value'],lip.inputs['Value'])
basec=N.new('ShaderNodeMix'); basec.data_type='RGBA'; Lk.new(lip.outputs['Result'],basec.inputs['Factor'])
Lk.new(ramp.outputs['Color'],basec.inputs[6]); basec.inputs[7].default_value=(COL[0]*.06+.005,COL[1]*.06+.005,COL[2]*.06+.005,1)
Lk.new(basec.outputs[2],bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value=0.8
em=N.new('ShaderNodeMath'); em.operation='MULTIPLY_ADD'; em.inputs[1].default_value=1.0
Lk.new(pw.outputs['Value'],em.inputs[0])
ce=N.new('ShaderNodeMath'); ce.operation='MULTIPLY'; ce.inputs[1].default_value=0.25; Lk.new(ckn.outputs['Value'],ce.inputs[0])
Lk.new(ce.outputs['Value'],em.inputs[2])
es=N.new('ShaderNodeMath'); es.operation='MULTIPLY'; es.inputs[1].default_value=float(kv.get('GE',3.0))*LIT; Lk.new(em.outputs['Value'],es.inputs[0])
bs.inputs['Emission Color'].default_value=(*COL,1)
Lk.new(es.outputs['Value'],bs.inputs['Emission Strength'])
Lk.new(bs.outputs['BSDF'],out.inputs['Surface'])
ob.data.materials.append(m)
# ---- 틈 속 결정
cm=bpy.data.materials.new('cry'); cm.use_nodes=True; cn=cm.node_tree.nodes; cl=cm.node_tree.links; cb_=cn['Principled BSDF']
cb_.inputs['Base Color'].default_value=(COL[0]*.05,COL[1]*.05,COL[2]*.05,1); cb_.inputs['Roughness'].default_value=0.06
cb_.inputs['Emission Color'].default_value=(*COL,1)
ctc=cn.new('ShaderNodeTexCoord'); cv=cn.new('ShaderNodeTexNoise'); cv.inputs['Scale'].default_value=4; cv.inputs['Detail'].default_value=3
cl.new(ctc.outputs['Object'],cv.inputs['Vector'])
cr=cn.new('ShaderNodeMapRange'); cr.inputs['From Min'].default_value=0.62; cr.inputs['From Max'].default_value=0.38; cr.inputs['To Min'].default_value=0.45; cr.inputs['To Max'].default_value=0.06
cl.new(cv.outputs['Fac'],cr.inputs['Value'])
lw=cn.new('ShaderNodeLayerWeight'); lw.inputs['Blend'].default_value=0.5
ad=cn.new('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; ad.inputs[1].default_value=1.4
cl.new(lw.outputs['Fresnel'],ad.inputs[0]); cl.new(cr.outputs['Result'],ad.inputs[2])
mu=cn.new('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=0.6*LIT+0.03
cl.new(ad.outputs['Value'],mu.inputs[0]); cl.new(mu.outputs['Value'],cb_.inputs['Emission Strength'])
cb_.inputs['Coat Weight'].default_value=1.0
core.data.materials.append(cm); core.parent=ob
base=nob*(mx-0.15)+Vector((0,-0.18,0))
bpy.ops.object.light_add(type='POINT',location=base+Vector((0,-.25,0))); pl=bpy.context.active_object; pl.data.energy=4*LIT; pl.data.color=COL; pl.data.shadow_soft_size=0.1
bpy.ops.object.select_all(action='DESELECT')
# ---- 빛·카메라
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.01,0.01,0.012,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.6
def area(loc,en,col,size):
    bpy.ops.object.light_add(type='AREA',location=loc); l=bpy.context.active_object; l.data.energy=en*float(kv.get('LK',1)); l.data.color=col; l.data.size=size
    l.rotation_euler=(Vector((0,0,0))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
area((-3,-4,4),260,(1,.93,.85),3); area((3.5,-1,1),70,(.9,.9,.95),2); area((0,4,3),180,(1,.9,.8),3)
cd=bpy.data.cameras.new('c'); cd.type='ORTHO'; cd.ortho_scale=2.75
cam=bpy.data.objects.new('c',cd); sc.collection.objects.link(cam); sc.camera=cam
cam.location=(1.9,-5.6,1.0); cam.rotation_euler=(Vector((0,0,0))-cam.location).to_track_quat('-Z','Y').to_euler()
ob.rotation_euler=(random.uniform(-.12,.12),random.uniform(-.25,.25),random.uniform(-.15,.15))
sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=int(kv.get('SAMPLES',40)); sc.cycles.use_denoising=True
sc.render.resolution_x=sc.render.resolution_y=RES; sc.render.film_transparent=True
sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Punchy'
sc.render.filepath=OUT; bpy.ops.render.render(write_still=True); print('done',OUT)
