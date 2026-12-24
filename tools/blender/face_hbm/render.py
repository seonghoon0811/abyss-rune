# 기본형 머리 렌더(정면·비스듬·옆). args: in.blend tex.png outprefix [samples]
import bpy, sys, math, os, numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]); tex=a[1]; out=a[2]; SPP=int(a[3]) if len(a)>3 else 48
h=bpy.data.objects['FaceMesh_hb']
for m in list(h.modifiers):
    if m.type=='MULTIRES': m.levels=m.render_levels=m.total_levels
bpy.context.view_layer.objects.active=h; bpy.ops.object.shade_smooth(); sd=h.modifiers.new('sd','SUBSURF'); sd.levels=sd.render_levels=1
def mat(name,col=None,img=None,rough=0.5,ss=0.0,coat=0.0):
    M=bpy.data.materials.new(name); M.use_nodes=True; nt=M.node_tree; b=nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value=rough
    if img:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img)
        u=nt.nodes.new('ShaderNodeUVMap'); u.uv_map='UVMap'; nt.links.new(u.outputs[0],t.inputs[0]); nt.links.new(t.outputs[0],b.inputs['Base Color'])
        nt.links.new(t.outputs[0],b.inputs['Subsurface Radius']) if False else None
    else: b.inputs['Base Color'].default_value=col
    b.inputs['Subsurface Weight'].default_value=ss; b.inputs['Subsurface Scale'].default_value=0.004
    b.inputs['Coat Weight'].default_value=coat
    return M
