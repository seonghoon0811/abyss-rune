# 1단계(bpy): 정면 정사영 점토를 찍어 그림 자리를 잡음 / 2단계(mpenv): 그 그림에서 얼굴 점을 찾아 피부·눈썹·눈동자·입술 그림을 그림
# 3단계(bpy): 정면 투사 UV로 그 그림을 얹어 Cycles로 정면·옆 35°
#   bpy -I paintface.py -- stage1|stage3 morphs out
import sys, os, numpy as np, math
a=sys.argv[sys.argv.index('--')+1:]; stage,ms,out=a[0],a[1],a[2]
import bpy
from mathutils import Vector
mor=dict((k,float(v)) for k,v in (x.split('=') for x in ms.split(',')))
R='/tmp/cand/vit'
bpy.ops.wm.read_factory_settings(use_empty=True)
V=np.load(R+'/morphs/L1/Default.npy').astype(np.float64)
for k,w in mor.items(): z=np.load(f'{R}/morphs/L2/{k}.npz'); V[z['idx']]+=z['delta']*w
F=[list(dict.fromkeys(f.tolist())) for f in np.load(R+'/faces.npy')]; F=[f for f in F if len(f)>=3]
H=V[:,2].max(); band=V[(V[:,2]>H-0.17)&(V[:,2]<H-0.07)&(np.abs(V[:,0])<0.02)]; nose=band[np.argmin(band[:,1])]
S=0.26; X0=-S/2; Z0=nose[2]-0.15   # 그림 자리: 가로 x∈[X0,X0+S], 세로 z∈[Z0,Z0+S]
me=bpy.data.meshes.new('h'); me.from_pydata(V.tolist(),[],F); o=bpy.data.objects.new('h',me); bpy.context.scene.collection.objects.link(o)
for p in me.polygons: p.use_smooth=True
uvl=me.uv_layers.new(name='UV')
for p in me.polygons:
    for li in p.loop_indices:
        x,y,zz=V[me.loops[li].vertex_index]; uvl.data[li].uv=((x-X0)/S,(zz-Z0)/S)
md=o.modifiers.new('s','SUBSURF'); md.levels=1; md.render_levels=2; md.uv_smooth='NONE'
sc=bpy.context.scene; w=bpy.data.worlds.new('w'); sc.world=w
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
if stage=='stage1':
    sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.light='STUDIO'; sc.display.shading.color_type='SINGLE'; sc.display.shading.single_color=(0.72,0.66,0.6)
    w.color=(0.47,0.48,0.5); sc.render.resolution_x=sc.render.resolution_y=1024; sc.view_settings.view_transform='Standard'
    cam.type='ORTHO'; cam.ortho_scale=S; co.location=(0,-1.0,Z0+S/2); co.rotation_euler=(math.pi/2,0,0)
    sc.render.filepath=out+'_ortho.png'; bpy.ops.render.render(write_still=True); print('S1 OK'); sys.exit()
# --- stage3 ---
m=bpy.data.materials.new('skin'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=bpy.data.images.load(os.environ.get('TEX',out+'_tex.png')); tx.extension='EXTEND'
nt.links.new(tx.outputs['Color'],b.inputs['Base Color'])
b.inputs['Roughness'].default_value=0.5
if 'Subsurface Weight' in b.inputs: b.inputs['Subsurface Weight'].default_value=0.15; b.inputs['Subsurface Radius'].default_value=(0.01,0.004,0.002)
if 'Specular IOR Level' in b.inputs: b.inputs['Specular IOR Level'].default_value=0.35
me.materials.append(m)
sc.render.engine='CYCLES'; sc.cycles.samples=int(os.environ.get('SAMP','48')); sc.cycles.use_denoising=True
sc.render.resolution_x=600; sc.render.resolution_y=700; sc.view_settings.view_transform='Standard' if False and 'AgX' in [x.identifier for x in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Filmic'
w.use_nodes=True; w.node_tree.nodes['Background'].inputs['Color'].default_value=(0.38,0.39,0.41,1); w.node_tree.nodes['Background'].inputs['Strength'].default_value=0.35
c=Vector((0.0,float(nose[1])+0.085,float(nose[2])+0.015))
def light(name,loc,energy,size):
    L=bpy.data.lights.new(name,'AREA'); L.energy=energy; L.size=size; lo=bpy.data.objects.new(name,L); sc.collection.objects.link(lo); lo.location=c+Vector(loc)
    lo.rotation_euler=(c-lo.location).to_track_quat('-Z','Y').to_euler()
GAME=os.environ.get('GAME')
if GAME:
    w.node_tree.nodes['Background'].inputs['Color'].default_value=(0.10,0.12,0.16,1); w.node_tree.nodes['Background'].inputs['Strength'].default_value=0.5
    L=bpy.data.lights.new('lan','POINT'); L.energy=60; L.color=(1.0,0.72,0.45); L.shadow_soft_size=0.05; lo=bpy.data.objects.new('lan',L); sc.collection.objects.link(lo); lo.location=c+Vector((-0.45,-0.55,0.45))
    light('moon',(0.8,0.4,1.2),10,1.0)
else:
    light('key',(-0.9,-1.2,0.7),45,0.9); light('fill',(1.0,-1.0,0.1),14,1.2); light('rim',(0.6,0.9,0.5),40,0.6)
cam.lens=85; cam.sensor_fit='VERTICAL'; cam.sensor_height=24
VIEWS=(('game',15,30),) if GAME else (('front',0,0),('34',35,0))
for nm,ang,el in VIEWS:
    t=math.radians(ang); e=math.radians(el); co.location=c+Vector((math.sin(t)*math.cos(e)*1.05,-math.cos(t)*math.cos(e)*1.05,math.sin(e)*1.05)); co.rotation_euler=(c-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_{nm}.png'; bpy.ops.render.render(write_still=True)
print('S3 OK')