h.data.materials.clear(); SK=mat('skin',img=tex,rough=0.55,ss=0.25); h.data.materials.append(SK)
if 'scalp' in h.data.attributes:
    nt=SK.node_tree; b=nt.nodes['Principled BSDF']; t=[n for n in nt.nodes if n.type=='TEX_IMAGE'][0]
    at=nt.nodes.new('ShaderNodeAttribute'); at.attribute_name='scalp'
    mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; nt.links.new(at.outputs['Fac'],mx.inputs[0]); nt.links.new(t.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(0.05,0.04,0.035,1)
    nt.links.new(mx.outputs[2],b.inputs['Base Color'])
cards=bpy.data.objects.get('HairCards_m1')
if cards:
    CM=bpy.data.materials.new('cards'); CM.use_nodes=True; nt=CM.node_tree; b=nt.nodes['Principled BSDF']
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load('/tmp/hb/hair_strip.png'); t.image.alpha_mode='STRAIGHT'
    mul=nt.nodes.new('ShaderNodeMix'); mul.data_type='RGBA'; mul.blend_type='MULTIPLY'; mul.inputs[0].default_value=1.0
    nt.links.new(t.outputs['Color'],mul.inputs[6]); mul.inputs[7].default_value=(0.035,0.03,0.03,1)
    nt.links.new(mul.outputs[2],b.inputs['Base Color']); nt.links.new(t.outputs['Alpha'],b.inputs['Alpha'])
    b.inputs['Roughness'].default_value=0.38; b.inputs['Specular IOR Level'].default_value=0.6
    if 'Anisotropic' in b.inputs: b.inputs['Anisotropic'].default_value=0.6
    cards.data.materials.append(CM); bpy.context.view_layer.objects.active=cards; bpy.ops.object.shade_smooth()
hair=bpy.data.objects.get('Hair_m1')
if hair:
    HM=bpy.data.materials.new('hair'); HM.use_nodes=True; nt=HM.node_tree; nt.nodes.remove(nt.nodes['Principled BSDF'])
    hb=nt.nodes.new('ShaderNodeBsdfHairPrincipled'); hb.parametrization='MELANIN'
    hb.inputs['Melanin'].default_value=float(os.environ.get('MEL','0.92')); hb.inputs['Roughness'].default_value=0.28; hb.inputs['Melanin Redness'].default_value=0.15; hb.inputs['Coat'].default_value=0.15; hb.inputs['Radial Roughness'].default_value=0.5
    nt.links.new(hb.outputs[0],nt.nodes['Material Output'].inputs[0]); hair.data.materials.append(HM)
for o in bpy.data.objects:
    if o.type!='MESH' or o==h or not o.name.startswith(('FaceMesh_hb','GEO-head')): continue
    o.data.materials.clear()
    if 'sclera' in o.name:
        M=mat('scl',(0.75,0.72,0.70,1),rough=0.15); nt=M.node_tree; b=nt.nodes['Principled BSDF']
        V=np.array([o.matrix_world@v.co for v in o.data.vertices]); c=(V.min(0)+V.max(0))/2
        g=nt.nodes.new('ShaderNodeNewGeometry'); sb=nt.nodes.new('ShaderNodeVectorMath'); sb.operation='SUBTRACT'; sb.inputs[1].default_value=tuple(c)
        mu=nt.nodes.new('ShaderNodeVectorMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=(1,0,1)
        ln=nt.nodes.new('ShaderNodeVectorMath'); ln.operation='LENGTH'
        nt.links.new(g.outputs['Position'],sb.inputs[0]); nt.links.new(sb.outputs[0],mu.inputs[0]); nt.links.new(mu.outputs[0],ln.inputs[0])
        RI=float(os.environ.get('IRIS','0.0062'))
        cr=nt.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.interpolation='EASE'; E=cr.color_ramp.elements
        E[0].position=0.0; E[0].color=(0.008,0.006,0.005,1); E[1].position=1.0; E[1].color=(0.78,0.75,0.73,1)
        for p,col in ((0.30/RI*0.0062*0.0+0.0022/0.012,(0.01,0.007,0.005,1)),(0.0028/0.012,(0.10,0.055,0.03,1)),(0.0050/0.012,(0.06,0.032,0.018,1)),(RI/0.012,(0.02,0.012,0.008,1)),((RI+0.0008)/0.012,(0.70,0.66,0.63,1))):
            e=E.new(p); e.color=col
        dv=nt.nodes.new('ShaderNodeMath'); dv.operation='DIVIDE'; dv.inputs[1].default_value=0.012
        nt.links.new(ln.outputs['Value'],dv.inputs[0]); nt.links.new(dv.outputs[0],cr.inputs[0]); nt.links.new(cr.outputs[0],b.inputs['Base Color'])
        o.data.materials.append(M)
    elif os.environ.get('IRISOBJ','0')=='0': o.hide_render=True
    else:
        o.data.materials.append(mat('iris',(0.05,0.03,0.02,1),rough=0.08,coat=1.0)); o.location.y-=float(__import__('os').environ.get('IRISY','0.0026'))
    bpy.context.view_layer.objects.active=o; bpy.ops.object.shade_smooth()
body=bpy.data.objects.get('BodyMesh_9.001')
if body:
    BM=mat('bskin',(0.75,0.52,0.43,1),rough=0.55,ss=0.25)
    for ob in [body]+[o for o in bpy.data.objects if o.name.startswith('FaceMesh_8') and o.type=='MESH']: ob.data.materials.clear(); ob.data.materials.append(BM)
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=SPP; sc.cycles.device='CPU'; sc.cycles.use_denoising=True
sc.render.resolution_x=int(os.environ.get('RX','800')); sc.render.resolution_y=int(os.environ.get('RY','900'))
sc.view_settings.view_transform='Khronos PBR Neutral' if 'Khronos PBR Neutral' in [x.identifier for x in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Standard'
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.32,0.33,0.35,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.5
scl=[o for o in bpy.data.objects if 'sclera' in o.name]
E=np.mean([np.mean([o.matrix_world@v.co for v in o.data.vertices],0) for o in scl],0); C=Vector((0,E[1]+0.03,E[2]-0.04+float(os.environ.get('CZO','0')))) if not os.environ.get('FULL') else Vector((0,0,float(os.environ.get('FULL'))))
def light(n,loc,e,s=0.5):
    L=bpy.data.lights.new(n,'AREA'); L.energy=e; L.size=s; o=bpy.data.objects.new(n,L); sc.collection.objects.link(o); o.location=C+Vector(loc)
    o.rotation_euler=(C-o.location).to_track_quat('-Z','Y').to_euler()
import os; K=float(os.environ.get('LK','1'))
light('key',(-0.9,-1.2,0.9),32*K); light('fill',(1.0,-0.9,0.2),9*K,1.0); light('rim',(0.6,1.0,0.8),30*K,0.4)
sc.render.film_transparent=True
GAME=os.environ.get('GAME')
if GAME:   # 게임 화면: 쿼터뷰 45°·세로 시야 38°·거리 23m×배율, 어두운 땅 + 몸 둘레 등불빛 + 옅은 달빛
    for L_ in [o for o in bpy.data.objects if o.type=='LIGHT']: bpy.data.objects.remove(L_)
    sc.render.film_transparent=False; w.node_tree.nodes['Background'].inputs[0].default_value=(0.012,0.014,0.02,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.0
    bpy.ops.mesh.primitive_plane_add(size=60,location=(0,0,0)); gp=bpy.context.object; GM=bpy.data.materials.new('ground'); GM.use_nodes=True; gn=GM.node_tree; gb=gn.nodes['Principled BSDF']
    nz=gn.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=3; nz.inputs['Detail'].default_value=12; cr=gn.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].color=(0.035,0.03,0.025,1); cr.color_ramp.elements[1].color=(0.11,0.095,0.075,1)
    gn.links.new(nz.outputs['Fac'],cr.inputs[0]); gn.links.new(cr.outputs[0],gb.inputs['Base Color']); gb.inputs['Roughness'].default_value=0.9
    vo=gn.nodes.new('ShaderNodeTexVoronoi'); vo.inputs['Scale'].default_value=9; bp=gn.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=0.5; gn.links.new(vo.outputs['Distance'],bp.inputs['Height']); gn.links.new(bp.outputs[0],gb.inputs['Normal'])
    gp.data.materials.append(GM)
    sun=bpy.data.lights.new('moon','SUN'); sun.energy=float(os.environ.get('MOON','0.35')); sun.color=(0.55,0.65,1.0); so_=bpy.data.objects.new('moon',sun); sc.collection.objects.link(so_); so_.rotation_euler=(math.radians(50),0,math.radians(-140))
    pl=bpy.data.lights.new('lamp','POINT'); pl.energy=float(os.environ.get('LAMP','420')); pl.color=(1.0,0.62,0.32); pl.shadow_soft_size=0.15; po=bpy.data.objects.new('lamp',pl); sc.collection.objects.link(po); po.location=(1.5,-1.3,3.4)
    fl=bpy.data.lights.new('fill','AREA'); fl.energy=float(os.environ.get('GFILL','60')); fl.size=3; fl.color=(0.75,0.8,1.0); fo=bpy.data.objects.new('fill',fl); sc.collection.objects.link(fo); fo.location=(-3,-3,5); fo.rotation_euler=(Vector((0,0,1))-fo.location).to_track_quat('-Z','Y').to_euler()
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
D=float(__import__('os').environ.get('DIST','0.85'))
VIEWS=[v.split(':') for v in os.environ.get('VIEWS','front:0,34:35,side:88').split(',')]
if GAME:
    cam.sensor_fit='VERTICAL'; cam.angle_y=math.radians(38); Z=float(GAME); D=23*Z; C=Vector((0,0,1.0)); yaw=math.radians(float(os.environ.get('YAW','45'))); pit=math.radians(45)
    co.location=C+Vector((math.sin(yaw)*math.cos(pit)*D,-math.cos(yaw)*math.cos(pit)*D,math.sin(pit)*D)); co.rotation_euler=(C-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_game.png'; bpy.ops.render.render(write_still=True); VIEWS=[]
for nm,ang in [(a,float(b)) for a,b in VIEWS]:
    r=math.radians(ang); co.location=C+Vector((math.sin(r)*D,-math.cos(r)*D,0.01))
    co.rotation_euler=(C-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_{nm}.png'; bpy.ops.render.render(write_still=True)
